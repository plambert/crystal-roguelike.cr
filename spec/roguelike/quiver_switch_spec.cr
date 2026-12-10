require "../spec_helper"

Spectator.describe "the quiver switching back to better ammunition" do
  alias Blessing = Roguelike::Blessing
  alias Condition = Roguelike::Condition
  alias Floor = Roguelike::Floor
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Player = Roguelike::Player
  alias Ratio = Roguelike::Ratio
  alias Slot = Roguelike::Slot
  alias World = Roguelike::World

  # One lit hall with the character at the west end.
  HALL = [
    "############",
    "#<.........#",
    "#..........#",
    "############",
  ]

  # How far east a shot goes before it hits the end wall.
  EAST = {10, 1}

  FINE = Ratio.new 5000

  # A game with the character at the west end, holding *held*.
  def armed(held : Array(Item)) : Game
    floor = Playing.daylight Floor.parse("hall", HALL)
    player = Player.new floor.id, 1, 1, hit_points: hp(500)
    game = Game.new World.new(Playing::SEED, {floor.id => floor}), player
    held.each { |item| player.inventory.add item }
    game
  end

  # Blessed fine arrows, known to be blessed.
  def fine(count : Int32, condition : Condition = Condition::Plain) : Item
    Item.new Kind::Arrow, condition, count: count, quality: FINE,
      blessing: Blessing::Blessed, blessing_known: true
  end

  # The owner's case. A bow in a, 7 blessed masterwork fine arrows in the
  # quiver under b, and 500 blessed fine arrows in the pack under c.
  def owner : Game
    game = armed [Item.new(Kind::Bow), fine(7, Condition::Masterwork), fine(500)]
    game.wield 'a'
    game.wield 'b'
    game
  end

  describe "the owner's case" do
    it "readies the fine arrows when the masterwork ones run out" do
      game = owner
      7.times { game.fire EAST }

      expect(game.player.equipment[Slot::Quiver]).to eq 'c'
      expect(game.player.quivered.try &.count).to eq 500
      expect(game.player.quivered.try &.condition).to eq Condition::Plain
      expect(game.log.lines.last).to eq "You ready 500 blessed fine arrows (c)."
      expect(game.player.quiver_earlier.map &.condition).to eq [Condition::Masterwork]
    end

    it "switches back when one masterwork arrow is picked up" do
      game = owner
      7.times { game.fire EAST }
      game.floor.drop 1, 2, fine(1, Condition::Masterwork)
      before = game.turn

      game.step Roguelike::Direction::South

      quivered = game.player.quivered
      expect(quivered.try &.condition).to eq Condition::Masterwork
      expect(quivered.try &.count).to eq 1
      expect(game.player.inventory['c'].try &.count).to eq 500
      expect(game.player.equipment.slot_of('c')).to be_nil
      expect(game.log.lines.last).to eq "You put a blessed masterwork fine arrow (1.2–7.3) in your quiver."
      expect(game.player.quiver_earlier).to be_empty
      expect(game.turn).to eq before + 2
    end

    it "adds the rest to the quiver one or several at a time" do
      game = owner
      7.times { game.fire EAST }
      game.floor.drop 1, 2, fine(1, Condition::Masterwork)
      game.floor.drop 2, 2, fine(4, Condition::Masterwork)
      game.floor.drop 3, 2, fine(2, Condition::Masterwork)

      game.step Roguelike::Direction::South
      game.step Roguelike::Direction::East
      wrote = game.log.lines.size
      game.step Roguelike::Direction::East

      expect(game.player.quivered.try &.count).to eq 7
      expect(game.player.quivered.try &.condition).to eq Condition::Masterwork
      expect(game.log.lines[wrote..].none? &.includes?("quiver")).to be_true
      expect(game.here).to be_empty
    end

    it "picks up the very arrows it shot" do
      game = owner
      7.times { game.fire EAST }
      lying = game.floor.items(*EAST).select(&.condition.masterwork?).sum(&.count)

      9.times { game.step Roguelike::Direction::East }

      expect(lying).to be > 0
      expect(game.player.quivered.try &.condition).to eq Condition::Masterwork
      expect(game.player.quivered.try &.count).to eq lying
      expect(game.player.inventory['c'].try &.count).to eq 500
      expect(game.here).to be_empty
    end

    it "goes back to the fine arrows when the masterwork ones run out again" do
      game = owner
      7.times { game.fire EAST }
      game.floor.drop 1, 2, fine(2, Condition::Masterwork)
      game.step Roguelike::Direction::South
      2.times { game.fire EAST }

      expect(game.player.quivered.try &.count).to eq 500
      expect(game.player.quiver_earlier.map &.condition).to eq [Condition::Masterwork]
    end
  end

  # The letter of the stack of *count*.
  def letter_of(game : Game, count : Int32) : Char
    game.player.inventory.each_item { |letter, item| return letter if item.count == count }
    raise "no stack of #{count}"
  end

  describe "three stacks" do
    it "unwinds in order" do
      game = armed [Item.new(Kind::Bow), fine(1, Condition::Masterwork), fine(1),
                    Item.new(Kind::Arrow, count: 50)]
      game.wield 'a'
      game.wield 'b'
      2.times { game.fire EAST }

      expect(game.player.quivered.try &.count).to eq 50
      expect(game.player.quiver_earlier.size).to eq 2

      game.floor.drop 1, 2, fine(3)
      game.step Roguelike::Direction::South

      expect(game.player.quivered.try &.quality).to eq FINE
      expect(game.player.quivered.try &.condition).to eq Condition::Plain
      expect(game.player.quiver_earlier.map &.condition).to eq [Condition::Masterwork]

      game.floor.drop 2, 2, fine(1, Condition::Masterwork)
      game.step Roguelike::Direction::East

      expect(game.player.quivered.try &.condition).to eq Condition::Masterwork
      expect(game.player.quiver_earlier).to be_empty
    end

    it "takes a better stack it held before into an empty quiver" do
      game = armed [Item.new(Kind::Bow), fine(1, Condition::Masterwork), fine(1)]
      game.wield 'a'
      game.wield 'b'
      2.times { game.fire EAST }

      expect(game.player.quivered).to be_nil

      game.floor.drop 1, 2, fine(1, Condition::Masterwork)
      game.step Roguelike::Direction::South

      expect(game.player.quivered.try &.condition).to eq Condition::Masterwork
      expect(game.player.quiver_memory).to be_nil
      expect(game.player.quiver_earlier).to be_empty
    end

    it "keeps a lesser stack it held before in the pack" do
      game = armed [Item.new(Kind::Bow), fine(1, Condition::Masterwork), fine(1),
                    Item.new(Kind::Arrow, count: 50)]
      game.wield 'a'
      game.wield 'b'
      2.times { game.fire EAST }
      game.floor.drop 1, 2, fine(1, Condition::Masterwork)
      game.step Roguelike::Direction::South
      game.floor.drop 2, 2, fine(3)
      game.step Roguelike::Direction::East

      expect(game.player.quivered.try &.condition).to eq Condition::Masterwork
      expect(game.player.quivered.try &.count).to eq 1
    end
  end

  describe "a curse" do
    it "never switches to a stack known to be cursed" do
      game = owner
      7.times { game.fire EAST }
      game.floor.drop 1, 1, Item.new(Kind::Arrow, Condition::Masterwork, quality: FINE,
        blessing: Blessing::Cursed, blessing_known: true)
      game.pick_up game.here.first

      expect(game.player.quivered.try &.count).to eq 500
    end

    it "never switches away from a cursed stack in the quiver" do
      game = armed [Item.new(Kind::Bow), fine(1, Condition::Masterwork),
                    Item.new(Kind::Arrow, quality: FINE, count: 9, blessing: Blessing::Cursed)]
      game.wield 'a'
      game.wield 'b'
      game.fire EAST

      expect(game.player.quivered.try &.count).to eq 9

      game.floor.drop 1, 1, fine(1, Condition::Masterwork)
      game.pick_up game.here.first

      expect(game.player.quivered.try &.count).to eq 9
      expect(game.player.quivered.try &.blessing).to eq Blessing::Cursed
    end
  end

  describe "the player's own choice" do
    it "forgets the better stacks when ammunition is readied by hand" do
      game = owner
      7.times { game.fire EAST }
      game.player.inventory.add Item.new(Kind::Arrow, count: 20)
      letter = letter_of game, 20
      game.wield letter

      expect(game.player.quiver_earlier).to be_empty

      game.floor.drop 1, 2, fine(1, Condition::Masterwork)
      game.step Roguelike::Direction::South

      expect(game.player.quivered.try &.count).to eq 20
    end

    it "leaves the lesser stack the player readied in the quiver" do
      game = owner
      game.wield 'c'
      game.floor.drop 1, 2, fine(1, Condition::Masterwork)
      game.step Roguelike::Direction::South

      expect(game.player.quivered.try &.count).to eq 500
    end

    it "forgets the better stacks when the quiver is emptied by hand" do
      game = owner
      7.times { game.fire EAST }
      game.take_off Slot::Quiver

      expect(game.player.quiver_earlier).to be_empty

      game.floor.drop 1, 1, fine(1, Condition::Masterwork)
      game.pick_up game.here.first

      expect(game.player.quivered).to be_nil
    end
  end

  describe "the item type" do
    it "switches back to better darts" do
      game = armed [Item.new(Kind::Dart, Condition::Masterwork, count: 2),
                    Item.new(Kind::Dart, count: 30)]
      game.wield 'a'
      2.times { game.throw 'a', EAST }

      expect(game.player.quivered.try &.count).to eq 30
      expect(game.log.lines.last).to eq "You ready 30 darts (b)."

      game.floor.drop 1, 2, Item.new(Kind::Dart, Condition::Masterwork)
      game.step Roguelike::Direction::South

      expect(game.player.quivered.try &.condition).to eq Condition::Masterwork
      expect(game.player.quivered.try &.count).to eq 1
      expect(game.log.lines.last).to eq "You put a masterwork dart (1.1–4.4) in your quiver."
    end

    it "never lets arrows displace stones" do
      game = armed [Item.new(Kind::Stone, quality: FINE), Item.new(Kind::Stone, count: 30),
                    Item.new(Kind::Arrow, Condition::Masterwork, quality: FINE, count: 3)]
      game.wield 'a'
      game.throw 'a', EAST

      expect(game.player.quivered.try &.kind).to eq Kind::Stone

      game.floor.drop 1, 1, Item.new(Kind::Arrow, Condition::Masterwork, quality: Ratio.new(10000))
      game.pick_up game.here.first

      expect(game.player.quivered.try &.kind).to eq Kind::Stone
      expect(game.player.quivered.try &.count).to eq 30
    end
  end

  describe "serialization" do
    it "keeps the better stacks through a save" do
      game = owner
      7.times { game.fire EAST }
      again = Game.from_json game.to_json

      expect(again.player.quiver_earlier).to eq game.player.quiver_earlier
      expect(again.player.quiver_earlier.size).to eq 1
    end

    it "loads a save without the field" do
      game = owner
      text = game.to_json

      expect(text).not_to contain "quiver_earlier"
      expect(Game.from_json(text).player.quiver_earlier).to be_empty
    end
  end
end
