require "digest/sha256"
require "../roguelike"
require "./submit/endpoint"
require "./submit/meta"
require "./submit/parcel"
require "./submit/outbox"
require "./submit/progress"
require "./submit/client"
require "./submit/consent"

module Roguelike
  # Sending replay logs to the developer.
  #
  # A run that is recorded can be sent, with the save it was written with,
  # so that a bug found in play can be reproduced. Each send is a `Parcel`
  # in the `Outbox` directory. `Save::Store#write` and `Replay::Log#finish`
  # put parcels there while a run is played. `.flush` sends them when the
  # process has given the terminal back, so a send never holds up a turn.
  #
  # Nothing is sent without the person's agreement. `Consent` asks once and
  # keeps the answer. `--autosubmit` turns the feature on and
  # `--no-autosubmit` turns it off. A test build has it on by default, and
  # every other build has it off. That default is the only way the two
  # builds differ here.
  module Submit
    # The token a request carries. It tells the server a game sent the
    # request. It is public, and it is not a credential.
    TOKEN = "crystal-roguelike-test"

    # The largest file the server takes, in bytes.
    LIMIT = 32 * 1024 * 1024

    # What this binary was built for, as the server names platforms.
    PLATFORM = {{ (flag?(:darwin) ? "macos" : flag?(:linux) ? "linux" : flag?(:win32) ? "windows" : "other") +
                  "-" + (flag?(:aarch64) ? "aarch64" : flag?(:x86_64) ? "x86_64" : "other") }}

    # Where parcels wait to be sent, or `nil` when nothing is sent.
    class_property outbox : Outbox? = nil

    # Settings the terminal side reports, such as the theme, or `nil`
    # outside an interactive game. `Session` sets it.
    class_property display : Proc(Hash(String, JSON::Any))? = nil

    # What a parcel's meta reports as the person's settings: each setting of
    # `Options.current` but the text ones, then what `.display` adds. `nil`
    # when there are none, as in the bot and the specs.
    def self.settings : Hash(String, JSON::Any)?
      found = Options.current.try(&.report) || {} of String => JSON::Any
      @@display.try &.call.each { |key, value| found[key] ||= value }
      found unless found.empty?
    end

    # What the outbox directory is called under the game's own.
    OUTBOX = "outbox"

    # The game's own state directory. See `Save::Store.default`.
    def self.root : Path
      Path[Save.state_home] / "roguelike"
    end

    # Decides whether this process sends, and asks the person if it has to.
    #
    # *wanted* is what the command line said, or the build's default.
    # *explicit* is whether `--autosubmit` was typed, which asks again after
    # an earlier no. Nobody is asked unless *input* is a terminal.
    #
    # Sending needs a log. When this process would otherwise record nothing,
    # agreeing turns recording on in the test logs directory.
    def self.arrange(wanted : Bool, explicit : Bool, root : Path = Submit.root,
                     input : IO = STDIN, output : IO = STDOUT) : Bool
      return false unless wanted

      consent = Consent.new root
      agreed = consent.answer
      agreed = nil if explicit && agreed == false

      if agreed.nil?
        tty = input.as?(IO::FileDescriptor).try(&.tty?) || false
        return false unless tty

        agreed = consent.ask input, output
      end

      return false unless agreed

      @@outbox = Outbox.new root / OUTBOX
      Replay::Log.always ||= Replay::Log.test_logs
      true
    end

    # Puts a save and the log it paused in the outbox.
    #
    # *mark* is what the save names, the log file and its pause number,
    # which is the parcel's sequence number. A save of a run nothing records
    # has none, and nothing is sent for it. The save of a run that is over
    # names the parcel the footer packed, and the save is added to it.
    def self.saved(game : Game, mark : Replay::Mark?, save : Path) : Nil
      outbox = @@outbox
      return unless outbox && mark

      log = Path[mark.log]
      events = Submit.events_of game
      snapshot = Submit.snapshot_of game
      meta = Meta.of game, (game.log_id || Submit.log_id(log)), !events.nil?, !snapshot.nil?
      outbox.pack meta, mark.pause, log, save, events, snapshot
    rescue error : File::Error | IO::Error | JSON::Error | Replay::Error
      STDERR.puts "replay upload: #{error.message}"
    end

    # Puts a log that has just been closed in the outbox.
    #
    # The sequence number is one past the last pause, so the parcel for the
    # end of a run sorts after every save in it. *id* is the log's identity.
    # See `.log_id`.
    def self.closed(game : Game, log : Path, id : String, pauses : Int32) : Nil
      outbox = @@outbox
      return unless outbox

      events = Submit.events_of game
      snapshot = Submit.snapshot_of game
      meta = Meta.of game, id, !events.nil?, !snapshot.nil?
      outbox.pack meta, pauses + 1, log, nil, events, snapshot
    rescue error : File::Error | IO::Error | JSON::Error | Replay::Error
      STDERR.puts "replay upload: #{error.message}"
    end

    # Sends every parcel in the outbox to *url*, and says how it went on
    # *output*, one line per parcel. Each piece shows its progress on
    # *progress*.
    #
    # An empty *url* means this binary has nowhere to send to. The parcels
    # stay where they are and nothing is said.
    def self.flush(url : String = ENDPOINT, output : IO = STDOUT, progress : IO? = STDERR) : Nil
      outbox = @@outbox
      return unless outbox
      return if url.empty?

      outbox.flush Client.new(url, progress), output
    end

    # The events file *game* writes, when there is one on disk to pack.
    def self.events_of(game : Game) : Path?
      game.events_file.try { |path| path if File.exists? path }
    end

    # The latest snapshot *game*'s log names, when there is one on disk to
    # pack. Every parcel after it carries it, so each parcel's log has the
    # start a replay of it needs. See `Replay::Snapshot`.
    def self.snapshot_of(game : Game) : Path?
      game.snapshot_file.try { |path| path if File.file? path }
    end

    # The identity of the log at *path* for the server.
    #
    # It is 32 hex digits taken from the header, so a run carried on from a
    # save in another process keeps the identity of the file it goes on in.
    #
    # The header is the first line. Only its small fields are read, because
    # the header of a run carried on from a save holds the whole run. A
    # running game asks `Game#log_id`, which the log worked out as it opened.
    def self.log_id(path : Path) : String
      fields = File.open(path) { |file| Replay::HeaderFields.read file }
      raise Replay::Error.new "#{path} has no header" unless fields && fields.header?

      log_id Time.from_json(fields["started_at"]), UInt64.from_json(fields["seed"]),
        String.from_json(fields["player"])
    end

    # :ditto:
    def self.log_id(header : Replay::Header) : String
      log_id header.started_at, header.seed, header.player
    end

    # :ditto:
    def self.log_id(started_at : Time, seed : UInt64, player : String) : String
      Digest::SHA256.hexdigest("#{started_at.to_utc.to_rfc3339}|#{seed}|#{player}")[0, 32]
    end
  end
end
