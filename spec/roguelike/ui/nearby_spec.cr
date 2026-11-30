require "../../spec_helper"

Spectator.describe Roguelike::Ui::NearbyPane do
  alias Floor = Roguelike::Floor
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Monster = Roguelike::Monster
  alias NearbyPane = Roguelike::Ui::NearbyPane
  alias Player = Roguelike::Player
  alias Species = Roguelike::Species
  alias World = Roguelike::World

  # One room with the character on the up staircase in the middle.
  #
  # The sconce on the left wall is what a fixture example stands beside. The
  # room runs from column 1 to column 9.
  ROOM = [
    "###########",
    "#.........#",
    "#.........#",
    "#....<....#",
    "#.........#",
    "#.........#",
    "###########",
  ]

  # Where the character stands.
  HERE = {5, 3}

  # A run on the room, lit unless *dark*.
  def room(dark : Bool = false, at : {Int32, Int32} = HERE) : Playing::Run
    floor = Floor.parse "room", ROOM
    Playing.daylight floor unless dark

    player = Player.new floor.id, *at
    player.inventory.add Playing.torch if dark

    Playing.open Roguelike::Game.new(
      World.new(Playing::SEED, {floor.id => floor}), player)
  end

  # A dark hall with a goblin standing against a lit square behind it.
  #
  # The character is at the west end with no light of their own. The lit
  # square at the east end is what the goblin shows against.
  BACKLIT = [
    "############",
    "#<.....g..*#",
    "############",
  ]

  # A run on `BACKLIT`, with the goblin in the light when *lit*.
  def hall_shape(lit : Bool = false) : Playing::Run
    floor = Roguelike::Floor.parse "backlit", BACKLIT
    Playing.daylight floor if lit

    player = Roguelike::Player.new floor.id, 1, 1
    floor.place Roguelike::Monster.new(Species::Goblin, 7, 1, "band-one")

    Playing.open Roguelike::Game.new(
      World.new(Playing::SEED, {floor.id => floor}), player)
  end

  # What the "Here" section says, row by row.
  def underfoot(run : Playing::Run) : Array(String)
    run.nearby.here.children.compact_map { |child| child.as?(Roguelike::Ui::Line).try &.text }
  end

  # What the "Seen" section says, row by row.
  def in_sight(run : Playing::Run) : Array(String)
    run.nearby.seen.children.compact_map { |child| child.as?(Roguelike::Ui::Line).try &.text }
  end

  describe "Here" do
    it "names the staircase the character stands on" do
      run = room

      expect(underfoot run).to contain "staircase up"
    end

    # Nobody reads the terrain while it says the same thing. Everybody
    # notices it change.
    it "names the floor when there is nothing else to name" do
      run = room at: {2, 2}

      expect(underfoot run).to eq ["stone floor"]
    end

    it "never says nothing" do
      run = room at: {2, 2}

      expect(underfoot run).not_to contain NearbyPane::NOTHING
    end

    it "lists what is lying on the square" do
      run = room
      run.game.floor.drop HERE[0], HERE[1], Item.new(Kind::ShortSword)
      run.play.refresh

      expect(underfoot run).to contain "a short sword (+1.0, 3.5dps)"
    end

    it "lists a whole pile" do
      run = room
      run.game.floor.drop HERE[0], HERE[1], Item.new(Kind::Dagger)
      run.game.floor.drop HERE[0], HERE[1], Item.new(Kind::Cap)
      run.play.refresh

      expect(underfoot run).to contain "a dagger (+1.5, 3.3dps)"
      expect(underfoot run).to contain "a cap (AC 0.6)"
    end

    it "names a fixture on the square" do
      floor = Playing.daylight Floor.parse("sconce", [
        "#####",
        "#...#",
        "#|..#",
        "#..<#",
        "#####",
      ])
      run = Playing.open Roguelike::Game.new(
        World.new(Playing::SEED, {floor.id => floor}),
        Player.new(floor.id, 1, 2))

      expect(underfoot run).to contain "sconce"
    end

    it "says how many were left out of a deep pile" do
      run = room
      20.times { run.game.floor.drop HERE[0], HERE[1], Item.new(Kind::Dagger) }
      run.play.refresh

      expect(underfoot(run).size).to eq NearbyPane::MOST_HERE
      expect(underfoot(run).last).to contain "more"
    end
  end

  describe "Seen" do
    it "says nothing in an empty room" do
      run = room

      expect(in_sight run).to eq [NearbyPane::NOTHING]
    end

    it "names a creature the character can see" do
      run = room
      run.game.floor.place Monster.new(Species::Goblin, 8, 3, "band-one")
      run.play.refresh

      expect(in_sight run).to contain "goblin fighter"
    end

    it "names an item the character can see" do
      run = room
      run.game.floor.drop 8, 3, Item.new(Kind::LongSword)
      run.play.refresh

      expect(in_sight run).to contain "a long sword (+1.0, 3.8dps)"
    end

    it "leaves out what is on the character's own square" do
      run = room
      run.game.floor.drop HERE[0], HERE[1], Item.new(Kind::LongSword)
      run.play.refresh

      expect(underfoot run).to contain "a long sword (+1.0, 3.8dps)"
      expect(in_sight run).to eq [NearbyPane::NOTHING]
    end

    it "puts creatures before items" do
      run = room
      run.game.floor.drop 6, 3, Item.new(Kind::LongSword)
      run.game.floor.place Monster.new(Species::Goblin, 8, 3, "band-one")
      run.play.refresh

      expect(in_sight run).to eq ["goblin fighter", "a long sword (+1.0, 3.8dps)"]
    end

    it "puts the nearest first" do
      run = room
      run.game.floor.drop 8, 3, Item.new(Kind::LongSword)
      run.game.floor.drop 6, 3, Item.new(Kind::Dagger)
      run.play.refresh

      expect(in_sight run).to eq ["a dagger (+1.5, 3.3dps)", "a long sword (+1.0, 3.8dps)"]
    end

    it "says how many were left out" do
      run = room
      run.nearby.budget = 6
      8.times { |index| run.game.floor.drop 1 + index, 1, Item.new(Kind::Dagger) }
      run.play.refresh

      expect(in_sight(run).size).to be <= 6
      expect(in_sight(run).last).to contain "more"
    end

    # This is what separates the pane from the map. The map draws what was
    # last seen. This says what is seen.
    it "drops an item the character has walked away from the light of" do
      run = room dark: true
      run.game.floor.drop 8, 3, Item.new(Kind::LongSword)
      run.play.refresh
      expect(in_sight run).to contain "a long sword (+1.0, 3.8dps)"

      # Put the torch out. The sword is remembered and no longer seen.
      run.press "a"

      expect(run.map.knowledge.try &.seen? 8, 3).to be_true
      expect(in_sight run).to eq [NearbyPane::NOTHING]
    end

    # A letter and a color each name a species. A shape against light names
    # none, so neither does this row.
    it "calls a creature seen only as a shape by its size" do
      run = hall_shape

      expect(in_sight run).to contain Roguelike::Size::Small.label
      expect(in_sight run).not_to contain "goblin fighter"
    end

    it "names it once there is light on it" do
      run = hall_shape lit: true

      expect(in_sight run).to contain "goblin fighter"
    end

    it "drops a creature that has walked out of sight" do
      run = room
      creature = Monster.new Species::Goblin, 8, 3, "band-one"
      run.game.floor.place creature
      run.play.refresh
      expect(in_sight run).to contain "goblin fighter"

      run.game.floor.remove 8, 3
      run.play.refresh

      expect(in_sight run).to eq [NearbyPane::NOTHING]
    end
  end

  describe "the sections" do
    it "counts what is in sight on a shut Seen header" do
      run = room
      run.game.floor.drop 8, 3, Item.new(Kind::LongSword)
      run.game.floor.drop 6, 3, Item.new(Kind::Dagger)
      run.play.refresh
      run.nearby.seen_section.toggle

      expect(run.nearby.seen_section.header.text).to eq "\u25B6 #{NearbyPane::SEEN} 2"
    end

    it "names the terrain on a shut Here header" do
      run = room
      run.game.floor.drop 5, 3, Item.new(Kind::Dagger)
      run.play.refresh
      run.nearby.here_section.toggle

      expect(run.nearby.here_section.header.text).to eq "\u25B6 #{NearbyPane::HERE} staircase up +1"
    end

    it "caps a long Seen list at the budget" do
      run = room
      (NearbyPane::BUDGET + 4).times do |index|
        run.game.floor.drop 1 + index % 9, 1 + index // 9 % 2, Item.new(Kind::Dagger, quality: Roguelike::Ratio.new((index) * 1000))
      end
      run.play.refresh

      expect(in_sight(run).size).to eq NearbyPane::BUDGET
      expect(in_sight(run).last).to contain "more"
    end
  end
end
