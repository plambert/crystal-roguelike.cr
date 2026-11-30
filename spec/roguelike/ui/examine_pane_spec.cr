require "../../spec_helper"

Spectator.describe Roguelike::Ui::ExaminePane do
  alias Terrain = Roguelike::Terrain

  let(floor) { Roguelike::Floor.parse "sample", "#####\n#.<+=\n#,,,%\n##>##" }
  subject(pane) { described_class.new }

  # A dark hall with a goblin standing against a lit square behind it.
  #
  # The character is at the west end. The lit square at the east end is what
  # the goblin shows against.
  BACKLIT = [
    "############",
    "#<.....g..*#",
    "############",
  ]

  # What a character at the west end of `BACKLIT` can see.
  def against_the_light : {Roguelike::Floor, Roguelike::Vision}
    floor = Roguelike::Floor.parse "backlit", BACKLIT
    floor.place Roguelike::Monster.new(Roguelike::Species::Goblin, 7, 1, "band-one")

    game = Roguelike::Game.new Roguelike::World.new(Playing::SEED, {floor.id => floor}),
      Roguelike::Player.new(floor.id, 1, 1)

    {floor, game.sight}
  end

  describe "a shape against the light" do
    it "says its size rather than its name" do
      floor, seen = against_the_light

      pane.show floor, 7, 1, nil, seen

      expect(pane.where.text).to eq "7, 1"
      expect(pane.what.text).to eq Roguelike::Size::Small.label
      expect(pane.detail.text).to eq Roguelike::Ui::ExaminePane::MOVING
    end

    it "says nothing about what it is doing" do
      floor, seen = against_the_light

      pane.show floor, 7, 1, nil, seen

      expect(pane.doing.hidden?).to be_true
    end

    it "draws it in the color every shape is drawn in" do
      floor, seen = against_the_light

      pane.show floor, 7, 1, nil, seen

      expect(pane.what.style).to eq Roguelike::Ui::Palette.shape
    end

    it "still says out of sight for a dark square with nothing on it" do
      floor, seen = against_the_light

      pane.show floor, 5, 1, nil, seen

      expect(pane.what.text).to eq Roguelike::Ui::ExaminePane::UNSEEN
    end
  end

  describe "#show" do
    it "writes where, what, and a sentence about it" do
      pane.show floor, 2, 1

      expect(pane.where.text).to eq "2, 1"
      expect(pane.what.text).to eq "staircase up"
      expect(pane.detail.text).to eq "a staircase leading up"
    end

    it "draws what it names in the color that square is drawn in" do
      pane.show floor, 4, 1

      expect(pane.what.style).to eq Roguelike::Ui::Palette[Terrain::Sandstone].style
    end

    it "tells the three rocks apart, which the map draws alike" do
      pane.show floor, 0, 0
      granite = pane.what.text

      pane.show floor, 4, 1
      sandstone = pane.what.text

      pane.show floor, 4, 2
      shale = pane.what.text

      expect([granite, sandstone, shale]).to eq ["granite", "sandstone", "shale"]
    end

    it "tells the two floors apart" do
      pane.show floor, 1, 1
      stone = pane.what.text

      pane.show floor, 1, 2
      dirt = pane.what.text

      expect([stone, dirt]).to eq ["stone floor", "dirt floor"]
    end

    it "calls a shut door with a spike in it a spiked door" do
      door = Roguelike::Floor.parse "door", "###\n.+.\n###"
      door.drive_spike 1, 1, Roguelike::Direction::West, Roguelike::Item.new(Roguelike::ItemKind::Spike)

      pane.show door, 1, 1

      expect(pane.what.text).to eq Roguelike::Ui::ExaminePane::SPIKED
      expect(pane.what.style).to eq Roguelike::Ui::Palette.spiked.style
    end

    it "calls a remembered spiked door a spiked door" do
      door = Roguelike::Floor.parse "door", "###\n.+.\n###"
      memory = Roguelike::Memory.new Terrain::ClosedDoor, spiked: true
      knowledge = Roguelike::Knowledge.new door.id
      knowledge.remember 1, 1, memory

      pane.show door, 1, 1, nil, Roguelike::Vision.blind(0, 1), knowledge

      expect(pane.what.text).to eq Roguelike::Ui::ExaminePane::SPIKED
    end

    it "lists every item of a remembered pile" do
      floor = Roguelike::Floor.parse "pile", "#####\n#...#\n#####"
      arrows = Roguelike::Item.new Roguelike::ItemKind::Arrow, count: 3
      sword = Roguelike::Item.new Roguelike::ItemKind::LongSword
      memory = Roguelike::Memory.of Terrain::StoneFloor, nil, [arrows, sword]
      knowledge = Roguelike::Knowledge.new floor.id
      knowledge.remember 2, 1, memory
      lore = Roguelike::Lore.new

      pane.show floor, 2, 1, lore, Roguelike::Vision.blind(1, 1), knowledge

      expect(pane.litter.hidden?).to be_false
      expect(pane.litter.text).to eq "Here: #{lore.name arrows, numbers: true}, #{lore.name sword, numbers: true}"
    end

    it "shows the coordinates it had been hiding" do
      pane.show floor, 2, 1

      expect(pane.where.hidden?).to be_false
    end
  end

  describe "#clear" do
    it "says there is nothing to say" do
      pane.show floor, 2, 1
      pane.clear

      expect(pane.what.text).to eq Roguelike::Ui::ExaminePane::NOTHING
      expect(pane.detail.text).to be_empty
    end

    # An empty label still takes a row. A blank row under the rule reads as
    # something missing.
    it "hides the coordinates rather than leaving a blank row" do
      pane.show floor, 2, 1
      pane.clear

      expect(pane.where.hidden?).to be_true
    end
  end

  describe "before anything" do
    it "starts cleared" do
      expect(pane.what.text).to eq Roguelike::Ui::ExaminePane::NOTHING
      expect(pane.where.hidden?).to be_true
    end
  end

  describe "a creature in the light" do
    alias Item = Roguelike::Item
    alias ItemKind = Roguelike::ItemKind

    # A lit room with the character at 1,1 and an orc at 3,1, carrying
    # *gear*.
    def facing(gear : Array(Item) = [] of Item) : {Roguelike::Game, Roguelike::Monster}
      floor = Roguelike::Floor.parse "room", "#####\n#...#\n#####"
      floor.ambient = 1
      orc = Roguelike::Monster.new Roguelike::Species::Orc, 3, 1, "band-one"
      orc.outfit gear
      floor.place orc
      game = Roguelike::Game.new Roguelike::World.new(Playing::SEED, {floor.id => floor}),
        Roguelike::Player.new(floor.id, 1, 1)

      {game, orc}
    end

    it "writes its defenses and the rates both ways" do
      game, orc = facing
      defense = orc.defense
      offense = game.player.offense
      lines = described_class.measure game, orc

      expect(lines[0]).to eq "AC #{defense.ac}"
      expect(lines[1]).to eq "you land #{Roguelike::Combat.land_chance offense, defense} " \
                             "for #{Roguelike::Ui::Detail.dps game.player.per_turn(defense)} dps"
      expect(lines[2]).to start_with "it lands "
      expect(lines[2]).to end_with " dps"
    end

    it "says about while its gear is not identified" do
      game, orc = facing [Item.new(ItemKind::Shield, uses_to_know: 5)]
      lines = described_class.measure game, orc

      expect(lines[0]).to start_with "about AC "
      expect(lines[0]).to contain "deflect"
      expect(lines[1]).to match /^you land about \d+% for about \d+\.\d dps$/
    end

    it "leaves out the rate of a weapon the character has not identified" do
      game, orc = facing
      letter = game.player.inventory.add(Item.new(ItemKind::Mace, uses_to_know: 5)) || raise "pack full"
      game.wield letter

      expect(described_class.measure(game, orc)[1]).to match /^you land about \d+%$/
    end

    it "leaves out every defense but AC at zero" do
      bare = Roguelike::Defense.new ac: Roguelike::Fixed.new(2_180)
      full = bare.copy_with dr: Roguelike::Fixed.new(1_000), dodge: Roguelike::Chance.new(500),
        parry: Roguelike::Chance.new(1_200), deflect: Roguelike::Chance.new(1_000)

      expect(described_class.guarded bare).to eq "AC 21.8"
      expect(described_class.guarded full).to eq "AC 21.8, DR #{full.dr}, dodge #{full.dodge}, " \
                                                 "parry #{full.parry}, deflect #{full.deflect}"
    end

    it "is written under the creature when the pane has a game" do
      game, orc = facing
      pane.show game.floor, 3, 1, game.lore, game.sight, game: game

      expect(pane.sizing.hidden?).to be_false
      expect(pane.sizing.text).to eq described_class.measure(game, orc).join('\n')
    end
  end
end
