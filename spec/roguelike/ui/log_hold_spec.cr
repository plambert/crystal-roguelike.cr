require "../../spec_helper"

Spectator.describe "holding commands while the log has lines to read" do
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Palette = Roguelike::Ui::Palette
  alias Play = Roguelike::Ui::Play

  after_each { Roguelike::Options.current = nil }

  # A food that turns *left* turns from now.
  def turning(kind : Kind, left : Int32) : Item
    Item.new kind, blessing_known: true, age: Roguelike::Food.facts(kind).keeps - left
  end

  # A hungry character at the west end of a lit, empty hall, with three
  # foods about to turn, played with the classic controls or the *modern*
  # ones.
  def hall(modern : Bool = false, motion : Bool = false) : Playing::Run
    rows = [
      "############",
      "#<.........#",
      "#..........#",
      "############",
    ]
    floor = Playing.daylight Roguelike::Floor.parse("hall", rows)
    player = Roguelike::Player.new floor.id, 1, 1
    player.sustenance.hunger = 2000
    [turning(Kind::Berries, 10), turning(Kind::Bread, 100), turning(Kind::Apple, 50)].each do |item|
      player.food_bag.add item
    end
    options = Roguelike::Options.new
    options.control_scheme = Roguelike::Options::ControlScheme::Modern if modern
    Roguelike::Options.current = options
    game = Roguelike::Game.new(Roguelike::World.new(Playing::SEED, {floor.id => floor}), player)
    Playing.open game, clock: motion, motion: motion
  end

  # Eats everything in the food bag that is about to turn. It takes three
  # turns and writes more lines than the log pane shows.
  def eat_turning(run : Playing::Run) : Nil
    run.press "E", "+"
  end

  # Presses *key* until the hold ends. Answers how many presses that took.
  def read_log(run : Playing::Run, key : String = "Space") : Int32
    presses = 0
    while run.play.log_held? && presses < 20
      run.press key
      presses += 1
    end
    presses
  end

  # The rule under the map.
  def rule(run : Playing::Run) : String
    run.rows.find(&.includes?("───")) || ""
  end

  it "holds after a command that writes more than the pane shows" do
    run = hall
    eat_turning run

    expect(run.pager.newer).to be > 0
    expect(run.play.log_held?).to be_true
    expect(rule run).to contain Play::LOG_HOLD_STATUS
  end

  it "holds a movement key, and the character stays where they are" do
    run = hall
    eat_turning run
    turn = run.turn
    start = run.at

    run.press "l"

    expect(run.at).to eq start
    expect(run.turn).to eq turn
    expect(run.play.log_held?).to be_true
  end

  it "holds a click on the map" do
    run = hall
    eat_turning run
    start = run.at

    run.click_map start[0] + 3, start[1]

    expect(run.at).to eq start
    expect(run.play.walking?).to be_false
  end

  it "shows the badge in its swapped colors after a held key with motion off" do
    run = hall
    eat_turning run

    expect(run.pager.badge_style).to eq Palette.newer_badge

    run.press "l"

    expect(run.pager.badge_style).to eq Palette.newer_badge_flash
  end

  it "flashes the badge and puts it back with motion on" do
    run = hall motion: true
    eat_turning run
    run.run_timers
    run.press "l"

    expect(run.pager.badge_style).to eq Palette.newer_badge_flash

    run.run_timers

    expect(run.pager.badge_style).to eq Palette.newer_badge
    expect(run.play.log_held?).to be_true
  end

  it "keeps the flash style apart from the resting one" do
    expect(Palette.newer_badge_flash.foreground).to eq Palette.newer_badge.background
    expect(Palette.newer_badge_flash.background).to eq Palette.newer_badge.foreground
  end

  it "pages with Space, and the last page ends the hold" do
    run = hall
    eat_turning run
    turn = run.turn
    start = run.at

    expect(read_log run).to be > 0
    expect(run.pager.newer).to eq 0
    expect(run.turn).to eq turn
    expect(run.at).to eq start
    expect(rule run).not_to contain Play::LOG_HOLD_STATUS
    expect(run.pager.badge_style).to eq Palette.newer_badge

    run.press "l"

    expect(run.at).to eq({start[0] + 1, start[1]})
  end

  it "ends the hold when End takes the focused log to its newest line" do
    run = hall
    eat_turning run
    start = run.at

    run.press "Tab", "Tab"
    expect(run.play.ring.current.log?).to be_true
    run.press "End"

    expect(run.play.log_held?).to be_false

    run.press "Escape", "l"

    expect(run.at).to eq({start[0] + 1, start[1]})
  end

  it "does not hold after the log is scrolled back by hand" do
    run = hall
    3.times do |round|
      3.times { |number| run.game.log.add "Round #{round} line #{number}." }
      run.play.refresh
      run.render
    end
    start = run.at

    expect(run.play.log_held?).to be_false

    run.press "Tab", "Tab", "PageUp"

    expect(run.pager.newer).to be > 0
    expect(run.play.log_held?).to be_false

    run.press "Escape", "l"

    expect(run.at).to eq({start[0] + 1, start[1]})
  end

  it "does not hold after a command that fits in the pane" do
    run = hall
    run.press "."

    expect(run.play.log_held?).to be_false

    start = run.at
    run.press "l"

    expect(run.at).to eq({start[0] + 1, start[1]})
  end

  describe "with the modern controls" do
    # Writes more lines than the pane shows, as one command does.
    def overflow(run : Playing::Run) : Nil
      8.times { |number| run.game.log.add "Something number #{number} happened." }
      run.play.refresh
      run.render
    end

    it "holds a movement key and says how to continue" do
      run = hall modern: true
      overflow run
      start = run.at

      run.press "d"

      expect(run.at).to eq start
      expect(rule run).to contain Play::LOG_HOLD_STATUS
      expect(run.pager.badge_style).to eq Palette.newer_badge_flash
    end

    it "pages with Space, and the last page ends the hold" do
      run = hall modern: true
      overflow run
      start = run.at

      read_log run
      run.press "d"

      expect(run.at).to eq({start[0] + 1, start[1]})
    end

    it "scrolls the focused log with s" do
      run = hall modern: true
      overflow run

      run.press "Tab", "Tab"
      expect(run.play.ring.current.log?).to be_true
      read_log run, "s"

      expect(run.pager.newer).to eq 0
    end
  end
end
