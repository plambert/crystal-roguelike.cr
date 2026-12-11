require "../../spec_helper"

Spectator.describe "how a run starts and ends" do
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Monster = Roguelike::Monster
  alias Outcome = Roguelike::Outcome
  alias Placards = Roguelike::Ui::Placards
  alias Species = Roguelike::Species

  # The seed every example here runs on. A failure names a run somebody can
  # start.
  SEED = 20260915_u64

  # The window both screens are drawn in. A fixture is the size it was drawn
  # at, so this is fixed rather than taken from the default.
  WINDOW = {72, 24}

  # One lit room, the character on the up staircase, an orc beside them, and
  # the way down in the corner.
  ROOM = [
    "#########",
    "#..o....#",
    "#..<...>#",
    "#########",
  ]

  # A run on `ROOM` with *hit_points*, carrying a few things.
  #
  # The pack holds something readied, something stacked and something the
  # character never found out, so the end screen names one of each.
  #
  # The sword is put in the hand rather than wielded. `Game#wield` spends a
  # turn, and a turn spent here is one the orc gets before the screen the
  # example is about goes up.
  def playing(hit_points : Roguelike::Fixed? = nil, title : Bool = false,
              store : Roguelike::Save::Store? = nil) : Playing::Run
    floor = Playing.daylight Roguelike::Floor.parse("room", ROOM)
    player = Roguelike::Player.new floor.id, *Roguelike::Game.entrance(floor)
    player.hurt player.hit_points - hit_points if hit_points

    game = Roguelike::Game.new(
      Roguelike::World.new(SEED, {floor.id => floor}), player,
      lore: Roguelike::Lore.roll(Roguelike::Rng.new SEED))

    player.inventory.add Item.new(Kind::Torch, lit: true)
    player.inventory.add Item.new(Kind::LongSword, quality: Roguelike::Ratio.new(1000))
    player.inventory.add Item.new(Kind::Arrow, count: 12)
    player.inventory.add Item.new(Kind::HealingPotion)
    player.equipment.put Roguelike::Slot::Melee, 'b'
    player.take_gold 37

    Playing.open game, WINDOW[0], WINDOW[1], title: title, store: store
  end

  # How many turns a spec waits for the orc's blow to land.
  SWINGS = 200

  # A run where the orc killed the character, who waited beside it.
  def died : Playing::Run
    run = playing hit_points: hp(1)

    SWINGS.times do
      break if run.game.over?

      run.press "."
    end

    run
  end

  # A run where the character took the staircase down.
  def won : Playing::Run
    run = playing

    run.press "l", "l", "l", "l", ">"
    run
  end

  # One saved character in *store*, named *name*, written now.
  def kept(store : Roguelike::Save::Store, name : String) : Nil
    run = playing
    run.game.player.name = name
    store.write run.game
  end

  # A save of *name* as a build before `Save::FORMAT` wrote it, with no
  # format in its header. Answers where it is.
  def aged(store : Roguelike::Save::Store, name : String) : Path
    kept store, name
    where = store.path name
    text = File.read where
    raise "no format in #{where}" unless text.includes? %("format": #{Roguelike::Save::FORMAT},)

    File.write where, text.sub(/\n\s*"format": \d+,/, "")
    where
  end

  describe "the title screen" do
    it "names the seed and the version it was built from" do
      run = playing title: true

      expect(run.menu.showing?).to be_true
      expect(run.menu.title.to_s).to contain "seed #{SEED}"
      expect(run.menu.title.to_s).to contain Roguelike::VERSION
    end

    it "offers a new character first" do
      run = playing title: true

      expect(run.menu.entries.first.key).to eq Placards::NEW_KEY
      expect(run.menu.entries.first.text).to eq Placards::NEW_ROW
    end

    it "asks who is playing on that row" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s

      expect(run.menu.showing?).to be_false
      expect(run.entry.asking?).to be_true
      expect(run.entry.question).to eq Placards::NAME_QUESTION
    end

    it "offers only a new character, the options and leaving when the store is empty" do
      run = playing title: true, store: Playing.store

      expect(run.menu.entries.map &.key).to eq [Placards::NEW_KEY,
                                                Placards::OPTIONS_KEY,
                                                Placards::QUIT_KEY]
    end

    it "offers what is in the store" do
      store = Playing.store
      kept store, "Sparky"

      run = playing title: true, store: store

      expect(run.menu.entries.size).to eq 4
      expect(run.menu.entries[1].text).to contain "Sparky"
      expect(run.menu.entries.last.key).to eq Placards::QUIT_KEY
    end

    # The one played most recently is the one most likely wanted next.
    it "offers the saves most recently played first" do
      store = Playing.store
      kept store, "Older"
      sleep 10.milliseconds
      kept store, "Newer"

      run = playing title: true, store: store

      expect(run.menu.entries[1].text).to contain "Newer"
      expect(run.menu.entries[2].text).to contain "Older"
    end

    it "carries a saved character on when its row is picked" do
      store = Playing.store
      kept store, "Sparky"

      run = playing title: true, store: store
      run.press run.menu.entries[1].key.to_s

      expect(run.menu.showing?).to be_false
      expect(run.entry.asking?).to be_false
      expect(run.game.player.name).to eq "Sparky"
    end

    it "lists a save this build cannot load, faint, with the version that wrote it" do
      store = Playing.store
      aged store, "Sparky"

      run = playing title: true, store: store
      row = run.menu.entries[1]

      expect(row.text).to eq "Sparky — saved by #{Roguelike::VERSION}, cannot be loaded by this version"
      expect(row.faint).to be_true
      expect(row.enabled).to be_true
    end

    it "says why when that row is picked, and leaves the file as it was" do
      store = Playing.store
      where = aged store, "Sparky"
      before = File.read where

      run = playing title: true, store: store
      run.press run.menu.entries[1].key.to_s

      expect(run.placard.showing?).to be_true
      expect(run.placard.heading).to eq Placards::REFUSED_HEADING
      expect(run.placard.lines.join(' ')).to contain "untouched on disk"
      expect(run.game.player.name).not_to eq "Sparky"

      run.press Placards::REFUSED_KEY.to_s

      expect(run.placard.showing?).to be_false
      expect(run.menu.showing?).to be_true
      expect(File.read where).to eq before
    end

    it "refuses the name of a save this build cannot load" do
      store = Playing.store
      where = aged store, "Sparky"
      before = File.read where

      run = playing title: true, store: store
      run.press Placards::NEW_KEY.to_s
      run.type "Sparky"
      run.press "Enter"

      expect(run.placard.showing?).to be_true
      expect(run.placard.heading).to eq Placards::REFUSED_HEADING
      expect(File.read where).to eq before
    end

    describe "a character open in another window" do
      # A run in another window that has carried *name* on from *store*.
      def elsewhere(store : Roguelike::Save::Store, name : String = "Sparky") : Playing::Run
        other = playing store: store
        other.play.play_as name
        raise "the other window did not take the lock" unless other.play.lock.try &.held?

        other
      end

      it "says so on its row" do
        store = Playing.store
        kept store, "Sparky"
        kept store, "Bolt"
        other = elsewhere store

        run = playing title: true, store: store
        rows = run.menu.entries.map &.text

        expect(rows.find(&.starts_with? "Sparky").to_s).to end_with Placards::OPEN_ELSEWHERE_MARK
        expect(rows.find(&.starts_with? "Bolt").to_s).to start_with "Bolt"
        expect(rows.find(&.starts_with? "Bolt").to_s).not_to contain Placards::OPEN_ELSEWHERE_MARK
      ensure
        other.try &.play.release_lock
      end

      it "refuses to load it, and goes back to the title screen" do
        store = Playing.store
        kept store, "Sparky"
        where = store.path "Sparky"
        other = elsewhere store
        before = File.read where

        run = playing title: true, store: store
        run.press run.menu.entries[1].key.to_s

        expect(run.placard.showing?).to be_true
        expect(run.placard.heading).to eq Placards::REFUSED_HEADING
        expect(run.placard.lines.first).to eq "Sparky is already open in another window."
        expect(run.game.player.name).not_to eq "Sparky"
        expect(File.read where).to eq before

        run.press Placards::REFUSED_KEY.to_s

        expect(run.placard.showing?).to be_false
        expect(run.menu.showing?).to be_true
      ensure
        other.try &.play.release_lock
      end

      it "refuses its name at the name question" do
        store = Playing.store
        kept store, "Sparky"
        other = elsewhere store

        run = playing title: true, store: store
        run.press Placards::NEW_KEY.to_s
        run.type "Sparky"
        run.press "Enter"

        expect(run.placard.showing?).to be_true
        expect(run.placard.lines.first).to contain "already open in another window"
      ensure
        other.try &.play.release_lock
      end

      it "refuses it from the command line" do
        store = Playing.store
        kept store, "Sparky"
        other = elsewhere store

        run = playing store: store
        run.play.play_as "Sparky"

        expect(run.placard.showing?).to be_true
        expect(run.game.player.name).not_to eq "Sparky"
        expect(run.play.lock).to be_nil
      ensure
        other.try &.play.release_lock
      end

      it "loads it once the other window lets it go" do
        store = Playing.store
        kept store, "Sparky"
        other = elsewhere store
        other.play.release_lock

        run = playing title: true, store: store
        run.press run.menu.entries[1].key.to_s

        expect(run.placard.showing?).to be_false
        expect(run.game.player.name).to eq "Sparky"
        expect(run.play.lock.try &.held?).to be_true
      ensure
        run.try &.play.release_lock
      end

      # Two new characters with different names do not get in each other's way.
      it "starts a new character under another name" do
        store = Playing.store
        other = elsewhere store, "Sparky"

        run = playing title: true, store: store
        run.press Placards::NEW_KEY.to_s
        run.type "Bolt"
        run.press "Enter"

        expect(run.placard.showing?).to be_false
        expect(run.game.player.name).to eq "Bolt"
        expect(store.holds? "Bolt").to be_true
      ensure
        other.try &.play.release_lock
        run.try &.play.release_lock
      end

      # A new character holds its lock from the moment its save first exists.
      it "keeps a second window off a new character" do
        store = Playing.store
        other = elsewhere store, "Sparky"
        expect(store.holds? "Sparky").to be_true

        run = playing store: store
        run.play.play_as "Sparky"

        expect(run.placard.showing?).to be_true
      ensure
        other.try &.play.release_lock
      end
    end

    it "leaves on Escape" do
      run = playing title: true

      run.press "Escape"

      expect(run.finished?).to be_true
    end
  end

  describe "the name question" do
    it "offers a name on the empty line" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s

      expect(run.entry.field.placeholder).not_to be_empty
      expect(run.entry.text).to be_empty
    end

    # The offer sits where the placeholder goes rather than on the line, so
    # somebody with a name of their own types it without deleting anything
    # first.
    it "takes the offered name on an empty line" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s
      offered = run.entry.field.placeholder
      run.press "Enter"

      expect(run.game.player.name).to eq offered
      expect(run.entry.asking?).to be_false
    end

    it "offers a different name after a refusal" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s
      first = run.entry.field.placeholder
      run.type "!!!"
      run.press "Enter"

      expect(run.entry.asking?).to be_true
      expect(run.entry.field.placeholder).not_to eq first
    end

    # Somebody who answered "play again" usually wants the same name, and
    # the file of the character who died is out of the way by then.
    it "offers the name the last run ended under" do
      run = playing title: true
      run.play.previous_name = "Sparky"

      run.press Placards::NEW_KEY.to_s

      expect(run.entry.field.placeholder).to eq "Sparky"
    end

    it "takes that name on an empty line" do
      run = playing title: true
      run.play.previous_name = "Sparky"

      run.press Placards::NEW_KEY.to_s
      run.press "Enter"

      expect(run.game.player.name).to eq "Sparky"
    end

    # A person who did not want it back has to be able to get past it.
    it "offers it once and rolls one after that" do
      run = playing title: true
      run.play.previous_name = "Sparky"

      run.press Placards::NEW_KEY.to_s
      run.type "!!!"
      run.press "Enter"

      expect(run.entry.asking?).to be_true
      expect(run.entry.field.placeholder).not_to eq "Sparky"
    end

    # A name the store still holds belongs to somebody. The run that ended
    # under it had its file moved out of the way, so this is a name that was
    # taken since.
    it "rolls one instead when that name is taken" do
      store = Playing.store
      kept = playing
      kept.game.player.name = "Sparky"
      store.write kept.game

      run = playing title: true, store: store
      run.play.previous_name = "Sparky"

      run.press Placards::NEW_KEY.to_s

      expect(run.entry.field.placeholder).not_to eq "Sparky"
    end

    it "offers a name nothing is saved under" do
      store = Playing.store
      kept = playing
      kept.game.player.name = Roguelike::Names.roll(
        Roguelike::Rng.new(Playing::SEED).derive "name", 0)
      store.write kept.game

      run = playing title: true, store: store
      run.press Placards::NEW_KEY.to_s

      expect(run.entry.field.placeholder).not_to eq kept.game.player.name
    end

    it "names the character with what was typed" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s
      run.type "Sparky"
      run.press "Enter"

      expect(run.game.player.name).to eq "Sparky"
      expect(run.entry.asking?).to be_false
    end

    it "says who came in" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s
      run.type "Sparky"
      run.press "Enter"

      expect(run.log).to contain "Sparky enters the dungeon."
    end

    it "writes the character to the store at once" do
      store = Playing.store
      run = playing title: true, store: store

      run.press Placards::NEW_KEY.to_s
      run.type "Sparky"
      run.press "Enter"

      expect(store.holds? "Sparky").to be_true
    end

    # A name is asked for before the first turn, so a person who changes
    # their mind has not lost anything by answering it.
    it "goes back to the title screen on Escape" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s
      run.press "Escape"

      expect(run.menu.showing?).to be_true
      expect(run.game.player.name).to eq ""
    end

    it "asks again for a name with nothing usable in it" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s
      run.type "///"
      run.press "Enter"

      expect(run.entry.asking?).to be_true
      expect(run.entry.question).to eq Placards::NAME_UNUSABLE
      expect(run.game.player.name).to eq ""
    end

    # Two names can make one file name. The second one would be written over
    # the first, and nobody types a new name expecting to lose a character.
    it "refuses a name that would write over somebody else" do
      store = Playing.store
      kept = playing
      kept.game.player.name = "Sparky the Bold"
      store.write kept.game

      run = playing title: true, store: store
      run.press Placards::NEW_KEY.to_s
      run.type "Sparky!the!Bold"
      run.press "Enter"

      expect(run.entry.asking?).to be_true
      expect(run.entry.question).to eq Placards.taken("Sparky the Bold")
      expect(run.game.player.name).to eq ""
    end

    it "leaves the file that was in the way where it was" do
      store = Playing.store
      kept = playing
      kept.game.player.name = "Sparky the Bold"
      store.write kept.game

      run = playing title: true, store: store
      run.press Placards::NEW_KEY.to_s
      run.type "Sparky!the!Bold"
      run.press "Enter"

      expect(store.characters.map &.name).to eq ["Sparky the Bold"]
    end

    it "takes the name once the person types another" do
      store = Playing.store
      kept = playing
      kept.game.player.name = "Sparky the Bold"
      store.write kept.game

      run = playing title: true, store: store
      run.press Placards::NEW_KEY.to_s
      run.type "Sparky!the!Bold"
      run.press "Enter"
      run.type "McGee"
      run.press "Enter"

      expect(run.entry.asking?).to be_false
      expect(run.game.player.name).to eq "McGee"
      expect(store.characters.size).to eq 2
    end

    it "carries on a character already in the store" do
      store = Playing.store
      kept = playing
      kept.game.player.name = "Sparky"
      3.times { kept.press "." }
      store.write kept.game

      run = playing title: true, store: store
      run.press Placards::NEW_KEY.to_s
      run.type "Sparky"
      run.press "Enter"

      expect(run.game.turn).to eq 3
      expect(run.game.player.name).to eq "Sparky"
      expect(run.log.last).to contain "Welcome back, Sparky."
    end

    it "plays on Enter" do
      run = playing title: true

      run.press "Enter"

      expect(run.finished?).to be_false
    end

    it "leaves on the row that leaves" do
      run = playing title: true

      run.press Placards::QUIT_KEY.to_s

      expect(run.finished?).to be_true
      expect(run.play.again?).to be_false
    end

    # The box is modal, so a movement key typed at it is not a step.
    it "holds the keyboard while it is up" do
      run = playing title: true
      before = run.at

      run.press "l"

      expect(run.at).to eq before
    end

    it "hands the keyboard back once the name is answered" do
      run = playing title: true

      run.press Placards::NEW_KEY.to_s
      run.type "Sparky"
      run.press "Enter"
      run.press "l"

      expect(run.at).not_to eq({3, 2})
    end
  end

  describe "the screen a death ends with" do
    it "heads it with the death" do
      expect(died.placard.heading).to eq "You died"
    end

    it "names what killed the character" do
      expect(died.placard.lines.first).to eq "Killed by an orc."
      expect(died.game.killer).to eq "orc"
    end

    it "says the turn, the level and the gold" do
      run = died
      written = run.placard.lines

      expect(written.any? &.==("turn #{run.turn}")).to be_true
      expect(written.any? &.includes?("level 1")).to be_true
      expect(written.any? &.==("37 gold")).to be_true
    end

    it "lists what the character was carrying" do
      written = died.placard.lines

      expect(written).to contain "You were carrying:"
      expect(written.any? &.includes?("12 arrows")).to be_true
    end

    # A person who died holding a potion they never drank is told what it
    # was. The run is over and there is nothing left to find out.
    it "names what the character never found out" do
      run = died

      expect(run.game.lore.known? Kind::HealingPotion).to be_false
      expect(run.placard.lines.any? &.includes?("potion of healing")).to be_true
    end

    it "says which slot a readied item is in" do
      expect(died.placard.lines.any? &.includes?("(weapon in hand)")).to be_true
    end

    it "names the seed, so the run can be played again" do
      expect(died.placard.lines.last).to eq "seed #{SEED}"
    end
  end

  describe "the screen a win ends with" do
    it "heads it with the win" do
      run = won

      expect(run.game.outcome).to eq Outcome::Won
      expect(run.placard.heading).to eq "You win"
      expect(run.placard.lines.first).to contain "climbed down"
    end

    it "lists what the character was carrying" do
      expect(won.placard.lines).to contain "You were carrying:"
    end
  end

  describe "the screen leaving ends with" do
    it "heads it with the way the run ended" do
      run = playing

      run.press "<"
      run.press "y"

      expect(run.game.outcome).to eq Outcome::Left
      expect(run.placard.heading).to eq "You left the dungeon"
    end
  end

  describe "asking for another run" do
    it "asks for one on y" do
      run = died

      run.press "y"

      expect(run.finished?).to be_true
      expect(run.play.again?).to be_true
    end

    it "asks for none on n" do
      run = died

      run.press "n"

      expect(run.finished?).to be_true
      expect(run.play.again?).to be_false
    end

    it "asks for none on Escape" do
      run = died

      run.press "Escape"

      expect(run.finished?).to be_true
      expect(run.play.again?).to be_false
    end
  end

  describe "drawn" do
    # The version is compiled in, so the title screen changes with every
    # release. The number is blanked before the comparison, and blanked to
    # its own width, so the fixture holds the layout and not the build.
    def without_version(drawn : String) : String
      blank = "version".ljust Placards.build.size

      drawn.sub Placards.build, blank
    end

    # Each screen written out, so a change to any of the wording shows as a
    # diff of two screens rather than as one failed expectation.
    it "draws the title screen the way it drew it last time" do
      drawn = without_version playing(title: true).text

      expect(drawn).to eq Fixture.expected("screens/title.txt", drawn)
    end

    it "draws the death screen the way it drew it last time" do
      drawn = died.text

      expect(drawn).to eq Fixture.expected("screens/died.txt", drawn)
    end

    it "draws the victory screen the way it drew it last time" do
      drawn = won.text

      expect(drawn).to eq Fixture.expected("screens/won.txt", drawn)
    end
  end
end
