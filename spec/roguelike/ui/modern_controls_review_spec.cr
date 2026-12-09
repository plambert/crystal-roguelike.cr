require "../../spec_helper"

Spectator.describe "modern controls reviewed interaction flows" do
  alias Command = Roguelike::Ui::Command
  alias Commands = Roguelike::Ui::Commands
  alias Context = Roguelike::Ui::CommandContext
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Options = Roguelike::Options

  after_each do
    Options.current = nil
    Roguelike::Ui::Motion.on = false
  end

  def options : Options
    found = Options.new
    found.control_scheme = Options::ControlScheme::Modern
    Options.current = found
    found
  end

  def state_root : Path
    Path[File.tempname("modern-controls-review", nil)].tap do |path|
      at_exit { FileUtils.rm_rf path.to_s }
    end
  end

  def run_with(items : Array(Item) = [] of Item,
               rows : Array(String) = ["#####", "#...#", "#...#", "#...#", "#####"],
               notes : Array(Roguelike::WhatsNew::Section) = [] of Roguelike::WhatsNew::Section,
               scheme : Options::ControlScheme = Options::ControlScheme::Modern) : Playing::Run
    chosen = options
    chosen.control_scheme = scheme
    floor = Playing.daylight Roguelike::Floor.parse("review", rows)
    player = Roguelike::Player.new("review", 2, 2, hit_points: hp(40))
    items.each { |item| player.inventory.add item }
    game = Game.new Roguelike::World.new(Playing::SEED, {"review" => floor}), player
    run = Playing.open game, news: notes
    run.play.options_screen.root = state_root
    run
  end

  def choose_command(run : Playing::Run, label : String) : Nil
    run.press "r"
    menu = run.menu
    index : Int32? = nil
    Math.max(menu.pages.size, 1).times do
      index = menu.entries.index { |entry| entry.text.split(" — ", 2).first == label }
      break if index
      run.press "d"
    end
    wanted = index || raise "No command named #{label}"
    selected = menu.selected_index || 0
    while selected < wanted
      run.press "s"
      selected += 1
    end
    while selected > wanted
      run.press "w"
      selected -= 1
    end
    run.press "f"
  end

  def fully_equipped : Playing::Run
    run = run_with [
      Item.new(Kind::Dagger, blessing: Roguelike::Blessing::Blessed, blessing_known: true),
      Item.new(Kind::Bow), Item.new(Kind::Arrow, count: 5), Item.new(Kind::Cap),
      Item.new(Kind::LeatherArmor), Item.new(Kind::Gloves), Item.new(Kind::Boots),
      Item.new(Kind::Shield), Item.new(Kind::Dagger, quality: Roguelike::Ratio.new(2000)),
      Item.new(Kind::Torch, lit: true),
    ]
    run.game.player.inventory.each do |letter, item|
      next unless item.quality.zero?
      if slot = Roguelike::Slot.for(item)
        run.game.player.equipment.put slot, letter
      end
    end
    run.play.refresh
    run
  end

  it "uses the current equipment and blessing marks in every item target list" do
    {"Equip" => Command::Equip, "Remove equipment" => Command::Remove,
     "Drop" => Command::Drop, "Throw" => Command::Throw}.each do |label, command|
      run = fully_equipped
      targets = Commands.targets command, Context.new(run.game)
      choose_command run, label

      expect(run.menu.entries.size).to eq targets.size
      run.menu.entries.zip(targets).each do |entry, target|
        item = run.game.player.inventory.items.find { |held| held[1].id == target.item_id }
        held = item || raise "No carried item for target"
        slot = run.game.slot_of held[0]
        expected_tail = Roguelike::Ui::Play.tail_of held[1], slot
        expected_mark = Roguelike::Ui::Palette.blessing held[1]
        expect(entry.tail).to eq expected_tail.try(&.glyph)
        expect(entry.tail_style).to eq expected_tail.try(&.style)
        expect(entry.mark).to eq expected_mark.try(&.glyph)
        expect(entry.mark_style).to eq expected_mark.try(&.style)
      end
      expect(run.turn).to eq 0
    end
  end

  it "includes equipment marks in the traditional Apply menu" do
    run = run_with [Item.new(Kind::Torch, lit: true), Item.new(Kind::Candle)],
      scheme: Options::ControlScheme::Traditional
    torch = run.game.player.inventory.entries.find(&.[1].kind.torch?)
    letter = (torch || raise "No torch")[0]
    run.game.player.equipment.put Roguelike::Slot::Melee, letter
    run.play.refresh
    run.press "a"

    entry = run.menu.entries.find(&.text.includes?("torch")) || raise "No torch row"
    icon = Roguelike::Ui::Palette.slot Roguelike::Slot::Melee
    expect(entry.tail).to eq icon.glyph
    expect(entry.tail_style).to eq icon.style
    expect(run.turn).to eq 0
  end

  it "picks up a single item with g without asking for a target" do
    run = run_with
    run.game.floor.drop 2, 2, Item.new(Kind::Dagger)
    run.game.enroll
    run.play.refresh
    run.press "g"

    expect(run.game.here).to be_empty
    expect(run.game.player.inventory.size).to eq 1
    expect(run.menu.showing?).to be_false
    expect(run.turn).to eq 1
  end

  it "uses a value-based floor picker for g even with more than 52 items" do
    run = run_with
    60.times { |level| run.game.floor.drop 2, 2, Item.new(Kind::Dagger, level: level + 1) }
    run.game.enroll
    run.play.refresh
    run.press "g"

    expect(run.menu.entries.size).to eq 60
    expect(run.turn).to eq 0
    run.press "End", "f"
    expect(run.game.player.inventory.entries.first[1].level).to eq 60
    expect(run.game.here.size).to eq 59
    expect(run.turn).to eq 1
  end

  it "does not let g pick up items through an inventory menu" do
    run = run_with [Item.new(Kind::Dagger)]
    run.game.floor.drop 2, 2, Item.new(Kind::HealingPotion)
    run.game.enroll
    run.play.refresh
    run.press "i", "g"

    expect(run.menu.showing?).to be_true
    expect(run.game.here.size).to eq 1
    expect(run.turn).to eq 0
  end

  it "uses horizontal keys for the modern play-again choices" do
    [{40, 16}, {80, 24}].each do |columns, rows|
      options
      run = Playing.open Game.start(Roguelike::Rng.new(Playing::SEED)), columns, rows
      run.game.perform Roguelike::Action::Ascend.new
      run.play.refresh
      expect(run.text).to contain "A/D"
      expect(run.placard.offering).to contain "[ Quit ]"
      run.press "a"
      expect(run.placard.offering).to contain "[ Play again ]"
      run.press "d"
      expect(run.placard.offering).to contain "[ Quit ]"
      run.press "Left"
      expect(run.placard.offering).to contain "[ Play again ]"
      run.press "Right", "w", "s"
      expect(run.placard.offering).to contain "[ Quit ]"
      run.press "f"
      expect(run.play.finished?).to be_true
      expect(run.play.again?).to be_false
    end
  end

  it "shows the complete quantity of a perceived inventory group" do
    run = run_with [
      Item.new(Kind::Arrow, count: 4, blessing: Roguelike::Blessing::Cursed),
      Item.new(Kind::Arrow, count: 7),
    ]
    expect(run.game.player.inventory.size).to eq 1
    run.press "i"

    expect(run.menu.entries.any? { |entry| entry.text.includes?("11") && entry.text.includes?("arrow") })
      .to be_true
  end

  it "shows details for the highlighted inventory item" do
    run = run_with [Item.new(Kind::Dagger)]
    run.press "i"

    expect(run.play.tooltip.showing?).to be_true
    expect(run.text).to contain "weight"
    expect(run.turn).to eq 0
  end

  it "includes the count or singular article in item target names" do
    {1, 3}.each do |count|
      run = run_with [Item.new(Kind::MinorHealingPotion, count: count)]
      run.game.lore.learn Kind::MinorHealingPotion
      choose_command run, "Drink a potion"

      expected = count == 1 ? "a potion of minor healing" : "3 potions of minor healing"
      expect(run.menu.entries.first.text).to eq expected
      expect(run.turn).to eq 0
    end
  end

  it "counts all hidden stacks in an item target group" do
    run = run_with [
      Item.new(Kind::MinorHealingPotion, count: 2, blessing: Roguelike::Blessing::Blessed),
      Item.new(Kind::MinorHealingPotion, count: 5),
    ]
    run.game.lore.learn Kind::MinorHealingPotion
    choose_command run, "Drink a potion"

    expect(run.menu.entries.size).to eq 1
    expect(run.menu.entries.first.text).to eq "7 potions of minor healing"
    expect(run.turn).to eq 0
  end

  it "keeps rest and pickup first in their categories when available" do
    run = run_with
    run.game.player.hurt(run.game.player.hit_points - hp(1))
    run.game.floor.drop 2, 2, Item.new(Kind::Dagger)
    run.game.enroll
    run.play.refresh

    {"r", "f"}.each do |key|
      run.press key
      time = run.menu.pages.find { |page| page[0] == "Time" } || raise "No Time category"
      items = run.menu.pages.find { |page| page[0] == "Items" } || raise "No Items category"
      expect(time[1].map(&.text.split(" — ", 2).first)).to eq ["Rest", "Wait"]
      expect(items[1].first.text).to start_with "Pick up"
      run.press "Escape"
    end

    empty = run_with
    empty.press "f"
    time = empty.menu.pages.find { |page| page[0] == "Time" } || raise "No Time category"
    items = empty.menu.pages.find { |page| page[0] == "Items" } || raise "No Items category"
    expect(time[1].map(&.text.split(" — ", 2).first)).to eq ["Wait"]
    expect(items[1].first.text).to start_with "Inventory"
  end

  it "spikes the selected doorway rather than the first doorway" do
    run = run_with [Item.new(Kind::Spike, count: 3)],
      ["#####", "#.+.#", "#..+#", "#...#", "#####"]
    targets = Commands.targets(Command::SpikeDoor, Context.new(run.game))
    expect(targets.size).to eq 2
    selected = targets.size - 1
    wanted = targets.last.coordinate || raise "No selected doorway"
    other = targets.first.coordinate || raise "No other doorway"
    choose_command run, "Spike door"
    labels = run.menu.entries.map(&.text)
    selected.times { run.press "s" }
    run.press "f"

    expect(run.game.floor.spiked?(wanted[0], wanted[1])).to be_true
    expect(run.game.floor.spiked?(other[0], other[1])).to be_false
    expect(labels.uniq.size).to eq 2
    expect(run.turn).to eq 1
  end

  it "opens the color editor directly from its catalog command" do
    run = run_with
    choose_command run, "Color theme"

    expect(run.play.options_screen.theme_editor.showing?).to be_true
    expect(run.turn).to eq 0
  end

  it "does not open the new-character title after closing in-game news" do
    notes = Roguelike::WhatsNew.sections "## [0.7.0] - 2026-10-28\n\nReview notes.\n"
    run = run_with notes: notes
    choose_command run, "What is new"
    run.press "Escape"

    expect(run.menu.entries.any? { |entry| entry.text == "new character" }).to be_false
    expect(run.menu.title).to eq "Action catalog"
    expect(run.game.outcome.playing?).to be_true
    expect(run.turn).to eq 0
  end

  it "activates an options row with f without stealing text input" do
    run = run_with
    chosen = Options.current || raise "No options"
    run.play.show_options
    run.render
    expect(run.play.options_screen.focused_row.try(&.key)).to eq "motion"
    run.press "f"

    expect(chosen.motion?).to be_false
    expect(run.turn).to eq 0
  end

  it "keeps the catalog selection under options, theme, history, and help" do
    notes = Roguelike::WhatsNew.sections "## [0.7.0] - 2026-10-28\n\nReview notes.\n"
    run = run_with notes: notes

    choose_command run, "Options"
    run.press "F1", "Escape"
    expect(run.play.options_screen.showing?).to be_true
    run.press "Escape"
    expect(run.menu.title).to eq "Action catalog"
    expect(run.menu.entries[run.menu.selected_index || 0].text).to start_with "Options"

    run.press "Escape"
    choose_command run, "Color theme"
    run.press "F1", "Escape"
    expect(run.play.options_screen.theme_editor.showing?).to be_true
    run.press "Escape"
    expect(run.menu.title).to eq "Action catalog"
    expect(run.menu.entries[run.menu.selected_index || 0].text).to start_with "Color theme"

    run.press "Escape"
    choose_command run, "Message history"
    expect(run.play.history.showing?).to be_true
    run.press "Escape"
    expect(run.menu.title).to eq "Action catalog"

    run.press "Escape"
    choose_command run, "Help"
    run.press "Escape"
    expect(run.menu.title).to eq "Action catalog"
    expect(run.menu.entries[run.menu.selected_index || 0].text).to start_with "Help"
    expect(run.turn).to eq 0
  end

  it "remembers the inventory page and highlighted item when reopened" do
    run = run_with [Item.new(Kind::Dagger), Item.new(Kind::HealingPotion)]
    run.press "i", "d"
    expect(run.menu.page_name).to eq "weapons"
    run.press "Escape", "i"

    expect(run.menu.page_name).to eq "weapons"
    expect(run.menu.entries.any?(&.text.includes?("dagger"))).to be_true
    expect(run.play.tooltip.showing?).to be_true
  end

  it "lets f type into a modern text field" do
    run = run_with
    run.play.show_options
    run.render
    run.press "End"
    form = run.play.options_screen.form
    before = form["name"].to_s
    expect(run.play.options_screen.focused_row.try(&.key)).to eq "name"
    run.press "f"

    expect(form["name"]).to eq "#{before}f"
    expect(run.turn).to eq 0
  end

  it "resets a selected theme color from its modern action row" do
    theme = Roguelike::Ui::Theme.current
    begin
      Roguelike::Ui::Theme.current = Roguelike::Ui::Theme::DEFAULT.with(
        "granite", TermBuf::Color.rgb(1, 2, 3))
      run = run_with
      run.play.show_options
      run.play.options_screen.show_theme_editor run.session.app
      run.render
      editor = run.play.options_screen.theme_editor
      run.press "d", "d"
      expect(editor.focused_row.try &.key).to eq "granite"
      run.press "f"
      expect(editor.picking?).to be_true
      run.press "Escape"
      run.press "s", "f"

      expect(Roguelike::Ui::Theme.current.granite).to eq Roguelike::Ui::Theme::DEFAULT.granite
    ensure
      Roguelike::Ui::Theme.current = theme
    end
  end

  it "keeps end-screen choices visible at the minimum terminal size" do
    options
    run = Playing.open Game.start(Roguelike::Rng.new(Playing::SEED)), 40, 16
    run.game.perform Roguelike::Action::Ascend.new
    run.play.refresh
    drawn = run.text

    expect(drawn).to contain "Play again"
    expect(drawn).to contain "[ Quit ]"
    expect(run.play.finished?).to be_false
    run.press "f"
    expect(run.play.finished?).to be_true
  end

  it "restores traditional title shortcuts after using the shared catalog" do
    chosen = options
    chosen.control_scheme = Options::ControlScheme::Traditional
    run = Playing.open
    run.press "F2", "Escape"
    run.play.show_title
    run.press "a"

    expect(run.entry.asking?).to be_true
    expect(run.menu.showing?).to be_false
    expect(run.game.turn).to eq 0
  end

  it "keeps empty-target feedback readable at 40 columns" do
    options
    floor = Playing.daylight Roguelike::Floor.parse("compact", ["#####", "#...#", "#...#", "#####"])
    game = Game.new Roguelike::World.new(Playing::SEED, {floor.id => floor}),
      Roguelike::Player.new(floor.id, 2, 1)
    run = Playing.open game, 40, 16
    choose_command run, "Read a scroll"

    expect(run.text).to contain "You have nothing to read."
    expect(run.text).to contain "Escape goes back."
    expect(run.turn).to eq 0
  end

  it "returns from catalog inventory to the catalog that opened it" do
    run = run_with [Item.new(Kind::Dagger)]
    choose_command run, "Inventory"
    expect(run.menu.title).to eq "Inventory"
    run.press "Escape"

    expect(run.menu.showing?).to be_true
    expect(run.menu.title).to eq "Action catalog"
    expect(run.turn).to eq 0
  end

  def combat_page(run : Playing::Run, key : String) : Array(String)
    run.press key
    page = run.menu.pages.find { |found| found[0] == "Combat" } || raise "No Combat category"
    page[1].map(&.text.split(" — ", 2).first)
  end

  def turn_to_page(run : Playing::Run, name : String) : Nil
    run.menu.pages.size.times do
      break if run.menu.page_name == name
      run.press "d"
    end
    expect(run.menu.page_name).to eq name
  end

  def archer_with_darts(darts : Int32 = 4) : Playing::Run
    run = run_with [Item.new(Kind::Bow), Item.new(Kind::Arrow, count: 5), Item.new(Kind::Dart, count: darts)],
      ["#######", "#.....#", "#.....#", "#.....#", "#######"]
    run.game.player.inventory.each do |letter, item|
      slot = Roguelike::Slot.for(item)
      run.game.player.equipment.put slot, letter if slot && !item.kind.dart?
    end
    run.game.floor.place Roguelike::Monster.new(Roguelike::Species::Goblin, 5, 2, "review-test",
      hit_points: hp(200))
    run.game.enroll
    run.play.refresh
    run.render
    run
  end

  it "lists Throw on the Combat page after the two Fire rows in the catalog" do
    run = run_with

    expect(combat_page(run, "r")).to eq ["Fire", "Fire at nearest enemy", "Throw", "Throw at nearest enemy"]
  end

  it "offers Throw on the Combat page with an enemy in sight and a dart carried" do
    run = archer_with_darts

    expect(combat_page(run, "f")).to eq ["Fire", "Fire at nearest enemy", "Throw", "Throw at nearest enemy"]
    items = run.menu.pages.find { |page| page[0] == "Items" } || raise "No Items category"
    expect(items[1].map(&.text.split(" — ", 2).first)).to contain "Throw"
  end

  it "keeps the empty Combat page for a character with nothing to throw" do
    run = run_with

    expect(combat_page(run, "f")).to eq ["No actions in this category"]
  end

  it "throws the same way from the Combat page as from the Items page" do
    runs = {"Items", "Combat"}.map do |name|
      run = archer_with_darts
      run.press "f"
      turn_to_page run, name
      index = run.menu.entries.index(&.text.starts_with?("Throw — "))
      wanted = index || raise "No Throw on #{name}"
      (wanted - (run.menu.selected_index || 0)).times { run.press "s" }
      run.press "f"
      {run, run.menu.title, run.menu.entries.map(&.text)}
    end

    expect(runs[1][1]).to eq runs[0][1]
    expect(runs[1][2]).to eq runs[0][2]
    runs.each(&.[0].press("f", "f"))
    expect(runs[0][0].turn).to be > 0
    expect(runs[1][0].game.fingerprint).to eq runs[0][0].game.fingerprint
  end

  def darts_left(run : Playing::Run) : Int32
    run.game.player.inventory.items.sum { |(_letter, item)| item.kind.dart? ? item.count : 0 }
  end

  def pick_entry(run : Playing::Run, word : String) : Nil
    index = run.menu.entries.index(&.text.includes?(word))
    wanted = index || raise "No entry for #{word}"
    (wanted - (run.menu.selected_index || 0)).times { run.press "s" }
    run.press "f"
  end

  it "opens the Throw item list from t and aims the chosen item" do
    menu = archer_with_darts
    choose_command menu, "Throw"
    run = archer_with_darts
    run.press "t"

    expect(run.menu.title).to eq menu.menu.title
    expect(run.menu.entries.map(&.text)).to eq menu.menu.entries.map(&.text)
    pick_entry run, "dart"
    expect(run.play.aiming.try(&.throw?)).to be_true
    expect(run.turn).to eq 0
  end

  it "throws the remembered item at the nearest enemy from T with no list or cursor" do
    run = archer_with_darts
    run.press "t"
    pick_entry run, "dart"
    run.press "f"
    expect(darts_left(run)).to eq 3
    turn = run.turn

    run.press "T"

    expect(run.menu.showing?).to be_false
    expect(run.play.aiming).to be_nil
    expect(darts_left(run)).to eq 2
    expect(run.turn).to be > turn
  end

  it "asks what to throw from T when nothing has been thrown, then remembers it" do
    run = archer_with_darts
    run.press "T"

    expect(run.menu.title).to eq "Throw at nearest enemy — choose a target"
    expect(run.turn).to eq 0
    pick_entry run, "dart"
    expect(run.play.aiming).to be_nil
    expect(darts_left(run)).to eq 3

    run.press "T"
    expect(run.menu.showing?).to be_false
    expect(darts_left(run)).to eq 2
  end

  it "asks again from T once the remembered stack is gone, and finds a new one" do
    run = archer_with_darts 1
    run.press "T"
    pick_entry run, "dart"
    expect(darts_left(run)).to eq 0
    turn = run.turn

    run.press "T"
    expect(run.menu.title).to eq "Throw at nearest enemy — choose a target"
    expect(run.turn).to eq turn
    run.press "Escape"

    run.game.player.inventory.add Item.new(Kind::Dart, count: 2)
    run.game.enroll
    run.press "T"
    expect(run.menu.showing?).to be_false
    expect(darts_left(run)).to eq 1
  end

  it "says there is nothing to throw at from T and spends no turn" do
    run = run_with [Item.new(Kind::Dart, count: 4)]
    run.press "T"

    expect(run.menu.showing?).to be_false
    expect(run.said).to eq "There is nothing to throw at."
    expect(run.turn).to eq 0
    expect(darts_left(run)).to eq 4
  end

  it "throws at the nearest enemy from the menu's Throw at nearest enemy" do
    run = archer_with_darts
    choose_command run, "Throw at nearest enemy"
    pick_entry run, "dart"

    expect(run.menu.showing?).to be_false
    expect(run.play.aiming).to be_nil
    expect(darts_left(run)).to eq 3
  end

  def cursed_dagger_and_darts : Playing::Run
    dagger = Item.new(Kind::Dagger, blessing: Roguelike::Blessing::Cursed, blessing_known: true)
    run = run_with [dagger, Item.new(Kind::Dart, count: 4)],
      ["#######", "#.....#", "#.....#", "#.....#", "#######"]
    run.game.player.inventory.each do |letter, item|
      run.game.player.equipment.put Roguelike::Slot::Melee, letter if item.kind.dagger?
    end
    run.game.floor.place Roguelike::Monster.new(Roguelike::Species::Goblin, 4, 2, "review-test",
      hit_points: hp(200))
    run.game.enroll
    run.play.refresh
    run.render
    run
  end

  def daggers_left(run : Playing::Run) : Int32
    run.game.player.inventory.items.sum { |(_letter, item)| item.kind.dagger? ? item.count : 0 }
  end

  it "keeps the earlier memory when a throw is refused, and T throws the earlier item" do
    run = cursed_dagger_and_darts
    run.press "t"
    pick_entry run, "dart"
    run.press "f"
    expect(darts_left(run)).to eq 3

    run.press "t"
    pick_entry run, "dagger"
    run.press "f"
    expect(run.said).to start_with "You cannot let go of"
    expect(daggers_left(run)).to eq 1
    turn = run.turn

    run.press "T"
    expect(run.menu.showing?).to be_false
    expect(darts_left(run)).to eq 2
    expect(daggers_left(run)).to eq 1
    expect(run.turn).to be > turn
  end

  it "remembers nothing after a refused first throw, so T still asks" do
    arrows = Item.new(Kind::Arrow, count: 5, blessing: Roguelike::Blessing::Cursed, blessing_known: true)
    run = cursed_dagger_and_darts
    letter = run.game.player.inventory.add(arrows) || raise "No room for the arrows"
    run.game.player.equipment.put Roguelike::Slot::Quiver, letter
    run.game.enroll
    run.play.refresh

    run.press "T"
    pick_entry run, "arrow"
    expect(run.said).to start_with "You cannot let go of"
    expect(run.game.player.inventory[letter].try(&.count)).to eq 5

    run.press "T"
    expect(run.menu.showing?).to be_true
    expect(run.menu.title).to eq "Throw at nearest enemy — choose a target"
    run.press "Escape"
    expect(darts_left(run)).to eq 4
  end

  it "remembers a throw that went" do
    run = cursed_dagger_and_darts
    run.press "T"
    pick_entry run, "dart"
    expect(darts_left(run)).to eq 3

    run.press "T"
    expect(run.menu.showing?).to be_false
    expect(darts_left(run)).to eq 2
  end
end
