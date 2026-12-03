require "json"
require "../roguelike"

module Roguelike
  # Where an affix goes in an item's name, before the kind or after it.
  enum AffixForm
    Prefix
    Suffix
  end

  # Which kinds of item an affix may go on.
  #
  # A member is never removed and never reordered.
  enum AffixFits
    # Melee weapons and launchers.
    Weapons

    # The edged melee weapons in `Affixes::BLADES`.
    Blades

    # Every melee weapon.
    Melee

    # The slow melee weapons, a swing of `Affixes::GREAT` or more. The game
    # has no two-handed weapons, so these stand in for them.
    GreatMelee

    # Every piece of armor.
    Armor

    # Metal armor and shields.
    MetalOrShield

    # Metal body armor.
    MetalBody

    # Body armor that is not metal, and boots.
    LightOrBoots

    # Shields.
    Shields

    # Melee weapons and body armor.
    MeleeOrBody

    # Whether an item of *kind* may carry an affix that fits this way.
    def fits?(kind : ItemKind) : Bool
      found = kind.item_class

      case self
      in .weapons?       then found.melee? || found.ranged_weapon?
      in .blades?        then Affixes::BLADES.includes? kind
      in .melee?         then found.melee?
      in .great_melee?   then found.melee? && kind.swing >= Affixes::GREAT
      in .melee_or_body? then found.melee? || kind.slot == ArmorSlot::Body
      in .armor?, .metal_or_shield?, .metal_body?, .light_or_boots?, .shields?
        found.armor? && worn?(kind)
      end
    end

    # Whether the piece of armor *kind* is one this way takes.
    private def worn?(kind : ItemKind) : Bool
      slot = kind.slot
      body = slot == ArmorSlot::Body
      shield = slot == ArmorSlot::Shield

      case self
      when .metal_or_shield? then kind.metal? || shield
      when .metal_body?      then body && kind.metal?
      when .light_or_boots?  then (body && !kind.metal?) || slot == ArmorSlot::Feet
      when .shields?         then shield
      else                        true
      end
    end
  end

  # What an affix changes, and the unit its range is in.
  #
  # A member is never removed and never reordered.
  enum AffixStat
    # To-hit, in `Fixed`.
    ToHit

    # Crit chance, in basis points.
    Crit

    # The span, as a `Ratio` change on both ends.
    Damage

    # The cost of a blow, as a `Ratio` change. On a melee weapon it changes
    # the swing. On body armor it adds that share of a turn to every blow.
    Swing

    # Penetration, in basis points.
    Penetration

    # The crit multiplier, in basis points.
    CritMultiplier

    # The lucky chance of an attack made with the item, in basis points.
    Lucky

    # Parry, in basis points.
    Parry

    # AC, in `Fixed`.
    Ac

    # DR, in `Fixed`.
    Dr

    # Dodge, in basis points.
    Dodge

    # Deflect, in basis points.
    Deflect

    # What is added to the lucky chance of an attack on the wearer, in
    # basis points.
    LuckyShift

    # No number of its own. Its parry effect carries the damage.
    Spikes

    # Whether `PAR` sizes this stat. Only the `Fixed` stats are sized.
    def sized? : Bool
      to_hit? || ac? || dr?
    end
  end

  # Everything one affix is.
  #
  # *low* and *high* are the ends of its range at item level 1, in the unit
  # *stat* names. *from* is the shallowest item level it turns up at.
  # *obvious* says it can be seen on the item. *bane* says only a cursed
  # item carries it. *stun* is the chance its parry staggers the attacker.
  # *spikes* is what its parry does to an adjacent attacker.
  record AffixFacts,
    name : String,
    form : AffixForm,
    fits : AffixFits,
    stat : AffixStat,
    low : Int32,
    high : Int32,
    from : Int32 = 1,
    obvious : Bool = false,
    bane : Bool = false,
    weight : Int32 = 10,
    stun : Chance = Chance::NEVER,
    spikes : Span? = nil

  # Every named bonus there is, and every bane.
  #
  # A member is never removed and never reordered. A save file holds the
  # member name.
  enum AffixKind
    True
    Keen
    Razor
    Heavy
    Swift
    Piercing
    Sundering
    Slaughter
    Fortune
    Parrying
    Stunning
    Sturdy
    Tempered
    Adamant
    Eel
    Wind
    Attracting
    BrokenArrows
    Bulwark
    Spiked
    Clumsy
    Dull
    Leaden
    Thin
    Misfortune

    def facts : AffixFacts
      Affixes::FACTS[self]
    end

    # What the affix is called in an item's name.
    def name : String
      facts.name
    end

    # Whether it can be seen on the item before it is identified.
    def obvious? : Bool
      facts.obvious
    end

    # Whether it hurts the item's holder.
    def bane? : Bool
      facts.bane
    end
  end

  # One affix on one item, and how far through its range it rolled, from 0
  # to 10,000.
  record Affix, kind : AffixKind, roll : Ratio do
    include JSON::Serializable

    # The value at item level 1, *roll* of the way from low to high.
    def base : Int32
      facts = @kind.facts
      span = (facts.high - facts.low).to_i64
      facts.low + FixedPoint.divide_signed(span * @roll.value, Ratio::SCALE).to_i32
    end

    # The value on an item of *level*. `PAR` sizes the `Fixed` stats.
    def value(level : Int32) : Int32
      found = base
      return found unless @kind.facts.stat.sized?

      FixedPoint.divide_signed(found.to_i64 * Item.par(level), Ratio::SCALE).to_i32
    end
  end

  # The affix pool and how often an item rolls on it.
  module Affixes
    # How often an item that can carry affixes is magic, out of a hundred,
    # from floor 1 down. A floor deeper than the last entry reads the last
    # entry, and a floor above the first reads none.
    MAGIC = [2, 4, 7, 11, 16, 22, 29, 37, 46, 55]

    # How often a magic item has a second affix, out of a hundred, from
    # floor 1 down.
    SECOND = [0, 0, 5, 10, 15, 22, 30, 38, 46, 55]

    # What a blessing adds to `MAGIC`.
    BLESSED_MAGIC = 15

    # How often each affix on a cursed item is a bane, out of a hundred.
    BANE = 50

    # The melee weapons with an edge.
    BLADES = {ItemKind::Dagger, ItemKind::ShortSword, ItemKind::LongSword, ItemKind::Rapier}

    # The least swing of a melee weapon `AffixFits::GreatMelee` takes.
    GREAT = 120

    # A stun on a parry takes this much energy from the attacker.
    STUN = Costs::TURN

    FACTS = {
      AffixKind::True => AffixFacts.new("true", AffixForm::Prefix, AffixFits::Weapons,
        AffixStat::ToHit, 100, 200),
      AffixKind::Keen => AffixFacts.new("keen", AffixForm::Prefix, AffixFits::Blades,
        AffixStat::Crit, 200, 400),
      AffixKind::Razor => AffixFacts.new("razor", AffixForm::Prefix, AffixFits::Blades,
        AffixStat::Crit, 500, 800, from: 6),
      AffixKind::Heavy => AffixFacts.new("heavy", AffixForm::Prefix, AffixFits::Melee,
        AffixStat::Damage, 1_000, 2_000, from: 2, obvious: true),
      AffixKind::Swift => AffixFacts.new("swift", AffixForm::Prefix, AffixFits::Melee,
        AffixStat::Swing, -800, -1_500, from: 4),
      AffixKind::Piercing => AffixFacts.new("of piercing", AffixForm::Suffix, AffixFits::Melee,
        AffixStat::Penetration, 1_500, 2_500, from: 2),
      AffixKind::Sundering => AffixFacts.new("of sundering", AffixForm::Suffix, AffixFits::Melee,
        AffixStat::Penetration, 3_500, 5_000, from: 7),
      AffixKind::Slaughter => AffixFacts.new("of slaughter", AffixForm::Suffix, AffixFits::Melee,
        AffixStat::CritMultiplier, 3_000, 6_000, from: 4),
      AffixKind::Fortune => AffixFacts.new("of fortune", AffixForm::Suffix, AffixFits::Weapons,
        AffixStat::Lucky, 200, 400, from: 3),
      AffixKind::Parrying => AffixFacts.new("of parrying", AffixForm::Suffix, AffixFits::Melee,
        AffixStat::Parry, 400, 800, from: 2),
      AffixKind::Stunning => AffixFacts.new("of stunning", AffixForm::Suffix,
        AffixFits::GreatMelee, AffixStat::Parry, 600, 600, from: 6, stun: Chance.new(2_500)),
      AffixKind::Sturdy => AffixFacts.new("sturdy", AffixForm::Prefix, AffixFits::Armor,
        AffixStat::Ac, 50, 100),
      AffixKind::Tempered => AffixFacts.new("tempered", AffixForm::Prefix,
        AffixFits::MetalOrShield, AffixStat::Dr, 30, 60, from: 4),
      AffixKind::Adamant => AffixFacts.new("adamant", AffixForm::Prefix, AffixFits::MetalBody,
        AffixStat::Dr, 60, 100, from: 8, obvious: true),
      AffixKind::Eel => AffixFacts.new("of the eel", AffixForm::Suffix, AffixFits::LightOrBoots,
        AffixStat::Dodge, 300, 600),
      AffixKind::Wind => AffixFacts.new("of the wind", AffixForm::Suffix, AffixFits::LightOrBoots,
        AffixStat::Dodge, 700, 1_200, from: 5),
      AffixKind::Attracting => AffixFacts.new("attracting", AffixForm::Prefix, AffixFits::Shields,
        AffixStat::Deflect, 500, 500, from: 2),
      AffixKind::BrokenArrows => AffixFacts.new("of broken arrows", AffixForm::Suffix,
        AffixFits::Shields, AffixStat::Deflect, 1_500, 2_500, from: 4),
      AffixKind::Bulwark => AffixFacts.new("of the bulwark", AffixForm::Suffix, AffixFits::Shields,
        AffixStat::Ac, 200, 300, from: 3),
      AffixKind::Spiked => AffixFacts.new("spiked", AffixForm::Prefix, AffixFits::Shields,
        AffixStat::Spikes, 0, 0, from: 3, obvious: true, spikes: Span.whole(1, 3)),

      AffixKind::Clumsy => AffixFacts.new("clumsy", AffixForm::Prefix, AffixFits::Weapons,
        AffixStat::ToHit, -100, -200, bane: true),
      AffixKind::Dull => AffixFacts.new("dull", AffixForm::Prefix, AffixFits::Melee,
        AffixStat::Damage, -1_000, -2_000, bane: true),
      AffixKind::Leaden => AffixFacts.new("leaden", AffixForm::Prefix, AffixFits::MeleeOrBody,
        AffixStat::Swing, 1_000, 1_500, obvious: true, bane: true),
      AffixKind::Thin => AffixFacts.new("thin", AffixForm::Prefix, AffixFits::Armor,
        AffixStat::Ac, -50, -100, bane: true),
      AffixKind::Misfortune => AffixFacts.new("of misfortune", AffixForm::Suffix,
        AffixFits::Armor, AffixStat::LuckyShift, 200, 400, bane: true),
    }

    # Whether an item of *kind* can carry affixes. A kind that stacks
    # cannot, and nor can a kind that is not sized.
    def self.carries?(kind : ItemKind) : Bool
      kind.sized? && !kind.stacks?
    end

    # *table* on the floor at *depth*. Nothing above floor 1.
    def self.on(table : Array(Int32), depth : Int32) : Int32
      return 0 if depth < 1

      table[Math.min(depth, table.size) - 1]
    end

    # The share of its weight an affix has at its minimum item level, one
    # level above it, and from two levels above it on, out of ten.
    RAMP = {4, 7, 10}

    # Each weaker affix and the stronger one that does the same thing.
    STRONGER = {
      AffixKind::Keen     => AffixKind::Razor,
      AffixKind::Piercing => AffixKind::Sundering,
      AffixKind::Eel      => AffixKind::Wind,
      AffixKind::Tempered => AffixKind::Adamant,
    }

    # *affix*'s weight on an item of *kind* at item level *level*.
    #
    # It ramps up by `RAMP` from its minimum item level. A weaker affix
    # drops to half its weight once its stronger one fits the item and is
    # at full weight.
    def self.weight(affix : AffixKind, kind : ItemKind, level : Int32) : Int32
      found = ramped affix, level
      stronger = STRONGER[affix]?
      return found unless stronger && stronger.facts.fits.fits?(kind)
      return found if ramped(stronger, level) < stronger.facts.weight

      found // 2
    end

    # *affix*'s weight at *level* by `RAMP` alone. Nothing below its
    # minimum item level.
    private def self.ramped(affix : AffixKind, level : Int32) : Int32
      facts = affix.facts
      above = level - facts.from
      return 0 if above < 0

      facts.weight * RAMP[Math.min(above, RAMP.size - 1)] // RAMP.last
    end

    # The affixes of *form* an item of *kind* at item level *level* may
    # roll, by weight. *bane* picks the banes in place of the bonuses.
    def self.pool(kind : ItemKind, level : Int32, form : AffixForm,
                  bane : Bool = false) : Array({AffixKind, Int32})
      AffixKind.values.compact_map do |affix|
        facts = affix.facts
        next unless facts.form == form && facts.bane == bane
        next unless facts.from <= level && facts.fits.fits?(kind)

        {affix, weight(affix, kind, level)}
      end
    end

    # The affixes of one item of *kind*, rolled on *rng*.
    #
    # *level* is the item's level and *depth* the floor it turns up on.
    # *shallower* counts both as that many floors shallower, which is how
    # what a monster carries rolls.
    #
    # The item rolls `MAGIC` once, with `BLESSED_MAGIC` more for a blessed
    # one. A magic item rolls a prefix or a suffix at even odds, then
    # `SECOND` for the other. A side with nothing to roll passes to the
    # other side. The result holds the prefix first.
    def self.roll(rng : Rng, kind : ItemKind, level : Int32, depth : Int32,
                  blessing : Blessing, shallower : Int32 = 0) : Array(Affix)
      found = [] of Affix
      return found unless carries? kind

      floor = depth - shallower
      gate = level - shallower
      chance = on MAGIC, floor
      return found if chance.zero?

      chance += BLESSED_MAGIC if blessing.blessed?
      return found unless rng.below(100) < chance

      first = rng.below(2).zero? ? AffixForm::Prefix : AffixForm::Suffix
      other = first.prefix? ? AffixForm::Suffix : AffixForm::Prefix
      taken = one rng, kind, gate, first, blessing
      if taken
        found << taken
        if rng.below(100) < on(SECOND, floor)
          one(rng, kind, gate, other, blessing).try { |second| found << second }
        end
      else
        one(rng, kind, gate, other, blessing).try { |second| found << second }
      end

      found.sort_by!(&.kind.facts.form)
    end

    # One affix of *form*, or `nil` when the pool for it is empty.
    #
    # A cursed item rolls a bane at `BANE` odds, and a bonus when no bane
    # fits. A blessed item rolls in the upper half of the range. A cursed
    # item's bonus and a bane roll across the whole range.
    private def self.one(rng : Rng, kind : ItemKind, level : Int32, form : AffixForm,
                         blessing : Blessing) : Affix?
      bane = blessing.cursed? && rng.below(100) < BANE
      choices = pool kind, level, form, bane
      choices = pool kind, level, form if bane && choices.empty?
      return if choices.empty?

      affix = Items.pick rng, choices
      roll = rng.below(Ratio::SCALE + 1)
      roll = Ratio::SCALE - (Ratio::SCALE - roll) // 2 if blessing.blessed?

      Affix.new affix, Ratio.new(roll)
    end
  end
end
