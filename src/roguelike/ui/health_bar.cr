require "../../crystal-roguelike"

module Roguelike::Ui
  # How hurt an enemy is, in a short bar with no numbers.
  #
  #     HP ███████░░░
  #
  # It takes the colors of the bar for the creature being fought, so the two
  # read the same way. Each cell is a solid block or a light shade as well, so
  # the bar reads without its colors.
  #
  # It has a fixed number of cells. A long bar would let a player count hit
  # points off it.
  class HealthBar < Meter
    # How many cells the bar has.
    STEPS = 10

    # What a cell of the hit points left is drawn with.
    FULL = '█'

    # What a cell of the hit points lost is drawn with.
    LOST = '░'

    # How many cells are full.
    getter cells : Int32 = STEPS

    def initialize
      super "HP", levels: Palette.threat
      @width = Layout::Sizing.fixed LABEL + STEPS
      @text = ""
    end

    # How many of `STEPS` cells are full for *value* hit points of *most*.
    #
    # A hurt enemy always has an empty cell and a living one a full cell, so
    # a scratch and a last hit point both show.
    def self.cells(value : Fixed, most : Fixed) : Int32
      return 0 if value.value <= 0 || most.value <= 0
      return STEPS if value >= most

      full = FixedPoint.divide STEPS.to_i64 * value.value, most.value.to_i64
      full.to_i.clamp 1, STEPS - 1
    end

    # Shows *value* hit points of *most*, in the theme's colors as they now
    # stand.
    def show(value : Fixed, most : Fixed, text : String? = nil) : Nil
      retheme Palette.threat
      @cells = HealthBar.cells value, most
      super value, most, ""
    end

    def intrinsic_width(policy : TermBuf::Unicode::WidthPolicy) : Layout::Intrinsic
      Layout::Intrinsic.new LABEL + STEPS, LABEL + STEPS
    end

    # The label, then each cell, on the colors `Meter` draws its bar in.
    def draw(view : View) : Nil
      return if view.width <= LABEL || view.height <= 0

      view.write 0, 0, @label, @label_style
      color = fill

      Math.min(STEPS, view.width - LABEL).times do |index|
        inside = index < @cells
        view.write_char LABEL + index, 0, inside ? FULL : LOST,
          Style::DEFAULT.fg(inside ? color : Palette.empty_text)
            .bg(inside ? color : Palette.empty)
      end
    end
  end
end
