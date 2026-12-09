require "json"
require "../roguelike"

module Roguelike
  # One thing that happened, as a value.
  #
  # Every point in `Game` that writes a line to the message log builds one of
  # these beside it. The line is English for a person. The event is the same
  # fact in fields, for a bot and for a replay log. `Game#events` holds the
  # ones the last `Game#perform` produced, oldest first.
  #
  # An event serializes with a `kind` field naming what happened, the way an
  # `Action` serializes with a `t` field.
  #
  # An event holds nothing the character cannot know. The line beside it is
  # the bound. An event may carry what its line says. It leaves out what its
  # line leaves out. A creature the character cannot see is named by neither.
  # A creature's exact hit points are in neither. The character's own are in
  # `StatChanged`, since the status line shows them. A potion the character
  # has not made out gives its appearance in both.
  #
  # An item or a creature is named by its id, which `Game#item` and
  # `Game#monster` read back. An inventory letter and a pile index are not
  # ids. Both move between things. A field named `who`, `target` or `attacker`
  # is `nil` for the character, who has no id.
  abstract class Event
    include JSON::Serializable

    use_json_discriminator "kind", {
      "achieved"       => Achieved,
      "anointed"       => Anointed,
      "ate"            => Ate,
      "attack"         => Attack,
      "blessing_known" => BlessingKnown,
      "blocked"        => Blocked,
      "climbed"        => Climbed,
      "bolt_stopped"   => BoltStopped,
      "butchered"      => Butchered,
      "cannibal"       => Cannibal,
      "corpse_left"    => CorpseLeft,
      "corpse_rotted"  => CorpseRotted,
      "cracked"        => Cracked,
      "destroyed"      => Destroyed,
      "detected"       => Detected,
      "door"           => Door,
      "door_broken"    => DoorBroken,
      "door_struck"    => DoorStruck,
      "drank"          => Drank,
      "dropped"        => Dropped,
      "fizzled"        => Fizzled,
      "fled"           => Fled,
      "food_spoiled"   => FoodSpoiled,
      "flanked"        => Flanked,
      "floor_lit"      => FloorLit,
      "floor_mapped"   => FloorMapped,
      "gold"           => Gold,
      "grasped"        => Grasped,
      "ground"         => Ground,
      "healed"         => Healed,
      "heard"          => Heard,
      "hunger_stage"   => Hunger,
      "identified"     => Identified,
      "identified_all" => IdentifiedAll,
      "interrupted"    => Interrupted,
      "kindled"        => Kindled,
      "launched"       => Launched,
      "learned"        => Learned,
      "level_up"       => LevelUp,
      "lights_out"     => LightsOut,
      "looming"        => Looming,
      "loosed"         => Loosed,
      "marked"         => Marked,
      "measured"       => Measured,
      "noticed"        => Noticed,
      "over"           => Over,
      "picked_up"      => PickedUp,
      "pile"           => Pile,
      "readied"        => Readied,
      "refilled"       => Refilled,
      "rearmed"        => Rearmed,
      "refused"        => Refused,
      "riposte"        => Riposte,
      "removed"        => Removed,
      "repaired"       => Repaired,
      "resized"        => Resized,
      "scroll_kept"    => ScrollKept,
      "shot"           => Shot,
      "slain"          => Slain,
      "spiked"         => Spiked,
      "restacked"      => Restacked,
      "spilled"        => Spilled,
      "split"          => Split,
      "stat_changed"   => StatChanged,
      "stats"          => Stats,
      "stirred"        => Stirred,
      "status_end"     => StatusEnd,
      "status_start"   => StatusStart,
      "stopped"        => Stopped,
      "teleported"     => Teleported,
      "thirst_stage"   => Thirst,
      "uncursed"       => Uncursed,
      "used"           => Used,
      "waited"         => Waited,
      "weakened"       => Weakened,
      "welded"         => Welded,
    }

    # The line written beside this event.
    #
    # `Game#say` fills it in. It is for a person reading a log. A client reads
    # the fields, and the text is optional.
    property text : String? = nil

    # What happened, as the discriminator names it.
    abstract def kind : String

    # What the game knows about this event beyond what the character does.
    #
    # It is not part of the event's own JSON, so a bot reading `Game#events`
    # sees only what the character knows. `Events::Writer` writes it into the
    # events file beside the event's fields.
    @[JSON::Field(ignore: true)]
    property facts : Events::Facts? = nil

    # One thing, as the character would name it.
    record Thing, item : Int32, name : String do
      include JSON::Serializable
    end

    # One thing and the square it lies on.
    record Found, item : Int32, name : String, at : {Int32, Int32} do
      include JSON::Serializable
    end

    # What the character is standing on, when it is worth a line.
    class Ground < Event
      getter kind : String = "ground"

      getter at : {Int32, Int32}
      getter terrain : String

      def initialize(@at : {Int32, Int32}, @terrain : String)
      end
    end

    # What is lying on the square the character has walked onto.
    #
    # The whole pile, whether the line named one thing or counted several.
    # The character is standing on it, so they can pick any of it up.
    class Pile < Event
      getter kind : String = "pile"

      getter at : {Int32, Int32}
      getter things : Array(Thing)

      def initialize(@at : {Int32, Int32}, @things : Array(Thing))
      end
    end

    # A step that did not happen.
    #
    # *terrain* is what stood in the way, when it was the floor itself.
    # *creature* is what stood in the way, when the character could see it.
    # Both `nil` with *unseen* true means the character walked into something
    # and does not know what.
    class Blocked < Event
      getter kind : String = "blocked"

      @[JSON::Field(converter: Roguelike::Action::Compass)]
      getter dir : Direction

      getter terrain : String?
      getter creature : Int32?
      getter? unseen : Bool

      def initialize(@dir : Direction, @terrain : String? = nil,
                     @creature : Int32? = nil, @unseen : Bool = false)
      end
    end

    # A door opened or shut.
    #
    # *by* is the creature that opened it, when the character saw it done.
    # *unseen* says a creature the character could not see opened it. Both
    # are unset for the character.
    class Door < Event
      getter kind : String = "door"

      getter at : {Int32, Int32}
      getter? open : Bool
      getter by : Int32?
      getter? unseen : Bool = false

      def initialize(@at : {Int32, Int32}, @open : Bool, @by : Int32? = nil,
                     @unseen : Bool = false)
      end
    end

    # A blow landed on the shut door at *at*.
    #
    # *damage* is what it took off. A door's hit points are on the screen,
    # so the event may carry them. *by* is the creature that struck it when
    # the character can see it. *unseen* says a creature they cannot see
    # struck it. Neither is set for the character's own blow.
    class DoorStruck < Event
      getter kind : String = "door_struck"

      getter at : {Int32, Int32}
      getter damage : Int32
      getter by : Int32?
      getter? unseen : Bool = false

      def initialize(@at : {Int32, Int32}, @damage : Int32, @by : Int32? = nil,
                     @unseen : Bool = false)
      end
    end

    # The door at *at* broke. The square is a broken doorway now.
    #
    # *by* and *unseen* say who broke it, as they do for `DoorStruck`.
    class DoorBroken < Event
      getter kind : String = "door_broken"

      getter at : {Int32, Int32}
      getter by : Int32?
      getter? unseen : Bool = false

      def initialize(@at : {Int32, Int32}, @by : Int32? = nil, @unseen : Bool = false)
      end
    end

    # An iron spike driven into the door at *at*, or pulled out of it.
    class Spiked < Event
      getter kind : String = "spiked"

      getter at : {Int32, Int32}
      getter? driven : Bool

      def initialize(@at : {Int32, Int32}, @driven : Bool)
      end
    end

    # One blow, landed or missed.
    #
    # *attacker* and *target* are `nil` for the character. *with* names what
    # struck. It is the readied weapon for a swing and the arrow or the bolt
    # for a shot. It is `nil` for a creature's own claws and for bare hands.
    #
    # *damage* is what the blow took off. It is `nil` for a miss. How much
    # the target has left is not here. A creature's hit points are hidden.
    class Attack < Event
      getter kind : String = "attack"

      getter attacker : Int32?
      getter target : Int32?
      getter? hit : Bool
      getter damage : Int32?
      getter with : String?

      # True when the swing had a second attacker across the target. `nil`
      # otherwise, so an ordinary swing writes what it wrote before.
      getter flanking : Bool?

      # True when the target parried the blow. `nil` otherwise.
      getter parried : Bool?

      # True when the target dodged the attack. `nil` otherwise.
      getter dodged : Bool?

      # True when the target deflected the missile. `nil` otherwise.
      getter deflected : Bool?

      # True when the attack failed and the lucky roll turned it into a
      # hit. `nil` otherwise.
      getter lucky : Bool?

      # True when the hit was a crit. `nil` otherwise.
      getter crit : Bool?

      def initialize(@hit : Bool, @attacker : Int32? = nil,
                     @target : Int32? = nil, @damage : Int32? = nil,
                     @with : String? = nil, flanking : Bool = false,
                     parried : Bool = false, dodged : Bool = false,
                     deflected : Bool = false, lucky : Bool = false,
                     crit : Bool = false)
        @flanking = true if flanking
        @parried = true if parried
        @dodged = true if dodged
        @deflected = true if deflected
        @lucky = true if lucky
        @crit = true if crit
      end

      # An attack that *blow* settled, with the outcome it rolled.
      #
      # An attack that failed says why: parried, dodged or deflected, and a
      # plain miss for neither. A hit says whether it was lucky and whether
      # it was a crit.
      def self.of(blow : Strike, attacker : Int32? = nil, target : Int32? = nil,
                  with held : String? = nil, flanking : Bool = false) : Attack
        landed = blow.landed?
        outcome = blow.outcome
        new landed, attacker: attacker, target: target,
          damage: landed ? blow.damage.rounded : nil, with: held, flanking: flanking,
          parried: !landed && outcome.parried?, dodged: !landed && outcome.dodged?,
          deflected: !landed && outcome.deflected?, lucky: blow.lucky?, crit: blow.crit?
      end
    end

    # What a parry did to the attacker whose blow it turned.
    #
    # *by* parried and *target* took the effect, each `nil` for the
    # character. *with* is what parried, such as "shield". *damage* is what
    # the attacker took, `nil` for none. *stun* is true when the attacker
    # lost a turn.
    class Riposte < Event
      getter kind : String = "riposte"

      getter by : Int32?
      getter target : Int32?
      getter with : String
      getter damage : Int32?
      getter stun : Bool?

      def initialize(@with : String, @by : Int32? = nil, @target : Int32? = nil,
                     @damage : Int32? = nil, stun : Bool = false)
        @stun = true if stun
      end
    end

    # The first time in a run the character has attackers on opposite
    # sides.
    class Flanked < Event
      getter kind : String = "flanked"

      def initialize
      end
    end

    # A creature that budded off a copy of itself beside it.
    class Split < Event
      getter kind : String = "split"

      getter creature : Int32
      getter copy : Int32

      def initialize(@creature : Int32, @copy : Int32)
      end
    end

    # A creature the character killed.
    class Slain < Event
      getter kind : String = "slain"

      getter creature : Int32
      getter species : String

      def initialize(@creature : Int32, @species : String)
      end
    end

    # The end of the run.
    #
    # *killer* and *killer_species* name what killed the character. Both are
    # `nil` for a run that ended any other way. *cause* names hunger or
    # thirst for a character who wasted away, and is `nil` otherwise.
    class Over < Event
      getter kind : String = "over"

      getter outcome : Outcome
      getter killer : Int32?
      getter killer_species : String?
      getter cause : Sustenance::Death?

      def initialize(@outcome : Outcome, @killer : Int32? = nil,
                     @killer_species : String? = nil,
                     @cause : Sustenance::Death? = nil)
      end
    end

    # The character's hunger moved from one stage to another.
    class Hunger < Event
      getter kind : String = "hunger_stage"

      getter stage : Sustenance::HungerStage
      getter from : Sustenance::HungerStage

      def initialize(@stage : Sustenance::HungerStage,
                     @from : Sustenance::HungerStage)
      end
    end

    # The character's thirst moved from one stage to another.
    class Thirst < Event
      getter kind : String = "thirst_stage"

      getter stage : Sustenance::ThirstStage
      getter from : Sustenance::ThirstStage

      def initialize(@stage : Sustenance::ThirstStage,
                     @from : Sustenance::ThirstStage)
      end
    end

    # The character reached a new experience level.
    class LevelUp < Event
      getter kind : String = "level_up"

      getter level : Int32

      def initialize(@level : Int32)
      end
    end

    # A rule that would not take the action.
    #
    # The action is named in the request. This carries why it was refused and
    # what the refusal was about.
    class Refused < Event
      # Why a rule would not take the action.
      enum Reason
        # Nothing readied to shoot with.
        NothingReadied

        # The quiver is empty.
        QuiverEmpty

        # What is in the quiver does not fit what is readied.
        WrongAmmunition

        # There is not enough light to read by.
        TooDark

        # A curse holds the item in its slot.
        Cursed

        # The item is worn, and comes off before it goes anywhere.
        Worn

        # The pack is full.
        PackFull

        # The item does not burn.
        NotALight

        # The item is not a weapon.
        NotAWeapon

        # The item is not armor.
        NotArmor

        # The item is not a wand.
        NotAWand

        # The item is not of the class the verb takes.
        WrongKind

        # The wand is cracked.
        WandCracked

        # A cursed wand needs a free hand, and both are held.
        HandsFull

        # Something is already in the slot.
        SlotFilled

        # The slot is empty.
        SlotEmpty

        # There is no door that way.
        NoDoor

        # A creature stands in the doorway.
        DoorwayCreature

        # Something is lying in the doorway.
        DoorwayItems

        # The door is spiked shut from the other side.
        SpikedShut

        # The door already has a spike in it.
        AlreadySpiked

        # Breaking a door down needs a weapon.
        BareHands

        # The door opens, so there is nothing to break down.
        DoorOpens

        # The armor was made for somebody of another size.
        WrongSize

        # Nothing carried has anything left for a scroll of identify to name.
        NothingUnknown

        # There is no fountain underfoot.
        NoFountain

        # The waterskin is already full.
        SkinFull

        # The character is not thirsty enough to drink.
        NotThirsty

        # The waterskin holds no water.
        SkinEmpty

        # The food bag has no room for it.
        BagFull

        # Nothing eats it.
        NotEdible

        # The character is too full to eat.
        Full

        # It is too big for the food bag. Nothing sends it, because picking
        # up a corpse cuts it.
        TooBig

        # The corpse has gone too far to cut up.
        TooOld

        # The corpse was a goblin, an orc or another humanoid, and nobody
        # cuts one up.
        NotButchered

        # The character is not starving, and only a starving character eats
        # a corpse where it lies.
        NotStarving

        # The food bag has room for only some of the meat a corpse cuts
        # into. `Action::Cut` cuts it anyway.
        BagShort
      end

      getter kind : String = "refused"

      getter reason : Reason
      getter item : Int32?
      getter name : String?
      getter creature : Int32?

      def initialize(@reason : Reason, @item : Int32? = nil,
                     @name : String? = nil, @creature : Int32? = nil)
      end
    end

    # Something the character sent across the floor.
    #
    # *thrown* false is a shot from a readied ranged weapon. *at* is the
    # square it was aimed at rather than the square it stopped on.
    class Loosed < Event
      getter kind : String = "loosed"

      getter item : Int32
      getter name : String
      getter at : {Int32, Int32}
      getter? thrown : Bool

      def initialize(@item : Int32, @name : String, @at : {Int32, Int32},
                     @thrown : Bool)
      end
    end

    # Something a creature shot at the character.
    #
    # *shooter* is `nil` when the character could not make out who shot.
    # *from* is the way the shot came from, such as "north-east".
    class Shot < Event
      getter kind : String = "shot"

      getter shooter : Int32?
      getter name : String
      getter from : String

      def initialize(@name : String, @from : String, @shooter : Int32? = nil)
      end
    end

    # Something the character took off the floor.
    class PickedUp < Event
      getter kind : String = "picked_up"

      getter item : Int32
      getter name : String

      def initialize(@item : Int32, @name : String)
      end
    end

    # Everything under one letter, put on the floor.
    class Dropped < Event
      getter kind : String = "dropped"

      getter items : Array(Int32)
      getter name : String

      def initialize(@items : Array(Int32), @name : String)
      end
    end

    # Piles in the pack that became one, now that they match.
    #
    # Each pair is the id that stays and the id that was put into it. An id
    # in `gone` names nothing afterward, the way a pile merged at pickup
    # does not.
    class Restacked < Event
      getter kind : String = "restacked"

      getter kept : Array(Int32)
      getter gone : Array(Int32)

      def initialize(@kept : Array(Int32), @gone : Array(Int32))
      end
    end

    # What the pack had no letter left for, put on the floor.
    class Spilled < Event
      getter kind : String = "spilled"

      getter items : Array(Int32)

      def initialize(@items : Array(Int32))
      end
    end

    # Gold the character gained or lost.
    class Gold < Event
      # What happened to it.
      enum Change
        # Taken off the floor.
        Taken

        # Brought to the character by a scroll.
        Gathered

        # Put on the floor.
        Dropped

        # Crumbled by a scroll.
        Ruined
      end

      getter kind : String = "gold"

      getter change : Change
      getter amount : Int32
      getter piles : Int32?

      def initialize(@change : Change, @amount : Int32, @piles : Int32? = nil)
      end
    end

    # Something the character used up or zapped.
    #
    # *spent* true is a wand with no charge left. The turn goes either way.
    class Used < Event
      # What the character did with it.
      enum Verb
        Drink
        Read
        Zap
        Rub
      end

      getter kind : String = "used"

      getter item : Int32
      getter name : String
      getter verb : Verb
      getter? spent : Bool

      def initialize(@item : Int32, @name : String, @verb : Verb,
                     @spent : Bool = false)
      end
    end

    # One item a scroll of identify has named.
    #
    # *appearance* is what its kind looks like. *news* false means the
    # character already knew all of it.
    class Identified < Event
      getter kind : String = "identified"

      getter name : String
      getter appearance : String?
      getter? news : Bool

      def initialize(@name : String, @appearance : String? = nil,
                     @news : Bool = true)
      end
    end

    # A disguised kind the character has found out.
    #
    # It holds for every item of that appearance, this one and the next.
    # *name* is one of the kind by its true name, and *appearance* is what
    # the kind looks like. A run has at most one of these per kind.
    class Learned < Event
      getter kind : String = "learned"

      getter name : String
      getter appearance : String

      def initialize(@name : String, @appearance : String)
      end
    end

    # Everything carried named at once, by a blessed scroll of identify.
    #
    # *count* is how many letters had something left to learn.
    class IdentifiedAll < Event
      getter kind : String = "identified_all"

      getter count : Int32

      def initialize(@count : Int32)
      end
    end

    # A weapon or a piece of armor identified by use.
    #
    # *item* is its id and *name* what it is called now. *holder* is the
    # creature that holds it, and `nil` for the character's own.
    class Measured < Event
      getter kind : String = "measured"

      getter item : Int32
      getter name : String
      getter holder : Int32?

      def initialize(@item : Int32, @name : String, @holder : Int32? = nil)
      end
    end

    # A blessing or a curse the character has made out on one item.
    class BlessingKnown < Event
      getter kind : String = "blessing_known"

      getter item : Int32
      getter name : String
      getter blessing : String

      def initialize(@item : Int32, @name : String, @blessing : String)
      end
    end

    # A cursed wand that put itself in the character's hand.
    class Grasped < Event
      getter kind : String = "grasped"

      getter item : Int32
      getter name : String

      @[JSON::Field(converter: Roguelike::Action::Slots)]
      getter slot : Slot

      def initialize(@item : Int32, @name : String, @slot : Slot)
      end
    end

    # A curse that let go.
    class Uncursed < Event
      getter kind : String = "uncursed"

      getter item : Int32
      getter name : String

      def initialize(@item : Int32, @name : String)
      end
    end

    # Something that broke.
    class Cracked < Event
      getter kind : String = "cracked"

      getter item : Int32
      getter name : String

      def initialize(@item : Int32, @name : String)
      end
    end

    # What a status is.
    enum Status
      # Moving faster than usual.
      Hurried

      # Moving slower than usual.
      Dragging

      # Unable to see.
      Blind

      # The hunger stages, mildest first.
      Hungry
      Famished
      Starving

      # The thirst stages, mildest first.
      Thirsty
      Parched
      Dehydrated
      DyingOfThirst

      # Fed on meat, and quicker for it.
      WellFed

      # Fed on fruit. Thirst builds at half rate.
      Refreshed

      # Fed on nuts or cheese. A shot or a throw lands more often.
      SteadyAim

      # Fed on roots or herbs. A swing lands more often.
      SteadyHand

      # Sick from rotten food. Every blow and shot lands less often.
      Sick

      # Fed on a beast's liver. Wounds close faster.
      Mending

      # Fed on a bear's heart. A melee blow hits harder.
      Mighty

      # Fed on a snake's eyes. The squares nearby are seen in the dark.
      NightEyes

      # Fed on ant jelly. Quicker than a meal of meat makes anyone.
      Quickened
    end

    # A status that started.
    #
    # *who* is `nil` for the character. *again* true means it was already
    # running and was extended. How long it lasts is not here. The character
    # pane reads that from the timer itself.
    class StatusStart < Event
      getter kind : String = "status_start"

      getter who : Int32?
      getter status : Status
      getter? again : Bool

      def initialize(@status : Status, @who : Int32? = nil,
                     @again : Bool = false)
      end
    end

    # A status that ran out. *who* is `nil` for the character.
    class StatusEnd < Event
      getter kind : String = "status_end"

      getter who : Int32?
      getter status : Status

      def initialize(@status : Status, @who : Int32? = nil)
      end
    end

    # The creature *who* turned to run from the character.
    class Fled < Event
      getter kind : String = "fled"

      getter who : Int32

      def initialize(@who : Int32)
      end
    end

    # Hit points put back. *amount* zero is a draught that did nothing.
    class Healed < Event
      getter kind : String = "healed"

      getter who : Int32?
      getter amount : Int32

      def initialize(@amount : Int32, @who : Int32? = nil)
      end
    end

    # Something used that came to nothing.
    class Fizzled < Event
      # Why nothing came of it.
      enum Reason
        # The item does nothing at all.
        NoEffect

        # There was nothing where it was aimed.
        NoTarget

        # What it reached was already the way it would leave it.
        NothingToChange

        # It found nothing to write down.
        NothingFound

        # The dark it would make is already there.
        AlreadyDark

        # The character named nothing for it to work on.
        NoChoice
      end

      getter kind : String = "fizzled"

      getter reason : Reason
      getter item : Int32?
      getter name : String?

      def initialize(@reason : Reason, @item : Int32? = nil,
                     @name : String? = nil)
      end
    end

    # What a scroll of detection wrote down.
    class Detected < Event
      getter kind : String = "detected"

      getter found : Array(Found)

      def initialize(@found : Array(Found))
      end
    end

    # Something that no longer exists.
    class Destroyed < Event
      getter kind : String = "destroyed"

      getter item : Int32
      getter name : String

      def initialize(@item : Int32, @name : String)
      end
    end

    # Lights put out nearby.
    #
    # *doused* counts what was burning. *darkened* counts the squares that
    # were glowing on their own. *eaten* true means the scroll destroyed what
    # it put out.
    class LightsOut < Event
      getter kind : String = "lights_out"

      getter doused : Int32
      getter darkened : Int32
      getter? eaten : Bool

      def initialize(@doused : Int32, @darkened : Int32, @eaten : Bool)
      end
    end

    # A scroll that survived being read and went back in the pack.
    class ScrollKept < Event
      getter kind : String = "scroll_kept"

      getter item : Int32
      getter name : String

      def initialize(@item : Int32, @name : String)
      end
    end

    # The shape of the floor, written into what the character remembers.
    #
    # *tiles* counts the squares it added or confirmed. The event stream
    # calls this `tiles_revealed`. The squares themselves are in the
    # snapshot.
    class FloorMapped < Event
      getter kind : String = "floor_mapped"

      getter tiles : Int32

      def initialize(@tiles : Int32)
      end
    end

    # Squares made to glow for good.
    class FloorLit < Event
      getter kind : String = "floor_lit"

      getter squares : Int32

      def initialize(@squares : Int32)
      end
    end

    # A bolt that stopped against the floor rather than against a creature.
    class BoltStopped < Event
      getter kind : String = "bolt_stopped"

      getter at : {Int32, Int32}
      getter terrain : String

      def initialize(@at : {Int32, Int32}, @terrain : String)
      end
    end

    # The character took a staircase to another floor.
    #
    # *floor* is the id of the floor they arrived on, *depth* how deep it is
    # and *at* the square they stand on.
    class Climbed < Event
      getter kind : String = "climbed"

      getter floor : String
      getter depth : Int32
      getter at : {Int32, Int32}

      def initialize(@floor : String, @depth : Int32, @at : {Int32, Int32})
      end
    end

    # The character, moved somewhere else on the floor.
    class Teleported < Event
      getter kind : String = "teleported"

      getter at : {Int32, Int32}

      def initialize(@at : {Int32, Int32})
      end
    end

    # Something large is standing beside the character.
    #
    # It carries no id and no square. The line names neither, and the
    # character may be somewhere they cannot see it.
    class Looming < Event
      getter kind : String = "looming"

      def initialize
      end
    end

    # A guard woken by a shot threw itself at the character, far faster
    # than it walks.
    #
    # *creature* and *species* name it, when the character can see it. Both
    # are `nil` when the character only heard it.
    class Launched < Event
      getter kind : String = "launched"

      getter creature : Int32?
      getter species : String?

      def initialize(@creature : Int32? = nil, @species : String? = nil)
      end
    end

    # A band that has noticed the character.
    #
    # *creature* and *species* name the one that noticed, when the character
    # can see it. Both are `nil` when the character only heard it.
    class Noticed < Event
      getter kind : String = "noticed"

      getter creature : Int32?
      getter species : String?

      def initialize(@creature : Int32? = nil, @species : String? = nil)
      end
    end

    # How many things a scroll marked.
    class Marked < Event
      getter kind : String = "marked"

      getter count : Int32

      def initialize(@count : Int32)
      end
    end

    # What a scroll of blessing or of remove curse changed.
    #
    # *curse* true is a curse lifted. *curse* false is a blessing laid on.
    # *item* and *name* are set where one thing was changed.
    class Anointed < Event
      getter kind : String = "anointed"

      getter count : Int32
      getter? curse : Bool
      getter item : Int32?
      getter name : String?

      def initialize(@count : Int32, @curse : Bool, @item : Int32? = nil,
                     @name : String? = nil)
      end
    end

    # What a scroll of repair mended.
    class Repaired < Event
      getter kind : String = "repaired"

      getter count : Int32
      getter item : Int32?
      getter name : String?

      def initialize(@count : Int32, @item : Int32? = nil,
                     @name : String? = nil)
      end
    end

    # A piece of armor an oil of resizing cut for the character.
    #
    # *from* is the size it was cut for before.
    class Resized < Event
      getter kind : String = "resized"

      getter item : Int32
      getter name : String
      getter from : Size

      def initialize(@item : Int32, @name : String, @from : Size)
      end
    end

    # Something lit or put out.
    #
    # *item* names a carried light. *at* names a sconce by the square it
    # stands on. Exactly one of the two is set.
    class Kindled < Event
      getter kind : String = "kindled"

      getter item : Int32?
      getter at : {Int32, Int32}?
      getter name : String
      getter? lit : Bool

      def initialize(@name : String, @lit : Bool, @item : Int32? = nil,
                     @at : {Int32, Int32}? = nil)
      end
    end

    # Something put into a slot.
    class Readied < Event
      getter kind : String = "readied"

      @[JSON::Field(converter: Roguelike::Action::Slots)]
      getter slot : Slot

      getter item : Int32
      getter name : String

      def initialize(@slot : Slot, @item : Int32, @name : String)
      end
    end

    # A creature the character can see took up a weapon, armor or a wand.
    #
    # *who* is the creature. *dropped* is what it put down to make room, and
    # `nil` when the slot was empty.
    class Rearmed < Event
      getter kind : String = "rearmed"

      getter who : Int32
      getter item : Int32
      getter name : String
      getter dropped : Int32?
      getter dropped_name : String?

      def initialize(@who : Int32, @item : Int32, @name : String,
                     @dropped : Int32? = nil, @dropped_name : String? = nil)
      end
    end

    # A cursed thing that would not come off again.
    class Welded < Event
      getter kind : String = "welded"

      getter item : Int32
      getter name : String

      def initialize(@item : Int32, @name : String)
      end
    end

    # Something taken out of a slot.
    class Removed < Event
      getter kind : String = "removed"

      @[JSON::Field(converter: Roguelike::Action::Slots)]
      getter slot : Slot

      getter item : Int32
      getter name : String

      def initialize(@slot : Slot, @item : Int32, @name : String)
      end
    end

    # A swap that stopped after the old piece came off and before the new
    # one went on. *item* is the new piece, which is still in the pack.
    class Interrupted < Event
      getter kind : String = "interrupted"

      getter halt : Halt
      getter item : Int32
      getter name : String

      def initialize(@halt : Halt, @item : Int32, @name : String)
      end
    end

    # An explore or a travel that stopped, and why.
    #
    # *creature* is the creature that came into view, when the character can
    # name it. *things* are the items that came into sight, nearest first.
    class Stopped < Event
      getter kind : String = "stopped"

      getter halt : Halt
      getter creature : Int32?
      getter things : Array(Thing)?

      def initialize(@halt : Halt, @creature : Int32? = nil,
                     @things : Array(Thing)? = nil)
      end
    end

    # One of the character's numbers, moved.
    #
    # `Game#perform` reads the numbers when it starts, after every event it
    # records, and once more when the action is done. It records one of these
    # for each number that differs from the last reading. *cause* is the kind
    # of the event just recorded, or the action's `t` when no event came
    # after the change.
    #
    # *from* and *to* are an `Int32` for most stats and the dice as a string
    # for `damage` and `ranged_damage`. The two ranged stats are `nil` unless
    # a ranged weapon is readied with ammunition it shoots.
    class StatChanged < Event
      getter kind : String = "stat_changed"

      # Every stat, in the order a reading holds them.
      NAMES = {"hp", "hp_max", "experience", "level", "strength", "dexterity",
               "constitution", "intelligence", "stealth", "gold", "ac",
               "to_hit", "damage", "ranged_to_hit", "ranged_damage", "pace"}

      alias Value = Int32 | String | Nil

      getter stat : String

      @[JSON::Field(key: "old")]
      getter from : Value

      @[JSON::Field(key: "new")]
      getter to : Value

      getter cause : String

      def initialize(@stat : String, @from : Value, @to : Value,
                     @cause : String)
      end

      # The numbers *player* has now, in the order of `NAMES`, as the
      # character can be shown them. An unidentified piece of gear counts as
      # `Item#seeming` gives it at *depth*.
      def self.reading(player : Player, depth : Int32) : Array(Value)
        ranged = Stats.ranged player, seeming: depth
        attributes = player.attributes

        [player.hit_points.ceil, player.max_hit_points.ceil, player.experience,
         player.level, attributes.strength, attributes.dexterity,
         attributes.constitution, attributes.intelligence, attributes.stealth,
         player.gold, player.armor_class(seeming: depth), player.to_hit(seeming: depth),
         player.damage.to_s,
         ranged.try(&.[0]), ranged.try(&.[1]), player.speed] of Value
      end

      # One event for each stat that differs between *before* and *after*.
      def self.between(before : Array(Value), after : Array(Value),
                       cause : String) : Array(StatChanged)
        changed = [] of StatChanged
        NAMES.each_with_index do |name, index|
          next if before[index] == after[index]

          changed << new(name, before[index], after[index], cause)
        end
        changed
      end
    end

    # The character's numbers, as the game works them out.
    #
    # The game does not put this in `Game#events`. `Events::Writer` writes one
    # to the events file whenever a number moves, and at a floor arrival, a
    # level up and the end of the run. *cause* is the kind of the event that
    # moved a number, or the action's `t` when no event did. Current hit
    # points are left out. Attack and heal lines carry those.
    #
    # *ranged_to_hit* and *ranged_damage* are `nil` unless a ranged weapon is
    # readied with ammunition it shoots.
    class Stats < Event
      getter kind : String = "stats"

      getter level : Int32
      getter ac : Int32
      getter hp_max : Int32
      getter to_hit : Int32
      getter damage : String
      getter damage_bonus : Int32
      getter ranged_to_hit : Int32?
      getter ranged_damage : String?
      getter pace : Int32
      getter attributes : Attributes
      property cause : String? = nil

      def initialize(@level : Int32, @ac : Int32, @hp_max : Int32,
                     @to_hit : Int32, @damage : String, @damage_bonus : Int32,
                     @ranged_to_hit : Int32?, @ranged_damage : String?,
                     @pace : Int32, @attributes : Attributes)
      end

      # The numbers *player* has now.
      def self.of(player : Player) : Stats
        melee = player.damage
        ranged = ranged player

        new player.level, player.armor_class, player.max_hit_points.ceil,
          player.to_hit, melee.to_s, melee.bonus, ranged.try(&.[0]),
          ranged.try(&.[1]), player.speed, player.attributes
      end

      # The to-hit and damage dice of a shot, or `nil` unless *player* has
      # a ranged weapon readied with ammunition it shoots. A *seeming* level
      # counts an unidentified weapon as `Item#seeming` gives it at that level.
      def self.ranged(player : Player, seeming : Int32? = nil) : {Int32, String}?
        weapon = player.ranged_weapon
        ammunition = player.quivered
        return unless weapon && ammunition
        return unless ammunition.kind.ranged_weapon == weapon.kind

        weapon = weapon.seeming(seeming) if seeming

        {player.to_shoot(weapon, ammunition),
         player.shot_damage(weapon, ammunition).to_s}
      end

      # Whether *other* holds the same numbers, whatever caused either.
      def same?(other : Stats) : Bool
        numbers == other.numbers
      end

      protected def numbers
        {@level, @ac, @hp_max, @to_hit, @damage, @damage_bonus,
         @ranged_to_hit, @ranged_damage, @pace, @attributes}
      end
    end

    # A turn the character spent standing still.
    #
    # No line is written beside it. A line a turn would fill the log, and
    # anything written to the log stops a walk and a rest. A rest is a series
    # of these, and `Game#events` is where a bot reads them.
    class Waited < Event
      getter kind : String = "waited"

      def initialize
      end
    end

    # The character heard *what*, made by something out of sight. *way* is
    # the direction it came from, or `nil` when it came from close by.
    class Heard < Event
      getter kind : String = "heard"

      getter what : String
      getter way : String?

      def initialize(@what : String, @way : String? = nil)
      end
    end

    # The character drank water. *units* is how much it took, and *source*
    # is where it came from: `skin`, `fountain` or `potion`. *paid* is the
    # turns of thirst debt it paid.
    class Drank < Event
      getter kind : String = "drank"

      getter units : Int32
      getter source : String
      getter paid : Int32? = nil

      def initialize(@units : Int32, @source : String, @paid : Int32? = nil)
      end
    end

    # Water from a fountain put into the waterskin. *units* is how much went
    # in, and *water* is what the skin holds after.
    class Refilled < Event
      getter kind : String = "refilled"

      getter units : Int32
      getter water : Int32

      def initialize(@units : Int32, @water : Int32)
      end
    end

    # A creature the character can see heard something and began to wake.
    class Stirred < Event
      getter kind : String = "stirred"

      getter creature : Int32
      getter species : String

      def initialize(@creature : Int32, @species : String)
      end
    end

    # Food the character ate.
    #
    # *taken* is the points of satiety the character took. *whole* false
    # leaves the rest of the item in the bag, or on the floor for a corpse.
    class Ate < Event
      getter kind : String = "ate"

      getter item : Int32
      getter name : String
      getter taken : Int32
      getter? whole : Bool

      def initialize(@item : Int32, @name : String, @taken : Int32,
                     @whole : Bool)
      end
    end

    # Eating the humanoid corpse *item* took *amount* off the character's
    # maximum hit points for good.
    class Weakened < Event
      getter kind : String = "weakened"

      getter item : Int32
      getter name : String
      getter amount : Int32

      def initialize(@item : Int32, @name : String, @amount : Int32)
      end
    end

    # The character earned the achievement *name* on game turn *turn*.
    class Achieved < Event
      getter kind : String = "achieved"

      getter name : String
      getter turn : Int32

      def initialize(@name : String, @turn : Int32)
      end
    end

    # The character ate the corpse *item* of their own species for the
    # first time, and is a cannibal from now on.
    class Cannibal < Event
      getter kind : String = "cannibal"

      getter item : Int32
      getter name : String

      def initialize(@item : Int32, @name : String)
      end
    end

    # A corpse the character cut into meat. *pieces* are the ids that went
    # into the food bag. *left* are the ones that did not fit and lie on the
    # floor.
    class Butchered < Event
      getter kind : String = "butchered"

      getter item : Int32
      getter name : String
      getter pieces : Array(Int32)
      getter left : Array(Int32)

      def initialize(@item : Int32, @name : String, @pieces : Array(Int32),
                     @left : Array(Int32))
      end
    end

    # What a creature the character saw die left where it fell.
    class CorpseLeft < Event
      getter kind : String = "corpse_left"

      getter creature : Int32
      getter items : Array(Int32)
      getter at : {Int32, Int32}

      def initialize(@creature : Int32, @items : Array(Int32), @at : {Int32, Int32})
      end
    end

    # A corpse on the floor rotted to a putrid mass.
    #
    # *mass* is the id of the putrid mass on *at*. It is the corpse's own id
    # unless the mass joined a pile already lying there.
    class CorpseRotted < Event
      getter kind : String = "corpse_rotted"

      getter item : Int32
      getter at : {Int32, Int32}
      getter mass : Int32

      def initialize(@item : Int32, @at : {Int32, Int32}, @mass : Int32)
      end
    end

    # Food in the bag that went stale, rotten or putrid.
    #
    # Putrid food leaves the bag as putrid masses. *mass* is the id of the
    # pack stack that holds them, or of the pile at the character's feet
    # when *fell* is true because the pack was full. Both are `nil` for
    # stale and rotten food.
    class FoodSpoiled < Event
      getter kind : String = "food_spoiled"

      getter item : Int32
      getter name : String
      getter freshness : Freshness
      getter mass : Int32?
      getter fell : Bool?

      def initialize(@item : Int32, @name : String, @freshness : Freshness,
                     @mass : Int32? = nil, @fell : Bool? = nil)
      end
    end
  end
end
