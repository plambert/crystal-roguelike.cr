require "../spec_helper"

Spectator.describe Roguelike::Kind do
  alias Awareness = Roguelike::Awareness
  alias Floor = Roguelike::Floor
  alias Game = Roguelike::Game
  alias Kind = Roguelike::Kind
  alias Kinds = Roguelike::Kinds
  alias Monster = Roguelike::Monster
  alias Palette = Roguelike::Ui::Palette
  alias Player = Roguelike::Player
  alias Species = Roguelike::Species
  alias World = Roguelike::World

  # How far the colour of a creature must stand out from the ground, as a
  # contrast ratio.
  CONTRAST = 4.5

  # The relative luminance of *color*, as the contrast ratio reads it.
  def luminance(color : TermBuf::Color) : Float64
    channels = [color.red, color.green, color.blue].map do |channel|
      value = channel / 255.0
      value <= 0.03928 ? value / 12.92 : ((value + 0.055) / 1.055) ** 2.4
    end

    0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
  end

  describe "every kind" do
    it "has a name, a sentence and numbers that make sense" do
      Kind.each do |kind|
        expect(kind.label).not_to be_empty
        expect(kind.plural).not_to be_empty
        expect(kind.description).not_to be_empty
        expect(kind.hit_points).to be > hp(1)
        expect(kind.health.low).to be >= hp(1)
        expect(kind.health.spread).to eq Roguelike::Spread::Centered
        expect(kind.experience).to be > 0
        expect(kind.speed).to be > 0
        expect(kind.light).to be_between(0, 100)
        expect(kind.depths.begin).to be >= 1
        expect(kind.depths.end).to be >= kind.depths.begin
      end
    end

    it "draws as the letter of its species" do
      Kind.each { |kind| expect(kind.mark).to eq kind.species.mark }
    end

    it "has a colour no other kind of its species has" do
      Species.each do |species|
        colors = species.kinds.map { |kind| Palette[kind].style.foreground }

        expect(colors.uniq.size).to eq colors.size
      end
    end

    it "stands out from the ground" do
      ground = luminance Palette.ground

      Kind.each do |kind|
        found = luminance Palette[kind].style.foreground
        ratio = (found + 0.05) / (ground + 0.05)

        expect(ratio).to be >= CONTRAST
      end
    end
  end

  describe "the default kind of a species" do
    it "is the creature the species was before it had kinds" do
      expect(Species::Slime.default).to eq Kind::WhiteSlime
      expect(Species::Goblin.default).to eq Kind::GoblinWarrior
      expect(Species::Orc.default).to eq Kind::Orc

      expect(Kind::WhiteSlime.hit_points).to eq hp(6)
      expect(Kind::GoblinWarrior.hit_points).to eq hp(11)
      expect(Kind::Orc.hit_points).to eq hp(14)
    end

    it "is what a floor file's letter names" do
      Species.each { |species| expect(Kind.from_mark? species.mark).to eq species.default }
    end

    it "belongs to its species" do
      Species.each { |species| expect(species.default.species).to eq species }
    end
  end

  describe "the variants" do
    it "gives a blue slime more hit points than a white one" do
      expect(Kind::BlueSlime.hit_points).to be > Kind::WhiteSlime.hit_points
    end

    it "gives a red slime more damage than a white one, and a green one the most" do
      expect(Kind::RedSlime.attack.mean).to be > Kind::WhiteSlime.attack.mean
      Species::Slime.kinds.each do |slime|
        expect(Kind::GreenSlime.attack.mean).to be >= slime.attack.mean
      end
    end

    # An armed kind's own accuracy may sit below the floor, since its weapon's
    # to-hit brings it up.
    it "gives every kind an accuracy the hit curve reads and an attack that hurts" do
      Kind.values.each do |kind|
        armed = kind.weapon || kind.armed > 0
        expect(kind.accuracy).to be >= Roguelike::Combat::LEAST_ACCURACY unless armed
        expect(kind.accuracy.value).to be >= 0
        expect(kind.ac.value).to be >= 0
        expect(kind.attack.mean.value).to be > 0
      end
    end

    it "gives the kinds the plan names their dodge, parry and DR" do
      expect(Kind::Rat.facts.dodge.value).to eq 1_000
      expect(Kind::GoblinSkirmisher.facts.dodge.value).to eq 1_500
      expect(Kind::Imp.facts.dodge.value).to eq 3_000
      expect(Kind::Skeleton.facts.parry.value).to eq 800
      expect(Kind::Skeleton.dr).to eq Roguelike::Fixed.whole(1)
      expect(Kind::IronGolem.dr).to eq Roguelike::Fixed.whole(4)
    end

    # The enemies whose shallowest floor is 1 keep the numbers they had
    # before the stage 11 fit. The goblin scout's accuracy falls so that its
    # stronger sling kills a level 1 character no faster than before.
    it "keeps the numbers of the enemies on floor 1" do
      fixed = Roguelike::Fixed
      span = Roguelike::Span
      even = Roguelike::Spread::Even
      centered = Roguelike::Spread::Centered
      {
        Kind::WhiteSlime       => {fixed.new(440), fixed.new(960), 0, span.whole(3, 9, centered), span.new(fixed.new(50), fixed.whole(3), even), nil},
        Kind::BlueSlime        => {fixed.new(440), fixed.new(960), 0, span.whole(6, 16, centered), span.new(fixed.new(50), fixed.whole(3), even), nil},
        Kind::GoblinScout      => {fixed.new(640), fixed.new(980), 0, span.whole(4, 10, centered), span.new(fixed.new(50), fixed.whole(3), even), Roguelike::ItemKind::Dagger},
        Kind::Rat              => {fixed.new(810), fixed.new(880), 1_000, span.whole(1, 6, centered), span.whole(1, 1, even), nil},
        Kind::GoblinSkirmisher => {fixed.new(750), fixed.new(610), 1_500, span.whole(3, 9, centered), span.whole(1, 4, even), Roguelike::ItemKind::Dagger},
      }.each do |kind, (accuracy, ac, dodge, health, attack, weapon)|
        facts = kind.facts
        expect(kind.depths.begin).to eq 1
        expect(facts.accuracy).to eq accuracy
        expect(facts.ac).to eq ac
        expect(facts.dodge.value).to eq dodge
        expect(facts.health).to eq health
        expect(facts.attack).to eq attack
        expect(facts.weapon).to eq weapon
      end
    end

    it "lists every enemy whose shallowest floor is 1" do
      expect(Kind.values.select(&.depths.begin.== 1).sort_by!(&.to_s)).to eq [
        Kind::BlueSlime, Kind::GoblinScout, Kind::GoblinSkirmisher, Kind::Rat, Kind::WhiteSlime,
      ]
    end

    it "sends out alone only the kinds that live alone" do
      expect(Kind.values.select &.alone?).to eq [
        Kind::GoblinScout, Kind::Jelly, Kind::Bear, Kind::GiantSnake, Kind::Imp,
        Kind::GelatinousCube, Kind::StoneGolem, Kind::IronGolem,
      ]
    end

    it "gives a goblin scout in its garb worse armor than a fighter in its own" do
      scout, fighter = {Kind::GoblinScout, Kind::GoblinWarrior}.map do |kind|
        Monster.new(kind, 0, 0, "band").tap do |goblin|
          kind.garb.try { |garb| goblin.outfit [Roguelike::Item.new(garb, size: kind.size)] }
        end
      end

      worn = ->(goblin : Roguelike::Monster) { goblin.defense.ac - goblin.kind.ac }
      expect(worn.call(scout)).to be < worn.call(fighter)
    end

    it "lets only the shaman mend and cast" do
      expect(Kind.values.select &.mends?).to eq [Kind::GoblinShaman]
      expect(Kind.values.select &.casts?).to eq [Kind::GoblinShaman]
    end
  end

  describe "Spawns.weights" do
    it "gives every kind one row with a weight" do
      rows = Roguelike::Spawns::TABLE

      expect(rows.map(&.kind).sort!).to eq Kind.values.sort!
      rows.each { |row| expect(row.weight).to be > 0 }
    end

    it "answers only the kinds that appear at a depth" do
      (1..Roguelike::World::DEEPEST).each do |depth|
        Roguelike::Spawns.weights(depth).each_key do |kind|
          expect(kind.appears_at? depth).to be_true
        end
      end
    end

    it "has something to place at every depth" do
      (1..Roguelike::World::DEEPEST).each { |depth| expect(Roguelike::Spawns.weights depth).not_to be_empty }
    end

    it "keeps to a species and to company when asked" do
      found = Roguelike::Spawns.weights 2, Species::Goblin, alone: false

      expect(found.keys).to eq [Kind::GoblinWarrior, Kind::GoblinSkirmisher]
    end

    it "makes goblin scouts rarer on floor 1 than on floor 2" do
      first = Roguelike::Spawns.weights(1)[Kind::GoblinScout]
      second = Roguelike::Spawns.weights(2)[Kind::GoblinScout]

      expect(first).to be < second
    end
  end

  describe "a save" do
    it "round-trips a creature's kind" do
      slime = Monster.new Kind::BlueSlime, 3, 4, "band-one", hit_points: hp(7),
        max_hit_points: hp(12)
      again = Monster.from_json slime.to_json

      expect(again).to eq slime
      expect(again.kind).to eq Kind::BlueSlime
      expect(again.species).to eq Species::Slime
      expect(again.max_hit_points).to eq hp(12)
      expect(again.label).to eq "blue slime"
    end

    # What a save written before kinds existed holds for one creature.
    OLD = %({"id":3,"species":"goblin","x":4,"y":5,"hit_points":600,) +
          %("attributes":{"strength":10,"dexterity":13,"constitution":10,) +
          %("intelligence":7,"stealth":13},"band":"band-one","memory":{},) +
          %("carrying":[],"blinded":0,"pace":{"base":100,"energy":0}})

    it "loads a bare species as its default kind" do
      old = Monster.from_json OLD

      expect(old.kind).to eq Kind::GoblinWarrior
      expect(old.species).to eq Species::Goblin
      expect(old.hit_points).to eq hp(6)
      expect(old.max_hit_points).to eq Kind::GoblinWarrior.hit_points
    end

    it "writes the kind out once it has loaded one" do
      again = Monster.from_json Monster.from_json(OLD).to_json

      expect(again.kind).to eq Kind::GoblinWarrior
      expect(again.max_hit_points).to eq Kind::GoblinWarrior.hit_points
    end
  end

  describe "a goblin shaman" do
    # A lit room with the character in it, and a sealed cell beside it.
    # The two goblins stand in the cell, where they cannot get out and the
    # character cannot get in, so nothing but mending changes their hit
    # points.
    CELL = ["############",
            "#.<.....#..#",
            "############"]

    # A game with a shaman at 9,1 and a warrior beside it at 10,1, hunting
    # the character. *wound* is how many hit points the warrior has lost.
    def hall(wound : Int32) : {Game, Monster, Monster}
      floor = Floor.parse "cell", CELL.join('\n')
      floor.ambient = 1

      shaman = Monster.new Kind::GoblinShaman, 9, 1, "band-one"
      warrior = Monster.new Kind::GoblinWarrior, 10, 1, "band-one"
      warrior.hurt hp(wound)
      floor.place shaman
      floor.place warrior

      band = floor.band "band-one"
      raise "no band" unless band
      band.knowledge("cell").saw Roguelike::Knowledge::PLAYER, 2, 1, 0
      band.awareness = Awareness::Hunting

      game = Game.new World.new(Playing::SEED, {"cell" => floor}),
        Player.new("cell", 2, 1)

      {game, shaman, warrior}
    end

    it "mends a hurt goblin beside it" do
      game, _, warrior = hall 5
      before = warrior.hit_points

      game.wait

      expect(warrior.hit_points).to be_between(before + hp(1), before + hp(4))
    end

    it "does not mend a goblin that is not hurt" do
      game, shaman, warrior = hall 0

      game.wait

      expect(warrior.hit_points).to eq warrior.max_hit_points
      expect(shaman.mending).to eq 0
      expect(game.log.lines.none? &.includes?("mends")).to be_true
    end

    it "never mends past full" do
      game, _, warrior = hall 1

      game.wait

      expect(warrior.hit_points).to eq warrior.max_hit_points
    end

    it "waits a few turns before it mends again" do
      game, shaman, warrior = hall 8

      game.wait
      after_one = warrior.hit_points
      game.wait

      expect(warrior.hit_points).to eq after_one
      expect(shaman.mending).to be > 0

      Game::MEND_WAIT.times { game.wait }

      expect(warrior.hit_points).to be > after_one
    end

    it "says so when the character can see it" do
      floor = Floor.parse "room", ["#######", "#.<...#", "#######"].join('\n')
      floor.ambient = 1
      shaman = Monster.new Kind::GoblinShaman, 4, 1, "band-one"
      warrior = Monster.new Kind::GoblinWarrior, 5, 1, "band-one"
      warrior.hurt hp(4)
      floor.place shaman
      floor.place warrior
      floor.band("band-one").try &.awareness=(Awareness::Hunting)
      game = Game.new World.new(Playing::SEED, {"room" => floor}), Player.new("room", 2, 1)

      game.wait

      expect(game.log.lines).to contain "The goblin shaman mends the goblin fighter."
    end

    it "mends the same amount from the same seed" do
      first, _, one = hall 5
      second, _, two = hall 5

      first.wait
      second.wait

      expect(one.hit_points).to eq two.hit_points
    end
  end
end
