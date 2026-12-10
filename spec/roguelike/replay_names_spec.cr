require "../spec_helper"
require "../support/recording"

Spectator.describe "the names in a replay's header" do
  alias Header = Roguelike::Replay::Header
  alias Verifier = Roguelike::Replay::Verifier
  alias World = Roguelike::World

  # The golden recording's header, with its fields changed by the block.
  def golden_header(& : Hash(String, JSON::Any) ->) : Header
    line = File.read_lines(Recording.golden).first
    document = JSON.parse(line).as_h
    yield document
    Header.from_json document.to_json
  end

  it "are written by a recorded run" do
    path = (Recording.directory / "names-#{Random.rand UInt32}.jsonl").to_s
    game = Recording.played path, turns: 3
    header = Recording.read(path).header

    expect(header.amulet_name).to eq game.world.amulet_name
    expect(header.dungeon_name).to eq game.world.dungeon_name
  end

  it "come back from the header's JSON as they went in" do
    header = golden_header do |document|
      document["amulet_name"] = JSON::Any.new "The One, True Amulet"
      document["dungeon_name"] = JSON::Any.new "The Dungeon of Fear"
    end
    again = Header.from_json header.to_json

    expect(again.amulet_name).to eq "The One, True Amulet"
    expect(again.dungeon_name).to eq "The Dungeon of Fear"
    expect(again.with_continued(nil).amulet_name).to eq "The One, True Amulet"
    expect(again.with_continued(nil).dungeon_name).to eq "The Dungeon of Fear"
  end

  it "are what a rebuilt run shows when the header has them" do
    seed = Recording.read(Recording.golden).header.seed
    amulet = World::AMULETS.find! { |name| name != World.amulet(seed) }
    dungeon = World::DUNGEONS.find! { |name| name != World.dungeon(seed) }
    header = golden_header do |document|
      document["amulet_name"] = JSON::Any.new amulet
      document["dungeon_name"] = JSON::Any.new dungeon
    end

    game = Verifier.rebuild header

    expect(game.world.amulet_name).to eq amulet
    expect(game.world.dungeon_name).to eq dungeon
    expect(game.lore.amulet).to eq amulet
  end

  # The golden recording's header without the names, as a build before
  # them wrote it.
  def nameless : Header
    golden_header do |document|
      document.delete "amulet_name"
      document.delete "dungeon_name"
    end
  end

  it "fall back to the seed's names when the header has none" do
    header = nameless
    expect(header.amulet_name).to be_nil

    game = Verifier.rebuild header

    expect(game.world.amulet_name).to eq World.amulet(header.seed)
    expect(game.world.dungeon_name).to eq World.dungeon(header.seed)
    expect(game.lore.amulet).to eq World.amulet(header.seed)
  end

  it "leave a header without them written without them" do
    header = nameless

    expect(header.to_json).not_to contain "amulet_name"
    expect(header.to_json).not_to contain "dungeon_name"
  end
end
