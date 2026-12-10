require "../../roguelike"

module Roguelike
  module Replay
    # A recorded run, played back for somebody watching it.
    #
    # `Replay::Verifier` plays a file from one end to the other and answers
    # whether it matched. This plays the same file one action at a time, and
    # it goes backwards as well as forwards. It owns no terminal and no
    # widget. `Ui::Play` draws the game it holds.
    #
    # The snapshots are what make going backwards quick. A run of five
    # thousand actions takes about six seconds to play from its start, and
    # that is too slow to step back through. Every `EVERY` actions the whole
    # run is written to a file, and a jump backwards reads the nearest file
    # and performs the actions after it.
    #
    # Nothing here performs an action the file does not hold.
    class Viewer
      # How many actions there are between two snapshots.
      EVERY = 250

      # What a snapshot file is called, before its numbers.
      PREFIX = "roguelike-replay-"

      # What a snapshot file ends with.
      SUFFIX = ".json"

      # The file being played.
      getter reading : Reading

      # The run as it stands. A jump backwards puts another one here.
      getter game : Game

      # Every action of the file, in the order it was recorded.
      getter acts : Array(Act)

      # How many of those actions have been performed.
      getter at : Int32 = 0

      # The first place the rebuilt run differed from the file, or `nil`.
      #
      # A difference is reported once and the run plays on. Watching a run is
      # worth doing after the build has moved under it, and `replay verify`
      # is what answers whether a file still matches.
      getter trouble : String? = nil

      # How many actions had been performed when `#trouble` was found.
      getter trouble_at : Int32? = nil

      # Whether a snapshot is written every `EVERY` actions. `replay save`
      # plays forward only, and writes none.
      getter? keeps : Bool

      # The checkpoints, pauses and resumes, under how many actions come
      # before each.
      @checks : Hash(Int32, Array(Check | Pause | Resume))

      # The runs a resume goes back to.
      @bookmarks : Bookmarks

      # Which snapshots are written, in the order they were written.
      @kept = [] of Int32

      # The file at *path*, ready to play.
      def self.open(path : Path | String, keeps : Bool = true) : Viewer
        new Reading.read(path), keeps
      end

      # Where the replay starts. A log a later build carried on starts at its
      # latest snapshot this build loads, and the actions before it are not
      # here. See `Start`.
      getter start : Start

      def initialize(@reading : Reading, @keeps : Bool = true)
        @acts = [] of Act
        @checks = Hash(Int32, Array(Check | Pause | Resume)).new
        @bookmarks = Bookmarks.for @reading
        @start = Start.of @reading

        @reading.records[@start.at..].each do |record|
          case record
          in Act
            @acts << record
          in Check, Pause, Resume
            (@checks[@acts.size] ||= [] of Check | Pause | Resume) << record
          end
        end

        @game = @start.game
        Viewer.sweep
        started
        ended if done?
        keep
      end

      # Records what is already wrong before the first action.
      private def started : Nil
        moved = Streams.apart @start.streams
        note "the build's draw sequences differ here: #{moved.join ", "}" unless moved.empty?
        note "the run does not start where the file says it does" unless @game.agrees?(@start.state)
      end

      # What a person is told about a replay that starts after its header,
      # or `nil`. See `Start#note`.
      def start_note : String?
        @start.note
      end

      # How many actions the file holds.
      def size : Int32
        @acts.size
      end

      # The turn the run has reached.
      def turn : Int32
        @game.turn
      end

      # The turn the file's last action is on.
      def last_turn : Int32
        @acts.last?.try(&.turn) || @start.turn
      end

      # Whether every action has been performed.
      def done? : Bool
        @at >= @acts.size
      end

      # Performs the next action. Answers whether there was one to perform.
      def forward : Bool
        return false if done?

        act = @acts[@at]
        verdict = @game.perform act.action
        @at += 1
        @game.look

        note "turn #{act.turn}: #{act.action.t} was refused" if verdict.refused?
        compared
        ended if done?
        keep if (@at % EVERY).zero?
        true
      end

      # Takes one action back. Answers whether there was one to take back.
      def back : Bool
        goto @at - 1
      end

      # Puts the run where *wanted* actions have been performed.
      #
      # A number outside the file is pulled to the nearest end of it. The
      # answer is whether the run moved.
      def goto(wanted : Int32) : Bool
        target = wanted.clamp 0, @acts.size
        return false if target == @at

        restore target if target < @at
        while @at < target
          forward
        end

        true
      end

      # Puts the run on turn *wanted*, or on the first turn after it.
      #
      # A turn past the end of the file leaves the run at the end.
      def to_turn(wanted : Int32) : Bool
        found = @acts.index { |act| act.turn >= wanted }
        goto found ? found + 1 : @acts.size
      end

      # Puts the run at the last point at or before turn *wanted*.
      #
      # That is just before the first action that ends past it. A turn past
      # the end of the file leaves the run at the end.
      def by_turn(wanted : Int32) : Bool
        goto @acts.index { |act| act.turn > wanted } || @acts.size
      end

      # Why the run as it stands is not verified, or `nil` when it is.
      #
      # The run is verified here when nothing has differed from the file up
      # to here, and the next fingerprint the file holds agrees. That is a
      # checkpoint, a pause or the footer, or the start of the file. The
      # actions up to the next one are played on a copy, and the run that
      # stands here is left as it was.
      def unverified : String?
        here = @at
        if (found = @trouble_at) && found <= here
          return "the replay differs from the file by this point (#{@trouble})"
        end

        ahead = next_fingerprint here
        return "nothing in the file after turn #{turn} checks this point" unless ahead

        ahead_of here, ahead if ahead > here
        if (found = @trouble_at) && found <= ahead
          return "the replay differs from the file soon after this point (#{@trouble})"
        end

        nil
      end

      # The number of actions at which the next fingerprint at or after
      # *here* is compared, or `nil` when the file holds none.
      private def next_fingerprint(here : Int32) : Int32?
        return here if here.zero?

        found = (here..@acts.size).find do |index|
          @checks[index]?.try &.any? { |line| line.is_a?(Check) || line.is_a?(Pause) }
        end
        return found if found

        @acts.size if @reading.footer.try(&.state)
      end

      # Plays a copy of the run from *here* to *ahead*, then puts the run
      # that stood at *here* back.
      private def ahead_of(here : Int32, ahead : Int32) : Nil
        held = @game
        @game = Viewer.copied held
        while @at < ahead
          forward
        end
      ensure
        @game = held if held
        @at = here
      end

      # Compares the checkpoints that stand where the run now stands, and
      # carries the run on through a pause and a resume.
      #
      # A resume that goes back past actions puts another run here, the way a
      # jump backwards does. `Ui::Play` notices and takes it.
      private def compared : Nil
        found = @checks[@at]?
        return unless found

        found.each do |check|
          if check.is_a?(Resume)
            next note "turn #{check.turn}: the file resumes from a pause it does not hold" unless @bookmarks.seen? check

            @game = @bookmarks.resumed check, @game
          end

          note "turn #{check.turn}: the run differs from the file" unless @game.agrees?(check.state)
          @bookmarks.paused check, @game if check.is_a?(Pause)
        end
      end

      # Records a final-footer difference without stopping the viewing.
      private def ended : Nil
        failure = PlaybackCursor.footer @reading, @game
        return unless failure

        message = case failure.problem
                  in .footer_turn?
                    "the run ends on turn #{failure.found_turn}, and the file says " \
                    "turn #{failure.expected_turn}"
                  in .footer_fingerprint?
                    "turn #{failure.turn}: the run ends differently from the file"
                  in .footer_outcome?
                    "the run ended #{failure.found}, and the file says #{failure.expected}"
                  in .opening?, .over?, .refused?, .fingerprint?, .saved?, .resume_missing?
                    return
                  end

        note message
      end

      # Records *what* as the first difference. A later one is dropped.
      private def note(what : String) : Nil
        return if @trouble

        @trouble = what
        @trouble_at = @at
      end

      # Writes the run as it stands, under how many actions are behind it.
      #
      # A file that will not open stops the snapshots and not the viewing.
      # `#restore` reads whatever was written and starts again from `#start`
      # when nothing was.
      private def keep : Nil
        return unless keeps?
        return if @kept.includes? @at

        File.open(Viewer.file_at(@at), "w") { |file| @game.to_json file }
        @kept << @at
      rescue error : ::File::Error
        STDERR.puts "replay viewer: #{error.message}"
      end

      # Puts the run back to the nearest snapshot at or before *target*.
      private def restore(target : Int32) : Nil
        found = @kept.select { |index| index <= target }.max?

        if found
          @game = File.open(Viewer.file_at found) { |file| Game.from_json file }
          @at = found
          return
        end

        started_again
      rescue ::File::Error | JSON::Error
        started_again
      end

      # Puts the run back where the replay starts.
      private def started_again : Nil
        @start = Start.of @reading
        @game = @start.game
        @at = 0
      end

      # Takes this viewer's snapshots away.
      #
      # The caller runs it however the viewing stops, which includes an
      # exception and a signal.
      def close : Nil
        @kept.each { |index| File.delete? Viewer.file_at index }
        @kept.clear
      end

      # A copy of *game*, made through a temporary file.
      #
      # A late run is many megabytes of JSON, and a copy made through a
      # string would hold all of it at once.
      def self.copied(game : Game) : Game
        path = File.tempname "roguelike-copy-", SUFFIX
        begin
          File.open(path, "w") { |file| game.to_json file }
          File.open(path) { |file| Game.from_json file }
        ensure
          File.delete? path
        end
      end

      # Where the snapshot of *index* actions goes.
      def self.file_at(index : Int32) : Path
        Path[Dir.tempdir] / "#{PREFIX}#{Process.pid}-#{index}#{SUFFIX}"
      end

      # Which process wrote *name*, or `nil` for a name no viewer wrote.
      def self.owner(name : String) : Int64?
        return unless name.starts_with?(PREFIX) && name.ends_with?(SUFFIX)

        rest = name[PREFIX.size...(name.size - SUFFIX.size)]
        rest.split('-', 2).first?.try &.to_i64?
      end

      # Takes away the snapshots of viewers that are gone.
      #
      # A viewer removes its own files as it stops, so what is left here came
      # from one that was killed. A process id is handed out again once the
      # process it named is gone, so a file whose id belongs to a running
      # process is left where it is.
      def self.sweep : Nil
        Dir.each_child(Dir.tempdir) do |name|
          pid = owner name
          next unless pid
          next if pid == Process.pid
          next if Process.exists? pid

          File.delete? Path[Dir.tempdir] / name
        end
      rescue error : ::File::Error
        STDERR.puts "replay viewer: #{error.message}"
      end
    end
  end
end
