require "../../spec_helper"

Spectator.describe "f and F with darts in the quiver" do
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Monster = Roguelike::Monster
  alias Options = Roguelike::Options
  alias Species = Roguelike::Species

  after_each do
    Options.current = nil
  end

  # A lit hall wider than a rock's reach. The character stands at the west
  # end.
  HALL = [
    "##########################",
    "#<.......................#",
    "#........................#",
    "##########################",
  ]

  HERE = {1, 1}

  # A run in *scheme* with *items* readied from `a` and *monsters* placed
  # after the readying.
  def hall(items : Array(Item), monsters : Array(Monster) = [] of Monster,
           scheme : Options::ControlScheme = Options::ControlScheme::Traditional) : Playing::Run
    chosen = Options.new
    chosen.control_scheme = scheme
    Options.current = chosen

    floor = Playing.daylight Roguelike::Floor.parse("hall", HALL)
    player = Roguelike::Player.new "hall", *HERE, hit_points: hp(500)
    items.each { |item| player.inventory.add item }
    game = Roguelike::Game.new Roguelike::World.new(Playing::SEED, {"hall" => floor}), player
    player.inventory.each do |letter, item|
      slot = Roguelike::Slot.for item
      player.equipment.put slot, letter if slot
    end
    monsters.each { |creature| floor.place creature }
    game.enroll

    run = Playing.open game
    run.play.refresh
    run.render
    run
  end

  def goblin(at : {Int32, Int32}) : Monster
    Monster.new Species::Goblin, at[0], at[1], "band-#{at[0]}", hit_points: hp(200)
  end

  def count(run : Playing::Run, kind : Kind) : Int32
    run.game.player.inventory.items.sum { |(_letter, item)| item.kind == kind ? item.count : 0 }
  end

  def thrown?(run : Playing::Run) : Bool
    run.game.events.any? { |event| event.is_a?(Roguelike::Event::Loosed) && event.thrown? }
  end

  it "aims a throw with f and throws a dart with Enter" do
    run = hall [Item.new(Kind::ShortSword), Item.new(Kind::Dart, count: 5)], [goblin({5, 1})]

    run.press "f"
    expect(run.play.aiming).to eq Roguelike::Ui::Aiming::Fire
    run.press "Enter"

    expect(count run, Kind::Dart).to eq 4
    expect(thrown? run).to be_true
    expect(run.game.player.wielded.try &.kind).to eq Kind::ShortSword
  end

  it "throws a dart at the nearest enemy with F" do
    run = hall [Item.new(Kind::Dart, count: 5)], [goblin({5, 1})]

    run.press "F"

    expect(count run, Kind::Dart).to eq 4
    expect(thrown? run).to be_true
  end

  it "says so when the only enemy is beyond a rock's reach" do
    run = hall [Item.new(Kind::Rock, count: 3)], [goblin({1 + Kind::Rock.reach + 3, 1})]
    before = run.turn

    run.press "F"

    expect(run.said).to eq "No enemy in sight is close enough to throw at."
    expect(count run, Kind::Rock).to eq 3
    expect(run.turn).to eq before
  end

  it "says what f needs with nothing in the quiver" do
    run = hall [Item.new(Kind::ShortSword)]

    run.press "f"

    expect(run.said).to eq "You have nothing readied to shoot or throw."
  end

  it "remembers a throw from the quiver for T" do
    run = hall [Item.new(Kind::Dart, count: 5)], [goblin({5, 1})],
      Options::ControlScheme::Modern

    run.press "F"
    expect(count run, Kind::Dart).to eq 4
    run.press "T"

    expect(run.menu.showing?).to be_false
    expect(count run, Kind::Dart).to eq 3
  end

  it "throws a dart with F in the modern scheme" do
    run = hall [Item.new(Kind::Dart, count: 5)], [goblin({5, 1})],
      Options::ControlScheme::Modern

    run.press "F"

    expect(thrown? run).to be_true
  end
end
