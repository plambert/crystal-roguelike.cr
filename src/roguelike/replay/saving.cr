require "../../roguelike"

module Roguelike
  module Replay
    # Writes a save of a recorded run as a viewer holds it.
    #
    # The save is an ordinary one, written by `Save.copy`, so it names no
    # replay log and a load of it starts a log of its own. The character
    # gets a new name, so the save never takes the place of another, and the
    # run is marked disqualified for good. See `Game#disqualified?`.
    #
    # Only a point the viewer has verified is saved. See `Viewer#unverified`.
    module Saving
      # A save that was not written, and why.
      class Refused < Exception
      end

      # The name a save at the viewer's point is offered under: the recorded
      # character's name with the turn after it.
      def self.offered(viewer : Viewer) : String
        "#{viewer.reading.header.player}-#{viewer.turn}"
      end

      # Why *name* cannot be written to *store*, or `nil` when it can.
      #
      # *original* is the recorded character's name. A save under it would
      # stand in for the run the file holds, so it is refused even when the
      # store has no file for it.
      def self.refusal(name : String, store : Save::Store,
                       original : String) : String?
        slug = Save.slug name
        return "#{name.inspect} makes no file name" if slug.empty?
        return "#{name} is the recorded character's own name" if slug == Save.slug(original)
        return "#{store.path name} is already taken" if store.holds? name

        nil
      end

      # Writes the run *viewer* holds to *store* as the character *name*.
      # Answers where it went.
      #
      # Raises `Refused` when the point is not verified or the name is taken.
      def self.write(viewer : Viewer, name : String, store : Save::Store) : Path
        why = viewer.unverified ||
              refusal(name, store, viewer.reading.header.player)
        raise Refused.new why if why

        copy = Game.from_json viewer.game.to_json
        copy.player.name = name
        copy.disqualify
        Save.copy copy, store.path(name)
      rescue error : Save::Occupied
        raise Refused.new "#{error.path} is already taken"
      end

      # How a person carries the save called *name* on.
      def self.how_to_continue(name : String) : String
        "To play on, pick #{name} on the title screen, or run " \
        "crystal-roguelike --character #{Process.quote name}"
      end
    end
  end
end
