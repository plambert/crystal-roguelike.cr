require "../spec_helper"

Spectator.describe "throwing from the quiver" do
  alias Blessing = Roguelike::Blessing
  alias Condition = Roguelike::Condition
  alias Event = Roguelike::Event
  alias Floor = Roguelike::Floor
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Monster = Roguelike::Monster
  alias Player = Roguelike::Player
  alias Slot = Roguelike::Slot
  alias Species = Roguelike::Species
  alias World = Roguelike::World

  SEED = 20261209_u64

  # One lit hall. The character stands at the west end.
  HALL = [
    "####################",
    "#<.................#",
    "#..................#",
    "####################",
  ]

  HERE = {1, 1}

  EAST = {10, 1}

  # A game with the character carrying *held*, in that order from `a`.
  def carrying(held : Array(Item)) : Game
    floor = Playing.daylight Floor.parse("hall", HALL)
    player = Player.new floor.id, *HERE, hit_points: hp(500)
    game = Game.new World.new(SEED, {floor.id => floor}), player
    held.each { |item| player.inventory.add item }
    game
  end

  def goblin(at : {Int32, Int32}) : Monster
    Monster.new Species::Goblin, at[0], at[1], "band-#{at[0]}", hit_points: hp(200)
  end

  def count(game : Game, letter : Char) : Int32?
    game.player.inventory[letter].try &.count
  end

  def thrown?(game : Game) : Bool
    game.events.any? { |event| event.is_a?(Event::Loosed) && event.thrown? }
  end

  describe "readying" do
    it "puts darts in the quiver and leaves the sword in the hand" do
      game = carrying [Item.new(Kind::ShortSword), Item.new(Kind::Dart, count: 5)]
      game.wield 'a'

      expect(game.wield 'b').to be_true
      expect(game.slot_of 'a').to eq Slot::Melee
      expect(game.slot_of 'b').to eq Slot::Quiver
      expect(game.log.last?.to_s).to eq "You put 5 darts (1.0–4.0) in your quiver."
    end

    it "puts rocks in the quiver" do
      game = carrying [Item.new(Kind::Rock, count: 3)]
      game.wield 'a'

      expect(game.slot_of 'a').to eq Slot::Quiver
      expect(game.log.last?.to_s).to eq "You put 3 rocks (1.0–3.0) in your quiver."
    end

    it "takes arrows out of the quiver to put darts in, as arrows replace arrows" do
      game = carrying [Item.new(Kind::Arrow, count: 9), Item.new(Kind::Dart, count: 5)]
      game.wield 'a'
      game.wield 'b'

      expect(game.slot_of 'a').to be_nil
      expect(game.slot_of 'b').to eq Slot::Quiver
    end

    it "leaves stones to the quiver as ammunition" do
      expect(Slot.for Item.new(Kind::Stone)).to eq Slot::Quiver
    end
  end

  describe "firing" do
    it "throws a dart from the quiver with no launcher" do
      game = carrying [Item.new(Kind::Dart, count: 5)]
      game.wield 'a'

      expect(game.cannot_fire).to be_nil
      expect(game.firing_reach).to eq Kind::Dart.reach
      expect(game.fire EAST).to be_true
      expect(count game, 'a').to eq 4
      expect(thrown? game).to be_true
      expect(game.log.lines.any?(&.includes? "You throw a dart.")).to be_true
    end

    it "throws a rock as far as a rock goes" do
      game = carrying [Item.new(Kind::Rock, count: 2)]
      game.wield 'a'

      expect(game.firing_reach).to eq Kind::Rock.reach
    end

    it "throws darts by hand with a bow in the other hand" do
      game = carrying [Item.new(Kind::Bow), Item.new(Kind::Dart, count: 5)]
      game.wield 'a'
      game.wield 'b'

      expect(game.cannot_fire).to be_nil
      expect(game.firing_reach).to eq Kind::Dart.reach
      expect(game.fire EAST).to be_true
      expect(thrown? game).to be_true
    end

    it "does a throw's damage with a bow in the other hand" do
      bow = Item.new(Kind::Bow)
      dart = Item.new(Kind::Dart, count: 5)
      game = carrying [bow, dart]
      game.wield 'a'
      game.wield 'b'
      game.floor.place goblin({2, 1})

      game.fire({2, 1})
      attack = game.events.find(&.is_a?(Event::Attack)) || raise "No attack"
      facts = attack.facts || raise "No facts"

      expect(facts.launcher).to be_nil
      expect(facts.roll.try &.dice).to eq game.player.throw_damage(dart).to_s
      expect(facts.roll.try &.dice).not_to eq game.player.shot_damage(bow, dart).to_s
    end

    it "shoots arrows from a bow as before" do
      game = carrying [Item.new(Kind::Bow), Item.new(Kind::Arrow, count: 5)]
      game.wield 'a'
      game.wield 'b'

      expect(game.firing_reach).to eq Kind::Bow.reach
      expect(game.fire EAST).to be_true
      expect(thrown? game).to be_false
    end

    it "throws cursed darts in the quiver, as cursed arrows are shot" do
      game = carrying [Item.new(Kind::Dart, count: 3, blessing: Blessing::Cursed, blessing_known: true)]
      game.wield 'a'

      expect(game.fire EAST).to be_true
      expect(count game, 'a').to eq 2
    end
  end

  describe "refilling" do
    it "readies the next stack of darts when the first runs out" do
      game = carrying [Item.new(Kind::Dart, Condition::Masterwork, count: 1),
                       Item.new(Kind::Dart, count: 3)]
      game.wield 'a'

      expect(game.fire EAST).to be_true
      expect(game.player.quivered.try &.count).to eq 3
      expect(game.log.lines.any?(&.starts_with? "You ready 3 darts")).to be_true
    end

    it "puts picked up darts back in an emptied quiver" do
      game = carrying [Item.new(Kind::Dart, count: 1)]
      game.wield 'a'
      game.fire({3, 1})
      expect(game.player.quivered).to be_nil

      more = Item.new(Kind::Dart, count: 2)
      game.floor.drop *HERE, more
      game.pick_up more

      expect(game.player.quivered.try(&.kind)).to eq Kind::Dart
    end
  end

  describe "refusals" do
    it "says so with an empty quiver and no launcher" do
      game = carrying [Item.new(Kind::Dart, count: 3)]

      expect(game.cannot_fire).to eq "You have nothing readied to shoot or throw."
    end

    it "says so with a bow and an empty quiver" do
      game = carrying [Item.new(Kind::Bow)]
      game.wield 'a'

      expect(game.cannot_fire).to eq "Your quiver is empty."
    end

    it "says so with arrows in the quiver and no bow" do
      game = carrying [Item.new(Kind::Arrow, count: 6)]
      game.wield 'a'

      expect(game.cannot_fire).to eq "You need a bow to shoot arrows."
    end

    it "says so with stones in the quiver and no sling" do
      game = carrying [Item.new(Kind::Stone, count: 6)]
      game.wield 'a'

      expect(game.cannot_fire).to eq "You need a sling to shoot stones."
    end

    it "shoots stones from a sling" do
      game = carrying [Item.new(Kind::Sling), Item.new(Kind::Stone, count: 6)]
      game.wield 'a'
      game.wield 'b'

      expect(game.cannot_fire).to be_nil
      expect(game.firing_reach).to eq Kind::Sling.reach
    end

    it "says so with stones in the quiver and a bow" do
      game = carrying [Item.new(Kind::Bow), Item.new(Kind::Stone, count: 6)]
      game.wield 'a'
      game.wield 'b'

      expect(game.cannot_fire.to_s).to start_with "You cannot shoot 6 stones"
    end
  end

  describe "darts in the hand from an older save" do
    def holding_darts(blessing : Blessing = Blessing::Uncursed) : Game
      game = carrying [Item.new(Kind::Dart, count: 4, blessing: blessing, blessing_known: true)]
      game.player.equipment.put Slot::Melee, 'a'
      Game.from_json game.to_json
    end

    it "keeps them in the hand after loading" do
      game = holding_darts

      expect(game.slot_of 'a').to eq Slot::Melee
      expect(game.player.wielded.try &.count).to eq 4
    end

    it "throws them with t" do
      game = holding_darts

      expect(game.throw 'a', EAST).to be_true
      expect(count game, 'a').to eq 3
    end

    it "moves them to the quiver when they are readied again" do
      game = holding_darts

      expect(game.wield 'a').to be_true
      expect(game.slot_of 'a').to eq Slot::Quiver
      expect(game.player.wielded).to be_nil
    end

    it "keeps cursed darts in the hand" do
      game = holding_darts Blessing::Cursed

      expect(game.wield 'a').to be_false
      expect(game.slot_of 'a').to eq Slot::Melee
      expect(game.log.last?.to_s).to start_with "You cannot let go of"
    end
  end

  describe "the actions a client is offered" do
    it "offers fire with darts in the quiver and no launcher" do
      game = carrying [Item.new(Kind::Dart, count: 3)]
      game.wield 'a'
      game.floor.place goblin({5, 1})

      expect(game.legal.any?(Roguelike::Action::Fire)).to be_true
    end

    it "offers no fire with arrows in the quiver and no bow" do
      game = carrying [Item.new(Kind::Arrow, count: 3)]
      game.wield 'a'
      game.floor.place goblin({5, 1})

      expect(game.legal.any?(Roguelike::Action::Fire)).to be_false
    end
  end

  describe "enemies" do
    it "keep darts in the hand" do
      creature = Monster.new Species::Goblin, 1, 1, "band"

      expect(creature.slot_for Item.new(Kind::Dart, count: 3)).to eq Slot::Melee
    end
  end
end
