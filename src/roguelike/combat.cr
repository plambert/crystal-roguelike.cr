require "json"
require "../roguelike"

module Roguelike
  # What one swing did.
  #
  # A blow is the record of a roll. It changes nobody. `Game` reads one and
  # takes the hit points off. A spec reads one and asserts the maths.
  struct Blow
    include JSON::Serializable

    # The face the die came up.
    getter roll : Int32

    # What the attacker added to the face.
    getter bonus : Int32

    # The armor class the swing was against.
    getter against : Int32

    # Whether it landed.
    getter? hit : Bool

    # Hit points taken off. Zero on a miss.
    getter damage : Int32

    def initialize(@roll : Int32, @bonus : Int32, @against : Int32,
                   @hit : Bool, @damage : Int32)
    end

    # `#damage` in the unit hit points are kept in.
    def harm : Fixed
      Fixed.whole @damage
    end

    # The face and the bonus together.
    def total : Int32
      @roll + @bonus
    end

    # Whether the die came up on the face that always lands.
    def critical? : Bool
      @roll >= Combat::CRITICAL
    end

    # Whether it came up on the face that never lands.
    def fumble? : Bool
      @roll <= Combat::FUMBLE
    end

    def to_s(io : IO) : Nil
      io << "Blow(d" << Combat::SIDES << ' ' << @roll
      io << '+' << @bonus if @bonus > 0
      io << @bonus if @bonus < 0
      io << " vs " << @against << ' '
      io << (@hit ? "hit #{@damage}" : "miss")
      io << ')'
    end
  end

  # How a swing is decided.
  #
  # One twenty sided die, plus what the attacker adds, against the defender's
  # armor class. `TARGET` is the number a swing at an unarmored defender has
  # to reach. Armor class is added to it, so a better defended creature needs
  # a higher face.
  #
  # Two faces decide on their own. `CRITICAL` always lands and `FUMBLE` never
  # does. Without them a well armored creature is unhittable by a weak
  # attacker, and an unarmored one is unmissable by a strong one.
  #
  # Nothing here holds state. Every value the maths needs is an argument, so a
  # spec asserts a swing without building a game around it.
  module Combat
    # How many sides the die has.
    SIDES = 20

    # The number a swing at an unarmored defender has to reach.
    TARGET = 10

    # The face that always lands.
    CRITICAL = 20

    # The face that never lands.
    FUMBLE = 1

    # The least damage a landed swing does.
    LEAST = 1

    # What flanking adds to an attacker's increased accuracy.
    FLANKING = Ratio.new 2_500

    # The square across *target* from *attacker*.
    #
    # It is *attacker*'s square reflected through *target*'s, so a diagonal
    # neighbour's opposite is the other end of that diagonal.
    def self.opposite(attacker : {Int32, Int32},
                      target : {Int32, Int32}) : {Int32, Int32}
      {2 * target[0] - attacker[0], 2 * target[1] - attacker[1]}
    end

    # Whether an attacker at *attacker* flanks the target at *target*.
    #
    # It does when the square across the target holds another creature that
    # is fighting the same target. The block answers that for a square. The
    # rule is the same whoever the target is, so the character and a
    # monster are flanked alike.
    def self.flanks?(attacker : {Int32, Int32}, target : {Int32, Int32},
                     & : {Int32, Int32} -> Bool) : Bool
      yield opposite(attacker, target)
    end

    # Whether a face of *roll* plus *bonus* lands on armor class *against*.
    def self.lands?(roll : Int32, bonus : Int32, against : Int32) : Bool
      return true if roll >= CRITICAL
      return false if roll <= FUMBLE

      roll + bonus >= TARGET + against
    end

    # One swing, rolled on *rng*.
    #
    # The face is rolled first and the damage second. A miss rolls no damage,
    # so a miss and a hit draw a different count of values. Each swing is
    # given a generator of its own, so that difference shifts nothing after
    # it.
    def self.swing(rng : Rng, bonus : Int32, against : Int32,
                   damage : Dice) : Blow
      roll = rng.rand 1..SIDES
      return Blow.new roll, bonus, against, false, 0 unless lands? roll, bonus, against

      Blow.new roll, bonus, against, true, damage(rng, damage)
    end

    # What a blow that lands with *damage* takes off. Never less than
    # `LEAST`.
    #
    # A blow at a door rolls this alone. A door does not dodge.
    def self.damage(rng : Rng, damage : Dice) : Int32
      Math.max damage.roll(rng), LEAST
    end

    # What a shot of *ammunition* from *weapon* hits for.
    #
    # The ammunition's span, which already carries its own quality and its
    # condition, times the weapon's draw. Strength adds nothing. The bow
    # throws the arrow, not the arm.
    def self.shot(weapon : Item, ammunition : Item) : Span
      span = ammunition.span || Span.new(Fixed::ZERO, Fixed::ZERO)
      draw = weapon.draw
      Span.new span.low * draw, span.high * draw, span.spread
    end

    # The least accuracy the hit curve reads.
    LEAST_ACCURACY = Fixed.new 100

    # The least AC the hit curve reads.
    LEAST_AC = Fixed.new 10

    # The share of a blow that always gets through DR.
    SOAK_FLOOR = Ratio.new 2_000

    # Accuracy from a flat sum and an increased sum, `flat × (1 + increased)`.
    def self.accuracy(flat : Fixed, increased : Ratio) : Fixed
      flat.clamp_positive * Ratio.new(Math.max(Ratio::SCALE + increased.value, 0))
    end

    # The chance that *accuracy* hits *ac*, `A / (A + AC)`.
    #
    # Both are held to their floors, and the result to 1 to 9,999 basis
    # points, so a hit is never certain or impossible.
    def self.hit_chance(accuracy : Fixed, ac : Fixed) : Chance
      reach = Math.max(accuracy, LEAST_ACCURACY).value.to_i64
      guard = Math.max(ac, LEAST_AC).value.to_i64
      odds = FixedPoint.divide reach * Chance::SCALE, reach + guard

      Chance.new odds.clamp(1_i64, Chance::SCALE - 1_i64).to_i32
    end

    # Whether *chance* comes up on one draw from *rng*.
    def self.rolls?(rng : Rng, chance : Chance) : Bool
      rng.below(Chance::SCALE) < chance.value
    end

    # What a blow of *blow* takes off through *dr*, with *penetration*.
    #
    # Penetration leaves `R = DR × (1 - penetration)`. One even draw soaks
    # from `R / 2` to `3R / 2`. At least `SOAK_FLOOR` of the blow gets
    # through. The draw is taken even when `R` is zero.
    def self.soak(rng : Rng, blow : Fixed, dr : Fixed, penetration : Chance) : Fixed
      blow = blow.clamp_positive
      left = FixedPoint.divide dr.clamp_positive.value.to_i64 * penetration.complement.value,
        Chance::SCALE.to_i64
      steps = Span::STEPS.to_i64
      soaked = FixedPoint.divide left * (steps + Spread::Even.draw(rng) * 2), steps * 2

      through = Fixed.new (blow.value - soaked).to_i32
      Math.max through, blow * SOAK_FLOOR
    end

    # One attack of *offense* on *defense*, rolled on *rng*.
    #
    # The rolls run in order: to hit, dodge, then parry for a blow or deflect
    # for a missile. The first that fails the attack settles the outcome. A
    # failed attack then rolls lucky once, and a lucky hit goes on as a hit.
    # A hit rolls crit, then damage, then soak. A parry that stood rolls each
    # of the defender's parry effects.
    #
    # Every step that applies takes its draw, whatever its chance. An attack
    # that stops early draws fewer values.
    #
    # *attacker_dr* soaks riposte damage. A riposte does damage only when the
    # attacker is *adjacent*. Its stun reaches the attacker regardless.
    def self.resolve(rng : Rng, offense : Offense, defense : Defense, *,
                     attacker_dr : Fixed = Fixed::ZERO, adjacent : Bool = true) : Strike
      hit = hit_chance offense.accuracy, defense.ac
      guard = guard_chance offense.reach, defense
      lucky = Chance.clamped offense.lucky.value.to_i64 + defense.lucky_shift

      outcome = defend rng, hit, defense.dodge, guard, offense.reach
      lucky_hit = !outcome.hit? && rolls?(rng, lucky)

      unless outcome.hit? || lucky_hit
        ripostes = outcome.parried? ? riposte(rng, defense, attacker_dr, adjacent) : [] of Riposte
        return Strike.new outcome, false, false, hit, defense.dodge, guard, lucky,
          offense.crit, Fixed::ZERO, Fixed::ZERO, ripostes
      end

      crit = rolls? rng, offense.crit
      raw = offense.damage.roll rng
      raw *= Ratio.new(Math.max(offense.crit_multiplier.value, 0)) if crit
      damage = soak rng, raw, defense.dr, offense.penetration

      Strike.new outcome, lucky_hit, crit, hit, defense.dodge, guard, lucky,
        offense.crit, raw, damage, [] of Riposte
    end

    # The character's accuracy at level 1, before gear.
    BASE_ACCURACY = Fixed.whole 10

    # What each level after the first adds to the character's accuracy.
    LEVEL_ACCURACY = Fixed.whole 1

    # The character's AC at level 1, before armor.
    BASE_AC = Fixed.whole 6

    # What each level after the first adds to the character's AC.
    LEVEL_AC = Fixed.new 60

    # The percentage damage bonus each level after the first adds to the
    # character's melee attacks, shots and throws.
    LEVEL_DAMAGE = 300

    # Increased accuracy for each point of dexterity over `Attributes::AVERAGE`.
    # It is negative below.
    DEXTERITY_ACCURACY = 300

    # Dodge for each point of dexterity over `Attributes::AVERAGE`.
    DEXTERITY_DODGE = 100

    # The character's own crit chance.
    CHARACTER_CRIT = Chance.new 300

    # A kind's crit chance unless it says otherwise.
    MONSTER_CRIT = Chance.new 200

    # The crit multiplier before weapons.
    CRIT_MULTIPLIER = Ratio.new 15_000

    # The highest crit chance sources add up to.
    CRIT_CAP = Chance.new 7_500

    # Every attacker's lucky chance unless its kind says otherwise.
    LUCKY = Chance.new 100

    # The highest lucky chance sources add up to.
    LUCKY_CAP = Chance.new 2_500

    # What dexterity adds to increased accuracy.
    def self.dexterity_accuracy(dexterity : Int32) : Ratio
      Ratio.new DEXTERITY_ACCURACY * (dexterity - Attributes::AVERAGE)
    end

    # What dexterity adds to dodge. Nothing at or below average.
    def self.dexterity_dodge(dexterity : Int32) : Chance
      Chance.clamped DEXTERITY_DODGE * (dexterity - Attributes::AVERAGE)
    end

    # An attack from its sources.
    #
    # *flat* and *increased* make the accuracy. Crit and lucky sources add
    # up to their caps, and penetration sources stack.
    def self.offense(flat : Fixed, increased : Ratio, damage : Span, *,
                     crits : Enumerable(Chance), multiplier : Ratio,
                     lucky : Enumerable(Chance) = {LUCKY},
                     penetrations : Enumerable(Chance) = [] of Chance,
                     reach : Reach = Reach::Melee) : Offense
      Offense.new accuracy(flat, increased), damage,
        crit: Chance.sum(crits, CRIT_CAP), crit_multiplier: multiplier,
        lucky: Chance.sum(lucky, LUCKY_CAP), penetration: Chance.stack(penetrations),
        reach: reach
    end

    # A defense from a defender's own numbers and its *gear*.
    #
    # *gear* is what it wears and the weapon in its hand. AC and DR are the
    # sums of the defender's own and every piece's. Dodge, parry and deflect
    # stack each source, and each piece's lucky shift adds. Parry effects are the defender's own, then each piece's, in
    # the order *gear* holds them.
    def self.defense(gear : Enumerable(Item), size : Size, *, ac : Fixed,
                     dr : Fixed = Fixed::ZERO, dodges : Array(Chance) = [] of Chance,
                     parries : Array(Chance) = [] of Chance,
                     effects : Array(ParryEffect) = [] of ParryEffect,
                     deflects : Array(Chance) = [] of Chance) : Defense
      effects = effects.dup
      shift = 0
      gear.each do |item|
        ac += item.ac size
        dr += item.dr
        dodges += [item.dodge]
        parries += [item.parry]
        effects.concat item.parry_effects
        deflects += [item.deflect]
        shift += item.lucky_shift
      end

      Defense.new ac: ac, dr: dr, dodge: Chance.stack(dodges),
        parry: Chance.stack(parries), parry_effects: effects,
        deflect: Chance.stack(deflects), lucky_shift: shift
    end

    # The chance that *offense* lands on *defense*, lucky hits included.
    #
    # `q = hit × (1 − dodge) × (1 − guard)`, and a failure turns lucky, so
    # `land = q + lucky × (1 − q)`.
    def self.land_chance(offense : Offense, defense : Defense) : Chance
      hit = hit_chance(offense.accuracy, defense.ac).value.to_i64
      scale = Chance::SCALE.to_i64
      kept = FixedPoint.divide hit * defense.dodge.complement.value, scale
      kept = FixedPoint.divide kept * guard_chance(offense.reach, defense).complement.value, scale
      lucky = Chance.clamped(offense.lucky.value.to_i64 + defense.lucky_shift).value
      Chance.new (kept + FixedPoint.divide((scale - kept) * lucky, scale)).to_i32
    end

    # What one attack of *offense* takes off *defense*, on average.
    #
    # The chance to land times the mean blow, with crits and DR. DR is
    # worked out on the mean blow, so the figure is exact without DR and
    # close with it.
    def self.mean_damage(offense : Offense, defense : Defense) : Fixed
      blow = offense.damage.mean
      big = blow * Ratio.new(Math.max(offense.crit_multiplier.value, 0))
      left = FixedPoint.divide defense.dr.clamp_positive.value.to_i64 *
                               offense.penetration.complement.value, Chance::SCALE.to_i64
      crit = offense.crit.value.to_i64
      each = FixedPoint.divide through(blow, left) * (Chance::SCALE - crit) +
                               through(big, left) * crit, Chance::SCALE.to_i64

      land = land_chance(offense, defense).value.to_i64
      Fixed.new FixedPoint.divide(each * land, Chance::SCALE.to_i64).to_i32
    end

    # What *offense* does to *defense* in one turn of the world, when one
    # attack costs *cost* energy. This is what the game shows as "dps".
    def self.per_turn(offense : Offense, defense : Defense, cost : Int32) : Fixed
      each = mean_damage(offense, defense).value.to_i64
      Fixed.new FixedPoint.divide(each * Costs::TURN, cost.to_i64).to_i32
    end

    # The mean of what a blow of *blow* leaves after a soak rolled evenly
    # from `left / 2` to `3 × left / 2`, never below `SOAK_FLOOR` of the
    # blow. In hundredths.
    private def self.through(blow : Fixed, left : Int64) : Int64
      x = blow.clamp_positive.value.to_i64
      floor = FixedPoint.divide x * SOAK_FLOOR.value, Ratio::SCALE.to_i64
      return x if left.zero?

      low = FixedPoint.divide left, 2_i64
      high = FixedPoint.divide left * 3, 2_i64
      turn = x - floor
      return x - left if turn >= high
      return floor if turn <= low

      # The soak runs evenly over `low..high`. Below `turn` the blow loses
      # the soak, and above it the floor stands.
      lost = (x - low) * (x - low) - floor * floor
      FixedPoint.divide lost + floor * (high - turn) * 2, (high - low) * 2
    end

    # The defense a damage rate is worked out against on floor *depth* when
    # there is no creature to read one from.
    #
    # A made-up creature with the median AC, DR, dodge, parry and deflect of
    # the kinds whose depths include that floor. It wears nothing. A floor
    # no kind lives on reads every kind.
    def self.reference(depth : Int32) : Defense
      @@references[depth] ||= begin
        kinds = Kind.values.map(&.facts).select(&.depths.includes?(depth))
        kinds = Kind.values.map(&.facts) if kinds.empty?

        Defense.new ac: Fixed.new(median(kinds.map &.ac.value)),
          dr: Fixed.new(median(kinds.map &.dr.value)),
          dodge: Chance.new(median(kinds.map &.dodge.value)),
          parry: Chance.new(median(kinds.map &.parry.value)),
          deflect: Chance.new(median(kinds.map &.deflect.value))
      end
    end

    @@references = {} of Int32 => Defense

    # The middle of *values*, or the mean of the two middle ones, rounded
    # half up.
    private def self.median(values : Array(Int32)) : Int32
      sorted = values.sort
      half = sorted.size // 2
      return sorted[half] if sorted.size.odd?

      FixedPoint.divide(sorted[half - 1].to_i64 + sorted[half], 2_i64).to_i32
    end

    # The d20 bonuses that are left carried onto `Offense`, until the
    # character's own numbers move to the new scale.
    #
    # A bonus that used to add to the d20 adds `STEP` of increased accuracy
    # for each point. A damage bonus adds to both ends of a span. Dice
    # become a span with the same mean.
    module Bridge
      # What one point of a d20 bonus is worth as increased accuracy.
      # Flanking was 2 points and is 25%.
      STEP = 1_250

      # *points* of d20 bonus as increased accuracy.
      def self.increased(points : Int32) : Ratio
        Ratio.new STEP * points
      end

      # *span* with *points* of damage bonus added to both ends.
      #
      # A low end that would fall below zero is held at zero, and the high
      # end moves to keep the mean. A mean at or below zero is a span of
      # nothing.
      def self.shifted(span : Span, points : Int32) : Span
        flat = Fixed.whole points
        low = span.low + flat
        return Span.new(low, span.high + flat, span.spread) if low >= Fixed::ZERO

        mean = span.mean + flat
        return Span.new(Fixed::ZERO, Fixed::ZERO, span.spread) if mean <= Fixed::ZERO

        Span.new Fixed::ZERO, mean * 2, span.spread
      end

      # A span with the mean of *dice*, `LEAST` included.
      #
      # Dice whose lowest total is at least `LEAST` keep their range. One die
      # is `Even` and more than one is `Centered`. Dice that can roll below
      # `LEAST` keep their highest total and move the low end to match the
      # mean.
      def self.span(dice : Dice) : Span
        spread = dice.count > 1 ? Spread::Centered : Spread::Even
        return Span.whole(dice.minimum, dice.maximum, spread) if dice.minimum >= LEAST
        return Span.whole(LEAST, LEAST, spread) if dice.maximum <= LEAST

        mean = mean(dice).value
        high = Fixed.whole(dice.maximum).value
        low = 2 * mean - high
        return Span.new(Fixed::ZERO, Fixed.new(2 * mean), spread) if low < 0

        Span.new Fixed.new(low), Fixed.new(high), spread
      end

      # The mean of *dice*, with `LEAST` for any total below it.
      def self.mean(dice : Dice) : Fixed
        totals = {0 => 1_i64}
        dice.count.times do
          rolled = Hash(Int32, Int64).new 0_i64
          totals.each do |total, ways|
            (1..dice.sides).each { |face| rolled[total + face] += ways }
          end
          totals = rolled
        end

        ways = totals.values.sum
        sum = totals.sum { |total, count| Math.max(total + dice.bonus, LEAST).to_i64 * count }
        Fixed.new FixedPoint.divide(sum * Fixed::SCALE, ways).to_i32
      end
    end

    # The parry chance for a blow, the deflect chance for a missile, and
    # none for a bolt.
    private def self.guard_chance(reach : Reach, defense : Defense) : Chance
      case reach
      in .melee?   then defense.parry
      in .missile? then defense.deflect
      in .bolt?    then Chance::NEVER
      end
    end

    # Steps 1 to 3 of the roll order, stopping at the first failure.
    private def self.defend(rng : Rng, hit : Chance, dodge : Chance,
                            guard : Chance, reach : Reach) : Strike::Outcome
      return Strike::Outcome::Missed unless rolls? rng, hit
      return Strike::Outcome::Dodged if rolls? rng, dodge
      return Strike::Outcome::Hit if reach.bolt?
      return Strike::Outcome::Hit unless rolls? rng, guard

      reach.melee? ? Strike::Outcome::Parried : Strike::Outcome::Deflected
    end

    # The defender's parry effects that fire, each rolled in turn.
    private def self.riposte(rng : Rng, defense : Defense, attacker_dr : Fixed,
                             adjacent : Bool) : Array(Riposte)
      fired = [] of Riposte
      defense.parry_effects.each do |effect|
        next unless rolls? rng, effect.chance

        damage = Fixed::ZERO
        if adjacent && (span = effect.damage)
          damage = soak rng, span.roll(rng), attacker_dr, Chance::NEVER
        end
        fired << Riposte.new effect, damage
      end

      fired
    end
  end
end
