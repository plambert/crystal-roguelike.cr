require "../../spec_helper"

Spectator.describe "the pick-up menu and corpses" do
  alias Item = Roguelike::Item
  alias Kind = Roguelike::Kind
  alias Options = Roguelike::Options
  alias Sustenance = Roguelike::Sustenance

  HALL = [
    "############",
    "#<.........#",
    "#..........#",
    "############",
  ]

  after_each { Options.current = nil }

  # A game in a lit hall with the corpse of a *kind* underfoot and a
  # character *hunger* turns from their last meal. The food bag holds
  # *meat* pieces of fresh meat.
  def over_corpse(kind : Kind, hunger : Int32 = 2000, meat : Int32 = 0) : Roguelike::Game
    floor = Playing.daylight Roguelike::Floor.parse("hall", HALL)
    player = Roguelike::Player.new floor.id, 1, 1
    player.sustenance.hunger = hunger
    if meat > 0
      player.food_bag.add Item.new(Roguelike::ItemKind::FreshMeat, count: meat, blessing_known: true)
    end
    game = Roguelike::Game.new Roguelike::World.new(Playing::SEED, {floor.id => floor}), player
    game.floor.drop 1, 1, Roguelike::Game.remains_of(kind).first
    game.enroll
    game
  end

  # A game over an orc corpse that the character is not hungry enough to
  # eat, with a torch beside it, so the list has a row that can be chosen
  # and one that cannot.
  def corpse_and_torch : Roguelike::Game
    game = over_corpse(Kind::Orc)
    game.floor.drop 1, 1, Playing.torch
    game
  end

  # Presses *down* until the menu's highlight is on the row whose text ends
  # with *text*.
  def highlight(run : Playing::Run, text : String, down : String) : Nil
    wanted = run.menu.entries.index(&.text.ends_with?(text)) || raise "no row ends with #{text}"
    run.menu.entries.size.times do
      break if run.menu.list.selected == wanted

      run.press down
    end
    raise "the highlight did not reach #{text}" unless run.menu.list.selected == wanted
  end

  # The screen row that shows *text*, and the style of the cell *text*
  # starts in.
  def drawn(run : Playing::Run, text : String) : {String, TermBuf::Style}
    rows = run.rows
    y = rows.index(&.includes?(text)) || raise "no row shows #{text}"
    x = rows[y].index(text) || 0
    found = run.buffer.hit x, y
    raise "nothing is drawn at #{x},#{y}" unless found

    {rows[y], run.buffer.styles[found.cell.style]}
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

  # Pieces of fresh meat that leave the food bag room for one more.
  ROOM_FOR_ONE = Roguelike::FoodBag::LIMIT // 4 - 1

  # Pieces of fresh meat that fill the food bag.
  NO_ROOM = Roguelike::FoodBag::LIMIT // 4

  # What the game asks when the bag has room for one of a bear's two pieces.
  BEAR_QUESTION = "Your food bag has room for 1 of the 2 pieces of meat from the bear corpse. " \
                  "Cut it up and leave the rest on the floor?"

  describe "in the traditional scheme" do
    it "asks before cutting a corpse when the food bag has room for only some of its meat" do
      run = traditional over_corpse(Kind::Bear, meat: ROOM_FOR_ONE)
      run.press ","

      expect(run.prompt.asking?).to be_true
      expect(run.prompt.question).to eq BEAR_QUESTION
      expect(run.turn).to eq 0

      run.press "y"
      expect(run.game.player.food_bag.weight).to eq Roguelike::FoodBag::LIMIT
      expect(run.game.here.map &.kind).to eq [Roguelike::ItemKind::FreshMeat]
      expect(run.turn).to eq 1
    end

    it "leaves the corpse and spends no turn on no" do
      run = traditional over_corpse(Kind::Bear, meat: ROOM_FOR_ONE)
      run.press ",", "n"

      expect(run.game.here.map &.corpse?).to eq [true]
      expect(run.game.events.any?(Roguelike::Event::Butchered)).to be_false
      expect(run.turn).to eq 0
    end

    it "asks from the cut row of the menu while starving" do
      run = traditional over_corpse(Kind::Bear, Sustenance::Tuning::HUNGER_SEVERE, ROOM_FOR_ONE)
      run.press ",", "a"

      expect(run.prompt.question).to eq BEAR_QUESTION
      run.press "y"
      expect(run.game.here.map &.kind).to eq [Roguelike::ItemKind::FreshMeat]
    end

    it "says the food bag has no room and leaves the corpse without asking" do
      run = traditional over_corpse(Kind::Wolf, meat: NO_ROOM)
      run.press ","

      expect(run.prompt.asking?).to be_false
      expect(run.said).to eq "There is not enough room in your food bag for the meat from the wolf corpse."
      expect(run.game.here.map &.corpse?).to eq [true]
      expect(run.turn).to eq 0
    end

    it "shows a humanoid corpse as a dimmed row that says when it can be eaten" do
      run = traditional over_corpse(Kind::Orc)
      run.press ","

      expect(run.menu.showing?).to be_true
      expect(run.menu.title.to_s).to eq "Pick up what?"
      row = run.menu.entries.first
      expect(row.text).to end_with "orc corpse (eat when starving)"
      expect(row.enabled).to be_false

      run.press "a"
      expect(run.game.here.size).to eq 1
      expect(run.turn).to eq 0
    end

    it "eats a humanoid corpse from its row while starving" do
      run = traditional over_corpse(Kind::Orc, Sustenance::Tuning::HUNGER_SEVERE)
      run.press ","

      row = run.menu.entries.first
      expect(row.text).to end_with "orc corpse - eat some (starving!)"
      expect(row.enabled).to be_true

      run.press "a"
      expect(run.game.events.any?(Roguelike::Event::Ate)).to be_true
      expect(run.turn).to be > 0
    end

    it "still cuts a lone fresh beast corpse without a menu" do
      run = traditional over_corpse(Kind::Wolf)
      run.press ","

      expect(run.menu.showing?).to be_false
      expect(run.game.player.food_bag.items.map &.kind).to eq [Roguelike::ItemKind::FreshMeat]
    end

    it "offers to cut or eat a fresh beast corpse while starving" do
      run = traditional over_corpse(Kind::Wolf, Sustenance::Tuning::HUNGER_SEVERE)
      run.press ","

      texts = run.menu.entries.map &.text
      expect(texts.size).to eq 2
      expect(texts[0]).to end_with "wolf corpse"
      expect(texts[1]).to end_with "wolf corpse - eat some (starving!)"

      run.press "b"
      expect(run.game.events.any?(Roguelike::Event::Ate)).to be_true
      expect(run.game.player.food_bag.empty?).to be_true
    end

    it "marks a corpse of the character's own species as cannibalism" do
      game = over_corpse(Kind::Orc)
      game.player.species = "orc"
      run = traditional game
      run.press ","
      expect(run.menu.entries.first.text).to end_with "orc corpse (eat when starving) (cannibalism)"

      run.press "Escape"
      run.game.player.sustenance.hunger = Sustenance::Tuning::HUNGER_SEVERE
      run.press ","
      expect(run.menu.entries.first.text)
        .to end_with "orc corpse - eat some (starving!) (cannibalism)"
    end

    it "shows the highlight on a dimmed row" do
      run = traditional corpse_and_torch
      run.press ","
      highlight run, "orc corpse (eat when starving)", "Down"

      line, style = drawn run, "orc corpse"
      expect(line).to contain "\u27EA"
      expect(style).to eq Roguelike::Ui::Palette.dimmed_selected
    end

    it "does nothing on Enter on a dimmed row" do
      run = traditional corpse_and_torch
      run.press ","
      highlight run, "orc corpse (eat when starving)", "Down"
      run.press "Enter"

      expect(run.menu.showing?).to be_true
      expect(run.game.here.size).to eq 2
      expect(run.turn).to eq 0
    end

    it "draws a dimmed row in the dimmed menu color" do
      run = traditional over_corpse(Kind::Orc)
      run.press ","

      expect(run.menu.disabled_style).to eq Roguelike::Ui::Palette.dimmed
    end
  end

  describe "in the modern scheme" do
    it "shows a humanoid corpse as a dimmed target" do
      run = modern over_corpse(Kind::Orc)
      run.press "g"

      expect(run.menu.title.to_s).to contain "choose a target"
      row = run.menu.entries.first
      expect(row.text).to end_with "orc corpse (eat when starving)"
      expect(row.enabled).to be_false
    end

    it "shows the highlight on a dimmed target" do
      run = modern corpse_and_torch
      run.press "g"
      highlight run, "orc corpse (eat when starving)", "s"

      line, style = drawn run, "orc corpse"
      expect(line).to contain "\u27EA"
      expect(style).to eq Roguelike::Ui::Palette.dimmed_selected
    end

    it "does nothing on f on a dimmed target" do
      run = modern corpse_and_torch
      run.press "g"
      highlight run, "orc corpse (eat when starving)", "s"
      run.press "f"

      expect(run.menu.showing?).to be_true
      expect(run.game.here.size).to eq 2
      expect(run.turn).to eq 0
    end

    it "eats a corpse from its target while starving" do
      run = modern over_corpse(Kind::Wolf, Sustenance::Tuning::HUNGER_SEVERE)
      run.press "g"

      texts = run.menu.entries.map &.text
      expect(texts.size).to eq 2
      expect(texts[1]).to end_with "wolf corpse - eat some (starving!)"

      run.press "s", "f"
      expect(run.game.events.any?(Roguelike::Event::Ate)).to be_true
      expect(run.game.player.food_bag.empty?).to be_true
    end

    it "marks a corpse of the character's own species as cannibalism" do
      game = over_corpse(Kind::Orc, Sustenance::Tuning::HUNGER_SEVERE)
      game.player.species = "orc"
      run = modern game
      run.press "g"
      expect(run.menu.entries.first.text)
        .to end_with "orc corpse - eat some (starving!) (cannibalism)"
    end

    it "asks before cutting a corpse when the food bag has room for only some of its meat" do
      run = modern over_corpse(Kind::Bear, meat: ROOM_FOR_ONE)
      run.press "g"

      expect(run.prompt.question).to eq BEAR_QUESTION
      run.press "Left", "Enter"
      expect(run.game.here.map &.kind).to eq [Roguelike::ItemKind::FreshMeat]
      expect(run.turn).to eq 1
    end

    it "asks from the first target while starving, and leaves the corpse on no" do
      run = modern over_corpse(Kind::Bear, Sustenance::Tuning::HUNGER_SEVERE, ROOM_FOR_ONE)
      run.press "g", "f"

      expect(run.prompt.question).to eq BEAR_QUESTION
      run.press "Enter"
      expect(run.prompt.asking?).to be_false
      expect(run.game.here.map &.corpse?).to eq [true]
      expect(run.turn).to eq 0
    end

    it "cuts a fresh beast corpse from the first target while starving" do
      run = modern over_corpse(Kind::Wolf, Sustenance::Tuning::HUNGER_SEVERE)
      run.press "g", "f"

      expect(run.game.player.food_bag.items.map &.kind).to eq [Roguelike::ItemKind::FreshMeat]
    end
  end
end
