require "../spec_helper"

Spectator.describe "Roguelike::Lore#sort_key" do
  alias Kind = Roguelike::ItemKind
  alias Item = Roguelike::Item
  alias Affix = Roguelike::Affix
  alias AffixKind = Roguelike::AffixKind
  alias Blessing = Roguelike::Blessing
  alias Condition = Roguelike::Condition
  alias Ratio = Roguelike::Ratio
  alias Regard = Roguelike::Regard

  let(lore) { Roguelike::Lore.roll Roguelike::Rng.new(Playing::SEED) }

  # *items* in the order the sort key puts them.
  def ordered(lore : Roguelike::Lore, items : Array(Item)) : Array(Item)
    items.each_with_index.to_a.sort_by { |(item, index)| {lore.sort_key(item), index} }.map &.[0]
  end

  # An identified rapier with *affixes*.
  def rapier(affixes : Array(AffixKind) = [] of AffixKind) : Item
    item = Item.new Kind::Rapier, affixes: affixes.map { |kind| Affix.new(kind, Ratio.new(5000)) }
    item.identify
    item
  end

  it "puts the distinguishing words first and the class words after" do
    lore.learn Kind::IdentifyScroll

    expect(lore.sort_key(Item.new(Kind::IdentifyScroll))[0]).to eq "identify, scroll of"
    expect(lore.sort_key(Item.new(Kind::Bread))[0]).to eq "bread, loaf of"
    expect(lore.sort_key(Item.new(Kind::LongSword))[0]).to eq "long sword"
    expect(lore.sort_key(Item.new(Kind::Corpse, creature: Roguelike::Kind::Orc))[0]).to eq "orc, corpse"
  end

  # The owner's case. One scroll of Z comes after several scrolls of A.
  it "ignores the count and the plural" do
    lore.learn Kind::RepairScroll
    lore.learn Kind::BlessingScroll
    one = Item.new Kind::RepairScroll
    two = Item.new Kind::BlessingScroll, count: 2

    expect(lore.name(one)).to eq "a scroll of repair"
    expect(lore.name(two)).to eq "2 scrolls of blessing"
    expect(ordered(lore, [one, two])).to eq [two, one]
    expect(lore.sort_key(Item.new(Kind::Arrow, count: 9))).to eq lore.sort_key(Item.new(Kind::Arrow))
  end

  it "ignores the blessing" do
    blessed = Item.new Kind::Dagger, blessing: Blessing::Blessed, blessing_known: true
    cursed = Item.new Kind::Dagger, blessing: Blessing::Cursed, blessing_known: true

    expect(lore.sort_key(blessed)).to eq lore.sort_key(Item.new(Kind::Dagger))
    expect(lore.sort_key(cursed)).to eq lore.sort_key(Item.new(Kind::Dagger))
  end

  it "keeps condition and quality words out of the first part" do
    damaged = Item.new Kind::Mace, condition: Condition::Damaged
    crude = Item.new Kind::Arrow, quality: Ratio.new(-10_000)
    dagger = Item.new Kind::Dagger, condition: Condition::Masterwork

    expect(lore.name(damaged)).to eq "a damaged mace"
    expect(lore.name(crude)).to eq "a crude arrow"
    expect(ordered(lore, [damaged, crude, dagger])).to eq [crude, dagger, damaged]
  end

  it "puts the better of two alike first" do
    damaged = Item.new Kind::Mace, condition: Condition::Damaged
    plain = Item.new Kind::Mace
    masterwork = Item.new Kind::Mace, condition: Condition::Masterwork
    crude = Item.new Kind::Arrow, quality: Ratio.new(-10_000)
    superb = Item.new Kind::Arrow, quality: Ratio.new(10_000)

    expect(ordered(lore, [damaged, plain, masterwork])).to eq [masterwork, plain, damaged]
    expect(ordered(lore, [crude, superb])).to eq [superb, crude]
  end

  it "sorts a weapon with affixes under its type, after the one without" do
    plain = rapier
    named = rapier [AffixKind::True, AffixKind::Piercing]
    keen = rapier [AffixKind::Keen]
    spear = Item.new Kind::Spear

    expect(lore.name(named)).to start_with "a true rapier of piercing"
    expect(lore.sort_key(named)[0]).to eq "rapier"
    expect(ordered(lore, [spear, named, keen, plain])).to eq [plain, keen, named, spear]
  end

  it "breaks no tie on an affix the character has not seen" do
    hidden = Item.new Kind::Rapier, affixes: [Affix.new(AffixKind::Piercing, Ratio.new(5000))],
      uses_to_know: 5

    expect(hidden.identified?).to be_false
    expect(lore.sort_key(hidden)).to eq lore.sort_key(rapier)
  end

  describe "an item nobody has found out" do
    it "is keyed by its look" do
      look = lore.appearance(Kind::TeleportScroll)
      color = lore.appearance(Kind::HealingPotion)

      expect(lore.sort_key(Item.new(Kind::TeleportScroll))[0]).to eq "#{look.try &.downcase}, scroll"
      expect(lore.sort_key(Item.new(Kind::HealingPotion, count: 3))[0]).to eq "#{color}, potion"
      expect(lore.sort_key(Item.new(Kind::ResizingOil))[0]).to eq "#{lore.appearance Kind::ResizingOil}, oil"
    end

    it "takes the key of what it is once the kind is learned" do
      lore.learn Kind::HealingPotion

      expect(lore.sort_key(Item.new(Kind::HealingPotion))[0]).to eq "healing, potion of"
    end

    # Two unread scrolls sort by their labels alone. Whichever true type is
    # behind a label, the order is the same.
    it "sorts by the label whatever the type" do
      kinds = Kind.values.select &.item_class.scroll?
      first, second = kinds.first(2).map { |kind| Item.new kind }
      first_look, second_look = {first, second}.map { |item| lore.appearance(item.kind).to_s.downcase }
      expected = first_look < second_look ? [first, second] : [second, first]

      expect(ordered(lore, [first, second])).to eq expected
    end

    it "is keyed by its class from too far to read" do
      expect(lore.sort_key(Item.new(Kind::IdentifyScroll), Regard::Kind)[0]).to eq "scroll"
      lore.learn Kind::IdentifyScroll
      expect(lore.sort_key(Item.new(Kind::IdentifyScroll), Regard::Kind)[0]).to eq "scroll"
    end
  end

  it "puts fresh food before stale, and whole before bitten" do
    stale = Item.new Kind::FreshMeat, age: Roguelike::Food.facts(Kind::FreshMeat).keeps + 1
    fresh = Item.new Kind::FreshMeat

    expect(stale.freshness).to_not eq Roguelike::Freshness::Fresh
    expect(lore.sort_key(stale)[0]).to eq "meat, piece of"
    expect(lore.sort_key(fresh)[0]).to eq "meat, piece of"
    expect(ordered(lore, [stale, fresh])).to eq [fresh, stale]
  end

  it "keeps the list order between items that are alike" do
    one = Item.new Kind::Arrow, count: 3
    other = Item.new Kind::Arrow, count: 7

    expect(ordered(lore, [one, other])).to eq [one, other]
    expect(ordered(lore, [other, one])).to eq [other, one]
  end

  it "ignores letter case" do
    lore.amulet = "Zebra Amulet"
    amulet = Item.new Kind::Amulet

    expect(ordered(lore, [amulet, Item.new(Kind::Arrow)]).map &.kind).to eq [Kind::Arrow, Kind::Amulet]
    expect(lore.sort_key(amulet)[0]).to eq "zebra amulet"
  end
end
