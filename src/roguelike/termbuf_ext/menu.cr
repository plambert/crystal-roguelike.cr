require "termbuf-widgets"
require "./navigation"

# Extraction candidate: `TermBuf::Widgets::Menu`, for termbuf-widgets.cr.
#
# `SelectionList` narrows a list by what is typed. `DropdownMenu::Item#hint`
# draws a key against the right edge and, by its own documentation, does not
# bind it.
#
# A list addressed by letter is a different thing. `a - a blessed +0 dagger`
# is how every roguelike shows an inventory, and how `dialog(1)` and `mutt`
# show a menu. One keystroke picks one row. Nothing is typed and nothing is
# narrowed.
#
# This type is written in `TermBuf::Widgets` rather than in `Roguelike`.
# Extracting it is then a file move with no edits.
#
# Three questions remain open:
#
# * Should the keys be assigned here or by the caller? The caller assigns them
#   now, because an inventory letter belongs to the item for as long as it is
#   carried and the menu sees the list only while it is up.
# * Should a menu page when there are more rows than fit? It scrolls now, with
#   the arrows and the page keys. A roguelike pages and offers `a` to `z` per
#   page. Paging needs a second set of letters, which the caller assigns.
# * Should an answer arrive as a `Message`? `#on_choose` runs as soon as a key
#   arrives, the same way `Prompt#on_answer` does.
# * Should the sideways scroll have a scrollbar? It has no mark of its own
#   now. A row cut at the right edge is the only sign there is more.
module TermBuf::Widgets
  # A list of rows, each answered by one keystroke.
  #
  #     menu.on_choose = ->(key : Char?) { use key if key }
  #     menu.show app, "Inventory", entries
  #
  # A menu is an `Overlay`. It draws a box in the middle of the screen and
  # dims everything behind it. It is modal, so a key nothing in it claims
  # stops there.
  #
  # A letter picks its row. The arrows and the page keys move a highlight and
  # `Enter` picks the highlighted row. `Escape` answers nothing.
  #
  # A menu can hold its rows in pages, each with a name. The names are drawn
  # in a row along the top, and the left and right keys turn the page. Each
  # row keeps its own key on every page it is on. Such a menu has no sideways
  # scroll, because the left and right keys are taken.
  class Menu < Overlay
    # One row.
    #
    # *mark* replaces the `-` between the key and the text. A list of items
    # puts the blessing there. The blessing is then one column to read down
    # rather than a word at the front of every name. `nil` keeps the `-`.
    #
    # *tail* is drawn against the right edge of the row, past the text. A
    # list of items puts the slot there.
    #
    # *header* makes the row a heading over the rows after it. A heading is
    # drawn in `Menu#header_style` with no key and no mark. It cannot be
    # picked, and the highlight steps over it.
    #
    # *faint* draws the text in `Menu#disabled_style` while the row can
    # still be picked. A row for something that cannot be used, which opens
    # a page saying why, is drawn this way.
    record Entry, key : Char, text : String, enabled : Bool = true,
      mark : Char? = nil, mark_style : Style? = nil,
      tail : Char? = nil, tail_style : Style? = nil,
      shortcut : Char? = nil, disabled_reason : String? = nil,
      header : Bool = false, faint : Bool = false

    # A row that heads the rows after it, such as the name of a class of
    # item in a list sorted by class.
    def self.header(text : String) : Entry
      Entry.new '\0', text, enabled: false, header: true
    end

    # The letters a menu hands out when the caller has none of its own.
    LETTERS = ('a'..'z').to_a + ('A'..'Z').to_a

    # How many cells the box keeps clear beyond its title.
    #
    # The title is drawn in the top edge of the border with a space on each
    # side and a corner beyond that. A box sized to the title exactly has the
    # last letter or two of it cut.
    TITLE_SLACK = 2

    # The letter for the row at *index*.
    def self.letter(index : Int32) : Char
      LETTERS[index % LETTERS.size]
    end

    # Which row *letter* is, counting from zero.
    def self.index(letter : Char) : Int32
      LETTERS.index(letter) || -1
    end

    # The most rows shown at once, over and above what the screen allows.
    # More than this scrolls.
    #
    # The screen bounds the box as well: a menu leaves `#row_margin` rows
    # clear above and below itself. This is a second ceiling, for a caller
    # that wants a short list on a tall screen. It is no ceiling at all by
    # default.
    property max_rows : Int32 = Int32::MAX

    # How many cells a menu leaves clear to its left and to its right unless
    # a caller asks for more.
    COLUMN_MARGIN = 10

    # How many cells a menu leaves clear to its left and to its right.
    #
    # The box grows to fit its widest row until it reaches this. Past that the
    # rows scroll sideways.
    property column_margin : Int32 = COLUMN_MARGIN

    # How many rows a menu leaves clear above and below itself.
    property row_margin : Int32 = 3

    # The most cells the row of page names may widen the rows to. A row of
    # names wider than this slides.
    property tabs_width : Int32 = Int32::MAX

    # How narrow a menu may be, whatever the screen is.
    MINIMUM_WIDTH = 20

    # How short it may be: one row and the border around it.
    MINIMUM_HEIGHT = 3

    # How many cells the pointer, the key and the mark take at the start of a
    # row.
    #
    # `\u27EA a - ` is six cells. The rows scroll under the gutter and the
    # gutter does not move. The key a person has to press stays where they
    # can read it.
    GUTTER = 6

    # How many cells the pointer and the mark take when shortcuts are hidden.
    PLAIN_GUTTER = 4

    # Which of those cells each piece is drawn in.
    POINT = 0
    KEY   = 2
    MARK  = 4

    # The mark's column when the shortcut gutter is hidden.
    PLAIN_MARK = 2

    # What goes in the mark cell for a row with no mark of its own.
    SEPARATOR = '-'

    # How many cells are kept clear at the right edge for `Entry#tail`.
    TAIL = 2

    # How many cells are kept clear at the right edge for the mark facing
    # the pointer. The cells are kept clear on every row, so a row does not
    # move when the highlight arrives on it.
    MIRROR = 2

    # How many cells the rows have been scrolled sideways.
    getter offset : Int32 = 0

    # How many cells wide the rows are drawn, as `#fit_into` last worked it
    # out.
    #
    # This is not read off the drawn rectangle. A menu sized again for a
    # screen that changed has not been laid out at the new size yet, and the
    # rectangle still holds the old one.
    getter room : Int32 = 0

    # What a row that cannot be picked is drawn in.
    property disabled_style : Style = Style::DEFAULT.faint

    # What the text of a row drawn in `#disabled_style` is drawn in while the
    # highlight is on it. It has to look highlighted and still look like a
    # row that cannot be picked.
    property disabled_highlight_style : Style = Style::DEFAULT.faint.reverse

    # What the key at the start of a row is drawn in.
    property key_style : Style = Style::DEFAULT.bold

    # What a heading row is drawn in.
    property header_style : Style = Style::DEFAULT.bold

    # The two marks on the highlighted row. One is at the near edge and one
    # is at the far edge.
    #
    # `nil` for either leaves that cell blank. The cells are kept clear
    # whether or not anything goes in them.
    property pointer : Char? = '\u27EA'
    property pointed : Char? = '\u27EB'

    # What both marks are drawn in.
    property pointer_style : Style = Style::DEFAULT

    # What runs when a row is picked.
    #
    # The argument is the key. It is `nil` when the person pressed `Escape`.
    property on_choose : Proc(Char?, Nil)? = nil

    # What runs when a row is picked, with its index. `nil` means Escape.
    #
    # This does not use `Entry#key`, so a value-based list can have any number
    # of rows without manufacturing shortcut identities.
    property on_choose_index : Proc(Int32?, Nil)? = nil

    # What runs when the highlight moves, with the row it is on now.
    #
    # The arrows move it, and so does the pointer crossing a row. It runs once
    # when the menu goes up, with the first row. A caller hangs a box of
    # detail off it.
    property on_highlight : Proc(Entry?, Nil)? = nil

    # What runs when the highlight moves, with its row index.
    property on_highlight_index : Proc(Int32?, Nil)? = nil

    # The rows, in the order they are drawn.
    getter entries : Array(Entry) = [] of Entry

    # The list the rows are drawn through.
    getter list : Content

    # The pages, each a name and its rows. Empty for a menu of one list.
    getter pages : Array({String, Array(Entry)}) = [] of {String, Array(Entry)}

    # Which page is showing.
    getter page : Int32 = 0

    # The bindings and row presentation used by this menu.
    getter navigation : Navigation = Navigation.new

    # Which enabled row is highlighted, or `nil` when none can be chosen.
    def selected_index : Int32?
      current = @list.current
      current.enabled ? @list.selected : nil if current
    end

    # Moves the highlight to *index* and brings it into view. A heading
    # there passes the highlight on to the row after it.
    def select_index(index : Int32) : Nil
      move_to index, 1
    end

    # Moves the highlight to *index*, or past any heading there in the
    # direction *step* goes. A heading at the end of the list sends it the
    # other way.
    private def move_to(index : Int32, step : Int32) : Nil
      last = @entries.size - 1
      return @list.select(index) if last < 0

      start = index.clamp 0, last
      found = open_row(start, step) || open_row(start, -step) || start
      @list.select found
    end

    # Highlights the first row that is not a heading, with any heading above
    # it in view.
    private def highlight_first : Nil
      move_to 0, 1
      @list.scroll_to_row 0
    end

    # The first row from *index* on in the direction *step* goes that is not
    # a heading, or `nil` when there is none.
    private def open_row(index : Int32, step : Int32) : Int32?
      while entry = @entries[index]?
        return index unless entry.header
        return if index + step < 0

        index += step
      end
    end

    # Keys the caller adds to the menu's own, each with what it does. `#show`
    # and a choice clear them, so they belong to the rows they were set on.
    getter extra_keys : Array({Key, String, Proc(Nil)}) = [] of {Key, String, Proc(Nil)}

    # :ditto:
    def extra_keys=(keys : Array({Key, String, Proc(Nil)})) : Array({Key, String, Proc(Nil)})
      @extra_keys = keys
      rebind if open?
      keys
    end

    # Replaces the navigation contract without replacing the menu's state.
    #
    # The current page, selected row, and scroll positions remain in place.
    # The open focus scope receives the new bindings immediately.
    def navigation=(navigation : Navigation) : Navigation
      @navigation = navigation
      if showing?
        if app = self.app
          fit_into app.tree.screen, app.tree.policy
        end
        @offset = @offset.clamp 0, hidden
        rebind
      end
      navigation
    end

    # The row of page names along the top.
    getter tabs : Tabs

    # The names of the pages along the top of a menu.
    #
    # The page that is showing is drawn in brackets and in bold. An arrow at
    # each end says that the left and right keys turn the page. A row too
    # narrow for every name slides along to keep the page showing in the
    # middle, and a name cut by either end is drawn as far as it fits. Where
    # there is room, the names beside the page showing say there are more.
    #
    # A press on a name turns to that page.
    class Tabs < Widget
      # The names, in order.
      property names : Array(String) = [] of String

      # Which name is showing.
      property current : Int32 = 0

      # What the name showing is drawn in.
      property current_style : Style = Style::DEFAULT.bold

      # What runs when a name is pressed, with the index of the name.
      property on_pick : Proc(Int32, Nil)? = nil

      # The cells the arrow and the space after it take at each end.
      ENDS = 2

      def initialize
        @width = Layout::Sizing.grow
        @height = Layout::Sizing.fixed 1
      end

      # Each name as it is drawn, with the column it starts at. The columns
      # count from the cell after the left arrow.
      def labels : Array({Int32, String})
        column = 0

        @names.map_with_index do |name, index|
          label = index == @current ? "[#{name}]" : " #{name} "
          at = column
          column += label.size + 1
          {at, label}
        end
      end

      # How many cells every name takes, with the arrows.
      def wanted : Int32
        found = labels.last?
        return 0 unless found

        found[0] + found[1].size + 2 * ENDS
      end

      def intrinsic_width(policy : Unicode::WidthPolicy) : Layout::Intrinsic
        Layout::Intrinsic.new 1, Math.max(wanted, 1)
      end

      def height_for_width(width : Int32, policy : Unicode::WidthPolicy) : Int32
        1
      end

      # How far the names are slid left so the one showing is in the
      # middle. The row stops at either end, and the name showing is always
      # whole when it fits at all.
      private def shift(room : Int32) : Int32
        found = labels[@current]?
        return 0 unless found

        at, label = found
        total = wanted - 2 * ENDS
        middle = at + label.size // 2 - room // 2
        middle = middle.clamp at + label.size - room, at
        middle.clamp 0, Math.max(total - room, 0)
      end

      def draw(view : View) : Nil
        room = view.width - 2 * ENDS
        return if room <= 0

        moved = shift room
        labels.each_with_index do |(at, label), index|
          column = at - moved
          first = Math.max -column, 0
          last = Math.min label.size, room - column
          next if first >= last

          view.write ENDS + column + first, 0, label[first...last],
            index == @current ? @current_style : Style::DEFAULT
        end

        view.write 0, 0, "\u2190", Style::DEFAULT
        view.write view.width - 1, 0, "\u2192", Style::DEFAULT
      end

      # Turns to the name a button goes down on. A press on an arrow turns
      # one page that way.
      def handle(event : Event, context : Context) : Nil
        return unless event.is_a? Events::Mouse
        return unless Content.clicked? event

        picked = pick event.x - content.x
        return unless picked

        context.consume
        @on_pick.try &.call picked
      end

      # The name at column *x* of the row, or `nil` for a gap.
      private def pick(x : Int32) : Int32?
        return if @names.empty?
        return (@current - 1) % @names.size if x < ENDS
        return (@current + 1) % @names.size if x >= content.width - ENDS

        room = content.width - 2 * ENDS
        column = x - ENDS + shift(room)
        labels.index { |(at, label)| column >= at && column < at + label.size }
      end
    end

    # The list inside a menu.
    #
    # `VirtualList` holds no widget per row, so it cannot be asked how wide
    # its content is: it answers one cell whatever it holds. A menu measures
    # its rows when it goes up and writes the width here, which is what lets
    # the box around it grow to fit them.
    class Content < VirtualList(Entry)
      # How wide the widest row is, in cells.
      property widest : Int32 = 1

      # What runs when the highlight moves, or when the window scrolls under
      # it, with the row the highlight is on.
      #
      # Both count, because a box hung off a row has to follow the row up and
      # down the screen. Nothing runs when a key or a pointer picks the row
      # the highlight was already on.
      property on_select : Proc(Int32, Nil)? = nil

      # What runs when a button is pressed on a row.
      #
      # The highlight has already moved to that row, so whatever this does
      # acts on the row that was clicked.
      property on_click : Proc(Nil)? = nil

      def intrinsic_width(policy : Unicode::WidthPolicy) : Layout::Intrinsic
        Layout::Intrinsic.new 1, Math.max(@widest, 1)
      end

      def select(index : Int32) : Nil
        before = @selected
        super
        moved unless @selected == before
      end

      def scroll_by(dx : Int32, dy : Int32) : Nil
        before = @scroll
        super
        moved unless @scroll == before
      end

      # Says the highlight is somewhere else on the screen than it was.
      private def moved : Nil
        @on_select.try &.call @selected
      end

      # Puts the highlight on the row the pointer is over, and picks the row
      # a button goes down on.
      #
      # A row is not a widget, so there is nothing under the pointer to ask.
      # The row is worked out from how far down the list the report landed.
      #
      # A bare report is not claimed. Whatever is tracking where the pointer
      # is has to hear about every one, including the ones that land here. A
      # press is claimed, because it has been answered.
      def handle(event : Event, context : Context) : Nil
        return unless event.is_a? Events::Mouse

        if scroll_wheel event
          context.consume
          return
        end

        row = scroll_y + event.y - content.y
        return unless row >= 0 && row < @rows.size

        self.select row
        return unless Content.clicked? event

        context.consume
        @on_click.try &.call
      end

      # Whether *event* is a button going down on a row.
      #
      # The left button and nothing else. A release is not a second answer to
      # a press, and the middle and right buttons mean nothing here.
      def self.clicked?(event : Events::Mouse) : Bool
        event.button.left? && event.action.press?
      end
    end

    # The layer the box is drawn on.
    @layer : Int32

    def initialize(z : Int32 = Z::DIALOG, style : Style? = nil)
      @list = Content.new Rows.of([] of Entry),
        width: Layout::Sizing.fit(min: 1),
        height: Layout::Sizing.fit(min: 1)
      @tabs = Tabs.new

      super modal: true, backdrop: true, light_dismiss: false, z: z

      @direction = Layout::Direction::Column
      @padding = Layout::Padding.new 0, 1, 0, 1
      @width = Layout::Sizing.fit(min: MINIMUM_WIDTH)
      @height = Layout::Sizing.fit(min: MINIMUM_HEIGHT)
      @border = Border.rounded
      @style = style
      @layer = z
      place

      @list.on_draw = ->(view : View, _index : Int32, entry : Entry, chosen : Bool, lit : Bool) do
        draw_entry view, entry, chosen && lit
        nil
      end

      @list.on_select = ->(_index : Int32) { highlighted; nil }

      # The menu scope owns every navigation key, including the list's usual
      # arrows, so a live navigation replacement can remove stale bindings.
      @list.keymap = nil

      # Clicking a row does what typing its letter does. The pointer has
      # already put the highlight on it.
      @list.on_click = -> { pick_highlighted; nil }

      @tabs.hidden = true
      @tabs.on_pick = ->(index : Int32) { turn_to index; nil }

      add @tabs
      add @list
    end

    # Whether a menu is up.
    def showing? : Bool
      open?
    end

    # Puts *entries* up on *app* under *title*.
    #
    # A menu already up is replaced. The scope it pushed is kept.
    def show(app : App, title : String?, entries : Enumerable(Entry)) : Nil
      @extra_keys = [] of {Key, String, Proc(Nil)}
      @pages = [] of {String, Array(Entry)}
      @page = 0
      @tabs.hidden = true
      place
      put_up app, title, entries.to_a
    end

    # Puts *pages* up on *app* under *title*, showing the one at *page*.
    #
    # The box is sized for the widest row and the longest page of them all,
    # so it stays the same size as the pages turn. It hangs from the top of
    # the screen rather than from the middle, `#row_margin` rows down, so a
    # menu of another length puts its names in the same place.
    def show(app : App, title : String?, pages : Array({String, Array(Entry)}),
             page : Int32) : Nil
      return show(app, title, [] of Entry) if pages.empty?

      @extra_keys = [] of {Key, String, Proc(Nil)}
      @pages = pages
      @page = page.clamp 0, pages.size - 1
      @tabs.names = pages.map &.[0]
      @tabs.current = @page
      @tabs.hidden = false
      place top: true
      put_up app, title, pages[@page][1]
    end

    # The name of the page showing, or `nil` for a menu without pages.
    def page_name : String?
      @pages[@page]?.try &.[0]
    end

    # Turns to the page at *index*. Past either end goes round to the other.
    def turn_to(index : Int32) : Nil
      return if @pages.empty?

      @page = index % @pages.size
      @tabs.current = @page
      @entries = @pages[@page][1]
      @offset = 0
      @list.rows = Rows.of @entries
      highlight_first
      rebind if open?
      highlighted
    end

    # Restores a row and, when supplied, a page before it.
    def restore_selection(index : Int32, page : Int32? = nil) : Nil
      if target_page = page
        turn_to target_page if !@pages.empty? && target_page != @page
      end
      select_index index
    end

    # Puts the box in the middle of the screen, or at the top of it.
    private def place(top : Bool = false) : Nil
      point = top ? Layout::AttachPoint::CenterTop : Layout::AttachPoint::Center
      @floating = Layout::Floating.on nil, point, point,
        dy: top ? @row_margin : 0, z: @layer
    end

    # Puts the bindings for the rows showing in place of the old ones.
    #
    # An open menu pushed its bindings onto the focus stack when it went up.
    # That copy is replaced too, or the letters of the page before would
    # still answer.
    private def rebind : Nil
      bindings = choices
      self.keymap = bindings
      @scope.try &.keymap = bindings
    end

    # Puts *entries* up as the rows showing.
    private def put_up(app : App, title : String?, entries : Array(Entry)) : Nil
      @entries = entries
      @offset = 0
      @list.rows = Rows.of @entries
      highlight_first

      self.title = title
      fit_into app.tree.screen, app.tree.policy
      self.keymap = choices

      open app
      highlighted
    end

    # Every row the box has to have room for, on every page.
    private def measured : Array(Entry)
      @pages.empty? ? @entries : @pages.flat_map(&.[1])
    end

    # How many rows the longest page has.
    private def longest : Int32
      @pages.empty? ? @entries.size : @pages.max_of(&.[1].size)
    end

    # Tells `#on_highlight` which row the highlight is on now.
    private def highlighted : Nil
      @on_highlight_index.try &.call(selected_index)
      @on_highlight.try &.call @list.current
    end

    # The row gutter under the current presentation.
    private def row_gutter : Int32
      @navigation.display_shortcuts ? GUTTER : PLAIN_GUTTER
    end

    # How many cells there are between the left edge of the rows and the left
    # edge of the menu.
    #
    # The border and the padding. Something hung off a row by its own left
    # edge has to clear both of them as well as the row.
    def gutter : Int32
      inset.left
    end

    # Sizes the box to its rows and to the screen.
    #
    # The box grows to fit its widest row and to hold every row at once. It
    # stops at the screen less `#column_margin` cells on each side and
    # `#row_margin` rows above and below. What does not fit then scrolls:
    # sideways with the left and right keys, and down with the arrows and the
    # page keys.
    #
    # The title is measured too. It is drawn in the top edge of the border,
    # and a box narrower than its own title has the title cut instead.
    #
    # The row of page names is measured up to `#tabs_width`. A row wider than
    # that slides to keep the page showing in view.
    private def fit_into(screen : Rect, policy : Unicode::WidthPolicy) : Nil
      rows = measured
      widest_row = rows.max_of? { |found| row_gutter + Menu.cells(found.text, policy) } || 0
      widest_row += TAIL if rows.any? &.tail
      widest_row += MIRROR
      widest_row = Math.max widest_row, Math.min(@tabs.wanted, @tabs_width) unless @tabs.hidden?

      @list.widest = Math.max widest_row, Menu.cells(title, policy) + TITLE_SLACK

      widest = Math.max screen.width - 2 * @column_margin, MINIMUM_WIDTH
      tallest = Math.max screen.height - 2 * @row_margin, MINIMUM_HEIGHT

      self.width = Layout::Sizing.fit min: MINIMUM_WIDTH, max: widest
      self.height = Layout::Sizing.fit min: MINIMUM_HEIGHT, max: tallest

      # A menu with pages holds the list at the height of the longest page,
      # less the border and the row of names when the screen is short.
      shown = Math.max(Math.min(longest, @max_rows), 1)
      least = @pages.empty? ? 1 : shown.clamp(1, Math.max(tallest - 3, 1))
      @list.height = Layout::Sizing.fit min: least, max: shown

      @room = Math.min @list.widest, Math.max(widest - inset.horizontal, 0)
    end

    # Sizes the box again for a screen that has changed size.
    #
    # A menu that was up when the terminal was resized keeps the bounds the
    # old screen gave it otherwise. Those bounds may be wider or taller than
    # the screen now is.
    def refit(screen : Rect, policy : Unicode::WidthPolicy) : Nil
      return unless showing?

      fit_into screen, policy
      scroll_by 0
    end

    # How many cells *text* takes under *policy*. Nothing takes none.
    def self.cells(text : String?, policy : Unicode::WidthPolicy) : Int32
      return 0 if text.nil? || text.empty?

      Layout::TextMeasure.measure(text, policy).width
    end

    # How many cells of a row are past the right edge of the box.
    def hidden : Int32
      Math.max @list.widest - @room, 0
    end

    # Moves the rows *cells* sideways. A negative number moves them back.
    #
    # The rows stop where the widest one ends. There is nothing past it to
    # look at.
    def scroll_by(cells : Int32) : Nil
      @offset = (@offset + cells).clamp 0, hidden
    end

    # The title in the border, without the spaces around it.
    def title : String?
      @border.try(&.title).try(&.strip)
    end

    # :ditto:
    def title=(title : String?) : String?
      held = @border || Border.rounded
      self.border = held.with_title(title ? " #{title} " : nil)
      title
    end

    # Takes the menu down without a choice. Runs `#on_choose` with `nil`.
    def cancel : Nil
      return unless open?

      finish nil
    end

    # The keyboard lands on the list, which the arrows move.
    def focusable? : Bool
      false
    end

    # The row *key* picks, or `nil` for a key nothing is under.
    def entry(key : Char) : Entry?
      @entries.find { |found| found.key == key }
    end

    # The bindings a menu answers.
    private def choices : Bindings
      map = Bindings.new

      if @navigation.row_shortcuts
        @entries.each_with_index do |found, index|
          next unless found.enabled
          next unless key = shortcut_for(found)

          map.bind Key.character(key), found.text,
            ->(_context : Context) { finish index; nil }
        end
      end

      bind_keys map, @navigation.previous_row, "the row before",
        ->(_context : Context) { move_to @list.selected - 1, -1; nil }
      bind_keys map, @navigation.next_row, "the row after",
        ->(_context : Context) { move_to @list.selected + 1, 1; nil }
      bind_keys map, @navigation.activate, "pick the highlighted row",
        ->(_context : Context) { pick_highlighted; nil }
      bind_keys map, @navigation.cancel, "leave the menu",
        ->(_context : Context) { finish nil; nil }
      bind_keys map, @navigation.page_up, "a window back",
        ->(_context : Context) { move_to @list.selected - @list.page, -1; nil }
      bind_keys map, @navigation.page_down, "a window on",
        ->(_context : Context) { move_to @list.selected + @list.page, 1; nil }
      bind_keys map, @navigation.first_row, "the first row",
        ->(_context : Context) { move_to 0, 1; nil }
      bind_keys map, @navigation.last_row, "the last row",
        ->(_context : Context) { move_to @entries.size - 1, -1; nil }

      @navigation.previous_tab.each do |key|
        if key.name == Key::Name::Left
          map.bind key, "the rows sideways, back",
            ->(_context : Context) { @pages.empty? ? scroll_by(-1) : turn_to(@page - 1); nil }
        elsif !@pages.empty?
          map.bind key, "the page before",
            ->(_context : Context) { turn_to @page - 1; nil }
        end
      end

      @navigation.next_tab.each do |key|
        if key.name == Key::Name::Right
          map.bind key, "the rows sideways, on",
            ->(_context : Context) { @pages.empty? ? scroll_by(1) : turn_to(@page + 1); nil }
        elsif !@pages.empty?
          map.bind key, "the page after",
            ->(_context : Context) { turn_to @page + 1; nil }
        end
      end

      @extra_keys.each do |(key, description, action)|
        map.bind key, description, ->(_context : Context) { action.call; nil }
      end

      map
    end

    # Adds each key in *keys* to the menu's scope.
    private def bind_keys(map : Bindings, keys : Array(Key), description : String,
                          action : Proc(Context, Nil)) : Nil
      keys.each { |key| map.bind key, description, action }
    end

    # Picks whatever the highlight is on.
    private def pick_highlighted : Nil
      found = @list.current
      return unless found && found.enabled

      finish @list.selected
    end

    # Draws a row with an optional shortcut gutter.
    #
    # The text is written first. Everything else is written over it. A row
    # scrolled sideways slides its text under the gutter and under the marks
    # at the far edge. The key and the marks stay where they are.
    #
    # The highlight covers the text. The color of a mark is part of its
    # meaning. Reversing the gutter would invert that color.
    private def draw_entry(view : View, entry : Entry, lit : Bool) : Nil
      return draw_header(view, entry) if entry.header

      plain = entry.enabled && !entry.faint ? Style::DEFAULT : @disabled_style

      gutter = row_gutter
      view.write gutter - @offset, 0, entry.text, lit ? highlight_for(entry) : plain

      view.write 0, 0, " " * gutter, plain
      mark = entry.mark || SEPARATOR
      if @navigation.display_shortcuts
        shortcut = shortcut_for(entry)
        view.write KEY, 0, shortcut ? shortcut.to_s : " ",
          shortcut && entry.enabled ? @key_style : plain
        view.write MARK, 0, mark.to_s, entry.mark_style || plain
      else
        view.write PLAIN_MARK, 0, mark.to_s, entry.mark_style || plain
      end

      draw_marks view, entry, lit, plain
    end

    # What the text of *entry* is drawn in while the highlight is on it.
    private def highlight_for(entry : Entry) : Style
      entry.enabled && !entry.faint ? Style::DEFAULT.reverse : @disabled_highlight_style
    end

    # Draws a heading from the key's column, over the gutter.
    private def draw_header(view : View, entry : Entry) : Nil
      view.write KEY - @offset, 0, entry.text, @header_style
      view.write 0, 0, " " * KEY, Style::DEFAULT
    end

    # The row's explicit shortcut, or its legacy key when it has one.
    private def shortcut_for(entry : Entry) : Char?
      entry.shortcut || (entry.key == '\0' ? nil : entry.key)
    end

    # Draws the pointer, the mark facing it, and the row's own tail. The
    # cell between the tail and the pointer is cleared, so a row too long
    # for the box shows no letter beside its tail.
    private def draw_marks(view : View, entry : Entry, lit : Bool,
                           plain : Style) : Nil
      near = lit ? @pointer : nil
      far = lit ? @pointed : nil

      view.write POINT, 0, near ? near.to_s : " ", @pointer_style

      edge = view.width - 1
      return if edge < row_gutter

      view.write edge, 0, far ? far.to_s : " ", @pointer_style

      tail = entry.tail
      return unless tail
      return if edge - MIRROR < row_gutter

      view.write edge - MIRROR, 0, tail.to_s, entry.tail_style || plain
      view.write edge - MIRROR + 1, 0, " ", plain
    end

    # Takes the menu down. Runs `#on_choose` with *key*.
    #
    # The keymap goes with it. A closed menu that kept its bindings would
    # answer again on the next press of the same key, before the next frame
    # rebuilt the focus ring.
    private def finish(index : Int32?) : Nil
      key = index ? @entries[index]?.try(&.key) : nil
      chosen = @on_choose
      indexed = @on_choose_index
      @extra_keys = [] of {Key, String, Proc(Nil)}
      self.keymap = nil
      close

      chosen.try &.call(key)
      indexed.try &.call(index)
    end
  end
end
