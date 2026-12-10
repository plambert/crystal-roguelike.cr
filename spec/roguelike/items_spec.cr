require "../spec_helper"

Spectator.describe Roguelike::Items do
  alias Kind = Roguelike::ItemKind
  alias Condition = Roguelike::Condition

  def stream(seed : UInt64 = Playing::SEED) : Roguelike::Rng
    Roguelike::Rng.new(seed).derive "loot"
  end

  describe ".make" do
    it "makes the kind it is asked for" do
      item = described_class.make stream, Kind::LongSword

      expect(item.kind).to eq Kind::LongSword
    end

    it "leaves a potion plain" do
      rng = stream

      1_000.times do
        item = described_class.make rng, Kind::HealingPotion
        expect(item.quality).to eq Roguelike::Ratio::ZERO
        expect(item.condition).to eq Condition::Plain
      end
    end

    it "gives a stack a count in its range" do
      rng = stream
      range = Roguelike::Items::STACKS[Kind::Arrow]

      200.times do
        count = described_class.make(rng, Kind::Arrow).count
        expect(count).to be >= range.begin
        expect(count).to be <= range.end
      end
    end

    it "makes one of anything that does not stack" do
      expect(described_class.make(stream, Kind::LongSword).count).to eq 1
    end
  end

  describe ".random" do
    # A run reproduces from its seed. A spec that rolls ten thousand items
    # twice gets the same ten thousand both times.
    it "rolls the same ten thousand items from the same seed" do
      first = Array.new(10_000) { described_class.random(stream(1_u64)).to_s }
      again = Array.new(10_000) { described_class.random(stream(1_u64)).to_s }

      expect(again).to eq first
    end

    it "rolls a different ten thousand from a different seed" do
      rng = stream
      other = stream Playing::SEED + 1

      first = Array.new(10_000) { described_class.random(rng).to_s }
      second = Array.new(10_000) { described_class.random(other).to_s }

      expect(second).not_to eq first
    end

    # Gold is placed on its own rather than rolled as loot, so it is not in
    # the table and never comes out of it.
    it "rolls every kind eventually" do
      rng = stream
      seen = Set(Kind).new
      20_000.times { seen << described_class.random(rng).kind }

      expect(seen).to eq Roguelike::Items::WEIGHTS.keys.to_set
    end

    it "never rolls gold" do
      rng = stream

      5_000.times do
        expect(described_class.random(rng).kind.item_class.treasure?).to be_false
      end
    end

    it "rolls a plain item more often than any other condition" do
      rng = stream
      counts = Hash(Condition, Int32).new 0
      10_000.times do
        item = described_class.random rng
        counts[item.condition] += 1 if item.kind.sized?
      end

      expect(counts[Condition::Plain]).to be > counts[Condition::Damaged]
      expect(counts[Condition::Plain]).to be > counts[Condition::Masterwork]
    end

    it "centers the quality of what does not stack" do
      rng = stream
      found = Array.new(20_000) { described_class.make(rng, Kind::LongSword).quality.value }
      uncursed = found.select { |value| value.abs < 5_000 }

      expect(found.min).to be >= -10_000
      expect(found.max).to be <= 10_000
      expect(uncursed.size).to be > found.size // 2
    end

    it "gives a stack one of the quality steps, most often the middle one" do
      rng = stream
      counts = Hash(Int32, Int32).new 0
      10_000.times { counts[described_class.make(rng, Kind::Arrow).quality.value] += 1 }

      expect(counts.keys.all? { |value| Roguelike::Item::STEPS.includes? value }).to be_true
      expect(counts[0]).to be > counts.values.sum // 2
    end
  end

  describe "the blessing it rolls" do
    it "leaves most things untouched" do
      rng = stream
      counts = Hash(Roguelike::Blessing, Int32).new 0
      10_000.times { counts[described_class.random(rng).blessing] += 1 }

      expect(counts[Roguelike::Blessing::Uncursed])
        .to be > counts[Roguelike::Blessing::Cursed] * 4
      expect(counts[Roguelike::Blessing::Uncursed])
        .to be > counts[Roguelike::Blessing::Blessed] * 4
    end

    it "blesses about twice as often as it curses" do
      rng = stream
      counts = Hash(Roguelike::Blessing, Int32).new 0
      20_000.times { counts[described_class.random(rng).blessing] += 1 }

      ratio = counts[Roguelike::Blessing::Blessed] /
              counts[Roguelike::Blessing::Cursed].to_f
      expect(ratio).to be > 1.6
      expect(ratio).to be < 2.5
    end

    # An item that cannot be put down again is the harshest thing a floor
    # hands out, so it hands one out rarely.
    it "curses fewer than one item in fifteen" do
      rng = stream
      cursed = 0
      20_000.times { cursed += 1 if described_class.random(rng).cursed? }

      expect(cursed).to be < 20_000 // 15
    end

    it "hides the blessing on everything it rolls that can be blessed" do
      rng = stream

      500.times do
        item = described_class.random rng
        expect(item.blessing_known?).to eq !item.kind.blessable?
      end
    end

    it "rolls every item type that cannot be blessed uncursed" do
      rng = stream

      Kind.values.reject(&.blessable?).each do |kind|
        50.times do
          item = described_class.make rng, kind
          expect(item.blessing.uncursed?).to be_true
          expect(item.blessing_known?).to be_true
        end
      end
    end

    # A cursed sword is usually worse than a plain one.
    it "takes a cursed item's quality from the lower half and a blessed one's from the upper" do
      rng = stream

      5_000.times do
        item = described_class.make rng, Kind::LongSword
        expect(item.quality.value).to be <= 0 if item.cursed?
        expect(item.quality.value).to be >= 0 if item.blessed?
      end
    end
  end

  describe "the level by depth" do
    # The levels of *count* long swords made for the floor at *depth*.
    def levels(depth : Int32?, count = 20_000) : Array(Int32)
      rng = stream
      Array.new(count) { described_class.make(rng, Kind::LongSword, depth: depth).level }
    end

    it "falls within a floor above and two below" do
      (1..11).each do |depth|
        found = levels depth, 5_000
        expect(found.min).to be >= Math.max(depth - 1, 1), "floor #{depth}"
        expect(found.max).to be <= depth + 2, "floor #{depth}"
      end
    end

    it "is most often the floor's own depth" do
      found = levels 5

      expect(found.count(5)).to be > found.size // 2
    end

    it "is level 1 with no depth" do
      expect(levels(nil, 200).uniq).to eq [1]
    end

    it "never puts a curse above the floor" do
      rng = stream

      20_000.times do
        item = described_class.make rng, Kind::LongSword, depth: 6
        next unless item.cursed?

        expect(item.level).to be <= 6
      end
    end

    it "gives a stack no level" do
      rng = stream

      200.times { expect(described_class.make(rng, Kind::Arrow, depth: 8).level).to eq 1 }
    end
  end

  describe ".pick" do
    it "never picks a weight of nothing" do
      rng = stream
      choices = { {:never, 0}, {:always, 5} }

      500.times { expect(described_class.pick(rng, choices)).to eq :always }
    end

    it "refuses a table that adds up to nothing" do
      expect { described_class.pick stream, { {:never, 0} } }
        .to raise_error ArgumentError, /nothing to pick/
    end

    it "picks each entry in proportion" do
      rng = stream
      counts = Hash(Symbol, Int32).new 0
      choices = { {:rare, 1}, {:common, 9} }

      10_000.times { counts[described_class.pick(rng, choices)] += 1 }

      expect(counts[:common]).to be > counts[:rare] * 5
    end
  end

  describe "the tables" do
    it "weights every blessing" do
      Roguelike::Blessing.each do |blessing|
        expect(Roguelike::Items::BLESSINGS.any? { |pair| pair[0] == blessing }).to be_true
      end
    end

    it "weights every kind that is rolled as loot" do
      Kind.each do |kind|
        next if kind.item_class.treasure? || kind.item_class.amulet? || kind.item_class.food? ||
                kind.item_class.remains? || kind.item_class.delicacy? || kind.item_class.reagent? ||
                kind.item_class.refuse? || kind.resizing_oil?

        expect(Roguelike::Items::WEIGHTS[kind]?).not_to be_nil
      end
    end

    it "turns some of the potions and scrolls lying about into oils" do
      rng = Roguelike::Rng.new 11_u64
      made = Array.new(2_000) { described_class.oiled rng, Roguelike::Item.new(Kind::IdentifyScroll) }
      oiled = made.count(&.kind.resizing_oil?)

      expect(oiled).to be_within(60).of(2_000 * Roguelike::Items::OILED // 100)
      expect(described_class.oiled(rng, Roguelike::Item.new(Kind::Dagger)).kind).to eq Kind::Dagger
    end

    it "weights nothing that is placed on its own" do
      Roguelike::Items::WEIGHTS.each_key do |kind|
        expect(kind.item_class.treasure?).to be_false
        expect(kind.item_class.amulet?).to be_false
        expect(kind.item_class.food?).to be_false
        expect(kind.item_class.delicacy?).to be_false
        expect(kind.item_class.reagent?).to be_false
        expect(kind.item_class.refuse?).to be_false
      end
    end

    it "weights every kind above nothing" do
      Roguelike::Items::WEIGHTS.each_value { |weight| expect(weight).to be > 0 }
    end

    it "gives a stack range to every kind that stacks and needs one" do
      Roguelike::Items::STACKS.each_key do |kind|
        expect(kind.stacks?).to be_true
      end
    end
  end
end
