require "../roguelike"

module Roguelike
  # Why a walk or a rest stopped.
  #
  # A walk takes one step at a time in one direction, and each step is a whole
  # turn, so every other creature on the floor acts between one step and the
  # next. `Game#run` checks these after each step and stops on the first one
  # that holds.
  #
  # A rest takes one turn at a time and never moves. `Game#linger` checks the
  # same list, less the two reasons that are about the square stepped onto.
  enum Halt
    # The square ahead cannot be walked onto. A wall, a shut door, or a
    # creature standing in the way.
    Blocked

    # A creature is in sight that was not in sight at the step before.
    Creature

    # The character's hit points changed.
    Hurt

    # Something was written to the log during the step.
    Told

    # The character stepped onto a door.
    Doorway

    # The character reached the square before one where the way divides,
    # with the opening diagonally ahead. A junction, a corridor opening into
    # a room, and an opening or a door in a wall they walk beside all do
    # this. `Game#coming` says when. Where the character could not see the
    # opening from that square, the walk stops on the square level with it.
    # A step off a length of corridor onto a square with more ways off it
    # does this, and so does a step that brings an opening level with them.
    # `Game#corridor?`
    # says what counts as a corridor, and `Game#opening?` what counts as an
    # opening.
    Branch

    # The run ended. The character was killed, or took a staircase.
    Over

    # The walk came back to a square it had stood on. An explore or a travel
    # answers it when it stands there again with nothing learned since,
    # because from there it would go round the same way forever, or when it
    # has taken as many steps as the floor has squares. A walk in one
    # direction answers it when following a corridor round its bends brings
    # it back to a square it has stood on. That is what makes every such walk
    # end, so it has no limit on its length. A rest answers it after
    # `Game::LONGEST` turns.
    Spent

    # The route ran out. The character is standing on the square they picked.
    # Only `Game#follow` and a travel answer this. A walk in a direction has
    # no end to reach.
    Arrived

    # Every square the character can reach has been seen. Only an explore
    # answers this.
    Explored

    # An item the character had not seen before came into sight. Only an
    # explore or a travel answers this. The person who set it going had not
    # seen the item when they did, so it is theirs to decide about.
    Item

    # The character's hit points are at their maximum. Only a rest answers
    # this, and it is what a rest is for.
    Healed

    # A creature the character can see is in sight. Only a rest answers this,
    # and only before its first turn. A creature that comes into sight during
    # a rest answers `Creature`.
    InSight

    # Squares are left to see, but none of them would show the character
    # anything by the light there is. No pile worth taking or item left to
    # read is left to walk to either. Only an explore answers this.
    Dark

    # Something attacked the character, hit or miss. Only an explore answers
    # this, and only when its settings ask for it.
    Attacked

    # The stairs down came into the character's knowledge. Only an explore
    # answers this, and only when its settings ask for it.
    Stairs

    # The waterskin is full.
    Filled

    # Thirst reached a new stage and explore did not drink for it. Only an
    # explore answers this. The line for the stage says why.
    Thirsty

    # Hunger reached a new stage and explore was not set to eat for it.
    # Only an explore answers this. The line for the stage says why.
    Hungry

    # Explore kept coming back to the same squares with nothing learned,
    # and still did after `Explore::Circling` turned it away from where it
    # was going. Only an explore answers this.
    Circling
  end

  # What one walk did.
  record Running, steps : Int32, halt : Halt do
    # Whether the character moved at all.
    #
    # A walk that stops on its first square answers false. `Play` follows the
    # camera only when this is true.
    def moved? : Bool
      @steps > 0
    end
  end
end
