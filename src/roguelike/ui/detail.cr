require "../../crystal-roguelike"

module Roguelike::Ui
  # Everything the character knows about one thing, written out.
  #
  # The sidebar writes a row in sixteen columns. This is the other half of
  # that bargain: point at a row and read the whole thing, with no
  # abbreviation and nothing left out.
  #
  # It says only what the character has found out. An unidentified potion is
  # named by its color and nothing is said about what drinking it would do.
  # A creature the character makes out only as a shape is a shape here too:
  # its species, its hit points and what it is doing all wait for light on it.
  module Detail
    # What armor that adds nothing to a blow says about it.
    UNHURRIED = "does not slow your attacks"

    # What is written about a thing too far off to make out more of.
    TOO_FAR = "too far off to make out more"

    # What to write about the item in *slot*, or `nil` for an empty slot.
    #
    # The first line is the slot, written out, so a person who pointed at
    # `qvr` is told it is the quiver.
    def self.about(game : Game, slot : Slot) : Array(String)?
      item = game.player.in_slot slot
      return unless item

      about game, item, slot: slot
    end

    # What to write about *item*.
    #
    # *regard* says how well the character has made it out. Short of
    # `Regard::Everything` this writes the kind and no more: a spear across
    # the room is a spear, and the notch in its blade and the curse on it
    # wait until somebody stands over it.
    def self.about(game : Game, item : Item,
                   regard : Regard = Regard::Everything,
                   slot : Slot? = nil) : Array(String)
      # The blessing is on a line of its own below, beside the mark a list
      # puts against the item. The blessing word in the name would be the
      # same thing twice.
      name = game.name item, regard: regard, blessing: false, numbers: false
      return [name, TOO_FAR] unless regard.everything?

      lines = [name]
      kind = item.kind

      lines << marked(Palette.slot(slot), slot.note) if slot
      lines << blessing(item) unless item.food? || item.remains? || item.reagent? || item.refuse?
      lines << marked(Palette.burning, Palette::LIT_WORD) if item.lit?
      lines.concat facts(game, item)
      lines.concat affix_lines(item)
      lines << "weight #{item.weight}"
      lines << "cursed: it will not leave a slot" if item.blessing_known? && item.cursed?
      lines << UNMEASURED unless item.identified?

      unless game.lore.known? kind
        lines << "nobody has found out what this is"
      end

      lines
    end

    # A line for each obvious affix on the unidentified *item*, saying in
    # words what it does. An identified item names its affixes beside its
    # stats.
    private def self.affix_lines(item : Item) : Array(String)
      return [] of String if item.identified?

      item.shown_affixes.map { |affix| obvious(affix) }
    end

    # What is written about a weapon or a piece of armor that is not
    # identified.
    UNMEASURED = "you have not worked out how good this one is"

    # What to write about *creature*, as far as the character has made it out.
    #
    # `Regard::Shape` is a creature standing against light behind it. Its size
    # is what reaches the character, so its size and that it is moving are all
    # this says. Its species, its hit points and what it is doing all wait for
    # light on it.
    #
    # `nil` for a creature the character cannot see at all.
    def self.about(game : Game, creature : Monster, regard : Regard) : Array(String)?
      return unless regard.made_out?
      return [creature.kind.size.label, ExaminePane::MOVING] unless regard.everything?

      lines = [
        creature.label,
        creature.description,
        "hit points #{creature.hit_points.ceil}/#{creature.max_hit_points.ceil}",
        game.floor.doing(creature),
      ]
      ExaminePane.gear(creature, game.lore).try { |armed| lines << armed }
      lines.concat ExaminePane.measure(game, creature)
    end

    # What to write about *fitting*.
    def self.about(fitting : Fixture) : Array(String)
      [fitting.label, fitting.description]
    end

    # What to write about *terrain*.
    def self.about(terrain : Terrain) : Array(String)
      [terrain.label, terrain.description]
    end

    # The blessing of *item*, as the mark a list puts against it and the word
    # for that mark.
    #
    # The list has only the mark. The word is here. The column is then
    # readable without a key elsewhere.
    #
    # An item whose blessing is not worked out has no mark. The line is the
    # word alone.
    private def self.blessing(item : Item) : String
      word = Palette.blessing_word item
      mark = Palette.blessing item
      return word unless mark

      marked mark, word
    end

    # *look* and *word*, the mark first.
    private def self.marked(look : Look, word : String) : String
      "#{look.glyph} #{word}"
    end

    # What the box says of something nobody eats.
    NOTHING_EATS = "nothing eats this"

    # What the box says of a part kept for alchemy.
    KEPT = "worth keeping for alchemy"

    # The lines about what the item does, which depend on what it is.
    private def self.facts(game : Game, item : Item) : Array(String)
      case item.kind.item_class
      when .melee?, .thrown?   then hitting game, item
      when .ranged_weapon?     then shooting item
      when .ammunition?        then shot item
      when .armor?             then worn item
      when .light?             then burning item
      when .wand?              then charged item
      when .food?, .delicacy?  then eaten item
      when .remains?, .refuse? then [NOTHING_EATS]
      when .reagent?           then [NOTHING_EATS, KEPT]
      else                          [] of String
      end
    end

    # What a food is like to eat: how filling, what it does, and how fresh.
    private def self.eaten(item : Item) : Array(String)
      return [NOTHING_EATS] unless item.edible?

      lines = [filling(item.nourishment), item.category.label]
      Food.buff(item.kind).try { |status| lines << buffing(status) }
      lines << freshness(item)
      lines << corpse_use(item) if item.corpse?
      lines
    end

    # What can be done with the corpse *item*.
    private def self.corpse_use(item : Item) : String
      if item.butchery.beast? && item.freshness.fresh?
        return "cut it into meat, or eat it here when starving"
      end

      "eat it here when starving"
    end

    # How filling *points* of satiety are, in words.
    private def self.filling(points : Int32) : String
      case points
      when 1200.. then "a full meal"
      when 600..  then "a meal"
      when 300..  then "a light meal"
      else             "a snack"
      end
    end

    # What eating a fresh one of a family with the buff *status* does.
    private def self.buffing(status : Event::Status) : String
      case status
      when .well_fed?    then "fresh, it quickens you for a while"
      when .refreshed?   then "fresh, it slows your thirst for a while"
      when .steady_aim?  then "fresh, it steadies your aim for a while"
      when .steady_hand? then "fresh, it steadies your hand for a while"
      when .mending?     then "fresh, it closes your wounds faster for a long while"
      when .mighty?      then "fresh, it makes your blows hit harder for a long while"
      when .night_eyes?  then "fresh, it lets you see nearby in the dark for a long while"
      when .quickened?   then "fresh, it makes you much quicker for a long while"
      else                    "fresh, it does you good"
      end
    end

    # How fresh *item* is, and what that means for eating it.
    private def self.freshness(item : Item) : String
      return "it keeps" unless item.food_facts.spoils?

      case item.freshness
      in .fresh?  then "fresh"
      in .stale?  then "stale: it feeds half as much"
      in .rotten? then "rotten: eating it will make you sick"
      in .putrid? then "putrid: nothing eats it"
      end
    end

    # What a weapon swung by hand or thrown does.
    #
    # An identified one has a line for each stat it has, and an affix names
    # itself on the line of the stat it changes. A melee weapon then says
    # what it does in a turn, and what the character would do with it in a
    # turn. An unidentified one says how fast it swings and no more.
    private def self.hitting(game : Game, item : Item) : Array(String)
      melee = item.kind.item_class.melee?
      shown = item.shown
      found = [] of String
      found.concat striking(shown, melee) if item.identified?
      found << pace(melee ? "swing" : "throw", shown)
      found << "thrown #{item.kind.reach} squares" if item.kind.reach > 0
      found << "#{shown.per_turn} dps" if melee && item.identified?
      found << rate(game, item) if melee && game.player.rate_known?(item)
      found
    end

    # The stat lines of the identified weapon *item*: to-hit, damage, crit,
    # what it does to DR, parry and lucky. A line at zero is left out, and
    # *melee* leaves the to-hit line in.
    private def self.striking(item : Item, melee : Bool) : Array(String)
      kind = item.kind
      found = [] of String
      if melee
        found << "to hit #{signed item.to_hit}#{from item, AffixStat::ToHit, kind.facts.to_hit.zero?}"
      end
      item.span.try { |span| found << "damage #{span}#{from item, AffixStat::Damage}" }
      found.concat edges(item)
    end

    # The lines a weapon of any sort may have past its to-hit and damage:
    # crit, crit multiplier, what it ignores of DR, parry and its effects,
    # and lucky.
    private def self.edges(item : Item) : Array(String)
      kind = item.kind
      found = [] of String
      unless item.crit.zero?
        found << "crit +#{item.crit}#{from item, AffixStat::Crit, kind.crit.zero?}"
      end
      unless item.crit_multiplier.zero?
        found << "crit multiplier #{signed Fixed.new(item.crit_multiplier.value // 100)}" \
                 "#{from item, AffixStat::CritMultiplier, kind.crit_multiplier.zero?}"
      end
      unless item.penetration.zero?
        found << "ignores #{item.penetration} of DR" \
                 "#{from item, AffixStat::Penetration, kind.penetration.zero?}"
      end
      unless item.parry.zero?
        found << "parry #{item.parry}#{from item, AffixStat::Parry, kind.parry.zero?}"
      end
      found.concat stunning(item)
      unless item.lucky.zero?
        found << "lucky +#{item.lucky}#{lucky_sources item}"
      end
      found
    end

    # A line for each parry effect of *item* that stuns, as in "a parry has
    # a 10% chance to stun". One from an affix names it.
    private def self.stunning(item : Item) : Array(String)
      found = item.kind.parry_effects.select(&.stun.positive?).map do |effect|
        "a parry has a #{whole effect.chance} chance to stun"
      end
      item.affixes.each do |affix|
        stun = affix.kind.facts.stun
        found << "a parry has a #{whole stun} chance to stun (#{affix.kind.name})" unless stun.zero?
      end
      found
    end

    # Where the lucky chance of *item* comes from, as in " (blessed +3.0%,
    # of fortune +2.4%)", or the one source alone, as in " (blessed)". The
    # blessing counts only once it is known, which `Item#shown` sees to.
    private def self.lucky_sources(item : Item) : String
      sources = [] of {String, String}
      blessed = item.blessed_line.lucky
      sources << {"blessed", "+#{blessed}"} unless blessed.zero?
      item.affixes.each do |affix|
        sources << {affix.kind.name, amount(item, affix)} if affix.kind.facts.stat.lucky?
      end
      return "" if sources.empty?
      return " (#{sources.first[0]})" if sources.size == 1

      " (#{sources.join(", ") { |name, value| "#{name} #{value}" }})"
    end

    # The affixes of *item* that change *stat*, as in " (keen +3.2%)". An
    # affix that is the only source of the stat, which *alone* says, is
    # named without its number. Empty when no affix changes *stat*.
    private def self.from(item : Item, stat : AffixStat, alone : Bool = false) : String
      found = item.affixes.select(&.kind.facts.stat.==(stat))
      return "" if found.empty?
      return " (#{found.first.kind.name})" if alone && found.size == 1

      " (#{found.join(", ") { |affix| "#{affix.kind.name} #{amount item, affix}" }})"
    end

    # The number one affix adds to its stat on *item*, as in "+3.2%".
    private def self.amount(item : Item, affix : Affix) : String
      value = affix.value item.level
      case affix.kind.facts.stat
      when .to_hit?, .ac?, .dr? then signed Fixed.new(value)
      when .crit_multiplier?    then signed Fixed.new(value // 100)
      else                           Ratio.new(value).percent
      end
    end

    # *chance* as a percentage, without a decimal when it is whole, as in
    # "10%".
    private def self.whole(chance : Chance) : String
      Ratio.new(chance.value).percent.lchop('+')
    end

    # What the character does in one turn holding *item*, as "3.21 dps
    # against the orc". The rate is "about" while the gear of the creature
    # fought is not all identified.
    def self.rate(game : Game, item : Item? = game.player.wielded) : String
      against, whom, exact = target game
      "#{exact ? "" : "about "}#{dps game.player.per_turn(against, item.try(&.shown(game.depth)))} dps against #{whom}"
    end

    # A damage rate written the way the game writes it, to two places.
    def self.dps(rate : Fixed) : String
      value = rate.clamp_positive.value
      "#{value // Fixed::SCALE}.#{(value % Fixed::SCALE).to_s.rjust(2, '0')}"
    end

    # What a rate against `Combat.reference` is said to be against.
    TYPICAL = "a typical foe here"

    # The defense a damage rate is worked out against, what to call it, and
    # whether the rate is exact.
    #
    # The creature being fought, while the bar for it shows. Otherwise
    # `Combat.reference` for the floor. A piece of the creature's gear that
    # is not identified counts as an average one for the floor, and the rate
    # is then not exact.
    def self.target(game : Game) : {Defense, String, Bool}
      creature = game.fought
      return {Combat.reference(game.depth), TYPICAL, true} unless creature

      {creature.defense(game.depth), Naming.creature(creature, game.fought_regard),
       creature.gear_known?}
    end

    # How long one use of *item* takes, as a word and as a number. An affix
    # that changes the swing of a melee weapon names itself beside the
    # number, as in "swing normal (102, swift -15%)".
    private def self.pace(verb : String, item : Item) : String
      cost = item.swing
      changed = item.kind.item_class.melee? ? from(item, AffixStat::Swing).lchop(" (").rchop(')') : ""
      "#{verb} #{Costs.pace_word cost} (#{cost}#{changed.empty? ? "" : ", #{changed}"})"
    end

    # What a ranged weapon does, and what it takes.
    private def self.shooting(item : Item) : Array(String)
      shown = item.shown
      found = [] of String
      if item.identified?
        found << "to hit #{signed shown.to_hit}#{from shown, AffixStat::ToHit, item.kind.facts.to_hit.zero?}"
        found << "draw #{shown.draw}"
        found.concat edges(shown)
      end
      found << "shoots #{item.kind.reach} squares" << pace("shot", item)
      ammunition = item.kind.ammunition
      found << "takes #{ammunition.plural}" if ammunition
      found
    end

    # What ammunition does, and what fires it.
    private def self.shot(item : Item) : Array(String)
      found = ["damage #{item.span}"]
      weapon = item.kind.ranged_weapon
      found << "shot from a #{weapon.label}" if weapon
      found
    end

    # What a piece of armor does, where it goes, and what it does to the
    # pace.
    #
    # An identified piece gives its rating, a line for each affix, and what
    # a parry with it does. An unidentified piece leaves those out, and its
    # cost to a blow is its kind's.
    private def self.worn(item : Item) : Array(String)
      kind = item.kind
      where = kind.slot
      shown = item.shown
      found = [] of String
      if item.identified?
        found << rating(shown)
        found.concat shown.affixes.map { |affix| affixed(shown, affix) }
        found.concat stunning(shown)
      end
      found << "worn on the #{where.to_s.downcase}" if where
      return found << "does not change your pace" unless where.try(&.body?) || where.try(&.shield?)

      found << (where.try(&.body?) ? walking(kind.bulk) : "does not slow a step")
      blow = Costs.blow_drag [shown]
      found << (blow > 0 ? "attacks #{Costs.share blow} slower (+#{percent blow}%)" : UNHURRIED)
      found
    end

    # What a piece of armor does against an attack on the character, as in
    # "AC 2.4, dodge 5.0%". A line at zero is left out, AC aside. A shield of
    # the wrong size shows what it loses, as in "AC 2.0 - 1.0 (wrong size)".
    private def self.rating(item : Item) : String
      lost = item.misfit Player::SIZE
      whole = item.ac
      found = [lost.zero? || whole.zero? ? "AC #{whole}" : "AC #{whole} - #{lost} (wrong size)"]
      found << "DR #{item.dr}" unless item.dr.zero?
      found << "dodge #{item.dodge}" unless item.dodge.zero?
      found << "parry #{item.parry}" unless item.parry.zero?
      found << "deflect #{item.deflect}" unless item.deflect.zero?
      found.join ", "
    end

    # What one affix does on *item*, with the affix named after it, as in
    # "crit +3.2% (keen)".
    def self.affixed(item : Item, affix : Affix) : String
      value = affix.value item.level
      facts = affix.kind.facts
      said = case facts.stat
             in .to_hit?          then "to hit #{signed Fixed.new(value)}"
             in .crit?            then "crit #{Ratio.new(value).percent}"
             in .damage?          then "damage #{Ratio.new(value).percent}"
             in .swing?           then paced(item, value)
             in .penetration?     then "ignores #{Chance.clamped value} of DR"
             in .crit_multiplier? then "crit multiplier #{signed Fixed.new(value // 100)}"
             in .lucky?           then "lucky #{Ratio.new(value).percent}"
             in .parry?           then parried(facts, value)
             in .ac?              then "AC #{signed Fixed.new(value)}"
             in .dr?              then "DR #{signed Fixed.new(value)}"
             in .dodge?           then "dodge #{Ratio.new(value).percent}"
             in .deflect?         then "deflect #{Ratio.new(value).percent}"
             in .lucky_shift?     then "attackers get lucky #{Ratio.new(value).percent}"
             in .spikes?          then spiked(item)
             end
      "#{said} (#{affix.kind.name})"
    end

    # What an obvious affix does, in words, with the affix named after it,
    # as in "it hits harder than most (heavy)". Its numbers wait for the
    # item to be identified.
    def self.obvious(affix : Affix) : String
      facts = affix.kind.facts
      lower = facts.low < 0 || facts.high < 0
      said = case facts.stat
             in .spikes?                    then "its spikes hurt an attacker it parries"
             in .swing?                     then lower ? "it quickens your attacks" : "it slows your attacks"
             in .damage?                    then lower ? "it hits softer than most" : "it hits harder than most"
             in .dr?                        then "it turns blows better than most"
             in .ac?                        then lower ? "it guards worse than most" : "it guards better than most"
             in .to_hit?                    then lower ? "it is hard to aim" : "it is easy to aim"
             in .crit?, .crit_multiplier?   then "it strikes deep now and then"
             in .penetration?               then "it bites through armor"
             in .lucky?                     then "it brings luck"
             in .lucky_shift?               then "it brings bad luck"
             in .parry?, .dodge?, .deflect? then "it helps you turn attacks aside"
             end
      "#{said} (#{affix.kind.name})"
    end

    # What a change of *value* to the cost of a blow does on *item*.
    private def self.paced(item : Item, value : Int32) : String
      word = value < 0 ? "quicker" : "slower"
      return "attacks #{Ratio.new(value.abs).percent.lchop('+')} #{word}" unless item.kind.item_class.melee?

      "swing #{Ratio.new(value.abs).percent.lchop('+')} #{word}"
    end

    # What a parry affix of *value* adds, and its stun when it has one.
    private def self.parried(facts : AffixFacts, value : Int32) : String
      found = "parry #{Ratio.new(value).percent}"
      return found if facts.stun.zero?

      "#{found}, and a parry has a #{facts.stun} chance to stun"
    end

    # What the spikes on *item* do to an attacker it parries.
    private def self.spiked(item : Item) : String
      spikes = item.parry_effects.find(&.damage).try(&.damage)
      spikes ? "a parry cuts the attacker for #{spikes}" : "its spikes hurt an attacker it parries"
    end

    # *value* with its sign, as in "+1.5".
    private def self.signed(value : Fixed) : String
      value < Fixed::ZERO ? value.to_s : "+#{value}"
    end

    # What body armor of class *bulk* does to a step, against a normal turn.
    private def self.walking(bulk : Bulk) : String
      change = bulk.step - Costs::TURN
      return "#{bulk.label}: steps at a normal pace" if change.zero?

      word, sign = change > 0 ? {"slower", '+'} : {"quicker", '-'}
      "#{bulk.label}: steps #{Costs.share change.abs} #{word} (#{sign}#{percent change.abs}%)"
    end

    # *cost*, in energy, as a share of a turn out of a hundred.
    private def self.percent(cost : Int32) : Int32
      cost * 100 // Costs::TURN
    end

    # How far something burning throws light, and whether it is alight.
    private def self.burning(item : Item) : Array(String)
      ["lights #{item.kind.light} squares", item.lit? ? "alight" : "not lit"]
    end

    # How many uses a wand has left.
    private def self.charged(item : Item) : Array(String)
      left = item.charges
      return [] of String unless left

      ["charges #{left}/#{item.kind.charges}"]
    end
  end
end
