require "../spec_helper"

# An absolute state directory as the platform spells one, and where state
# goes when nothing says.
{% if flag?(:win32) %}
  private SOMEWHERE          = "C:\\somewhere\\state"
  private DEFAULT_STATE_HOME = ENV["LOCALAPPDATA"]? || Path.home.join("AppData", "Local").to_s
{% else %}
  private SOMEWHERE          = "/somewhere/state"
  private DEFAULT_STATE_HOME = Path.home.join(".local", "state").to_s
{% end %}

Spectator.describe Roguelike::Save do
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Outcome = Roguelike::Outcome
  alias Save = Roguelike::Save

  # A store on a directory of its own, and a game to put in it.
  def store : Save::Store
    Playing.store
  end

  # Runs the block with `XDG_STATE_HOME` set to *value*, or unset when it is
  # nil, then puts back the suite's own state directory.
  def with_state_home(value : String?, &)
    held = ENV["XDG_STATE_HOME"]?
    ENV["XDG_STATE_HOME"] = value
    yield
  ensure
    ENV["XDG_STATE_HOME"] = held
  end

  # The character *name* in *kept*, or a failure saying there is none.
  def held(kept : Save::Store, name : String = "Sparky") : Save::Held
    found = kept.held name
    raise "#{kept.directory} holds no character called #{name}" unless found

    found
  end

  def named(name : String, turn : Int32 = 0) : Roguelike::Game
    game = Playing.field 20, 10
    game.player.name = name
    turn.times { game.wait }
    game
  end

  describe ".slug" do
    it "keeps a name Windows keeps for a device out, with or without a dot" do
      expect(Save.slug "Con").to eq "Con_"
      expect(Save.slug "nul.d").to eq "nul.d_"
      expect(Save.slug "LPT1").to eq "LPT1_"
      expect(Save.slug "Connor").to eq "Connor"
    end

    it "keeps a plain name as it is" do
      expect(Save.slug "Sparky").to eq "Sparky"
    end

    it "keeps the case" do
      expect(Save.slug "McGee").to eq "McGee"
    end

    # A modern filesystem takes almost any byte. What this is about is a name
    # a person can type at a shell without quoting it.
    it "turns a run of anything else into one dash" do
      expect(Save.slug "Sparky the Bold").to eq "Sparky-the-Bold"
      expect(Save.slug "a/b:c").to eq "a-b-c"
      expect(Save.slug "one   two").to eq "one-two"
    end

    it "keeps letters that are not ASCII" do
      expect(Save.slug "Gúnther").to eq "Gúnther"
    end

    it "drops an emoji, because it is not a letter" do
      expect(Save.slug "Gúnther the 👹").to eq "Gúnther-the"
    end

    it "keeps a dash, an underscore and a dot" do
      expect(Save.slug "a-b_c.d").to eq "a-b_c.d"
    end

    it "takes the dashes off both ends" do
      expect(Save.slug "  !Sparky!  ").to eq "Sparky"
    end

    it "answers nothing for a name with nothing usable in it" do
      expect(Save.slug "").to eq ""
      expect(Save.slug "///").to eq ""
      expect(Save.slug "  ").to eq ""
    end

    # A file called `.` or `..` is a directory that already exists.
    it "answers nothing for a name that is a dot" do
      expect(Save.slug ".").to eq ""
      expect(Save.slug "..").to eq ""
    end

    it "cuts a name longer than a file name holds" do
      long = Save.slug "a" * 400

      expect(long.bytesize).to be <= Save::MOST_BYTES
    end
  end

  describe ".state_home" do
    it "uses XDG_STATE_HOME when it is set" do
      with_state_home SOMEWHERE do
        expect(Save.state_home).to eq SOMEWHERE
      end
    end

    # The specification says to ignore a relative value rather than resolve
    # it against whatever directory the game happened to start in.
    it "ignores a relative XDG_STATE_HOME" do
      with_state_home "state" do
        expect(Save.state_home).to eq DEFAULT_STATE_HOME
      end
    end

    it "falls back to the platform's own place" do
      with_state_home nil do
        expect(Save.state_home).to eq DEFAULT_STATE_HOME
      end
    end
  end

  describe Save::Store do
    describe ".default" do
      it "puts the three directories under the state directory" do
        with_state_home SOMEWHERE do
          kept = Save::Store.default
          expect(kept.directory).to eq Path[SOMEWHERE, "roguelike", "saves"]
          expect(kept.deaths).to eq Path[SOMEWHERE, "roguelike", "deaths"]
          expect(kept.wins).to eq Path[SOMEWHERE, "roguelike", "wins"]
        end
      end
    end

    describe "#path" do
      it "names the file after the slug" do
        kept = store

        expect(kept.path("Sparky the Bold").basename)
          .to eq "Sparky-the-Bold#{Save::Store::EXTENSION}"
      end

      it "refuses a name that makes no file name" do
        kept = store

        expect { kept.path "///" }.to raise_error ArgumentError, /file name/
      end
    end

    describe "#write" do
      it "makes the directory" do
        kept = store
        kept.write named("Sparky")

        expect(Dir.exists? kept.directory).to be_true
      end

      it "writes a file named after the character" do
        kept = store
        where = kept.write named("Sparky")

        expect(File.exists? where).to be_true
        expect(where.basename).to eq "Sparky.json"
      end

      # The header is what a person reads at the top of the file, so it comes
      # before the game rather than after it.
      it "puts the header before the game" do
        kept = store
        text = File.read kept.write(named "Sparky")

        expect(text.lines.first(2).last).to contain "\"name\""
      end

      it "writes who it is, the build and how far they got" do
        kept = store
        kept.write named("Sparky", turn: 4)

        found = held kept
        expect(found.name).to eq "Sparky"
        expect(found.version).to eq Roguelike::VERSION
        expect(found.turn).to eq 4
        expect(found.level).to eq 1
        expect(found.outcome.playing?).to be_true
      end

      # A crash partway through a write must leave the last good save where
      # it was, so the new one is written beside it and renamed over it.
      it "leaves nothing behind it" do
        kept = store
        kept.write named("Sparky")

        expect(Dir.glob(kept.directory / "*.writing")).to be_empty
      end

      it "writes over a save already there" do
        kept = store
        kept.write named("Sparky")
        kept.write named("Sparky", turn: 7)

        expect(held(kept).turn).to eq 7
        expect(kept.characters.size).to eq 1
      end
    end

    describe "#read" do
      it "answers the game that was written" do
        kept = store
        kept.write named("Sparky", turn: 3)

        again = held(kept).game
        expect(again.turn).to eq 3
        expect(again.player.name).to eq "Sparky"
      end

      # A name is one character. The file it names is found however the name
      # was typed, as long as it slugs the same way.
      it "finds a character by a name that slugs the same" do
        kept = store
        kept.write named("Sparky the Bold")

        expect(kept.read "Sparky the Bold").not_to be_nil
        expect(kept.read "Sparky!the!Bold").not_to be_nil
      end

      it "answers nothing for a character it has not got" do
        expect(store.read "Nobody").to be_nil
      end

      it "answers nothing for a name that makes no file name" do
        expect(store.read "///").to be_nil
      end

      # A save from a build whose fields have moved is not worth stopping the
      # game over, and the file stays where a person can look at it.
      it "answers nothing for a file that will not parse" do
        kept = store
        Dir.mkdir_p kept.directory
        File.write kept.path("Broken"), "{ not json"

        expect(kept.read "Broken").to be_nil
        expect(File.exists? kept.path("Broken")).to be_true
      end
    end

    describe "#characters" do
      it "answers nothing for a directory that is not there" do
        expect(store.characters).to be_empty
      end

      it "answers every character in it" do
        kept = store
        kept.write named("Sparky")
        kept.write named("McGee")

        expect(kept.characters.map(&.name).sort!).to eq ["McGee", "Sparky"]
      end

      it "puts the most recently saved first" do
        kept = store
        kept.write named("Older")
        kept.write named("Newer")
        # Two writes can land in the same millisecond, so the times are set.
        File.touch kept.path("Older"), Time.utc - 1.minute
        File.touch kept.path("Newer"), Time.utc

        expect(kept.characters.first.name).to eq "Newer"
      end

      it "leaves out a file that will not parse" do
        kept = store
        kept.write named("Sparky")
        File.write kept.path("Broken"), "{ not json"

        expect(kept.characters.map &.name).to eq ["Sparky"]
      end
    end

    describe "a save in another format" do
      # A save of *name* with its format set to *format*, or with no format
      # at all, as a build before `Save::FORMAT` wrote it. Answers where it is.
      def aged(kept : Save::Store, name : String, format : Int32? = nil) : Path
        kept.write named(name, turn: 5)
        where = kept.path name
        text = File.read where
        field = %("format": #{Save::FORMAT},)
        raise "no format in #{where}" unless text.includes? field

        File.write where, format ? text.sub(field, %("format": #{format},)) : text.sub(/\n\s*"format": \d+,/, "")
        where
      end

      it "writes the format this build reads" do
        kept = store
        kept.write named("Sparky")

        expect(held(kept).format).to eq Save::FORMAT
        expect(kept.header("Sparky").try &.loadable?).to be_true
      end

      it "reads a header with no format as format 1" do
        kept = store
        aged kept, "Sparky"

        found = kept.header "Sparky"
        expect(found.try &.format).to eq 1
        expect(found.try &.loadable?).to be_false
      end

      it "is listed, with its name, level, turn and the version that wrote it" do
        kept = store
        aged kept, "Sparky"

        found = kept.characters
        expect(found.map &.name).to eq ["Sparky"]
        expect(found.first.turn).to eq 5
        expect(found.first.level).to eq 1
        expect(found.first.version).to eq Roguelike::VERSION
        expect(found.first.loadable?).to be_false
      end

      it "is never loaded, and the file is left as it was" do
        kept = store
        where = aged kept, "Sparky"
        before = File.read where

        expect(kept.held "Sparky").to be_nil
        expect(kept.read "Sparky").to be_nil
        expect(File.read where).to eq before
      end

      it "is refused at a later format as well" do
        kept = store
        aged kept, "Sparky", Save::FORMAT + 1

        expect(kept.header("Sparky").try &.loadable?).to be_false
        expect(kept.held "Sparky").to be_nil
      end

      it "raises when read as a whole save" do
        kept = store
        where = aged kept, "Sparky"

        expect { Save::Held.from_json File.read(where) }
          .to raise_error Save::Refused, /format 1/
      end

      # The file is the character's own. A new run under that name would be
      # written over it.
      it "still holds its name" do
        kept = store
        aged kept, "Sparky"

        expect(kept.holds? "Sparky").to be_true
        expect(kept.taken_by "Sparky").to be_nil
      end
    end

    describe "#taken_by" do
      it "says nothing when there is no file" do
        expect(store.taken_by "Sparky").to be_nil
      end

      # A person carrying their own character on is not in their own way.
      it "says nothing for the character whose file it is" do
        kept = store
        kept.write named("Sparky")

        expect(kept.taken_by "Sparky").to be_nil
      end

      # Two names can make one file name. The second one would be written
      # over the first, and nobody types a new name expecting that.
      it "names the character in the way" do
        kept = store
        kept.write named("Sparky the Bold")

        expect(kept.taken_by "Sparky!the!Bold").to eq "Sparky the Bold"
      end

      # A file nobody can read is still a file a new run must not write over.
      it "names the file when the file will not parse" do
        kept = store
        Dir.mkdir_p kept.directory
        File.write kept.path("Broken"), "{ not json"

        expect(kept.taken_by "Broken").to eq "Broken"
      end

      it "says nothing for a name that makes no file name" do
        expect(store.taken_by "///").to be_nil
      end
    end

    describe "#holds?" do
      it "says whether there is a file" do
        kept = store
        expect(kept.holds? "Sparky").to be_false

        kept.write named("Sparky")
        expect(kept.holds? "Sparky").to be_true
      end

      it "says no for a name that makes no file name" do
        expect(store.holds? "///").to be_false
      end
    end

    describe "#ended" do
      # A character who climbed back out the way they came in is alive. That
      # is the thing the two directories tell apart.
      it "sends a death to the deaths and everything else to the wins" do
        kept = store

        expect(kept.ended Outcome::Died).to eq kept.deaths
        expect(kept.ended Outcome::Won).to eq kept.wins
        expect(kept.ended Outcome::Left).to eq kept.wins
      end
    end

    describe "#ending" do
      it "puts the time the run ended after the slug" do
        kept = store
        at = Time.local 2026, 9, 15, 23, 45, 0

        expect(kept.ending("Sparky the Bold", Outcome::Died, at).basename)
          .to eq "Sparky-the-Bold-20260915-234500.json"
      end

      it "puts it in the directory the outcome names" do
        kept = store
        at = Time.local 2026, 9, 15, 23, 45, 0

        expect(kept.ending("Sparky", Outcome::Died, at).parent).to eq kept.deaths
        expect(kept.ending("Sparky", Outcome::Won, at).parent).to eq kept.wins
      end

      # One name can end many times, and every ending is kept.
      it "counts a second ending in the same second" do
        kept = store
        at = Time.local 2026, 9, 15, 23, 45, 0
        Dir.mkdir_p kept.deaths
        File.write kept.ending("Sparky", Outcome::Died, at), "{}"

        expect(kept.ending("Sparky", Outcome::Died, at).basename)
          .to eq "Sparky-20260915-234500-2.json"
      end

      it "refuses a name that makes no file name" do
        kept = store

        expect { kept.ending "///", Outcome::Died }
          .to raise_error ArgumentError, /file name/
      end
    end

    describe "#retire" do
      it "moves the file out of the saves" do
        kept = store
        kept.write named("Sparky")

        kept.retire "Sparky", Outcome::Died

        expect(kept.holds? "Sparky").to be_false
        expect(kept.characters).to be_empty
      end

      it "answers where the file went" do
        kept = store
        kept.write named("Sparky")

        where = kept.retire "Sparky", Outcome::Died
        raise "the file went nowhere" unless where

        expect(File.exists? where).to be_true
        expect(where.parent).to eq kept.deaths
      end

      it "puts a character who came out alive among the wins" do
        kept = store
        kept.write named("Sparky")

        kept.retire "Sparky", Outcome::Won

        expect(kept.won.map &.name).to eq ["Sparky"]
        expect(kept.died).to be_empty
      end

      it "keeps everything the file held" do
        kept = store
        kept.write named("Sparky", turn: 6)

        kept.retire "Sparky", Outcome::Died

        expect(kept.died.size).to eq 1
        expect(kept.died.first.name).to eq "Sparky"
        expect(kept.died.first.turn).to eq 6
      end

      # The name is what a new character wants back.
      it "frees the name" do
        kept = store
        kept.write named("Sparky")
        kept.retire "Sparky", Outcome::Died

        expect(kept.taken_by "Sparky").to be_nil
      end

      it "says nothing for a character it has not got" do
        expect(store.retire "Nobody", Outcome::Died).to be_nil
      end

      it "says nothing for a name that makes no file name" do
        expect(store.retire "///", Outcome::Died).to be_nil
      end
    end

    describe "#died and #won" do
      it "answer nothing for a directory that is not there" do
        kept = store

        expect(kept.died).to be_empty
        expect(kept.won).to be_empty
      end

      it "keep the two apart" do
        kept = store
        kept.write named("Sparky")
        kept.retire "Sparky", Outcome::Died
        kept.write named("McGee")
        kept.retire "McGee", Outcome::Won

        expect(kept.died.map &.name).to eq ["Sparky"]
        expect(kept.won.map &.name).to eq ["McGee"]
        expect(kept.characters).to be_empty
      end
    end

    describe "#remove" do
      it "takes the file away" do
        kept = store
        kept.write named("Sparky")

        expect(kept.remove "Sparky").to be_true
        expect(kept.holds? "Sparky").to be_false
      end

      it "says no for a character it has not got" do
        expect(store.remove "Nobody").to be_false
      end
    end
  end

  describe "a saved run" do
    # Everything the game holds has to survive the trip. A character carrying
    # a readied sword on a floor they have half explored is the shape of a
    # save that matters.
    it "comes back the way it went in" do
      kept = store
      game = named "Sparky", turn: 2
      game.player.inventory.add Item.new(Kind::LongSword, quality: Roguelike::Ratio.new(1000))
      # The sword is put in the pack by hand, which is not how a run gets
      # one. `#enroll` gives it the id a run would have given it. Reading the
      # file back then has nothing left to give out.
      game.enroll
      game.wield 'a'
      game.player.take_gold 40

      kept.write game
      again = held(kept).game

      expect(again.to_json).to eq game.to_json
    end
  end
end
