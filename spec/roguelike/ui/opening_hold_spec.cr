require "../../spec_helper"

Spectator.describe "the opening of a new run" do
  alias Game = Roguelike::Game
  alias Placards = Roguelike::Ui::Placards

  # A run named *name* at the title screen, on a terminal *rows* tall.
  def named_at_title(name : String, columns : Int32 = 80, rows : Int32 = 24) : Playing::Run
    run = Playing.open columns: columns, rows: rows, title: true
    run.press Placards::NEW_KEY.to_s
    run.type name
    run.press "Enter"
    run
  end

  # A run named *name* the way `--name` names one, with no title screen.
  def named_directly(name : String) : Playing::Run
    run = Playing.open
    run.play.play_as name
    run.render
    run
  end

  it "reads the dungeon line, the name, then the kit and the keys" do
    run = named_at_title "Sparky"

    expect(run.log).to eq [
      Game.arrival(run.game.world),
      "Sparky enters the dungeon.",
      "You are in a dungeon with a short sword, leather armor and a lit torch.",
      "You carry three spikes and a potion of minor healing. Press ? for the keys.",
    ]
  end

  describe "at 80 by 24" do
    it "starts on the first row of the opening and holds from the title screen" do
      run = named_at_title "Sparky"

      expect(run.play.log_held?).to be_true
      expect(run.pager.showing.first).to start_with "After many adventures"
      expect(run.text).to contain Roguelike::Ui::Play::LOG_HOLD_STATUS
    end

    it "starts on the first row of the opening and holds when named directly" do
      run = named_directly "Sparky"

      expect(run.play.log_held?).to be_true
      expect(run.pager.showing.first).to start_with "After many adventures"
    end

    it "does nothing with a key pressed during the hold" do
      run = named_at_title "Sparky"
      at = run.at

      run.press "l"

      expect(run.turn).to eq 0
      expect(run.at).to eq at
      expect(run.play.log_held?).to be_true
    end

    it "lets go once Space has paged to the end, with the keys line in view" do
      run = named_at_title "Sparky"

      10.times { run.press "Space" if run.play.log_held? }

      expect(run.play.log_held?).to be_false
      expect(run.pager.newer).to eq 0
      expect(run.text).to contain "Press ? for the keys."
      expect(run.text).not_to contain Roguelike::Ui::Play::LOG_HOLD_STATUS

      at = run.at
      run.press "l"
      expect(run.at).not_to eq at
    end
  end

  it "does not hold on a terminal large enough for the opening" do
    run = named_at_title "Sparky", columns: 200, rows: 50

    expect(run.play.log_held?).to be_false
    expect(run.pager.newer).to eq 0
    expect(run.pager.showing.first).to start_with "After many adventures"
  end

  it "does not hold for a loaded run" do
    store = Playing.store
    saved = Game.dug Roguelike::Rng.new(Playing::SEED)
    saved.player.name = "Keeper"
    store.write saved, send: false

    run = Playing.open store: store
    run.play.play_as "Keeper"
    run.render

    expect(run.said).to contain "Welcome back, Keeper."
    expect(run.play.log_held?).to be_false
  end
end
