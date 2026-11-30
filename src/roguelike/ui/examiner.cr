require "../../crystal-roguelike"

module Roguelike::Ui
  # Points at a square. Says what is on it.
  #
  # There are two ways in. Both write one readout. The pointer needs no mode.
  # It is the quicker of the two. `x` puts a cursor on the map. The movement
  # keys move that cursor. A terminal with mouse reporting off has only that
  # way. A person who prefers the keyboard has it too.
  #
  # This class holds no terminal. A spec drives one over a buffer.
  class Examiner
    # The window being pointed at.
    getter map : MapPane

    # The readout being written.
    getter pane : ExaminePane

    # What names the items on a square. `nil` names none of them.
    property lore : Lore? = nil

    # The game the readout asks how well a square has been made out.
    #
    # `nil` makes everything out. A spec driving the pane over a floor of its
    # own has no game to ask, and reads the whole name.
    property game : Game? = nil

    # Where the readout points, in the floor's own coordinates. `nil` before
    # anything has been looked at.
    getter spot : {Int32, Int32}?

    # Whether the keyboard cursor is on the map.
    getter? cursoring : Bool = false

    # Whether hover mode is on. The pane then leaves out the items on a
    # square the pointer points at, because the hover box shows them. A
    # square the cursor points at keeps its list.
    getter? hovering : Bool = false

    def hovering=(hovering : Bool) : Bool
      @hovering = hovering
      @pane.items_away = hovering && !@cursoring
      hovering
    end

    def initialize(@map : MapPane, @pane : ExaminePane)
    end

    # Points the readout at *x*, *y* of the floor.
    #
    # A square off the floor does not move the readout. The readout keeps what
    # it last had.
    def point_at(x : Int32, y : Int32) : Bool
      return false unless @map.floor.contains? x, y

      @spot = {x, y}
      restate
      true
    end

    # Points the readout at the square under *screen_x*, *screen_y* of the
    # buffer. Answers whether that spot held a square.
    def point_at_screen(screen_x : Int32, screen_y : Int32) : Bool
      spot = @map.cell_at_screen screen_x, screen_y
      return false unless spot

      point_at spot[0], spot[1]
    end

    # Puts the cursor on the map.
    #
    # The cursor starts on *at*. The character's own square is what a caller
    # passes. A person presses `x` to read the map from the keyboard, and the
    # character is where reading from the keyboard starts.
    #
    # It falls back to where the readout already points, and then to the
    # middle of the window. Each candidate is checked against the floor. A
    # remembered spot belongs to whichever floor was showing when the pointer
    # was there. A window larger than the floor has a middle that is past the
    # edge of it.
    def start(at : {Int32, Int32}? = nil) : Nil
      return if @cursoring

      here = [at, @spot, @map.middle].compact
        .find { |spot| @map.floor.contains? spot[0], spot[1] }
      return unless here

      @cursoring = true
      @spot = here
      point_at here[0], here[1]
    end

    # Takes the cursor off the map. The readout keeps what it said.
    def stop : Nil
      return unless @cursoring

      @cursoring = false
      restate
    end

    # Starts the cursor when it is off. Stops it when it is on.
    def toggle(at : {Int32, Int32}? = nil) : Nil
      cursoring? ? stop : start(at)
    end

    # Where the cursor is on the screen, in buffer coordinates. `nil` when
    # there is no cursor, or when its square is scrolled out of the window.
    #
    # The terminal's own cursor goes here. Reverse video alone is easy to miss
    # on a screen full of glyphs.
    def screen_spot : {Int32, Int32}?
      here = @spot
      return unless @cursoring && here

      @map.screen_of here[0], here[1]
    end

    # Moves the cursor one square *direction*. Stops at the edges of the
    # floor. Brings the cursor into view.
    #
    # This method does nothing while the cursor is off the map. The movement
    # keys can then be bound once. They mean the cursor here. They mean the
    # character everywhere else.
    def move(direction : Direction) : Bool
      return false unless @cursoring

      here = @spot
      return false unless here

      wanted = direction.from here[0], here[1]
      return false unless @map.floor.contains? wanted[0], wanted[1]

      @spot = wanted
      @map.follow wanted[0], wanted[1]
      restate
      true
    end

    # Writes the readout again, against the floor as it is now.
    #
    # The readout is written when the pointer or the cursor lands on a square.
    # Everything on that square can change afterwards without the readout
    # hearing about it: a creature dies, an item is picked up, a door opens.
    # So the owner calls this on every refresh, the way it writes the rest of
    # the sidebar again.
    #
    # It puts the cursor where it belongs as well.
    def restate : Nil
      here = @spot
      @pane.items_away = @hovering && !@cursoring

      if here
        @pane.show @map.floor, here[0], here[1], @lore, @map.sight,
          @map.knowledge, ->(item : Item) { regard_at item, here[0], here[1] }, @game
      else
        @pane.clear
      end

      @map.cursor = @cursoring ? here : nil
    end

    # How well the character has made out *item* lying on *x*, *y*.
    #
    # The game holds the rule, so the readout asks it rather than working the
    # distance out again. The window's own field of view is passed in: it is
    # the one the map was drawn from, and working another out costs a turn's
    # worth of tracing.
    private def regard_at(item : Item, x : Int32, y : Int32) : Regard
      game = @game
      return Regard::Everything unless game

      seen = @map.sight
      return game.regard_of_item item, x, y unless seen

      game.regard_of_item item, x, y, seen
    end
  end
end
