require "json"
require "../roguelike"

module Roguelike
  # One thing a character can pick up.
  #
  # A kind and its variants. The kind says what it is. The level, the
  # quality, the affixes, the condition and the charges say which one of
  # them this is.
  #
  # An item does not know what it is called. `Lore#name` names it, because the
  # name depends on what the character has found out.
  class Item
    include JSON::Serializable

    # What this pile is called in a log or by a bot, for as long as it is
    # this pile.
    #
    # Zero means it has no id yet. `Game#enroll` walks the run and gives an
    # id to whatever has none. Everything the generator made is numbered
    # that way. A save written before ids existed is numbered the same way.
    #
    # The field has a default, so such a save loads rather than being
    # refused.
    getter id : Int32 = 0

    # What sort of thing this is.
    getter kind : ItemKind

    # How deep it is from, which sizes its lines. Always 1 for a kind that
    # stacks or that `ItemKind#sized?` leaves out.
    getter level : Int32 = 1

    # Where in its range this one fell, from -10,000 to +10,000. A kind
    # that stacks takes one of `STEPS`. Zero for a kind that is not sized.
    getter quality : Ratio = Ratio::ZERO

    # Its named bonuses and banes, the prefix first. `nil` for an item with
    # none, so a save holds the field only for a magic item.
    @affixes : Array(Affix)? = nil

    # How well made it is, or how badly worn.
    getter condition : Condition

    # Whether a god has touched it, and which way.
    getter blessing : Blessing

    # Whether the character knows the blessing.
    #
    # This is per item rather than per kind. Two identical swords may be
    # blessed and cursed, so learning one says nothing about the other.
    getter? blessing_known : Bool

    # How many there are. Always one for a kind that does not stack.
    getter count : Int32

    # Uses left on a wand. `nil` for anything that is not one.
    getter charges : Int32?

    # Whether this item is alight. Always false for anything that does not
    # burn.
    getter? lit : Bool

    # How much attention this item has had.
    #
    # `Handling` says what a turn is worth and how much is enough to tell a
    # blessing from a curse. It has a default, so an item written before this
    # field existed loads and starts from nothing.
    getter handling : Int32 = 0

    # Who a piece of armor is cut for. `nil` is `Size::Medium`.
    #
    # Armor fits a wearer of its own size and no other, except a shield,
    # which `#misfit` charges for. Anything that is not armor holds `nil`. A save holds the field only when it is not medium,
    # so an item written before sizes existed loads as medium.
    @size : Size? = nil

    # Whether the character put this pile down.
    #
    # The default rules of automatic pickup leave such a pile alone, so an
    # explore does not walk back for what was just set down. Picking it up by
    # hand clears it. A save holds the field only when it is set.
    @dropped : Bool? = nil

    # How many turns old a food that spoils is. `nil` for anything else. A
    # stack shares one age, so food of two ages never stacks.
    @age : Int32? = nil

    # How much of one food has been eaten, in points of satiety. `nil` for
    # one nobody has bitten.
    @eaten : Int32? = nil

    # What a corpse was. `nil` for anything that is not a corpse.
    @creature : Kind? = nil

    # How many turns a putrid mass has lain on the floor it is on. `nil`
    # for anything else, and for a mass written by a save before this field,
    # which starts from nothing. Comparisons and stacking leave it out.
    @lain : Int32? = nil
    protected setter lain : Int32?

    # Set while the character does not know its rolled stats. A save holds
    # the field only when it is set. Only a kind that `Affixes.carries?`
    # is ever unidentified.
    @unidentified : Bool? = nil

    # How many uses the character has witnessed. `nil` for none.
    @uses : Int32? = nil

    # How many uses identify it. `nil` for an item that is identified.
    @uses_to_know : Int32? = nil

    def initialize(@kind : ItemKind,
                   @condition : Condition = Condition::Plain,
                   count : Int32 = 1,
                   charges : Int32? = nil,
                   @blessing : Blessing = Blessing::Uncursed,
                   @blessing_known : Bool = false,
                   lit : Bool = false,
                   @handling : Int32 = 0,
                   size : Size = Size::Medium,
                   age : Int32 = 0,
                   creature : Kind? = nil,
                   level : Int32 = 1,
                   quality : Ratio = Ratio::ZERO,
                   affixes : Array(Affix) = NO_AFFIXES,
                   uses_to_know : Int32? = nil,
                   uses : Int32 = 0)
      @lit = @kind.light? && lit
      @age = age if Food.facts?(@kind).try &.spoils?
      @creature = creature if @kind.corpse?
      @size = size if @kind.item_class.armor? && !size.medium?
      @count = @kind.stacks? ? Math.max(count, 1) : 1
      @charges = charges || (@kind.charges > 0 ? @kind.charges : nil)
      @condition = @kind.sized? ? @condition : Condition::Plain
      @level = @kind.sized? && !@kind.stacks? ? Math.max(level, 1) : 1
      @quality = Item.quality_for @kind, quality
      @affixes = Item.kept @kind, affixes
      unmeasured uses_to_know, uses
      unbless
    end

    # Clears the blessing of an item read from a save, for a save written
    # while an item type that cannot be blessed could be.
    def after_initialize : Nil
      unbless
    end

    # Makes an item that `ItemKind#blessable?` leaves out uncursed, with the
    # blessing known.
    private def unbless : Nil
      return if @kind.blessable?

      @blessing = Blessing::Uncursed
      @blessing_known = true
    end

    # Marks it unidentified, with *uses* of *uses_to_know* witnessed. A
    # `nil` *uses_to_know*, and a kind that `Affixes.carries?` leaves out,
    # leave it identified.
    private def unmeasured(uses_to_know : Int32?, uses : Int32) : Nil
      return unless uses_to_know && Affixes.carries?(@kind)

      @unidentified = true
      @uses_to_know = uses_to_know
      @uses = uses if uses > 0
    end

    # The fewest and the most uses that identify an item.
    USES_TO_KNOW = 3..10

    # Whether the character knows its rolled stats and its hidden affixes.
    #
    # An item of a kind that stacks, or that has no rolled stats, is always
    # identified.
    def identified? : Bool
      @unidentified != true
    end

    # How many uses the character has witnessed.
    def uses : Int32
      @uses || 0
    end

    # How many uses identify it. Zero for an item that is identified.
    def uses_to_know : Int32
      @uses_to_know || 0
    end

    # Marks it identified. Answers whether that was news.
    def identify : Bool
      return false if identified?

      @unidentified = nil
      @uses = nil
      @uses_to_know = nil
      true
    end

    # Counts one witnessed use. Answers whether that use identified it.
    def use : Bool
      return false if identified?

      count = uses + 1
      @uses = count
      count >= uses_to_know ? identify : false
    end

    # The affixes the character can see: every one once it is identified,
    # and only the obvious ones before.
    def shown_affixes : Array(Affix)
      return affixes if identified?

      affixes.select &.kind.obvious?
    end

    # What the character can tell of this item.
    #
    # Itself, once it is identified. Otherwise an average one of its kind
    # at *level*, of quality 0 and with no affixes. Its condition, its size
    # and a blessing the character knows carry over. Every stat of the
    # average one is a stat the character may be shown.
    def seeming(level : Int32 = 1) : Item
      return self if identified?

      found = Item.new @kind, @condition, @count, @charges,
        @blessing_known ? @blessing : Blessing::Uncursed, @blessing_known, @lit,
        @handling, size, age, @creature, level
      found.enroll @id
      found
    end

    # What the character can be shown of this item's stats.
    #
    # `#seeming` at *level* while it is unidentified. Once it is identified,
    # itself, except that a blessing the character does not know adds no
    # line. The blessed line is in play, but showing it would tell the
    # blessing.
    def shown(level : Int32 = 1) : Item
      return seeming(level) unless identified?
      return self if @blessing_known || !blessed?

      found = copy
      found.hide_blessing
      found
    end

    # Makes the blessing plain, for a copy that shows only what is known.
    protected def hide_blessing : Nil
      @blessing = Blessing::Uncursed
    end

    # *affixes* as an item of *kind* holds them. `nil` when there are none
    # or the kind carries none.
    def self.kept(kind : ItemKind, affixes : Array(Affix)) : Array(Affix)?
      affixes.dup if Affixes.carries?(kind) && !affixes.empty?
    end

    # What an item with no affixes holds.
    NO_AFFIXES = [] of Affix

    # Its named bonuses and banes, the prefix first.
    def affixes : Array(Affix)
      @affixes || NO_AFFIXES
    end

    # Whether it carries any affix.
    def magic? : Bool
      !affixes.empty?
    end

    # Its prefix, or `nil`.
    def prefix : Affix?
      affixes.find &.kind.facts.form.prefix?
    end

    # Its suffix, or `nil`.
    def suffix : Affix?
      affixes.find &.kind.facts.form.suffix?
    end

    # What its affixes add to *stat*, sized by its level, in the stat's
    # unit.
    def affixed(stat : AffixStat) : Int32
      affixes.sum(0) { |affix| affix.kind.facts.stat == stat ? affix.value(@level) : 0 }
    end

    # *quality* as an item of *kind* holds it. A kind that stacks takes the
    # nearest of `STEPS`, and a kind that is not sized takes zero.
    def self.quality_for(kind : ItemKind, quality : Ratio) : Ratio
      return Ratio::ZERO unless kind.sized?

      value = quality.value.clamp(-Ratio::SCALE, Ratio::SCALE)
      return Ratio.new(value) unless kind.stacks?

      Ratio.new STEPS.min_by { |step| (step - value).abs }
    end

    # Whether a curse holds this item.
    #
    # A curse holds what is in a slot and nothing else. This says only that
    # the item is cursed. `Game` is what knows whether it is in one, and the
    # two together decide whether it can be let go of.
    def sticks? : Bool
      @blessing.sticks?
    end

    # Adds *gain* to how much attention this item has had.
    def handle(gain : Int32) : Nil
      @handling += gain
    end

    # Gives this item the id *id*. Answers whether it took one.
    #
    # An item takes an id once. A pile that already has one keeps it, so
    # walking the run twice numbers nothing twice. An *id* of zero means
    # there is no id to give.
    def enroll(id : Int32) : Bool
      return false unless @id.zero?
      return false if id.zero?

      @id = id
      true
    end

    # Whether the character put this pile down.
    def dropped? : Bool
      @dropped == true
    end

    # Marks this pile as put down by the character.
    def set_down : Nil
      @dropped = true
    end

    # Clears the mark `#set_down` makes.
    def take_up : Nil
      @dropped = nil
    end

    # How far this item throws light. Zero while it is not alight.
    def light : Int32
      @lit ? @kind.light : 0
    end

    # Whether this item can be set alight.
    def burns? : Bool
      @kind.light?
    end

    # Sets this item alight. Answers whether that was a change.
    #
    # A stack is one flame. Lighting two candles held as one entry lights the
    # entry, because a person carrying two candles lights the one in their
    # hand.
    def kindle : Bool
      return false unless burns?
      return false if @lit

      @lit = true
      true
    end

    # Puts this item out. Answers whether that was a change.
    def douse : Bool
      return false unless @lit

      @lit = false
      true
    end

    # Whether a god has blessed it.
    def blessed? : Bool
      @blessing.blessed?
    end

    # Whether a god has cursed it.
    def cursed? : Bool
      @blessing.cursed?
    end

    # Takes a curse off. Answers whether that was a change.
    #
    # The blessing is left known. A character who watched a curse lift knows
    # the item is no longer cursed.
    def uncurse : Bool
      return false unless @blessing.cursed?

      @blessing = Blessing::Uncursed
      @blessing_known = true
      true
    end

    # Marks this item damaged. Answers whether that was a change.
    #
    # The constructor refuses a condition on a kind that cannot carry one, so
    # `Items.make` never rolls one onto a wand. This is the only way one gets
    # there. A cursed wand that cracks in the hand goes dormant.
    def crack : Bool
      return false if @condition.damaged?

      @condition = Condition::Damaged
      true
    end

    # Takes the damage out. Answers whether that was a change.
    #
    # A damaged thing is made plain rather than better than it was. A scroll
    # of repair undoes wear; it does not make a smith out of the reader.
    def repair : Bool
      return false unless @condition.damaged?

      @condition = Condition::Plain
      true
    end

    # Whether the damage in this item is damage a repair could take out.
    #
    # A wand is left out. The only way a wand is damaged at all is a cursed
    # one cracking in the hand, and that crack is the way out of the curse.
    # Mending it would hand the character back to it.
    def mendable? : Bool
      @kind.sized?
    end

    # Blesses this item. Answers whether that was a change.
    #
    # The blessing is left known. A character who watched a god touch a thing
    # knows it has been touched. An item type that `ItemKind#blessable?`
    # leaves out does not change.
    def bless : Bool
      return false if @blessing.blessed? || !@kind.blessable?

      @blessing = Blessing::Blessed
      @blessing_known = true
      true
    end

    # Records that the character has found out the blessing. Answers whether
    # that was news.
    def reveal_blessing : Bool
      return false if @blessing_known

      @blessing_known = true
      true
    end

    # How large a magic bonus is at each item level, as a `Ratio`. A level
    # deeper than the last entry reads the last entry.
    PAR = [10_000, 11_500, 13_000, 14_500, 16_000, 18_000, 20_000, 22_000, 24_000, 26_000]

    # How much of the rise in `PAR` a base line follows.
    BASE_SHARE = 1_000

    # How much of the rise in `PAR` a damage range and a launcher's draw
    # follow.
    DAMAGE_SHARE = 10_000

    # How far quality moves a line at either end of its range.
    QUALITY_SWING = 2_000

    # The qualities a kind that stacks takes, worst first.
    STEPS = {-10_000, -5_000, 0, 5_000, 10_000}

    # The word for each of `STEPS`. Zero has none.
    STEP_WORDS = {"crude", "rough", nil, "fine", "superb"}

    # `PAR` at *level*.
    def self.par(level : Int32) : Int32
      PAR[(level - 1).clamp(0, PAR.size - 1)]
    end

    # The word for this item's quality step. `nil` for a kind that does not
    # stack, and for the middle step.
    def quality_word : String?
      return unless @kind.stacks? && @kind.sized?

      STEP_WORDS[STEPS.index(@quality.value) || 2]
    end

    # *line* sized by level, quality and condition.
    #
    # `line × (1 + (PAR − 1) × share) × (1 + QUALITY_SWING × quality) ×
    # condition`, rounded once. *share* is `BASE_SHARE` unless named.
    def scaled(line : Fixed, share : Int32 = BASE_SHARE) : Fixed
      scale = Ratio::SCALE.to_i64
      growth = scale + FixedPoint.divide((Item.par(@level) - scale) * share, scale)
      made = scale + FixedPoint.divide_signed(@quality.value.to_i64 * QUALITY_SWING, scale)
      worth = line.clamp_positive.value.to_i64 * growth * made * @condition.factor.value

      Fixed.new FixedPoint.divide(worth, scale * scale * scale).to_i32
    end

    # :ditto:
    def scaled(line : Ratio) : Ratio
      Ratio.new scaled(Fixed.new(line.value)).value
    end

    # What this item adds to an attack's accuracy.
    def to_hit : Fixed
      scaled(@kind.facts.to_hit) + Fixed.new(affixed AffixStat::ToHit)
    end

    # What one blow, shot or throw of this hits for. `nil` for anything that
    # is not a melee weapon, ammunition or a thrown thing.
    def span : Span?
      found = @kind.facts.span
      return unless found

      change = Ratio.new Math.max(Ratio::SCALE + affixed(AffixStat::Damage), 0)
      Span.new scaled(found.low, DAMAGE_SHARE) * change, scaled(found.high, DAMAGE_SHARE) * change,
        found.spread
    end

    # What one blow with this costs, in energy, when it is swung. Its
    # affixes change its kind's swing.
    def swing : Int32
      return @kind.swing unless @kind.item_class.melee?

      change = Ratio::SCALE + affixed(AffixStat::Swing)
      Math.max FixedPoint.divide(@kind.swing.to_i64 * Math.max(change, 0), Ratio::SCALE).to_i32, 1
    end

    # What it adds to the crit chance of an attack made with it.
    def crit : Chance
      Chance.clamped @kind.crit.value + affixed(AffixStat::Crit)
    end

    # What it adds to the crit multiplier of an attack made with it.
    def crit_multiplier : Ratio
      @kind.crit_multiplier + Ratio.new(affixed AffixStat::CritMultiplier)
    end

    # The share of a target's DR an attack made with it ignores. Its kind's
    # and its affixes' stack.
    def penetration : Chance
      stacked AffixStat::Penetration, @kind.penetration
    end

    # What a ranged weapon multiplies its ammunition's span by. Zero for
    # anything else.
    def draw : Ratio
      Ratio.new scaled(Fixed.new(@kind.facts.draw.value), DAMAGE_SHARE).value
    end

    # The kind's old dice. A blow at a door rolls them.
    def damage : Dice
      @kind.damage
    end

    # What a blessing adds to this item. Nothing for one that is not
    # blessed.
    def blessed_line : BlessedLine
      blessed? ? @kind.facts.blessed : NO_BLESSING
    end

    # What an item that is not blessed adds.
    NO_BLESSING = BlessedLine.new

    # The lucky chance an attack made with this gains.
    def lucky : Chance
      Chance.clamped blessed_line.lucky.value + affixed(AffixStat::Lucky)
    end

    # What this adds to the lucky chance of an attack on its wearer, in
    # basis points.
    def lucky_shift : Int32
      blessed_line.lucky_shift + affixed(AffixStat::LuckyShift)
    end

    # What it adds to its wearer's dodge.
    def dodge : Chance
      stacked AffixStat::Dodge, @kind.dodge, blessed_line.dodge
    end

    # What it adds to its holder's parry against a blow.
    def parry : Chance
      stacked AffixStat::Parry, @kind.parry, blessed_line.parry
    end

    # What it adds to its wearer's deflect against a missile.
    def deflect : Chance
      stacked AffixStat::Deflect, @kind.deflect, blessed_line.deflect
    end

    # Stacks *own* with each affix that changes *stat*, the way
    # `Chance.stack` stacks sources across items.
    private def stacked(stat : AffixStat, *own : Chance) : Chance
      sources = own.to_a
      affixes.each do |affix|
        sources << Chance.clamped(affix.value(@level)) if affix.kind.facts.stat == stat
      end
      Chance.stack sources
    end

    # What it does to an attacker whose blow it parried.
    #
    # Its kind's effects come first, then each affix's. Spikes are sized by
    # level like any other `Fixed` bonus.
    def parry_effects : Array(ParryEffect)
      return @kind.parry_effects unless magic?

      found = @kind.parry_effects.dup
      affixes.each do |affix|
        facts = affix.kind.facts
        unless facts.stun.zero?
          found << ParryEffect.new(facts.stun, stun: Affixes::STUN, source: @kind.label)
        end
        facts.spikes.try do |spikes|
          par = Ratio.new Item.par(@level)
          found << ParryEffect.new(Chance::ALWAYS,
            damage: Span.new(spikes.low * par, spikes.high * par, spikes.spread),
            source: "#{affix.kind.name} #{@kind.label}")
        end
      end
      found
    end

    # What it soaks off a blow. A blessing's DR is sized like the kind's.
    def dr : Fixed
      return Fixed::ZERO unless @kind.item_class.armor?

      scaled(@kind.facts.dr + blessed_line.dr) + Fixed.new(affixed AffixStat::Dr)
    end

    # What wearing this adds to one melee blow, in energy.
    #
    # A shield adds `Costs::SHIELD_BLOW`. Body armor adds what its class
    # does, or what a blessing sets in its place.
    def blow_drag : Int32
      where = @kind.slot
      return Costs::SHIELD_BLOW if where.try &.shield?
      return 0 unless where.try &.body?

      found = blessed_line.blow || @kind.bulk.blow
      found + FixedPoint.divide(Costs::TURN.to_i64 * Math.max(affixed(AffixStat::Swing), 0),
        Ratio::SCALE).to_i32
    end

    # What this item does to whatever it hits in one turn of the world.
    #
    # The mean of `#span`, over the swing in turns. A spear that hits harder
    # than a dagger and takes longer to swing can do less in a turn than
    # the dagger does. Zero for anything with no span.
    #
    # Somebody choosing which weapon to fight with wants this one. Somebody
    # choosing which to throw wants the span, because a throw is one blow.
    def per_turn : Fixed
      found = span
      return Fixed::ZERO unless found

      Fixed.new FixedPoint.divide(found.mean.value.to_i64 * Costs::TURN, swing.to_i64).to_i32
    end

    # What a shield of the wrong size takes off its own AC.
    MISFIT = Fixed.whole 1

    # This item's AC on a wearer of size *wearer*. Zero for anything that is
    # not armor.
    #
    # `nil` is a wearer it fits, so a shield of the wrong size pays nothing.
    def ac(wearer : Size? = nil) : Fixed
      return Fixed::ZERO unless @kind.item_class.armor?

      Math.max scaled(@kind.ac) + Fixed.new(affixed AffixStat::Ac) - misfit(wearer), Fixed::ZERO
    end

    # What a wearer of size *wearer* loses for wearing this at the wrong
    # size. Only a shield goes on at another size, and it costs `MISFIT`.
    def misfit(wearer : Size?) : Fixed
      return Fixed::ZERO unless wearer && @kind.slot.try(&.shield?)

      size == wearer ? Fixed::ZERO : MISFIT
    end

    # Who a piece of armor is cut for, or how big a corpse is. Medium for
    # anything else.
    def size : Size
      return body if corpse?

      @size || Size::Medium
    end

    # Cuts this for a wearer of *wearer*'s size. Anything that is not armor
    # stays as it is.
    def cut_for(wearer : Size) : Nil
      return unless @kind.item_class.armor?

      @size = wearer.medium? ? nil : wearer
    end

    # Whether a wearer of size *wearer* can put this on.
    #
    # Armor fits one size. A shield is held rather than worn, so it goes on
    # at any size for the cost `#misfit` says. Everything else fits anybody.
    def fits?(wearer : Size) : Bool
      !@kind.item_class.armor? || size == wearer || @kind.slot.try(&.shield?) || false
    end

    # How much the whole stack weighs.
    def weight : Int32
      unit_weight * @count
    end

    # How much one of the stack weighs.
    def unit_weight : Int32
      return Food::CORPSE_WEIGHT[size] if @kind.corpse?

      @kind.facts.weight
    end

    # ----------------------------------------------------------------- food

    # Whether this is food, or what is left of a creature. A part of a beast
    # that is eaten counts.
    def food? : Bool
      found = @kind.item_class
      found.food? || found.delicacy?
    end

    # Whether this is what is left of a creature that goes in the pack.
    def remains? : Bool
      @kind.item_class.remains?
    end

    # Whether this is a part of a beast kept for alchemy.
    def reagent? : Bool
      @kind.item_class.reagent?
    end

    # Whether this is refuse: a putrid mass.
    def refuse? : Bool
      @kind.item_class.refuse?
    end

    # Whether this food has reached its end and turns into a putrid mass.
    #
    # Food that spoils ends when it turns putrid, and a corpse when it turns
    # rotten.
    def putrid? : Bool
      return false unless food?
      return freshness.rotten? if corpse?

      freshness.putrid?
    end

    # Whether this is a corpse.
    def corpse? : Bool
      @kind.corpse?
    end

    # What a corpse was. `nil` for anything else.
    def creature : Kind?
      @creature
    end

    # Whether this corpse is cut into meat. `Butchery::None` for anything
    # that is not a corpse.
    def butchery : Butchery
      @creature.try(&.butchery) || Butchery::None
    end

    # The food facts of this kind. Only food has them.
    def food_facts : FoodFacts
      Food.facts @kind
    end

    # Which family this food belongs to.
    def category : FoodCategory
      food_facts.category
    end

    # How many turns old this food is. Zero for food that never spoils.
    def age : Int32
      @age || 0
    end

    # How fresh this food is.
    def freshness : Freshness
      return Freshness::Fresh unless food?

      food_facts.freshness age
    end

    # Ages this food one turn. Answers whether its freshness changed.
    def ripen : Bool
      held = @age
      return false unless held

      before = freshness
      @age = held + 1
      freshness != before
    end

    # A copy of this food as it was a turn ago, before the last `#ripen`.
    #
    # The line that says food has turned names it as it was before it
    # turned.
    def unripened : Item
      found = copy
      found.age_back
      found
    end

    # Takes one turn off this food's age.
    protected def age_back : Nil
      held = @age
      @age = held - 1 if held && held > 0
    end

    # Starts the time a putrid mass lies on the floor afresh. Anything else
    # is left alone.
    def lay : Nil
      @lain = 0 if @kind.putrid_mass?
    end

    # Counts one more turn of a putrid mass lying on the floor. Answers
    # whether it has lain there long enough to vanish.
    def fade : Bool
      return false unless @kind.putrid_mass?

      lain = (@lain || 0) + 1
      @lain = lain
      lain >= Food::PUTRID_FADES
    end

    # Whether anything eats this.
    def edible? : Bool
      food? && !category.refuse?
    end

    # How much one whole one feeds, fresh.
    def full_satiety : Int32
      return Food::CORPSE_SATIETY[size] if corpse?

      food_facts.satiety
    end

    # How much of one has been eaten, in points of satiety.
    def eaten : Int32
      @eaten || 0
    end

    # Whether somebody has bitten one of these.
    def bitten? : Bool
      eaten > 0
    end

    # How much is left of one, fresh.
    def satiety : Int32
      Math.max full_satiety - eaten, 0
    end

    # How much the first one feeds now, as fresh as it is.
    def nourishment : Int32
      satiety * freshness.worth // 100
    end

    # Marks *points* of satiety as eaten, at full freshness.
    protected def eat_raw(points : Int32) : Nil
      total = eaten + points
      @eaten = total > 0 ? total : nil
    end

    # Takes *points* of what `#nourishment` offers off one of these. Answers
    # whether anything is left of it.
    def bite(points : Int32) : Bool
      worth = freshness.worth
      eat_raw (points * 100 + worth - 1) // worth
      satiety > 0
    end

    # Whether the food parts of this and *other* match: the same age, the
    # same bites, the same creature. A corpse matches nothing.
    private def same_meal?(other : Item) : Bool
      return false if corpse? || other.corpse?

      meal_matches? other
    end

    # Whether this and *other* have the same age, bites and creature.
    protected def meal_matches?(other : Item) : Bool
      age == other.age && eaten == other.eaten && @creature == other.creature
    end

    # How big the creature a corpse was is. Medium for anything else.
    private def body : Size
      @creature.try(&.size) || Size::Medium
    end

    # Whether this item and *other* are one and the same thing.
    #
    # Everything but the count has to match, the hidden blessing included. A
    # fine arrow does not stack with a plain one, because a person firing
    # them would want to know which is which.
    #
    # `Inventory` holds these inside a letter. Which letter they go under is
    # `#looks_like?`, which compares less.
    #
    # `handling` is left out. It is what the character has noticed about the
    # item rather than a property of the item, and two stacks that merge take
    # the larger through `#merge`.
    def stacks_with?(other : Item) : Bool
      return false unless same_meal? other

      @kind.stacks? && @kind == other.kind &&
        same_make?(other) && @condition == other.condition &&
        @blessing == other.blessing && @blessing_known == other.blessing_known? &&
        @lit == other.lit? && size == other.size
    end

    # What the character can know about this item, as one value.
    #
    # The count and the id are left out, because a stack that grows is the
    # same stack. `Inventory#signature` adds these up.
    def known : Tuple(ItemKind, Int32, Ratio, Array(Affix), Condition, Blessing, Bool, Bool, Size, Bool)
      {@kind, @level, @quality, affixes, @condition, @blessing, @blessing_known, @lit, size,
       identified?}
    end

    # Whether this and *other* have the same level, quality and affixes.
    protected def same_make?(other : Item) : Bool
      @level == other.level && @quality == other.quality && affixes == other.affixes
    end

    # Whether *other* would sit under the same letter as this.
    #
    # Everything the character can see has to match. The blessing counts only
    # once they know it, so two arrows that differ in a hidden curse share a
    # letter until one of them is noticed. Two letters would say something
    # differs without saying what.
    #
    # A kind that does not stack keeps a letter to itself. `Equipment` names
    # a slot's contents by letter, and two swords under one letter would
    # leave no way to say which is wielded.
    #
    # With *any_condition*, a damaged one matches a sound one. The quiver
    # takes its own arrows back off the floor whatever the flight did to
    # them.
    def looks_like?(other : Item, *, any_condition : Bool = false) : Bool
      return false unless same_meal? other

      @kind.stacks? && @kind == other.kind && same_make?(other) &&
        (any_condition || @condition == other.condition) &&
        @lit == other.lit? && size == other.size &&
        @blessing_known == other.blessing_known? &&
        (!@blessing_known || @blessing == other.blessing)
    end

    # Whether *other* could be the same thing as this, as far as the
    # character can tell.
    #
    # Kind, level, quality, condition, light and size have to match. A blessing
    # nobody knows could be any of them, so it matches whatever the other
    # one is. Two known blessings have to be the same.
    #
    # A known curse on either side matches nothing. Nobody wants more of a
    # cursed thing, and a cursed stack says nothing about what else is
    # cursed. A kind that does not stack matches nothing either.
    def might_be?(other : Item) : Bool
      return false unless same_meal? other
      return false unless @kind.stacks? && @kind == other.kind
      return false if known_cursed? || other.known_cursed?

      same_make?(other) && @condition == other.condition &&
        @lit == other.lit? && size == other.size &&
        (!@blessing_known || !other.blessing_known? || @blessing == other.blessing)
    end

    # Whether the character knows this is cursed.
    def known_cursed? : Bool
      @blessing_known && cursed?
    end

    # This item and *other* held as one, with the larger handling of the two.
    # It is marked as put down when either of them is.
    #
    # The caller has already decided they stack.
    #
    # The id is this item's. Two piles put together are one pile, and it is
    # this one. *other*'s id names nothing after this, and it is not given
    # out again.
    def merge(other : Item) : Item
      found = with_count @count + other.count
      found.handle Math.max(@handling, other.handling) - @handling
      found.set_down if other.dropped?
      found
    end

    # *items* with each one that the block answers true for put into the
    # first earlier one it stacks with. The earlier one keeps its id.
    def self.restacked(items : Array(Item), & : Item -> Bool) : Array(Item)
      found = [] of Item
      items.each do |item|
        index = (yield item) ? found.index(&.stacks_with?(item)) : nil
        if index
          found[index] = found[index].merge item
        else
          found << item
        end
      end
      found
    end

    # A copy of this item with *count* of them, under the id *id*.
    #
    # The id carries over by default. A change in how many are in a pile does
    # not make it a different pile. Ten arrows with one taken away are still
    # the same arrows. `#carried` counts a letter as one stack, which is a
    # way of looking at a pile rather than a new pile.
    #
    # The mark `#set_down` makes carries over too.
    #
    # A caller that splits a pile in two passes an *id* from `Game#next_id`
    # for the part that leaves. `Inventory::Stack#take` is the one place that
    # happens.
    def with_count(count : Int32, id : Int32 = @id) : Item
      found = Item.new @kind, @condition, count, @charges,
        @blessing, @blessing_known, @lit, @handling, size, age, @creature, @level, @quality,
        affixes, @uses_to_know, uses
      found.eat_raw @eaten || 0
      found.enroll id
      found.set_down if dropped?
      found.lain = @lain
      found
    end

    # A separate item with the same state.
    #
    # A `Memory` holds one of these. An item goes on burning down and being
    # identified after somebody looks away, and what they remember does not.
    #
    # The id carries over. What is remembered of a pile and the pile itself
    # have the same id.
    def copy : Item
      with_count @count
    end

    # A copy as somebody sees it from too far off to read, who made out
    # *before* closely.
    #
    # What shows at a distance comes from this item: its kind, how many,
    # whether it is lit, how far it is eaten. What only a close look shows
    # comes from *before*: the level, the quality, the condition, the
    # charges, the blessing and what the character knows of its stats. An
    # item that is now of another kind keeps none of *before*, since none of
    # it applies.
    def seen_from_afar(before : Item) : Item
      found = copy
      found.hide_behind before if before.kind == @kind
      found
    end

    # Takes what only a close look shows from *before*.
    protected def hide_behind(before : Item) : Nil
      @level = before.level
      @quality = before.quality
      @affixes = before.affixes.empty? ? nil : before.affixes.dup
      @condition = before.condition
      @charges = before.charges
      @blessing = before.blessing
      @blessing_known = before.blessing_known?
      @unidentified = before.identified? ? nil : true
      @uses = before.uses.zero? ? nil : before.uses
      @uses_to_know = before.identified? ? nil : before.uses_to_know
    end

    # A copy with *amount* added to the count.
    def add(amount : Int32) : Item
      with_count @count + amount
    end

    # Uses one charge. Answers whether there was one to use.
    def spend : Bool
      left = @charges
      return false unless left && left > 0

      @charges = left - 1
      true
    end

    # Whether a wand has nothing left.
    def spent? : Bool
      left = @charges
      left ? left <= 0 : false
    end

    # Whether this item and *other* are the same in every way a character
    # could care about.
    #
    # The id is left out, here and in `#hash`. An id is which pile this is
    # rather than what it is. A spec asks whether the character carries twelve
    # arrows. That question is about the arrows and not about which pile they
    # are in.
    def ==(other : Item) : Bool
      alike?(other) && age == other.age
    end

    # Whether this item and *other* are the same in every way `#==` compares
    # but age.
    #
    # Food ages every turn, whether anybody looks at it or not. A memory of
    # an item compares with the item by this, so a loaf a few turns older is
    # still the loaf the character looked at closely.
    def alike?(other : Item) : Bool
      @kind == other.kind && same_make?(other) &&
        @condition == other.condition && @count == other.count &&
        @charges == other.charges && @blessing == other.blessing &&
        @blessing_known == other.blessing_known? && @lit == other.lit? &&
        size == other.size && eaten == other.eaten && @creature == other.creature &&
        identified? == other.identified?
    end

    # :ditto:, where either may be no item. Two absent items are alike.
    def self.alike?(one : Item?, other : Item?) : Bool
      return one.nil? && other.nil? unless one && other

      one.alike? other
    end

    def hash(hasher)
      {@kind, @level, @quality, affixes, @condition, @count, @charges,
       @blessing, @blessing_known, @lit, size, age, eaten, @creature, identified?}.hash hasher
    end

    def to_s(io : IO) : Nil
      io << "Item(" << @kind
      io << " x" << @count if @count > 1
      io << ' ' << @blessing if !@blessing.uncursed?
      io << ' ' << @condition if !@condition.plain?
      io << " L" << @level if @level > 1
      io << " q" << @quality.value unless @quality.value.zero?
      affixes.each { |affix| io << ' ' << affix.kind << ':' << affix.roll.value }
      io << " unknown " << uses << '/' << uses_to_know unless identified?
      io << " lit" if @lit
      io << ' ' << size unless size.medium?
      io << " age " << age if @age
      io << " eaten " << eaten if @eaten
      io << ' ' << @creature if @creature
      io << ')'
    end
  end
end
