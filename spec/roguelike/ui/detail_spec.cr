require "../../spec_helper"

Spectator.describe Roguelike::Ui::Detail do
  alias Affix = Roguelike::Affix
  alias AffixKind = Roguelike::AffixKind
  alias Blessing = Roguelike::Blessing
  alias Chance = Roguelike::Chance
  alias Combat = Roguelike::Combat
  alias Fixed = Roguelike::Fixed
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Ratio = Roguelike::Ratio

  # A lit room with the character in the middle and nothing to fight.
  def bare : Roguelike::Game
    floor = Roguelike::Floor.parse "room", "#####\n#...#\n#.<.#\n#...#\n#####"
    floor.clear_items 2, 2
    floor.ambient = 1

    Roguelike::Game.new Roguelike::World.new(Playing::SEED, {"room" => floor}),
      Roguelike::Player.new("room", 2, 2)
  end

  # An identified item of *kind* carrying *affixes*, each rolled at *roll*.
  def magic(kind : Kind, affixes : Array(AffixKind) = [] of AffixKind, roll : Int32 = 0,
            blessing : Blessing = Blessing::Uncursed, known : Bool = false) : Item
    Item.new kind, blessing: blessing, blessing_known: known,
      affixes: affixes.map { |affix| Affix.new(affix, Ratio.new(roll)) }
  end

  describe "a weapon" do
    it "names each affix on the line of the stat it changes" do
      lines = described_class.about bare, magic(Kind::LongSword, [AffixKind::Keen, AffixKind::Piercing])

      expect(lines).to contain "crit +3.0% (keen +2%)"
      expect(lines).to contain "ignores 15.0% of DR (of piercing)"
      expect(lines.none? &.ends_with?("(keen)")).to be_true
    end

    it "names a swing affix beside the swing" do
      lines = described_class.about bare, magic(Kind::LongSword, [AffixKind::Swift])

      expect(lines).to contain "swing slow (110, swift -8%)"
    end

    it "says what the weapon does in a turn on its own and against a typical foe" do
      sword = Item.new Kind::LongSword
      lines = described_class.about bare, sword

      expect(lines).to contain "#{sword.per_turn} dps"
      expect(lines.any? &.ends_with?("dps against a typical foe here")).to be_true
    end

    it "writes a mace's multiplier and penetration" do
      lines = described_class.about bare, Item.new(Kind::Mace)

      expect(lines).to contain "crit multiplier +0.5"
      expect(lines).to contain "ignores 20.0% of DR"
    end

    it "leaves out the lucky line of a blessing nobody knows" do
      lines = described_class.about bare, magic(Kind::LongSword, blessing: Blessing::Blessed)

      expect(lines.none? &.starts_with?("lucky")).to be_true
    end

    it "names a known blessing as the source of its lucky line" do
      lines = described_class.about bare, magic(Kind::LongSword, blessing: Blessing::Blessed, known: true)

      expect(lines).to contain "lucky +3.0% (blessed)"
    end

    it "names every source of lucky when there are two" do
      sword = magic Kind::LongSword, [AffixKind::Fortune], blessing: Blessing::Blessed, known: true
      lines = described_class.about bare, sword

      expect(lines).to contain "lucky +5.0% (blessed +3.0%, of fortune +2%)"
    end
  end

  describe "a shield" do
    it "says what a parry with it does" do
      lines = described_class.about bare, Item.new(Kind::Shield)

      expect(lines).to contain "a parry has a 10% chance to stun"
    end

    it "writes each affix on a line of its own under the rating" do
      lines = described_class.about bare, magic(Kind::Shield, [AffixKind::BrokenArrows])
      rating = lines.index!(&.starts_with?("AC "))

      expect(lines[rating + 1]).to eq "deflect +15% (of broken arrows)"
    end
  end

  describe "the reference" do
    it "is the median of the kinds that live on the floor" do
      kinds = Roguelike::Kind.values.map(&.facts).select(&.depths.includes?(1))
      sorted = kinds.map(&.ac.value).sort!
      half = sorted.size // 2
      middle = sorted.size.odd? ? sorted[half] : (sorted[half - 1] + sorted[half] + 1) // 2

      expect(Combat.reference(1).ac).to eq Fixed.new(middle)
    end

    it "wears nothing" do
      expect(Combat.reference(3).parry_effects).to be_empty
    end
  end

  describe "an item shown" do
    it "is the item itself once the blessing is known" do
      sword = magic Kind::LongSword, blessing: Blessing::Blessed, known: true

      expect(sword.shown.lucky).to eq Chance.new(300)
    end

    it "drops a blessing nobody knows" do
      sword = magic Kind::LongSword, [AffixKind::Keen], blessing: Blessing::Blessed

      expect(sword.shown.lucky).to eq Chance::NEVER
      expect(sword.shown.affixes).to eq sword.affixes
    end
  end
end
