require "../spec_helper"

Spectator.describe Roguelike::Item do
  alias Kind = Roguelike::ItemKind
  alias Condition = Roguelike::Condition

  describe "the catalog" do
    it "says what every kind is" do
      Kind.each do |kind|
        expect(kind.label).not_to be_empty
        expect(kind.plural).not_to be_empty
      end
    end

    it "gives every kind a different name" do
      labels = Kind.values.map &.label

      expect(labels.uniq.size).to eq labels.size
    end

    it "gives every weapon a span" do
      (Kind.of_class(Roguelike::ItemClass::Melee) +
        Kind.of_class(Roguelike::ItemClass::Ammunition) +
        Kind.of_class(Roguelike::ItemClass::Thrown)).each do |kind|
        expect(kind.facts.span).not_to be_nil
      end
    end

    it "gives every piece of armor a slot and an AC" do
      Kind.of_class(Roguelike::ItemClass::Armor).each do |kind|
        expect(kind.slot).not_to be_nil
        expect(kind.ac).to be > Roguelike::Fixed::ZERO
      end
    end

    it "gives only plate armor DR of its own" do
      Kind.of_class(Roguelike::ItemClass::Armor).each do |kind|
        expect(kind.facts.dr.zero?).to eq !kind.plate_armor?
      end
    end

    it "covers all five armor slots" do
      slots = Kind.of_class(Roguelike::ItemClass::Armor).compact_map &.slot

      expect(slots.to_set).to eq Roguelike::ArmorSlot.values.to_set
    end

    it "gives every piece of ammunition something that fires it" do
      Kind.of_class(Roguelike::ItemClass::Ammunition).each do |kind|
        ranged_weapon = kind.ranged_weapon
        expect(ranged_weapon).not_to be_nil
        expect(ranged_weapon.try &.item_class.ranged_weapon?).to be_true
      end
    end

    it "gives every wand charges" do
      Kind.of_class(Roguelike::ItemClass::Wand).each do |kind|
        expect(kind.charges).to be > 0
      end
    end
  end

  describe "what a kind allows" do
    it "lets a weapon take a level, a quality and a condition" do
      expect(Kind::LongSword.sized?).to be_true
      expect(Kind::ChainMail.sized?).to be_true
      expect(Kind::Arrow.sized?).to be_true
    end

    it "does not let a potion take one" do
      expect(Kind::HealingPotion.sized?).to be_false
      expect(Kind::LightWand.sized?).to be_false
    end

    # A person carries dozens of arrows. Two wands have different charges.
    it "stacks what a person carries dozens of" do
      expect(Kind::Arrow.stacks?).to be_true
      expect(Kind::HealingPotion.stacks?).to be_true
      expect(Kind::Spike.stacks?).to be_true
      expect(Kind::LightWand.stacks?).to be_false
      expect(Kind::LongSword.stacks?).to be_false
    end

    # A spike is used on a door rather than worn, drunk or swung, so it takes
    # no plus, hides nothing and goes in no slot.
    it "keeps a tool out of the slots and off the variants" do
      expect(Kind::Spike.item_class.tool?).to be_true
      expect(Kind::Spike.sized?).to be_false
      expect(Kind::Spike.disguised?).to be_false
      expect(Kind::Spike.slot).to be_nil
      expect(Roguelike::Slot.for(described_class.new(Kind::Spike))).to be_nil
    end

    it "disguises what has to be found out" do
      expect(Kind::HealingPotion.disguised?).to be_true
      expect(Kind::IdentifyScroll.disguised?).to be_true
      expect(Kind::LightWand.disguised?).to be_true
      expect(Kind::LongSword.disguised?).to be_false
    end
  end

  describe "a new item" do
    it "takes the variants it is given" do
      item = described_class.new Kind::LongSword, Condition::Masterwork,
        level: 4, quality: Roguelike::Ratio.new(2_500)

      expect(item.level).to eq 4
      expect(item.quality).to eq Roguelike::Ratio.new(2_500)
      expect(item.condition).to eq Condition::Masterwork
    end

    it "drops a level, a quality and a condition a kind cannot carry" do
      item = described_class.new Kind::HealingPotion, Condition::Masterwork,
        level: 4, quality: Roguelike::Ratio.new(2_500)

      expect(item.level).to eq 1
      expect(item.quality).to eq Roguelike::Ratio::ZERO
      expect(item.condition).to eq Condition::Plain
    end

    it "gives a stack no level and the nearest quality step" do
      item = described_class.new Kind::Arrow, level: 4, quality: Roguelike::Ratio.new(4_000)

      expect(item.level).to eq 1
      expect(item.quality).to eq Roguelike::Ratio.new(5_000)
      expect(item.quality_word).to eq "fine"
    end

    it "holds one of anything that does not stack" do
      expect(described_class.new(Kind::LongSword, count: 5).count).to eq 1
    end

    it "holds the count of anything that does" do
      expect(described_class.new(Kind::Arrow, count: 5).count).to eq 5
    end

    it "starts a wand at full charges" do
      expect(described_class.new(Kind::LightWand).charges).to eq Kind::LightWand.charges
    end

    it "gives nothing else charges" do
      expect(described_class.new(Kind::LongSword).charges).to be_nil
    end
  end

  describe "sizing" do
    # A long sword at quality 0, on levels 1, 5 and 10.
    it "grows to-hit by a tenth of the rise in par" do
      first = described_class.new Kind::LongSword
      fifth = described_class.new Kind::LongSword, level: 5
      tenth = described_class.new Kind::LongSword, level: 10

      expect(first.to_hit.to_s).to eq "1.0"
      expect(fifth.to_hit.to_s).to eq "1.1"
      expect(tenth.to_hit.to_s).to eq "1.2"
    end

    it "grows a damage range by all of the rise in par" do
      first = described_class.new Kind::LongSword
      fifth = described_class.new Kind::LongSword, level: 5
      tenth = described_class.new Kind::LongSword, level: 10

      expect(first.span.to_s).to eq "2.5–6.5"
      expect(fifth.span.to_s).to eq "4.0–10.4"
      expect(tenth.span.to_s).to eq "6.5–16.9"
    end

    it "grows AC and DR by a tenth of the rise in par" do
      expect(described_class.new(Kind::PlateArmor, level: 10).dr).to eq Roguelike::Fixed.new(174)
      expect(described_class.new(Kind::ChainMail, level: 10).ac).to eq Roguelike::Fixed.new(522)
    end

    it "reads the last par entry past the last level" do
      expect(described_class.new(Kind::LongSword, level: 14).to_hit)
        .to eq described_class.new(Kind::LongSword, level: 10).to_hit
    end

    it "moves a line by a fifth at either end of quality" do
      best = described_class.new Kind::ChainMail, quality: Roguelike::Ratio.new(10_000)
      worst = described_class.new Kind::ChainMail, quality: Roguelike::Ratio.new(-10_000)

      expect(best.ac).to eq Roguelike::Fixed.new(540)
      expect(worst.ac).to eq Roguelike::Fixed.new(360)
    end

    it "takes the condition as a share" do
      damaged = described_class.new Kind::ChainMail, Condition::Damaged
      masterwork = described_class.new Kind::ChainMail, Condition::Masterwork

      expect(damaged.ac).to eq Roguelike::Fixed.new(383)
      expect(masterwork.ac).to eq Roguelike::Fixed.new(495)
    end

    it "leaves the chances alone" do
      deep = described_class.new Kind::LeatherArmor, level: 10, quality: Roguelike::Ratio.new(10_000)

      expect(deep.dodge).to eq Kind::LeatherArmor.dodge
    end

    it "sizes plate armor's DR" do
      expect(described_class.new(Kind::PlateArmor).dr).to eq Roguelike::Fixed.new(150)
      expect(described_class.new(Kind::PlateArmor, level: 10).dr).to eq Roguelike::Fixed.new(174)
    end
  end

  describe "#draw" do
    it "starts at its kind's draw on level 1" do
      expect(described_class.new(Kind::Bow).draw).to eq Roguelike::Ratio.new(11_000)
      expect(described_class.new(Kind::Sling).draw).to eq Roguelike::Ratio.new(13_000)
    end

    it "grows by all of the rise in par" do
      expect(described_class.new(Kind::Bow, level: 10).draw).to eq Roguelike::Ratio.new(28_600)
      expect(described_class.new(Kind::Sling, level: 5).draw).to eq Roguelike::Ratio.new(20_800)
    end

    it "is nothing on a thing that shoots nothing" do
      expect(described_class.new(Kind::LongSword, level: 8).draw).to eq Roguelike::Ratio::ZERO
    end
  end

  describe "#per_turn" do
    it "is the mean of the span while a swing takes one turn" do
      item = described_class.new Kind::ShortSword

      expect(item.per_turn).to eq Roguelike::Fixed.new(350)
    end

    it "divides the mean by the turns a swing takes" do
      expect(described_class.new(Kind::Dagger).per_turn).to eq Roguelike::Fixed.new(333)
      expect(described_class.new(Kind::Spear).per_turn).to eq Roguelike::Fixed.new(360)
    end

    it "ranks a heavier weapon above a lighter one" do
      dagger = described_class.new Kind::Dagger
      sword = described_class.new Kind::LongSword

      expect(sword.per_turn).to be > dagger.per_turn
    end
  end

  describe "#ac" do
    it "takes a misfit off a shield of the wrong size" do
      shield = described_class.new Kind::Shield, size: Roguelike::Size::Small

      expect(shield.ac(Roguelike::Size::Medium)).to eq Roguelike::Fixed.whole(1)
    end

    it "is nothing at all for anything that is not armor" do
      expect(described_class.new(Kind::LongSword).ac).to eq Roguelike::Fixed::ZERO
    end
  end

  describe "the blessed line" do
    it "adds lucky to a weapon" do
      expect(described_class.new(Kind::Dagger, blessing: Roguelike::Blessing::Blessed).lucky).to eq Roguelike::Chance.new(300)
      expect(described_class.new(Kind::Dagger).lucky).to eq Roguelike::Chance::NEVER
    end

    it "adds sized DR to leather and chain" do
      expect(described_class.new(Kind::LeatherArmor, blessing: Roguelike::Blessing::Blessed).dr).to eq Roguelike::Fixed.new(30)
      expect(described_class.new(Kind::ChainMail, blessing: Roguelike::Blessing::Blessed).dr).to eq Roguelike::Fixed.new(50)
    end

    it "cuts what plate adds to a blow" do
      expect(described_class.new(Kind::PlateArmor).blow_drag).to eq 40
      expect(described_class.new(Kind::PlateArmor, blessing: Roguelike::Blessing::Blessed).blow_drag).to eq 25
    end

    it "stacks a blessing's deflect, dodge and parry with the piece's own" do
      expect(described_class.new(Kind::Shield, blessing: Roguelike::Blessing::Blessed).deflect).to eq Roguelike::Chance.new(1_270)
      expect(described_class.new(Kind::PaddedJacket, blessing: Roguelike::Blessing::Blessed).dodge).to eq Roguelike::Chance.new(882)
      expect(described_class.new(Kind::Gloves, blessing: Roguelike::Blessing::Blessed).parry).to eq Roguelike::Chance.new(200)
      expect(described_class.new(Kind::Boots, blessing: Roguelike::Blessing::Blessed).dodge).to eq Roguelike::Chance.new(396)
    end

    it "takes off an attacker's lucky for a cap" do
      expect(described_class.new(Kind::Cap, blessing: Roguelike::Blessing::Blessed).lucky_shift).to eq -50
    end
  end

  describe "a blessing" do
    it "is uncursed and hidden on a new item" do
      item = described_class.new Kind::LongSword

      expect(item.blessing).to eq Roguelike::Blessing::Uncursed
      expect(item.blessing_known?).to be_false
    end

    it "takes the one it is given" do
      item = described_class.new Kind::LongSword, blessing: Roguelike::Blessing::Cursed

      expect(item.cursed?).to be_true
      expect(item.blessed?).to be_false
    end

    # Unlike a quality, anything can be blessed. A cursed potion is a
    # classic.
    it "goes on a kind that cannot take a quality" do
      potion = described_class.new Kind::HealingPotion,
        blessing: Roguelike::Blessing::Blessed

      expect(potion.blessed?).to be_true
      expect(potion.quality).to eq Roguelike::Ratio::ZERO
    end

    it "is revealed once and then known" do
      item = described_class.new Kind::LongSword

      expect(item.reveal_blessing).to be_true
      expect(item.blessing_known?).to be_true
      expect(item.reveal_blessing).to be_false
    end

    it "lifts a curse once, and leaves the blessing known" do
      item = described_class.new Kind::LongSword, blessing: Roguelike::Blessing::Cursed

      expect(item.uncurse).to be_true
      expect(item.cursed?).to be_false
      expect(item.blessing_known?).to be_true
      expect(item.uncurse).to be_false
    end

    it "lifts no curse off something that was not cursed" do
      item = described_class.new Kind::LongSword

      expect(item.uncurse).to be_false
      expect(item.blessing_known?).to be_false
    end

    it "round-trips through JSON after a curse is lifted" do
      item = described_class.new Kind::LongSword, blessing: Roguelike::Blessing::Cursed
      item.uncurse

      expect(described_class.from_json(item.to_json)).to eq item
    end

    # Phase 11 uses this. A cursed weapon cannot be put down.
    it "sticks when it is cursed" do
      cursed = described_class.new Kind::LongSword, blessing: Roguelike::Blessing::Cursed
      plain = described_class.new Kind::LongSword

      expect(cursed.sticks?).to be_true
      expect(plain.sticks?).to be_false
    end
  end

  describe "#looks_like?" do
    # The character cannot see a hidden curse, so it does not decide which
    # letter a thing goes under.
    it "ignores a blessing nobody has found out" do
      plain = described_class.new Kind::Arrow, count: 5
      cursed = described_class.new Kind::Arrow, count: 5,
        blessing: Roguelike::Blessing::Cursed

      expect(plain.looks_like?(cursed)).to be_true
      expect(plain.stacks_with?(cursed)).to be_false
    end

    it "reads a blessing once it is known" do
      plain = described_class.new Kind::Arrow, count: 5
      cursed = described_class.new Kind::Arrow, count: 5,
        blessing: Roguelike::Blessing::Cursed, blessing_known: true

      expect(plain.looks_like?(cursed)).to be_false
    end

    it "keeps a kind that does not stack to itself" do
      one = described_class.new Kind::LongSword
      two = described_class.new Kind::LongSword

      expect(one.looks_like?(two)).to be_false
    end

    it "reads what the character can see" do
      plain = described_class.new Kind::Arrow, count: 5
      sharp = described_class.new Kind::Arrow, quality: Roguelike::Ratio.new(5000), count: 5

      expect(plain.looks_like?(sharp)).to be_false
    end
  end

  describe "#might_be?" do
    alias Blessing = Roguelike::Blessing

    def arrows(blessing : Blessing? = nil, quality : Int32 = 0,
               condition : Condition = Condition::Plain) : Roguelike::Item
      described_class.new Kind::Arrow, condition, count: 3, quality: Roguelike::Ratio.new(quality),
        blessing: blessing || Blessing::Uncursed, blessing_known: !blessing.nil?
    end

    it "matches an unknown blessing to a known one either way round" do
      expect(arrows.might_be?(arrows Blessing::Blessed)).to be_true
      expect(arrows(Blessing::Blessed).might_be?(arrows)).to be_true
      expect(arrows.might_be?(arrows)).to be_true
    end

    it "matches two known blessings only when they are the same" do
      expect(arrows(Blessing::Blessed).might_be?(arrows Blessing::Blessed)).to be_true
      expect(arrows(Blessing::Blessed).might_be?(arrows Blessing::Uncursed)).to be_false
    end

    it "matches nothing to a known curse on either side" do
      expect(arrows(Blessing::Cursed).might_be?(arrows)).to be_false
      expect(arrows.might_be?(arrows Blessing::Cursed)).to be_false
      expect(arrows(Blessing::Cursed).might_be?(arrows Blessing::Cursed)).to be_false
    end

    it "matches a hidden curse, because nobody knows of it" do
      hidden = described_class.new Kind::Arrow, count: 3, blessing: Blessing::Cursed

      expect(arrows.might_be?(hidden)).to be_true
    end

    it "reads the quality and the condition" do
      expect(arrows.might_be?(arrows quality: 5_000)).to be_false
      expect(arrows.might_be?(arrows condition: Condition::Masterwork)).to be_false
      expect(arrows.might_be?(arrows condition: Condition::Damaged)).to be_false
    end

    it "matches nothing of another kind" do
      stones = described_class.new Kind::Stone, count: 3

      expect(arrows.might_be?(stones)).to be_false
    end

    it "keeps a kind that does not stack to itself" do
      one = described_class.new Kind::LongSword
      two = described_class.new Kind::LongSword

      expect(one.might_be?(two)).to be_false
    end
  end

  describe "#merge" do
    it "adds the counts" do
      one = described_class.new Kind::Arrow, count: 5
      two = described_class.new Kind::Arrow, count: 7

      expect(one.merge(two).count).to eq 12
    end

    it "keeps the larger handling" do
      one = described_class.new Kind::Arrow, count: 5
      one.handle 40
      two = described_class.new Kind::Arrow, count: 7
      two.handle 9

      expect(one.merge(two).handling).to eq 40
      expect(two.merge(one).handling).to eq 40
    end

    it "is put down when either part was" do
      one = described_class.new Kind::Arrow, count: 5
      two = described_class.new Kind::Arrow, count: 7
      two.set_down

      expect(one.merge(two).dropped?).to be_true
      expect(two.merge(one).dropped?).to be_true
    end
  end

  describe "#crack" do
    # The constructor refuses a condition on a wand, so this is the only way
    # one gets there.
    it "marks a wand damaged" do
      wand = described_class.new Kind::LightWand

      expect(wand.crack).to be_true
      expect(wand.condition.damaged?).to be_true
    end

    it "does nothing twice" do
      wand = described_class.new Kind::LightWand
      wand.crack

      expect(wand.crack).to be_false
    end
  end

  describe "#bless" do
    it "blesses and says so" do
      item = described_class.new Kind::LongSword

      expect(item.bless).to be_true
      expect(item.blessed?).to be_true
      expect(item.blessing_known?).to be_true
    end

    it "does nothing to something already blessed" do
      item = described_class.new Kind::LongSword,
        blessing: Roguelike::Blessing::Blessed

      expect(item.bless).to be_false
    end
  end

  describe "handling" do
    it "starts at nothing and adds up" do
      item = described_class.new Kind::LongSword
      expect(item.handling).to eq 0

      item.handle 3
      item.handle 1

      expect(item.handling).to eq 4
    end

    it "rides along when a stack is split" do
      item = described_class.new Kind::Arrow, count: 12
      item.handle 30

      expect(item.with_count(4).handling).to eq 30
    end

    it "round-trips through a save file" do
      item = described_class.new Kind::Arrow, count: 12
      item.handle 30

      expect(described_class.from_json(item.to_json).handling).to eq 30
    end
  end

  describe "#stacks_with?" do
    it "joins two of the same" do
      one = described_class.new Kind::Arrow, count: 3
      two = described_class.new Kind::Arrow, count: 5

      expect(one.stacks_with?(two)).to be_true
    end

    # A person firing them would want to know which is which.
    it "keeps a plus apart from a plain one" do
      plain = described_class.new Kind::Arrow, count: 3
      blessed = described_class.new Kind::Arrow, quality: Roguelike::Ratio.new(5000), count: 3

      expect(plain.stacks_with?(blessed)).to be_false
    end

    it "keeps a damaged one apart" do
      plain = described_class.new Kind::Arrow, count: 3
      worn = described_class.new Kind::Arrow, Condition::Damaged, count: 3

      expect(plain.stacks_with?(worn)).to be_false
    end

    it "keeps a cursed one apart" do
      plain = described_class.new Kind::Arrow, count: 3
      cursed = described_class.new Kind::Arrow, count: 3,
        blessing: Roguelike::Blessing::Cursed

      expect(plain.stacks_with?(cursed)).to be_false
    end

    # One known and one not are two piles. A person who put them together
    # would lose track of which was which.
    it "keeps a known blessing apart from an unknown one" do
      hidden = described_class.new Kind::Arrow, count: 3
      shown = described_class.new Kind::Arrow, count: 3, blessing_known: true

      expect(hidden.stacks_with?(shown)).to be_false
    end

    it "never joins two of a kind that does not stack" do
      one = described_class.new Kind::LongSword
      two = described_class.new Kind::LongSword

      expect(one.stacks_with?(two)).to be_false
    end
  end

  describe "#spend" do
    it "uses a charge at a time" do
      wand = described_class.new Kind::LightWand
      charges = Kind::LightWand.charges

      expect(wand.spend).to be_true
      expect(wand.charges).to eq charges - 1
    end

    it "runs out" do
      wand = described_class.new Kind::LightWand
      Kind::LightWand.charges.times { wand.spend }

      expect(wand.spent?).to be_true
      expect(wand.spend).to be_false
    end

    it "does nothing to something with no charges" do
      expect(described_class.new(Kind::LongSword).spend).to be_false
    end
  end

  describe "#weight" do
    it "counts the whole stack" do
      one = described_class.new Kind::Arrow, count: 1
      ten = described_class.new Kind::Arrow, count: 10

      expect(ten.weight).to eq one.weight * 10
    end
  end

  describe "serialization" do
    it "round-trips through JSON" do
      item = described_class.new Kind::Arrow, Condition::Damaged, quality: Roguelike::Ratio.new(-5000), count: 7,
        blessing: Roguelike::Blessing::Cursed, blessing_known: true

      expect(described_class.from_json(item.to_json)).to eq item
    end

    it "keeps the mark of a pile the character put down" do
      item = described_class.new Kind::Arrow, count: 3
      item.set_down

      expect(described_class.from_json(item.to_json).dropped?).to be_true
    end

    it "writes no mark for a pile the character never put down" do
      stored = JSON.parse described_class.new(Kind::Arrow).to_json

      expect(stored.as_h.has_key? "dropped").to be_false
    end

    it "round-trips a wand with charges spent" do
      wand = described_class.new Kind::LightWand
      2.times { wand.spend }

      expect(described_class.from_json(wand.to_json).charges).to eq wand.charges
    end

    # A save file holds the member name. An old save has to keep meaning what
    # it meant, so a member is never removed and never reordered.
    it "stores the kind by name" do
      stored = JSON.parse described_class.new(Kind::LongSword).to_json

      expect(stored["kind"]).to eq "long_sword"
    end
  end

  describe "a thing that burns" do
    it "starts out unlit" do
      expect(Roguelike::Item.new(Roguelike::ItemKind::Torch).lit?).to be_false
    end

    it "throws light once it is lit" do
      torch = Roguelike::Item.new Roguelike::ItemKind::Torch

      expect(torch.light).to eq 0
      expect(torch.kindle).to be_true
      expect(torch.lit?).to be_true
      expect(torch.light).to eq Roguelike::ItemKind::Torch.light
    end

    it "goes out again" do
      torch = Roguelike::Item.new Roguelike::ItemKind::Torch, lit: true

      expect(torch.douse).to be_true
      expect(torch.lit?).to be_false
      expect(torch.douse).to be_false
    end

    it "says so when it is already alight" do
      torch = Roguelike::Item.new Roguelike::ItemKind::Torch, lit: true

      expect(torch.kindle).to be_false
    end

    it "keeps the flame through JSON" do
      torch = Roguelike::Item.new Roguelike::ItemKind::Torch, lit: true

      expect(Roguelike::Item.from_json(torch.to_json).lit?).to be_true
    end
  end

  describe "a thing that does not burn" do
    it "cannot be lit" do
      sword = Roguelike::Item.new Roguelike::ItemKind::LongSword

      expect(sword.burns?).to be_false
      expect(sword.kindle).to be_false
      expect(sword.lit?).to be_false
      expect(sword.light).to eq 0
    end

    it "ignores a lit flag it was built with" do
      expect(Roguelike::Item.new(Roguelike::ItemKind::LongSword, lit: true).lit?).to be_false
    end
  end
end
