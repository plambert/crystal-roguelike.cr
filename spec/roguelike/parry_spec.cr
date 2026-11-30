require "../spec_helper"

# A shield parries a blow and can stagger whoever swung it, whichever side
# holds the shield.
Spectator.describe "parry effects" do
  alias Awareness = Roguelike::Awareness
  alias Costs = Roguelike::Costs
  alias Event = Roguelike::Event
  alias Floor = Roguelike::Floor
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias ItemKind = Roguelike::ItemKind
  alias Kind = Roguelike::Kind
  alias Monster = Roguelike::Monster
  alias Player = Roguelike::Player
  alias Slot = Roguelike::Slot
  alias World = Roguelike::World

  SEED = 20261125_u64

  # A lit room with the character at 2,1 and *creature* beside them at 3,1,
  # hunting them. *shield* puts a shield on the character.
  def beside(creature : Monster, shield : Bool = false, seed : UInt64 = SEED) : Game
    floor = Floor.parse "room", ["#######", "#.<...#", "#######"].join('\n')
    floor.ambient = 1
    floor.place creature
    floor.band(creature.band).try &.awareness=(Awareness::Hunting)

    player = Player.new("room", 2, 1, hit_points: hp(5_000))
    if shield
      letter = player.inventory.add Item.new(ItemKind::Shield)
      player.equipment.put Slot::Shield, letter if letter
    end
    Game.new World.new(seed, {"room" => floor}), player
  end

  # A creature of *kind* with *hit_points* that cannot die of a few blows.
  def sturdy(kind : Kind) : Monster
    Monster.new kind, 3, 1, "band-one", hit_points: hp(5_000), max_hit_points: hp(5_000)
  end

  # Every event of *type* in *game*'s last turn.
  def all(game : Game, type : T.class) : Array(T) forall T
    game.events.compact_map { |event| event.as?(T) }
  end

  # Whether *game*'s log holds a line starting with *line*. The log folds
  # repeats into one line with a count.
  def said?(game : Game, line : String) : Bool
    game.log.lines.any? &.starts_with?(line)
  end

  it "staggers a creature whose blow the character's shield parried" do
    goblin = sturdy Kind::GoblinScout
    game = beside goblin, shield: true
    ripostes = [] of Event::Riposte

    400.times do
      game.wait
      ripostes.concat all(game, Event::Riposte)
    end

    expect(ripostes).not_to be_empty
    expect(ripostes.all? { |riposte| riposte.target == goblin.id && riposte.by.nil? }).to be_true
    expect(ripostes.all? &.stun).to be_true
    expect(said? game, "Your shield staggers the goblin scout.").to be_true
    expect(said? game, "You parry the goblin scout's blow.").to be_true
  end

  it "staggers the character when a creature's shield parries their blow" do
    orc = sturdy Kind::Orc
    orc.outfit [Item.new(ItemKind::Shield)]
    game = beside orc
    swing = Roguelike::Action::MeleeAttack.new(orc.at)
    staggered = 0

    400.times do
      turn = game.turn
      energy = game.player.pace.energy
      game.perform swing
      ripostes = all(game, Event::Riposte)
      spent = energy - game.player.pace.energy + (game.turn - turn) * game.player.pace.speed

      if ripostes.empty?
        expect(spent).to eq game.player.swing
      else
        staggered += 1
        expect(ripostes.map &.by).to eq [orc.id]
        expect(spent).to eq game.player.swing + Costs::TURN
      end
    end

    expect(staggered).to be > 0
    expect(said? game, "The orc's shield staggers you.").to be_true
  end

  it "says the parry and no miss when a creature turns the character's blow" do
    skeleton = sturdy Kind::Skeleton
    game = beside skeleton
    swing = Roguelike::Action::MeleeAttack.new(skeleton.at)
    parried = 0

    400.times do
      game.perform swing
      attack = all(game, Event::Attack).find! &.attacker.nil?
      next unless attack.parried

      parried += 1
      expect(attack.hit?).to be_false
    end

    expect(parried).to be > 0
    expect(said? game, "The skeleton parries your blow.").to be_true
  end
end
