require "compress/gzip"
require "../spec_helper"
require "../support/recording"

# A save written from a recorded run, and the disqualified mark it carries.
Spectator.describe Roguelike::Replay::Saving do
  alias Game = Roguelike::Game
  alias Log = Roguelike::Replay::Log
  alias Meta = Roguelike::Submit::Meta
  alias Placards = Roguelike::Ui::Placards
  alias Play = Roguelike::Ui::Play
  alias Save = Roguelike::Save
  alias Saving = Roguelike::Replay::Saving
  alias Viewer = Roguelike::Replay::Viewer

  # A viewer on the replay the specs ship with, at the last point at or
  # before *turn*.
  def viewing(turn : Int32 = 30) : Viewer
    found = Viewer.open Recording.golden, keeps: false
    found.by_turn turn
    found
  end

  # A copy of the golden replay whose checkpoint on *turn* records a
  # fingerprint no run has.
  def tampered(turn : Int32) : Path
    lines = File.read_lines(Recording.golden).map do |line|
      next line unless line.includes?(%("type":"check")) && line.includes?(%("turn":#{turn},))

      line.sub(/"state":"[^"]+"/, %("state":"sha256s:#{"0" * 64}"))
    end
    raise "the golden replay has no checkpoint on turn #{turn}" if lines == File.read_lines(Recording.golden)

    path = Recording.directory / "tampered-#{Random.rand UInt32}.jsonl"
    File.write path, lines.join('\n') + '\n'
    path
  end

  # The turns the golden replay's checkpoints are on.
  def checkpoints : Array(Int32)
    Recording.read(Recording.golden).records.compact_map(&.as?(Roguelike::Replay::Check).try(&.turn))
  end

  describe "the offered name" do
    it "is the recorded name with the turn after it" do
      found = viewing 30

      expect(Saving.offered(found)).to eq "tester-#{found.turn}"
      expect(found.turn).to be <= 30
    end
  end

  describe "writing" do
    it "writes a save the store loads, with no link to the replay log" do
      store = Playing.store
      found = viewing 30
      path = Saving.write found, "tester-30", store

      expect(path).to eq store.path("tester-30")
      held = store.held("tester-30").as(Save::Held)
      expect(held.replay).to be_nil
      expect(held.name).to eq "tester-30"
      expect(held.format).to eq Save::FORMAT
      expect(held.game.player.name).to eq "tester-30"
      expect(held.game.turn).to eq found.turn
      expect(held.game.player.at).to eq found.game.player.at
      expect(store.taken_by("tester-30")).to be_nil
    end

    it "leaves the viewer where it stood" do
      found = viewing 30
      before = found.game.fingerprint
      at = found.at
      Saving.write found, "tester-still", Playing.store

      expect(found.at).to eq at
      expect(found.game.fingerprint).to eq before
    end

    it "refuses a name already in the saves directory" do
      store = Playing.store
      Saving.write viewing(30), "taken", store

      expect { Saving.write viewing(40), "taken", store }.to raise_error(Saving::Refused, /already taken/)
    end

    it "refuses the recorded character's own name" do
      expect { Saving.write viewing(30), "tester", Playing.store }.to raise_error(Saving::Refused, /own name/)
    end

    it "refuses a name that makes no file name" do
      expect { Saving.write viewing(30), "///", Playing.store }.to raise_error(Saving::Refused, /no file name/)
    end
  end

  describe "verification" do
    it "allows a point whose next checkpoint agrees" do
      expect(viewing(10).unverified).to be_nil
      expect(viewing(0).unverified).to be_nil
    end

    it "refuses a point past the last fingerprint the file holds" do
      found = viewing 10_000

      expect(found.done?).to be_true
      expect(found.unverified).to match(/nothing in the file after turn/)
      expect { Saving.write found, "late", Playing.store }.to raise_error(Saving::Refused)
    end

    it "refuses a point after the run has differed from the file" do
      second = checkpoints[1]
      found = Viewer.open tampered(second), keeps: false
      found.by_turn second + 5

      expect(found.unverified).to match(/differs from the file by this point/)
      found.close
    end

    it "refuses a point whose next checkpoint differs" do
      second = checkpoints[1]
      found = Viewer.open tampered(second), keeps: false
      found.by_turn checkpoints[0] + 1

      expect(found.unverified).to match(/differs from the file soon after this point/)
      found.close
    end

    it "allows a point before a difference further on" do
      second = checkpoints[1]
      found = Viewer.open tampered(second), keeps: false
      found.by_turn checkpoints[0] - 3

      expect(found.unverified).to be_nil
      found.close
    end
  end

  describe "replay save" do
    it "writes the save at the last point at or before the turn" do
      store = Playing.store
      command = Roguelike::Cli::SavingAt.parse ["--turn", "40", Recording.golden.to_s]
      output = IO::Memory.new
      errors = IO::Memory.new

      expect(command.written(store, output, errors)).to be_true
      held = store.characters.first
      expect(held.turn).to be <= 40
      expect(held.name).to eq "tester-#{held.turn}"
      expect(held.disqualified?).to be_true
      expect(output.to_s).to contain "saved tester-#{held.turn} at turn #{held.turn} to #{store.path held.name}"
      expect(output.to_s).to contain "crystal-roguelike --character tester-#{held.turn}"
      expect(errors.to_s).to be_empty
    end

    it "takes a name, and refuses one already taken" do
      store = Playing.store
      named = Roguelike::Cli::SavingAt.parse ["--turn", "40", "--name", "Ketaern again", Recording.golden.to_s]
      expect(named.written(store, IO::Memory.new, IO::Memory.new)).to be_true
      expect(store.holds?("Ketaern again")).to be_true

      errors = IO::Memory.new
      expect(named.written(store, IO::Memory.new, errors)).to be_false
      expect(errors.to_s).to contain "already taken"
    end

    it "says why nothing was written when --turn is missing" do
      errors = IO::Memory.new
      command = Roguelike::Cli::SavingAt.parse [Recording.golden.to_s]

      expect(command.written(Playing.store, IO::Memory.new, errors)).to be_false
      expect(errors.to_s).to contain "--turn"
    end
  end

  describe "the viewer's S key" do
    it "is in the transport line and in the viewer's keys" do
      run = Playing.open viewer: Viewer.open(Recording.golden)
      _match, binding = run.play.bindings.lookup TermBuf::Key.parse("S")

      expect(Play::TRANSPORT_KEYS).to contain "S save"
      expect(binding).not_to be_nil
      expect(run.play.sections.any? { |section| section.title == "playing the run" }).to be_true
      run.viewer.try &.close
    end

    it "asks for a name with the offer, and saves under it on Enter" do
      store = Playing.store
      run = Playing.open viewer: Viewer.open(Recording.golden)
      run.play.replay_saves = store
      10.times { run.press "l" }
      run.press "S"

      viewer = run.viewer.as(Viewer)
      offered = Saving.offered viewer
      expect(run.entry.asking?).to be_true
      expect(run.entry.question).to eq Play.save_question(offered)
      expect(run.entry.field.placeholder).to eq offered

      run.press "Enter"
      expect(store.holds?(offered)).to be_true
      expect(run.game.log.lines.join('\n')).to contain "Saved #{offered} at turn #{viewer.turn}"
      expect(run.said).to contain "--character #{offered}"
      viewer.close
    end

    it "asks again when the name is taken" do
      store = Playing.store
      run = Playing.open viewer: Viewer.open(Recording.golden)
      run.play.replay_saves = store
      10.times { run.press "l" }
      viewer = run.viewer.as(Viewer)
      Saving.write viewer, Saving.offered(viewer), store

      run.press "S"
      run.press "Enter"
      expect(run.entry.asking?).to be_true
      expect(run.entry.question).to contain "already taken"
      viewer.close
    end

    it "refuses an unverified point without asking" do
      run = Playing.open viewer: Viewer.open(Recording.golden)
      run.play.replay_saves = Playing.store
      run.press "g"
      run.type "10000"
      run.press "Enter"
      run.press "S"

      expect(run.entry.asking?).to be_false
      expect(run.said).to contain "Not saved: nothing in the file after turn"
      run.viewer.try &.close
    end
  end
end

Spectator.describe "a disqualified run" do
  alias Game = Roguelike::Game
  alias Log = Roguelike::Replay::Log
  alias Meta = Roguelike::Submit::Meta
  alias Placards = Roguelike::Ui::Placards
  alias Save = Roguelike::Save
  alias Saving = Roguelike::Replay::Saving
  alias Viewer = Roguelike::Replay::Viewer

  # A store holding a save written from the golden replay, and its name.
  def saved : {Save::Store, String}
    store = Playing.store
    viewer = Viewer.open Recording.golden, keeps: false
    viewer.by_turn 30
    Saving.write viewer, "copied", store
    {store, "copied"}
  end

  # Plays *count* actions drawn from `Game#legal`.
  def play(game : Game, count : Int32) : Game
    rng = Roguelike::Rng.new 7_u64, 3_u64
    count.times do
      break if game.over?

      wanted = game.legal.reject Roguelike::Action::Ascend
      break if wanted.empty?

      game.perform wanted.sample(rng)
    end
    game
  end

  it "carries the mark in the save's header and in the run" do
    store, name = saved
    text = File.read store.path(name)

    expect(JSON.parse(text)["disqualified"]).to eq JSON::Any.new(true)
    expect(JSON.parse(text)["game"]["disqualified"]).to eq JSON::Any.new(true)
    expect(store.characters.first.disqualified?).to be_true
    expect(store.held(name).as(Save::Held).game.disqualified?).to be_true
  end

  it "leaves the mark out of an ordinary run's save and fingerprint" do
    game = Game.dug Roguelike::Rng.new(Recording::SEED)

    expect(game.to_json).not_to contain "disqualified"
    expect(Save::Held.unmarked(game).to_json).not_to contain "disqualified"
    expect(Meta.of(game, "ab" * 16).to_json).not_to contain "disqualified"
  end

  it "keeps the mark through a later save and load, and a new log records it" do
    store, name = saved
    where = Recording.directory / "disqualified-#{Random.rand UInt32}"
    Dir.mkdir_p where

    Log.pattern = where.to_s
    begin
      game = store.held(name).as(Save::Held).carried(store.path(name))
      play game, 5
      store.write game
      Log.ended nil

      again = store.held(name).as(Save::Held)
      expect(again.disqualified?).to be_true
      expect(again.game.disqualified?).to be_true
      expect(again.replay).not_to be_nil
    ensure
      Log.ended nil
      Log.pattern = nil
    end

    logs = Dir.children(where).select(&.ends_with? ".jsonl")
    expect(logs.size).to eq 1
    reading = Recording.read where / logs.first
    expect(reading.header.player).to eq name
    expect(reading.header.disqualified?).to be_true
    expect(reading.header.run).not_to be_nil
    expect(reading.header.continued.try(&.log)).to be_nil
    expect(File.read_lines(where / logs.first).first).to contain %("disqualified":true)

    events = Dir.children(where).find!(&.ends_with? ".events.jsonl.gz")
    first = File.open(where / events) do |file|
      Compress::Gzip::Reader.open(file, &.gets.to_s)
    end
    expect(JSON.parse(first)["disqualified"]).to eq JSON::Any.new(true)
  end

  it "labels the upload metadata" do
    store, name = saved
    game = store.held(name).as(Save::Held).game
    meta = Meta.of game, "ab" * 16

    expect(meta.disqualified?).to be_true
    expect(JSON.parse(meta.to_json)["disqualified"]).to eq JSON::Any.new(true)
    expect(Meta.from_json(meta.to_json).disqualified?).to be_true
  end

  it "keeps the mark in the death record" do
    store, name = saved
    game = store.held(name).as(Save::Held).game
    store.retire name, Roguelike::Outcome::Died

    expect(game.disqualified?).to be_true
    expect(store.died.first.disqualified?).to be_true
    expect(store.died.first.name).to eq name
  end

  it "is labeled on the title screen and on the ending screen" do
    store, name = saved
    header = store.characters.first
    game = store.held(name).as(Save::Held).game

    expect(Placards.saved_row(header)).to end_with Placards::DISQUALIFIED_MARK
    expect(Placards.ending(game)).to contain Placards::DISQUALIFIED_LINE
    expect(Placards.ending(Game.dug(Roguelike::Rng.new(Recording::SEED)))).not_to contain Placards::DISQUALIFIED_LINE
  end

  it "has no way to be cleared" do
    found = {{ Roguelike::Game.methods.map(&.name.stringify).select(&.starts_with?("disqualif")) }}

    expect(found.sort).to eq ["disqualified?", "disqualify"]
  end
end
