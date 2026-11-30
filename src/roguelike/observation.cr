require "json"
require "../roguelike"

module Roguelike
  # What the character knows now, as one value.
  #
  # `Observation.of` builds one from a run. It holds nothing the character
  # has not perceived. A creature behind a wall is absent. A potion nobody
  # has drunk gives the color it comes in this run and not what is in it. A
  # creature standing against light behind it gives its size and not its
  # species.
  #
  # The rule for what goes in is the rule `Ui` already follows. A fact a
  # pane, a readout or a tooltip writes is here. A fact none of them writes
  # is left out. `Regard` decides most of it, and every field below that
  # depends on distance reads it.
  #
  # Every number of combat is sent as the raw integer of its fixed-point
  # type. A client divides a `Fixed` by `SCALE` and a `Chance` or a `Ratio`
  # by `CHANCE_SCALE`. `Replay::Export` writes both in its header.
  #
  # It includes `JSON::Serializable`. A bot reads one line of JSON per turn
  # and never parses English.
  #
  # Taking one changes nothing. It reads `Game#sight`, which works out what
  # the character can see and remembers none of it, so `Game#fingerprint` is
  # the same before and after. A snapshot that wrote to `Knowledge` would
  # give a headless run and a replay of the same actions two different
  # hashes, and neither process would report it.
  #
  # The caller does the looking. `Game#look` is the one place anything gets
  # into `Knowledge`, and `Ui::Play#refresh` calls it before it draws. A
  # headless loop calls it after each action for the same reason. A caller
  # that does not call it gets a remembered map one turn behind what the
  # character can see.
  class Observation
    include JSON::Serializable

    # The character a row of the remembered map holds for a square nobody has
    # seen.
    #
    # No terrain is written with a space, so a blank square is never a
    # terrain the character has looked at.
    UNKNOWN = ' '

    # The character a row of the visible grid holds for a square in view.
    SHOWN = '1'

    # The character a row of the visible grid holds for a square out of view.
    HIDDEN = '0'

    # What a creature's hit points are divided by to be near death.
    #
    # A quarter of them or fewer. The threat bar shades from red to yellow
    # over that range as a creature falls.
    NEAR_DEATH = 4

    # What a `Fixed` number is divided by to give its value. Hit points,
    # to-hit, damage, AC and DR are sent this way.
    SCALE = Fixed::SCALE

    # What a `Chance` or a `Ratio` is divided by to give its value. Every
    # chance, a quality and a crit multiplier are sent this way.
    CHANCE_SCALE = Chance::SCALE

    # How hurt a creature is, as far as the character can tell.
    enum Health
      # It has taken nothing.
      Unhurt

      # It has taken something and has more than a quarter of its hit points
      # left.
      Wounded

      # It is about to fall.
      NearDeath

      # How hurt *creature* is.
      def self.of(creature : Monster) : Health
        most = creature.max_hit_points
        return Unhurt if most <= Fixed::ZERO

        left = creature.hit_points
        return Unhurt if left >= most
        return NearDeath if left * NEAR_DEATH <= most

        Wounded
      end
    end

    # Something working on the character that they have been told about.
    #
    # How long each lasts is not here. The character pane shows it as a bar,
    # and the messages say when a thing starts and when it wears off.
    enum Status
      # They cannot see.
      Blind

      # Something is hurrying them.
      Hurried

      # Something is holding them back.
      Dragging
    end

    # One grid of characters, one string per row.
    #
    # The remembered map and the visible grid are both this shape. Strings
    # are read by a person debugging and turned into an array by a harness.
    record Grid, width : Int32, height : Int32, rows : Array(String) do
      include JSON::Serializable
    end

    # One affix on an item, as the character can see it.
    #
    # *stat* says what *value* changes and in which unit. To-hit, AC and DR
    # are `Fixed`. Every other stat is in basis points, over `CHANCE_SCALE`.
    # *value* is `nil` while the item is not identified.
    record Affixed, name : String, stat : AffixStat, value : Int32? = nil do
      include JSON::Serializable

      # *affix* on *item*. *known* false leaves the value out.
      def self.of(item : Item, affix : Affix, known : Bool) : Affixed
        new affix.kind.name, affix.kind.facts.stat, known ? affix.value(item.level) : nil
      end
    end

    # One stack in the food bag.
    class Meal
      include JSON::Serializable

      # The id the run gave it. `eat` names it.
      getter id : Int32

      # What the character calls it. `Lore#name` writes it.
      getter name : String

      # How many there are.
      getter count : Int32

      # Which family it belongs to, which sets the buff it gives.
      getter category : FoodCategory

      # How far it has gone off.
      getter freshness : Freshness

      # Whether it ever goes off. A ration does not.
      getter? spoils : Bool

      # How much the first one feeds now, as fresh as it is. `Item#nourishment`
      # gives it.
      getter satiety : Int32

      # What the whole stack weighs.
      getter weight : Int32

      # What sort of thing it is. `Delicacy` for a part of a beast.
      getter item_class : ItemClass = ItemClass::Food

      # The buff eating a fresh one gives. `nil` for food with none.
      getter buff : Event::Status? = nil

      def initialize(@id : Int32, @name : String, @count : Int32,
                     @category : FoodCategory, @freshness : Freshness,
                     @spoils : Bool, @satiety : Int32, @weight : Int32,
                     @item_class : ItemClass = ItemClass::Food,
                     @buff : Event::Status? = nil)
      end

      # The entry for *item*.
      def self.of(lore : Lore, item : Item) : Meal
        new id: item.id,
          name: lore.name(item),
          count: item.count,
          category: item.category,
          freshness: item.freshness,
          spoils: item.food_facts.spoils?,
          satiety: item.nourishment,
          weight: item.weight,
          item_class: item.kind.item_class,
          buff: Food.buff(item.kind)
      end
    end

    # The food bag, as the food bag screen writes it.
    class Bag
      include JSON::Serializable

      # How many items it holds, every stack counted in full.
      getter count : Int32

      # What everything in it weighs, and the most it holds.
      getter weight : Int32
      getter weight_max : Int32

      # Each stack, in the order it went in.
      getter items : Array(Meal)

      def initialize(@count : Int32, @weight : Int32, @weight_max : Int32,
                     @items : Array(Meal))
      end

      # The bag *player* carries.
      def self.of(lore : Lore, player : Player) : Bag
        bag = player.food_bag

        new count: bag.items.sum(&.count),
          weight: bag.weight,
          weight_max: FoodBag::LIMIT,
          items: bag.items.map { |item| Meal.of lore, item }
      end
    end

    # The character, as the sidebar writes them.
    class Character
      include JSON::Serializable

      # Where they stand.
      getter pos : {Int32, Int32}

      # What they have left, and what they have when they are whole.
      getter hit_points : Int32
      getter max_hit_points : Int32

      # How far they have got.
      getter level : Int32
      getter experience : Int32

      # What an attack on them is reduced by. An unidentified piece counts as
      # `Item#seeming` gives it.
      getter armor_class : Int32

      # `#hit_points` and `#max_hit_points` in `Fixed`, unrounded.
      #
      # These and the fields after them up to `#deflect` are `nil` only in an
      # observation written before format 3.
      getter hit_points_fixed : Fixed? = nil
      getter max_hit_points_fixed : Fixed? = nil

      # The accuracy and the crit lines of a blow with what is in the hand,
      # as the character pane writes them. An unidentified weapon counts as
      # `Item#shown` gives it.
      getter accuracy : Fixed? = nil
      getter crit : Chance? = nil
      getter crit_multiplier : Ratio? = nil
      getter lucky : Chance? = nil

      # What they bring against an attack, as the character pane writes it.
      # An unidentified piece counts as `Item#shown` gives it.
      getter ac : Fixed? = nil
      getter dr : Fixed? = nil
      getter dodge : Chance? = nil
      getter parry : Chance? = nil
      getter deflect : Chance? = nil

      # What they are carrying in coins.
      getter gold : Int32

      # Their five scores.
      getter attributes : Attributes

      # What is working on them now.
      getter statuses : Array(Status)

      # How hungry and how thirsty they are, by stage name.
      #
      # These and the fields after them up to the food bag are `nil` in a
      # game with hunger and thirst off, and the keys are then left out. An
      # observation written before they existed reads back the same way.
      getter hunger : HungerStage? = nil
      getter thirst : ThirstStage? = nil

      # Units in the waterskin, and how many it holds.
      getter water : Int32? = nil
      getter water_max : Int32? = nil

      # Turns of hunger debt and of thirst debt.
      getter hunger_debt : Int32? = nil
      getter thirst_debt : Int32? = nil

      # Hunger and thirst severity together, from 0 to 1, to three places.
      # Every penalty from hunger and thirst reads it.
      getter severity : Float64? = nil

      # The food bag. `nil` only in an observation written before there was
      # one.
      getter food : Bag? = nil

      def initialize(@pos : {Int32, Int32}, @hit_points : Int32,
                     @max_hit_points : Int32, @level : Int32,
                     @experience : Int32, @armor_class : Int32,
                     @gold : Int32, @attributes : Attributes,
                     @statuses : Array(Status),
                     @hunger : HungerStage? = nil,
                     @thirst : ThirstStage? = nil,
                     @water : Int32? = nil, @water_max : Int32? = nil,
                     @food : Bag? = nil,
                     @hunger_debt : Int32? = nil, @thirst_debt : Int32? = nil,
                     @severity : Float64? = nil,
                     @hit_points_fixed : Fixed? = nil,
                     @max_hit_points_fixed : Fixed? = nil,
                     @accuracy : Fixed? = nil, @crit : Chance? = nil,
                     @crit_multiplier : Ratio? = nil, @lucky : Chance? = nil,
                     @ac : Fixed? = nil, @dr : Fixed? = nil,
                     @dodge : Chance? = nil, @parry : Chance? = nil,
                     @deflect : Chance? = nil)
      end

      # The block for *player*. *sustained* false leaves out hunger, thirst
      # and the waterskin. *lore* names what is in the food bag.
      def self.of(player : Player, sustained : Bool = true,
                  lore : Lore? = nil) : Character
        statuses = [] of Status
        statuses << Status::Blind if player.blind?
        statuses << Status::Hurried if player.pace.hurried?
        statuses << Status::Dragging if player.pace.dragging?
        body = player.sustenance
        blow = player.offense player.wielded.try(&.shown)
        guard = player.defense shown: true

        new pos: player.at,
          hit_points: player.hit_points.ceil,
          max_hit_points: player.max_hit_points.ceil,
          level: player.level,
          experience: player.experience,
          armor_class: player.armor_class(seen: true),
          gold: player.gold,
          attributes: player.attributes,
          statuses: statuses,
          hunger: sustained ? body.hunger_stage : nil,
          thirst: sustained ? body.thirst_stage : nil,
          water: sustained ? body.water : nil,
          water_max: sustained ? Sustenance::Tuning::SKIN_UNITS : nil,
          food: lore.try { |known| Bag.of known, player },
          hunger_debt: sustained ? body.hunger : nil,
          thirst_debt: sustained ? body.thirst : nil,
          severity: sustained ? body.severity.round(3) : nil,
          hit_points_fixed: player.hit_points,
          max_hit_points_fixed: player.max_hit_points,
          accuracy: blow.accuracy,
          crit: blow.crit,
          crit_multiplier: blow.crit_multiplier,
          lucky: blow.lucky,
          ac: guard.ac,
          dr: guard.dr,
          dodge: guard.dodge,
          parry: guard.parry,
          deflect: guard.deflect
      end
    end

    # One creature the character can see.
    #
    # A creature they cannot see is not one of these. A creature they make
    # out only as a shape gives its size, and its species, how hurt it is and
    # what it is doing all wait for light on it.
    class Creature
      include JSON::Serializable

      # The id the run gave it. `Game#monster` finds it again.
      getter id : Int32

      # Where it stands.
      getter pos : {Int32, Int32}

      # How well the character has made it out.
      getter regard : Regard

      # How big it is. A shape gives this much.
      getter size : Size

      # What family of creature it is. `nil` for a shape.
      getter species : Species?

      # Which kind of its species it is. `nil` for a shape.
      getter kind : Kind?

      # What the character calls it. Its species, or the size of the shape.
      getter name : String

      # How hurt it is. `nil` for a shape.
      getter condition : Health?

      # What it is doing. `nil` for a shape.
      getter awareness : Awareness?

      # What it has left, and what it has when it is whole, in `Fixed`. The
      # threat bar writes them. `nil` for a shape.
      getter hit_points : Fixed?
      getter max_hit_points : Fixed?

      # How often the character lands a blow on it, and what they do to it
      # in a turn. `Odds` gives them, as the examine pane writes them. `nil`
      # for a shape.
      #
      # `#dps` is `nil` as well while a stat it reads is on the character's
      # own unidentified gear.
      getter lands : Chance?
      getter dps : Fixed?

      # How often it lands a blow on the character, and what it does to them
      # in a turn. `nil` for a shape.
      #
      # `#dps_on_you` is `nil` as well while a piece the character wears is
      # unidentified.
      getter lands_on_you : Chance?
      getter dps_on_you : Fixed?

      # Whether the character has identified its gear. While it is false,
      # each unidentified piece counts as an average one for the floor, and
      # the examine pane says "about". `nil` for a shape.
      getter exact : Bool?

      def initialize(@id : Int32, @pos : {Int32, Int32}, @regard : Regard,
                     @size : Size, @name : String, @species : Species? = nil,
                     @kind : Kind? = nil, @condition : Health? = nil, @awareness : Awareness? = nil,
                     @hit_points : Fixed? = nil, @max_hit_points : Fixed? = nil,
                     @lands : Chance? = nil, @dps : Fixed? = nil,
                     @lands_on_you : Chance? = nil, @dps_on_you : Fixed? = nil,
                     @exact : Bool? = nil)
      end

      # What the character of *game* has made out of *creature*, at
      # *regard*.
      def self.of(game : Game, creature : Monster, regard : Regard) : Creature
        size = creature.kind.size
        return new(id: creature.id, pos: creature.at, regard: regard,
          size: size, name: size.label) unless regard.everything?

        odds = Odds.of game, creature

        new id: creature.id,
          pos: creature.at,
          regard: regard,
          size: size,
          name: creature.label,
          species: creature.species,
          kind: creature.kind,
          condition: Health.of(creature),
          awareness: game.floor.awareness(creature),
          hit_points: creature.hit_points,
          max_hit_points: creature.max_hit_points,
          lands: odds.lands,
          dps: odds.dps,
          lands_on_you: odds.lands_on_you,
          dps_on_you: odds.dps_on_you,
          exact: odds.exact?
      end
    end

    # One item the character has made out.
    #
    # One class serves the pack, the floor and the map. `#letter` and
    # `#slot` are filled for one the character carries, `#pos` for one lying
    # on a square, and `#last_seen_turn` as well for one they remember lying
    # there. A field that does not apply is `nil` and is left out of the
    # JSON.
    #
    # Every field that depends on distance reads `#regard`. Short of
    # `Regard::Everything` the character has made out the class of the thing
    # and no more, so the kind of a disguised item, its appearance, its
    # blessing, its condition and its stats are all absent.
    class Seen
      include JSON::Serializable

      # The id the run gave it. `Game#item` finds it again.
      getter id : Int32

      # What the character calls it. `Lore#name` writes it.
      getter name : String

      # What sort of thing it is. A bottle is a potion from any distance.
      getter item_class : ItemClass

      # How many there are.
      getter count : Int32

      # How well the character has made it out.
      getter regard : Regard

      # Whether the character knows what this is.
      #
      # True exactly when `#kind` is given. A kind nobody has to find out is
      # known from the start, and a disguised kind is known once somebody has
      # drunk, read or zapped one and is standing near enough to read the
      # label on this one.
      getter? identified : Bool

      # Which kind it is. `nil` while the character cannot tell.
      getter kind : ItemKind?

      # What its kind looks like this run. `nil` for a kind nobody has to
      # find out, for one the character has found out, and for a thing too
      # far off to read.
      getter appearance : String?

      # Whether a god has touched it. `nil` while the character does not
      # know.
      getter blessing : Blessing?

      # How well it was made. `nil` short of a kind the character knows.
      getter condition : Condition?

      # Always zero on anything sized, and `nil` on anything else or short
      # of a kind the character knows. Items no longer carry a `+N`. The
      # field stays until the bot reads the new item fields.
      getter enchantment : Int32?

      # What it does to whatever it hits. `nil` short of a kind the character
      # knows.
      #
      # `nil` as well for anything that is not swung, thrown or shot. A bow
      # has none, because what a shot does comes from the arrow.
      # `Ui::Detail` draws the line in the same place and writes the same
      # dice beside the name.
      #
      # These are the kind's dice. Level, quality and condition are not in
      # them. See `Item#damage`.
      getter damage : Dice?

      # The mean of what one blow does. `nil` wherever `#damage` is `nil`.
      #
      # It is the mean of `Item#span`, so level, quality and condition are
      # in it. For an unidentified item it is the mean of `Item#seeming`,
      # which is all the character can be shown.
      getter damage_average : Float64?

      # What it does in one turn of the world. `nil` wherever `#damage` is.
      #
      # `#damage_average` over how many turns a swing takes, which is
      # `Item#per_turn`. A dagger swings in less than a turn, so its
      # rate is above its mean. A long sword swings in more, so its rate is
      # below.
      #
      # A bot choosing which weapon to fight with wants this one. One
      # choosing which to throw wants `#damage_average`, because a throw is
      # one blow. An unidentified item gives the rate of `Item#seeming`.
      getter damage_per_turn : Float64?

      # What it takes off an attack against whoever wears it. `nil` short of
      # a kind the character knows, and `nil` for anything that is not
      # armor.
      #
      # `Item#ac`, rounded. Level, quality and condition are in it and it is
      # never below zero. An unidentified item gives the AC of
      # `Item#seeming`.
      getter armor : Int32?

      # How many uses a wand has left. `nil` for anything else.
      getter charges : Int32?

      # Whether the character knows this item's rolled stats.
      #
      # False short of `Regard::Everything`, for a kind the character does
      # not know, and for an item not yet identified. While it is false,
      # every stat field from `#level` to `#deflect` is `nil`, and
      # `#affixes` names the obvious affixes with no value.
      getter? stats_known : Bool = false

      # Its item level and its quality. Quality is a `Ratio`, from -1 to 1.
      #
      # These and the stats after them are `nil` for anything that is not a
      # weapon, ammunition, a thrown thing or armor.
      getter level : Int32? = nil
      getter quality : Ratio? = nil

      # What it adds to an attack made with it.
      getter to_hit : Fixed? = nil
      getter crit : Chance? = nil

      # The least and the most one blow, shot or throw of it does, and its
      # mean. `nil` as well for anything with no span, such as a bow.
      getter damage_low : Fixed? = nil
      getter damage_high : Fixed? = nil
      getter damage_average_fixed : Fixed? = nil

      # What it does in one turn of the world, as `#damage_per_turn` gives it.
      getter damage_per_turn_fixed : Fixed? = nil

      # What it adds against an attack on whoever wears or holds it. AC is
      # the AC on the character, so a shield of another size has lost
      # `Item::MISFIT`.
      getter ac : Fixed? = nil
      getter dr : Fixed? = nil
      getter dodge : Chance? = nil
      getter parry : Chance? = nil
      getter deflect : Chance? = nil

      # Its affixes, the prefix first. Every one with its value once the
      # stats are known, and the obvious ones by name before. `nil` for an
      # item that cannot carry any and short of a kind the character knows.
      #
      # The stats above already hold what the affixes add.
      getter affixes : Array(Affixed)? = nil

      # Whether it is alight.
      getter? lit : Bool

      # Which letter it is carried under. `nil` for one on the floor.
      #
      # A string of one character. `Char` has no JSON writer, and
      # `Inventory::Slot` writes a letter as a string for the same reason.
      getter letter : String?

      # Which slot holds it. `nil` for one in the pack and one on the floor.
      getter slot : Slot?

      # Which square it lies on. `nil` for one the character carries.
      getter pos : {Int32, Int32}?

      # Which turn it was last seen on. `nil` for one in view now and one the
      # character carries.
      getter last_seen_turn : Int32?

      def initialize(@id : Int32, @name : String, @item_class : ItemClass,
                     @count : Int32, @regard : Regard, @identified : Bool,
                     @lit : Bool, @kind : ItemKind? = nil,
                     @appearance : String? = nil, @blessing : Blessing? = nil,
                     @condition : Condition? = nil,
                     @enchantment : Int32? = nil, @damage : Dice? = nil,
                     @damage_average : Float64? = nil,
                     @damage_per_turn : Float64? = nil,
                     @armor : Int32? = nil, @charges : Int32? = nil,
                     @letter : String? = nil, @slot : Slot? = nil,
                     @pos : {Int32, Int32}? = nil,
                     @last_seen_turn : Int32? = nil)
      end

      # Fills the stat fields from *item*, which the character has made out
      # as a kind they know.
      protected def measure(item : Item) : Nil
        @affixes = Seen.affixed item
        @stats_known = item.identified?
        return unless @stats_known && item.kind.sized?

        shown = item.shown
        span = shown.span
        @level = shown.level
        @quality = shown.quality
        @to_hit = shown.to_hit
        @crit = shown.crit
        @damage_low = span.try &.low
        @damage_high = span.try &.high
        @damage_average_fixed = span.try &.mean
        @damage_per_turn_fixed = shown.per_turn if span
        @ac = shown.ac Player::SIZE
        @dr = shown.dr
        @dodge = shown.dodge
        @parry = shown.parry
        @deflect = shown.deflect
      end

      # The affixes of *item* the character can see, or `nil` for an item
      # that cannot carry any.
      def self.affixed(item : Item) : Array(Affixed)?
        return unless Affixes.carries? item.kind

        known = item.identified?
        item.shown_affixes.map { |affix| Affixed.of item, affix, known }
      end

      # What the character has made out of *item*, at *regard*.
      def self.of(lore : Lore, item : Item, regard : Regard,
                  letter : String? = nil, slot : Slot? = nil,
                  pos : {Int32, Int32}? = nil,
                  last_seen_turn : Int32? = nil) : Seen
        unless regard.everything?
          return bare lore, item, regard, letter, slot, pos, last_seen_turn
        end

        kind = item.kind
        known = lore.known? kind
        hits = known ? Seen.hitting(item) : nil
        shown = item.seeming
        average, per_turn = hits ? Seen.rates(shown) : {nil, nil}

        found = new id: item.id,
          name: lore.name(item),
          item_class: kind.item_class,
          count: item.count,
          regard: regard,
          identified: known,
          lit: item.lit?,
          kind: known ? kind : nil,
          appearance: known ? nil : lore.appearance(kind),
          blessing: item.blessing_known? ? item.blessing : nil,
          condition: known ? item.condition : nil,
          enchantment: known && kind.sized? ? 0 : nil,
          damage: hits,
          damage_average: average,
          damage_per_turn: per_turn,
          armor: known ? Seen.guarding(shown) : nil,
          charges: item.charges,
          letter: letter,
          slot: slot,
          pos: pos,
          last_seen_turn: last_seen_turn
        found.measure item if known
        found
      end

      # What the character has made out of *item* from too far off to read
      # it.
      #
      # The class of the thing and how many there are. A kind nobody has to
      # find out is named as well, because a spear is a spear across a hall.
      # A potion, a wand and a scroll are a bottle, a stick and a sheet until
      # somebody stands near enough to read the label, so none of the three
      # is named here and neither is anything written on it.
      private def self.bare(lore : Lore, item : Item, regard : Regard,
                            letter : String?, slot : Slot?,
                            pos : {Int32, Int32}?,
                            last_seen_turn : Int32?) : Seen
        kind = item.kind
        plain = !kind.disguised?

        new id: item.id,
          name: lore.name(item, regard: regard),
          item_class: kind.item_class,
          count: item.count,
          regard: regard,
          identified: plain,
          lit: item.lit?,
          kind: plain ? kind : nil,
          letter: letter,
          slot: slot,
          pos: pos,
          last_seen_turn: last_seen_turn
      end

      # What *item* does to whatever it hits. `nil` for one that hits
      # nothing.
      #
      # A weapon swung by hand, a thrown thing and ammunition each throw
      # dice. Every other class throws none. `ItemKind#damage` answers for
      # all of them, so the class is what decides rather than the dice.
      def self.hitting(item : Item) : Dice?
        found = item.kind.item_class
        return unless found.melee? || found.thrown? || found.ammunition?

        item.damage
      end

      # What *item* takes off an attack against the character wearing it.
      # `nil` for one that is not armor.
      def self.guarding(item : Item) : Int32?
        return unless item.kind.item_class.armor?

        item.ac(Player::SIZE).rounded
      end

      # The mean of one blow of *item* and what it does in a turn, as
      # decimals.
      def self.rates(item : Item) : {Float64, Float64}
        mean = item.span.try(&.mean) || Fixed::ZERO
        {mean.value / Fixed::SCALE, item.per_turn.value / Fixed::SCALE}
      end
    end

    # One fitting standing on one square.
    #
    # A fixture is part of the room. It is never picked up and never moves,
    # so one list holds both the fittings in view and the ones the character
    # remembers. `#last_seen_turn` is `nil` for one in view.
    #
    # `Ui::MapPane` draws a fitting over the terrain, in view and remembered
    # both, and `Ui::Detail.about` writes its name and a sentence about it at
    # any distance. So nothing here depends on `Regard`.
    class Fitting
      include JSON::Serializable

      # Which square it stands on.
      getter pos : {Int32, Int32}

      # What sort of fitting it is.
      getter kind : FixtureKind

      # What the character calls it. `Fixture#label` writes it.
      getter name : String

      # Whether it is alight.
      getter? lit : Bool

      # Whether it is bolted to a wall.
      #
      # A bolted one throws its whole radius and one standing on its own foot
      # throws one square less. Which wall it is bolted to is not here.
      # `Ui::Detail` writes "An iron bracket on the wall" or "An iron stand"
      # and names no direction.
      getter? mounted : Bool

      # Which turn it was last seen on. `nil` for one in view now.
      getter last_seen_turn : Int32?

      def initialize(@pos : {Int32, Int32}, @kind : FixtureKind,
                     @name : String, @lit : Bool, @mounted : Bool,
                     @last_seen_turn : Int32? = nil)
      end

      # What the character has made out of *fitting* standing on *spot*.
      def self.of(fitting : Fixture, spot : {Int32, Int32},
                  last_seen_turn : Int32? = nil) : Fitting
        new pos: spot,
          kind: fitting.kind,
          name: fitting.label,
          lit: fitting.lit?,
          mounted: fitting.mounted?,
          last_seen_turn: last_seen_turn
      end
    end

    # One item the character remembers lying somewhere, while the list is
    # being built.
    private record Lying,
      spot : {Int32, Int32},
      item : Item,
      turn : Int32,
      regard : Regard

    # Which turn the run is on.
    getter turn : Int32

    # Which floor the character is on.
    getter floor : String

    # How deep that floor is. `nil` for a floor outside the dungeon's
    # numbering, such as the proving ground, and the key is then left out.
    # An observation written before this field existed reads back as `nil`.
    getter depth : Int32? = nil

    # The character.
    getter player : Character

    # The floor as the character remembers it, one string per row.
    #
    # Each square holds `Terrain#mark`, the character a floor file and a save
    # file write that terrain with. A square nobody has seen holds `UNKNOWN`.
    #
    # `Ui::MapPane` draws the same squares. It draws all three rocks as one
    # glyph and both floors as another, and tells them apart by color. This
    # keeps the terrain, so a bot tells a dirt floor from a stone one with no
    # color to read.
    getter map : Grid

    # Which squares are in view now, one string per row.
    #
    # `SHOWN` for a square the character can see, `HIDDEN` for one they
    # cannot. A square in the map and not here is remembered rather than
    # seen, and what is drawn on it may be out of date.
    getter visible : Grid

    # What the character carries, one entry per letter.
    getter inventory : Array(Seen)

    # Every creature the character can see, nearest first.
    getter monsters : Array(Creature)

    # Every item lying on a square the character can see, nearest first.
    #
    # Every item of every pile in view, and not the top one of each alone.
    # `Ui::NearbyPane` lists the same items.
    getter items : Array(Seen)

    # Every item of every pile the character remembers on a square out of
    # view, nearest first. A square's items come in the order `#items` gives
    # them, as they were when it was last seen.
    getter remembered_items : Array(Seen)

    # Every fitting the character can see or remembers, nearest first.
    #
    # A sconce is the light the floor comes with. `Game#lights` reads the
    # fittings before anything else, so where they stand and which of them
    # are alight is most of what decides what the character can see.
    getter fixtures : Array(Fitting)

    # The anchor of the chamber the character stands in. `nil` in a
    # corridor, in a doorway, and anywhere else no chamber holds, and the key
    # is then left out. `Chambers` says what a chamber is.
    getter chamber : {Int32, Int32}? = nil

    # Whether every square of that chamber and every square beside it has
    # been seen. `nil` where `#chamber` is.
    getter chamber_seen : Bool? = nil

    def initialize(@turn : Int32, @floor : String, @player : Character,
                   @map : Grid, @visible : Grid, @inventory : Array(Seen),
                   @monsters : Array(Creature), @items : Array(Seen),
                   @remembered_items : Array(Seen),
                   @fixtures : Array(Fitting), @depth : Int32? = nil,
                   @chamber : {Int32, Int32}? = nil,
                   @chamber_seen : Bool? = nil)
    end

    # What the character knows about *game* now.
    #
    # This works out what they can see once and builds every list from it.
    # `Game#item` and `Game#monster` walk the whole run on each call, so
    # nothing here looks an id up.
    #
    # `Game#sight` rather than `Game#look`. Nothing here writes to the run.
    #
    # `Player#knowledge?` rather than `Game#knowledge` for the same reason.
    # `Game#knowledge` puts an empty `Knowledge` in the character's table for
    # a floor they have not looked at yet, and that reaches the save and the
    # fingerprint. `Player#knowledge?` answers `nil` and stores nothing.
    def self.of(game : Game) : Observation
      of game, game.sight
    end

    # :ditto:, against a field of view that has already been worked out.
    #
    # Working out a field of view is most of what a turn on a large floor
    # costs. A caller that has just called `Game#look` holds the vision it
    # answered, and passing it here is one cast a turn rather than two.
    # `Game#monsters_in_sight` takes one the same way.
    def self.of(game : Game, seen : Vision) : Observation
      ground = game.floor
      known = game.player.knowledge?(ground.id) || Knowledge.new(ground.id)
      standing = known.chambers(ground.columns, ground.rows).at game.player.at

      new turn: game.turn,
        floor: ground.id,
        depth: World.depth(ground.id),
        player: Character.of(game.player, game.sustenance?, game.lore),
        map: Grid.new(ground.columns, ground.rows,
          known.to_map(ground, UNKNOWN)),
        visible: Grid.new(ground.columns, ground.rows,
          visible_rows(ground, seen)),
        inventory: carried(game),
        monsters: creatures(game, seen),
        items: litter(game, seen),
        remembered_items: recalled(game, known, seen),
        fixtures: fittings(game, known, seen),
        chamber: standing.try(&.anchor),
        chamber_seen: standing.try(&.seen?)
    end

    # The visible grid over *ground*, from *seen*.
    #
    # `Vision#each` yields the squares in view, so this touches those rather
    # than every square of the floor. A row with nothing in view is one
    # string, shared by every such row.
    private def self.visible_rows(ground : Floor, seen : Vision) : Array(String)
      lines = Array(Bytes?).new(ground.rows, nil)

      seen.each do |spot|
        next unless ground.contains? spot[0], spot[1]

        line = lines[spot[1]] ||= Bytes.new(ground.columns, HIDDEN.ord.to_u8)
        line[spot[0]] = SHOWN.ord.to_u8
      end

      dark = HIDDEN.to_s * ground.columns
      lines.map { |line| line ? String.new(line) : dark }
    end

    # What the character carries, one entry per letter.
    #
    # `Game#carried` counts everything under a letter as one stack, which is
    # what the sidebar writes. Twelve arrows and three more that differ only
    # in a hidden curse are fifteen arrows. The id is the first stack's.
    private def self.carried(game : Game) : Array(Seen)
      found = [] of Seen

      game.player.inventory.each do |letter, _|
        item = game.carried letter
        next unless item

        found << Seen.of(game.lore, item, Regard::Everything,
          letter: letter.to_s, slot: game.slot_of(letter))
      end

      found
    end

    # Every creature the character can see, nearest first.
    private def self.creatures(game : Game, seen : Vision) : Array(Creature)
      ground = game.floor
      here = game.player.at
      found = [] of Creature

      ground.each_monster do |_column, _row, creature|
        regard = game.regard_of creature, seen
        next unless regard.made_out?

        found << Creature.of(game, creature, regard)
      end

      found.sort_by! { |creature| order here, creature.pos }
    end

    # Every item lying on a square the character can see, nearest first.
    private def self.litter(game : Game, seen : Vision) : Array(Seen)
      ground = game.floor
      here = game.player.at
      spots = [] of {Int32, Int32}

      ground.each_pile do |column, row, _pile|
        spots << {column, row} if seen.includes? column, row
      end

      spots.sort_by! { |spot| order here, spot }
      found = [] of Seen

      spots.each do |spot|
        ground.items(spot[0], spot[1]).each do |item|
          regard = game.regard_of_item item, spot[0], spot[1], seen
          found << Seen.of(game.lore, item, regard, pos: spot)
        end
      end

      found
    end

    # Every item of every pile the character remembers on a square out of
    # view, nearest first.
    private def self.recalled(game : Game, known : Knowledge,
                              seen : Vision) : Array(Seen)
      here = game.player.at
      found = [] of Lying

      known.each_item do |column, row, memory|
        next if seen.includes? column, row

        memory.items.each do |remembered|
          next unless remembered.regard.made_out?

          found << Lying.new({column, row}, remembered.item, remembered.turn, remembered.regard)
        end
      end

      found.sort_by! { |lying| order here, lying.spot }
      found.map do |lying|
        Seen.of game.lore, lying.item, lying.regard,
          pos: lying.spot, last_seen_turn: lying.turn
      end
    end

    # Every fitting the character can see or remembers, nearest first.
    #
    # A fitting in view is what stands there now. One out of view is what the
    # character last saw, which says whether it was alight then and not
    # whether it is alight now. A fixture never moves, so the two never name
    # the same square twice.
    private def self.fittings(game : Game, known : Knowledge,
                              seen : Vision) : Array(Fitting)
      ground = game.floor
      here = game.player.at
      found = [] of Fitting

      ground.each_fixture do |column, row, fitting|
        next unless seen.includes? column, row

        found << Fitting.of(fitting, {column, row})
      end

      known.each_fixture do |column, row, memory|
        fitting = memory.fixture
        next unless fitting
        next if seen.includes? column, row

        found << Fitting.of(fitting, {column, row}, memory.turn)
      end

      found.sort_by! { |fitting| order here, fitting.pos }
    end

    # How far *there* is from *here*, and which of two equally far squares
    # comes first.
    #
    # The squared distance, then the row, then the column.
    # `Ui::NearbyPane.order` sorts its list the same way. The model does not
    # read `Ui`, so the rule is written in both.
    private def self.order(here : {Int32, Int32},
                           there : {Int32, Int32}) : {Int32, Int32, Int32}
      across = there[0] - here[0]
      down = there[1] - here[1]

      {across * across + down * down, there[1], there[0]}
    end

    def to_s(io : IO) : Nil
      io << "Observation(turn " << @turn << ' ' << @floor
      io << ' ' << @monsters.size << " seen)"
    end
  end
end
