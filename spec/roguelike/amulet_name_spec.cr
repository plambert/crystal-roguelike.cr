require "../spec_helper"

Spectator.describe "the amulet's name" do
  alias Game = Roguelike::Game
  alias Lore = Roguelike::Lore
  alias Rng = Roguelike::Rng
  alias Save = Roguelike::Save

  NAMES = [
    "The Mighty Amulet of MacGuffin",
    "The Dire Amulet of Direness",
    "The One, True Amulet",
    "The Fabled Amulet of Plot Device",
    "The Amulet of Unspecified Power",
    "The Ancient Amulet of Antiquity",
    "The Extremely Important Amulet",
    "The Amulet at the Bottom of the Dungeon",
    "The Legendary Amulet of Legend",
    "The Amulet of Gosh, Whatever, Sheesh",
  ]

  it "is one of the ten names" do
    expect(Lore::AMULETS).to eq NAMES
  end

  it "can be each of the ten names" do
    found = (0_u64...1000_u64).map { |seed| Lore.amulet seed }.to_set

    expect(found).to eq NAMES.to_set
  end

  it "is the same for the same seed" do
    (1_u64..5_u64).each do |seed|
      expect(Game.dug(Rng.new seed).lore.amulet).to eq Lore.amulet(seed)
      expect(Game.dug(Rng.new seed).lore.amulet).to eq Game.dug(Rng.new seed).lore.amulet
    end
  end

  it "is named in a new run's log before anything happens" do
    game = Game.start Rng.new(7_u64)

    expect(game.turn).to eq 0
    expect(game.log.lines).to eq [
      "You are in a dungeon with a short sword, leather armor and a lit torch.",
      "You have come to this dungeon for #{Lore.amulet 7_u64}.",
      "You carry three spikes and a potion of minor healing. Press ? for the keys.",
    ]
  end

  it "is kept by a save and a load" do
    seed = (0_u64..).find! { |each| Lore.amulet(each) != NAMES.first }
    game = Game.dug Rng.new(seed)
    game.player.name = "keeper"
    root = Path[Dir.tempdir, "roguelike-amulet-spec-#{Random::Secure.hex(4)}"]

    begin
      store = Save::Store.under root
      store.write game, send: false
      loaded = store.read "keeper"

      expect(loaded.try &.lore.amulet).to eq Lore.amulet(seed)
      expect(Game.from_json(game.to_json).lore.amulet).to eq Lore.amulet(seed)
    ensure
      FileUtils.rm_rf root
    end
  end

  it "is kept by the copy of the lore that names everything" do
    game = Game.dug Rng.new(3_u64)

    expect(game.lore.revealed.amulet).to eq game.lore.amulet
  end
end
