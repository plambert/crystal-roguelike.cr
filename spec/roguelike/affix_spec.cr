require "../spec_helper"

Spectator.describe Roguelike::Affixes do
  alias Kind = Roguelike::ItemKind
  alias Affix = Roguelike::Affix
  alias AffixKind = Roguelike::AffixKind
  alias AffixForm = Roguelike::AffixForm
  alias Blessing = Roguelike::Blessing
  alias Item = Roguelike::Item
  alias Fixed = Roguelike::Fixed
  alias Chance = Roguelike::Chance
  alias Ratio = Roguelike::Ratio

  def stream(seed : UInt64 = Playing::SEED) : Roguelike::Rng
    Roguelike::Rng.new(seed).derive "affixes"
  end

  # An item of *kind* at *level* carrying *affixes*, each rolled at *roll*.
  def magic(kind : Kind, *affixes : AffixKind, level : Int32 = 1, roll : Int32 = 0) : Item
    Item.new kind, level: level, affixes: affixes.map { |affix| Affix.new(affix, Ratio.new(roll)) }.to_a
  end

  # How many of *count* items of *kind* roll magic at *depth*.
  def magic_count(kind : Kind, depth : Int32, count : Int32,
                  blessing : Blessing = Blessing::Uncursed, shallower : Int32 = 0) : Int32
    rng = stream
    count.times.count do
      !described_class.roll(rng, kind, depth, depth, blessing, shallower).empty?
    end
  end

  describe "the pool" do
    it "has one name for every affix" do
      names = AffixKind.values.map &.name

      expect(names.uniq.size).to eq names.size
    end

    it "marks heavy, adamant, spiked and leaden obvious and no others" do
      obvious = AffixKind.values.select(&.obvious?)

      expect(obvious).to eq [AffixKind::Heavy, AffixKind::Adamant, AffixKind::Spiked,
                             AffixKind::Leaden]
    end

    it "keeps every bane off a blessed or plain item" do
      rng = stream

      2_000.times do
        found = described_class.roll rng, Kind::LongSword, 10, 10, Blessing::Blessed
        expect(found.none? &.kind.bane?).to be_true
      end
    end

    it "gives a dagger no stunning and a long sword no tempering" do
      expect(described_class.pool(Kind::Dagger, 10, AffixForm::Suffix).map(&.[0]))
        .not_to contain AffixKind::Stunning
      expect(described_class.pool(Kind::LongSword, 10, AffixForm::Suffix).map(&.[0]))
        .to contain AffixKind::Stunning
      expect(described_class.pool(Kind::LongSword, 10, AffixForm::Prefix).map(&.[0]))
        .not_to contain AffixKind::Tempered
    end

    it "holds the deeper tiers back by item level" do
      shallow = described_class.pool(Kind::Dagger, 5, AffixForm::Prefix).map(&.[0])
      deep = described_class.pool(Kind::Dagger, 6, AffixForm::Prefix).map(&.[0])

      expect(shallow).not_to contain AffixKind::Razor
      expect(deep).to contain AffixKind::Razor
    end

    it "ramps an affix's weight up over the three levels from its minimum item level" do
      weights = (5..8).map { |level| described_class.weight AffixKind::Wind, Kind::Boots, level }

      expect(weights).to eq [4, 7, 10, 10]
      expect(described_class.weight AffixKind::Wind, Kind::Boots, 4).to eq 0
    end

    it "gives the pool the ramped weights" do
      pool = described_class.pool(Kind::Dagger, 7, AffixForm::Prefix).to_h

      expect(pool[AffixKind::Razor]).to eq 7
      expect(pool[AffixKind::Keen]).to eq 10
    end

    it "halves a weaker affix once its stronger one is at full weight" do
      {
        {AffixKind::Keen, Kind::Dagger, 8},
        {AffixKind::Piercing, Kind::LongSword, 9},
        {AffixKind::Eel, Kind::Boots, 7},
        {AffixKind::Tempered, Kind::ChainMail, 10},
      }.each do |(affix, kind, level)|
        expect(described_class.weight affix, kind, level - 1).to eq 10
        expect(described_class.weight affix, kind, level).to eq 5
      end
    end

    it "keeps a weaker affix whole where its stronger one does not fit" do
      expect(described_class.weight AffixKind::Tempered, Kind::Shield, 10).to eq 10
    end

    it "lets leather armor roll the eel and chain mail not" do
      expect(described_class.pool(Kind::LeatherArmor, 1, AffixForm::Suffix).map(&.[0]))
        .to contain AffixKind::Eel
      expect(described_class.pool(Kind::ChainMail, 10, AffixForm::Suffix).map(&.[0]))
        .not_to contain AffixKind::Eel
    end
  end

  describe ".roll" do
    it "gives nothing to a kind that stacks" do
      rng = stream

      500.times do
        expect(described_class.roll(rng, Kind::Arrow, 10, 10, Blessing::Uncursed)).to be_empty
      end
    end

    it "makes magic about as often as MAGIC says" do
      expect(magic_count(Kind::LongSword, 1, 20_000)).to be_close(400, 120)
      expect(magic_count(Kind::LongSword, 10, 20_000)).to be_close(11_000, 400)
    end

    it "makes a blessed item magic more often" do
      plain = magic_count Kind::LongSword, 5, 10_000
      blessed = magic_count Kind::LongSword, 5, 10_000, Blessing::Blessed

      expect(blessed - plain).to be_close(1_500, 300)
    end

    it "rolls a monster's gear as if one floor shallower" do
      expect(magic_count(Kind::LongSword, 1, 5_000, shallower: 1)).to eq 0
      expect(magic_count(Kind::LongSword, 6, 20_000, shallower: 1)).to be_close(3_200, 300)
    end

    it "never gives an item two prefixes or two suffixes, and puts the prefix first" do
      rng = stream

      5_000.times do
        found = described_class.roll rng, Kind::Shield, 10, 10, Blessing::Uncursed
        forms = found.map &.kind.facts.form

        expect(forms.uniq.size).to eq forms.size
        expect(forms).to eq forms.sort
      end
    end

    it "gives a blessed item rolls in the upper half" do
      rng = stream

      2_000.times do
        described_class.roll(rng, Kind::LongSword, 10, 10, Blessing::Blessed).each do |affix|
          expect(affix.roll.value).to be >= Ratio::SCALE // 2
        end
      end
    end

    it "rolls a cursed item's bonus across the whole range" do
      rng = stream
      rolls = [] of Int32

      2_000.times do
        described_class.roll(rng, Kind::LongSword, 10, 10, Blessing::Cursed).each do |affix|
          rolls << affix.roll.value unless affix.kind.bane?
        end
      end

      expect(rolls.min).to be < Ratio::SCALE // 4
      expect(rolls.max).to be > Ratio::SCALE * 3 // 4
    end

    it "gives a cursed magic item banes about half the time" do
      rng = stream
      banes = 0
      total = 0

      20_000.times do
        described_class.roll(rng, Kind::LeatherArmor, 10, 10, Blessing::Cursed).each do |affix|
          total += 1
          banes += 1 if affix.kind.bane?
        end
      end

      expect(banes * 100 // total).to be_close(50, 5)
    end

    it "rolls the same affixes from the same seed" do
      first = Array.new(2_000) { described_class.roll(stream(7_u64), Kind::Mace, 9, 9, Blessing::Uncursed) }
      again = Array.new(2_000) { described_class.roll(stream(7_u64), Kind::Mace, 9, 9, Blessing::Uncursed) }

      expect(again).to eq first
    end
  end

  describe "on an item" do
    it "adds to-hit sized by item level" do
      expect(magic(Kind::LongSword, AffixKind::True).to_hit).to eq Fixed.new(200)
      expect(magic(Kind::LongSword, AffixKind::True, level: 10).to_hit)
        .to eq Item.new(Kind::LongSword, level: 10).to_hit + Fixed.new(260)
    end

    it "sizes DR from an affix by all of par" do
      plate = magic Kind::PlateArmor, AffixKind::Adamant, level: 10, roll: Ratio::SCALE

      expect(plate.dr - Item.new(Kind::PlateArmor, level: 10).dr).to eq Fixed.new(260)
    end

    it "does not size a chance" do
      eel = magic Kind::LeatherArmor, AffixKind::Eel, level: 10, roll: Ratio::SCALE

      expect(eel.dodge).to eq Chance.new(1_070)
    end

    it "widens the span of a heavy weapon" do
      heavy = magic Kind::LongSword, AffixKind::Heavy, roll: Ratio::SCALE
      span = heavy.span

      expect(span.try &.low).to eq Fixed.new(300)
      expect(span.try &.high).to eq Fixed.new(780)
    end

    it "quickens a swift weapon and slows a leaden one" do
      expect(magic(Kind::LongSword, AffixKind::Swift, roll: Ratio::SCALE).swing).to eq 102
      expect(magic(Kind::LongSword, AffixKind::Leaden).swing).to eq 132
    end

    it "makes leaden body armor drag on every blow" do
      expect(magic(Kind::LeatherArmor, AffixKind::Leaden).blow_drag).to eq 10
    end

    it "stacks penetration with the kind's own" do
      mace = magic Kind::Mace, AffixKind::Piercing

      expect(mace.penetration).to eq Chance.new(3_200)
    end

    # Each stat below stacks as `1 − Π(1 − p)`, folded from the smallest
    # source up. Some of these items carry two affixes of one stat, which no
    # roll gives, to reach three sources.
    describe "stacking the sources of one item" do
      it "stacks two and three sources of dodge" do
        two = magic Kind::LeatherArmor, AffixKind::Eel
        three = Item.new Kind::PaddedJacket, blessing: Blessing::Blessed,
          affixes: [Affix.new(AffixKind::Wind, Ratio.new(0))]

        expect(two.dodge).to eq Chance.new(785)
        expect(three.dodge).to eq Chance.new(1_520)
      end

      it "stacks two and three sources of parry" do
        expect(magic(Kind::Rapier, AffixKind::Parrying).parry).to eq Chance.new(976)
        expect(magic(Kind::Rapier, AffixKind::Parrying, AffixKind::Stunning).parry)
          .to eq Chance.new(1_517)
      end

      it "stacks two and three sources of deflect, rounding the product half up" do
        expect(magic(Kind::Shield, AffixKind::Attracting).deflect).to eq Chance.new(1_450)
        expect(magic(Kind::Shield, AffixKind::Attracting, AffixKind::BrokenArrows).deflect)
          .to eq Chance.new(2_732)
      end

      it "stacks two and three sources of penetration" do
        expect(magic(Kind::Mace, AffixKind::Piercing).penetration).to eq Chance.new(3_200)
        expect(magic(Kind::Mace, AffixKind::Piercing, AffixKind::Sundering).penetration)
          .to eq Chance.new(5_580)
      end

      it "stacks a shield of broken arrows to 26.6%" do
        shield = magic Kind::Shield, AffixKind::BrokenArrows, roll: 3_400

        expect(shield.deflect.to_s).to eq "26.6%"
      end

      it "still adds crit" do
        expect(magic(Kind::Dagger, AffixKind::Razor).crit).to eq Chance.new(400 + 500)
      end
    end

    it "gives a spiked shield a parry that always cuts" do
      shield = magic Kind::Shield, AffixKind::Spiked
      spikes = shield.parry_effects.find(&.damage)

      expect(spikes.try &.chance).to eq Chance::ALWAYS
      expect(spikes.try &.source).to eq "spiked shield"
    end

    it "gives a stunning weapon parry and a stun" do
      sword = magic Kind::LongSword, AffixKind::Stunning

      expect(sword.parry).to eq Chance.new(600)
      expect(sword.parry_effects.map &.chance).to eq [Chance.new(2_500)]
    end

    it "takes AC off a thin piece and gives its attackers luck when it is unlucky" do
      cap = magic Kind::Cap, AffixKind::Thin, AffixKind::Misfortune, roll: Ratio::SCALE

      expect(cap.ac).to eq Fixed::ZERO
      expect(cap.lucky_shift).to eq 400
    end

    it "keeps its affixes through a save" do
      sword = magic Kind::LongSword, AffixKind::Keen, AffixKind::Piercing, level: 4, roll: 3_000

      expect(Item.from_json(sword.to_json)).to eq sword
    end

    it "keeps a bane when the curse is lifted" do
      sword = Item.new Kind::LongSword, blessing: Blessing::Cursed,
        affixes: [Affix.new(AffixKind::Clumsy, Ratio.new(0))]
      sword.uncurse

      expect(sword.affixes.map &.kind).to eq [AffixKind::Clumsy]
    end

    it "is not the same item as a plain one" do
      expect(magic(Kind::LongSword, AffixKind::Keen)).not_to eq Item.new(Kind::LongSword)
    end
  end

  describe "the detail pane" do
    it "names the affix each line comes from" do
      dagger = magic Kind::Dagger, AffixKind::Keen, AffixKind::Piercing
      lines = dagger.affixes.map { |affix| Roguelike::Ui::Detail.affixed dagger, affix }

      expect(lines).to eq ["crit +2% (keen)", "ignores 15.0% of DR (of piercing)"]
    end

    it "writes a bane the way it hurts" do
      sword = magic Kind::LongSword, AffixKind::Leaden

      expect(Roguelike::Ui::Detail.affixed sword, sword.affixes.first).to eq "swing 10% slower (leaden)"
    end
  end

  describe "the name" do
    it "puts the prefix before the kind and the suffix after it" do
      lore = Roguelike::Lore.new
      sword = magic Kind::LongSword, AffixKind::Keen, AffixKind::Piercing

      expect(lore.name sword).to eq "a keen long sword of piercing"
    end

    it "takes the article from the prefix" do
      lore = Roguelike::Lore.new
      shield = magic Kind::Shield, AffixKind::Attracting

      expect(lore.name shield).to eq "an attracting shield"
    end
  end
end
