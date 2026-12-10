require "json"
require "../roguelike"

module Roguelike
  # The character the person plays.
  #
  # The word "level" means two things in a roguelike. `#floor` is which level
  # of the world the character stands on. `#level` is how far the character
  # has advanced. They are named apart here so that neither reading has to be
  # guessed.
  #
  # The floor is held by its id rather than by a reference to the `Floor`.
  # Levels persist and a save file stores them. A save file that stored the
  # floor twice would hold one copy in the world and one under the player. The
  # two copies would then need to stay in step.
  class Player
    include JSON::Serializable

    # How big the character is. Armor cut for any other size does not fit.
    SIZE = Size::Medium

    # The species every character is. No creature of it spawns yet.
    HUMAN = "human"

    # What the person called this character.
    #
    # Empty for a character nobody has named, which is what a spec builds and
    # what a run holds until the title screen has been answered. The save file
    # is named after a slug of this, and the file's header holds it as typed.
    property name : String = ""

    # Which level of the world the character stands on.
    property floor : String

    # The column the character stands in.
    getter x : Int32

    # The row the character stands in.
    getter y : Int32

    # What the character is made of.
    property attributes : Attributes

    # How far the character has advanced. It starts at one.
    getter level : Int32

    # Experience points. `Advancement` turns them into a level.
    getter experience : Int32

    # Hit points left. The character dies at zero.
    getter hit_points : Fixed

    # How many turns the character cannot see for.
    #
    # It has a default, so a save written before this field existed loads
    # with the character able to see.
    getter blinded : Int32 = 0

    # How fast the character is, and how much of the next action is paid for.
    #
    # It has a default, so a save written before this field existed loads a
    # character at normal speed with an action in hand.
    getter pace : Pace = Pace.new

    # What the character carries.
    getter inventory : Inventory

    # What the character has readied, by slot. The letters are the
    # inventory's own.
    getter equipment : Equipment

    # What the character carries to eat, apart from the pack.
    #
    # It has a default, so a save written before the bag existed loads with
    # an empty one.
    getter food_bag : FoodBag = FoodBag.new

    # The buffs and the debuffs from what the character ate. The default
    # lets an older save load with none.
    getter buffs : Array(Buff) = [] of Buff

    # Gold pieces. Counted rather than carried, so they take no letter.
    getter gold : Int32

    # What the quiver held when its last piece left. `nil` while the quiver
    # holds something, and when nothing is remembered.
    #
    # It has a default, so a save written before this field existed loads
    # with an empty quiver that remembers nothing.
    property quiver_memory : Equipment::Remembered? = nil

    # The better stacks the quiver held before it switched to a lesser one
    # by itself. Picking one of them up again puts it back in the quiver.
    # Readying or emptying the quiver by hand forgets them all.
    #
    # A save leaves it out while it is empty, and a save without it loads
    # with none.
    @[JSON::Field(ignore_serialize: @quiver_earlier.empty?)]
    property quiver_earlier : Array(Equipment::Remembered) = [] of Equipment::Remembered

    # What the character remembers of each floor they have walked on, by
    # floor id.
    #
    # Floors persist, so a character coming back to one remembers the shape of
    # it. A monster band will hold the same type.
    @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::Knowledge)))]
    getter memory : Hash(String, Knowledge)

    # Hunger, thirst and the waterskin.
    #
    # It has a default, so a save written before this field existed loads
    # with the character fed, quenched and the skin full.
    getter sustenance : Sustenance = Sustenance.new

    # The five scores as hunger and thirst leave them. Every roll reads
    # these. Maximum hit points and the character pane read `#attributes`.
    def worn_attributes : Attributes
      @sustenance.wear @attributes
    end

    # Maximum hit points lost for good, from eating humanoid corpses.
    #
    # `nil` stands for none, so a save that has lost nothing writes no field
    # and an older save loads the same.
    @wasted : Int32? = nil

    # What species the character is, as `Species#label` names one.
    #
    # Every character is human, so the save leaves it out. A spec sets it
    # to make a creature's corpse one of the character's own kind.
    @[JSON::Field(ignore: true)]
    property species : String = HUMAN

    # Whether the character has eaten one of their own species. It never
    # goes back.
    #
    # `nil` stands for false, so a save that never ate one writes no field
    # and an older save loads the same.
    @cannibal : Bool? = nil

    # What the character has earned, oldest first.
    #
    # `nil` stands for none, so a save that has earned nothing writes no
    # field and an older save loads the same.
    @achievements : Array(Achievement)? = nil

    def initialize(@floor : String, @x : Int32, @y : Int32,
                   @attributes : Attributes = Attributes.new,
                   @level : Int32 = 1,
                   @experience : Int32 = 0,
                   hit_points : Fixed? = nil,
                   @inventory : Inventory = Inventory.new,
                   @gold : Int32 = 0,
                   @equipment : Equipment = Equipment.new,
                   @memory : Hash(String, Knowledge) = {} of String => Knowledge,
                   @name : String = "")
      @hit_points = hit_points || Advancement.max_hit_points(@level, @attributes.constitution)
    end

    # What the character remembers of the floor they are on.
    #
    # A floor they have not walked on yet gets an empty one, put in the table
    # so that what they learn on it is kept. That is a change to the run, and
    # `#memory` is written to the save, so only code that is about to write
    # to the map calls this. Code that reads the map calls `#knowledge?`.
    def knowledge : Knowledge
      @memory[@floor] ||= Knowledge.new @floor
    end

    # What the character remembers of the floor they are on. `nil` for a
    # floor they have never looked at.
    #
    # Nothing is put in the table. Reading the map leaves the run as it was,
    # so two runs on one seed and one list of actions have the same
    # fingerprint whether or not anything read the map.
    def knowledge? : Knowledge?
      @memory[@floor]?
    end

    # What the character remembers of the floor *id*. `nil` for one they have
    # never been on.
    def knowledge?(id : String) : Knowledge?
      @memory[id]?
    end

    # What a character with nothing in their hands hits for.
    UNARMED = Dice.new 1, 2

    # What is in *slot*. `nil` for an empty slot.
    def in_slot(slot : Slot) : Item?
      letter = @equipment[slot]
      return unless letter

      @inventory[letter]
    end

    # What the character swings. `nil` for bare hands.
    def wielded : Item?
      in_slot Slot::Melee
    end

    # What the character shoots with. `nil` for nothing readied.
    def ranged_weapon : Item?
      in_slot Slot::Ranged
    end

    # What the character shoots. `nil` for an empty quiver.
    def quivered : Item?
      in_slot Slot::Quiver
    end

    # Every piece of armor being worn, by slot.
    def worn : Array({Slot, Item})
      found = [] of {Slot, Item}

      @equipment.worn.each do |slot, letter|
        item = @inventory[letter]
        found << {slot, item} if item
      end

      found
    end

    # The class of the body armor being worn. `None` for none.
    def bulk : Bulk
      Costs.body worn.map(&.[1])
    end

    # What one step costs, in energy, in the body armor being worn.
    def stride : Int32
      bulk.step
    end

    # What one melee blow with *held* costs, in energy: its swing and what
    # the armor adds. *held* is the wielded weapon unless another is named.
    def swing(held : Item? = wielded) : Int32
      Costs.swing(held) + Costs.blow_drag(worn.map &.[1])
    end

    # What the character does in melee in one turn of the world against
    # *against*, holding *held*. See `Combat.per_turn`.
    def per_turn(against : Defense, held : Item? = wielded) : Fixed
      Combat.per_turn offense(held), against, swing(held)
    end

    # Whether what is under *letter* is readied in any slot.
    def readied?(letter : Char) : Bool
      @equipment.readied? letter
    end

    # The AC of every piece worn, rounded, plus the dexterity modifier, and
    # never below zero.
    #
    # The events file and the observation carry this in place of the old
    # armor class. Combat reads `#defense`.
    #
    # A *seeming* level counts each unidentified piece as `Item#seeming`
    # gives it at that level, which is what the character can be shown.
    def armor_class(seeming : Int32? = nil) : Int32
      total = worn.sum(Fixed::ZERO) { |_slot, item| (seeming ? item.seeming(seeming) : item).ac SIZE }

      Math.max total.rounded + worn_attributes.modifier(Attributes::Which::Dexterity), 0
    end

    # Whether every piece worn is identified.
    def armor_known? : Bool
      worn.all? { |_slot, item| item.identified? }
    end

    # Whether the character knows every stat their melee rate in a turn
    # reads, holding *held*.
    #
    # The weapon has to be identified. A piece of armor that is not counts
    # only when an obvious affix on it changes the cost of a blow.
    def rate_known?(held : Item? = wielded) : Bool
      return false if held && Player.swung?(held) && !held.identified?

      worn.all? do |_slot, item|
        item.identified? || item.shown_affixes.none?(&.kind.facts.stat.swing?)
      end
    end

    # What the character adds to a swing, in d20 points.
    #
    # The dexterity modifier, plus the wielded weapon's to-hit rounded. Bare
    # hands add the modifier and nothing else. The events file and the
    # observation carry this. Combat reads `#offense`.
    #
    # *held* is the wielded weapon unless another is named.
    #
    # A *seeming* level counts an unidentified weapon as `Item#seeming`
    # gives it at that level.
    def to_hit(held : Item? = wielded, seeming : Int32? = nil) : Int32
      bonus = worn_attributes.modifier(Attributes::Which::Dexterity) - @sustenance.to_hit_penalty +
              fed_melee
      return bonus unless held && Player.swung?(held)

      bonus + (seeming ? held.seeming(seeming) : held).to_hit.rounded
    end

    # Whether what is in the hand is swung for its own span.
    #
    # A thing with no span of its own hits like a fist. A cursed wand puts
    # itself in the hand, and swinging a wand is swinging a stick.
    def self.swung?(item : Item) : Bool
      !item.kind.facts.span.nil?
    end

    # What the character's dice would be in melee, for a blow at a door and
    # for the events file.
    #
    # The wielded weapon's dice, or `UNARMED` for bare hands, plus the
    # strength modifier and what a bear's heart adds.
    #
    # *held* is the wielded weapon unless another is named.
    def damage(held : Item? = wielded) : Dice
      dice = held && Player.swung?(held) ? held.damage : UNARMED

      dice.with_bonus damage_bonus
    end

    # What the character hits for in melee.
    #
    # The wielded weapon's span, or `UNARMED` as a span for bare hands, with
    # the strength modifier and what a bear's heart adds on both ends, then
    # `#leveled`.
    #
    # *held* is the wielded weapon unless another is named.
    def melee_span(held : Item? = wielded) : Span
      weapon = held.try { |item| item if Player.swung?(item) }
      leveled Combat::Bridge.shifted(weapon.try(&.span) || Combat::Bridge.span(UNARMED), damage_bonus)
    end

    # *span* with the percentage damage bonus of the character's level,
    # `Combat::LEVEL_DAMAGE` for each level after the first.
    def leveled(span : Span) : Span
      change = Ratio.new Ratio::SCALE + Combat::LEVEL_DAMAGE * (@level - 1)
      Span.new span.low * change, span.high * change, span.spread
    end

    # The strength modifier, less hunger, plus what a bear's heart adds.
    private def damage_bonus : Int32
      worn_attributes.modifier(Attributes::Which::Strength) - @sustenance.damage_penalty +
        buff_power(Event::Status::Mighty)
    end

    # What the character adds to a shot from *weapon* with *ammunition*, in
    # d20 points.
    #
    # The dexterity modifier, plus each one's to-hit rounded. The events
    # file carries this.
    def to_shoot(weapon : Item, ammunition : Item) : Int32
      worn_attributes.modifier(Attributes::Which::Dexterity) - @sustenance.to_hit_penalty +
        fed_aim + (weapon.to_hit + ammunition.to_hit).rounded
    end

    # What a shot of *ammunition* from *weapon* hits for, `Combat.shot` then
    # `#leveled`.
    def shot_damage(weapon : Item, ammunition : Item) : Span
      leveled Combat.shot(weapon, ammunition)
    end

    # What the character adds to a throw of *item*, in d20 points.
    def to_throw(item : Item) : Int32
      worn_attributes.modifier(Attributes::Which::Dexterity) - @sustenance.to_hit_penalty + fed_aim +
        item.to_hit.rounded
    end

    # What *item* hits for when it is thrown.
    #
    # Its span, with the strength modifier on both ends, then `#leveled`.
    # An arm sends this one. A thing with no span hits for its dice, which
    # is `Combat::LEAST` for anything not made to hit.
    def throw_damage(item : Item) : Span
      span = item.span || Combat::Bridge.span(item.damage)
      leveled Combat::Bridge.shifted(span, worn_attributes.modifier(Attributes::Which::Strength) -
                                           @sustenance.damage_penalty)
    end

    # What the character adds to a bolt from a wand.
    #
    # The dexterity modifier and nothing else. A wand carries no to-hit, and
    # strength does not aim one.
    def to_zap : Int32
      worn_attributes.modifier(Attributes::Which::Dexterity) - @sustenance.to_hit_penalty
    end

    # The character's accuracy before what is in hand, from level.
    def base_accuracy : Fixed
      Combat::BASE_ACCURACY + Combat::LEVEL_ACCURACY * (@level - 1)
    end

    # The character's AC before armor, from level.
    def base_ac : Fixed
      Combat::BASE_AC + Combat::LEVEL_AC * (@level - 1)
    end

    # What dexterity, *fed* and hunger add to accuracy. *fed* is what food
    # adds, in d20 points.
    private def increased(fed : Int32) : Ratio
      Combat.dexterity_accuracy(worn_attributes.dexterity) +
        Combat::Bridge.increased(fed - @sustenance.to_hit_penalty)
    end

    # A melee blow with *held*. *flanking* says an ally stands across the
    # target.
    #
    # The damage is `#melee_span`. A weapon adds its to-hit and its lines.
    # Bare hands, or a thing with no span of its own, add neither.
    def offense(held : Item? = wielded, flanking : Bool = false) : Offense
      weapon = held if held && Player.swung?(held)
      found = increased fed_melee
      found += Combat::FLANKING if flanking

      attack [weapon].compact, found, melee_span(held), Reach::Melee
    end

    # A shot from *weapon* with *ammunition*.
    def shot(weapon : Item, ammunition : Item) : Offense
      attack [weapon, ammunition], increased(fed_aim),
        shot_damage(weapon, ammunition), Reach::Missile
    end

    # A throw of *item*.
    def throw(item : Item) : Offense
      attack [item], increased(fed_aim), throw_damage(item), Reach::Missile
    end

    # A bolt from a wand that hits for *power*. *aim* is what a weakness
    # adds, in d20 points.
    def zap(power : Dice, aim : Int32 = 0) : Offense
      attack [] of Item, increased(aim), Combat::Bridge.span(power), Reach::Bolt
    end

    # An attack with the to-hit and lines of each of *items* on top of the
    # character's own.
    #
    # Every item adds its to-hit and its lucky line. Only the first, the
    # weapon, adds crit, multiplier and penetration.
    private def attack(items : Array(Item), increased : Ratio, damage : Span,
                       reach : Reach) : Offense
      crits = [Combat::CHARACTER_CRIT]
      multiplier = Combat::CRIT_MULTIPLIER
      penetrations = [] of Chance
      lucky = [Combat::LUCKY]
      flat = base_accuracy
      items.each do |item|
        flat += item.to_hit
        lucky << item.lucky
      end
      items.first?.try do |item|
        crits << item.crit
        multiplier += item.crit_multiplier
        penetrations << item.penetration
      end

      Combat.offense flat, increased, damage, crits: crits, multiplier: multiplier,
        lucky: lucky, penetrations: penetrations, reach: reach
    end

    # What the character brings against an attack.
    #
    # AC from level and every piece worn. Dodge from dexterity and the
    # pieces. Parry from the pieces and the weapon in hand.
    #
    # A *seeming* level counts each piece as `Item#shown` gives it at that
    # level, which is what the character can be shown.
    def defense(seeming : Int32? = nil) : Defense
      gear = worn.map &.[1]
      held = wielded
      gear << held if held && Player.swung?(held)
      gear = gear.map { |item| item.shown(seeming).as(Item) } if seeming

      Combat.defense gear, SIZE, ac: base_ac,
        dodges: [Combat.dexterity_dodge(worn_attributes.dexterity)]
    end

    # Adds *amount* gold pieces. Answers the new total.
    def take_gold(amount : Int32) : Int32
      @gold += Math.max amount, 0
    end

    # Takes *amount* gold pieces away, no further than nothing. Answers how
    # many were taken.
    def spend_gold(amount : Int32) : Int32
      spent = Math.min Math.max(amount, 0), @gold
      @gold -= spent
      spent
    end

    # Where the character stands.
    def at : {Int32, Int32}
      {@x, @y}
    end

    # Puts the character at *x*, *y*. This method does not check the square.
    # `Game#step` checks the square.
    def move_to(x : Int32, y : Int32) : Nil
      @x = x
      @y = y
    end

    # :ditto:
    def move_to(spot : {Int32, Int32}) : Nil
      move_to spot[0], spot[1]
    end

    # Whether the character stands on *x*, *y*.
    def at?(x : Int32, y : Int32) : Bool
      @x == x && @y == y
    end

    # Hit points at full health. Never less than one.
    def max_hit_points : Fixed
      Math.max Advancement.max_hit_points(@level, @attributes.constitution) - Fixed.whole(wasted),
        Fixed.whole(1)
    end

    # Maximum hit points lost for good.
    def wasted : Int32
      @wasted || 0
    end

    # Takes *amount* off the maximum hit points for good, and the current
    # hit points down to the new maximum. Answers how many came off the
    # maximum.
    def waste(amount : Int32) : Fixed
      before = max_hit_points
      @wasted = wasted + amount
      @hit_points = Math.min @hit_points, max_hit_points
      before - max_hit_points
    end

    # Whether the character has eaten one of their own species.
    def cannibal? : Bool
      @cannibal || false
    end

    # Marks the character a cannibal for good. Answers whether they were
    # not one before.
    def become_cannibal : Bool
      return false if cannibal?

      @cannibal = true
    end

    # What the character has earned, oldest first.
    def achievements : Array(Achievement)
      @achievements || [] of Achievement
    end

    # Whether the character has earned the achievement *name*.
    def earned?(name : String) : Bool
      achievements.any? &.name.==(name)
    end

    # Adds *achievement* to the list. Answers false and adds nothing when
    # one of that name is already there.
    def earn(achievement : Achievement) : Bool
      return false if earned? achievement.name

      (@achievements ||= [] of Achievement) << achievement
      true
    end

    # Whether the character is still alive.
    def alive? : Bool
      @hit_points > Fixed::ZERO
    end

    # Experience still needed to reach the next level. `nil` at the last one.
    def to_next_level : Int32?
      Advancement.to_next @experience
    end

    # Whether the character cannot see.
    def blind? : Bool
      @blinded > 0
    end

    # Takes the character's sight away for *turns*. Answers whether that was
    # longer than they were already blinded for.
    #
    # A second helping does not stack. What it does is set a floor: whichever
    # is longer wins.
    def blind(turns : Int32) : Bool
      return false if turns <= @blinded

      @blinded = turns
      true
    end

    # The temporary effects on the character, with the turns each has left.
    def lasting : Array(Lasting)
      Lasting.on self
    end

    # How strong the buff *status* is. Zero while it is not running.
    def buff_power(status : Event::Status) : Int32
      @buffs.find(&.status.==(status)).try(&.power) || 0
    end

    # Offers the buff *status* at *power* for *turns*.
    #
    # Buffs do not stack. A stronger one replaces a weaker one, an equal one
    # refreshes the timer, and a weaker one does nothing.
    def buff(status : Event::Status, power : Int32, turns : Int32) : Buff::Taken
      index = @buffs.index &.status.==(status)
      held = index ? @buffs[index] : nil
      taken = if held.nil?
                Buff::Taken::Started
              elsif power > held.power
                Buff::Taken::Stronger
              elsif power == held.power
                Buff::Taken::Renewed
              else
                Buff::Taken::Weaker
              end
      return taken if taken.weaker?

      fresh = Buff.new status, power, turns
      index ? (@buffs[index] = fresh) : (@buffs << fresh)
      repace
      taken
    end

    # Counts every buff down one turn. Answers the ones that ran out.
    def pass_buffs : Array(Event::Status)
      ended = @buffs.select(&.pass).map &.status
      return ended if ended.empty?

      @buffs.reject! &.left.zero?
      repace
      ended
    end

    # Sets what food adds to the character's speed. Meat and ant jelly add
    # up.
    private def repace : Nil
      @pace.boost = buff_power(Event::Status::WellFed) + buff_power(Event::Status::Quickened)
    end

    # What food adds to a swing landing, less what being sick takes off.
    def fed_melee : Int32
      buff_power(Event::Status::SteadyHand) - buff_power(Event::Status::Sick)
    end

    # What food adds to a shot or a throw landing, less what being sick
    # takes off.
    def fed_aim : Int32
      buff_power(Event::Status::SteadyAim) - buff_power(Event::Status::Sick)
    end

    # Passes one turn of being unable to see. Answers whether sight came
    # back on this one.
    def blink : Bool
      return false unless blind?

      @blinded -= 1
      @blinded.zero?
    end

    # Ticks since the last wound.
    #
    # `Game#regenerate` reads it. It has a default, so a save written before
    # this field existed loads a character who was hurt a moment ago and has
    # to go unhurt for a while before they regenerate.
    getter rested : Int32 = 0

    # Counts one tick of going unhurt. Answers how many there have been.
    def rest : Int32
      @rested += 1
    end

    # Ticks one hit point of regeneration takes, from constitution.
    #
    # Hunger and thirst stretch it by `Sustenance#regeneration_factor`. A
    # liver divides it by one more than its power, and never below one tick.
    def regeneration : Int32
      found = Advancement.regeneration worn_attributes.constitution
      found = (found * @sustenance.regeneration_factor).to_i
      Math.max found // (1 + buff_power(Event::Status::Mending)), 1
    end

    # How many squares about the character are seen without light. Zero
    # unless a snake's eyes are working.
    def night_sight : Int32
      buff_power Event::Status::NightEyes
    end

    # Whether the character regenerates at all. Wasting away stops it.
    def regenerates? : Bool
      @sustenance.regenerates?
    end

    # What the character gains in energy in a tick, after what hunger and
    # thirst take off.
    def speed : Int32
      @pace.speed @sustenance.slowing
    end

    # Takes *amount* off the hit points. Answers how many are left.
    #
    # Being hurt puts the rest count back to nothing, so a character hit once
    # a turn never regenerates.
    def hurt(amount : Fixed) : Fixed
      @rested = 0
      @hit_points = Math.max @hit_points - amount, Fixed::ZERO
    end

    # Puts *amount* back, up to full health. Answers how many were restored.
    #
    # It never takes any off. A character already above their maximum is left
    # where they are rather than pulled down to it, because healing that hurt
    # would be a strange thing for a potion to do.
    def heal(amount : Fixed) : Fixed
      before = @hit_points
      @hit_points = Math.min before + amount, Math.max(max_hit_points, before)
      @hit_points - before
    end

    # Adds *amount* experience. Answers how many levels that gained.
    #
    # A level gained raises the maximum hit points. The current hit points go
    # up by the same number. A character who levels up mid fight is better off
    # than before, and is not suddenly at full health either.
    def gain(amount : Int32) : Int32
      return 0 if amount <= 0

      @experience += amount
      wanted = Advancement.level_for @experience
      return 0 if wanted <= @level

      before = max_hit_points
      gained = wanted - @level
      @level = wanted
      @hit_points += max_hit_points - before

      gained
    end

    def to_s(io : IO) : Nil
      io << "Player(" << @floor << ' ' << @x << ',' << @y
      io << " L" << @level << ' ' << @hit_points << '/' << max_hit_points << ')'
    end
  end
end
