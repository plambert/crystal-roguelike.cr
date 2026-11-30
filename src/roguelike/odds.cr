require "../roguelike"

module Roguelike
  # What a fight between the character and one creature would be like, as
  # far as the character can tell.
  #
  # `Ui::ExaminePane` writes it and `Observation` sends it, so both give the
  # same numbers. Every rate is a mean over the whole roll order, DR
  # included. A piece of gear on either side that is not identified counts
  # as an average one for the floor.
  struct Odds
    # The creature's defenses, as the character can be shown them.
    getter defense : Defense

    # How often the character's blow lands on the creature.
    getter lands : Chance

    # What the character does to it in a turn. `nil` while a stat the rate
    # reads is on the character's own unidentified gear.
    getter dps : Fixed?

    # How often the creature's blow lands on the character.
    getter lands_on_you : Chance

    # What it does to the character in a turn. `nil` while a piece the
    # character wears is unidentified.
    getter dps_on_you : Fixed?

    # Whether the character has identified the creature's gear.
    getter? exact : Bool

    # Whether the character has identified the weapon in their hand.
    getter? held_known : Bool

    # Whether the character has identified every piece they wear.
    getter? worn_known : Bool

    def initialize(@defense : Defense, @lands : Chance, @dps : Fixed?,
                   @lands_on_you : Chance, @dps_on_you : Fixed?,
                   @exact : Bool, @held_known : Bool, @worn_known : Bool)
    end

    # The odds of a fight between the character of *game* and *creature*.
    def self.of(game : Game, creature : Monster) : Odds
      player = game.player
      depth = game.depth
      held = player.wielded
      defense = creature.defense depth

      offense = player.offense held.try(&.shown(depth))
      rate = player.per_turn(defense, held.try(&.shown(depth))) if player.rate_known?

      against = player.defense depth
      blows = creature.offense seeming: depth
      worn = player.armor_known?
      taken = Combat.per_turn(blows, against, creature.swing(depth)) if worn

      new defense: defense,
        lands: Combat.land_chance(offense, defense),
        dps: rate,
        lands_on_you: Combat.land_chance(blows, against),
        dps_on_you: taken,
        exact: creature.gear_known?,
        held_known: held.nil? || !Player.swung?(held) || held.identified?,
        worn_known: worn
    end
  end
end
