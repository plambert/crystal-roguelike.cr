require "json"
require "../roguelike"

module Roguelike
  # Every floor of one run, and the seed that made them.
  #
  # The world keeps floors. It does not regenerate them. A player who leaves a
  # floor and comes back must find what they left there.
  #
  # A save file holds a world. The seed is here for that reason. The seed is
  # the run's identity. Every random value in the run derives from it.
  class World
    include JSON::Serializable

    # How many floors of dungeon there are.
    DEEPEST = 10

    # The depth of the chamber under the last floor. It holds the amulet.
    VAULT = DEEPEST + 1

    # The floor a save written before there was more than one floor holds.
    #
    # It is floor 1 of that run.
    LEGACY = "dungeon"

    # What the floor at *depth* is called.
    def self.id(depth : Int32) : String
      "floor-#{depth}"
    end

    # How deep the floor called *id* is. `nil` for a floor outside the
    # dungeon's numbering, such as the proving ground.
    def self.depth(id : String) : Int32?
      return 1 if id == LEGACY

      found = id.match /\Afloor-(\d+)\z/
      found.try &.[1].to_i
    end

    # What the amulet may be called. `.amulet` picks one per run.
    AMULETS = [
      "The Mighty Amulet of MacGuffin",
      "The Dire Amulet of Direness",
      "The One, True Amulet",
      "The Amulet of Blatant Plot Device",
      "The Amulet of Unspecified Power",
      "The Ancient Amulet of Antiquity",
      "The Extremely Important Amulet",
      "The Amulet at the Bottom of the Dungeon",
      "The Legendary Amulet of Legend",
      "The Amulet of Gosh, Whatever, Sheesh",
    ]

    # What the dungeon may be called. `.dungeon` picks one per run.
    DUNGEONS = [
      "The Legendary Dungeon",
      "The Famed Dungeon",
      "The Fated Dungeon",
      "The Renowned Dungeon",
      "The Infamous Dungeon",
      "The Storied Dungeon",
      "The Dungeon of Doom",
      "The Dungeon of Death",
      "The Dungeon of Distraction",
      "The Dungeon of the Depths",
      "The Dungeon of Deviousness",
      "The Dungeon of Destruction",
      "The Dungeon of Fear",
      "The Dungeon of Terror",
      "The Dungeon of Horror",
      "The Dungeon of Many Monsters",
    ]

    # What this run started from.
    getter seed : UInt64

    # What the amulet is called this run.
    #
    # The save holds both names, so a run keeps them when the lists change.
    # A save without them takes the names its seed gives. Neither is in a
    # fingerprint, so replays recorded before the names existed agree.
    @[JSON::Field(ignore_serialize: Roguelike::Fingerprint.counting?)]
    @amulet_name : String?

    # What the dungeon is called this run. See `@amulet_name`.
    @[JSON::Field(ignore_serialize: Roguelike::Fingerprint.counting?)]
    @dungeon_name : String?

    # Every floor there is, by the id it keeps.
    @[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::Floor)))]
    getter floors : Hash(String, Floor)

    def initialize(@seed : UInt64, @floors : Hash(String, Floor) = {} of String => Floor)
      name
    end

    # Takes the names the seed gives for a save written without them.
    def after_initialize : Nil
      name
    end

    # A world on *rng*'s seed.
    def self.on(rng : Rng) : World
      new rng.seed
    end

    # The amulet's name for a run on *seed*.
    #
    # Each name draws on a stream of its own, derived from the seed by name.
    # No other roll of the run moves, and the two names do not depend on
    # each other.
    def self.amulet(seed : UInt64) : String
      AMULETS[Rng.new(seed).derive("amulet").below(AMULETS.size)]
    end

    # The dungeon's name for a run on *seed*. See `.amulet`.
    def self.dungeon(seed : UInt64) : String
      DUNGEONS[Rng.new(seed).derive("dungeon").below(DUNGEONS.size)]
    end

    # What the amulet is called this run.
    def amulet_name : String
      @amulet_name || World.amulet(@seed)
    end

    # What the dungeon is called this run.
    def dungeon_name : String
      @dungeon_name || World.dungeon(@seed)
    end

    # Gives the run *amulet* and *dungeon* as its names. A `nil` keeps the
    # name it has.
    def rename(amulet : String?, dungeon : String?) : Nil
      amulet.try { |name| @amulet_name = name }
      dungeon.try { |name| @dungeon_name = name }
    end

    # Gives the run the names it has, or the ones its seed gives.
    private def name : Nil
      @amulet_name ||= World.amulet(@seed)
      @dungeon_name ||= World.dungeon(@seed)
    end

    # The floor called *id*. The floor has to be there.
    def [](id : String) : Floor
      @floors[id]
    end

    # :ditto: Answers `nil` when the floor is not there.
    def []?(id : String) : Floor?
      @floors[id]?
    end

    # Whether there is a floor called *id*.
    def has?(id : String) : Bool
      @floors.has_key? id
    end

    # Puts *floor* in the world under its own id. Answers *floor*.
    def add(floor : Floor) : Floor
      @floors[floor.id] = floor
    end

    # The floor at *depth*, whatever it is called. `nil` before it is dug.
    #
    # A save from before there were several floors calls floor 1 `LEGACY`,
    # so this looks the floor up by depth rather than by name.
    def at(depth : Int32) : Floor?
      @floors[World.id depth]? ||
        @floors.values.find { |floor| World.depth(floor.id) == depth }
    end

    # How many floors there are.
    def size : Int32
      @floors.size
    end

    def to_s(io : IO) : Nil
      io << "World(seed=" << @seed << ", " << @floors.size << " floors)"
    end
  end
end
