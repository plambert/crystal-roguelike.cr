require "../../spec_helper"

Spectator.describe "the food bag screen" do
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Options = Roguelike::Options
  alias Play = Roguelike::Ui::Play
  alias Widgets = TermBuf::Widgets

  HALL = [
    "############",
    "#<.........#",
    "#..........#",
    "############",
  ]

  after_each { Options.current = nil }

  def food(kind : Kind, count : Int32 = 1, age : Int32 = 0) : Item
    Item.new kind, count: count, blessing_known: true, age: age
  end

  # A game in a lit hall with *bag* in the food bag and *pack* in the pack.
  def stocked(bag : Array(Item), pack : Array(Item) = [] of Item) : Roguelike::Game
    floor = Playing.daylight Roguelike::Floor.parse("hall", HALL)
    player = Roguelike::Player.new floor.id, 1, 1
    player.sustenance.hunger = 2000
    bag.each { |item| player.food_bag.add item }
    pack.each { |item| player.inventory.add item }
    Roguelike::Game.new Roguelike::World.new(Playing::SEED, {floor.id => floor}), player
  end

  def traditional(game : Roguelike::Game) : Playing::Run
    Options.current = Options.new
    Playing.open game
  end

  def modern(game : Roguelike::Game) : Playing::Run
    options = Options.new
    options.control_scheme = Options::ControlScheme::Modern
    Options.current = options
    Playing.open game
  end

  it "opens on E with a page for each sort" do
    run = traditional stocked([food(Kind::Ration, 2), food(Kind::Apple)])
    run.press "E"

    expect(run.menu.title.to_s).to start_with Play::FOOD_BAG
    expect(run.menu.pages.map &.[0]).to eq %w[soonest weight type value name freshness]
    expect(run.text).to contain "2 rations"
    expect(run.text).to contain "an apple"
  end

  it "keeps a row's letter on every page as the sort changes" do
    run = traditional stocked([food(Kind::Ration), food(Kind::Apple)])
    run.press "E"
    first = run.menu.entries.map &.key

    run.press "Right", "Right", "Right", "Right"
    expect(run.menu.page_name).to eq "name"
    expect(run.menu.entries.map &.key).to eq ['b', 'a', '+', '-']
    expect(first).to eq ['b', 'a', '+', '-']
  end

  describe "the first page" do
    def keeps(kind : Kind) : Int32
      Roguelike::Food.facts(kind).keeps
    end

    # A ration, which never spoils, fresh berries, a stale apple and rotten
    # bread, put in the bag in that order.
    def mixed : Roguelike::Game
      stocked([
        food(Kind::Ration),
        food(Kind::Berries),
        food(Kind::Apple, age: keeps(Kind::Apple) + 10),
        food(Kind::Bread, age: keeps(Kind::Bread) * 2),
      ])
    end

    it "is in the order of Game.meal_rank" do
      game = mixed
      run = traditional game
      run.press "E"

      expect(run.menu.page_name).to eq "soonest"
      ranked = game.player.food_bag.items.sort_by { |item| Roguelike::Game.meal_rank item }
      letters = ranked.map { |item| Widgets::Menu.letter game.player.food_bag.items.index!(&.same?(item)) }
      expect(run.menu.entries.map(&.key).first(4)).to eq letters
      expect(ranked.last.kind).to eq Kind::Bread
      expect(ranked[-2].kind).to eq Kind::Ration
    end

    it "starts with what the eat key eats" do
      game = mixed
      meal = game.meal
      run = traditional game
      run.press "E"

      expect(meal).not_to be_nil
      first = run.menu.entries.first.key
      expect(first).to eq Widgets::Menu.letter(game.player.food_bag.items.index!(&.same?(meal)))

      run.press first.to_s, "e"
      expect(run.game.player.food_bag.items.none?(&.same?(meal))).to be_true
      expect(run.turn).to eq 1
    end

    it "keeps the page last chosen for the rest of the session" do
      run = traditional mixed
      run.press "E", "Right", "Right", "Escape", "E"

      expect(run.menu.page_name).to eq "type"
    end
  end

  it "eats one of a stack from the menu on its letter" do
    run = traditional stocked([food(Kind::Ration, 2)])
    run.press "E", "a", "e"

    expect(run.game.player.food_bag.items.first.count).to eq 1
    expect(run.turn).to eq 1
  end

  it "drops food from the menu on its letter" do
    run = traditional stocked([food(Kind::Apple)])
    run.press "E", "a", "d"

    expect(run.game.player.food_bag.empty?).to be_true
    expect(run.game.here.map &.kind).to eq [Kind::Apple]
  end

  it "says so when there is nothing to eat" do
    run = traditional stocked([] of Item)
    run.press "E"

    expect(run.menu.showing?).to be_false
    expect(run.game.log.lines.last).to contain "food bag is empty"
  end

  it "opens from the inventory and goes back to it" do
    run = traditional stocked([food(Kind::Nuts)], [Item.new(Kind::Dagger)])
    run.press "i"
    expect(run.menu.entries.map &.key).to contain Play::FOOD_BAG_KEY

    run.press Play::FOOD_BAG_KEY.to_s
    expect(run.menu.title.to_s).to start_with Play::FOOD_BAG

    run.press "Escape"
    expect(run.menu.title).to eq "Inventory"
  end

  it "lists a corpse underfoot and leaves cutting it to the pick-up key" do
    game = stocked([] of Item)
    game.floor.drop 1, 1, Roguelike::Game.remains_of(Roguelike::Kind::Wolf).first
    game.enroll
    run = traditional game
    run.press "E"
    expect(run.text).to contain "wolf corpse"

    run.press "a"
    expect(run.text).not_to contain "cut up"

    run.press "Escape", "Escape"
    expect(run.menu.showing?).to be_false
    run.press ","
    expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::FreshMeat]
  end

  it "eats from the bag in the modern scheme, through the inventory" do
    run = modern stocked([food(Kind::Ration, 2)])
    run.press "i"
    expect(run.text).to contain "food bag"

    run.press "s", "f"
    expect(run.menu.title.to_s).to start_with Play::FOOD_BAG

    run.press "f", "f"
    expect(run.game.player.food_bag.items.first.count).to eq 1
  end

  it "goes back to the inventory from the bag in the modern scheme" do
    run = modern stocked([food(Kind::Ration)])
    run.press "i", "s", "f"
    run.press "Escape"

    expect(run.menu.showing?).to be_true
    expect(run.menu.title).to eq "Inventory"
  end

  describe "the eat key" do
    def keeps(kind : Kind) : Int32
      Roguelike::Food.facts(kind).keeps
    end

    it "eats the food that turns soonest on e, with no menu" do
      berries = food Kind::Berries, age: keeps(Kind::Berries) - 10
      run = traditional stocked([food(Kind::Ration), berries])
      run.press "e"

      expect(run.menu.showing?).to be_false
      expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::Ration]
      expect(run.turn).to eq 1
    end

    it "eats the food that turns soonest on Ctrl+E in the modern scheme" do
      berries = food Kind::Berries, age: keeps(Kind::Berries) - 10
      run = modern stocked([food(Kind::Ration), berries])
      run.press "Ctrl+E"

      expect(run.menu.showing?).to be_false
      expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::Ration]
      expect(run.turn).to eq 1
    end

    it "passes over rotten food while anything else is left" do
      rotten = food Kind::Berries, age: keeps(Kind::Berries) * 2
      run = traditional stocked([rotten, food(Kind::Ration)])
      run.press "e"

      expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::Berries]
      expect(run.game.player.buffs.none? &.status.sick?).to be_true
    end

    it "asks before eating rotten food when nothing else is left" do
      rotten = food Kind::Berries, age: keeps(Kind::Berries) * 2
      run = traditional stocked([rotten])
      run.press "e"

      expect(run.text).to contain "Rotten food makes you sick."
      expect(run.turn).to eq 0

      run.press "n"
      expect(run.game.player.food_bag.size).to eq 1
      expect(run.turn).to eq 0

      run.press "e", "y"
      expect(run.game.player.food_bag.empty?).to be_true
      expect(run.turn).to eq 1
    end

    it "asks before eating rotten food in the modern scheme" do
      rotten = food Kind::Berries, age: keeps(Kind::Berries) * 2
      run = modern stocked([rotten])
      run.press "Ctrl+E"

      expect(run.text).to contain "Rotten food makes you sick."
      expect(run.turn).to eq 0
    end

    it "is refused when full, as before" do
      game = stocked([food(Kind::Apple)])
      game.player.sustenance.hunger = 0
      run = traditional game
      run.press "e"

      expect(run.said).to eq "You are too full to eat."
      expect(run.turn).to eq 0
      expect(run.game.player.food_bag.size).to eq 1
    end

    it "says so when the bag is empty" do
      run = traditional stocked([] of Item)
      run.press "e"

      expect(run.menu.showing?).to be_false
      expect(run.said).to contain "food bag is empty"
    end
  end

  describe "the batch keys" do
    def keeps(kind : Kind) : Int32
      Roguelike::Food.facts(kind).keeps
    end

    it "ends every page with a row for each" do
      run = traditional stocked([food(Kind::Ration)])
      run.press "E"

      expect(run.menu.entries.map &.key).to eq ['a', Play::EAT_TURNING_KEY, Play::DROP_ROT_KEY]
      expect(run.menu.entries.skip(1).map &.enabled).to eq [false, false]
      run.press "Right"
      expect(run.menu.entries.map &.key).to eq ['a', Play::EAT_TURNING_KEY, Play::DROP_ROT_KEY]
    end

    it "eats all food about to turn on +, a turn each, and closes the bag" do
      berries = food Kind::Berries, age: keeps(Kind::Berries) - 10
      bread = food Kind::Bread, age: keeps(Kind::Bread) - 100
      run = traditional stocked([food(Kind::Ration), berries, bread])
      run.press "E", "+"

      expect(run.menu.showing?).to be_false
      expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::Ration]
      expect(run.turn).to eq 2
    end

    it "drops all the rot on -, from the bag and the pack" do
      rotten = food Kind::Berries, age: keeps(Kind::Berries) * 2
      masses = Item.new Kind::PutridMass, count: 2, blessing_known: true
      run = traditional stocked([rotten, food(Kind::Ration)], [masses])
      run.press "E", "-"

      expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::Ration]
      expect(run.game.player.inventory.empty?).to be_true
      expect(run.turn).to eq 2
    end

    it "opens for putrid masses in the pack with an empty bag" do
      masses = Item.new Kind::PutridMass, count: 2, blessing_known: true
      run = traditional stocked([] of Item, [masses])
      run.press "E"

      expect(run.menu.showing?).to be_true
      run.press "-"
      expect(run.game.player.inventory.empty?).to be_true
    end

    it "eats all food about to turn from the row in the modern scheme" do
      berries = food Kind::Berries, age: keeps(Kind::Berries) - 10
      run = modern stocked([berries, food(Kind::Ration)])
      run.press "i", "s", "f"
      expect(run.menu.title.to_s).to start_with Play::FOOD_BAG

      run.press "s", "s", "f"
      expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::Ration]
      expect(run.turn).to eq 1
    end

    it "lists both keys in the food bag's help" do
      notes = Roguelike::Ui::Keys.in_the_food_bag.notes.map &.[0]

      expect(notes).to contain "+"
      expect(notes).to contain "-"
    end
  end

  describe "eating rotten food by hand" do
    def keeps(kind : Kind) : Int32
      Roguelike::Food.facts(kind).keeps
    end

    def rotten : Item
      food Kind::Berries, age: keeps(Kind::Berries) * 2
    end

    it "asks before eating from the food bag, and a yes eats it" do
      run = traditional stocked([rotten, food(Kind::Ration)])
      run.press "E", "a", "e"

      expect(run.text).to contain "Rotten food makes you sick."
      expect(run.turn).to eq 0

      run.press "y"
      expect(run.game.player.food_bag.items.map &.kind).to eq [Kind::Ration]
      expect(run.turn).to eq 1
    end

    it "takes no turn and writes no line on a no from the food bag" do
      run = traditional stocked([rotten, food(Kind::Ration)])
      lines = run.log.size
      run.press "E", "a", "e", "n"

      expect(run.game.player.food_bag.size).to eq 2
      expect(run.turn).to eq 0
      expect(run.log.size).to eq lines
      expect(run.menu.showing?).to be_false
    end

    it "asks from the food bag in the modern scheme, and a yes eats it" do
      run = modern stocked([rotten])
      run.press "i", "s", "f", "f", "f"

      expect(run.text).to contain "Rotten food makes you sick."
      expect(run.turn).to eq 0

      run.press "a", "f"
      expect(run.game.player.food_bag.empty?).to be_true
      expect(run.turn).to eq 1
    end

    it "takes no turn on a no from the food bag in the modern scheme" do
      run = modern stocked([rotten])
      lines = run.log.size
      run.press "i", "s", "f", "f", "f"
      expect(run.text).to contain "Rotten food makes you sick."

      run.press "f"
      expect(run.game.player.food_bag.size).to eq 1
      expect(run.turn).to eq 0
      expect(run.log.size).to eq lines
    end

    it "asks from the inventory, and a yes eats it" do
      run = traditional stocked([rotten], [Item.new(Kind::Dagger)])
      run.press "i", Play::FOOD_BAG_KEY.to_s, "a", "e"

      expect(run.text).to contain "Rotten food makes you sick."
      run.press "y"
      expect(run.game.player.food_bag.empty?).to be_true
      expect(run.turn).to eq 1
    end

    it "takes no turn on a no from the inventory" do
      run = traditional stocked([rotten], [Item.new(Kind::Dagger)])
      lines = run.log.size
      run.press "i", Play::FOOD_BAG_KEY.to_s, "a", "e"

      expect(run.text).to contain "Rotten food makes you sick."
      run.press "n"
      expect(run.game.player.food_bag.size).to eq 1
      expect(run.turn).to eq 0
      expect(run.log.size).to eq lines
    end

    it "does not ask for fresh or stale food" do
      stale = food Kind::Berries, age: keeps(Kind::Berries)
      expect(stale.freshness.stale?).to be_true

      [food(Kind::Berries), stale].each do |item|
        run = traditional stocked([item])
        run.press "E", "a", "e"

        expect(run.text).not_to contain "Rotten food makes you sick."
        expect(run.game.player.food_bag.empty?).to be_true
        expect(run.turn).to eq 1
      end
    end

    it "does not ask a full character, who is refused as before" do
      game = stocked([rotten])
      game.player.sustenance.hunger = 0
      run = traditional game
      run.press "E", "a", "e"

      expect(run.said).to eq "You are too full to eat."
      expect(run.turn).to eq 0
    end

    it "never eats rotten food on +" do
      run = traditional stocked([rotten])
      run.press "E"

      expect(run.menu.entries.find(&.key.==(Play::EAT_TURNING_KEY)).try(&.enabled)).to be_false
      run.press Play::EAT_TURNING_KEY.to_s
      expect(run.game.player.food_bag.size).to eq 1
      expect(run.turn).to eq 0
    end
  end

  describe "the inventory row it goes back to" do
    # A dagger in the pack, an apple and a loaf of bread loose in it, and
    # three rations in the bag.
    def mixed : Roguelike::Game
      stocked([food(Kind::Ration, 3)],
        [Item.new(Kind::Dagger), food(Kind::Apple), food(Kind::Bread)])
    end

    # The text of the highlighted row.
    def highlighted(run : Playing::Run) : String?
      run.menu.list.selected.try { |index| run.menu.entries[index]?.try(&.text) }
    end

    # Whether the inventory is up on its food page with the food bag row
    # highlighted.
    def on_bag_row?(run : Playing::Run) : Bool
      run.menu.showing? && run.menu.title == Play::INVENTORY &&
        run.menu.page_name == "food" && !!highlighted(run).try(&.includes?("food bag"))
    end

    # Opens the inventory, turns to the food page, steps down past the apple
    # and the bread to the food bag row, and opens the bag.
    def into_bag(run : Playing::Run) : Nil
      run.press "i", "Left", "Down", "Down"
      expect(on_bag_row? run).to be_true
      run.press "Enter"
      expect(run.menu.title.to_s).to start_with Play::FOOD_BAG
    end

    it "is the food bag row after Escape in the modern scheme" do
      run = modern mixed
      into_bag run
      run.press "Escape"

      expect(on_bag_row? run).to be_true
    end

    it "is the food bag row on the next opening after eating in the modern scheme" do
      run = modern mixed
      into_bag run
      run.press "Enter", "Enter"
      expect(run.turn).to eq 1
      expect(run.menu.showing?).to be_false

      run.press "i"
      expect(on_bag_row? run).to be_true
    end

    it "is the food bag row on the next opening after dropping in the modern scheme" do
      run = modern mixed
      into_bag run
      run.press "Enter", "Down", "Enter"
      expect(run.game.here.map &.kind).to eq [Kind::Ration]

      run.press "i"
      expect(on_bag_row? run).to be_true
    end

    it "is the food bag row on the next opening after eating what is about to turn" do
      berries = food(Kind::Berries, age: Roguelike::Food.facts(Kind::Berries).keeps - 10)
      run = modern stocked([berries], [food(Kind::Apple), food(Kind::Bread)])
      into_bag run
      run.press "Down", "Enter"
      expect(run.turn).to eq 1
      expect(run.menu.showing?).to be_false

      run.press "i"
      expect(on_bag_row? run).to be_true
    end

    it "is the food bag row on the next opening after the rot above it is dropped" do
      masses = Item.new Kind::PutridMass, blessing_known: true
      run = modern stocked([food(Kind::Ration)], [food(Kind::Apple), masses])
      into_bag run
      run.press "Down", "Down", "Enter"
      expect(run.game.player.inventory.size).to eq 1

      run.press "i"
      expect(on_bag_row? run).to be_true
    end

    it "is the food bag row when an empty bag closes itself in the modern scheme" do
      run = modern stocked([] of Item, [food(Kind::Apple), food(Kind::Bread)])
      run.press "i", "Left", "Down", "Down", "Enter"

      expect(run.game.log.lines.last).to contain "food bag is empty"
      expect(on_bag_row? run).to be_true
    end

    it "is the food bag row after Escape in the traditional scheme" do
      run = traditional mixed
      into_bag run
      run.press "Escape"

      expect(on_bag_row? run).to be_true
    end

    it "is the food bag row when an empty bag closes itself in the traditional scheme" do
      run = traditional stocked([] of Item, [food(Kind::Apple), food(Kind::Bread)])
      run.press "i", "Left", "Down", "Down", "Enter"

      expect(run.game.log.lines.last).to contain "food bag is empty"
      expect(on_bag_row? run).to be_true
    end

    it "is the item's own row after Escape from its actions in the traditional scheme" do
      run = traditional mixed
      run.press "i", "Left", "Down", "Enter"
      run.press "Escape"

      expect(run.menu.page_name).to eq "food"
      expect(highlighted run).to contain "bread"
    end

    it "is the row that took a dropped item's place in the modern scheme" do
      run = modern mixed
      run.press "i", "Left", "Down"
      expect(highlighted run).to contain "bread"
      run.press "Enter", "Enter"
      expect(run.game.here.map &.kind).to eq [Kind::Bread]

      run.press "i"
      expect(on_bag_row? run).to be_true
    end
  end
end
