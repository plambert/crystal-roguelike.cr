require "json"
require "../roguelike"

module Roguelike
  # Saved characters on disk.
  #
  # One character is one file: the whole `Game` written as JSON, under a
  # header saying who it is, which build wrote it, when, and how far they
  # have got. The header is first in the file, so `head` on one says who it
  # belongs to without reading the rest.
  #
  # Nothing here is a secret and nothing here is checked. A person who wants
  # to edit their character opens the file and edits it. The format is meant
  # to be read.
  module Save
    # Which shape of save this build writes and reads.
    #
    # A file in any other shape is refused and left on disk as it is. A file
    # with no `format` field is format 1.
    #
    # Format 2 keeps hit points in hundredths, for the character and for
    # every creature. A format 1 file holds whole hit points, which this
    # build would read as a hundredth of what they were.
    #
    # Format 3 gives every item a level and a quality in place of its `+N`.
    # A format 2 file would load every item at level 1 and quality 0.
    #
    # Format 4 gives a magic item its affixes. A format 3 file would load
    # every item plain.
    #
    # Format 5 marks an item unidentified and counts its uses. A format 4
    # file would load every item identified.
    FORMAT = 5

    # A file whose format is not `FORMAT`.
    class Refused < Exception
      # The format the file is in.
      getter format : Int32

      # The build that wrote it.
      getter version : String

      def initialize(@format : Int32, @version : String)
        super "the save is format #{@format}, written by #{@version}, " \
              "and this build reads format #{FORMAT}"
      end
    end

    # The header of a file, read without the game under it.
    #
    # The title menu lists every file this way, including those this build
    # cannot load, so a person sees every character they have.
    class Header
      include JSON::Serializable

      # What the person called the character, as they typed it.
      getter name : String

      # Which build wrote the file.
      getter version : String

      # Which shape the file is in. See `FORMAT`.
      getter format : Int32 = 1

      # When it was written.
      getter saved : Time

      # How many turns had been taken.
      getter turn : Int32

      # What level the character had reached.
      getter level : Int32

      # How the run stood. `Playing` for one still going.
      getter outcome : Outcome

      # `true` for a run carried on from a save the replay viewer wrote.
      # Left out of the file otherwise.
      @[JSON::Field(emit_null: false)]
      @disqualified : Bool? = nil

      def initialize(@name : String, @version : String, @format : Int32,
                     @saved : Time, @turn : Int32, @level : Int32,
                     @outcome : Outcome, disqualified : Bool = false)
        @disqualified = true if disqualified
      end

      # Whether the run was carried on from a save the replay viewer wrote.
      def disqualified? : Bool
        @disqualified == true
      end

      # Whether this build loads the file.
      def loadable? : Bool
        @format == FORMAT
      end
    end

    # What one file holds.
    #
    # The header fields are declared before the game, so they are written
    # before it. `Player#name` is what the character is called; `#name` here
    # repeats it so that the file says whose it is without parsing the game.
    class Held
      include JSON::Serializable

      # What the person called the character, as they typed it.
      getter name : String

      # Which build wrote the file.
      getter version : String

      # Which shape the file is in. See `FORMAT`.
      getter format : Int32 = 1

      # When it was written.
      getter saved : Time

      # How many turns had been taken.
      getter turn : Int32

      # What level the character had reached.
      getter level : Int32

      # How the run stood. `Playing` for one still going.
      getter outcome : Outcome

      # The replay log recording the run, and the pause written with this
      # save. `nil` when nothing was recording it.
      getter replay : Replay::Mark?

      # `true` for a run carried on from a save the replay viewer wrote, as
      # `Game#disqualified?` says. Left out of the file otherwise, so the
      # title screen reads it from the header.
      @[JSON::Field(emit_null: false)]
      @disqualified : Bool? = nil

      # The run.
      getter game : Game

      def initialize(@name : String, @version : String, @saved : Time,
                     @turn : Int32, @level : Int32, @outcome : Outcome,
                     @game : Game, @replay : Replay::Mark? = nil)
        @format = FORMAT
        @disqualified = true if @game.disqualified?
      end

      # Whether the run was carried on from a save the replay viewer wrote.
      def disqualified? : Bool
        @disqualified == true || @game.disqualified?
      end

      # Refuses a file in another format.
      #
      # The game in such a file has been read by then, but it was read in
      # this build's units, so nothing of it is kept.
      def after_initialize : Nil
        raise Refused.new @format, @version unless @format == FORMAT
      end

      # What *game* is written out as, now.
      #
      # A run being recorded gets a pause in its log, and the save names it.
      # *sent* says whether the save goes in the outbox.
      def self.of(game : Game, sent : Bool = true) : Held
        mark = game.pause sent
        new game.player.name, VERSION, Time.utc, game.turn,
          game.player.level, game.outcome, game, mark
      end

      # What *game* is written out as, now, with nothing added to its log.
      #
      # The copy names no pause, so a load of it opens a log of its own
      # rather than carrying on the one the running game writes.
      def self.unmarked(game : Game) : Held
        new game.player.name, VERSION, Time.utc, game.turn,
          game.player.level, game.outcome, game
      end

      # The run, told which save it came from at *path*.
      #
      # The first action after this opens the log, and the log goes on in the
      # file this save names.
      def carried(path : Path) : Game
        @game.carry_on Replay::Carried.new(path.to_s, @saved, @turn,
          @replay.try(&.log), @replay.try(&.pause))
        @game
      end
    end

    # What a name is called on disk.
    #
    # A modern filesystem takes almost any name, so this is not about what a
    # filesystem allows. It is about what a person can type at a shell without
    # quoting, and what cannot be mistaken for a path. A letter, a digit, a
    # dash, an underscore and a dot survive; every other character becomes one
    # dash, and a run of dashes becomes one.
    #
    # Letters keep their case and keep their accents, so "Gúnther the Bold"
    # is `Gúnther-the-Bold`. Two names that differ only in case share a file
    # on a filesystem that ignores case, which is most of them on this
    # platform.
    #
    # Answers an empty string for a name with nothing usable in it. A caller
    # refuses that rather than writing a file called nothing.
    def self.slug(name : String) : String
      kept = String.build do |made|
        name.strip.each_char do |char|
          made << (usable?(char) ? char : '-')
        end
      end

      kept = kept.gsub(/-+/, '-').strip '-'
      return "" if kept.empty? || kept == "." || kept == ".."

      kept = kept.byte_slice 0, Math.min(kept.bytesize, MOST_BYTES)
      reserved?(kept) ? "#{kept}_" : kept
    end

    # The names Windows keeps for devices, which no file can have, with or
    # without an extension: a character called Con cannot be saved as
    # `Con.json`. Kept out on every platform, so that a save copied from one
    # to another keeps its name.
    RESERVED = %w[CON PRN AUX NUL] + (1..9).flat_map { |number| ["COM#{number}", "LPT#{number}"] }

    # Whether *slug*, up to its first dot, is one of `RESERVED`.
    private def self.reserved?(slug : String) : Bool
      RESERVED.includes? slug.split('.', 2).first.upcase
    end

    # The most bytes a file name takes, leaving room for the extension.
    #
    # Most filesystems stop at 255 bytes. This is well inside that, and long
    # enough for any name a person types.
    MOST_BYTES = 96

    # Whether *char* goes into a file name as itself.
    private def self.usable?(char : Char) : Bool
      char.letter? || char.number? || char == '-' || char == '_' || char == '.'
    end

    # Three directories of characters: the ones still being played, the ones
    # who died, and the ones who came out alive.
    #
    # A caller holds one of these. Nothing in the game reaches for the default
    # directories on its own, so a spec drives a store on a temporary
    # directory and a run drives the one under the person's home.
    class Store
      # Where a character still being played is written.
      getter directory : Path

      # Where a character who died goes.
      getter deaths : Path

      # Where a character who came out alive goes.
      getter wins : Path

      # What one file is called, after the character's slug.
      EXTENSION = ".json"

      # What the three directories are called under the game's own.
      SAVES  = "saves"
      DEATHS = "deaths"
      WINS   = "wins"
      LOCKS  = "locks"

      def initialize(@directory : Path, @deaths : Path, @wins : Path)
      end

      # The state directory the three directories are in.
      def root : Path
        @directory.parent
      end

      # The store this game saves to, under the XDG state directory.
      #
      # `$XDG_STATE_HOME/roguelike` when that is set and absolute, and
      # `~/.local/state/roguelike` when it is not. That is what the XDG base
      # directory specification says to do.
      def self.default : Store
        under Path[Save.state_home] / "roguelike"
      end

      # A store on the three directories under *root*.
      def self.under(root : Path) : Store
        new root / SAVES, root / DEATHS, root / WINS
      end

      # Where a run that ended with *outcome* is kept.
      #
      # A character who died goes among the deaths. Everyone else goes among
      # the wins. A character who climbed down and out won, and one who
      # climbed back out the way they came in is alive, which is the thing the
      # two directories tell apart.
      def ended(outcome : Outcome) : Path
        outcome.died? ? @deaths : @wins
      end

      # Where the character called *name* is written.
      def path(name : String) : Path
        slug = Save.slug name
        raise ArgumentError.new "#{name.inspect} makes no file name" if slug.empty?

        @directory / "#{slug}#{EXTENSION}"
      end

      # The file a process locks while it plays the character called *name*.
      # See `Lock`.
      #
      # Two names that make one save file make one lock file as well.
      def lock_path(name : String) : Path
        slug = Save.slug name
        raise ArgumentError.new "#{name.inspect} makes no file name" if slug.empty?

        root / LOCKS / "#{slug}.lock"
      end

      # Takes the lock on the character called *name*. Answers `nil` when
      # another window has that character open.
      def lock(name : String) : Lock?
        Lock.take lock_path(name)
      end

      # Whether another window has the character called *name* open.
      def open_elsewhere?(name : String) : Bool
        Lock.held? lock_path(name)
      rescue ArgumentError
        false
      end

      # Whether there is a file for *name*.
      def holds?(name : String) : Bool
        File.exists? path(name)
      rescue ArgumentError
        false
      end

      # Writes *game*. Answers where it went.
      #
      # The file is written beside itself and renamed over the old one, so a
      # crash partway through leaves the last good save where it was rather
      # than half of a new one.
      #
      # The save of a run that is over joins the parcel its footer packed, so
      # the end of a run is sent with the state it ended in.
      #
      # *send* false writes the file and packs no parcel. The pause still goes
      # in the log, because the save names it and a load carries on from it.
      #
      # A save with nothing acted since the last one sent packs no parcel
      # either. The parcel before it carries the same run, as when the stairs
      # save and a quit right after it would send two copies.
      def write(game : Game, send : Bool = true) : Path
        wanted = path game.player.name
        Dir.mkdir_p @directory

        packed = send && (game.unsent? || !game.ending.nil?)
        temporary = Path["#{wanted}.writing"]
        held = Held.of game, send
        File.open(temporary, "w") { |file| held.to_pretty_json file }
        File.rename temporary, wanted

        Submit.saved game, held.replay || game.ending, wanted if packed
        wanted
      end

      # Who already has the file that *name* would be written to.
      #
      # Answers `nil` when there is no file, and `nil` when the file belongs
      # to a character called exactly *name*. That character is the person
      # carrying on rather than somebody in the way.
      #
      # Answers a name otherwise: the character's own when the file parses,
      # and the file's own when it does not. A file nobody can read is still
      # a file a new run must not write over.
      def taken_by(name : String) : String?
        found = path name
        return unless File.exists? found

        whose = header name
        return if whose && whose.name == name

        whose.try(&.name) || found.basename(EXTENSION)
      rescue ArgumentError
        nil
      end

      # The character called *name*, or `nil` for one this store has not got.
      #
      # A file that will not parse answers `nil` as well, and so does a file
      # in another format. A save from a build whose fields have moved is not
      # worth stopping the game over, and the file is left where it is for a
      # person to look at.
      def read(name : String) : Game?
        held(name).try &.game
      end

      # :ditto:
      def held(name : String) : Held?
        found = path name
        return unless File.exists? found

        text = File.read found
        return unless Header.from_json(text).loadable?

        Held.from_json text
      rescue ArgumentError | JSON::ParseException | IO::Error | Refused
        nil
      end

      # The header of the file for *name*, whatever its format. `nil` when
      # there is no file or it will not parse.
      def header(name : String) : Header?
        found = path name
        return unless File.exists? found

        Header.from_json File.read(found)
      rescue ArgumentError | JSON::ParseException | IO::Error
        nil
      end

      # Every character in the store, the most recently written first.
      #
      # The order comes from when each file was last written rather than from
      # the `saved` field in it. The field is written to the second and two
      # saves can land in the same one; the filesystem counts smaller.
      #
      # Only the headers are read. A file in another format is listed, and
      # `Header#loadable?` says so. A file that will not parse is left out,
      # because there is nothing in it to show.
      def characters : Array(Header)
        listed @directory
      end

      # Every character in *where*, the most recently written first.
      private def listed(where : Path) : Array(Header)
        return [] of Header unless Dir.exists? where

        found = Dir.glob where / "*#{EXTENSION}"
        found.sort_by! { |name| -File.info(name).modification_time.to_unix_ms }

        found.compact_map { |name| Header.from_json File.read(name) rescue nil }
      end

      # Takes the character called *name* out of the store.
      def remove(name : String) : Bool
        File.delete? path(name)
      rescue ArgumentError
        false
      end

      # Takes the character called *name* out of the saves and puts them where
      # a run that ended with *outcome* goes. Answers where they went, or
      # `nil` when there was no file.
      #
      # The name is free afterwards. A person whose character died starts
      # again under the same name, and the run that ended is still on disk for
      # them to read.
      def retire(name : String, outcome : Outcome,
                 at : Time = Time.local) : Path?
        from = path name
        return unless File.exists? from

        where = ended outcome
        Dir.mkdir_p where
        wanted = ending name, outcome, at
        File.rename from, wanted

        wanted
      rescue ArgumentError
        nil
      end

      # What a retired character's file is called.
      #
      # The slug with the time the run ended after it, so one name can end
      # many times and every ending is kept. A second ending in the same
      # second takes a count as well.
      def ending(name : String, outcome : Outcome,
                 at : Time = Time.local) : Path
        slug = Save.slug name
        raise ArgumentError.new "#{name.inspect} makes no file name" if slug.empty?

        where = ended outcome
        stamp = at.to_s "%Y%m%d-%H%M%S"
        wanted = where / "#{slug}-#{stamp}#{EXTENSION}"

        count = 2
        while File.exists? wanted
          wanted = where / "#{slug}-#{stamp}-#{count}#{EXTENSION}"
          count += 1
        end

        wanted
      end

      # Every character who died, the most recently written first.
      def died : Array(Header)
        listed @deaths
      end

      # Every character who came out alive, the most recently written first.
      def won : Array(Header)
        listed @wins
      end
    end

    # A copy refused because something is already at its path.
    class Occupied < Exception
      # Where the copy would have gone.
      getter path : Path

      def initialize(@path : Path)
        super "#{@path} already exists"
      end
    end

    # Writes a copy of *game* to *path*. Answers where it went.
    #
    # The copy holds what `Store#write` would, except that no pause goes in
    # the log and no parcel is packed, so the running game goes on as if
    # nothing had been written. A relative *path* is taken from the working
    # directory. Missing directories above it are made.
    #
    # Raises `Occupied` for a file already at *path*, unless *overwrite*.
    # Raises `IO::Error` for a path that cannot be written.
    def self.copy(game : Game, path : Path, overwrite : Bool = false) : Path
      wanted = path.expand Dir.current
      raise Occupied.new wanted if !overwrite && File.exists?(wanted)

      Dir.mkdir_p wanted.parent
      temporary = Path["#{wanted}.writing"]
      begin
        File.open(temporary, "w") { |file| Held.unmarked(game).to_pretty_json file }
        File.rename temporary, wanted
      rescue error : IO::Error
        File.delete? temporary
        raise error
      end

      wanted
    end

    # Where state files go, as the XDG base directory specification says.
    #
    # `$XDG_STATE_HOME` when it is set and absolute. A relative value is
    # ignored, which is what the specification asks for.
    #
    # Windows has no XDG directories. A program's own files go in
    # `%LOCALAPPDATA%` there, the folder that is not copied between machines,
    # and a person who set `XDG_STATE_HOME` anyway still gets it.
    def self.state_home : String
      held = ENV["XDG_STATE_HOME"]?
      return held if held && Path.new(held).absolute?

      {% if flag?(:win32) %}
        local = ENV["LOCALAPPDATA"]?
        return local if local && Path.new(local).absolute?

        Path.home.join("AppData", "Local").to_s
      {% else %}
        Path.home.join(".local", "state").to_s
      {% end %}
    end
  end
end
