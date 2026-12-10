require "compress/gzip"
require "../../roguelike"

module Roguelike
  module Replay
    # The run as a build loaded it, kept in a file beside the log.
    #
    # A run saved under one build and loaded under another goes on in the
    # same log. The turns before the load followed the first build's rules,
    # so no single build plays the whole log from its header. The loading
    # build writes one of these, and its `resume` line names it. A replay
    # then starts from it. See `Start`.
    #
    # The file is a save, gzipped. A late run is about 19 MB of JSON and
    # under 1 MB packed, and logs are uploaded, so it is packed. It sits
    # beside the log rather than in a line of it, so that a reader that
    # starts from the header does not read it.
    module Snapshot
      # What the file name adds to the log's stem, before the count.
      INFIX = ".snapshot-"

      # What the file name ends with.
      SUFFIX = ".json.gz"

      # What an uploaded parcel calls the snapshot it carries.
      UPLOADED = "snapshot.json.gz"

      # Where the *count*th snapshot of the log at *log* goes.
      def self.path_for(log : Path, count : Int32) : Path
        stem = log.to_s.rchop(".gz").rchop(Naming::SUFFIX)
        Path["#{stem}#{INFIX}#{count}#{SUFFIX}"]
      end

      # Writes *game* to *path* as a packed save. Answers *path*.
      #
      # The file is written beside itself and renamed, so a reader never
      # finds half of one.
      def self.write(game : Game, path : Path) : Path
        temporary = Path["#{path}.writing"]
        begin
          File.open temporary, "w" do |file|
            Compress::Gzip::Writer.open(file) do |packed|
              Save::Held.unmarked(game).to_json packed
            end
          end
          File.rename temporary, path
        rescue error : File::Error | IO::Error
          File.delete? temporary
          raise error
        end

        path
      end

      # The run in the snapshot at *path*, after the character has looked.
      #
      # Raises when the file does not read, or is a save in a format this
      # build does not load.
      def self.read(path : Path) : Game
        text = File.open(path) do |file|
          Compress::Gzip::Reader.open(file, &.gets_to_end)
        end
        game = Save::Held.from_json(text).game
        game.look
        game
      end

      # The run in the snapshot at *path*, or `nil` when it does not load.
      def self.loaded(path : Path) : Game?
        read path
      rescue File::Error | IO::Error | JSON::Error | Save::Refused | GzipError
        nil
      end

      # What a packed file that does not read raises.
      alias GzipError = Compress::Gzip::Error | Compress::Deflate::Error

      # The snapshot called *name* for the log at *log*, or `nil` when it is
      # not there.
      #
      # It is looked for beside the log. A log that came in a parcel is
      # called `replay.jsonl.gz`, perhaps after a sequence number, and the
      # snapshot that came with it is called the same way with `snapshot`.
      def self.find(log : Path, name : String) : Path?
        beside = log.parent / Path[name].basename
        return beside if File.file? beside

        base = log.basename
        return unless base.matches? /replay\.jsonl(\.gz)?\z/

        parcelled = log.parent / base.sub(/replay\.jsonl(\.gz)?\z/, UPLOADED)
        parcelled if File.file? parcelled
      end
    end

    # Where a replay starts, and the run it starts with.
    #
    # A log starts at its header. A log that a later build carried on holds
    # snapshots, and a replay starts from the latest one this build loads,
    # because the turns before it followed another build's rules. Everything
    # that plays a log back starts here.
    class Start
      # The run at the start.
      getter game : Game

      # The index of the first record to play.
      getter at : Int32

      # The fingerprint the run has at the start.
      getter state : String

      # The turn the run is on at the start.
      getter turn : Int32

      # The draw sequences of the build that wrote the start.
      getter streams : Hash(String, Int32)

      # The resume line that names the snapshot, or `nil` for a start at the
      # header.
      getter resume : Resume?

      def initialize(@game : Game, @at : Int32, @state : String,
                     @turn : Int32, @streams : Hash(String, Int32),
                     @resume : Resume? = nil)
      end

      # Where *reading* starts.
      def self.of(reading : Reading) : Start
        snapshotted(reading) || headed(reading)
      end

      # The start at the header of *reading*.
      def self.headed(reading : Reading) : Start
        header = reading.header
        new Verifier.rebuild(header), 0, header.state, header.turn,
          header.streams
      end

      # The start at the latest snapshot of *reading* that this build loads,
      # or `nil` when there is none.
      def self.snapshotted(reading : Reading) : Start?
        (reading.records.size - 1).downto(0) do |index|
          line = reading.records[index]
          next unless line.is_a?(Resume)

          name = line.snapshot
          next unless name

          found = Snapshot.find reading.path, name
          next unless found

          game = Snapshot.loaded found
          next unless game

          return new game, index + 1, line.state, line.turn,
            line.streams || reading.header.streams, line
        end

        nil
      end

      # Whether the replay starts after the header.
      def later? : Bool
        !@resume.nil?
      end

      # What a person is told about a start after the header, or `nil` for
      # a start at it.
      def note : String?
        resume = @resume
        return unless resume

        "the replay starts at turn #{@turn}, where version " \
        "#{resume.game_version} loaded the run. The turns before it were " \
        "played under an earlier version and are not shown"
      end
    end
  end
end
