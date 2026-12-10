require "compress/gzip"
require "../spec_helper"
require "../support/recording"

# A log carried on by another build, and the snapshot that build writes so a
# replay can start after the turns it cannot play.
Spectator.describe Roguelike::Replay::Snapshot do
  alias Game = Roguelike::Game
  alias Log = Roguelike::Replay::Log
  alias Replay = Roguelike::Replay
  alias Rng = Roguelike::Rng
  alias Save = Roguelike::Save
  alias Snapshot = Roguelike::Replay::Snapshot
  alias Start = Roguelike::Replay::Start
  alias Verifier = Roguelike::Replay::Verifier
  alias Viewer = Roguelike::Replay::Viewer

  NAME = "carried"

  # What the header says when the log was begun by another build.
  OLDER = "0.0.1+gold"

  # A directory of logs nothing else writes to.
  def logs : Path
    made = Recording.directory / "snapshot-#{Random.rand UInt32}"
    Dir.mkdir_p made
    made
  end

  # Plays *count* actions drawn from `Game#legal`, on a stream of *salt*.
  def play(game : Game, count : Int32, salt : UInt64) : Game
    rng = Rng.new Recording::SEED, salt
    count.times do
      break if game.over?

      wanted = game.legal.reject Roguelike::Action::Ascend
      break if wanted.empty?

      game.perform wanted.sample(rng)
    end
    game
  end

  # The one replay log in *where*.
  def only(where : Path) : Path
    found = Dir.children(where).select(&.ends_with? ".jsonl")
    raise "#{where} holds #{found.size} logs" unless found.size == 1

    where / found.first
  end

  # The lines of the log at *path*, with the header's version set to
  # *version*, as though another build had begun it.
  def begun_by(path : Path, version : String) : Nil
    lines = File.read_lines(path).map do |line|
      next line unless line.includes? %("type":"header")

      line.sub(/"game_version":"[^"]+"/, %("game_version":"#{version}"))
    end
    File.write path, lines.join('\n') + '\n'
  end

  # Records a run in *where*: 40 actions, a save, then a load and 40 more
  # actions. With *older*, the first part reads as written by another build.
  # Answers the store.
  def carried_on(where : Path, older : Bool = true) : Save::Store
    store = Playing.store
    Log.pattern = where.to_s
    begin
      game = Game.dug Rng.new(Recording::SEED)
      game.player.name = NAME
      play game, 40, 3_u64
      store.write game
      Log.ended nil
      begun_by only(where), OLDER if older

      loaded = store.held(NAME).as(Save::Held).carried(store.path(NAME))
      play loaded, 40, 5_u64
      store.write loaded
    ensure
      Log.ended nil
      Log.pattern = nil
    end
    store
  end

  # The resume line of the log at *path*.
  def resume_of(path : Path) : Replay::Resume
    Recording.read(path).records.find!(&.is_a?(Replay::Resume)).as(Replay::Resume)
  end

  # Writes over the state of the first checkpoint of the log at *path*, the
  # way a build under other rules would find it. The checkpoint is one
  # before the resume.
  def other_rules(path : Path) : Nil
    done = false
    lines = File.read_lines(path).map do |line|
      done = true if line.includes?(%("type":"resume"))
      next line if done || !line.includes?(%("type":"check"))

      done = true
      line.sub(/"state":"[^"]+"/, %("state":"sha256s:#{"0" * 64}"))
    end
    raise "no checkpoint before the resume" unless lines.any?(&.includes? "0" * 64)
    File.write path, lines.join('\n') + '\n'
  end

  describe "at a load" do
    it "is written when another build last wrote to the log" do
      where = logs
      carried_on where
      log = only where
      resume = resume_of log

      expect(resume.game_version).to eq "#{Roguelike::VERSION}+g#{Roguelike::BUILD}"
      name = resume.snapshot.as(String)
      expect(name).to eq Snapshot.path_for(log, 1).basename
      expect(resume.streams).to eq Replay::Streams.current
      expect(File.file?(where / name)).to be_true

      game = Snapshot.read where / name
      expect(game.turn).to eq resume.turn
      expect(game.agrees?(resume.state)).to be_true

      text = File.open(where / name) { |file| Compress::Gzip::Reader.open(file, &.gets_to_end) }
      expect(Save::Held.from_json(text).replay).to be_nil
    end

    it "is not written when the same build carries the log on" do
      where = logs
      carried_on where, older: false

      expect(resume_of(only where).snapshot).to be_nil
      expect(Dir.children(where).any?(&.includes? Snapshot::INFIX)).to be_false
    end

    it "is written again at each change of build, numbered" do
      where = logs
      store = carried_on where
      begun_by only(where), OLDER
      lines = File.read_lines only(where)
      lines = lines.map do |line|
        line.includes?(%("type":"resume")) ? line.sub(/"game_version":"[^"]+"/, %("game_version":"#{OLDER}")) : line
      end
      File.write only(where), lines.join('\n') + '\n'

      Log.pattern = where.to_s
      begin
        loaded = store.held(NAME).as(Save::Held).carried(store.path(NAME))
        play loaded, 5, 7_u64
      ensure
        Log.ended nil
        Log.pattern = nil
      end

      names = Recording.read(only where).records.compact_map(&.as?(Replay::Resume).try(&.snapshot))
      expect(names).to eq [Snapshot.path_for(only(where), 1).basename, Snapshot.path_for(only(where), 2).basename]
    end
  end

  describe "a replay of the log" do
    it "starts at the latest snapshot and says so" do
      where = logs
      carried_on where
      reading = Recording.read only(where)
      start = Start.of reading
      resume = resume_of only(where)

      expect(start.later?).to be_true
      expect(start.turn).to eq resume.turn
      expect(start.at).to eq reading.records.index!(&.is_a?(Replay::Resume)) + 1
      expect(start.note).to eq "the replay starts at turn #{resume.turn}, where version " \
                               "#{resume.game_version} loaded the run. The turns before it " \
                               "were played under an earlier version and are not shown"
    end

    it "verifies from the snapshot when the earlier turns followed other rules" do
      where = logs
      carried_on where
      other_rules only(where)
      report = Verifier.check only(where)

      expect(report.ok?).to be_true
      expect(report.to_s).to contain "\n  the replay starts at turn"
      after = Recording.read(only where).records.skip_while { |line| !line.is_a?(Replay::Resume) }
      expect(report.acts).to eq after.count(&.is_a?(Replay::Act))
    end

    it "is refused with the existing message when the snapshot is gone" do
      where = logs
      carried_on where
      other_rules only(where)
      File.delete where / resume_of(only where).snapshot.as(String)
      report = Verifier.check only(where)

      expect(report.ok?).to be_false
      expect(report.to_s).to contain "the run differs"
      expect(report.note).to be_nil
    end

    it "plays in the viewer from the snapshot" do
      where = logs
      carried_on where
      other_rules only(where)
      viewer = Viewer.open only(where), keeps: false
      resume = resume_of only(where)

      expect(viewer.turn).to eq resume.turn
      expect(viewer.start_note).to contain "starts at turn #{resume.turn}"
      while viewer.forward
      end
      expect(viewer.trouble).to be_nil
      viewer.close
    end

    it "shows the start in the viewer's log" do
      where = logs
      carried_on where
      run = Playing.open viewer: Viewer.open(only where)

      expect(run.game.log.lines).to contain Roguelike::Ui::Play.sentence(run.viewer.as(Viewer).start_note.as(String))
      run.viewer.try &.close
    end

    it "dumps and exports from the snapshot" do
      where = logs
      carried_on where
      other_rules only(where)

      dumped = Replay::Dump.run only(where), IO::Memory.new
      expect(dumped.ok?).to be_true
      expect(dumped.note).to contain "starts at turn"

      exported = Replay::Export.run only(where), IO::Memory.new
      expect(exported.ok?).to be_true
      expect(exported.to_s).to contain "starts at turn"
    end

    it "writes the events from the snapshot" do
      where = logs
      carried_on where
      other_rules only(where)
      target = where / "again.events.jsonl.gz"
      report = Replay::Backfill.run only(where), target

      expect(report.ok?).to be_true
      expect(report.message).to contain "starts at turn"
      first = File.open(target) do |file|
        Compress::Gzip::Reader.open(file) { |gzip| [gzip.gets.to_s, gzip.gets.to_s] }
      end
      expect(JSON.parse(first[0])["type"]).to eq JSON::Any.new("header")
      expect(JSON.parse(first[1])["type"]).to eq JSON::Any.new("resume")
    end

    it "saves from the snapshot with replay save" do
      where = logs
      carried_on where
      other_rules only(where)
      store = Playing.store
      resume = resume_of only(where)
      command = Roguelike::Cli::SavingAt.parse ["--turn", (resume.turn + 10).to_s, only(where).to_s]

      expect(command.written(store, IO::Memory.new, IO::Memory.new)).to be_true
      expect(store.characters.first.turn).to be >= resume.turn
    end
  end

  describe "before snapshots" do
    it "plays a log whose resume names another version from the header" do
      where = logs
      carried_on where, older: false
      lines = File.read_lines(only where).map do |line|
        line.includes?(%("type":"resume")) ? line.sub(/"game_version":"[^"]+"/, %("game_version":"#{OLDER}")) : line
      end
      File.write only(where), lines.join('\n') + '\n'
      report = Verifier.check only(where)

      expect(Start.of(Recording.read only(where)).later?).to be_false
      expect(report.ok?).to be_true
      expect(report.resumes).to eq 1
    end
  end

  describe ".find" do
    it "finds the snapshot an uploaded parcel carries" do
      where = logs
      File.write where / "003-replay.jsonl.gz", ""
      File.write where / "003-snapshot.json.gz", ""
      File.write where / "replay.jsonl.gz", ""
      File.write where / "snapshot.json.gz", ""

      expect(Snapshot.find(where / "003-replay.jsonl.gz", "x.snapshot-1.json.gz")).to eq where / "003-snapshot.json.gz"
      expect(Snapshot.find(where / "replay.jsonl.gz", "x.snapshot-1.json.gz")).to eq where / "snapshot.json.gz"
      expect(Snapshot.find(where / "other.jsonl", "x.snapshot-1.json.gz")).to be_nil
    end
  end

  describe "an upload" do
    it "packs the latest snapshot with each parcel after it" do
      where = logs
      outbox = Roguelike::Submit::Outbox.new where / "outbox"
      Roguelike::Submit.outbox = outbox
      begin
        carried_on where
      ensure
        Roguelike::Submit.outbox = nil
      end

      parcels = outbox.parcels.sort_by(&.seq)
      expect(parcels.first.meta.snapshot?).to be_false
      expect(parcels.last.meta.snapshot?).to be_true
      expect(parcels.last.pieces.map(&.kind)).to contain Roguelike::Submit::Parcel::SNAPSHOT
      packed = parcels.last.directory / Snapshot::UPLOADED
      expect(File.read(packed)).to eq File.read(where / resume_of(only where).snapshot.as(String))
      expect(JSON.parse(File.read(parcels.last.directory / "meta.json"))["snapshot"]).to eq JSON::Any.new(true)
    end
  end
end
