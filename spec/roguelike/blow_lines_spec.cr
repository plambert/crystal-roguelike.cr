require "../spec_helper"

Spectator.describe "how an attack is told" do
  alias Affix = Roguelike::Affix
  alias AffixKind = Roguelike::AffixKind
  alias Blessing = Roguelike::Blessing
  alias Chance = Roguelike::Chance
  alias Event = Roguelike::Event
  alias Fixed = Roguelike::Fixed
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Lore = Roguelike::Lore
  alias Outcome = Roguelike::Strike::Outcome
  alias Ratio = Roguelike::Ratio
  alias Strike = Roguelike::Strike

  # An attack that ended in *outcome*, lucky and crit as given, taking
  # *damage* hundredths.
  def struck(outcome : Outcome, damage : Int32 = 0, lucky : Bool = false,
             crit : Bool = false) : Strike
    Strike.new outcome, lucky, crit, Chance.new(5_000), Chance::NEVER, Chance::NEVER,
      Chance.new(100), Chance.new(300), Fixed.new(damage), Fixed.new(damage),
      [] of Roguelike::Riposte
  end

  PLAIN = {"You hit the orc", "You graze the orc"}
  LUCKY = {"You get lucky and hit the orc", "You get lucky and graze the orc"}

  describe "a blow that lands" do
    it "gives the damage as a whole number" do
      expect(Game.told struck(Outcome::Hit, 460), PLAIN, LUCKY).to eq "You hit the orc for 5."
    end

    it "is a graze when the damage rounds to 0" do
      expect(Game.told struck(Outcome::Hit, 40), PLAIN, LUCKY).to eq "You graze the orc."
    end

    it "says a crit hit hard" do
      expect(Game.told struck(Outcome::Hit, 1_100, crit: true), PLAIN, LUCKY)
        .to eq "You hit the orc hard for 11."
    end

    it "says a lucky hit was lucky" do
      expect(Game.told struck(Outcome::Parried, 300, lucky: true), PLAIN, LUCKY)
        .to eq "You get lucky and hit the orc for 3."
    end

    it "puts a flank after the crit" do
      expect(Game.told struck(Outcome::Hit, 1_100, crit: true), PLAIN, LUCKY, " from behind")
        .to eq "You hit the orc hard from behind for 11."
    end
  end

  describe "an attack that fails" do
    it "says why" do
      lines = {Outcome::Missed, Outcome::Dodged, Outcome::Parried, Outcome::Deflected}.map do |outcome|
        Game.failed struck(outcome), "missed", "dodged", "guarded"
      end

      expect(lines).to eq({"missed", "dodged", "guarded", "guarded"})
    end
  end

  describe "the event" do
    it "carries the reason a failure failed" do
      dodged = Event::Attack.of struck(Outcome::Dodged)
      deflected = Event::Attack.of struck(Outcome::Deflected)

      expect(dodged.dodged).to be_true
      expect(dodged.hit?).to be_false
      expect(deflected.deflected).to be_true
      expect(deflected.parried).to be_nil
    end

    it "carries a lucky hit and a crit, and no reason" do
      attack = Event::Attack.of struck(Outcome::Parried, 300, lucky: true, crit: true)

      expect(attack.hit?).to be_true
      expect(attack.lucky).to be_true
      expect(attack.crit).to be_true
      expect(attack.parried).to be_nil
      expect(attack.damage).to eq 3
    end

    it "writes nothing new for a plain hit" do
      json = Event::Attack.of(struck(Outcome::Hit, 500)).to_json

      expect(json).not_to contain "lucky"
      expect(json).not_to contain "crit"
    end
  end

  describe "an item's name" do
    let(lore) { Lore.new }

    it "ends a weapon's with its to-hit and dps" do
      sword = Item.new Kind::LongSword

      expect(lore.name sword, numbers: true).to eq "a long sword (+#{sword.to_hit}, #{sword.per_turn}dps)"
    end

    it "ends armor's with its AC, and DR when it has any" do
      expect(lore.name Item.new(Kind::Cap), numbers: true).to eq "a cap (AC 0.6)"
      expect(lore.name Item.new(Kind::PlateArmor), numbers: true).to match /^plate armor \(AC \d+\.\d, DR \d\.\d\)$/
    end

    it "ends ammunition's with its damage" do
      expect(lore.name Item.new(Kind::Arrow, count: 3), numbers: true).to eq "3 arrows (1.0–6.0)"
    end

    it "ends a launcher's with its to-hit and draw" do
      expect(lore.name Item.new(Kind::Bow), numbers: true).to eq "a bow (+1.0, ×1.0)"
    end

    it "has no numbers while the item is unidentified" do
      sword = Item.new Kind::LongSword, uses_to_know: 5,
        affixes: [Affix.new(AffixKind::Heavy, Ratio.new(0))]

      expect(lore.name sword, numbers: true).to eq "a heavy long sword"
    end

    it "leaves out what a blessing nobody knows adds" do
      leather = Item.new Kind::LeatherArmor, blessing: Blessing::Blessed

      expect(leather.dr).not_to eq Fixed::ZERO
      expect(lore.name leather, numbers: true).to eq "leather armor (AC #{leather.ac})"
    end

    it "has no numbers unless asked" do
      expect(lore.name Item.new(Kind::Cap)).to eq "a cap"
    end
  end
end
