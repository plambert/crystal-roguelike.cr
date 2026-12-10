require "../spec_helper"

Spectator.describe "running" do
  alias Direction = Roguelike::Direction
  alias Game = Roguelike::Game
  alias Halt = Roguelike::Halt
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Monster = Roguelike::Monster
  alias Species = Roguelike::Species

  # The seed every example here runs on. A failure names a run somebody can
  # start.
  SEED = 20260913_u64

  EAST = Direction::East

  # A corridor running east from a staircase, with a passage going north at
  # column 8 and an alcove of two squares above it.
  SIDE = [
    "###############",
    "########..#####",
    "#<............#",
    "###############",
  ]

  # Where the character starts in `SIDE`.
  START = {1, 2}

  # A short corridor running north into a long one running east.
  #
  # Nothing of the east corridor is in sight until the character reaches the
  # junction at 8,1. A creature at 23,1 is fifteen squares from there, which
  # is past what a goblin notices even in daylight, so it comes into sight
  # without saying anything and without moving.
  MEETING = [
    "#########################",
    "#.......................#",
    "########.################",
    "########.################",
    "########<################",
    "#########################",
  ]

  # Where the east corridor meets the north one.
  JUNCTION = {8, 1}

  # Where the creature in `MEETING` stands.
  FAR = {23, 1}

  # A corridor running east into a room through an open door at column 5.
  ROOM = [
    "#############",
    "######......#",
    "#<...'......#",
    "######......#",
    "#############",
  ]

  # A dark hall. The character carries a torch, so what is down it comes into
  # sight a few squares at a time as they walk.
  DARK = [
    "################",
    "#<.............#",
    "################",
  ]

  # Where the dagger lies in `DARK`. It is out of sight from the staircase and
  # in sight several steps before the character reaches it.
  LATER = {10, 1}

  # The east end of `DARK`.
  FAR_END = {14, 1}

  # A room with the character in the middle of the west wall.
  HALL = [
    "##########",
    "#........#",
    "#<.......#",
    "#........#",
    "##########",
  ]

  # A game on *lines* with the character at *at*, or on the up staircase.
  def walking(lines : Array(String) = SIDE,
              at : {Int32, Int32}? = nil) : Game
    floor = Playing.daylight Roguelike::Floor.parse("run", lines)
    spot = at || Game.entrance(floor)

    Game.new Roguelike::World.new(SEED, {"run" => floor}),
      Roguelike::Player.new("run", *spot, hit_points: hp(40))
  end

  # A game on `DARK` with the character carrying a lit torch.
  def carrying_a_torch : Game
    floor = Roguelike::Floor.parse("run", DARK)
    player = Roguelike::Player.new("run", *Game.entrance(floor),
      hit_points: hp(40))
    player.inventory.add Playing.torch

    Game.new Roguelike::World.new(SEED, {"run" => floor}), player
  end

  # Walks *game* east the way `Ui::Play` does, with a look before the walk
  # and another between one step and the next.
  #
  # `Game#run` never looks, so the character's map is whatever it was when the
  # walk started. `Ui::Play` looks after every step. A spec about what the
  # character has seen has to look the same way.
  def run_watching(game : Game) : Roguelike::Running
    game.look
    walk = game.running EAST
    while game.stride walk
      game.look
    end

    walk.running
  end

  describe "Game#run" do
    it "stops where a corridor branches, with the branch diagonally ahead" do
      game = walking
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({7, 2})
      expect(went.steps).to eq 6
    end

    it "goes on past a branch it was stopped in front of" do
      game = walking SIDE, at: {7, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({13, 2})
    end

    it "stops on the door into a room" do
      game = walking ROOM
      went = game.run EAST

      expect(went.halt).to eq Halt::Doorway
      expect(game.player.at).to eq({5, 2})
      expect(game.standing_on.open_door?).to be_true
    end

    # The first walk stops short of the junction, out of line with the east
    # corridor. The second steps into the junction and sees the creature.
    it "stops when a creature comes into sight" do
      game = walking MEETING
      game.floor.place Monster.new(Species::Goblin, *FAR, "band-one")

      expect(game.run(Direction::North).halt).to eq Halt::Branch
      expect(game.monsters_in_sight).to be_empty
      went = game.run Direction::North

      expect(went.halt).to eq Halt::Creature
      expect(game.player.at).to eq JUNCTION
      expect(game.monsters_in_sight.map &.species).to eq [Species::Goblin]
    end

    # This is what the same two walks do with nothing standing there.
    it "stops before that junction, then on it, when nothing is in sight" do
      game = walking MEETING
      went = game.run Direction::North

      expect(went.halt).to eq Halt::Branch
      expect(went.steps).to eq 2

      went = game.run Direction::North

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq JUNCTION
    end

    # A creature announces itself on the turn it notices the character, and
    # that message is what stops the walk.
    it "stops on the message a creature makes when it notices" do
      game = walking
      game.floor.place Monster.new(Species::Goblin, 9, 1, "band-one")

      went = game.run EAST

      expect(went.halt).to eq Halt::Told
      expect(game.player.at).to eq({5, 2})
      expect(game.log.last?).to eq "The goblin fighter notices you."
    end

    it "stops where something is said" do
      game = walking
      game.floor.drop 4, 2, Item.new(Kind::LongSword)

      went = game.run EAST

      expect(went.halt).to eq Halt::Told
      expect(game.player.at).to eq({4, 2})
      expect(game.log.last?).to contain "long sword"
    end

    # A walk never attacks. Swinging is a decision and a walk makes none.
    it "stops in front of a creature rather than swinging at it" do
      game = walking
      game.floor.place Monster.new(Species::Goblin, 2, 2, "band-one",
        hit_points: hp(30))

      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(went.steps).to eq 0
      expect(game.player.at).to eq START
      expect(game.floor.monster(2, 2).try &.hit_points).to eq hp(30)
      expect(game.log.last?).to eq "The goblin fighter is in the way."
    end

    it "stops at the end of a corridor" do
      game = walking ["######", "#<...#", "######"]

      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({4, 1})
      expect(went.steps).to eq 3
    end

    it "takes no step into a wall, and says why" do
      game = walking
      went = game.run Direction::North

      expect(went.steps).to eq 0
      expect(went.moved?).to be_false
      expect(game.player.at).to eq START
      expect(game.log.last?).to eq "The granite blocks your way."
    end

    # A walk makes no decisions. Opening a door and swinging at a creature are
    # both decisions, so a walk stops in front of either.
    it "stops in front of a shut door rather than opening it" do
      game = walking ["########", "#<....+#", "########"]

      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({5, 1})
      expect(game.floor.terrain 6, 1).to eq Roguelike::Terrain::ClosedDoor
    end

    it "crosses an empty room without stopping in the middle of it" do
      game = walking HALL

      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 2})
    end

    it "spends a turn on every step" do
      game = walking
      before = game.turn

      went = game.run EAST

      expect(game.turn).to eq before + went.steps
    end

    it "takes no turn when it takes no step" do
      game = walking
      before = game.turn

      game.run Direction::North

      expect(game.turn).to eq before
    end

    # A creature already in sight when the walk starts does not stop it. A walk
    # could not be started at all otherwise.
    it "walks past a creature that was in sight before the first step" do
      game = walking
      game.floor.place Monster.new(Species::Slime, 12, 2, "band-one")

      expect(game.monsters_in_sight).not_to be_empty
      went = game.run EAST

      expect(went.halt).not_to eq Halt::Creature
      expect(went.steps).to be > 0
    end

    # The goblin stands beside the line the character walks along rather than
    # on it, so it reaches them without standing in their way. It is quicker
    # than the character and keeps up. A creature the walk
    # is walking into stops the walk without a blow.
    it "stops when the character is hurt" do
      game = walking HALL
      game.floor.place Monster.new(Roguelike::Kind::GoblinSkirmisher, 2, 1, "band-one")
      full = game.player.hit_points
      reasons = [] of Halt

      8.times do
        reasons << game.run(EAST).halt
        break if game.player.hit_points < full
      end

      expect(game.player.hit_points).to be < full
      expect(reasons.last).to eq Halt::Hurt
    end

    # A killing blow changes the hit points as well, and the walk names the
    # end of the run rather than the wound.
    it "stops because the run ended when a blow kills the character" do
      game = walking HALL
      game.floor.place Monster.new(Roguelike::Kind::GoblinSkirmisher, 2, 1, "band-one")
      game.player.hurt game.player.hit_points - hp(1)
      reasons = [] of Halt

      8.times do
        reasons << game.run(EAST).halt
        break if game.over?
      end

      expect(game.over?).to be_true
      expect(reasons.last).to eq Halt::Over
    end

    # The dagger is out of sight when the walk starts. The character sees it
    # several steps before they reach it, so it is on their map by the time
    # they stand on it and it is not news.
    it "does not stop for an item first seen during the walk" do
      game = carrying_a_torch
      game.floor.drop LATER[0], LATER[1], Item.new(Kind::Dagger)

      went = run_watching game

      expect(game.knowledge[LATER].try &.shown).not_to be_nil
      expect(game.player.at).to eq FAR_END
      expect(went.halt).to eq Halt::Blocked
      expect(game.log.lines).to contain "You see a dagger (+1.5, 3.3dps) here."
    end

    # `MessageLog#add` drops a line identical to the one before it. Two
    # daggers a square apart write the same sentence, so the log grows by
    # nothing on the second one and what the character remembers is the only
    # thing left to stop the walk.
    # A run played a long time has a full log. Every line written then drops
    # the oldest one, so the log stops growing and its size says nothing
    # about what a step wrote.
    it "crosses a remembered item once the log is full" do
      game = walking HALL
      game.floor.drop 4, 2, Item.new(Kind::Dagger)
      game.look
      Roguelike::MessageLog::LIMIT.times { |count| game.log.add "Line #{count}." }

      went = run_watching game

      expect(game.player.at).to eq({8, 2})
      expect(went.halt).to eq Halt::Blocked
      expect(game.log.last?).to eq "You see a dagger (+1.5, 3.3dps) here."
    end

    # The log being full does not forgive a line about anything else. A
    # creature that notices the character still stops the walk.
    it "stops for a creature once the log is full" do
      game = walking HALL
      game.floor.place Monster.new(Species::Goblin, 8, 3, "band-one")
      game.look
      Roguelike::MessageLog::LIMIT.times { |count| game.log.add "Line #{count}." }

      went = run_watching game

      expect(went.halt).not_to be_nil
      expect(game.player.at).not_to eq({8, 2})
    end

    it "stops for a second item that writes the line the first wrote" do
      game = walking
      game.floor.drop 4, 2, Item.new(Kind::Dagger)
      game.look
      game.floor.drop 5, 2, Item.new(Kind::Dagger)

      went = game.run EAST

      expect(went.halt).to eq Halt::Told
      expect(game.player.at).to eq({5, 2})
    end

    it "walks the same way twice from the same seed" do
      first = walking
      again = walking

      expect(again.run(EAST).halt).to eq first.run(EAST).halt
      expect(again.player.at).to eq first.player.at
    end
  end

  # A corridor running east that bends north at column 5 and ends.
  BEND = [
    "#######",
    "#####.#",
    "#####.#",
    "#.....#",
    "#######",
  ]

  # A corridor that bends four times between its two ends.
  WINDING = [
    "##########",
    "#...######",
    "###.######",
    "###...####",
    "#####.####",
    "#####....#",
    "##########",
  ]

  # A corridor running east into one that runs north and south.
  TEE = [
    "#######",
    "#####.#",
    "#.....#",
    "#####.#",
    "#######",
  ]

  # Two corridors crossing at 3,2.
  CROSSING = [
    "#######",
    "###.###",
    "#.....#",
    "###.###",
    "#######",
  ]

  # A corridor running east into a room with no door between them.
  MOUTH = [
    "##########",
    "#####....#",
    "#........#",
    "#####....#",
    "##########",
  ]

  # A room with a gap in its north wall at column 4 and another in its south
  # wall at column 6.
  GAPS = [
    "##########",
    "####.#####",
    "#........#",
    "#........#",
    "#........#",
    "######.###",
    "##########",
  ]

  # `GAPS` with the north gap filled by *door*.
  def with_door(door : Char) : Array(String)
    GAPS.map_with_index { |line, row| row == 1 ? line.sub('.', door) : line }
  end

  # A room whose east side is a wall going down and across in steps, with
  # a corridor leaving it east from 4,3.
  SLOPE = [
    "##########",
    "#.########",
    "#..#######",
    "#.......##",
    "#....#####",
    "#.....####",
    "#......###",
    "##########",
  ]

  # `SLOPE` without the corridor.
  SHEER = [
    "##########",
    "#.########",
    "#..#######",
    "#...######",
    "#....#####",
    "#.....####",
    "#......###",
    "##########",
  ]

  # A room with a gap in its north wall at 4,4 and a corridor going north
  # from it.
  LIT_GAP = [
    "#########",
    "####.####",
    "####.####",
    "####.####",
    "####.####",
    "#.......#",
    "#.......#",
    "#########",
  ]

  # A corridor that goes round a block of rock and comes back to where it
  # started.
  RING = [
    "#######",
    "#.....#",
    "#.###.#",
    "#.....#",
    "#######",
  ]

  # A corridor running east that bends north at column 7 into a long north
  # length. A creature at the north end is out of sight until the character
  # stands on the bend, and fifteen squares from it, so it comes into sight
  # without noticing them.
  def lookout : Array(String)
    lines = ["#########"]
    16.times { lines << "#######.#" }
    lines << "#.......#"
    lines << "#########"
  end

  # A game on *lines* with no light anywhere and none carried, with the
  # character at *at*.
  def walking_in_the_dark(lines : Array(String), at : {Int32, Int32}) : Game
    floor = Roguelike::Floor.parse("run", lines)

    Game.new Roguelike::World.new(SEED, {"run" => floor}),
      Roguelike::Player.new("run", *at, hit_points: hp(40))
  end

  describe "following a corridor" do
    it "turns at a bend and goes on to the end" do
      game = walking BEND, at: {1, 3}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({5, 1})
      expect(went.steps).to eq 6
    end

    it "turns at every bend of a winding corridor" do
      game = walking WINDING, at: {1, 1}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 5})
      expect(went.steps).to eq 11
    end

    it "spends a turn on every step round a bend" do
      game = walking BEND, at: {1, 3}
      before = game.turn

      went = game.run EAST

      expect(game.turn).to eq before + went.steps
    end

    it "stops before a corridor that meets one across its end" do
      game = walking TEE, at: {1, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({4, 2})
    end

    it "stops before two corridors cross" do
      game = walking CROSSING, at: {1, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({2, 2})
    end

    it "goes on across a crossing it was stopped in front of" do
      game = walking CROSSING, at: {2, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({5, 2})
    end

    it "stops at a dead end without turning round" do
      game = walking ["#######", "#.....#", "#######"], at: {1, 1}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({5, 1})
      expect(went.steps).to eq 4
    end

    it "stops on the last square of a corridor before the room it opens into" do
      game = walking MOUTH, at: {1, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({4, 2})
    end

    it "crosses the room from the end of the corridor" do
      game = walking MOUTH, at: {4, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 2})
    end

    # A walk from the room into the corridor has no choice to make on the
    # way, so it goes on to the far end.
    it "goes on from a room into a corridor with no door" do
      game = walking MOUTH, at: {8, 2}
      went = game.run Direction::West

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({1, 2})
    end

    it "stops back where it started when a corridor goes round in a ring" do
      game = walking RING, at: {1, 1}
      went = game.run EAST

      expect(went.halt).to eq Halt::Spent
      expect(game.player.at).to eq({1, 1})
      expect(went.steps).to eq 12
    end

    it "stops on a bend when a creature comes into sight round it" do
      game = walking lookout, at: {1, 17}
      game.floor.place Monster.new(Species::Goblin, 7, 1, "band-one")

      expect(game.monsters_in_sight).to be_empty
      went = game.run EAST

      expect(went.halt).to eq Halt::Creature
      expect(game.player.at).to eq({7, 17})
    end

    it "goes round the bend when the creature is not there" do
      game = walking lookout, at: {1, 17}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({7, 1})
    end

    # In the dark the character cannot see the way on from the bend, so the
    # walk does not know it is a bend.
    it "does not turn at a bend the character cannot see" do
      game = walking_in_the_dark BEND, at: {1, 3}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({5, 3})
    end

    # Two corridors meet at 5,3 only at a corner. A character can step across
    # a corner, so the bend is not the only way on.
    it "stops before a bend that another corridor touches at a corner" do
      lines = [
        "#########",
        "#####.###",
        "#####.###",
        "#.....###",
        "######..#",
        "#########",
      ]
      game = walking lines, at: {1, 3}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({4, 3})
    end
  end

  describe "walking beside a wall" do
    it "stops with a gap in the wall on the left diagonally ahead" do
      game = walking GAPS, at: {1, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({3, 2})
    end

    it "stops with a gap in the wall on the right diagonally ahead" do
      game = walking GAPS, at: {1, 4}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({5, 4})
    end

    it "crosses the middle of the room past both gaps" do
      game = walking GAPS, at: {1, 3}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 3})
    end

    it "stops with an open door in the wall diagonally ahead" do
      game = walking with_door('\''), at: {1, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({3, 2})
    end

    it "stops with a shut door in the wall diagonally ahead and leaves it shut" do
      game = walking with_door('+'), at: {1, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({3, 2})
      expect(game.floor.terrain 4, 1).to eq Roguelike::Terrain::ClosedDoor
    end

    it "stops with a broken door in the wall diagonally ahead" do
      game = walking with_door('/'), at: {1, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({3, 2})
    end

    it "goes on past a gap it was stopped in front of" do
      game = walking GAPS, at: {3, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 2})
    end

    it "goes on past a shut door it was stopped in front of" do
      game = walking with_door('+'), at: {3, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 2})
    end

    it "walks away from a gap behind the start without stopping" do
      game = walking GAPS, at: {5, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 2})
    end

    it "walks toward a gap beside the start and past it without stopping" do
      game = walking GAPS, at: {4, 2}
      went = game.run Direction::West

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({1, 2})
    end

    # A gap on each side of a corridor, the north one first. Each walk stops
    # with the next one diagonally ahead.
    it "stops before each of two gaps on opposite sides in turn" do
      lines = [
        "#########",
        "###.#####",
        "#.......#",
        "#####.###",
        "#########",
      ]
      game = walking lines, at: {1, 2}

      expect(game.run(EAST).halt).to eq Halt::Branch
      expect(game.player.at).to eq({2, 2})
      expect(game.run(EAST).halt).to eq Halt::Branch
      expect(game.player.at).to eq({4, 2})
      expect(game.run(EAST).halt).to eq Halt::Blocked
      expect(game.player.at).to eq({7, 2})
    end

    it "walks away from a door beside the start without stopping" do
      game = walking GAPS, at: {4, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 2})
    end

    it "stops one square before a gap in a wall it walks along on a diagonal" do
      game = walking SLOPE, at: {1, 1}
      went = game.run Direction::SouthEast

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({2, 2})
    end

    it "goes on past a gap on a diagonal it was stopped before" do
      game = walking SLOPE, at: {2, 2}
      went = game.run Direction::SouthEast

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({6, 6})
    end

    # The room is dark. A candle up the corridor lights the gap at 4,4 and
    # not the floor in front of it, and the character remembers the wall.
    # From 3,5 they cannot see the square ahead, so the walk stops level
    # with the gap instead.
    it "stops level with a gap it could not see from the square before" do
      game = walking_in_the_dark LIT_GAP, at: {1, 5}
      game.floor.drop 4, 1, Item.new(Kind::Candle, lit: true)
      (1..3).each { |column| game.player.knowledge.touch game.floor, column, 4 }
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({4, 5})
    end

    it "stops before the same gap in daylight" do
      game = walking LIT_GAP, at: {1, 5}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({3, 5})
    end

    it "walks the length of a stepped wall with no gap on a diagonal" do
      game = walking SHEER, at: {1, 1}
      went = game.run Direction::SouthEast

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({6, 6})
    end

    # The wall a diagonal walk leaves behind is not beside it, so the floor
    # that opens up as the walk leaves it is not an opening.
    it "walks away from a straight wall on a diagonal without stopping" do
      game = walking HALL, at: {1, 3}
      went = game.run Direction::NorthEast

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({3, 1})
    end

    it "does not turn at the corner of a room" do
      game = walking HALL, at: {1, 1}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({8, 1})
    end
  end

  # A room entered through a door at 5,2 in its west wall, level with its
  # north wall. The north wall has a gap at 8,1, and the east wall a door at
  # 12,2 with a corridor beyond it.
  ENTRY = [
    "################",
    "########.#######",
    "#....'......'..#",
    "######......####",
    "######......####",
    "################",
  ]

  # A room entered through a door at 2,1 in its north wall, level with its
  # west wall. The west wall has a door at 1,3 and a gap at 1,4. The south
  # wall has a gap at 2,6 into a corridor that bends east.
  CORNER = [
    "###########",
    "##'########",
    "##........#",
    "#'........#",
    "#.........#",
    "##........#",
    "##.########",
    "##........#",
    "###########",
  ]

  describe "starting on a door" do
    it "crosses the room along a wall, past a gap in it, to the door opposite" do
      game = walking ENTRY, at: {5, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Doorway
      expect(game.player.at).to eq({12, 2})
    end

    # The same walk from the first square inside the room is a walk along
    # a wall, and it stops before the gap.
    it "leaves the rule for a walk along a wall as it was inside the room" do
      game = walking ENTRY, at: {6, 2}
      went = game.run EAST

      expect(went.halt).to eq Halt::Branch
      expect(game.player.at).to eq({7, 2})
    end

    # The gap in the south wall is a length of corridor, so the rules for a
    # corridor apply again from there.
    it "crosses the room past a door and a gap beside it, then follows the corridor" do
      game = walking CORNER, at: {2, 1}
      went = game.run Direction::South

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({9, 7})
    end

    it "stops when a creature comes into sight in the room" do
      game = walking_in_the_dark ENTRY, at: {5, 2}
      game.player.inventory.add Playing.torch
      game.floor.place Monster.new(Species::Goblin, 11, 4, "band-one")

      expect(game.monsters_in_sight).to be_empty
      went = game.run EAST

      expect(went.halt).to eq Halt::Creature
      expect(game.player.at.first).to be < 12
    end

    it "goes back out through a corridor the way any walk does" do
      game = walking ENTRY, at: {5, 2}
      went = game.run Direction::West

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({1, 2})
    end
  end

  # Two rooms joined by a corridor, with an open door at each end of it and
  # one passage going north from the middle.
  #
  # Nothing stands on it and nothing lies on it, so a walk over it stops for
  # the shape of the floor and for nothing else.
  GROUND = [
    "#####################",
    "#.....#####.###.....#",
    "#.....'.......'.....#",
    "#.....#########.....#",
    "#####################",
  ]

  # The letter each halt is drawn as in the fixture.
  LETTERS = {
    Halt::Blocked  => 'b',
    Halt::Creature => 'c',
    Halt::Hurt     => 'h',
    Halt::Told     => 't',
    Halt::Doorway  => 'd',
    Halt::Branch   => 'j',
    Halt::Over     => 'o',
    Halt::Spent    => 's',
  }

  # What a walk *direction* from every square of `GROUND` does, drawn as two
  # maps: why each walk stopped, and how far it went in base thirty-six.
  def drawn(direction : Direction) : String
    shape = Roguelike::Floor.parse "ground", GROUND
    halts = [] of String
    steps = [] of String

    shape.rows.times do |row|
      why = String::Builder.new
      far = String::Builder.new

      shape.columns.times do |column|
        unless shape.passable? column, row
          why << '#'
          far << '#'
          next
        end

        went = walking(GROUND, at: {column, row}).run direction
        why << LETTERS[went.halt]
        far << went.steps.to_s(36)
      end

      halts << why.to_s
      steps << far.to_s
    end

    "#{direction.label}\n#{halts.join '\n'}\n\n#{steps.join '\n'}"
  end

  describe "drawn" do
    # A map of where a walk stops from every square of a floor, so a change to
    # any of the rules shows as a diff of two maps rather than as one failed
    # expectation.
    it "stops where it stopped last time" do
      cardinals = Direction.values.reject &.diagonal?
      maps = cardinals.map { |direction| drawn direction }.join "\n\n"

      expect(maps).to eq Fixture.expected("running/ground.txt", maps)
    end
  end

  describe "Running" do
    it "says whether the character moved" do
      expect(Roguelike::Running.new(0, Halt::Blocked).moved?).to be_false
      expect(Roguelike::Running.new(3, Halt::Branch).moved?).to be_true
    end
  end

  describe "length" do
    # A walk in one direction has no limit on how far it goes. A wall, a
    # junction or a square it has stood on ends it.
    it "runs a straight corridor longer than sixty squares end to end" do
      long = ["#" * 106, "#<" + "." * 103 + "#", "#" * 106]

      went = walking(long).run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(went.steps).to eq 103
    end

    # Twenty lengths of eighty squares, joined end to end by bends. It
    # ends at 1,39, below the last length's west end.
    it "follows a long winding corridor to its end" do
      long = ["#" * 82]
      20.times do |length|
        long << "#" + "." * 80 + "#"
        long << (length.even? ? "#" * 80 + ".#" : "#." + "#" * 80)
      end
      long[-1] = "#" * 82

      game = walking long, at: {1, 1}
      went = game.run EAST

      expect(went.halt).to eq Halt::Blocked
      expect(game.player.at).to eq({1, 39})
      expect(went.steps).to eq 20 * 80 + 19 - 1
    end
  end
end
