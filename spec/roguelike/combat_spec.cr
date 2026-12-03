require "../spec_helper"

Spectator.describe Roguelike::Combat do
  alias Blow = Roguelike::Blow
  alias Combat = Roguelike::Combat
  alias Dice = Roguelike::Dice
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Monster = Roguelike::Monster
  alias Player = Roguelike::Player
  alias Rng = Roguelike::Rng
  alias Slot = Roguelike::Slot
  alias Species = Roguelike::Species
  alias Strike = Roguelike::Strike
  alias Fixed = Roguelike::Fixed

  describe ".lands?" do
    it "lands when the face and the bonus reach the target plus the armor" do
      expect(Combat.lands? 12, 0, 2).to be_true
      expect(Combat.lands? 10, 2, 2).to be_true
    end

    it "misses when they fall short" do
      expect(Combat.lands? 11, 0, 2).to be_false
      expect(Combat.lands? 9, 0, 0).to be_false
    end

    it "lands on the top face whatever the armor is" do
      expect(Combat.lands? Combat::CRITICAL, -20, 99).to be_true
    end

    it "misses on the bottom face whatever the bonus is" do
      expect(Combat.lands? Combat::FUMBLE, 99, 0).to be_false
    end
  end

  describe ".swing" do
    it "rolls damage on a hit and none on a miss" do
      hits = 0
      misses = 0

      200.times do |index|
        blow = Combat.swing Rng.new(7_u64, index.to_u64), 0, 2, Dice.new(1, 6)

        if blow.hit?
          hits += 1
          expect(blow.damage).to be >= Combat::LEAST
        else
          misses += 1
          expect(blow.damage).to eq 0
        end
      end

      expect(hits).to be > 0
      expect(misses).to be > 0
    end

    it "never lets a landed swing do less than the least damage" do
      # A slime's strength takes one off its 1d4. A one on the die would
      # otherwise do nothing at all. The bottom face still misses, and a miss
      # does nothing by design.
      100.times do |index|
        blow = Combat.swing Rng.new(11_u64, index.to_u64), 20, 0, Dice.new(1, 4, -1)
        next unless blow.hit?

        expect(blow.damage).to be >= Combat::LEAST
      end
    end

    it "rolls the same numbers from the same generator" do
      one = Combat.swing Rng.new(99_u64), 1, 3, Dice.new(1, 8)
      two = Combat.swing Rng.new(99_u64), 1, 3, Dice.new(1, 8)

      expect(one.roll).to eq two.roll
      expect(one.damage).to eq two.damage
    end

    it "records what the swing was against" do
      blow = Combat.swing Rng.new(5_u64), 2, 4, Dice.new(1, 6)

      expect(blow.bonus).to eq 2
      expect(blow.against).to eq 4
      expect(blow.total).to eq blow.roll + 2
    end
  end

  describe Roguelike::Blow do
    it "knows the face that always lands" do
      expect(Blow.new(Combat::CRITICAL, 0, 0, true, 3).critical?).to be_true
      expect(Blow.new(19, 0, 0, true, 3).critical?).to be_false
    end

    it "knows the face that never lands" do
      expect(Blow.new(Combat::FUMBLE, 0, 0, false, 0).fumble?).to be_true
      expect(Blow.new(2, 0, 0, false, 0).fumble?).to be_false
    end

    it "writes itself out" do
      expect(Blow.new(14, 2, 3, true, 5).to_s).to eq "Blow(d20 14+2 vs 3 hit 5)"
      expect(Blow.new(4, -1, 3, false, 0).to_s).to eq "Blow(d20 4-1 vs 3 miss)"
    end
  end

  describe "what a creature brings to a fight" do
    alias Chance = Roguelike::Chance
    alias Ratio = Roguelike::Ratio

    it "gives a monster its kind's accuracy, with dexterity as increased accuracy" do
      goblin = Monster.new Roguelike::Kind::GoblinShaman, 0, 0, "band"
      facts = Roguelike::Kind::GoblinShaman.facts

      expect(goblin.offense.accuracy).to eq Combat.accuracy(facts.accuracy, Ratio.new(300))
    end

    it "adds a wielded weapon's to-hit to a monster's accuracy and takes its span" do
      orc = Monster.new Species::Orc, 0, 0, "band"
      bare = orc.offense
      orc.outfit [Item.new(Kind::ShortSword, quality: Roguelike::Ratio.new(10000))]

      expect(orc.offense.accuracy).to eq Combat.accuracy(Species::Orc.facts.accuracy + Fixed.new(120), Ratio::ZERO)
      expect(orc.offense.damage).to eq Roguelike::Span.new(Fixed.new(440), Fixed.new(800))
      expect(bare.damage).to eq Species::Orc.facts.attack
    end

    it "hits for a monster's own attack with nothing taken off" do
      bear = Monster.new Species::Bear, 0, 0, "band"

      expect(bear.offense.damage).to eq Species::Bear.facts.attack
      expect(bear.roll).to eq bear.offense.damage.to_s
    end

    it "shoots a monster's arrows at its bow's full draw" do
      archer = Monster.new Roguelike::Kind::OrcArcher, 0, 0, "band"
      bow = Item.new Kind::Bow, level: 4
      arrow = Item.new Kind::Arrow

      expect(archer.shot(bow, arrow).damage).to eq Combat.shot(bow, arrow)
    end

    it "adds worn armor to a monster's AC and stacks its dodge" do
      fighter = Monster.new Species::Goblin, 0, 0, "band"
      fighter.outfit [Item.new(Kind::LeatherArmor, size: Roguelike::Size::Small)]
      facts = Species::Goblin.facts

      expect(fighter.defense.ac).to eq facts.ac + Fixed.new(240)
      expect(fighter.defense.dodge).to eq Chance.stack([facts.dodge, Chance.new(300), Chance.new(500)])
    end

    it "lets a shield parry, stun and deflect for a monster" do
      orc = Monster.new Species::Orc, 0, 0, "band"
      orc.outfit [Item.new(Kind::Shield)]
      defense = orc.defense

      expect(defense.parry).to eq Chance.new(1_200)
      expect(defense.deflect).to eq Chance.new(1_000)
      expect(defense.parry_effects.map &.stun).to eq [Roguelike::Costs::TURN]
    end

    it "gives a kind's own DR and parry" do
      skeleton = Monster.new Roguelike::Kind::Skeleton, 0, 0, "band"

      expect(skeleton.defense.dr).to eq Fixed.whole(1)
      expect(skeleton.defense.parry).to eq Chance.new(800)
    end

    it "gives the character accuracy from level, with dexterity as increased accuracy" do
      player = Player.new "floor", 0, 0, Roguelike::Attributes.new(dexterity: 16), level: 3

      expect(player.offense.accuracy).to eq Combat.accuracy(Fixed.whole(12), Ratio.new(1_800))
    end

    it "adds the wielded weapon's sized to-hit to the character's accuracy" do
      player = Player.new "floor", 0, 0
      sword = Item.new Kind::ShortSword, quality: Roguelike::Ratio.new(2000),
        condition: Roguelike::Condition::Damaged
      letter = player.inventory.add sword
      player.equipment.put Slot::Melee, letter if letter

      expect(player.offense.accuracy).to eq Fixed.new(1088)
      expect(player.offense.crit).to eq Chance.new(450)
    end

    it "gives the character AC from level and armor, and dodge from dexterity" do
      player = Player.new "floor", 0, 0, Roguelike::Attributes.new(dexterity: 13), level: 2
      letter = player.inventory.add Item.new(Kind::ChainMail)
      player.equipment.put Slot::Body, letter if letter

      expect(player.defense.ac).to eq Fixed.new(600 + 60 + 450)
      expect(player.defense.dodge).to eq Chance.new(300)
    end
  end

  # A hundred exchanges from one seed, written out.
  #
  # Every number the maths reads is in here: the character's swing bonus and
  # dice, each species' armor class, swing bonus and dice, and what both
  # attacks of every exchange did. A change to any of them shows as a diff
  # rather than as a spec nobody can read.
  describe "a hundred exchanges" do
    # The seed the fixture was written from.
    SEED = 20260912_u64

    # Which species takes exchange *index*. The three take turns, so every
    # species' numbers are in the fixture.
    def combatant(index : Int32) : Species
      Species.values[index % Species.values.size]
    end

    def transcript : Array(String)
      rng = Rng.new(SEED).derive "combat"
      player = Player.new "floor", 0, 0
      lines = [] of String

      100.times do |index|
        if index == 50
          letter = player.inventory.add Item.new(Kind::ShortSword)
          player.equipment.put Slot::Melee, letter if letter
        end

        creature = Monster.new combatant(index), 1, 0, "band"

        forward = Combat.resolve rng, player.offense, creature.defense
        back = Combat.resolve rng, creature.offense, player.defense

        lines << ("%3d %-14s  you %s  it %s" % [
          index, creature.label, written(forward), written(back),
        ]).rstrip
      end

      lines
    end

    # One attack on one line, the same width every time: the outcome, the
    # chances it was rolled against, and the damage after DR.
    def written(strike : Strike) : String
      outcome = strike.lucky? ? "lucky" : strike.outcome.to_s.downcase
      "%-7s hit %5d lk %3d %5s" % [
        outcome, strike.hit_chance.value, strike.lucky_chance.value,
        strike.landed? ? strike.damage.value.to_s : "",
      ]
    end

    it "rolls what it rolled last time" do
      drawn = transcript.join "\n"

      expect(drawn).to eq Fixture.expected("combat/exchanges.txt", drawn)
    end

    it "rolls the same sequence twice from the same seed" do
      expect(transcript).to eq transcript
    end
  end

  describe Combat::Bridge do
    it "keeps the range of dice that never roll below one" do
      span = Combat::Bridge.span Dice.new(2, 6, 1)

      expect(span.low).to eq Fixed.whole(3)
      expect(span.high).to eq Fixed.whole(13)
      expect(span.spread).to eq Roguelike::Spread::Centered
      expect(Combat::Bridge.span(Dice.new(1, 8)).spread).to eq Roguelike::Spread::Even
    end

    it "keeps the mean of dice that can roll below one" do
      {Dice.new(1, 4, -2), Dice.new(1, 2, -1), Dice.new(1, 3, -1), Dice.new(2, 4, -4)}.each do |dice|
        expect(Combat::Bridge.span(dice).mean.value).to be_within(1).of(Combat::Bridge.mean(dice).value)
      end
    end

    it "counts a total below one as one" do
      expect(Combat::Bridge.mean Dice.new(1, 2, -1)).to eq Fixed.whole(1)
      expect(Combat::Bridge.mean Dice.new(2, 6, 1)).to eq Fixed.whole(8)
    end

    it "carries a d20 bonus as increased accuracy" do
      expect(Combat::Bridge.increased 2).to eq Combat::FLANKING
    end

    it "adds a damage bonus to both ends of a span, and holds the low end at zero" do
      span = Roguelike::Span.whole(1, 4)

      expect(Combat::Bridge.shifted span, 2).to eq Roguelike::Span.whole(3, 6)
      expect(Combat::Bridge.shifted span, -2).to eq Roguelike::Span.new(Fixed::ZERO, Fixed.whole(1))
      expect(Combat::Bridge.shifted span, -3).to eq Roguelike::Span.new(Fixed::ZERO, Fixed::ZERO)
    end
  end
end
