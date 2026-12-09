require "../spec_helper"

Spectator.describe "the names of the dungeon and the amulet" do
  alias Game = Roguelike::Game
  alias Rng = Roguelike::Rng
  alias Save = Roguelike::Save
  alias World = Roguelike::World

  AMULETS = [
    "The Mighty Amulet of MacGuffin",
    "The Dire Amulet of Direness",
    "The One, True Amulet",
    "The Amulet of Blatant Plot Device",
    "The Amulet of Unspecified Power",
    "The Ancient Amulet of Antiquity",
    "The Extremely Important Amulet",
    "The Amulet at the Bottom of the Dungeon",
    "The Legendary Amulet of Legend",
    "The Amulet of Gosh, Whatever, Sheesh",
  ]

  DUNGEONS = [
    "The Legendary Dungeon",
    "The Famed Dungeon",
    "The Fated Dungeon",
    "The Renowned Dungeon",
    "The Infamous Dungeon",
    "The Storied Dungeon",
    "The Dungeon of Doom",
    "The Dungeon of Death",
    "The Dungeon of Distraction",
    "The Dungeon of the Depths",
    "The Dungeon of Deviousness",
    "The Dungeon of Destruction",
    "The Dungeon of Fear",
    "The Dungeon of Terror",
    "The Dungeon of Horror",
    "The Dungeon of Many Monsters",
  ]

  # *game* as a save holds it, with the world's fields changed by the block.
  def resaved(game : Game, & : Hash(String, JSON::Any) ->) : Game
    document = JSON.parse(game.to_json)
    yield document["world"].as_h
    Game.from_json document.to_json
  end

  # A seed whose names are not the first in either list.
  def unusual_seed : UInt64
    (0_u64..).find! { |seed| World.amulet(seed) != AMULETS.first && World.dungeon(seed) != DUNGEONS.first }
  end

  it "are drawn from the ten amulets and the sixteen dungeons" do
    expect(World::AMULETS).to eq AMULETS
    expect(World::DUNGEONS).to eq DUNGEONS
  end

  it "can be any of the 160 pairs, so the two are drawn apart" do
    pairs = (0_u64...20_000_u64).map { |seed| {World.amulet(seed), World.dungeon(seed)} }.to_set

    expect(pairs.size).to eq 160
    expect(pairs.map(&.[0]).to_set).to eq AMULETS.to_set
    expect(pairs.map(&.[1]).to_set).to eq DUNGEONS.to_set
  end

  it "are the same for the same seed" do
    (1_u64..5_u64).each do |seed|
      world = Game.dug(Rng.new seed).world

      expect(world.amulet_name).to eq World.amulet(seed)
      expect(world.dungeon_name).to eq World.dungeon(seed)
      expect(Game.dug(Rng.new seed).lore.amulet).to eq World.amulet(seed)
    end
  end

  describe "the line a new run's log starts with" do
    it "keeps fabled before a dungeon of something" do
      expect(Game.fabled "The Dungeon of Doom").to eq "the fabled Dungeon of Doom"
      expect(Game.fabled "The Dungeon of the Depths").to eq "the fabled Dungeon of the Depths"
    end

    it "puts the dungeon's own adjective in place of fabled" do
      expect(Game.fabled "The Infamous Dungeon").to eq "the Infamous Dungeon"
      expect(Game.fabled "The Legendary Dungeon").to eq "the Legendary Dungeon"
    end

    it "names the dungeon and the amulet once, with the amulet's own article" do
      game = resaved(Game.dug Rng.new(7_u64)) do |world|
        world["amulet_name"] = JSON::Any.new "The Dire Amulet of Direness"
        world["dungeon_name"] = JSON::Any.new "The Dungeon of Doom"
      end

      expect(Game.arrival game.world).to eq "After many adventures and travels, you arrive at " \
                                            "the fabled Dungeon of Doom, where you believe you can " \
                                            "find The Dire Amulet of Direness. Will you survive and " \
                                            "return in triumph, or die like so many others before you?"
    end

    it "is written at turn 0, before the lines about the kit" do
      game = Game.start Rng.new(7_u64)

      expect(game.turn).to eq 0
      expect(game.log.lines).to eq [
        Game.arrival(game.world),
        "You are in a dungeon with a short sword, leather armor and a lit torch.",
        "You carry three spikes and a potion of minor healing. Press ? for the keys.",
      ]
      expect(game.log.lines.first).to contain World.amulet(7_u64)
      expect(game.log.lines.first).to contain World.dungeon(7_u64).lchop("The ")
    end
  end

  describe "a save" do
    it "holds both names" do
      game = Game.dug Rng.new(unusual_seed)
      world = JSON.parse(game.to_json)["world"]

      expect(world["amulet_name"].as_s).to eq game.world.amulet_name
      expect(world["dungeon_name"].as_s).to eq game.world.dungeon_name
    end

    it "keeps both names through the store" do
      seed = unusual_seed
      game = Game.dug Rng.new(seed)
      game.player.name = "keeper"
      root = Path[Dir.tempdir, "roguelike-names-spec-#{Random::Secure.hex(4)}"]

      begin
        store = Save::Store.under root
        store.write game, send: false
        loaded = store.read "keeper"

        expect(loaded.try &.world.amulet_name).to eq World.amulet(seed)
        expect(loaded.try &.world.dungeon_name).to eq World.dungeon(seed)
        expect(loaded.try &.lore.amulet).to eq World.amulet(seed)
      ensure
        FileUtils.rm_rf root
      end
    end

    it "shows the names it holds when the seed would give others" do
      game = Game.dug Rng.new(unusual_seed)
      loaded = resaved(game) do |world|
        world["amulet_name"] = JSON::Any.new AMULETS.first
        world["dungeon_name"] = JSON::Any.new DUNGEONS.first
      end

      expect(loaded.world.amulet_name).to eq AMULETS.first
      expect(loaded.world.dungeon_name).to eq DUNGEONS.first
      expect(loaded.lore.amulet).to eq AMULETS.first
      expect(loaded.lore.name Roguelike::Item.new(Roguelike::ItemKind::Amulet)).to eq AMULETS.first
    end

    it "without the names loads and takes the ones its seed gives" do
      seed = unusual_seed
      loaded = resaved(Game.dug Rng.new(seed)) do |world|
        world.delete "amulet_name"
        world.delete "dungeon_name"
      end

      expect(loaded.world.amulet_name).to eq World.amulet(seed)
      expect(loaded.world.dungeon_name).to eq World.dungeon(seed)
      expect(loaded.lore.amulet).to eq World.amulet(seed)
      expect(JSON.parse(loaded.to_json)["world"]["amulet_name"].as_s).to eq World.amulet(seed)
    end

    it "leaves the names out of the fingerprint" do
      game = Game.dug Rng.new(unusual_seed)
      renamed = resaved(game) do |world|
        world["amulet_name"] = JSON::Any.new AMULETS.first
        world["dungeon_name"] = JSON::Any.new DUNGEONS.first
      end

      expect(renamed.fingerprint).to eq game.fingerprint
      expect(renamed.fingerprint Roguelike::Fingerprint::Scheme::Canonical)
        .to eq game.fingerprint(Roguelike::Fingerprint::Scheme::Canonical)
    end
  end

  it "is kept by the copy of the lore that names everything" do
    game = Game.dug Rng.new(3_u64)

    expect(game.lore.revealed.amulet).to eq game.lore.amulet
  end
end
