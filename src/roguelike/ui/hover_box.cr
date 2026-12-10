require "../../crystal-roguelike"

module Roguelike::Ui
  # The enemy on one map square, what stands there and the items lying there,
  # in a box beside the pointer.
  #
  # Hover mode puts it up in place of the list in the info panel. `Play`
  # decides when it goes up and when it comes down. This class decides what
  # it says and where it sits.
  #
  # It sits beside the square and never on it. It goes to the right of the
  # square when it fits there and to the left when it does not. When neither
  # side has room it goes below the square, or above it. It is moved up or
  # down to stay on the screen.
  class HoverBox < Tooltip
    # What the line above the items says.
    HEADING = "Here"

    # The columns left clear between the square and the box.
    GAP = 1

    # How many lines it writes. A pile longer than this is cut short.
    MOST_LINES = 8

    # The square it is beside, in buffer coordinates. `nil` while it is down.
    getter cell : {Int32, Int32}? = nil

    # Its width and height, border and all, while it is up.
    @size : {Int32, Int32} = {LEAST_WIDTH, 0}

    # Whether something holds the box off the screen while it is up. `Play`
    # answers whether a modal box has the screen.
    #
    # Whatever closes that box is a key or a click, and either takes this box
    # down for good. So it does not come back when the modal box goes.
    property held_back : Proc(Bool)? = nil

    # How hurt the enemy is, on the row under its name. Hidden when there is
    # no enemy or it is not hurt.
    getter bar : HealthBar

    def initialize
      super
      @bar = HealthBar.new
      @bar.hidden = true

      # The bar goes under the first row, so the rows after it are added
      # again behind it.
      later = rows[1..]
      later.each { |row| remove row }
      add @bar
      later.each { |row| add row }
    end

    # The lines for *enemy*, *feature* and *items*. The enemy comes first,
    # then the feature, then a heading and one item to a line. The heading is
    # left out when there are no items. Empty when there is nothing, which
    # puts no box up.
    #
    # The lines fit in `MOST_LINES`, with the enemy and feature lines among
    # them and a row kept for the bar when *bar* is set. A pile too long for
    # the rest names one fewer item and says how many are left.
    def self.lines(items : Array(String), feature : String? = nil,
                   enemy : String? = nil, bar : Bool = false) : Array(String)
      top = [enemy, feature].compact_map(&.as(String?))
      return top if items.empty?

      room = MOST_LINES - top.size - (bar ? 1 : 0) - 1
      return top + [HEADING] + items if items.size <= room

      named = room - 1
      top + [HEADING] + items.first(named) + ["and #{items.size - named} more"]
    end

    # The width and height of a box holding *lines*, and the bar when *bar*
    # is set.
    def self.size(lines : Array(String),
                  policy : TermBuf::Unicode::WidthPolicy = TermBuf::Unicode.policy,
                  bar : Bool = false) : {Int32, Int32}
      widest = lines.max_of? { |line| TermBuf::Unicode.string_width line, policy } || 0
      widest = Math.max widest, Meter::LABEL + HealthBar::STEPS if bar
      extra = bar ? 1 : 0
      {(widest + CHROME[0]).clamp(LEAST_WIDTH, WIDTH), lines.size + extra + CHROME[1]}
    end

    # Where the top left corner of a box of *size* goes beside *cell*, on
    # *screen*.
    def self.place(screen : Rect, cell : {Int32, Int32}, size : {Int32, Int32}) : {Int32, Int32}
      width, height = size
      x, y = cell

      right = x + 1 + GAP
      return {right, beside(screen, y, height)} if right + width - 1 <= screen.right

      left = x - GAP - width
      return {left, beside(screen, y, height)} if left >= screen.x

      across = (x - width // 2).clamp(screen.x, Math.max(screen.x, screen.right - width + 1))
      below = y + 1
      return {across, below} if below + height - 1 <= screen.bottom

      {across, Math.max(screen.y, y - height)}
    end

    # The top row of a box of *height* beside row *y*. It starts on that row
    # and hangs down, and it is moved up when it would run off the bottom.
    private def self.beside(screen : Rect, y : Int32, height : Int32) : Int32
      top = Math.min(y, screen.bottom - height + 1)
      Math.max top, screen.y
    end

    # Puts *enemy*, *feature* and *items* up beside *cell*, pinned to *map*.
    # Takes the box down when there is nothing.
    #
    # *wound* is the enemy's hit points left and its most, while it is hurt.
    # The bar shows it under the enemy's name.
    def show_at(app : Widgets::App, map : Widgets::Widget, cell : {Int32, Int32},
                items : Array(String), feature : String? = nil,
                enemy : String? = nil, wound : {Fixed, Fixed}? = nil) : Nil
      hurt = wound if enemy
      lines = HoverBox.lines items, feature, enemy, !hurt.nil?
      return hide if lines.empty?

      if hurt
        @bar.show *hurt
        @bar.hidden = false
      else
        @bar.hidden = true
      end

      @size = HoverBox.size lines, app.tree.policy, !hurt.nil?
      at = HoverBox.place app.tree.screen, cell, @size
      box = map.rect
      dx = at[0] - box.x
      dy = at[1] - box.y

      show app, map, lines, dx, dy
      @cell = cell

      # The corner goes exactly where `.place` put it. The layout has nothing
      # to flip, because the place is already on the screen.
      self.floating = Layout::Floating.on map,
        Layout::AttachPoint::LeftTop, Layout::AttachPoint::LeftTop,
        dx: dx, dy: dy, z: LAYER, capture: false, overflow: Layout::Overflow::Clamp
    end

    # The width `.size` worked out.
    def width : Layout::Sizing
      Layout::Sizing.fixed @size[0]
    end

    # Whether it is left out of the layout and the drawing.
    def hidden? : Bool
      super || (@held_back.try(&.call) || false)
    end

    # Takes it down.
    def hide : Nil
      @cell = nil
      super
    end
  end
end
