require "json"
require "../roguelike"

module Roguelike
  # One creature on a floor.
  #
  # A monster knows what it is, where it stands, how hurt it is and which band
  # it belongs to. It decides nothing. Phase 19 gives a band a plan and this
  # class still decides nothing: an AI reads a snapshot and answers an action,
  # and the one owner of the game state applies it.
  class Monster
    include JSON::Serializable

    # What this creature is called in a log or by a bot, for as long as it
    # lives.
    #
    # Zero means it has no id yet. `Game#enroll` walks the run and gives an
    # id to whatever has none. A creature the generator placed is numbered
    # that way. A save written before ids existed is numbered the same way.
    #
    # The field has a default, so such a save loads rather than being
    # refused.
    getter id : Int32 = 0

    # What family of creature it is.
    getter species : Species

    # Which kind of its species it is.
    #
    # A save written before kinds existed has no such field. `#kind` answers
    # the species' default kind for one of those, which is the creature the
    # species was then.
    @kind : Kind? = nil

    # The column it stands in.
    getter x : Int32

    # The row it stands in.
    getter y : Int32

    # Hit points left. It dies at zero.
    getter hit_points : Fixed

    # What it is made of.
    getter attributes : Attributes

    # Which band it belongs to, by `Band#id`.
    #
    # Nothing reads this yet. Every monster is in a band of one until a band
    # has something to share.
    getter band : String

    # What this creature believes, by floor id, apart from what its band
    # believes.
    #
    # Every creature has its own. A band whose `Sharing` is `Inherited` gives
    # a new member a copy of the band's to start from and the two go their own
    # ways after that. One whose sharing is `Hive` writes both at once. One
    # whose sharing is `Called` writes its own and passes it on when it can.
    # In every case what this creature saw is here and what the band was told
    # is there, so the two can be told apart.
    #
    # Nothing reads this yet. It is here because adding a field to a
    # serialized type later means migrating save files.
    @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::Knowledge)))]
    getter memory : Hash(String, Knowledge)

    # What it is carrying loose, apart from what it has readied.
    #
    # Everything in it goes on the square the creature dies on. A lit torch
    # in here throws light, and `Game#lights` reads it.
    getter carrying : Array(Item)

    # What it has readied, one item to a slot.
    #
    # `nil` rather than empty while it holds nothing, so a creature with no
    # gear writes what it wrote before gear existed. A save from then loads
    # with everything in `#carrying` and nothing readied.
    @[JSON::Field(converter: Roguelike::Sorted(Hash(Roguelike::Slot, Roguelike::Item)))]
    @gear : Hash(Slot, Item)? = nil

    # How many turns this creature cannot see for.
    #
    # It has a default, so a save written before this field existed loads
    # with every creature able to see.
    getter blinded : Int32 = 0

    # How many turns in a row every square nearer the character held another
    # creature.
    #
    # `Game` reads it to send a creature round a blocker it has waited on.
    # It has a default, so a save written before this field existed loads
    # with every creature free.
    getter hemmed : Int32 = 0

    # The squares this creature treats as solid while it walks round a
    # blocker. Empty when it is not.
    getter avoiding : Array({Int32, Int32}) = [] of {Int32, Int32}

    # How many more turns it keeps avoiding those squares.
    getter detour : Int32 = 0

    # How fast it is, and how much of its next action it has paid for.
    #
    # It has a default, so a save written before this field existed loads a
    # creature at normal speed. `#after_initialize` takes the base from the
    # species again on the way in, which is where it came from.
    getter pace : Pace = Pace.new

    # Hit points at full health.
    #
    # Zero in a save written before creatures rolled their hit points.
    # `#after_initialize` gives such a creature its kind's average.
    getter max_hit_points : Fixed = Fixed::ZERO

    # How many turns until it can mend a neighbour again. Zero when it can.
    getter mending : Int32 = 0

    # Whether it is running from the character.
    #
    # It has a default, so a save written before this field existed loads
    # with every creature standing its ground.
    getter? fleeing : Bool = false

    # How many turns it has counted toward its next split.
    #
    # `nil` while it has counted none, so a creature that never splits
    # writes out the bytes it wrote before splitting existed.
    @bud : Int32? = nil

    # The square it guards, for a kind that `Kind#guards?`. `nil` for any
    # other kind, which then writes what it wrote before guards existed.
    #
    # It is where the creature was placed. A guard from a save written
    # before this field existed takes the square it stands on when the save
    # loads.
    getter home : {Int32, Int32}? = nil

    def initialize(kind : Kind, @x : Int32, @y : Int32,
                   @band : String,
                   hit_points : Fixed? = nil,
                   attributes : Attributes? = nil,
                   @memory : Hash(String, Knowledge) = {} of String => Knowledge,
                   @carrying : Array(Item) = [] of Item,
                   max_hit_points : Fixed? = nil)
      @kind = kind
      @species = kind.species
      @max_hit_points = max_hit_points || kind.hit_points
      @hit_points = hit_points || @max_hit_points
      @attributes = attributes || kind.attributes
      @pace = Pace.new kind.speed
      @home = {@x, @y} if kind.guards?
    end

    # A creature of *species*' default kind.
    def self.new(species : Species, x : Int32, y : Int32, band : String,
                 hit_points : Fixed? = nil, attributes : Attributes? = nil,
                 memory : Hash(String, Knowledge) = {} of String => Knowledge,
                 carrying : Array(Item) = [] of Item) : Monster
      new species.default, x, y, band, hit_points, attributes, memory, carrying
    end

    # Fills in after a load what an older save does not hold.
    #
    # The speed belongs to the kind rather than to the creature, so it is
    # taken from the kind again on the way in.
    def after_initialize : Nil
      @kind ||= @species.default
      @max_hit_points = kind.hit_points if @max_hit_points <= Fixed::ZERO
      @pace.base = kind.speed
      @home ||= {@x, @y} if kind.guards?
    end

    # Makes the square it stands on the one it guards.
    def post_here : Nil
      @home = at
    end

    # Whether it stands on the square it guards.
    def home? : Bool
      @home == at
    end

    # Which kind of its species it is.
    def kind : Kind
      @kind || @species.default
    end

    # Whether it can mend a neighbour this turn.
    def ready_to_mend? : Bool
      kind.mends? && @mending <= 0
    end

    # Starts the wait before it can mend again.
    def mended(wait : Int32) : Nil
      @mending = wait
    end

    # How many turns it has counted toward its next split.
    def bud : Int32
      @bud || 0
    end

    # Counts one turn toward its next split.
    def grow : Nil
      @bud = bud + 1
    end

    # Starts the count toward its next split again.
    def budded : Nil
      @bud = nil
    end

    # Passes one turn of the wait before it can mend again.
    def rest_from_mending : Nil
      @mending -= 1 if @mending > 0
    end

    # Gives back *amount* hit points, never past full. Answers how many it
    # took.
    def heal(amount : Fixed) : Fixed
      before = @hit_points
      @hit_points = Math.min @hit_points + amount, @max_hit_points
      @hit_points - before
    end

    # Whether it is below a quarter of its hit points.
    def shaken? : Bool
      alive? && @hit_points * 4 < @max_hit_points
    end

    # Whether it has more than half of its hit points.
    def steadied? : Bool
      @hit_points * 2 > @max_hit_points
    end

    # Starts running.
    def flee : Nil
      @fleeing = true
    end

    # Stops running.
    def rally : Nil
      @fleeing = false
    end

    # Whether it has lost any hit points.
    def hurt? : Bool
      alive? && @hit_points < @max_hit_points
    end

    # Gives this creature the id *id*. Answers whether it took one.
    #
    # A creature takes an id once, for the same reason an item does. See
    # `Item#enroll`.
    def enroll(id : Int32) : Bool
      return false unless @id.zero?
      return false if id.zero?

      @id = id
      true
    end

    # Counts this turn as hemmed in when *hemmed*, and clears the count
    # otherwise.
    def hem(hemmed : Bool) : Nil
      @hemmed = hemmed ? @hemmed + 1 : 0
    end

    # Starts walking round *squares* for *turns* turns.
    def detour(squares : Array({Int32, Int32}), turns : Int32) : Nil
      @avoiding = squares
      @detour = turns
    end

    # Whether it is walking round something.
    def detouring? : Bool
      @detour > 0
    end

    # Uses up one turn of the detour.
    def detour_turn : Nil
      return unless detouring?

      @detour -= 1
      end_detour if @detour.zero?
    end

    # Goes back to walking the band's map.
    def end_detour : Nil
      @detour = 0
      @avoiding = [] of {Int32, Int32}
    end

    # Whether this creature cannot see.
    def blind? : Bool
      @blinded > 0
    end

    # Takes this creature's sight away for *turns*.
    def blind(turns : Int32) : Bool
      return false if turns <= @blinded

      @blinded = turns
      true
    end

    # Passes one turn of being unable to see. Answers whether sight came
    # back on this one.
    def blink : Bool
      return false unless blind?

      @blinded -= 1
      @blinded.zero?
    end

    # What this creature believes about the floor *id*, empty until it learns
    # something.
    def knowledge(id : String) : Knowledge
      @memory[id] ||= Knowledge.new id
    end

    # :ditto: Answers `nil` for a floor it has never been on.
    def knowledge?(id : String) : Knowledge?
      @memory[id]?
    end

    # Where it stands.
    def at : {Int32, Int32}
      {@x, @y}
    end

    # Puts it at *x*, *y*. This method does not check the square. `Floor#walk`
    # checks the square and keeps the floor's own table in step.
    def move_to(x : Int32, y : Int32) : Nil
      @x = x
      @y = y
    end

    # :ditto:
    def move_to(spot : {Int32, Int32}) : Nil
      move_to spot[0], spot[1]
    end

    # Whether it stands on *x*, *y*.
    def at?(x : Int32, y : Int32) : Bool
      @x == x && @y == y
    end

    # What it has readied, by slot. Empty when it holds nothing.
    def gear : Hash(Slot, Item)
      @gear || {} of Slot => Item
    end

    # What is in *slot*. `nil` for an empty slot.
    def in_slot(slot : Slot) : Item?
      @gear.try &.[slot]?
    end

    # The weapon in its hand, when it swings one for its own dice.
    #
    # A thing with no dice of its own is not swung. A creature holding one
    # hits with its kind's own attack.
    def wielded : Item?
      held = in_slot Slot::Melee
      held if held && Player.swung?(held)
    end

    # The sling or bow it holds. `nil` when it holds none.
    def ranged_weapon : Item?
      in_slot(Slot::Ranged).try { |held| held if held.kind.item_class.ranged_weapon? }
    end

    # What it has left to shoot from its `#ranged_weapon`. `nil` when its
    # quiver is empty or holds ammunition for another weapon.
    def ammunition : Item?
      weapon = ranged_weapon
      held = in_slot Slot::Quiver
      held if weapon && held && held.kind.ranged_weapon == weapon.kind
    end

    # The wand it holds ready. `nil` when it holds none.
    #
    # A wand goes in `Slot::Ranged`, the hand a sling or a bow would be in.
    # Only a kind that `Kind#casts?` readies one.
    def wand : Item?
      in_slot(Slot::Ranged).try { |held| held if held.kind.item_class.wand? }
    end

    # Every piece of armor it wears, in the order `Slot.listed` gives.
    def worn : Array(Item)
      Slot.listed.compact_map { |slot| in_slot slot if slot.armor? }
    end

    # Where it would ready *item*. `nil` for anything it would not.
    #
    # A kind that does not `Kind#wields?` readies nothing. Armor cut for
    # another size does not go on, except a shield. A wand goes in the ranged hand of a kind
    # that casts, and nowhere for any other.
    def slot_for(item : Item) : Slot?
      return unless kind.wields?
      return (kind.casts? ? Slot::Ranged : nil) if item.kind.item_class.wand?
      return unless item.fits? kind.size

      Slot.for item
    end

    # Puts *item* in the slot it goes in. Answers what was there, or `nil`.
    #
    # The caller has already asked `#slot_for`. What comes out is no longer
    # held anywhere, and the caller decides where it goes. Ammunition that
    # stacks with the quiver joins it, and nothing comes out.
    def ready(item : Item) : Item?
      slot = slot_for item
      raise ArgumentError.new "#{label} cannot ready #{item}" unless slot

      held = (@gear ||= {} of Slot => Item)
      taken = held[slot]?
      if taken && slot.quiver? && taken.stacks_with?(item)
        held[slot] = taken.merge item
        return
      end

      held[slot] = item
      taken
    end

    # Readies each of *items* that goes in an empty slot and carries the
    # rest.
    #
    # The first of two that want one slot is readied and the second is
    # carried, so the order *items* is in decides.
    def outfit(items : Enumerable(Item)) : Nil
      items.each do |item|
        slot = slot_for item
        if slot && in_slot(slot).nil?
          ready item
        else
          @carrying << item
        end
      end
    end

    # What it hits for, in every 100 energy, holding *weapon* in its hand.
    #
    # `nil` is its own attack. The strength modifier is in a weapon's, so a
    # quick weapon gains more from strength than a slow one.
    def blow_rate(weapon : Item?) : Fixed
      cost = weapon ? Costs.swing(weapon) : kind.swing
      mean = blow(weapon).mean

      Fixed.new FixedPoint.divide(mean.value.to_i64 * Costs::TURN, cost.to_i64).to_i32
    end

    # Whether *item* is better than what it holds in the slot *item* goes in.
    #
    # A weapon is better when it does more in every 100 energy than the one
    # in hand, or than the creature's own attack. Armor is better when it
    # takes more off a blow. A wand is better than none, and than one with
    # no charges left. A kind that shoots takes up its own kind of ranged
    # weapon when its hand is empty, and ammunition for it when its quiver is
    # empty or holds the same. The creature knows every level, quality and
    # condition.
    def better?(item : Item) : Bool
      slot = slot_for item
      return false unless slot

      held = in_slot slot
      case item.kind.item_class
      when .wand?
        item.kind.effect.strike? && !item.spent? && (held.nil? || held.spent?)
      when .armor?
        held.nil? || item.ac(kind.size) > held.ac(kind.size)
      when .melee?
        Player.swung?(item) && blow_rate(item) > blow_rate(wielded)
      when .ranged_weapon?, .ammunition?
        shoots_with? item, held
      else
        false
      end
    end

    # Whether *item* is what this kind shoots, or shoots with, and its slot,
    # holding *held*, has room for it.
    private def shoots_with?(item : Item, held : Item?) : Bool
      shoots = kind.ranged_weapon
      return false unless shoots
      return held.nil? && item.kind == shoots if item.kind.item_class.ranged_weapon?

      item.kind.ranged_weapon == shoots && (held.nil? || held.stacks_with?(item))
    end

    # The weapon it swings. `nil` for its own attack.
    private def swung : Item?
      wielded.try { |item| item if Player.swung? item }
    end

    # What *weapon* hits for in its hand, its strength modifier on both ends.
    private def armed(weapon : Item) : Span
      span = weapon.span || Span.new(Fixed::ZERO, Fixed::ZERO)
      Combat::Bridge.shifted span, @attributes.modifier(Attributes::Which::Strength)
    end

    # What one blow hits for with *weapon* in its hand, or with its own
    # attack when *weapon* is `nil`, after its kind's damage factor.
    private def blow(weapon : Item?) : Span
      scaled weapon ? armed(weapon) : kind.attack
    end

    # *span* times its kind's damage factor.
    private def scaled(span : Span) : Span
      factor = kind.facts.damage
      return span if factor == Ratio::ONE

      Span.new span.low * factor, span.high * factor, span.spread
    end

    # What its blow hits for, as the events file writes it. A weapon's span,
    # or its kind's own.
    def roll : String
      blow(swung).to_s
    end

    # What its dexterity and *flanking* add to its accuracy.
    private def increased(flanking : Bool) : Ratio
      found = Combat.dexterity_accuracy @attributes.dexterity
      flanking ? found + Combat::FLANKING : found
    end

    # One of its blows. *flanking* says a bandmate stands across the target.
    #
    # Its kind's accuracy plus the weapon's to-hit, and the weapon's span or
    # its kind's own. The weapon's crit lines add to its kind's.
    #
    # A *seeming* level counts a weapon the character has not identified as
    # `Item#shown` gives it at that level, as `#defense` does.
    def offense(flanking : Bool = false, seeming : Int32? = nil) : Offense
      weapon = swung
      weapon = weapon.shown(seeming) if weapon && seeming
      attack [weapon].compact, increased(flanking), blow(weapon), Reach::Melee
    end

    # One shot from *weapon* with *ammunition*.
    def shot(weapon : Item, ammunition : Item) : Offense
      attack [weapon, ammunition], increased(false), scaled(Combat.shot(weapon, ammunition)),
        Reach::Missile
    end

    # An attack with the to-hit and lucky line of each of *items* on top of
    # its kind's. The first, the weapon, adds its crit lines too.
    private def attack(items : Array(Item), increased : Ratio, damage : Span,
                       reach : Reach) : Offense
      facts = kind.facts
      crits = [facts.crit]
      multiplier = facts.crit_multiplier
      penetrations = [facts.penetration]
      lucky = [facts.lucky]
      flat = facts.accuracy
      items.each do |item|
        flat += item.to_hit
        lucky << item.lucky
      end
      items.first?.try do |item|
        crits << item.crit
        multiplier += item.crit_multiplier
        penetrations << item.penetration
      end

      Combat.offense flat, increased, damage, crits: crits,
        multiplier: multiplier, lucky: lucky, penetrations: penetrations, reach: reach
    end

    # What it brings against an attack.
    #
    # Its kind's own numbers, with its dexterity's dodge, and every piece it
    # wears and the weapon in its hand stacked on them.
    #
    # With a *seeming* level, each piece counts as `Item#shown` gives it at
    # that level. That is what the character can be shown.
    def defense(seeming : Int32? = nil) : Defense
      facts = kind.facts
      gear = worn
      swung.try { |weapon| gear << weapon }
      gear = gear.map { |item| item.shown(seeming).as(Item) } if seeming

      Combat.defense gear, kind.size, ac: facts.ac, dr: facts.dr,
        dodges: [facts.dodge, Combat.dexterity_dodge(@attributes.dexterity)],
        parries: [facts.parry], effects: facts.parry_effects, deflects: [facts.deflect]
    end

    # Whether the character has identified everything it wears and the
    # weapon in its hand.
    def gear_known? : Bool
      weapon = swung
      worn.all?(&.identified?) && (weapon.nil? || weapon.identified?)
    end

    # What one of its blows costs, in energy.
    #
    # What the weapon in its hand costs, or its kind's own swing, and what
    # its armor adds. A *seeming* level counts each piece as `Item#shown`
    # gives it at that level.
    def swing(seeming : Int32? = nil) : Int32
      weapon = wielded
      gear = worn
      if seeming
        weapon = weapon.try { |item| item.shown(seeming).as(Item) }
        gear = gear.map { |item| item.shown(seeming).as(Item) }
      end
      cost = weapon ? Costs.swing(weapon) : kind.swing
      cost + Costs.blow_drag(gear)
    end

    # What its body counts as for a step: the body armor it wears, or its
    # kind's hide when it wears none.
    def bulk : Bulk
      body = worn.find &.kind.slot.try(&.body?)
      body ? body.kind.bulk : kind.hide
    end

    # What one step costs, in energy.
    def stride : Int32
      bulk.step
    end

    # Whether it is still alive.
    def alive? : Bool
      @hit_points > Fixed::ZERO
    end

    # Takes *amount* off its hit points. Answers how many are left.
    def hurt(amount : Fixed) : Fixed
      @hit_points = Math.max @hit_points - amount, Fixed::ZERO
    end

    # How far it can shoot now. Zero when it has nothing to shoot or nothing
    # to shoot with.
    def shooting_reach : Int32
      return 0 unless ammunition

      ranged_weapon.try(&.kind.reach) || 0
    end

    # Takes one piece of its ammunition out of the stack. *id* numbers the
    # piece when the stack holds more than one.
    #
    # The last piece leaves the stack as it is, id and all.
    def draw_shot(id : Int32) : Item?
      held = ammunition
      gear = @gear
      return unless held && gear

      if held.count <= 1
        gear.delete Slot::Quiver
        @gear = nil if gear.empty?
        return held
      end

      gear[Slot::Quiver] = held.add -1
      held.with_count 1, id
    end

    # Gives it *items* to carry, on top of whatever it already had.
    def carry(items : Enumerable(Item)) : Nil
      items.each { |item| @carrying << item }
    end

    # Everything it holds: what it has readied, in the order `Slot.listed`
    # gives, then what it carries.
    def belongings : Array(Item)
      found = [] of Item
      each_belonging { |item| found << item }
      found
    end

    # Yields what `#belongings` answers, in the same order, with no list.
    #
    # The light on a floor reads what every creature holds each time it is
    # worked out, so this runs for every creature several times a turn.
    def each_belonging(& : Item ->) : Nil
      gear = @gear
      LISTED_SLOTS.each { |slot| gear[slot]?.try { |item| yield item } } if gear
      @carrying.each { |item| yield item }
    end

    # Takes everything it holds off it. Answers what was taken.
    def drop_everything : Array(Item)
      taken = belongings
      @gear = nil
      @carrying.clear
      taken
    end

    # What it is called.
    def label : String
      kind.label
    end

    # A sentence about it, for the examine pane.
    def description : String
      kind.description
    end

    # Whether this creature and *other* are the same in every way the game
    # decides anything by.
    #
    # The id is left out, for the reason `Item#==` leaves it out. An id is
    # which creature this is rather than what it is.
    def ==(other : Monster) : Bool
      kind == other.kind && @x == other.x && @y == other.y &&
        @band == other.band && same_state?(other)
    end

    # Whether *other* holds the same hit points, attributes, memory,
    # belongings and counts as this creature.
    private def same_state?(other : Monster) : Bool
      @hit_points == other.hit_points && @max_hit_points == other.max_hit_points &&
        @attributes.to_a == other.attributes.to_a && @memory == other.memory &&
        @carrying == other.carrying && gear == other.gear &&
        @mending == other.mending && @fleeing == other.fleeing? && bud == other.bud &&
        @home == other.home
    end

    def to_s(io : IO) : Nil
      io << "Monster(" << kind << ' ' << @x << ',' << @y
      io << ' ' << @hit_points << '/' << max_hit_points << ')'
    end
  end
end
