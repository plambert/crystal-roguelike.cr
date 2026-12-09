require "../../spec_helper"

Spectator.describe "what the rule under the map says during a travel" do
  alias Game = Roguelike::Game
  alias Play = Roguelike::Ui::Play
  alias Terrain = Roguelike::Terrain
  alias Verb = Roguelike::Ui::ContextVerb

  # A lit hall with the way up at the west end and the way down at the east.
  HALL = [
    "#################################",
    "#<.............................>#",
    "#################################",
  ]

  # Where the stairs down are on `HALL`.
  DOWN = {31, 1}

  # A run on `HALL` with the character on the up staircase, stepped on a
  # clock so the walk is still under way when the example reads the rule.
  def walking : Playing::Run
    floor = Roguelike::Floor.parse(Roguelike::World.id(1), HALL)
    Playing.daylight floor
    run = Playing.open Game.new(
      Roguelike::World.new(Playing::SEED, {floor.id => floor}),
      Roguelike::Player.new(floor.id, *Game.entrance(floor),
        hit_points: hp(40))), 60, 20, clock: true
    run.clear_monsters
    run
  end

  # Takes the walk under way to its end.
  def finish(run : Playing::Run) : Nil
    while run.play.walking?
      run.tick(Time::Span.zero)
    end
  end

  # The text on the rule under the map, without the rule.
  def rule_text(run : Playing::Run) : String
    box = run.screen.rule.rect
    run.row(box.y).ljust(box.right)[box.x...box.right].strip(" ─")
  end

  it "names the stairs down or up, and any other square as chosen" do
    expect(Play.walking_to Terrain::StairsDown).to eq "Walking to stairs down"
    expect(Play.walking_to Terrain::StairsUp).to eq "Walking to stairs up"
    expect(Play.walking_to Terrain::StoneFloor).to eq "Walking to chosen location"
    expect(Play.walking_to nil).to eq "Walking to chosen location"
  end

  it "names each errand by its menu row" do
    expect(Play.going_to Verb::Open).to eq "Going to open door"
    expect(Play.going_to Verb::Close).to eq "Going to close door"
    expect(Play.going_to Verb::Spike).to eq "Going to spike door"
    expect(Play.going_to Verb::Drink).to eq "Going to drink from fountain"
    expect(Play.going_to Verb::Fill).to eq "Going to fill waterskin"
    expect(Play.going_to Verb::PickUp, ["a dagger"]).to eq "Going to pick up a dagger"
    expect(Play.going_to Verb::PickUp, ["a dagger", "3 arrows"]).to eq "Going to pick up a dagger and more"
    expect(Play.going_to Verb::PickUp).to eq "Going to pick up items"
    expect(Play.going_to Verb::Descend).to eq "Walking to stairs down"
    expect(Play.going_to Verb::Ascend).to eq "Walking to stairs up"
    expect(Play.going_to Verb::Walk).to eq "Walking to chosen location"
  end

  it "says it is walking to the stairs down after > >" do
    run = walking

    run.press ">", ">"

    expect(run.play.walking?).to be_true
    expect(run.play.doing).to eq "Walking to stairs down"
    expect(rule_text run).to eq "Floor 1 - Walking to stairs down"
  end

  it "says it is walking to the stairs down from the modern stairs key" do
    run = walking

    run.play.modern_stair_down
    run.play.modern_stair_down

    expect(run.play.doing).to eq "Walking to stairs down"
  end

  it "says it is walking to the stairs up after < <" do
    run = walking
    run.press ">", ">"
    finish run

    run.press "<", "<"

    expect(run.play.walking?).to be_true
    expect(run.play.doing).to eq "Walking to stairs up"
  end

  it "says it is walking to a chosen location picked with the cursor" do
    run = walking

    run.press "_", "l", "l", "l", "Enter"

    expect(run.play.walking?).to be_true
    expect(run.play.doing).to eq "Walking to chosen location"
  end

  it "says it is walking to a chosen location picked with the mouse" do
    run = walking
    spot = run.map.screen_of(10, 1) || raise "not on the screen"

    run.click *spot
    run.click *spot

    expect(run.play.walking?).to be_true
    expect(run.play.doing).to eq "Walking to chosen location"
  end

  it "says the stairs when the mouse picks a staircase" do
    run = walking
    spot = run.map.screen_of(*DOWN) || raise "not on the screen"

    run.click *spot
    run.click *spot

    expect(run.play.doing).to eq "Walking to stairs down"
  end

  it "says nothing once the walk arrives" do
    run = walking
    run.press ">", ">"

    finish run

    expect(run.at).to eq DOWN
    expect(run.play.doing).to be_nil
    expect(rule_text run).to eq "Floor 1"
  end

  it "says nothing once a key stops the walk" do
    run = walking
    run.press ">", ">"

    run.press "."

    expect(run.play.walking?).to be_false
    expect(run.at).not_to eq DOWN
    expect(run.play.doing).to be_nil
    expect(rule_text run).to eq "Floor 1"
  end

  it "says nothing for a run in one direction" do
    run = walking

    run.press "G", "l"

    expect(run.play.walking?).to be_true
    expect(run.play.doing).to be_nil
  end
end
