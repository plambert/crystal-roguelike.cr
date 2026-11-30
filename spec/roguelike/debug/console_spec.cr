require "../../spec_helper"
require "file_utils"
require "../../support/recording"

Spectator.describe Roguelike::Debug::Console do
  alias Blessing = Roguelike::Blessing
  alias Console = Roguelike::Debug::Console
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Monster = Roguelike::Monster
  alias Rng = Roguelike::Rng
  alias Species = Roguelike::Species
  alias Terrain = Roguelike::Terrain

  # The seed every example here runs on. A failure names a run somebody can
  # start.
  SEED = 20260914_u64

  # A game on one open room, and a console over it.
  def playing : {Game, Console}
    {Playing.field(20, 12, SEED), Console.new}
  end

  # What the console wrote after running each of *commands*.
  def after(*commands : String) : Array(String)
    game, console = playing
    commands.each { |line| console.run line, game }

    console.lines
  end

  # The last line the console wrote after running each of *commands*.
  def last(*commands : String) : String
    after(*commands).last
  end

  describe "#run" do
    it "echoes what was typed" do
      expect(after "help").to contain "> help"
    end

    it "does nothing at all with a blank line" do
      game, console = playing
      console.run "   ", game

      expect(console.lines).to be_empty
    end

    it "says so when the command is not one it has" do
      expect(last "trombone").to eq "no such command: trombone. Type help."
    end

    it "takes a command in any case" do
      expect(last "HELP").not_to contain "no such command"
    end
  end

  describe "help" do
    it "lists every command" do
      written = after "help"

      Console::TABLE.each do |command|
        expect(written.any? &.includes?(command.usage)).to be_true
      end
    end
  end

  describe "heal and hurt" do
    it "puts hit points back" do
      game, console = playing
      game.player.hurt hp(5)
      console.run "heal 3", game

      expect(console.lines.last).to contain "healed 3"
    end

    it "fills up when it is given no number" do
      game, console = playing
      game.player.hurt hp(5)
      console.run "heal", game

      expect(game.player.hit_points).to eq game.player.max_hit_points
    end

    it "takes hit points off" do
      game, console = playing
      before = game.player.hit_points
      console.run "hurt 4", game

      expect(game.player.hit_points).to eq before - hp(4)
    end

    # Ending a run belongs to the blow that killed the character. The console
    # deals no blows, so it stops at one hit point.
    it "leaves one hit point rather than killing" do
      game, console = playing
      console.run "hurt 1000", game

      expect(game.player.hit_points).to eq hp(1)
      expect(game.player.alive?).to be_true
    end

    it "says so when it was given no number to hurt for" do
      expect(last "hurt").to contain "how much"
    end
  end

  describe "spawn" do
    it "puts what it made in the pack" do
      game, console = playing
      console.run "spawn l3 bow", game

      carried = game.player.inventory.entries
      expect(carried.size).to eq 1
      expect(carried.first[1].kind).to eq Kind::Bow
      expect(carried.first[1].level).to eq 3
    end

    it "names the letter it went under" do
      expect(last "spawn bow").to eq "a - a bow (+1.0, ×1.0)"
    end

    it "says why it made nothing" do
      expect(last "spawn trombone").to contain "trombone"
    end

    it "counts gold rather than carrying it" do
      game, console = playing
      console.run "spawn 40 gold", game

      expect(game.player.gold).to eq 40
      expect(game.player.inventory).to be_empty
    end

    it "drops what it made when every letter is taken" do
      game, console = playing
      Roguelike::Inventory::LETTERS.each do |letter|
        game.player.inventory.slots[letter] =
          Roguelike::Inventory::Stack.of Item.new(Kind::Dagger)
      end

      console.run "spawn bow", game

      expect(console.lines.last).to contain "underfoot"
      expect(game.here.map &.kind).to eq [Kind::Bow]
    end

    # Nothing the console does rolls, so a run plays out the same way whether
    # or not it was opened.
    it "takes no turn and rolls nothing" do
      game, console = playing
      before = game.turn
      console.run "spawn 12 fine arrow", game

      expect(game.turn).to eq before
      expect(game.blows).to eq 0
      expect(game.uses).to eq 0
    end
  end

  describe "identify" do
    it "learns one carried kind" do
      game, console = playing
      game.player.inventory.add Item.new(Kind::HealingPotion)
      expect(game.lore.known? Kind::HealingPotion).to be_false

      console.run "identify a", game

      expect(game.lore.known? Kind::HealingPotion).to be_true
      expect(console.lines.last).to contain "potion of healing"
    end

    it "reveals the blessing of what it learned" do
      game, console = playing
      game.player.inventory.add Item.new(Kind::Dagger, blessing: Blessing::Cursed)
      console.run "identify a", game

      expect(game.player.inventory['a'].try &.blessing_known?).to be_true
    end

    it "learns a whole class at once" do
      game, console = playing
      console.run "identify potions", game

      expect(Kind.of_class(Roguelike::ItemClass::Potion).all? do |kind|
        game.lore.known? kind
      end).to be_true
    end

    it "learns every disguised class" do
      game, console = playing
      console.run "identify all", game

      expect(Kind.values.all? { |kind| game.lore.known? kind }).to be_true
    end

    it "says so when nothing is under the letter" do
      expect(last "identify z").to eq "nothing is under z."
    end

    it "says so when it was given no letter" do
      expect(last "identify").to contain "potions, scrolls, wands or all"
    end

    it "says so when it was given more than one letter" do
      expect(last "identify ab").to contain "one letter"
    end
  end

  describe "remove-curse" do
    it "takes the curse off one item" do
      game, console = playing
      game.player.inventory.add Item.new(Kind::Dagger, blessing: Blessing::Cursed)
      console.run "remove-curse a", game

      expect(game.player.inventory['a'].try &.cursed?).to be_false
    end

    it "says so when the item was not cursed" do
      game, console = playing
      game.player.inventory.add Item.new(Kind::Dagger)
      console.run "remove-curse a", game

      expect(console.lines.last).to eq "a was not cursed."
    end

    it "takes the curse off everything at once" do
      game, console = playing
      2.times { game.player.inventory.add Item.new(Kind::Dagger, blessing: Blessing::Cursed) }
      game.player.inventory.add Item.new(Kind::Bow)

      console.run "remove-curse all", game

      expect(console.lines.last).to eq "lifted 2 curses."
      expect(game.player.inventory.entries.any? { |_letter, item| item.cursed? }).to be_false
    end

    it "says so when nothing is under the letter" do
      expect(last "remove-curse z").to eq "nothing is under z."
    end
  end

  describe "kill" do
    it "takes the creature off the floor and awards its experience" do
      game, console = playing
      game.floor.place Monster.new(Species::Goblin, 3, 3, "band-one")
      before = game.player.experience

      console.run "kill 3,3", game

      expect(game.floor.monster 3, 3).to be_nil
      expect(game.player.experience).to be > before
      expect(console.lines.last).to eq "killed the goblin fighter."
    end

    it "takes a square written with a space" do
      game, console = playing
      game.floor.place Monster.new(Species::Goblin, 3, 3, "band-one")
      console.run "kill 3 3", game

      expect(game.floor.monster 3, 3).to be_nil
    end

    it "says so when nothing is standing there" do
      expect(last "kill 3,3").to eq "nothing is standing on 3,3."
    end

    it "says so when it was given no square" do
      expect(last "kill").to contain "as x,y"
    end
  end

  describe "inspect" do
    it "prints the character when it is given no square" do
      written = after "inspect"

      expect(written.any? &.includes?("hit points")).to be_true
      expect(written.any? &.includes?("carrying")).to be_true
    end

    it "prints the creature on a square" do
      game, console = playing
      creature = Monster.new Species::Orc, 3, 3, "band-one"
      creature.carry [Item.new(Kind::Dagger)]
      game.floor.place creature

      console.run "inspect 3,3", game

      expect(console.lines.any? &.includes?("orc at 3,3")).to be_true
      expect(console.lines.any? &.includes?("dagger")).to be_true
    end

    it "says so when nothing is standing there" do
      expect(last "inspect 3,3").to eq "nothing is standing on 3,3."
    end
  end

  describe "goto" do
    it "puts the character on the square" do
      game, console = playing
      console.run "goto 2,2", game

      expect(game.player.at).to eq({2, 2})
      expect(console.lines.last).to eq "moved to 2,2."
    end

    it "refuses a square off the floor" do
      game, console = playing
      before = game.player.at
      console.run "goto 400,400", game

      expect(game.player.at).to eq before
      expect(console.lines.last).to contain "off the floor"
    end

    it "refuses rock" do
      expect(last "goto 0,0").to contain "cannot be walked onto"
    end

    it "refuses a square a creature is standing on" do
      game, console = playing
      game.floor.place Monster.new(Species::Goblin, 3, 3, "band-one")
      console.run "goto 3,3", game

      expect(console.lines.last).to eq "the goblin fighter is standing there."
    end
  end

  describe "reveal" do
    it "remembers every square of the floor" do
      game, console = playing
      expect(game.player.knowledge.size).to be < game.floor.columns * game.floor.rows

      console.run "reveal", game

      expect(game.player.knowledge.size).to eq game.floor.columns * game.floor.rows
    end
  end

  describe "max-columns and max-rows" do
    it "set the cap and say what it is" do
      game, console = playing
      cap = Roguelike::SizeCap.new
      console.size_cap = cap

      console.run "max-columns 60", game
      expect(cap.columns).to eq 60
      expect(console.lines.last).to eq "max-columns is 60."

      console.run "max-rows 20", game
      expect(cap.rows).to eq 20
      expect(console.lines.last).to eq "max-rows is 20."
    end

    it "clear the cap with off or zero" do
      game, console = playing
      cap = Roguelike::SizeCap.new 60, 20
      console.size_cap = cap

      console.run "max-columns off", game
      console.run "max-rows 0", game

      expect(cap.columns).to be_nil
      expect(cap.rows).to be_nil
      expect(console.lines.last).to eq "max-rows is none."
    end

    it "tells the owner each time a cap changes" do
      game, console = playing
      cap = Roguelike::SizeCap.new
      changes = 0
      cap.on_change = -> { changes += 1; nil }
      console.size_cap = cap

      console.run "max-columns 60", game
      console.run "max-rows off", game
      console.run "max-rows", game

      expect(changes).to eq 2
    end

    it "refuse something that is not a number" do
      game, console = playing
      console.size_cap = Roguelike::SizeCap.new

      console.run "max-columns wide", game
      expect(console.lines.last).to eq "say a number, or off."
    end

    it "say so where there is no terminal" do
      expect(last "max-rows 20").to eq "max-rows needs a terminal, and there is none here."
    end
  end

  describe "motion" do
    it "turns the animations off and on and says which they are" do
      game, console = playing

      console.run "motion off", game
      expect(Roguelike::Ui::Motion.on?).to be_false
      expect(console.lines.last).to eq "motion is off."

      console.run "motion on", game
      expect(Roguelike::Ui::Motion.on?).to be_true
      expect(console.lines.last).to eq "motion is on."

      console.run "motion", game
      expect(console.lines.last).to eq "motion is on."
    ensure
      Roguelike::Ui::Motion.on = false
    end

    it "refuses a word that is not on or off" do
      expect(last "motion fast").to eq "say on or off."
    end
  end

  describe "light" do
    it "sets the ambient light" do
      game, console = playing
      console.run "light 0", game

      expect(game.floor.ambient).to eq 0
      expect(console.lines.last).to eq "ambient light is 0."
    end

    it "prints the ambient light when it is given no number" do
      game, console = playing
      game.floor.ambient = 2
      console.run "light", game

      expect(console.lines.last).to eq "ambient light is 2."
    end
  end

  describe "save-copy" do
    alias Held = Roguelike::Save::Held
    alias Log = Roguelike::Replay::Log

    # Runs *block* in a directory of its own, and takes the directory away.
    def inside(& : Path ->) : Nil
      where = Path[File.tempname "roguelike-copy", nil]
      Dir.mkdir_p where
      Dir.cd(where) { yield Path[Dir.current] }
    ensure
      FileUtils.rm_rf where.to_s if where
    end

    it "writes to a path from the working directory and says where" do
      inside do |here|
        game, console = playing
        console.run "save-copy copy.json", game

        expect(File.exists? here / "copy.json").to be_true
        expect(console.lines.last).to eq "saved a copy to #{here / "copy.json"}."
      end
    end

    it "writes to an absolute path" do
      inside do |here|
        wanted = here / "elsewhere" / "copy"
        game, console = playing
        Dir.cd("/") { console.run "save-copy #{wanted}", game }

        expect(File.exists? wanted).to be_true
        expect(console.lines.last).to eq "saved a copy to #{wanted}."
      end
    end

    it "makes the directories above the file" do
      inside do |here|
        game, console = playing
        console.run "save-copy a/b/c/copy", game

        expect(File.file? here / "a" / "b" / "c" / "copy").to be_true
      end
    end

    it "keeps a name with a space in it" do
      inside do |here|
        game, console = playing
        console.run "save-copy two  words.json", game

        expect(File.exists? here / "two words.json").to be_true
      end
    end

    it "leaves a file already there and says so" do
      inside do |here|
        File.write here / "copy", "mine"
        game, console = playing
        console.run "save-copy copy", game

        expect(File.read here / "copy").to eq "mine"
        expect(console.lines.last).to eq "#{here / "copy"} already exists. " \
                                         "Use save-copy -f to replace it."
      end
    end

    it "replaces a file already there after -f" do
      inside do |here|
        File.write here / "copy", "mine"
        game, console = playing
        console.run "save-copy -f copy", game

        expect(Held.from_json(File.read here / "copy").name).to eq game.player.name
        expect(console.lines.last).to eq "saved a copy to #{here / "copy"}."
      end
    end

    it "says how to use it when given no path" do
      expect(last "save-copy").to eq "usage: save-copy [-f] <path>"
      expect(last "save-copy -f").to eq "usage: save-copy [-f] <path>"
    end

    it "says what went wrong in one line rather than raising" do
      inside do |here|
        Dir.mkdir here / "taken"
        game, console = playing
        console.run "save-copy -f taken", game

        expect(console.lines.last).to start_with "could not save a copy: "
        expect(Dir.children here).to eq ["taken"]
      end
    end

    it "says so when a directory above the file is a file" do
      inside do |here|
        File.write here / "plain", ""
        game, console = playing
        console.run "save-copy plain/copy", game

        expect(console.lines.last).to start_with "could not save a copy: "
      end
    end

    it "writes a copy that loads as the same game" do
      inside do |here|
        game, console = playing
        console.run "save-copy copy", game

        held = Held.from_json File.read(here / "copy")
        expect(held.game.to_json).to eq game.to_json
        expect(held.replay).to be_nil
      end
    end

    # Every file in *where*, by name, with what it holds.
    def files(where : Path) : Hash(String, String)
      Dir.children(where).sort.to_h { |name| {name, File.read(where / name)} }
    end

    # What a save would hold of *game*, and what the run would send.
    def state(game : Game) : {String, Bool, Bool, String}
      {game.to_json, game.unsent?, game.ending.nil?, game.fingerprint}
    end

    it "changes nothing about the run or its replay log" do
      logs = Recording.directory / "copy-#{Random.rand UInt32}"
      Dir.mkdir_p logs
      Log.pattern = logs.to_s

      game = Game.dug Rng.new(Recording::SEED)
      game.player.name = "copier"
      rng = Rng.new Recording::SEED, 7_u64
      20.times { game.perform game.legal.reject(Roguelike::Action::Ascend).sample(rng) }

      expect(Dir.children(logs).any? &.ends_with?(".jsonl")).to be_true
      logged = files logs
      held = state game

      inside { Console.new.run "save-copy copy", game }

      expect(files logs).to eq logged
      expect(state game).to eq held

      Log.ended nil
      log = Dir.children(logs).find!(&.ends_with? ".jsonl")
      expect(Recording.read(logs / log).pauses).to eq 0
    ensure
      Log.ended nil
      Log.pattern = nil
    end
  end

  describe "#lines" do
    it "drops the oldest once it is holding as many as it keeps" do
      game, console = playing
      (Console::KEPT + 20).times { console.run "light", game }

      expect(console.lines.size).to eq Console::KEPT
    end
  end
end
