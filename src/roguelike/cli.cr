require "compress/gzip"
require "shell-auto_complete"
require "../crystal-roguelike"

module Roguelike
  # The command line.
  #
  # This class does not declare `--version`. The shard prints
  # `TOOL_VERSION`, which is `Roguelike::EDITION`: the version the compiler
  # reads out of `shard.yml`, and whether this is a test build.
  Shell::AutoComplete.command Cli,
    name: "crystal-roguelike",
    description: {{ flag?(:test_build) ? "A terminal roguelike (test build)" : "A terminal roguelike" }} do
    TOOL_VERSION = EDITION

    flag seed : UInt64?, "--seed",
      "Start from this seed, which reproduces a run exactly"

    # Nothing reads this flag yet. Monster planning will run in a
    # `Fiber::ExecutionContext::Parallel` sized by it. The flag is declared now
    # so that a shell alias written today keeps working.
    flag threads : Int32 = 1, "--threads",
      "Threads for monster planning (not used yet)", range: 1..64

    flag flicker : Bool = true, "--flicker",
      "Let flames waver and the camera pan. --no-flicker holds both still"

    flag motion : Bool = true, "--motion",
      "Animate the panels. --no-motion draws each change at once"

    flag frame_rate : Bool = true, "--frame-rate",
      "Hold runs, explores and travels to the frame rate. --no-frame-rate draws them as fast as they go"

    flag generate : Bool = true, "--generate",
      "Dig a floor from the seed. --no-generate plays the floor that ships"

    flag character : String?, "--character",
      "Play as this character, carrying on from their save if there is one"

    flag replay_log : String?, "--replay-log",
      {{ flag?(:test_build) ? "Write every run to this file, not to the test_logs state directory. %s is the character, %d a rising number" : "Write every run to this file. %s is the character, %d a rising number" }}

    flag events : Bool = true, "--events",
      "Write each recorded run's events beside its replay log. --no-events leaves them out"

    flag replay_every : Int32 = Replay::Log::EVERY, "--replay-every",
      "Turns between two checkpoints in a replay log", range: 1..1_000_000

    # For testing layouts. The game draws in the top left corner as if the
    # terminal were no bigger than this. See `SizeCap`.
    flag max_columns : Int32?, "--max-columns",
      "Draw in at most this many columns, for testing layouts", range: 1..100_000

    flag max_rows : Int32?, "--max-rows",
      "Draw in at most this many rows, for testing layouts", range: 1..100_000

    flag save : Bool = true, "--save",
      "Write the run to the saves directory. --no-save leaves it unwritten"

    flag saves : Bool = false, "--saves",
      "List the saved characters and where they are kept, then stop"

    # A test build has this on. Every other build has it off. The feature is
    # the same in both; see `Submit`.
    flag autosubmit : Bool = TEST_BUILD, "--autosubmit",
      "Send each run's replay log to the developer when the game exits, after asking once. --no-autosubmit keeps it on this machine"

    flag whats_new : Bool = false, "--whats-new",
      "Print what changed since the version you last ran, then stop"

    flag update_check : Bool = true, "--update-check",
      "Say when a newer release is out, checking once a day. --no-update-check asks nothing"

    # For a bug report. It asks the terminal what it is, prints one line of
    # JSON, and stops, so the answer can be pasted from a machine nobody
    # else can sit at.
    flag dump_terminal_info : Bool = false, "--dump-terminal-info",
      "Print one line of JSON about this terminal and stop",
      hidden: true

    # For testing the upload against another server. The address a build
    # sends to is `Submit::ENDPOINT`.
    flag submit_url : String?, "--submit-url",
      "Send replay logs to this URL instead of the built-in one",
      hidden: true

    # The name and uuid that label this tester's uploaded runs. Either one
    # writes the tester file and skips the first-launch question.
    flag tester_id : String?, "--tester-id",
      "Use this uuid as your tester id, keeping your tester name"

    flag tester_name : String?, "--tester-name",
      "Use this name to label your uploaded runs"

    flag explore : String?, "--explore",
      "Set how X explores for this run, as in reach=2,gold=off,stop=attacked+stairs"

    # A development tool. It is off unless this is passed, so a normal run has
    # neither the box nor the key that opens it.
    #
    # It is hidden, so it is in neither the help nor the shell completions. It
    # is for whoever works on the game rather than for whoever plays it.
    flag debug_console : Bool = false, "--debug-console",
      "Open a console with ~ for commands that change the running game",
      hidden: true

    # A development tool. It takes no terminal and plays no game a person
    # sees. `Trial` says what the numbers mean and what they do not.
    flag trial : Int32 = 0, "--trial",
      "Play this many games with a bot and print how they went", range: 0..100_000

    flag trial_turns : Int32 = Trial::TURNS, "--trial-turns",
      "How many turns one --trial game is given", range: 1..1_000_000

    flag trial_cautious : Bool = false, "--trial-cautious",
      "Play --trial with the bot that backs away when it is badly hurt"

    flag trial_doors : Bool = false, "--trial-doors",
      "Play --trial with a bot that shuts each door behind it"

    flag trial_sustenance : Bool = false, "--trial-sustenance",
      "Play --trial with hunger and thirst on"

    # A measurement rather than a game. Every species moves at this instead
    # of its own speed, which is how the death rate is read as a curve
    # against how fast the floor is.
    flag trial_speed : Int32 = 0, "--trial-speed",
      "Move every species at this speed during --trial. 100 is the character",
      range: 0..300

    # A development tool. Every species against every kit, in an empty room.
    # `Trial::Matchup` says what a cell is.
    flag matchup : Bool = false, "--matchup",
      "Print who beats whom, for each species against a kit for each depth, and stop"

    flag matchup_fights : Int32 = Trial::Matchup::FIGHTS, "--matchup-fights",
      "How many fights one --matchup cell holds", range: 1..1_000_000

    def run
      return if run_development_mode

      options = arranged_options
      Ui::FrameRate.on = frame_rate
      tester_root = arranged_tester
      last_run = WhatsNew::LastRun.new(Submit.root)
      news = WhatsNew.since last_run.version
      newer = nil.as(String?)
      sending = Submit.arrange options.autosubmit?, flag_given?(:autosubmit)

      Replay::Log.pattern = Replay::Log.pattern_for replay_log
      Replay::Log.every = replay_every
      Replay::Log.generate = generate
      Events::Writer.enabled = events

      session = Session.open seed, generate: generate,
        console: debug_console, store: save ? Save::Store.default : nil,
        character: character, news: news,
        size_cap: SizeCap.new(max_columns, max_rows), tester_root: tester_root,
        startup_controls: true,
        after_controls: -> do
          newer = announced options
          last_run.record VERSION if save
          nil
        end

      exit 1 unless session
      return if session.startup_canceled?

      # These lines run after the terminal is restored. The alternate screen
      # is gone by then. They stay in the scrollback.
      #
      # The last run is the one reported on. A person who played four rounds
      # is told how the fourth ended, and its seed, which is the one they
      # would pass to `--seed` to play it again.
      game = session.game
      puts case game.outcome
      in .won?     then "You escaped with your life. You win."
      in .left?    then "You climbed back out."
      in .died?    then "You died in the dungeon."
      in .playing? then "You left the dungeon where it was."
      end
      puts "seed #{game.world.seed}    turn #{game.turn}"
      puts Ui::Placards::DISQUALIFIED_LINE if game.disqualified?
      standing(game, save).try { |line| puts line }
      puts newer if newer

      Submit.flush(submit_url || Submit::ENDPOINT) if sending
    end

    private def run_development_mode : Bool
      if dump_terminal_info
        dumped
        return true
      end
      if saves
        listed
        return true
      end
      if whats_new
        told_the_news
        return true
      end
      if matchup
        matched
        return true
      end
      if trial > 0
        played
        return true
      end

      false
    end

    # Reads `options.json` and lays the flags the person typed over it, for
    # this run only. Makes the result `Options.current`.
    private def arranged_options : Options
      found = Options.arrange Submit.root,
        motion: typed(:motion, motion),
        flicker: typed(:flicker, flicker),
        update_check: typed(:update_check, update_check),
        autosubmit: typed(:autosubmit, autosubmit),
        explore: explore
      Options.current = found
      found
    rescue error : ArgumentError
      STDERR.puts "--explore: #{error.message}"
      exit 1
    end

    # *value* when the flag *name* was typed, and `nil` when it was not.
    private def typed(name : Symbol, value : Bool) : Bool?
      value if flag_given? name
    end

    # Settles who the tester is from the file and the flags, before anything
    # is drawn. Answers the state directory when the game has to ask, and
    # `nil` when the tester is known.
    private def arranged_tester : Path?
      root = Submit.root
      found = Tester.arrange root, tester_id, tester_name
      Tester.current = found
      found ? nil : root
    rescue error : ArgumentError
      STDERR.puts "--tester-id: #{error.message}"
      exit 1
    end

    # Who was saved and how they stood, for the line after the seed. `nil`
    # when nothing was saved.
    #
    # A run that is over was retired, and one with no name was never
    # written. `--no-save` writes nothing.
    private def standing(game : Game, saved : Bool) : String?
      return unless saved && game.outcome.playing?

      player = game.player
      return if player.name.empty?

      "#{player.name}    level #{player.level}    " \
      "hp #{player.hit_points.ceil}/#{player.max_hit_points.ceil}    floor #{game.depth}"
    end

    # The release notes to offer on the title screen. Notes the person has
    # not seen come first. `--no-save` leaves the last-run file alone.
    private def arrive : Array(WhatsNew::Section)
      WhatsNew.arrive WhatsNew::LastRun.new(Submit.root), record: save
    end

    # Prints the same notes the title screen offers, and notes this version
    # as run.
    private def told_the_news : Nil
      print WhatsNew.text arrive
    end

    # Prints the line about a newer release, when there is one and the check
    # is wanted, and answers it so the run can print it again at the end.
    private def announced(options : Options) : String?
      return unless options.update_check?

      newer = Update.notice
      puts newer if newer
      newer
    end

    # Prints what this build is and what the terminal was found to be, as one
    # line of JSON. See `TermBuf::TerminalInfo`.
    private def dumped : Nil
      report = TermBuf::TerminalInfo.gather
      puts({
        game: {
          version:  VERSION,
          build:    BUILD,
          edition:  EDITION,
          platform: Submit::PLATFORM,
          crystal:  Crystal::VERSION,
        },
        terminal: report,
      }.to_json)
    end

    # Prints the saved characters, the dead ones and the ones who came out,
    # newest first.
    #
    # Every directory is printed whether or not there is anything in it, so a
    # person who wants to back the files up or edit one is told where to look.
    private def listed : Nil
      store = Save::Store.default

      print_held store.directory, store.characters, "nobody is playing", store
      puts
      print_held store.deaths, store.died, "nobody has died"
      puts
      print_held store.wins, store.won, "nobody has come out alive"
    end

    # Prints *held*, under the directory it came out of. A character that
    # another window has open in *store* says so.
    private def print_held(where : Path, held : Array(Save::Header),
                           empty : String, store : Save::Store? = nil) : Nil
      puts where
      return puts empty if held.empty?

      held.each do |one|
        open = store.try(&.open_elsewhere? one.name) || false
        puts "#{one.name}\t#{Save.slug one.name}\tlevel #{one.level}" \
             "\tturn #{one.turn}\t#{one.outcome.to_s.downcase}\t#{one.saved}" \
             "#{"\tdisqualified" if one.disqualified?}" \
             "#{"\tcannot be loaded by this version" unless one.loadable?}" \
             "#{"\topen in another window" if open}"
      end
    end

    # Prints the `--matchup` table.
    #
    # No terminal is opened. `--seed` names the stream the fights roll on.
    private def matched : Nil
      print Trial::Matchup.play(matchup_fights, seed || Trial::FIRST)
    end

    # Plays `--trial` games and prints how they went.
    #
    # No terminal is opened. A run starts from `--seed` when one was named, so
    # two builds are compared over the same dungeons.
    private def played : Nil
      first = seed || Trial::FIRST
      Kinds.override = trial_speed if trial_speed > 0

      puts "from seed #{first}, at most #{trial_turns} turns a run"
      puts "every species at speed #{trial_speed}" if trial_speed > 0
      puts "the bot backs away when it is badly hurt" if trial_cautious
      puts Trial.kit(first)
      puts "the bot shuts each door behind it" if trial_doors
      puts "hunger and thirst are on" if trial_sustenance

      print Trial.play(trial, first, trial_turns, trial_cautious, trial_doors, trial_sustenance)
    end
  end
end

module Roguelike
  class Cli
    # `crystal-roguelike replay`, which works on recorded runs.
    #
    # It does nothing on its own. `replay verify`, `replay view`,
    # `replay upgrade`, `replay export`, `replay dump`, `replay events` and
    # `replay save` are what sit under it.
    Shell::AutoComplete.command Replaying,
      name: "replay",
      description: "Work on a run recorded with --replay-log" do
      def run
        puts self.class.help
      end
    end

    # `crystal-roguelike replay verify`, which plays recorded runs again.
    #
    # It exits 1 when any file differs from the run it recorded, so it is
    # what a build checks its golden replays with.
    Shell::AutoComplete.command Verifying,
      name: "verify",
      description: "Play recorded runs again and check them" do
      flag force : Bool = false, "--force",
        "Check a replay recorded by a build whose draw sequences have moved"

      positionals files : Array(Path), "The replay files to check", min: 1

      def run
        wrong = files.count do |file|
          report = Replay::Verifier.check file, force
          puts report
          !report.ok?
        end

        exit 1 if wrong > 0
      end
    end

    # `crystal-roguelike replay view`, which plays a recorded run on the
    # terminal.
    #
    # The keys drive the run rather than the character. The banner under the
    # map says which turn it is on and what the keys are.
    #
    # Nothing is recorded and nothing is saved. The run reaches
    # `Game#perform` through the file and through nothing else.
    Shell::AutoComplete.command Watching,
      name: "view",
      description: "Watch a recorded run play back" do
      flag flicker : Bool = true, "--flicker",
        "Let flames waver and the camera pan. --no-flicker holds both still"

      flag motion : Bool = true, "--motion",
        "Animate the panels. --no-motion draws each change at once"

      positional file : Path, "The replay file to watch"

      def run
        found = opened file
        return exit 1 unless found

        display_options

        begin
          viewed = Session.view found, startup_controls: true
          exit 1 unless viewed
          return if viewed.startup_canceled?
        ensure
          found.close
        end
      end

      # The display preferences for this command, with only typed flags over
      # the file. Replay viewing does not arrange game or upload preferences.
      def display_options(root : Path = Submit.root) : Options
        found = Options.arrange_display root,
          motion: typed(:motion, motion), flicker: typed(:flicker, flicker)
        Options.current = found
        found
      end

      # *value* when the flag *name* was typed, and `nil` when it was not.
      private def typed(name : Symbol, value : Bool) : Bool?
        value if flag_given? name
      end

      # The file at *path*, ready to play. `nil` when it does not read.
      private def opened(path : Path) : Replay::Viewer?
        Replay::Viewer.open path
      rescue error : Replay::Error | JSON::Error | ::File::Error
        STDERR.puts "#{path}: #{error.message}"
        nil
      end
    end

    # `crystal-roguelike replay save`, which writes a save of a recorded run
    # as it stood at a turn.
    #
    # It is what `S` in `replay view` does, without a terminal. The save goes
    # in the saves directory under a new name and is marked disqualified.
    # See `Replay::Saving`.
    Shell::AutoComplete.command SavingAt,
      name: "save",
      description: "Write a save of a recorded run as it stood at a turn" do
      flag turn : Int32? = nil, "--turn",
        "Save the run as it stood at the last point at or before this turn"

      flag name : String? = nil, "--name",
        "Call the saved character this. The recorded name and the turn by default"

      positional file : Path, "The replay file to read"

      def run
        exit 1 unless written Save::Store.default, STDOUT, STDERR
      end

      # Plays the file to the turn and writes the save to *store*. Answers
      # whether it was written. What happened goes to *output*, and why
      # nothing was written goes to *errors*.
      def written(store : Save::Store, output : IO, errors : IO) : Bool
        wanted = turn
        unless wanted
          errors.puts "replay save needs --turn"
          return false
        end

        viewer = begin
          Replay::Viewer.open file, keeps: false
        rescue error : Replay::Error | JSON::Error | ::File::Error
          errors.puts "#{file}: #{error.message}"
          return false
        end

        begin
          viewer.by_turn wanted
          called = name || Replay::Saving.offered(viewer)
          path = Replay::Saving.write viewer, called, store
          output.puts "#{file}: saved #{called} at turn #{viewer.turn} to #{path}"
          output.puts Replay::Saving.how_to_continue(called)
          true
        rescue error : Replay::Saving::Refused | IO::Error | ::File::Error
          errors.puts "#{file}: not saved at turn #{viewer.turn}: #{error.message}"
          false
        ensure
          viewer.close
        end
      end
    end

    # `crystal-roguelike replay export`, which writes what a recorded run
    # saw and what it did.
    #
    # It is for learning a policy from runs somebody else played.
    Shell::AutoComplete.command Exporting,
      name: "export",
      description: "Write out what a recorded run saw and what it did" do
      flag legal : Bool = true, "--legal",
        "Write the legal actions beside each observation. --no-legal leaves them out"

      flag output : Path? = nil, "--output",
        "Where to write. Standard output by default. A name ending .gz is compressed"

      positionals files : Array(Path), "The replay files to export", min: 1

      # What a compressed export is named.
      #
      # A pair holds the whole map the character remembers, twice, and most
      # of it is unexplored. The golden replay is 3.1 MB of pairs and 73 KB
      # of gzip, so the compressed form is what a long run wants.
      GZIP = ".gz"

      def run
        target = output

        unless target
          exit 1 if wrote STDOUT
          return
        end

        ::File.open target, "w" do |file|
          if target.to_s.ends_with? GZIP
            Compress::Gzip::Writer.open(file) { |packed| exit 1 if wrote packed }
          else
            exit 1 if wrote file
          end
        end
      end

      # Exports every file to *to*. Answers whether any of them failed.
      #
      # A report goes to standard error, so that an export written to
      # standard output holds the pairs and nothing else.
      private def wrote(to : IO) : Bool
        files.count do |file|
          report = exported file, to
          STDERR.puts report
          !report.ok?
        end > 0
      end

      # What exporting *file* found.
      private def exported(file : Path, to : IO) : Replay::Export::Report
        Replay::Export.run file, to, legal: legal
      rescue error : Replay::Error | JSON::Error | ::File::Error
        Replay::Export::Report.new file, 0, 0, error.message || error.class.name
      end
    end

    # `crystal-roguelike replay dump`, which writes the messages of a
    # recorded run.
    #
    # Two builds dumping one replay give two files to compare, which shows a
    # wording change that the fingerprints cannot.
    Shell::AutoComplete.command Dumping,
      name: "dump",
      description: "Write the messages of a recorded run, one per line" do
      flag output : Path? = nil, "--output",
        "Where to write. Standard output by default"

      positional file : Path, "The replay file to dump"

      def run
        target = output

        if target
          ok = ::File.open(target, "w") { |io| dumped io }
        else
          ok = dumped STDOUT
        end

        exit 1 unless ok
      end

      # Dumps the file to *to*. Answers whether it went through.
      #
      # The report goes to standard error, so that a dump written to
      # standard output holds the messages and nothing else.
      private def dumped(to : IO) : Bool
        report = begin
          Replay::Dump.run file, to
        rescue error : Replay::Error | JSON::Error | ::File::Error
          Replay::Dump::Report.new file, 0, 0, error.message || error.class.name
        end

        STDERR.puts report
        report.ok?
      end
    end

    # `crystal-roguelike replay events`, which writes the events file a
    # recorded run would have written. See `Replay::Backfill`.
    #
    # It exits 2 when the rebuilt run differs from the log, and 3 when the
    # log goes on in another version. Either way standard error says the turn.
    Shell::AutoComplete.command Eventing,
      name: "events",
      description: "Write the events file for a recorded run" do
      flag target : Path? = nil, "--out",
        "Where to write. Beside the replay file by default"

      flag from_save : Path? = nil, "--from-save",
        "Carry the run on from this save, appending to the events file"

      flag from_turn : Int32? = nil, "--from-turn",
        "With --from-save, start at the resume on this turn"

      positional file : Path, "The replay file to read"

      def run
        if from_save.nil? != from_turn.nil?
          STDERR.puts "--from-save and --from-turn go together"
          exit 1
        end

        report = Replay::Backfill.run file, target, from_save, from_turn
        report.message.try { |message| STDERR.puts message }
        exit report.status unless report.ok?
      end
    end

    # `crystal-roguelike replay upgrade`, which writes a recorded run out
    # again under this build's fingerprints.
    #
    # It is for a file this build refuses. A format 1 file holds
    # fingerprints taken with the message log in them, and this build leaves
    # the log out, so neither `replay verify` nor `replay view` opens one.
    # The actions in it are still good, and this is what keeps them.
    #
    # The new file is written beside the old one rather than over it. A file
    # already at that name stops the command.
    Shell::AutoComplete.command Upgrading,
      name: "upgrade",
      description: "Write a recorded run out again under this build's fingerprints" do
      positional source : Path, "The replay file to read"
      positional target : Path, "The replay file to write"

      def run
        if ::File.exists? target
          STDERR.puts "#{target} is already there"
          exit 1
        end

        report = upgraded
        puts report
        exit 1 unless report.ok?
      end

      # The run in *source*, written to *target*.
      private def upgraded : Replay::Report
        Replay::Upgrade.run source, target
      rescue error : Replay::Error | JSON::Error | ::File::Error
        Replay::Report.new target, 0, 0, 0, "#{source}: #{error.message}"
      end
    end

    subcommand Replaying
  end

  class Cli::Replaying
    subcommand Verifying
    subcommand Watching
    subcommand Upgrading
    subcommand Exporting
    subcommand Dumping
    subcommand Eventing
    subcommand SavingAt
  end

  # The flags that belong to whoever works on the game rather than to whoever
  # plays it.
  class Cli
    # The spellings kept out of the shell completions.
    #
    # `hidden: true` takes a flag out of `--help`. The completion candidates
    # are generated from the same declarations and do not read it yet, so the
    # ones named here come off the list afterwards. This goes when the shard
    # reads `hidden` in both places.
    UNLISTED = ["--debug-console", "--no-debug-console"]

    def self.completion_candidates(words : Array(String), cword : Int32,
                                   current : String, prev : String) : Array(String)
      previous_def.reject { |found| UNLISTED.includes? found }
    end
  end
end
