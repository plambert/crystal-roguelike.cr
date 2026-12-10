require "../spec_helper"

# Item types whose blessing nothing in the game reads: coins, tools, the amulet,
# food, the parts of beasts, remains and refuse.
Spectator.describe "an item type that cannot be blessed" do
  alias Kind = Roguelike::ItemKind
  alias Item = Roguelike::Item
  alias Blessing = Roguelike::Blessing
  alias Action = Roguelike::Action
  alias Inventory = Roguelike::Inventory

  # A lit one room floor with the character in the middle and nothing on it.
  def bare(seed : UInt64 = Playing::SEED) : Roguelike::Game
    floor = Roguelike::Floor.parse "room", "#####\n#...#\n#.<.#\n#...#\n#####"
    floor.clear_items 2, 2
    floor.ambient = 1

    Roguelike::Game.new Roguelike::World.new(seed, {"room" => floor}),
      Roguelike::Player.new("room", 2, 2)
  end

  # *item* in *game*'s pack, with an id. Answers its letter.
  def carried(game : Roguelike::Game, item : Item) : Char
    letter = game.player.inventory.add item
    raise "no room" unless letter
    game.enroll
    letter
  end

  # The pile under *letter* in *game*'s pack.
  def held(game : Roguelike::Game, letter : Char) : Item
    game.player.inventory[letter] || raise "nothing under #{letter}"
  end

  # A scroll of blessing under a letter, with the blessing given.
  def scroll(game : Roguelike::Game, blessing : Blessing = Blessing::Uncursed,
             kind : Kind = Kind::BlessingScroll) : Char
    carried game, Item.new(kind, blessing: blessing)
  end

  def tails(count : Int32 = 1) : Item
    Item.new Kind::RatTail, count: count
  end

  describe "the item classes" do
    it "are coins, tools, the amulet, food, parts, remains and refuse" do
      expected = [Roguelike::ItemClass::Tool, Roguelike::ItemClass::Treasure,
                  Roguelike::ItemClass::Amulet, Roguelike::ItemClass::Food,
                  Roguelike::ItemClass::Remains, Roguelike::ItemClass::Delicacy,
                  Roguelike::ItemClass::Reagent, Roguelike::ItemClass::Refuse]

      expect(Roguelike::ItemClass.values.reject(&.blessable?)).to eq expected
    end
  end

  describe "making one" do
    it "makes it uncursed, with the blessing known, whatever it was asked for" do
      Kind.values.reject(&.blessable?).each do |kind|
        {Blessing::Cursed, Blessing::Blessed}.each do |blessing|
          item = Item.new kind, blessing: blessing
          expect(item.blessing.uncursed?).to be_true
          expect(item.blessing_known?).to be_true
        end
      end
    end

    it "leaves an item type that can be blessed as it was asked for" do
      item = Item.new Kind::Arrow, blessing: Blessing::Cursed

      expect(item.cursed?).to be_true
      expect(item.blessing_known?).to be_false
    end

    it "reads one back from a save uncursed" do
      text = Item.new(Kind::Dart, count: 2, blessing: Blessing::Blessed).to_json
        .sub(%("kind":"dart"), %("kind":"rat_tail"))
      item = Item.from_json text

      expect(item.kind).to eq Kind::RatTail
      expect(item.blessing.uncursed?).to be_true
      expect(item.blessing_known?).to be_true
    end

    it "makes the debug console's blessed one uncursed" do
      made = Roguelike::Debug.item %w[blessed rat tail]

      expect(made).to be_a Item
      expect(made.as(Item).blessing.uncursed?).to be_true
    end

    it "refuses a blessing" do
      item = tails

      expect(item.bless).to be_false
      expect(item.blessing.uncursed?).to be_true
    end
  end

  describe "an uncursed scroll of blessing" do
    it "does not offer one" do
      game = bare
      letter = scroll game
      kept = carried game, tails
      sword = carried game, Item.new(Kind::LongSword)

      game.perform Action::Read.new(held(game, letter).id)

      expect(game.anointable.map(&.[0])).to eq [sword]
      offered = game.legal.compact_map(&.as?(Action::Choose)).compact_map(&.item)
      expect(offered).to eq [held(game, sword).id]
      expect(offered).not_to contain held(game, kept).id
    end

    it "refuses one as the answer and keeps the question up" do
      game = bare
      letter = scroll game
      kept = carried game, tails
      carried game, Item.new(Kind::LongSword)

      game.perform Action::Read.new(held(game, letter).id)
      tail = held(game, kept)
      verdict = game.perform Action::Choose.new(tail.id)

      expect(verdict.refused?).to be_true
      expect(game.asking).not_to be_nil
      expect(tail.blessing.uncursed?).to be_true
    end

    it "is not offered on a scroll of remove curse either" do
      game = bare
      letter = scroll game, kind: Kind::RemoveCurseScroll
      carried game, tails

      game.perform Action::Read.new(held(game, letter).id)

      expect(game.anointable).to be_empty
    end
  end

  describe "a blessed scroll of blessing" do
    it "skips it and does not count it" do
      game = bare
      letter = scroll game, Blessing::Blessed
      tail = tails 3
      sword = Item.new Kind::LongSword
      carried game, tail
      carried game, sword
      underfoot = Item.new Kind::Bones
      game.floor.drop 2, 2, underfoot

      game.read letter

      expect(sword.blessed?).to be_true
      expect(tail.blessing.uncursed?).to be_true
      expect(underfoot.blessing.uncursed?).to be_true
      expect(game.log.lines).to contain "1 of them are blessed."
    end

    it "fizzles when that is all there is" do
      game = bare
      letter = scroll game, Blessing::Blessed
      tail = tails 3
      carried game, tail

      game.read letter

      expect(tail.blessing.uncursed?).to be_true
      expect(game.log.lines).to contain "There was nothing here for it to do."
    end
  end

  describe "a cursed scroll of blessing" do
    # It picks among what it could change three times in four, and among
    # everything carried the fourth time. A part changes either way.
    it "never blesses one" do
      20.times do |seed|
        game = bare seed.to_u64
        letter = scroll game, Blessing::Cursed
        tail = tails 2
        sword = Item.new Kind::LongSword
        carried game, tail
        carried game, sword

        game.read letter

        expect(tail.blessing.uncursed?).to be_true
      end
    end
  end

  describe "the name and the list" do
    it "has no blessing word" do
      lore = Roguelike::Lore.new

      expect(lore.name Item.new(Kind::Spike, count: 3)).to eq "3 iron spikes"
      expect(lore.name Item.new(Kind::Bones)).to eq "a pile of bones"
      expect(lore.name tails(2)).to eq "2 rat tails"
    end

    it "has no blessing mark" do
      expect(Roguelike::Ui::Palette.blessing tails).to be_nil
      expect(Roguelike::Ui::Palette.blessing Item.new(Kind::Spike)).to be_nil
    end
  end

  describe "a save written while a part could be blessed" do
    # The second stack of each part was blessed in the save, so it sat
    # apart from the first: under a letter of its own in the pack, and as a
    # stack of its own in the food bag and on the floor.
    def blessed_in(text : String, kind : String, count : Int32) : String
      found = 0
      tree = JSON.parse text
      bless = uninitialized JSON::Any -> Nil
      bless = ->(node : JSON::Any) do
        if hash = node.as_h?
          if hash["kind"]? == kind && hash["count"]? == count
            hash["blessing"] = JSON::Any.new "blessed"
            found += 1
          end
          hash.each_value { |value| bless.call value }
        else
          node.as_a?.try &.each { |value| bless.call value }
        end
      end
      bless.call tree
      raise "no #{kind} to bless" if found.zero?
      tree.to_json
    end

    # The game read back, and the ids the first stack of each part had.
    def loaded : {Roguelike::Game, Array(Int32)}
      game = bare
      game.player.name = "Tails"
      pack = game.player.inventory
      pack.slots['a'] = Inventory::Stack.of tails(2)
      pack.slots['b'] = Inventory::Stack.of Item.new(Kind::LongSword)
      pack.slots['c'] = Inventory::Stack.of tails(3)

      game.player.food_bag.items << Item.new(Kind::WolfLiver, count: 2)
      game.player.food_bag.items << Item.new(Kind::WolfLiver, count: 3)

      game.floor.drop 1, 1, Item.new(Kind::AntMandible, count: 2)
      game.floor.items(1, 1) << Item.new(Kind::AntMandible, count: 3)
      game.enroll
      firsts = [held(game, 'a').id, game.player.food_bag.items.first.id,
                game.floor.items(1, 1).first.id]

      store = Playing.store
      path = store.write game
      text = File.read path
      text = blessed_in text, "rat_tail", 3
      text = blessed_in text, "wolf_liver", 3
      text = blessed_in text, "ant_mandible", 3
      File.write path, text

      {(store.held("Tails") || raise "no save").game, firsts}
    end

    it "puts the stacks in the pack together under the first letter" do
      game, _ = loaded
      pack = game.player.inventory

      expect(pack.has? 'c').to be_false
      expect(pack.count 'a').to eq 5
      expect(pack.all('a').size).to eq 1
      expect(held(game, 'a').blessing.uncursed?).to be_true
      expect(held(game, 'a').blessing_known?).to be_true
      expect(held(game, 'b').kind).to eq Kind::LongSword
    end

    it "keeps the first stack's id" do
      game, firsts = loaded
      found = [held(game, 'a').id, game.player.food_bag.items.first.id,
               game.floor.items(1, 1).first.id]

      expect(found).to eq firsts
    end

    it "puts the stacks in the food bag together" do
      bag = loaded[0].player.food_bag

      expect(bag.items.size).to eq 1
      expect(bag.items.first.count).to eq 5
      expect(bag.items.first.blessing.uncursed?).to be_true
    end

    it "puts the stacks on the floor together" do
      pile = loaded[0].floor.items 1, 1

      expect(pile.size).to eq 1
      expect(pile.first.count).to eq 5
      expect(pile.first.blessing.uncursed?).to be_true
    end
  end
end
