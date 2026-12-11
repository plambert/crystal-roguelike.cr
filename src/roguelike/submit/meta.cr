require "../../roguelike"

module Roguelike
  module Submit
    # What a parcel says about the run it carries, without opening the log.
    class Meta
      include JSON::Serializable

      # The game's version.
      getter version : String

      # What the binary was built for. See `Submit::PLATFORM`.
      getter platform : String

      # How the run stood when the parcel was packed: `playing`, `died`,
      # `won` or `left`.
      getter outcome : String

      # The turn the run was on.
      getter turn : Int32

      # The run's seed.
      getter seed : UInt64

      # The character's name.
      getter character : String

      # The identity of the log for the server. See `Submit.log_id`.
      getter log : String

      # Whether the parcel carries an events file. A parcel packed before
      # events existed reads as false.
      getter? events : Bool = false

      # Who is playing. Left out when this process has no tester.
      @[JSON::Field(emit_null: false)]
      getter tester : Tester?

      # `true` for a run carried on from a save the replay viewer wrote. See
      # `Game#disqualified?`. Left out otherwise.
      @[JSON::Field(emit_null: false)]
      @disqualified : Bool? = nil

      # `true` when the parcel carries a snapshot of the run. See
      # `Replay::Snapshot`. Left out otherwise.
      @[JSON::Field(emit_null: false)]
      @snapshot : Bool? = nil

      # The person's settings when the parcel was packed, by key. See
      # `Submit.settings`. A parcel packed before settings were reported,
      # or by a process with none, has no settings.
      @[JSON::Field(emit_null: false)]
      getter settings : Hash(String, JSON::Any)?

      def initialize(@version : String, @platform : String, @outcome : String,
                     @turn : Int32, @seed : UInt64, @character : String,
                     @log : String, @events : Bool = false, @tester : Tester? = nil,
                     disqualified : Bool = false, snapshot : Bool = false,
                     @settings : Hash(String, JSON::Any)? = nil)
        @disqualified = true if disqualified
        @snapshot = true if snapshot
      end

      # What *game* is described as now, for the log called *log*. *events*
      # says whether the parcel carries an events file.
      def self.of(game : Game, log : String, events : Bool = false,
                  snapshot : Bool = false) : Meta
        new VERSION, PLATFORM, game.outcome.to_s.downcase, game.turn,
          game.world.seed, game.player.name, log, events, Tester.current,
          game.disqualified?, snapshot, Submit.settings
      end

      # Whether the parcel carries a snapshot of the run.
      def snapshot? : Bool
        @snapshot == true
      end

      # This with *events* and *snapshot* in place of what it says.
      def carrying(events : Bool, snapshot : Bool) : Meta
        Meta.new @version, @platform, @outcome, @turn, @seed, @character,
          @log, events, @tester, disqualified?, snapshot, @settings
      end

      # Whether the run was carried on from a save the replay viewer wrote.
      def disqualified? : Bool
        @disqualified == true
      end
    end
  end
end
