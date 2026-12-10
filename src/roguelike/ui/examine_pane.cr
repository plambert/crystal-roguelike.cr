require "../../crystal-roguelike"

module Roguelike::Ui
  # What is on one square, written out in the "Look" section of the info
  # panel.
  #
  # This pane holds the last square it was pointed at. It does not blank
  # when the pointer moves off the map, because the pointer crosses the log
  # on its way to anywhere else.
  class ExaminePane
    # The section's title.
    HEADING = "Look"

    # What the pane says before anything has been looked at.
    NOTHING = "Point at the map, or press x."

    # What the pane says about a square the character has never seen.
    #
    # The pointer reaches any square of the floor. The readout must not, or
    # the whole map could be read with the mouse and the field of view would
    # be worth nothing.
    UNSEEN = "out of sight"

    # What the pane adds about a square the character remembers but cannot
    # see. What is there now may be something else.
    REMEMBERED = "remembered"

    # What the pane says about a shape against light behind it.
    MOVING = "something moving against the light"

    # What the pane calls a shut door with an iron spike in it.
    SPIKED = "spiked door"

    # The sentence under it.
    SPIKED_DETAIL = "a shut wooden door with an iron spike driven in"

    # The section the pane writes in. A collapsed header names what is on
    # the square.
    getter section : Widgets::Section

    # Where the readout points, in the floor's own coordinates.
    getter where : Widgets::Label

    # What is on that square.
    getter what : Widgets::Label

    # A sentence about it.
    getter detail : Widgets::Label

    # What a creature on the square is doing. Blank for a square with none.
    getter doing : Widgets::Label

    # What a creature on the square wields and wears. Hidden when it has
    # nothing readied.
    getter arms : Widgets::Label

    # What a fight with a creature on the square would be like. See
    # `.measure`. Hidden for a square with none, and when the pane has no
    # game to work it out from.
    getter sizing : Widgets::Label

    # What is lying on the square.
    getter litter : Widgets::Label

    # The names of what is lying on the square, one to an item, as `#litter`
    # writes them. Empty when nothing is listed.
    getter items : Array(String) = [] of String

    # What stands on the square or what the square is, when that is worth a
    # line of its own: a fixture, a door, a staircase or a fountain. Named with
    # its article, as the hover box writes it. `nil` for plain floor, rock, a
    # square never seen and a shape against the light.
    getter feature : String? = nil

    # The enemy the character sees on the square, as the hover box writes it:
    # its name with its article and what it is doing. `nil` for a square with
    # none in sight, and for a shape against the light.
    getter enemy : String? = nil

    # The hit points left and the most the enemy has, while it is hurt. `nil`
    # when there is no enemy in sight or it has lost none.
    getter wound : {Fixed, Fixed}? = nil

    # Whether the list of items is kept out of the pane. The hover box shows
    # it beside the pointer instead.
    getter? items_away : Bool = false

    def items_away=(away : Bool) : Bool
      @items_away = away
      place_litter
      away
    end

    # What the item search is looking for. Items whose names match it are
    # listed first. Empty while no search is open.
    property searching : String = ""

    # The selected profile controls the empty readout hint.
    getter control_scheme : Options::ControlScheme = Options::ControlScheme::Traditional

    def control_scheme=(scheme : Options::ControlScheme) : Options::ControlScheme
      @control_scheme = scheme
      @what.text = empty_hint if @where.text.empty?
      scheme
    end

    # What a shot at the square would do. Blank when nothing is being aimed.
    getter aim : Widgets::Label

    def initialize
      @where = Widgets::Label.new ""
      @what = Widgets::Label.new empty_hint
      @detail = Widgets::Label.new ""
      @doing = Widgets::Label.new ""
      @doing.hidden = true
      @doing.style = Style::DEFAULT.faint
      @arms = Widgets::Label.new ""
      @arms.hidden = true
      @sizing = Widgets::Label.new ""
      @sizing.hidden = true

      @litter = Widgets::Label.new ""
      @litter.hidden = true

      @aim = Widgets::Label.new ""
      @aim.hidden = true
      @aim.style = Style::DEFAULT.bold

      @where.style = Style::DEFAULT.faint
      @where.hidden = true

      @section = InfoPanel.section HEADING
      @section.body.add @where, @what, @detail, @doing, @arms, @sizing, @litter, @aim
      @section.summarize = -> { summary }
    end

    # What a collapsed header says. Empty until something has been looked
    # at.
    def summary : String
      @where.hidden? ? "" : @what.text
    end

    # Says what a shot at the square being pointed at would do. `nil` says
    # nothing at all.
    #
    # `#show` does not touch this row. The readout is pointed at a square
    # whether or not anything is being aimed, so whatever is aiming owns it.
    def aiming=(line : String?) : Nil
      @aim.text = line || ""
      @aim.hidden = line.nil?
    end

    # Says what is on *floor* at *x*, *y*.
    #
    # *lore* names whatever is lying there, because the name depends on what
    # the character has found out. *sight* says which squares the character
    # can see. A `nil` *sight* sees everything.
    #
    # *regard* says how well the character has made out each item lying
    # there. Anything short of `Regard::Everything` is named by its kind: "a
    # spear" rather than "a cursed -2 spear". With none every item is made
    # out, so a caller with no game behind it writes the whole name. A
    # remembered square names each item as well as it is remembered.
    #
    # *game* works out what a fight with a creature on the square would be
    # like. With none the pane leaves that out.
    def show(floor : Floor, x : Int32, y : Int32, lore : Lore? = nil,
             sight : Vision? = nil, knowledge : Knowledge? = nil,
             regard : Proc(Item, Regard)? = nil, game : Game? = nil) : Nil
      unsize
      unless sight.nil? || sight.includes?(x, y)
        shape = sight.backlit?(floor, x, y) ? floor.monster(x, y) : nil
        if shape
          outlined x, y, shape
          return
        end

        recalled floor, x, y, lore, knowledge.try &.[](x, y)
        return
      end

      terrain = floor.terrain x, y
      fitting = floor.fixture x, y
      creature = floor.monster x, y

      @where.text = "#{x}, #{y}"
      @where.hidden = false

      @doing.hidden = creature.nil?
      armed = creature.try { |held| ExaminePane.gear held, lore }
      @arms.text = armed || ""
      @arms.hidden = armed.nil?

      @enemy = nil
      @wound = nil
      if creature
        doing = floor.doing creature
        @what.text = creature.label
        @what.style = Palette[creature].style
        @detail.text = creature.description
        @doing.text = "It is #{doing}."
        @enemy = "#{Lore.article creature.label} #{creature.label}, #{doing}"
        @wound = {creature.hit_points, creature.max_hit_points} if creature.hurt?
        game.try { |playing| sized ExaminePane.measure(playing, creature) }
      elsif fitting
        @what.text = fitting.label
        @what.style = Palette[fitting].style
        @detail.text = fitting.description
      elsif terrain.closed_door? && floor.spiked?(x, y)
        @what.text = SPIKED
        @what.style = Palette.spiked.style
        @detail.text = SPIKED_DETAIL
      else
        @what.text = terrain.label
        @what.style = Palette[terrain].style
        @detail.text = terrain.description
      end

      @feature = ExaminePane.feature fitting, terrain, floor.spiked?(x, y)
      pile = floor.items x, y
      list pile.map { |item| {item, regard.try(&.call item) || Regard::Everything} }, lore
    end

    # Says that *creature* is a shape and no more.
    #
    # Its size, because that is what somebody makes out. Not its name and not
    # what it is doing: a shape against light says neither.
    private def outlined(x : Int32, y : Int32, creature : Monster) : Nil
      @where.text = "#{x}, #{y}"
      @where.hidden = false
      @what.text = creature.kind.size.label
      @what.style = Palette.shape(creature.kind.size).style
      @detail.text = MOVING
      @doing.text = ""
      @doing.hidden = true
      @arms.text = ""
      @arms.hidden = true
      @feature = nil
      @enemy = nil
      @wound = nil
      unlist
    end

    # Says what *x*, *y* looked like when it was last seen, or that it has
    # never been seen.
    private def recalled(floor : Floor, x : Int32, y : Int32, lore : Lore?,
                         memory : Memory?) : Nil
      @where.text = "#{x}, #{y}"
      @where.hidden = false
      @doing.text = ""
      @doing.hidden = true
      @arms.text = ""
      @arms.hidden = true
      @feature = nil
      @enemy = nil
      @wound = nil
      unlist

      unless memory
        @what.text = UNSEEN
        @what.style = Style::DEFAULT.faint
        @detail.text = ""
        return
      end

      fitting = memory.fixture
      @what.text = fitting ? fitting.label : remembered_terrain(memory)
      @what.style = Style::DEFAULT.faint
      @detail.text = REMEMBERED
      @feature = ExaminePane.feature fitting, memory.terrain, memory.spiked?

      pile = memory.items.map { |remembered| {remembered.item, remembered.regard} }
      return if pile.empty?

      if lore
        list pile, lore
      else
        @items = ["something"]
        @litter.text = "Here: something"
        place_litter
      end
    end

    # What a remembered square's terrain is called.
    private def remembered_terrain(memory : Memory) : String
      return SPIKED if memory.spiked? && memory.terrain.closed_door?

      memory.terrain.label
    end

    # Writes what is lying on a square, each item named as well as it was
    # made out.
    private def list(pile : Array({Item, Regard}), lore : Lore?) : Nil
      @items = if pile.empty?
                 [] of String
               elsif lore
                 named = pile.map { |item, regard| lore.name(item, regard: regard, numbers: true).as(String) }
                 ItemSearch.matches_first named, @searching
               else
                 ["#{pile.size} things"]
               end
      @litter.text = @items.empty? ? "" : "Here: #{@items.join ", "}"
      place_litter
    end

    # Writes that nothing is lying on the square.
    private def unlist : Nil
      @items = [] of String
      @litter.text = ""
      place_litter
    end

    # Shows the list of items, unless there is none or it is kept away.
    private def place_litter : Nil
      @litter.hidden = @items.empty? || @items_away
    end

    # A sentence saying what *creature* wields and wears, or `nil` when it
    # has nothing readied.
    #
    # *lore* names each item. With no lore an item is named by its kind.
    def self.gear(creature : Monster, lore : Lore?) : String?
      named = ->(item : Item) { lore ? lore.name(item, numbers: true) : Lore.bare_noun(item) }
      clauses = [] of String

      creature.wielded.try { |item| clauses << "wields #{named.call item}" }
      held = creature.ranged_weapon || creature.wand
      held.try { |item| clauses << "holds #{named.call item}" }
      creature.in_slot(Roguelike::Slot::Quiver).try { |item| clauses << "has #{named.call item} to shoot" }
      worn = creature.worn
      clauses << "wears #{Lore.listing worn.map(&named)}" unless worn.empty?
      return if clauses.empty?

      "It #{Lore.listing clauses}."
    end

    # What a fight with *creature* would be like, in three lines: its
    # defenses, how often the character lands and for how much in a turn,
    # and the same for the creature.
    #
    #     AC 9.0, parry 12.0%
    #     you land 53.7% for 2.11 dps
    #     it lands 41.0% on you for 1.92 dps
    #
    # Every figure is a mean over the whole roll order, DR included. A
    # piece of gear on either side that is not identified counts as an
    # average one for the floor, and the figures that read it say "about".
    # A rate that reads the character's own unidentified gear is left out.
    def self.measure(game : Game, creature : Monster) : Array(String)
      odds = Odds.of game, creature
      theirs = odds.exact?
      mine = theirs && odds.held_known?
      worn = theirs && odds.worn_known?

      [
        "#{theirs ? "" : "about "}#{guarded odds.defense}",
        "you land #{chance odds.lands, mine}#{per_turn odds.dps, mine}",
        "it lands #{chance odds.lands_on_you, worn} on you#{per_turn odds.dps_on_you, worn}",
      ]
    end

    # The defenses a creature brings, as in "AC 9.0, parry 12.0%". AC is
    # always there. DR, dodge, parry and deflect are left out at zero.
    def self.guarded(defense : Defense) : String
      found = ["AC #{defense.ac}"]
      found << "DR #{defense.dr}" unless defense.dr.zero?
      found << "dodge #{defense.dodge}" unless defense.dodge.zero?
      found << "parry #{defense.parry}" unless defense.parry.zero?
      found << "deflect #{defense.deflect}" unless defense.deflect.zero?
      found.join ", "
    end

    # *chance* to one place, or as "about" and a whole percentage when it
    # is not *exact*.
    private def self.chance(chance : Chance, exact : Bool) : String
      return chance.to_s if exact

      "about #{FixedPoint.divide chance.value.to_i64, 100_i64}%"
    end

    # " for 2.11 dps", or " for about 2.1 dps" when *rate* is not *exact*.
    # Empty when there is no rate to show.
    private def self.per_turn(rate : Fixed?, exact : Bool) : String
      return "" unless rate
      return " for #{Detail.dps rate} dps" if exact

      " for about #{rate.clamp_positive} dps"
    end

    # The feature line for a square holding *fitting* on *terrain*, or `nil`
    # when there is nothing to name. *spiked* says a shut door there has a
    # spike in it.
    def self.feature(fitting : Fixture?, terrain : Terrain, spiked : Bool) : String?
      label = if fitting
                fitting.label
              elsif terrain.closed_door? && spiked
                SPIKED
              elsif terrain.door? || terrain.stairs? || terrain.fountain?
                terrain.label
              end
      return unless label

      "#{Lore.article label} #{label}"
    end

    # Writes *lines* in the row about a fight.
    private def sized(lines : Array(String)) : Nil
      @sizing.text = lines.join '\n'
      @sizing.hidden = false
    end

    # Takes the row about a fight away.
    private def unsize : Nil
      @sizing.text = ""
      @sizing.hidden = true
    end

    # Puts the pane back to the state before anything was looked at.
    def clear : Nil
      unsize
      @where.text = ""
      # An empty label still takes a row. A blank row under the rule reads as
      # something missing. A hidden label takes no row.
      @where.hidden = true
      @what.text = empty_hint
      @what.style = nil
      @detail.text = ""
      @doing.text = ""
      @doing.hidden = true
      @arms.text = ""
      @arms.hidden = true
      @feature = nil
      @enemy = nil
      @wound = nil
      unlist
      self.aiming = nil
    end

    private def empty_hint : String
      if @control_scheme.modern?
        "Point at the map, or choose Examine from the action catalog."
      else
        NOTHING
      end
    end
  end
end
