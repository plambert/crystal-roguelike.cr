require "../../crystal-roguelike"

module Roguelike::Ui
  # A command waiting for a direction.
  enum Pending
    Open
    Close

    # `G`, walking that way until something is worth stopping for.
    Run
  end

  # A command waiting for a square to be aimed at.
  enum Aiming
    # `f`, firing the readied ranged weapon.
    Fire

    # `t`, throwing what the person chose.
    Throw

    # `z`, zapping a wand that needs a square to aim at.
    Zap

    # `r`, a scroll already read that wants a square.
    Read

    # `_`, a square to walk to.
    Travel
  end

  # Everything the game shows. Everything the keys do. No device anywhere.
  #
  # `Session` owns a terminal, a frame loop and the mouse. This class owns the
  # rest. The split lets a spec press keys at the code the game runs. A spec
  # does not press keys at a copy of that wiring.
  #
  # This class decides nothing about the game. Every rule belongs to `Game`.
  # This class reads what `Game` did, puts it on the screen, and tells the
  # caller what the terminal needs to hear.
  class Play
    # The run.
    getter game : Game

    # The regions being drawn in.
    getter screen : Screen

    # Which panel has the focus.
    getter ring : FocusRing

    # The window the floor is played in.
    getter map : MapPane

    # The menu of actions for a square, put up by a right click or `m`.
    getter context_menu : Widgets::PointMenu

    # The readout of what is on one square.
    getter examine : ExaminePane

    # What is underfoot and what is in sight.
    getter nearby : NearbyPane

    # What points the readout. The pointer or the keyboard.
    getter examiner : Examiner

    # What the mouse pointer is doing.
    getter pointer : Pointer

    # What the character is, stacked down the sidebar.
    getter character : CharacterPane

    # What has just happened. A turn that says more than the pane shows
    # parks it on the first new line.
    getter pager : Widgets::Pager

    # The list of things to choose from, when there is one.
    getter menu : Widgets::Menu

    # The selectable menu adapter used by modern catalogs and item lists.
    getter selection_menu : Widgets::ValueMenu(ModernChoice)

    # The release notes, drawn over the title screen.
    getter news_page : NewsPage

    # The options screen, which `o` at the title and `O` in play open.
    getter options_screen : OptionsScreen

    # Pushes the options to whatever runs the game after each change on the
    # options screen. `Session` sets this to apply them to itself.
    property on_options : Proc(Options, Nil) = ->(options : Options) { options.apply; nil }

    # Runs when a catalog command asks to open Help.
    property on_help : Proc(Nil)? = nil

    # Runs when a catalog command asks to toggle mouse reporting.
    property on_mouse : Proc(Nil)? = nil

    # How many colors the theme editor's picker offers. `Session` sets
    # `Indexed256` on a terminal without 24 bit color.
    property color_depth : Widgets::Depth = Widgets::Depth::TrueColor

    # The one-key question, when there is one.
    getter prompt : Widgets::Prompt

    # The question a line is typed into, when there is one. The character's
    # name is asked for through this.
    getter entry : Widgets::Entry

    # Where the run is saved, or `nil` for a run that is not saved.
    #
    # `Session` gives a run the store under the person's home. A spec gives
    # one a store on a temporary directory, or none at all, so that nothing
    # a spec does writes to a person's saved characters.
    getter store : Save::Store? = nil

    # The lock on the character being played, or `nil` before one is named
    # and after the run is retired. See `Save::Lock`.
    getter lock : Save::Lock? = nil

    # How the flames waver. `Session` advances it on a timer.
    getter flicker : Flicker

    # Every message of the run, in a box.
    getter history : HistoryPane

    # The debug console. `nil` unless `--debug-console` was passed.
    #
    # Nothing is built when it is off, so there is no box in the tree and the
    # key that opens one is never bound.
    getter console : ConsolePane? = nil

    # The title screen, and the screen the run ends with.
    getter placard : Placard

    # What hangs beside a sidebar row the pointer is over.
    getter tooltip : Tooltip

    # What the pointer is over in the sidebar, as the rows last reported it.
    #
    # A row records itself here when the pointer crosses it, and `#pointed`
    # reads it once the event has been through the whole tree. That is the
    # one place that decides whether the box goes up or comes down.
    @detailed : {Widgets::Widget, Array(String)}? = nil

    # What the rows of the menu now up are about, by the key that picks each.
    #
    # A row with no item behind it is not in here. The apply menu has one row
    # per wall sconce, and a sconce is a fixture rather than something
    # carried.
    @listed : Hash(Char, Listing) = {} of Char => Listing

    # The page each list of carried items was left on, by its title.
    @left_on = {} of String => String

    # Whether the person asked for another run when this one ended.
    #
    # `Session` reads this once `#finished?` is true. A run that was quit
    # rather than ended answers false.
    getter? again : Bool = false

    # What the map is pointing at, and the way there.
    #
    # *route* starts on the character's own square and is empty when no way
    # there is known. *goal* is the square the person picked, which is not the
    # last square of the route when the way stops short of it. *turn* is when
    # it was worked out.
    private record Pointing,
      floor : String,
      goal : {Int32, Int32},
      route : Array({Int32, Int32}),
      turn : Int32 do
      # Whether the route is worth walking.
      def walkable? : Bool
        @route.size > 1
      end
    end

    # Where the map is pointing. `nil` when it points nowhere.
    #
    # This is a plan rather than part of the run, so a turn passing drops it.
    # The floor it was worked out over has moved on by then.
    @pointing : Pointing? = nil

    # The way an explore walk is heading, from the character's square to its
    # goal, on *floor* as of *turn*.
    #
    # The game drew it, so it draws fainter than a way the person drew, and
    # the two never show at once.
    record Trail,
      floor : String,
      route : Array({Int32, Int32}),
      turn : Int32

    # The shortest way explore has to be heading for `#trail` to draw it, in
    # steps. A way of one or two steps goes by too fast to read.
    TRAIL_STEPS = 3

    # Where explore is heading. `nil` when it is not drawn.
    #
    # Each step of an explore walk sets it again. Once the walk is over it
    # stays up for `ROUTE_FADE`, and a turn passing or the person doing
    # something else takes it off sooner.
    getter trail : Trail? = nil

    # How long the camera rests on each cell while it slides.
    GLIDE = 25.milliseconds

    # How long a missile rests on a square while a shot is drawn.
    #
    # It is a third of a stride. An arrow crosses ground faster than a
    # person walks it. A shot drawn at walking pace is too slow to read as a
    # shot.
    SHOT = 15.milliseconds

    # One missile and the floor as it was when the missile left the hand.
    #
    # `Game` announces a missile before it lands, and `#announced` takes
    # this then. *frozen* is how the squares in *sight* looked, *player* is
    # where the character stood, and *written* is how many lines the log had
    # taken. The flight is drawn over that picture, and what the missile did
    # shows once it has got there.
    private record Frame,
      missile : Roguelike::Missile,
      sight : Vision,
      frozen : Hash({Int32, Int32}, Look),
      player : {Int32, Int32},
      written : Int32

    # The missiles the last command sent and the screen has not drawn yet.
    #
    # `#refresh` takes them. A command that sent nothing leaves this empty
    # and the screen is drawn at once.
    @frames : Array(Frame) = [] of Frame

    # The missiles being drawn, which one is in the air, and how far along
    # its path it has got.
    private record Flying,
      frames : Array(Frame),
      frame : Int32,
      index : Int32

    # The missiles being drawn, or `nil` when nothing is in the air.
    @flying : Flying? = nil

    # The timer for the next square of the flight. `nil` when nothing is in
    # the air.
    @flight_timer : UInt64? = nil

    # Whether a flight has the message pane holding nothing for now.
    #
    # The lines a command wrote pile up unread while its missiles cross the
    # floor, and the pane holds for them once the last has landed. A walk
    # defers the pane the same way, and one that already had it deferred
    # keeps it.
    @flight_deferred : Bool = false

    # The frame rate: the least wall-clock time between two moves the person
    # did not make one key at a time, while `FrameRate.on?`. About sixteen
    # moves a second. Zero holds nothing back and waits for nothing.
    #
    # A walk drawn all at once reads as the character jumping from one end
    # of a corridor to the other, and the squares crossed on the way are what
    # a person is watching for. This is slow enough for a person to see where
    # a walk has got to and press a key within a square or two of where they
    # meant to stop. `#frame_interval` holds the value in use.
    FRAME_INTERVAL = 60.milliseconds

    # The frame rate this session holds walks to. `Play#stride` reads it
    # once for each step, and nothing else reads it.
    property frame_interval : Time::Span = FRAME_INTERVAL

    # The monotonic clock the frame rate is measured on. A spec puts in one
    # it moves by hand.
    property clock : Proc(Time::Instant) = -> { Time.instant }

    # How long a walk waits after an explore step taken in place that wrote
    # nothing to the log.
    #
    # The rule under the map says what the step did, and this is about long
    # enough for a person who has not seen it before to read it. A step that
    # wrote a line waits only for the frame rate, because the log says what
    # it did.
    #
    # A run of the same step back to back waits once. The text stays up
    # for the rest of the run, which goes at the frame rate.
    HOLD = 250.milliseconds

    # What an explore, a travel or a rest is doing, for the rule under the
    # map. `nil` when none is going on.
    getter doing : String? = nil

    # The step in place that last waited `HOLD`, while the walk is still
    # taking it back to back. `nil` once any other step comes between.
    @held : Step? = nil

    # The walk being drawn, or `nil` when nothing is walking.
    @walk : Game::Walk? = nil

    # The timer chain for the next step of a walk.
    @walk_timer : Widgets::RecurringTimer = Widgets::RecurringTimer.new

    # How long one batch of rest turns is drawn for.
    #
    # It is a third of a stride. A rest can run for hundreds of turns and
    # nothing on the screen changes but the hit points, so it is drawn faster
    # than a walk. A rest drawn at walking pace would be half a minute of
    # watching a meter.
    BREATH = 15.milliseconds

    # The most turns of rest one batch takes.
    BREATH_MOST = 128

    # How much the batch grows from one callback to the next.
    BREATH_GROWTH = 1.4

    # The largest callback number the growth is figured for.
    #
    # The batch is at `BREATH_MOST` well before this, and the power of a
    # larger number overflows.
    BREATH_GROWTHS = 16

    # The share of the turns left over that one batch takes.
    BREATH_SHARE = 8

    # How long one batch of rest turns runs for.
    #
    # A key pressed during a rest is read between one batch and the next, so
    # this is how long the person waits for it.
    BREATH_BUDGET = 120.milliseconds

    # How long a recorded run waits between two actions, by speed.
    #
    # The four numbers between the ends are a first guess. Speed five has no
    # pause at all, and `#hurried` is what paces it instead.
    VIEW_SPEEDS = [
      2000.milliseconds,
      500.milliseconds,
      125.milliseconds,
      30.milliseconds,
      Time::Span.zero,
    ]

    # Which speed a recorded run starts at.
    VIEW_SPEED = 3

    # How long the fastest speed performs actions for between two repaints.
    #
    # One repaint is about 77 ms and one action is about 1 ms, so the repaint
    # is what sets the rate. This budget puts about a hundred actions between
    # two of them.
    VIEW_BUDGET = 100.milliseconds

    # How long the fastest speed waits before it takes the next batch.
    VIEW_TICK = 1.millisecond

    # The recorded run being played back, or `nil` in a run being played.
    getter viewer : Replay::Viewer? = nil

    # The timer chain for the next recorded action.
    @playback_timer : Widgets::RecurringTimer = Widgets::RecurringTimer.new

    # Whether the recorded run is playing rather than standing still.
    getter? playing_back : Bool = false

    # Which speed the recorded run plays at, from 1 to 5.
    getter view_speed : Int32 = VIEW_SPEED

    # Whether the difference between the file and the run has been said.
    @told_trouble : Bool = false

    # The rest being drawn, or `nil` when nothing is resting.
    @rest : Game::Rest? = nil

    # The timer chain for the next batch of rest turns.
    @rest_timer : Widgets::RecurringTimer = Widgets::RecurringTimer.new

    # How many batches of the rest being drawn have gone already.
    @breaths : Int32 = 0

    # What holds the keyboard while a walk is drawn.
    getter interrupt : Interrupt = Interrupt.new

    # What holds the keyboard while the camera pans. A key ends the pan and
    # then goes where it was going.
    getter hurry : Interrupt = Interrupt.new

    # How long the camera rests on each frame of a pan. `MapPane::PAN_FRAMES`
    # of these is about a quarter of a second.
    PAN = 30.milliseconds

    # The timer for the next frame of a pan. `nil` when nothing is panning.
    @pan_timer : UInt64? = nil

    # How long the square of a creature pointed at in the Seen list stays lit,
    # and then dark.
    BLINK = 500.milliseconds

    # The square lit for the Seen row under the pointer. `nil` when the
    # pointer is on no creature's row.
    @spotted : {Int32, Int32}? = nil

    # The timer for the next blink of that square. `nil` when nothing blinks.
    @blink_timer : UInt64? = nil

    # How long a route drawn by a click stays lit with nothing else happening.
    # A turn or another click comes first.
    ROUTE_FADE = 4.seconds

    # The timer that takes the drawn route off. `nil` when none is armed.
    @fade_timer : UInt64? = nil

    # How long the pointer rests on one map square before the hover box goes
    # up. A pointer crossing the map rests on no square that long, so it
    # draws nothing on the way.
    HOVER_DWELL = 330.milliseconds

    # Whether the items on the square under the pointer go in a box beside
    # it rather than in the info panel. The `hover` option holds it between
    # runs, and `` ` `` turns it on and off.
    getter? hovering : Bool = false

    # The box that shows them.
    getter hover_box : HoverBox

    # The cell the pointer is resting on while hover mode waits to put the
    # box up, or has put it up. `nil` when nothing is waiting.
    @dwell_cell : {Int32, Int32}? = nil

    # The turn the pointer came to rest on. A turn passing takes the box down.
    @dwell_turn : Int32 = 0

    # The timer that puts the hover box up. `nil` when none is armed.
    @dwell_timer : UInt64? = nil

    # A right button held down on the map: the cell it went down on and the
    # camera at that moment. *moved* is true once the pointer has gone more
    # than a cell from where it went down, which is what makes the press a
    # drag rather than a click.
    private record Drag, from : {Int32, Int32}, camera : {Int32, Int32}, moved : Bool = false

    # The drag under way. `nil` when the right button is up.
    @drag : Drag? = nil

    # The rows of the context menu while it is up, and the square it is for.
    @context_rows : Array(ContextRow) = [] of ContextRow
    @context_spot : {Int32, Int32}? = nil

    # The verb a walk is taking the character to do. `nil` when none is.
    #
    # It lives and dies with `@walk`. Anything that stops the walk puts it
    # away, except the walk reaching the square it was sent to.
    @errand : ContextErrand? = nil

    # Where the camera was before the first drag moved it, and the turn it was
    # dragged on. `nil` when the camera has not been dragged.
    #
    # The next turn, or `Escape`, puts the camera back here.
    @home : {Int32, Int32}? = nil
    @home_turn : Int32 = 0

    # The last teleport the camera panned for. A turn is refreshed many times,
    # and the pan is for the first.
    @panned : Event::Teleported? = nil

    # The timer chain for the next cell of a camera drift.
    @glide_timer : Widgets::RecurringTimer = Widgets::RecurringTimer.new

    # The application this play is drawn on.
    #
    # The owner sets this once it has built an `App`. A question needs it to
    # push a focus scope, and the log arms its frames on it.
    def app=(app : Widgets::App?) : Widgets::App?
      log_panel.app = app
      @ring.app = app
      @app = app
    end

    # The application, or a failure saying the owner never set one.
    private def application : Widgets::App
      app = @app
      raise "Play#app has not been set" unless app

      app
    end

    # :ditto:
    getter app : Widgets::App? = nil

    # A command waiting for a direction. `nil` when none is.
    getter pending : Pending? = nil

    # A command waiting for a square to be aimed at. `nil` when none is.
    getter aiming : Aiming? = nil

    # The letter of what is being thrown or zapped. `nil` while firing,
    # which takes its ammunition from the quiver rather than from a letter.
    @chosen : Char? = nil

    # How far what is being aimed goes.
    @reach : Int32 = 0

    # What the last throw let go, for `T` under the modern controls.
    #
    # It names the item the way an emptied quiver does, so it still matches
    # once the stack it came from is used up and another turns up. It lasts
    # for the session and is not saved.
    @last_thrown : Equipment::Remembered? = nil

    # Whether the run should end.
    #
    # The person asked to leave, or the game ended, and the final question has
    # been answered.
    getter? finished : Bool = false

    # Where the camera was before a question moved it. `nil` when no question
    # has moved it.
    @parked : {Int32, Int32}? = nil

    # Whether the screen the run ends with has been put up.
    @ended : Bool = false

    # Whether the run has been written out since it ended.
    #
    # A run that ends on a staircase is saved twice: once by the command that
    # ended it and once by the screen that reports it. Retiring twice would
    # leave two endings on disk for one death.
    @retired : Bool = false

    # How many turns pass between saves the game writes on its own.
    #
    # The clock counts game turns, so a run and its replay save at the same
    # points. Any save sets the clock back, a staircase as well as this one.
    AUTOSAVE_EVERY = 500

    # The turn the run was last written on, or loaded on.
    @kept_turn : Int32 = 0

    # How many times the name question has been asked this run.
    #
    # It names the stream the offered name is rolled from, so every question
    # offers a different one.
    @suggested : Int32 = 0

    # The release notes the title screen offers, newest first. The title menu
    # has no row for them while this is empty.
    property news : Array(WhatsNew::Section) = [] of WhatsNew::Section

    # The name the question is offering. `Enter` on an empty line takes it.
    @offered : String = ""

    # Which saved character each title row carries on, by the key that picks
    # it. The row that starts a new character is in no key here.
    @carrying : Hash(Char, String) = {} of Char => String

    # The scroll that has been read and is waiting for a square.
    #
    # `Game#asking` holds the same scroll, and the answer goes there. This
    # field is here because `#stop_aiming` has to know whether backing out
    # gives a scroll up. `#loose` clears it before it sends the answer, so
    # one aim is not both given up and answered.
    @aimed : Item? = nil

    # The name the last run ended under, offered once to the next one.
    #
    # A character who died or won has had their file moved out of the way, so
    # the name is free again. Somebody who answered "play again" usually
    # wants the same name, and typing it out a second time is work the game
    # can do for them.
    property previous_name : String? = nil

    # The size of the screen, as `#fit` was last told it.
    @columns : Int32 = 0
    @rows : Int32 = 0

    def initialize(@game : Game, console : Bool = false)
      @kept_turn = @game.turn
      @screen = Screen.new
      @ring = FocusRing.new @screen
      @map = MapPane.new @game.floor
      @screen.show @map.grid

      @character = CharacterPane.new
      @examine = ExaminePane.new
      @character.letterless = modern_controls?
      @examine.control_scheme = control_scheme
      @nearby = NearbyPane.new
      @info_panel = InfoPanel.new @character.sections + @nearby.sections + [@examine.section]
      @examiner = Examiner.new @map, @examine
      @examiner.lore = @game.lore
      @examiner.game = @game
      @game.on_flight = ->announced(Roguelike::Missile)
      @pointer = Pointer.new

      @flicker = Flicker.new @game.world.seed
      @map.flicker = @flicker

      @pager = build_log

      @interrupt.on_key = -> { interrupted }
      @hurry.passes = true
      @hurry.on_key = -> { stop_panning }

      # Both are floats. `Overlay#open` puts one in the tree the first time it
      # is used.
      @prompt = Widgets::Prompt.new
      @entry = Widgets::Entry.new
      @menu = Widgets::Menu.new
      @selection_menu = Widgets::ValueMenu(ModernChoice).new @menu,
        modern_controls? ? Widgets::Navigation.selectable : Widgets::Navigation.new
      @menu.pointer_style = Palette.pointer_mark
      @news_page = NewsPage.new
      @options_screen = OptionsScreen.new
      @menu.disabled_style = Palette.dimmed
      @menu.disabled_highlight_style = Palette.dimmed_selected
      @history = HistoryPane.new
      @history.control_scheme = control_scheme
      @history.accents = ->BlessingWords.accents(String)
      @placard = Placard.new
      @tooltip = Tooltip.new
      @hover_box = HoverBox.new
      @context_menu = Widgets::PointMenu.new
      @context_menu.disabled_style = Palette.dimmed
      @context_menu.on_choose = ->(index : Int32) { chose_context index; nil }
      @context_menu.on_dismiss = -> { dismissed_context; nil }
      watch_the_log
      build_info
      @hover_box.held_back = -> { modal? }

      if console
        pane = ConsolePane.new @game
        pane.on_command = -> { after_command }
        @console = pane
      end

      refresh
    end

    # The tree. A caller builds an `App` over it.
    def root : Widgets::Widget
      @screen.root
    end

    # The bindings that belong to the game rather than to the application.
    def bindings : Widgets::Bindings
      own = Widgets::Bindings.new
      unless modern_controls?
        own = Keys.examining(self).merge Keys.preferring(self)
      end
      found = sections.reduce(own) { |held, section| held.merge section.bindings }
      found.merge unlisted
    end

    # The keys this run answers that the help screen leaves out. A recorded
    # run has none.
    def unlisted : Widgets::Bindings
      @viewer || modern_controls? ? Widgets::Bindings.new : Keys.unlisted(self)
    end

    # The keys this run answers, in the groups the help screen shows, less
    # the examine keys, which belong with the application's own.
    #
    # A recorded run keeps moving, for the cursor, and gets the keys that
    # drive it. Every key that would take a turn is gone, because the only
    # actions a recorded run performs are the ones in the file.
    def sections : Array(Keys::Section)
      return Keys.modern_sections(self) if modern_controls?

      if @viewer
        return [
          Keys::Section.new("panels", Keys.panels(self)),
          Keys::Section.new("map", Keys.map_panel(self)),
          Keys::Section.new("info panel", Keys.info_panel(self)),
          Keys::Section.new("log", Keys.log_panel(self)),
          Keys::Section.new("moving", Keys.moving { |direction| view_move direction }),
          Keys::Section.new("playing the run", Keys.viewing(self)),
        ]
      end

      found = [
        Keys::Section.new("panels", Keys.panels(self)),
        Keys::Section.new("map", Keys.map_panel(self)),
        Keys::Section.new("info panel", Keys.info_panel(self)),
        Keys::Section.new("log", Keys.log_panel(self)),
        Keys::Section.new("moving", Keys.moving { |direction| step direction }),
        Keys::Section.new("time", Keys.timing(self)),
        Keys::Section.new("getting about", Keys.exploring(self)),
        Keys::Section.new("doors and stairs", Keys.passing(self)),
        Keys::Section.new("character", Keys.wearing(self)),
        Keys::Section.new("items", Keys.handling(self)),
        Keys.in_the_pack,
        Keys.in_the_food_bag,
        Keys.in_the_search,
        Keys::Section.new("aiming", Keys.aiming(self)),
        Keys::Section.new("messages", Keys.reading(self)),
      ]
      found << Keys::Section.new("debug", Keys.debugging(self)) if @console
      found
    end

    # Puts the title screen up. The owner calls this once, before the run.
    #
    # It is a menu. The first row starts a new character, which is what
    # `Enter` takes, and every row after it is a saved character to carry on,
    # most recently played first. `Escape` quits, and a person who quits here
    # leaves without a run having started, which `Outcome::Playing` already
    # says.
    #
    # The saves are rows rather than a list to read, so a name is picked
    # rather than typed. A person carrying a character on no longer has to
    # spell it the way they spelled it the first time.
    def show_title : Nil
      return show_modern_title if modern_controls?

      clear_modern_menu
      @selection_menu.navigation = Widgets::Navigation.new
      @menu.on_choose_index = nil
      @menu.on_highlight_index = nil
      held = saved
      @carrying = {} of Char => String

      @menu.on_choose = ->(key : Char?) do
        chose_at_title key
        nil
      end

      # A narrow margin. The title screen is the whole screen, the title in
      # its border carries the seed, and a long character name should show
      # rather than scroll.
      @menu.column_margin = TITLE_MARGIN
      @menu.on_highlight = nil
      @menu.show application, Placards.title_bar(@game.world.seed),
        title_rows(held)
    end

    # The rows the title menu offers.
    #
    # A new character first, every saved character after it, then the
    # options and what is new, and leaving last. The two ends keep their keys whatever is in the store, so the
    # saves take what is left.
    #
    # A save this build cannot load is listed faint. Picking it opens a page
    # saying why.
    private def title_rows(held : Array(Save::Header)) : Array(Widgets::Menu::Entry)
      rows = [Widgets::Menu::Entry.new Placards::NEW_KEY, Placards::NEW_ROW]
      keys = Widgets::Menu::LETTERS.reject do |key|
        {Placards::NEW_KEY, Placards::QUIT_KEY, Placards::WHATS_NEW_KEY,
         Placards::OPTIONS_KEY}.includes? key
      end

      held.each_with_index do |found, index|
        key = keys[index]?
        break unless key

        @carrying[key] = found.name
        rows << Widgets::Menu::Entry.new key,
          Placards.saved_row(found, open_elsewhere?(found.name)),
          faint: !found.loadable?
      end

      rows << Widgets::Menu::Entry.new Placards::OPTIONS_KEY, Placards::OPTIONS_ROW

      unless @news.empty?
        rows << Widgets::Menu::Entry.new Placards::WHATS_NEW_KEY, Placards::WHATS_NEW_ROW
      end

      rows << Widgets::Menu::Entry.new Placards::QUIT_KEY, Placards::QUIT_ROW
      rows
    end

    # Opens the release notes over the title screen. Closing them puts the
    # title menu back.
    private def show_news(after : Proc(Nil)? = nil) : Nil
      @news_page.news = @news
      @news_page.on_close = after || -> { show_title; nil }
      @news_page.open application
    end

    # Opens the options screen. Closing it runs *after*, or leaves the
    # keyboard where it was with nothing.
    #
    # The interactive game sets `Options.current`. Anything else reads the
    # file each time, so a spec names its own state directory and its own
    # options.
    #
    # *from_title* says the title screen opened it. Otherwise, while a run
    # is being played, the Explore rows change the run's own settings and
    # the "Pickup rules" row the run's own rules.
    def show_options(after : Proc(Nil)? = nil, from_title : Bool = false) : Nil
      screen = @options_screen
      options = Options.current || Options.read(screen.root)
      screen.on_change = @on_options
      screen.on_close = after
      screen.on_warning = ->(warning : String) { say warning; nil }
      screen.on_explore = ->(settings : Explore::Settings) { configure settings; nil }
      screen.on_pickup = ->(rules : Pickup::Rules) { configure rules; nil }

      configure_theme_editor

      playing = !from_title && @viewer.nil? && !@game.over?
      screen.show application, options, (@game.explore_settings if playing),
        (@game.pickup_rules if playing)
    end

    # Sends *settings* to the run as its explore settings.
    def configure(settings : Explore::Settings) : Nil
      return if @viewer || @game.over?
      return if settings == @game.explore_settings

      @game.perform Action::Configure.new(settings)
    end

    # Sends *rules* to the run as its rules of automatic pickup.
    def configure(rules : Pickup::Rules) : Nil
      return if @viewer || @game.over?
      return if rules == @game.pickup_rules

      @game.perform Action::Configure.new(pickup: rules)
    end

    # Gives the run the explore settings and the rules of automatic pickup
    # in the options.
    #
    # A new character, *fresh*, takes both from `options.json`, and the
    # explore settings from `--explore`. A character carried on keeps what
    # is in its save, except the explore settings when `--explore` was
    # typed.
    private def starting_explore(fresh : Bool) : Nil
      options = Options.current
      return unless options

      configure options.pickup if fresh
      return unless fresh || options.overridden?("explore")

      configure options.explore
    end

    # Applies the run's theme settings and the return callback to its editor.
    private def configure_theme_editor(after : Proc(Nil)? = nil) : Nil
      editor = @options_screen.theme_editor
      editor.root = @options_screen.root
      editor.depth = @color_depth
      editor.control_scheme = control_scheme
      editor.on_change = -> { retheme; nil }
      editor.on_close = after
      editor.confirm = ->(question : String, answered : Proc(Char?, Nil)) do
        ask(question, "yn", default: 'n') { |key| answered.call key }
        nil
      end
    end

    # Draws the screen again in the palette as it now stands.
    #
    # Most of what is drawn reads `Palette` on every frame. These pieces copy
    # a style or a color when they are built, so each is handed the new one.
    def retheme : Nil
      @ring.retheme
      @info_panel.retheme
      @character.retheme
      @nearby.retheme
      @map.retheme
      @menu.pointer_style = Palette.pointer_mark
      @menu.disabled_style = Palette.dimmed
      @menu.disabled_highlight_style = Palette.dimmed_selected
      @pager.fresh_style = Palette.message_new
      @pager.badge_style = resting_badge
      @screen.banner.try &.style=(Palette.strong)
      redraw
    end

    # What the row picked at the title screen does.
    private def chose_at_title(key : Char?) : Nil
      return @finished = true if key.nil? || key == Placards::QUIT_KEY
      return show_news if key == Placards::WHATS_NEW_KEY
      return show_options(-> { show_title; nil }, from_title: true) if key == Placards::OPTIONS_KEY

      name = @carrying[key]?
      return ask_the_name unless name

      answered_the_name name
    end

    # Starts as *name*, with no title screen and no question.
    #
    # `--character` passes a name from the command line. A name already in the
    # store carries that character on; any other name starts the run that was
    # dug, under that name.
    def play_as(name : String) : Nil
      answered_the_name name
    end

    # Asks for a tester name, keeps it under *root*, and then runs *after*.
    #
    # An empty line and `Escape` both answer `anonymous`. The game gives
    # every answer a uuid and sets `Tester.current` to the result.
    def ask_the_tester(root : Path, after : Proc(Nil)) : Nil
      @entry.on_answer = ->(answer : String?) do
        tester = Tester.named answer
        tester.write root
        Tester.current = tester
        after.call
        nil
      end

      @entry.ask application, Placards::TESTER_QUESTION,
        placeholder: Tester::ANONYMOUS
    end

    # Whether another window has the character called *name* open. The lock
    # this window holds does not count.
    private def open_elsewhere?(name : String) : Bool
      store = @store
      return false unless store

      held = @lock
      return false if held && held.held? && held.path == store.lock_path(name)

      store.open_elsewhere? name
    rescue ArgumentError
      false
    end

    # Every character in the store, or nothing when there is no store.
    private def saved : Array(Save::Header)
      @store.try(&.characters) || [] of Save::Header
    end

    # Asks who is playing.
    #
    # A name already in the store loads that character. Any other name starts
    # the run that was dug, under that name. `Escape` puts the title screen
    # back: a person who is not sure what to type has not decided to play.
    #
    # *complaint* replaces the question when the last answer was refused, so
    # the box says why rather than going blank and asking the same thing.
    # Asks who is playing, with a name offered for somebody who has not
    # thought of one.
    #
    # The offer sits where the placeholder goes, dimmed, rather than on the
    # line. A name on the line would have to be deleted before a person could
    # type their own, and most people have their own. `Enter` on an empty
    # line takes the offer.
    #
    # A question that was refused comes back with an empty line and a fresh
    # offer, rather than with what was refused still on it. Somebody told
    # their name is taken is about to type a different one.
    private def ask_the_name(complaint : String? = nil) : Nil
      @offered = suggestion

      @entry.on_answer = ->(answer : String?) do
        answered_the_name answer
        nil
      end

      @entry.ask application, complaint || Placards::NAME_QUESTION,
        placeholder: @offered
    end

    # A name to offer somebody who has not thought of one.
    #
    # It is rolled from the run's own seed, so `--seed N` twice offers the
    # same name twice. A name already saved under is rolled past rather than
    # offered, because the question would then refuse its own offer.
    #
    # The counter moves on with every question, so a person who does not like
    # what is offered can back out to the title screen and come in again.
    private def suggestion : String
      carried = @previous_name
      @previous_name = nil
      return carried if carried && !(@store.try(&.holds? carried) || false)

      found = Rng.new(@game.world.seed).derive "name", @suggested
      @suggested += 1

      Names.free found, @store
    end

    # What to do with what was typed at the name question.
    #
    # Two names can make one file name, so a name that would be written over
    # somebody else's save is refused rather than taken. Nobody types a new
    # character's name expecting to lose an old character.
    private def answered_the_name(typed : String?) : Nil
      return show_title if typed.nil?

      name = typed.strip
      name = @offered if name.empty?
      return ask_the_name Placards::NAME_UNUSABLE if Save.slug(name).empty?

      whose = @store.try &.taken_by(name)
      return ask_the_name Placards.taken(whose) if whose

      store = @store
      found = store.try &.header(name)
      return refuse found if found && !found.loadable?
      return refuse_open name unless claimed name

      held = store.try &.held(name)
      return start_as name unless store && held

      found = held.carried store.path(name)
      resume found
      starting_explore fresh: false
      say "Welcome back, #{found.player.name}. Turn #{found.turn}."
    end

    # Says that *held* cannot be loaded by this build. Closing the page puts
    # the title screen back.
    #
    # The file is left as it is. Nothing here writes or moves it.
    private def refuse(held : Save::Header) : Nil
      @placard.on_answer = ->(_key : Char?) { show_title; nil }

      if modern_controls?
        choices = [Widgets::Prompt::Choice.new(Placards::REFUSED_KEY, "Back")]
        @placard.show_named application, Placards::REFUSED_HEADING,
          Placards.refused(held), choices, Placards::REFUSED_KEY,
          footer: "f choose · Esc=Back"
      else
        @placard.show application, Placards::REFUSED_HEADING,
          Placards.refused(held), Placards::REFUSED_KEY.to_s,
          default: Placards::REFUSED_KEY, footer: Placards::REFUSED_FOOTER
      end
    end

    # Takes the lock on *name* for this window. Answers `false` when another
    # window has that character open.
    #
    # A lock this window already holds on the same file is kept. Any other
    # lock it holds is given up once the new one is taken.
    private def claimed(name : String) : Bool
      store = @store
      return true unless store

      wanted = store.lock_path name
      held = @lock
      return true if held && held.held? && held.path == wanted

      taken = store.lock name
      return false unless taken

      held.try &.release
      @lock = taken
      true
    end

    # Gives up the lock on the character, so another window may load it.
    #
    # `Session` calls this as a run ends, and `#keep` once the run is retired.
    def release_lock : Nil
      @lock.try &.release
      @lock = nil
    end

    # Says that *name* is open in another window. Closing the page puts the
    # title screen back.
    private def refuse_open(name : String) : Nil
      @placard.on_answer = ->(_key : Char?) { show_title; nil }

      if modern_controls?
        choices = [Widgets::Prompt::Choice.new(Placards::REFUSED_KEY, "Back")]
        @placard.show_named application, Placards::REFUSED_HEADING,
          Placards.open_elsewhere(name), choices, Placards::REFUSED_KEY,
          footer: "f choose · Esc=Back"
      else
        @placard.show application, Placards::REFUSED_HEADING,
          Placards.open_elsewhere(name), Placards::REFUSED_KEY.to_s,
          default: Placards::REFUSED_KEY, footer: Placards::REFUSED_FOOTER
      end
    end

    # Names the dug character and starts the run.
    private def start_as(name : String) : Nil
      @game.player.name = name
      starting_explore fresh: true
      enter name
      keep
    end

    # Adds the line that names the character after the one that names the
    # dungeon, and shows the opening lines as one batch.
    #
    # A batch taller than the log pane parks it on its first row, and the
    # hold waits until the person has paged to the end.
    private def enter(name : String) : Nil
      line = "#{name} enters the dungeon."
      log = @game.log
      at = log.lines.index Game.arrival(@game.world)
      at ? log.insert(at + 1, line) : log.add(line)

      @shown_written = 0
      @pager.to_newest
      refresh
    end

    # Plays *game* instead of the one this was built on.
    #
    # Everything drawn is built from the game on each refresh, so the panes
    # need no rebuilding. What does need resetting is the state that belongs
    # to no game: a command waiting for a direction, a shot being aimed, and
    # whether the screen a run ends with has been put up.
    def resume(game : Game) : Nil
      resume_game game, preserve_playback: false
    end

    # Changes the run, retaining playback only when the viewer replaced it.
    private def resume_game(game : Game, preserve_playback : Bool) : Nil
      pause_playback unless preserve_playback
      stop_walking
      stop_resting
      stop_gliding

      @game = game
      @map.floor = game.floor
      @examiner.lore = game.lore
      @examiner.game = game
      game.on_flight = ->announced(Roguelike::Missile)
      @console.try &.game = game

      @pending = nil
      @aiming = nil
      @chosen = nil
      @reach = 0
      @last_thrown = nil
      @parked = nil
      @detailed = nil
      @listed.clear
      @ended = false
      @retired = false
      @kept_turn = game.turn

      # The log came back with the run. The person read those lines in the
      # session that wrote them, so none of it counts as arrived, and the
      # pane shows the newest line.
      @shown_written = game.log.written
      @pager.to_newest
      refresh

      look_at_player
    end

    # Writes the run to the store, if there is one.
    #
    # A character with no name is not written. A run holds none until the
    # title screen has been answered, and a spec builds one that never will
    # be.
    #
    # A run that is over is written and then retired, so the last state of it
    # is kept and the name it used is free. A person whose character died
    # starts again under the same name.
    #
    # A store that will not take the file says so in the log and the run goes
    # on. Losing the turn a person is playing because a disk is full is worse
    # than losing the save.
    #
    # *send* false keeps the save on this machine. `#keep_now_and_then` passes
    # it, so only the saves a person chose go in the outbox.
    def keep(send : Bool = true) : Nil
      @kept_turn = @game.turn
      store = @store
      return unless store
      return if @game.player.name.empty?

      return if @retired

      store.write @game, send: send
      return unless @game.over?

      store.retire @game.player.name, @game.outcome
      @retired = true
      release_lock
    rescue error : File::Error | IO::Error | ArgumentError
      @game.log.add "The game could not be saved: #{error.message}"
    end

    # Puts the debug console up, or takes it down. `~` does this.
    #
    # Nothing happens in a run opened without the console, because the key is
    # not bound in one.
    def toggle_console : Nil
      pane = @console
      return unless pane

      pane.fit_into Rect.new(0, 0, @columns, @rows)
      pane.toggle application
    end

    # Puts the floor back on the screen after a console command.
    #
    # `goto` moves the character, `reveal` fills in the map and `light`
    # changes what can be seen. Each shows on the next frame rather than on
    # the next turn, because a command takes no turn.
    private def after_command : Nil
      @map.follow @game.player.x, @game.player.y
      refresh
    end

    # Asks *question*. Runs *answered* with the key the person pressed.
    #
    # The prompt is a modal overlay. It draws a box in the middle of the
    # screen and dims what is behind it.
    def ask(question : String, keys : String, default : Char? = nil,
            &answered : Char? -> Nil) : Nil
      @prompt.on_answer = ->(key : Char?) do
        park_camera_back
        answered.call key
        nil
      end

      clear_the_character
      if modern_controls? && keys == "yn"
        choices = [
          Widgets::Prompt::Choice.new('y', "Yes"),
          Widgets::Prompt::Choice.new('n', "No"),
        ]
        @prompt.ask application, question, choices, default || 'n',
          Widgets::Navigation.selectable
      else
        @prompt.ask application, question, keys, default
      end
    end

    # Puts *entries* up under *title*. Runs *chosen* with the key pressed.
    #
    # *about* is what each row is about, by the key that picks it. A row named
    # in it hangs a box of detail beside the list while the highlight is on
    # it. A menu with nothing in *about* hangs no box at all.
    def choose(title : String, entries : Enumerable(Widgets::Menu::Entry),
               about : Hash(Char, Listing)? = nil,
               &chosen : Char? -> Nil) : Nil
      ready_the_menu about, chosen
      @menu.show application, title, entries
    end

    # Puts *pages* up under *title*, showing the one at *page*. The left and
    # right keys turn the page.
    def choose(title : String, pages : Array({String, Array(Widgets::Menu::Entry)}),
               page : Int32, about : Hash(Char, Listing)? = nil,
               &chosen : Char? -> Nil) : Nil
      ready_the_menu about, chosen,
        top: pages.max_of(&.[1].size) + PAGED_CHROME
      @menu.tabs_width = tabs_room about
      @menu.show application, title, pages, page
    end

    # How wide the row of page names may make the rows of a menu, so the
    # detail box beside it keeps the width its widest lines need.
    #
    # The menu is centered and the detail box hangs one cell to its left. A
    # detail box *d* cells wide fits when the menu leaves d + 1 cells on that
    # side, so the menu is at most screen - 2 * (d + 1) wide. Its border and
    # padding take `Widgets::Menu#gutter` cells on each side, which leaves
    # the rows screen - 2 * (d + 1) - 2 * gutter. At 80 columns a detail box
    # 21 wide leaves the rows 80 - 44 - 4 = 32.
    #
    # The detail box is its widest line plus a border and a padding cell on
    # each side, four cells in all. A menu with no detail box has no cap.
    private def tabs_room(about : Hash(Char, Listing)?) : Int32
      return Int32::MAX if about.nil? || about.empty?

      policy = application.tree.policy
      widest = about.values.max_of do |found|
        lines = Detail.about(@game, found.item, slot: found.slot)
        lines.max_of? { |line| Widgets::Menu.cells(line, policy) } || 0
      end
      detail = (widest + 4).clamp Tooltip::LEAST_WIDTH, Tooltip::WIDTH

      application.tree.screen.width - 2 * (detail + 1) - 2 * @menu.gutter
    end

    # Puts carried *found* up under *title*, with a page for each class of
    # item among them. Runs *chosen* with the key pressed.
    #
    # *note* gives the text to end each row with, such as
    # "(blessing unknown)". A row it answers `nil` for has none.
    def choose(title : String, found : Array({Char, Item}),
               note : Proc({Char, Item}, String?)? = nil,
               &chosen : Char? -> Nil) : Nil
      notes = note ? found.map { |entry| note.call(entry).as(String?) } : nil
      choose_by_class title, listings(found), about(found), notes: notes, &chosen
    end

    # Puts *listings* up under *title*, with a page for each class of item
    # among them after the page that holds them all.
    #
    # Pages turn up only when there are two classes or more. One class has
    # the same rows as the first page, so a row of names would say nothing.
    # *every* gives every class a page, empty or not. An empty page has one
    # dimmed row saying so.
    #
    # The menu opens on the page named *page*, or else on the page it was
    # left on the last time a menu with this title was up.
    #
    # *notes* holds the text to end each row with, in the order of
    # *listings*.
    #
    # *extra* is a row that ends the first page and the food page.
    #
    # The rows come in the order the sort key last picked for *title*. Sorted
    # by class, the first page has a heading before each class.
    private def choose_by_class(title : String, listings : Array(Listing),
                                about : Hash(Char, Listing), every : Bool = false,
                                page : String? = nil, notes : Array(String?)? = nil,
                                extra : Widgets::Menu::Entry? = nil,
                                &chosen : Char? -> Nil) : Nil
      order = sort_order title, listings.map(&.item)
      sorted = order.map { |index| listings[index] }
      pages = class_pages sorted, every, notes.try { |found| order.map { |index| found[index]? } }
      unless sorted.empty?
        headed = with_headers(title, pages[0][1], sorted.map(&.item)) { |text| Widgets::Menu.header text }
        pages[0] = {EVERYTHING, headed}
      end
      if extra
        pages = pages.map do |(name, rows)|
          next {name, rows} unless name == EVERYTHING || name == "food"

          kept = rows.reject(&.==(NOTHING))
          {name, kept << extra}
        end
      end
      if pages.size < 3
        choose title, pages[0][1], about, &chosen
      else
        wanted = page || @left_on[title]?
        at = pages.index { |found| found[0] == wanted } || 0

        choose(title, pages, at, about) do |key|
          @left_on[title] = @menu.page_name || EVERYTHING
          chosen.call key
        end
      end

      offer_sort(title, ItemSort.carried) do |showing|
        choose_by_class title, listings, about, every, showing || page, notes, extra, &chosen
      end
    end

    # The row an empty page shows.
    NOTHING = Widgets::Menu::Entry.new ' ', "nothing", enabled: false, mark: ' '

    # *listings* as pages, each a name and its rows. The first page holds
    # every row. *every* keeps a page for a class with no rows. Each row
    # ends with its note from *notes*.
    private def class_pages(listings : Array(Listing), every : Bool,
                            notes : Array(String?)? = nil) : Array({String, Array(Widgets::Menu::Entry)})
      rows = listed listings
      if notes
        rows = rows.map_with_index do |row, index|
          extra = notes[index]?
          extra ? row.copy_with(text: "#{row.text} #{extra}") : row
        end
      end
      pages = [{EVERYTHING, rows}]

      PACK_CLASSES.each do |name|
        found = rows.zip(listings)
          .select { |(_row, listing)| Play.pack_class(listing.item.kind.item_class) == name }
          .map &.[0]
        pages << {name, found} if every || !found.empty?
      end

      pages.map { |(name, found)| {name, found.empty? ? [NOTHING] : found} }
    end

    # The rows a menu with pages takes besides its list: the border at the
    # top and the bottom, and the row of page names.
    PAGED_CHROME = 3

    # Hooks the menu up to hang *about* off its rows and to run *chosen*.
    #
    # *top* is the height of a menu that hangs from the top of the screen,
    # or `nil` for one in the middle.
    private def ready_the_menu(about : Hash(Char, Listing)?, chosen : Char? -> Nil,
                               top : Int32? = nil) : Nil
      @listed = about || {} of Char => Listing
      @menu.on_choose_index = nil
      @menu.on_highlight_index = nil
      navigation = modern_controls? ? Widgets::Navigation.selectable : Widgets::Navigation.new
      @selection_menu.navigation = navigation
      @menu.column_margin = @listed.empty? ? Widgets::Menu::COLUMN_MARGIN : MENU_MARGIN
      @menu.on_highlight = ->(entry : Widgets::Menu::Entry?) do
        listed_detail entry
        nil
      end

      @menu.on_choose = ->(key : Char?) do
        @listed.clear
        @tooltip.hide
        park_camera_back
        chosen.call key
        nil
      end

      if modern_controls?
        @menu.on_choose = nil
        @menu.on_choose_index = ->(index : Int32?) do
          key = index.try { |selected| @menu.entries[selected]?.try(&.key) }
          @listed.clear
          @tooltip.hide
          park_camera_back
          chosen.call key
          finish_modern_read_choice key
          nil
        end
      end

      clear_the_character top
    end

    # How many columns a menu with a box beside it leaves clear on each side.
    #
    # The box hangs off the list, so the list cannot have the whole screen.
    # This is the narrowest box worth reading, and the gap between it and the
    # menu's border. A wide screen never reaches this: the menu is as wide as
    # its rows and no wider.
    MENU_MARGIN = Tooltip::LEAST_WIDTH + 4

    # How many columns the title menu leaves clear on each side.
    TITLE_MARGIN = 2

    # Hangs the box off the row the menu highlight is on, or takes it down.
    #
    # The box goes to the left of the list, clear of the border and the
    # padding, and level with the row. A row scrolled out of the window takes
    # the box with it, because the offset is from the top of the window rather
    # than from the top of the list.
    private def listed_detail(entry : Widgets::Menu::Entry?) : Nil
      app = @app
      found = entry ? @listed[entry.key]? : nil
      unless app && found
        @tooltip.hide
        return
      end

      list = @menu.list
      @tooltip.show app, list,
        Detail.about(@game, found.item, slot: found.slot),
        dx: -1 - @menu.gutter, dy: list.selected - list.scroll_y
    end

    # The items *entries* are about, by the letter each is carried under.
    private def about(entries : Array({Char, Item})) : Hash(Char, Listing)
      found = {} of Char => Listing
      listings(entries).each { |listing| found[listing.key] = listing }
      found
    end

    # The same for a list whose rows are numbered rather than lettered.
    private def about(items : Array(Item)) : Hash(Char, Listing)
      found = {} of Char => Listing
      items.each_with_index do |item, index|
        letter = Widgets::Menu.letter index
        found[letter] = Listing.new letter, item
      end
      found
    end

    # Moves the camera so that a modal box does not cover the character.
    #
    # A box is drawn in the middle of the screen. The map pane fills the top
    # left of it. A character standing in the middle of the pane would be
    # behind the box, and a person answering a question about what is around
    # them has to see what is around them. A menu with pages hangs from the
    # top instead, and *top* is its height.
    #
    # The camera goes back where it was once the question is answered.
    private def clear_the_character(top : Int32? = nil) : Nil
      return if @parked

      here = @map.camera
      return unless @map.avoid @game.player.x, @game.player.y, modal_area(top)

      @parked = here
    end

    # Puts the camera back where a question found it.
    private def park_camera_back : Nil
      parked = @parked
      return unless parked

      @parked = nil
      @map.camera = parked
    end

    # How tall a band a modal box is assumed to need.
    #
    # A question is one row of text in a bordered box. Three rows hold it.
    # Seven leaves the character clear of it rather than beside it.
    MODAL_ROWS = 7

    # The part of the map pane a modal box covers, in window coordinates.
    #
    # The box is centered on the screen, not on the map pane. The pane starts
    # at the top left corner of the buffer, so a window coordinate of the pane
    # is a buffer coordinate.
    #
    # The band is three quarters of the screen wide. A question sized to its
    # own text is narrower than that. Reserving more than the box needs costs
    # one camera move and never leaves the character behind the box.
    #
    # A menu *tall* rows high that hangs from the top covers a band that
    # starts `Widgets::Menu#row_margin` rows down.
    private def modal_area(tall : Int32? = nil) : Rect
      room = @map.grid.viewport_size
      return Rect.new(0, 0, 0, 0) if room[0] <= 0 || room[1] <= 0 || @columns <= 0

      width = Math.max @columns * 3 // 4, 1
      left = (@columns - width) // 2
      top = tall ? @menu.row_margin : (@rows - MODAL_ROWS) // 2

      Rect.new(left, top, width, tall || MODAL_ROWS)
        .intersect Rect.new(0, 0, room[0], room[1])
    end

    # Asks the person whether to leave. Leaves on yes.
    def confirm_quit : Nil
      ask("Really leave the dungeon?", "yn", default: 'n') do |key|
        next unless key == 'y'

        keep
        @finished = true
      end
    end

    # Puts the examine cursor on the map, or takes it off. `x` does this.
    #
    # A cursor with nowhere else to be starts on the character. The middle of
    # the window is not on the floor at all when the window is larger than the
    # floor.
    def toggle_examine : Nil
      @examiner.toggle @game.player.at
    end

    # Where the terminal's own cursor belongs, in buffer coordinates. `nil`
    # hides it.
    #
    # The examine cursor wins. Both it and the pointer point at one readout,
    # so a pointer over the map is on the examine cursor's own square
    # anyway.
    #
    # The pointer takes it when there is no examine cursor. Reverse video
    # alone is easy to miss on a screen full of glyphs.
    #
    # A modal takes it back. Whatever has the focus inside the box is what the
    # person is answering. A cursor left out on the map says the map is what
    # they are answering.
    def cursor : {Int32, Int32}?
      return if modal?

      @examiner.screen_spot || @pointer.cursor
    end

    # Whether a box is holding the keyboard. A question and a list each do.
    def modal? : Bool
      @prompt.asking? || @entry.asking? || @menu.showing? || @placard.showing? ||
        @context_menu.open? || @history.showing? || @options_screen.showing? ||
        (@console.try &.showing? || false) || (@search_pane.try &.showing? || false)
    end

    # Puts the camera on the character.
    #
    # The owner calls this once the tree has been laid out. It cannot run
    # before. An unmeasured window is nothing by nothing. Centring on a square
    # in a window of no size leaves the camera on the square. It does not
    # clamp against the edge of the floor.
    def look_at_player : Nil
      @map.center_on @game.player.x, @game.player.y
    end

    # One step of a movement key.
    #
    # A command waiting for a direction takes the key first. The examine
    # cursor takes it next. A person reading the floor is not walking about
    # it. The character takes it otherwise.
    #
    # A step that does not happen takes no turn.
    def step(direction : Direction) : Nil
      return if pan_search direction

      waiting = @pending
      if waiting
        @pending = nil
        act waiting, direction
        return
      end

      if @examiner.cursoring?
        @examiner.move direction
        show_aim if @aiming
        return
      end

      # A blocked step says why. The pane has to be redrawn either way.
      done = @game.perform stepping(direction)
      blocked = done.step.try &.blocked?
      @map.follow @game.player.x, @game.player.y unless blocked
      refresh
      offer_to_break direction if blocked
    end

    # Asks whether to break down the door *direction*, once a step into it
    # has found it will not open.
    #
    # A yes swings at it, and every later step into it swings again without
    # asking. A character with nothing in hand is told they need a weapon.
    private def offer_to_break(direction : Direction) : Nil
      return unless @game.stuck? direction
      return say Game::BARE_DOOR unless @game.armed?

      ask("Break it down?", "yn", default: 'n') do |key|
        next unless key == 'y'

        @game.perform Action::Break.new(direction)
        refresh
      end
    end

    # The action a movement key sends.
    #
    # A step into a creature the character can see is a swing at that square.
    # Every other step is a move. Nothing about the key changes. A person
    # presses the same key and the game records which of the two it was.
    private def stepping(direction : Direction) : Action
      player = @game.player
      wanted = direction.from player.x, player.y
      return Action::Move.new direction unless @game.melee? wanted[0], wanted[1]

      Action::MeleeAttack.new wanted
    end

    # Passes the turn. `.` does this.
    #
    # A command waiting for a direction takes the key back instead, the way a
    # movement key does. Nothing else waits: a person reading the floor with
    # the examine cursor is not spending turns.
    def wait : Nil
      if @pending
        @pending = nil
        refresh
        return
      end

      @game.perform Action::Wait.new
      refresh
    end

    # Drinks one unit from the waterskin. `D` does this, and `Ctrl+D` under
    # modern controls.
    def drink_water : Nil
      return if @viewer
      if @pending
        @pending = nil
        refresh
        return
      end

      @game.perform Action::Drink.new
      refresh
    end

    # Rests turn after turn until the character is healed. `R` does this.
    #
    # A command waiting for a direction takes the key back instead, the way a
    # movement key does.
    #
    # A rest that cannot start says why. A character at full health has
    # nothing to rest for, and one who can see a creature has something else
    # to do.
    def rest : Nil
      if @pending
        @pending = nil
        refresh
        return
      end

      found = @game.resting
      halt = found.halt
      return start_resting found unless halt

      say Play.refused_rest halt
    end

    # What a rest that never started says.
    def self.refused_rest(halt : Halt) : String
      case halt
      when .healed?   then "You are already as well as you are going to get."
      when .in_sight? then "You cannot rest with a creature in sight."
      else                 "You cannot rest now."
      end
    end

    # Fills the waterskin at the fountain underfoot, a turn for each unit,
    # until it is full or something stops it.
    #
    # It runs on the rest timer, so a key pressed part way through stops it
    # and a creature coming into view stops it.
    def fill_skin : Nil
      if @pending
        @pending = nil
        refresh
        return
      end

      complaint = @game.cannot_refill
      return say complaint if complaint

      found = @game.filling
      halt = found.halt
      return start_resting found unless halt

      say Play.refused_fill halt
    end

    # What a fill that never started says.
    def self.refused_fill(halt : Halt) : String
      case halt
      when .in_sight? then "You cannot fill your waterskin with a creature in sight."
      when .filled?   then "Your waterskin is full."
      else                 "You cannot fill your waterskin now."
      end
    end

    # Drinks from the fountain underfoot. No turn passes.
    def drink_fountain : Nil
      complaint = @game.cannot_drink_fountain
      return say complaint if complaint

      @game.perform Action::Quench.new
      refresh
    end

    # Drinks from the fountain underfoot when thirsty, then fills the skin.
    # `U` does this in the traditional controls.
    def use_fountain : Nil
      return say "There is no fountain here." unless @game.at_fountain?

      drank = @game.cannot_drink_fountain.nil?
      @game.perform Action::Quench.new if drank

      complaint = @game.cannot_refill
      if complaint.nil?
        fill_skin
      elsif drank
        refresh
      else
        say complaint
      end
    end

    # Starts *rest* and takes its first turn.
    #
    # The keyboard goes to `#interrupt` while the rest goes on, the way it
    # does during a walk. Every binding the application has is out of reach
    # until the rest stops, so a key pressed part way through stops it.
    private def start_resting(rest : Game::Rest) : Nil
      stop_resting
      stop_trailing
      @rest = rest
      @breaths = 0
      @doing = rest.filling? ? "Filling your waterskin" : "Resting"
      @interrupt.grab @app
      @pager.deferred = true

      breathe
    end

    # How many turns of rest one batch takes.
    #
    # *breaths* is how many batches have gone already. The batch starts at
    # one turn and grows by `BREATH_GROWTH` each callback, up to
    # `BREATH_MOST`. The first turns of a rest are drawn one at a time, and
    # the middle of a long rest goes by in large batches.
    #
    # *missing* is the hit points the character is short of their maximum,
    # and *regeneration* is the turns one hit point takes. Their product is
    # about how many turns of rest are left. A batch takes a
    # `BREATH_SHARE` of that at most, so a rest slows down as it ends and
    # the last hit points are drawn as they come back.
    #
    # The answer is never less than one turn.
    def self.breath_size(breaths : Int32,
                         missing : Int32,
                         regeneration : Int32) : Int32
      growing = (BREATH_GROWTH ** Math.min(breaths, BREATH_GROWTHS)).to_i
      growing = Math.min growing, BREATH_MOST
      left = missing * regeneration // BREATH_SHARE

      Math.max Math.min(growing, left), 1
    end

    # Takes a batch of rest turns, draws them, and arms the next batch.
    #
    # An application with no clock cannot arm one, so the whole rest happens
    # inside this call instead. A spec then reads the hit points without
    # having to drive a timer.
    private def breathe : Nil
      loop do
        rest = @rest
        return unless rest

        going = inhale rest

        # The rest is put away before the screen is drawn, so the pane is
        # free to hold on the lines the last turn wrote.
        stop_resting unless going
        refresh
        return unless going

        app = @app
        if app
          return if @rest_timer.after(app, BREATH) { breathe }
        end
      end
    end

    # Takes one batch of turns of *rest*. Answers whether it is still going.
    #
    # The batch ends the moment the rest stops. It also ends once
    # `BREATH_BUDGET` is spent, however many turns `Play.breath_size` asked
    # for, which bounds how long a keypress waits on a slow floor.
    private def inhale(rest : Game::Rest) : Bool
      player = @game.player
      size = if rest.filling?
               Play.breath_size @breaths,
                 Sustenance::Tuning::SKIN_UNITS - player.sustenance.water, BREATH_SHARE
             else
               Play.breath_size @breaths,
                 (player.max_hit_points - player.hit_points).ceil,
                 player.regeneration
             end
      @breaths += 1

      started = Time.instant
      size.times do
        return false unless @game.linger rest
        break if started.elapsed >= BREATH_BUDGET
      end

      true
    end

    # Ends the rest being drawn and gives the keyboard back.
    #
    # It says nothing, for the reason `#stop_walking` says nothing. A person
    # who pressed a key to stop a rest knows they stopped it, and the hit
    # point meter is where a rest that ran its course shows.
    private def stop_resting : Nil
      @rest_timer.cancel

      return unless @rest

      @rest = nil
      @doing = nil
      @interrupt.let_go
      @pager.deferred = false
    end

    # Whether a rest is being taken a turn at a time.
    def resting? : Bool
      !@rest.nil?
    end

    # ------------------------------------------------------- a recorded run

    # What the turn question says when what was typed is not a number.
    TURN_UNREADABLE = "That is not a turn number."

    # Plays *found* back rather than a run somebody is at the keyboard for.
    #
    # The banner goes up here and takes a row from the log pane. The caller
    # runs this before `#fit` and before it installs the keymap, because
    # `#fit` sizes the message pane and `#bindings` reads the viewer.
    def view(found : Replay::Viewer) : Nil
      @viewer = found
      @screen.show_banner

      # The message pane holds a page at a time and asks for a key before it
      # shows the next one. One action forward writes several lines, and a
      # jump writes hundreds. The transport is what paces a recorded run, so
      # the pane holds nothing for the whole of one.
      @pager.deferred = true

      found.start_note.try { |note| @game.log.add Play.sentence(note) }
      restate_transport
    end

    # *text* with a capital letter and a full stop.
    def self.sentence(text : String) : String
      "#{text[0].upcase}#{text[1..]}."
    end

    # Starts the playback, or stops it. `Space` does this.
    def toggle_playback : Nil
      return pause_playback if @playing_back

      found = @viewer
      return unless found
      return if found.done?

      stop_playback_timer
      @playing_back = true
      sweep
    end

    # Stops the playback where it stands.
    def pause_playback : Nil
      @playing_back = false
      stop_playback_timer
      restate_transport
    end

    # Performs the next recorded action. The right arrow and `l` do this.
    def view_forward : Nil
      view_moved &.forward
    end

    # Takes the last recorded action back. The left arrow and `h` do this.
    def view_back : Nil
      view_moved &.back
    end

    # Sets which speed the run plays at. `1` to `5` do this.
    def view_speed=(wanted : Int32) : Nil
      @view_speed = wanted.clamp 1, VIEW_SPEEDS.size
      restate_transport
    end

    # One speed faster. `+` does this.
    def view_faster : Nil
      self.view_speed = @view_speed + 1
    end

    # One speed slower. `-` does this.
    def view_slower : Nil
      self.view_speed = @view_speed - 1
    end

    # What a movement key does while a recorded run is up.
    #
    # The examine cursor takes the key while it is on the map. West takes one
    # action back otherwise, and east takes one forward, which puts the
    # transport on `h` and `l` beside the arrows. The other six directions do
    # nothing.
    def view_move(direction : Direction) : Nil
      return if pan_search direction
      return @examiner.move direction if @examiner.cursoring?

      case direction
      when .west? then view_back
      when .east? then view_forward
      end
    end

    # Asks which turn to go to. `g` does this.
    def ask_for_turn : Nil
      found = @viewer
      return unless found

      pause_playback
      @entry.on_answer = ->(answer : String?) do
        jumped answer
        nil
      end

      @entry.ask application, Play.turn_question(found)
    end

    # What the turn question asks.
    def self.turn_question(viewer : Replay::Viewer) : String
      "Which turn? The run reaches turn #{viewer.last_turn}."
    end

    # Goes to the turn *typed*.
    private def jumped(typed : String?) : Nil
      return unless typed

      wanted = typed.strip.to_i?
      return say TURN_UNREADABLE unless wanted

      view_moved &.to_turn(wanted)
    end

    # Where `S` in the viewer writes its saves. The game's own saves
    # directory unless a spec puts another here.
    property replay_saves : Save::Store { Save::Store.default }

    # Writes a save of the run as the viewer shows it, after asking what to
    # call the character. `S` does this.
    #
    # A point the viewer has not verified is refused before the question.
    def ask_to_save : Nil
      found = @viewer
      return unless found

      pause_playback
      if why = found.unverified
        return say "Not saved: #{why}."
      end

      ask_save_name found, Replay::Saving.offered(found)
    end

    # What the save question asks.
    def self.save_question(offered : String) : String
      "Save the run here as which character? Enter takes #{offered}."
    end

    # Asks for the saved character's name, with *offered* as the default.
    # *complaint* replaces the question after a name was refused.
    private def ask_save_name(found : Replay::Viewer, offered : String,
                              complaint : String? = nil) : Nil
      @entry.on_answer = ->(answer : String?) do
        saved_as found, offered, answer
        nil
      end

      question = complaint || Play.save_question(offered)
      @entry.ask application, question, placeholder: offered
    end

    # Writes the save under *typed*, or under *offered* for an empty line.
    # `Escape` writes nothing.
    private def saved_as(found : Replay::Viewer, offered : String,
                         typed : String?) : Nil
      return say "Not saved." unless typed

      name = typed.strip
      name = offered if name.empty?
      path = Replay::Saving.write found, name, replay_saves
      say "Saved #{name} at turn #{found.turn} to #{path}. The run is disqualified."
      say "#{Replay::Saving.how_to_continue name}."
    rescue error : Replay::Saving::Refused
      ask_save_name found, offered, "Not saved: #{error.message}. Which name instead?"
    rescue error : IO::Error | File::Error
      say "Not saved: #{error.message}."
    end

    # Runs *move* on the viewer and draws what it did.
    #
    # The playback stops first. A person who stepped through one action has
    # said where they want the run to stand.
    private def view_moved(& : Replay::Viewer -> Bool) : Nil
      found = @viewer
      return unless found

      @playing_back = false
      stop_playback_timer
      yield found
      view_drew found
    end

    # Puts on the screen what the viewer did.
    #
    # A jump backwards reads a snapshot, so the run the viewer holds is
    # another object and `#resume` is what takes it.
    private def view_drew(found : Replay::Viewer) : Nil
      if @game.same? found.game
        @map.follow @game.player.x, @game.player.y unless teleport
        refresh
      else
        resume_game found.game, preserve_playback: @playing_back
      end

      report_trouble found
    end

    # Says what the file and the rebuilt run disagree about, once.
    def report_trouble(found : Replay::Viewer) : Nil
      return if @told_trouble

      trouble = found.trouble
      return unless trouble

      @told_trouble = true
      say trouble
    end

    # Performs recorded actions on the clock and draws them.
    #
    # An application with no clock arms no timer, so the whole file plays
    # inside this call instead. A spec then reads where the run got to
    # without driving a timer.
    private def sweep : Nil
      loop do
        found = @viewer
        return unless found && @playing_back

        going = @view_speed >= VIEW_SPEEDS.size ? hurried(found) : found.forward
        @playing_back = false unless going
        view_drew found
        return unless @playing_back

        app = @app
        if app
          return if @playback_timer.after(app, view_wait) { sweep }
        end
      end
    end

    # Withdraws the timer for the next recorded action.
    private def stop_playback_timer : Nil
      @playback_timer.cancel
    end

    # Performs actions until `VIEW_BUDGET` is spent. Answers whether any were
    # performed.
    private def hurried(found : Replay::Viewer) : Bool
      started = Time.instant
      any = false

      while found.forward
        any = true
        break if started.elapsed >= VIEW_BUDGET
      end

      any
    end

    # How long the clock waits before the next action or batch.
    private def view_wait : Time::Span
      found = VIEW_SPEEDS[@view_speed - 1]
      found.zero? ? VIEW_TICK : found
    end

    # Walks toward the nearest square the character has not seen. `X` does
    # this.
    #
    # The walk is drawn a step at a time and stops on what would stop any
    # walk, and on a pile underfoot. `Game` says why it stopped.
    def explore : Nil
      return if @game.over? || @aiming
      return interrupted if walking? || resting?

      @pending = nil
      start_walking @game.exploring
    end

    # Walks to the nearest square an item lay on when an explore last stopped
    # for it. `v` does this, and the next `v` walks to the next such square.
    def visit : Nil
      return if @game.over? || @aiming
      return interrupted if walking? || resting?

      @pending = nil
      walk = @game.visiting
      return say "There is nothing more to walk to." unless walk

      start_walking walk
    end

    # Puts the cursor on the map to pick a square to walk to. `_` does this,
    # and a second `_` takes it off again.
    #
    # The way there is lit up as the cursor moves. `Enter` walks it, the way
    # a second click on a square does.
    def travel : Nil
      if @aiming.try &.travel?
        stop_aiming
        say "Never mind."
        return
      end
      return if @game.over? || @aiming

      @pending = nil
      start_aiming Aiming::Travel, nil, 0
      refresh
    end

    # Walks to *goal*, planning each step again as the character goes.
    private def go_to(goal : {Int32, Int32}) : Nil
      @pointing = nil

      if goal == @game.player.at
        say "You are already there."
        return
      end

      unless @game.knowledge.crossable? goal
        say "You know no way there."
        return
      end

      start_walking @game.travelling(goal)
    end

    # Waits for a direction to walk in. `G` does this.
    #
    # Every direction is an answer, so there is nothing to find and nothing
    # to light up. The next movement key walks rather than steps.
    def start_running : Nil
      @pending = Pending::Run
      say "Run which way? Press a direction, or Escape."
    end

    # Opens a door.
    #
    # One shut door beside the character needs no question. More than one
    # does. None is said and nothing else happens.
    def open_door : Nil
      start Pending::Open, "open"
    end

    # Closes a door, or spikes a shut one. It works the same way as
    # `#open_door`.
    #
    # A shut door counts while the character carries a spike. Choosing one
    # asks before the spike goes in.
    def close_door : Nil
      start Pending::Close, "close"
    end

    # Goes down the staircase the character stands on.
    #
    # A character standing anywhere else is shown the one they remember.
    def descend : Nil
      unless @game.standing_on.stairs_down?
        point_out Terrain::StairsDown
        return
      end

      @game.perform Action::Descend.new
      keep
      refresh
    end

    # What the rule under the map says about *floor*. `nil` for a floor
    # outside the dungeon's numbering.
    def self.floor_name(floor : Floor) : String?
      depth = World.depth floor.id
      return unless depth
      return "The amulet chamber" if depth >= World::VAULT

      "Floor #{depth}"
    end

    # Climbs up a floor. From the top floor it climbs out of the dungeon,
    # after asking.
    def ascend : Nil
      unless @game.standing_on.stairs_up?
        point_out Terrain::StairsUp
        return
      end

      if (World.depth(@game.floor.id) || 1) > 1
        @game.perform Action::Ascend.new
        keep
        refresh
        return
      end

      ask("Leave the dungeon by this staircase?", "yn", default: 'n') do |key|
        next unless key == 'y'

        @game.perform Action::Ascend.new
        keep
        refresh
      end
    end

    # What the game says when the character neither stands on nor remembers
    # a *terrain* staircase. It reads only what the character knows. Once no
    # known ground borders an unseen square, the floor has no such staircase
    # they can reach, and the line says so. A character who has not yet seen
    # the square underfoot has seen nothing, so that is not enough.
    def self.stairs_unknown(game : Game, terrain : Terrain) : String
      way = terrain.stairs_up? ? "up" : "down"
      floor = game.floor
      known = game.knowledge
      if known.seen?(*game.player.at) && !known.chambers(floor.columns, floor.rows).frontier?
        return "There is no staircase #{way} on this floor."
      end

      "You have not yet found a staircase #{way}."
    end

    # Previews or follows the route to the remembered staircase.
    private def point_out(terrain : Terrain) : Nil
      spot = @game.remembered_stairs terrain
      unless spot
        say Play.stairs_unknown(@game, terrain)
        return
      end

      walk_toward spot
      return unless @pointing.try(&.goal) == spot

      say "The stairs are here."
      reveal spot
    end

    # Points the map at *goal*, along *route*.
    private def aim_at(goal : {Int32, Int32},
                       route : Array({Int32, Int32})) : Nil
      @trail = nil
      @pointing = Pointing.new @game.floor.id, goal, route, @game.turn
    end

    # Takes the way off the map, and stops it fading.
    private def stop_pointing : Nil
      return unless @pointing

      @pointing = nil
      stop_fading
      refresh
    end

    # Brings *spot* into view, a cell at a time.
    private def reveal(spot : {Int32, Int32}) : Nil
      return unless @map.drift_to spot[0], spot[1]

      stop_gliding
      glide
    end

    # Moves the camera one cell and arms the next move.
    #
    # An application with no clock cannot arm one, so the camera arrives at
    # once instead. A spec then reads the camera where it belongs without
    # having to drive a timer.
    private def glide : Nil
      app = @app

      if app
        return if @glide_timer.after(app, GLIDE) { glide if @map.drift }
      end

      while @map.drift
      end
    end

    # Withdraws the timer for the next cell of a camera drift.
    private def stop_gliding : Nil
      @glide_timer.cancel
    end

    # Gives the focus back to the map from another panel, or takes back
    # whatever is waiting when the map has it. `Escape` does this.
    def escape : Nil
      return if search_back

      if @pending || @aiming
        cancel
        return
      end

      return cancel if @ring.map?

      @ring.focus FocusRing::Panel::Map
    end

    # Moves the focus to the next panel, or aims at the next monster while
    # something is being aimed. `Tab` does this.
    def tab : Nil
      return if @pending || search_back
      if @aiming
        next_target
      else
        @ring.next
      end
    end

    # Moves focus backward unless a pending target owns Tab.
    def tab_back : Nil
      return if @pending || @aiming || search_back

      @ring.previous
    end

    # Moves the focus to the map or the log when a left click lands in it.
    #
    # The owner calls this with every event, before the tree sees it, so a
    # click that a row in the log answers moves the focus too. A click in the
    # info panel acts on its row and leaves the focus alone, so a pack or a
    # Seen row can be clicked without the panel taking the keys. Only `Tab`
    # focuses it. The wheel moves no focus, and nothing does while an overlay
    # is up.
    def focus_under(event : TermBuf::Event) : Nil
      return unless event.is_a? TermBuf::Events::Mouse
      return unless event.button.left? && event.action.press?
      return unless @app.try(&.focus.scopes.size) == 1

      @ring.under(event.x, event.y).try do |panel|
        @ring.focus panel unless panel.info?
      end
    end

    # Takes back whatever is waiting for a key.
    #
    # A pending command goes first. The prompt goes next. The examine cursor
    # goes last. One press takes back one thing.
    def cancel : Nil
      if @pending
        @pending = nil
        refresh
        return
      end

      if @aiming
        abort_aiming
        return
      end

      if @prompt.asking?
        @prompt.cancel
        return
      end

      if @entry.asking?
        @entry.cancel
        return
      end

      if @menu.showing?
        @menu.cancel
        return
      end

      if @pointing
        stop_gliding
        stop_pointing
        return
      end

      stop_trailing

      if @home && !@examiner.cursoring?
        come_home
        return
      end

      @examiner.stop
    end

    # ---------------------------------------------------------------- items

    # Picks up what is on the square the character stands on.
    #
    # Nothing there says so. One thing to pick up or cut is taken without a
    # question. Anything else is a menu, because a person standing on a pile
    # has to say which. A corpse that can only be eaten where it lies is a
    # row of its own, dimmed until the character is starving, so the menu
    # comes up for it even when it lies alone.
    def pick_up : Nil
      rows = @game.pick_up_rows

      if rows.empty?
        say "There is nothing here to pick up."
      elsif rows.size == 1 && !rows.first.way.eat?
        take_asking rows.first.item, Action::PickUp.new
      else
        choose_from rows
      end
    end

    # What a pick-up row that eats a corpse says after the corpse's name.
    # *open* is false while the row is dimmed. *cannibal* marks a corpse of
    # the character's own species.
    private def eat_note(open : Bool, cannibal : Bool) : String
      note = open ? " - eat some (starving!)" : " (eat when starving)"
      cannibal ? "#{note} (cannibalism)" : note
    end

    # Asks which of *rows* to take.
    private def choose_from(rows : Array(Game::PickUpRow)) : Nil
      if modern_controls?
        @modern_stack.clear
        show_modern_targets Command::PickUp, Commands.pick_up_targets(rows)
        return
      end

      listings = rows.map_with_index do |row, index|
        Listing.new Widgets::Menu.letter(index), row.item
      end
      entries = listed(listings).zip(rows).map do |entry, row|
        next entry unless row.way.eat?

        entry.copy_with text: entry.text + eat_note(row.open, row.cannibal), enabled: row.open
      end
      order = sort_order PICK_UP, rows.map(&.item)
      entries = with_headers(PICK_UP, order.map { |index| entries[index] },
        order.map { |index| rows[index].item }) { |text| Widgets::Menu.header text }

      choose(PICK_UP, entries, about(rows.map &.item)) do |key|
        next unless key

        row = rows[Widgets::Menu.index key]?
        next unless row

        take_row row
        refresh
      end
      offer_sort(PICK_UP, ItemSort.floor, carried: false) { choose_from rows }
    end

    # The title of the pick-up menu, and the name its order is kept under.
    PICK_UP = "Pick up what?"

    # Does what choosing *row* in the pick-up menu does.
    private def take_row(row : Game::PickUpRow) : Nil
      return unless row.open

      if row.way.eat?
        @game.perform Action::Eat.new(row.item.id)
      else
        take_asking row.item, Action::PickUp.new(row.item.id)
      end
    end

    # Picks *item* up with *action*.
    #
    # A corpse whose meat the food bag has room for only some of asks
    # first. Yes cuts it with `Action::Cut`, and the meat that does not fit
    # lies on the floor. No leaves it and spends no turn. Any other corpse
    # goes to the game, which cuts it or says why not.
    private def take_asking(item : Item, action : Action) : Nil
      fits, pieces = @game.meat_room item
      unless 0 < fits < pieces
        @game.perform action
        return refresh
      end

      ask("#{@game.room_line item} Cut it up and leave the rest on the floor?", "yn",
        default: 'n') do |key|
        next unless key == 'y'

        @game.perform Action::Cut.new(item.id)
        refresh
      end
    end

    # Asks which carried item to drop.
    def drop : Nil
      inventory = @game.player.inventory
      if inventory.empty?
        say "You are carrying nothing."
        return
      end

      choose("Drop what?", inventory.entries) do |key|
        next unless key

        drop_at key
        refresh
      end
    end

    # Drops what is under *letter*.
    private def drop_at(letter : Char) : Nil
      id = id_under letter
      @game.perform Action::Drop.new(id) if id
    end

    # Shows what the character carries, one page for each class of item.
    # `i` does this.
    #
    # The first page holds everything. The rest hold one class each. Every
    # class has a page, so the names along the top are always the same. Every
    # item keeps its own letter on every page. A letter puts up what can be
    # done with that item.
    #
    # *page* names the page to show first, and *row* the key of the row to
    # highlight on it. The menu of actions and the food bag come back to the
    # page and the row they were opened from.
    #
    # The last row on the first page and on the food page is the food bag.
    # Its key puts the bag up.
    def show_inventory(page : String? = nil, row : Char? = nil) : Nil
      found = @game.player.inventory.entries

      choose_by_class(INVENTORY, listings(found), about(found),
        every: true, page: page, extra: food_bag_entry) do |key|
        back = @menu.page_name || EVERYTHING
        if key == FOOD_BAG_KEY
          show_food_bag(-> { show_inventory back, FOOD_BAG_KEY; nil })
        elsif key
          act_on key, back
        else
          refresh
        end
      end
      highlight_key row if row
    end

    # Highlights the row of the showing menu that answers to *key*, if there
    # is one.
    private def highlight_key(key : Char) : Nil
      index = @menu.entries.index { |entry| entry.key == key && !entry.header }
      @menu.select_index index if index
    end

    # The name of the inventory page that holds everything.
    EVERYTHING = "all"

    # The names of the other inventory pages, in the order they are shown.
    PACK_CLASSES = {"weapons", "armor", "amulets", "potions", "scrolls", "wands", "tools", "treasure",
                    "food"}

    # The inventory page an item of *kind* is listed on, besides the first.
    #
    # Food goes in the food bag, so the food page holds what is left of a
    # creature that the bag does not take: bones, the parts of a beast kept
    # for alchemy, and putrid masses.
    def self.pack_class(kind : ItemClass) : String
      case kind
      in .melee?, .ranged_weapon?, .ammunition?, .thrown?   then "weapons"
      in .armor?                                            then "armor"
      in .amulet?                                           then "amulets"
      in .potion?                                           then "potions"
      in .scroll?                                           then "scrolls"
      in .wand?                                             then "wands"
      in .light?, .tool?                                    then "tools"
      in .treasure?                                         then "treasure"
      in .food?, .remains?, .delicacy?, .reagent?, .refuse? then "food"
      end
    end

    # What can be done with one carried item, in the order the menu lists it.
    #
    # The order and the keys never change. An action that does not apply to
    # the item is dimmed and does nothing, so a key is in the same place
    # every time. Each key is the one that does the same thing from the map.
    enum Handle
      Wield
      TakeOff
      Drink
      Read
      Zap
      Apply
      Throw
      Drop

      # The key that picks this action.
      def key : Char
        case self
        in Wield   then 'w'
        in TakeOff then 'T'
        in Drink   then 'q'
        in Read    then 'r'
        in Zap     then 'z'
        in Apply   then 'a'
        in Throw   then 't'
        in Drop    then 'd'
        end
      end

      # What the row says.
      def label : String
        case self
        in Wield   then "wield or wear"
        in TakeOff then "take off"
        in Drink   then "drink"
        in Read    then "read"
        in Zap     then "zap"
        in Apply   then "apply"
        in Throw   then "throw"
        in Drop    then "drop"
        end
      end

      # The action *key* picks, or `nil` for a key that picks none.
      def self.by_key(key : Char) : Handle?
        values.find { |found| found.key == key }
      end
    end

    # Puts up what can be done with the item under *letter*.
    #
    # Each row runs what its key runs from the map, with the item already
    # picked. `Escape` goes back to the inventory page named *back*, or to
    # the map when there is none.
    private def act_on(letter : Char, back : String? = nil) : Nil
      item = @game.carried letter
      unless item
        refresh
        return
      end

      entries = Handle.values.map do |handle|
        label = handle.drink? && item.kind.oil? ? "put on something" : handle.label
        Widgets::Menu::Entry.new handle.key, label,
          enabled: handles?(handle, letter, item)
      end

      about = {} of Char => Listing
      slot = @game.slot_of letter
      Handle.values.each { |handle| about[handle.key] = Listing.new handle.key, item, slot }

      choose("#{letter} - #{@game.name item}", entries, about) do |key|
        handle = key ? Handle.by_key(key) : nil
        if handle
          handle_at handle, letter
        elsif back
          show_inventory back, letter
        else
          refresh
        end
      end
    end

    # Whether *handle* applies to *item*, carried under *letter*.
    #
    # These are the same tests the keys use to pick what they offer.
    private def handles?(handle : Handle, letter : Char, item : Item) : Bool
      readied = @game.slot_of letter

      case handle
      in .wield?    then readied.nil? && !Slot.for(item).nil?
      in .take_off? then !readied.nil?
      in .drink?    then item.kind.item_class.potion?
      in .read?     then item.kind.item_class.scroll?
      in .zap?      then item.kind.item_class.wand?
      in .apply?    then appliable_at(letter).present?
      in .throw?    then true
      in .drop?     then true
      end
    end

    # Does *handle* with the item under *letter*.
    #
    # Each branch is the second half of the key that does the same thing:
    # what that key does once its own menu has been answered with *letter*.
    private def handle_at(handle : Handle, letter : Char) : Nil
      case handle
      in .wield?    then wield_at letter
      in .take_off? then take_off_at letter
      in .drink?    then quaff_at letter
      in .read?
        complaint = @game.cannot_read
        return say complaint if complaint

        read_at letter
      in .zap?   then zap_at letter
      in .apply? then return apply_at letter
      in .throw? then throw_at letter
      in .drop?  then drop_at letter
      end

      refresh
    end

    # *entries* as menu rows, each marked with the slot holding it.
    #
    # A person reading the list has to see which sword is in their hand.
    private def rows(entries : Array({Char, Item})) : Array(Widgets::Menu::Entry)
      listed listings entries
    end

    # *entries* as listings. Everything under each letter is counted
    # together, with the slot holding it.
    private def listings(entries : Array({Char, Item})) : Array(Listing)
      entries.map do |letter, item|
        Listing.new letter, @game.carried(letter) || item, @game.slot_of(letter)
      end
    end

    # One row of a list of items: the key that picks it, what is on it, and
    # the slot holding it.
    record Listing, key : Char, item : Item, slot : Slot? = nil

    # *listings* as menu rows.
    #
    # Each row has four pieces. The key picks the row. The mark beside the
    # key is the blessing. The count or the article are in their own field.
    # The names line up. The mark at the far edge is the slot the item is
    # readied in, or the mark for a light source that is burning.
    private def listed(listings : Array(Listing)) : Array(Widgets::Menu::Entry)
      lore = @game.lore
      leads = listings.map { |found| Naming.lead lore, found.item }
      field = Math.max leads.max_of?(&.size) || 0, Naming::LEAD

      listings.map do |found|
        mark, tail = item_menu_marks found.item, found.slot

        Widgets::Menu::Entry.new found.key,
          item_menu_text(found.item, field),
          mark: mark.try(&.glyph) || ' ',
          mark_style: mark.try(&.style),
          tail: tail.try(&.glyph),
          tail_style: tail.try(&.style)
      end
    end

    # Uses the same known item and equipment marks in every item list.
    private def item_menu_marks(item : Item, slot : Slot? = nil) : {Look?, Look?}
      actual_slot = slot || letter_for(item.id).try { |letter| @game.slot_of(letter) }
      {Palette.blessing(item), Play.tail_of(item, actual_slot)}
    end

    # Includes the count or article without repeating the blessing mark.
    private def item_menu_text(item : Item, field : Int32 = 0) : String
      lead = Naming.lead @game.lore, item
      lead = lead.rjust(field) if field > 0
      noun = Naming.listed @game.lore, item
      lead.empty? ? noun : "#{lead} #{noun}"
    end

    # The mark at the far edge of a row, or `nil` for a row with none.
    #
    # The slot is used first. A lit torch readied in a hand is marked as the
    # thing in the hand. There is one cell, and the slot is what matters more
    # to a person picking a row.
    def self.tail_of(item : Item, slot : Slot?) : Look?
      return Palette.slot slot if slot
      return Palette.burning if item.lit?

      nil
    end

    # ------------------------------------------------------------- shooting

    # Fires the readied ranged weapon, or throws the dart or rock in the
    # quiver. `f` does this.
    #
    # Pressed while a target is being picked, it puts the cursor away without
    # a shot, the way `Escape` does. `Enter` looses.
    def fire : Nil
      if shooting?
        abort_aiming
        return
      end

      complaint = @game.cannot_fire
      if complaint
        say complaint
        return
      end

      start_aiming Aiming::Fire, nil, @game.firing_reach
    end

    # Fires the readied ranged weapon at the nearest monster in sight, or
    # throws the dart or rock in the quiver at it. `F` does this.
    #
    # It shoots at what `f` and then `Enter` would shoot at, with no cursor
    # in between. A throw goes at the nearest one within its reach. With
    # nothing to shoot at it says so and spends no turn.
    # Pressed while a target is being picked, it puts the cursor away the
    # way `f` does.
    def fire_at_nearest : Nil
      if shooting?
        abort_aiming
        return
      end

      complaint = @game.cannot_fire
      if complaint
        say complaint
        return
      end

      found = targets(only_reachable: true)
      wanted = found.first?
      if @game.throwing_from_quiver?
        reach = @game.firing_reach
        here = @game.player.at
        wanted = found.find do |spot|
          Math.max((spot[0] - here[0]).abs, (spot[1] - here[1]).abs) <= reach
        end
      end
      unless wanted
        if @game.monsters_in_sight.empty?
          say "There is nothing to fire at."
        elsif found.empty?
          say "There is no clear shot."
        else
          say "No enemy in sight is close enough to throw at."
        end
        return
      end

      stop_aiming if @aiming
      fire_at wanted
      refresh
    end

    # Fires at *target*. A throw from the quiver that goes is remembered
    # for `T`, as a throw with `t` is.
    private def fire_at(target : {Int32, Int32}) : Nil
      thrown = @game.player.quivered if @game.throwing_from_quiver?
      memory = thrown.try { |item| Equipment::Remembered.of item }
      @game.perform Action::Fire.new(target)
      return unless memory

      went = @game.events.any? { |event| event.is_a?(Event::Loosed) && event.thrown? }
      @last_thrown = memory if went
    end

    # Throws a carried item. `t` does this.
    #
    # Anything can be thrown. A rock and a dart go furthest, and anything
    # not made for throwing goes a square or two.
    #
    # Pressed while a target is being picked, it puts the cursor away without
    # a throw. This holds for a picker that `f` opened as well.
    def throw : Nil
      if shooting?
        abort_aiming
        return
      end

      offer "Throw what?", "You are carrying nothing to throw.",
        ->(_item : Item) { true } do |letter|
        throw_at letter
      end
    end

    # Puts the cursor up to throw what is under *letter*.
    private def throw_at(letter : Char) : Nil
      item = @game.player.inventory[letter]
      start_aiming Aiming::Throw, letter, item.kind.reach if item
    end

    # Aims at the next monster in sight. `Tab` does this.
    #
    # Nearest first, and round again from the end. The nearest monster is
    # the one about to reach the character, so it is offered first.
    #
    # Answers whether it moved the cursor. `Tab` means "the next widget"
    # everywhere else, and the binding hands the key back when this says no.
    def next_target : Bool
      return false unless @aiming

      found = targets
      return false if found.empty?

      here = @examiner.spot
      index = here ? found.index(here) : nil
      wanted = found[index ? (index + 1) % found.size : 0]

      @examiner.point_at wanted[0], wanted[1]
      @map.follow wanted[0], wanted[1]
      refresh
      true
    end

    # Whether something is being aimed that a second press of its key
    # looses. A square picked to walk to is not a shot.
    private def shooting? : Bool
      !@aiming.nil? && !@aiming.try(&.travel?)
    end

    # Looses what is being aimed. `Enter` does this.
    #
    # A square picked with `_` is walked to instead.
    def loose : Nil
      command = @aiming
      target = @examiner.spot
      letter = @chosen
      scroll = @aimed
      return unless command && target

      if command.travel?
        stop_aiming
        return go_to target
      end

      @aimed = nil
      stop_aiming
      held = letter ? id_under(letter) : nil

      case command
      in .fire?   then fire_at target
      in .throw?  then throw_item(letter, target) if held && letter
      in .zap?    then @game.perform Action::Zap.new(held, target) if held
      in .read?   then @game.perform Action::Aim.new(target) if scroll
      in .travel? then nil
      end

      refresh
    end

    # Throws one of what is under *letter* at *target*, and remembers it
    # for `T` once it has left the hand.
    #
    # A refused throw, such as a cursed weapon or worn armor, keeps the
    # earlier memory.
    private def throw_item(letter : Char, target : {Int32, Int32}) : Nil
      item = @game.player.inventory[letter]
      return unless item

      memory = Equipment::Remembered.of item
      @game.perform Action::Throw.new(item.id, target)
      went = @game.events.any? { |event| event.is_a?(Event::Loosed) && event.thrown? }
      @last_thrown = memory if went
    end

    # Takes the picture of the floor as *missile* leaves the hand.
    #
    # `Game` calls this before the missile lands. The screen is drawn from
    # the run, and by the time the command is over the arrow is lying where
    # it stopped and whatever it killed is gone. The flight is drawn over
    # the picture taken here instead, and the result shows once the missile
    # has got there. Every rule stays in `Game`, and `Game` waits on nothing.
    #
    # A recorded run is drawn one action at a time and its shots are not
    # drawn crossing the floor.
    private def announced(missile : Roguelike::Missile) : Nil
      return if @viewer
      return if missile.flight.path.empty?
      return unless @map.floor.same? @game.floor

      seen = @game.sight
      @frames << Frame.new missile, seen, @map.snapshot(seen),
        @game.player.at, @game.log.written
    end

    # Starts drawing *frames*, one missile after another.
    #
    # The message pane is deferred until the last has landed, so the lines
    # the command wrote hold for reading then, the way a walk's do.
    private def take_off(frames : Array(Frame)) : Nil
      @flight_deferred ||= !@pager.deferred?
      @pager.deferred = true

      @flying = Flying.new frames, 0, 0
      picture frames[0]
      fly
    end

    # Draws the missile on the next square of its path and arms the frame
    # after it.
    #
    # The next missile follows once this one has landed, over the picture
    # taken as it left the hand, which is where the one before it ended up.
    # The screen is drawn from the run once the last has landed.
    #
    # An application with no clock cannot arm a timer. The whole flight then
    # happens inside this call and the screen goes straight to the result.
    private def fly : Nil
      @flight_timer = nil

      loop do
        found = @flying
        return unless found

        frame = found.frames[found.frame]
        path = frame.missile.flight.path

        if found.index >= path.size
          following = found.frame + 1
          return refresh if following >= found.frames.size

          @flying = Flying.new found.frames, following, 0
          picture found.frames[following]
          next
        end

        # The map is redrawn from the picture on every frame, so the missile
        # is put on top of it rather than written into the floor.
        spot = path[found.index]
        @map.clear_marks
        @map.mark frame.player[0], frame.player[1], Palette.player
        @map.mark spot[0], spot[1], Palette.flying(frame.missile.item)

        @flying = Flying.new found.frames, found.frame, found.index + 1

        app = @app
        if app
          @flight_timer = app.after(SHOT) { fly }
          return if @flight_timer
        end
      end
    end

    # Puts the floor as *frame* saw it on the screen, and the lines said up
    # to then.
    #
    # The sidebar is left as it was. It is written from the run, and the run
    # has moved on.
    private def picture(frame : Frame) : Nil
      @map.sight = frame.sight
      @map.freeze frame.frozen
      @map.clear_marks
      @map.mark frame.player[0], frame.player[1], Palette.player

      behind = @game.log.written - frame.written
      show_log @game.log.lines.size - behind, frame.written
      @pager.fresh = fresh_lines frame.written
    end

    # Takes whatever is in the air off the screen.
    #
    # A key pressed part way through a flight takes a turn of its own, and
    # the screen it asks for is drawn from the run rather than from the
    # picture the flight was drawn over.
    private def stop_flying : Nil
      timer = @flight_timer
      @flight_timer = nil
      @app.try &.cancel(timer) if timer

      return unless @flying

      @flying = nil
      @map.thaw
    end

    # Lets the message pane hold again once a flight is over.
    #
    # A walk, a rest or a recorded run that wants it deferred keeps it so.
    private def land : Nil
      return unless @flight_deferred

      @flight_deferred = false
      @pager.deferred = false unless @walk || @rest || @viewer
    end

    # Starts *command* aiming at the nearest monster in sight.
    #
    # The cursor falls back to the character's own square. A person shooting
    # down an empty corridor walks the cursor out along it.
    private def start_aiming(command : Aiming, letter : Char?, reach : Int32) : Nil
      @aiming = command
      @chosen = letter
      @reach = reach

      @examiner.start @game.player.at
      if command.travel?
        stop_trailing
        hint = modern_controls? ? "Pick a square with Q W E / A D / Z S X. f or Enter goes there, Escape stops." : "Pick a square with the movement keys. Enter goes there, Escape stops."
        say hint
        return
      end

      wanted = targets.first?
      @examiner.point_at wanted[0], wanted[1] if wanted

      keys = if modern_controls?
               "Aim with Q W E / A D / Z S X. Tab picks a monster, f or Enter looses, Escape stops."
             else
               "Aim with the movement keys. Tab picks a monster, Enter looses, Escape stops."
             end
      if wanted.nil? && shot_at_all?(command) && !@game.monsters_in_sight.empty?
        say "There is no clear shot. #{keys}"
      else
        say keys
      end
    end

    # Puts the targeting cursor away without a shot and spends no turn.
    private def abort_aiming : Nil
      stop_aiming
      say "Never mind."
    end

    # Takes the targeting cursor off and forgets what was being aimed.
    private def stop_aiming : Nil
      @aiming = nil
      @chosen = nil
      @reach = 0

      # A scroll that was read and then backed out of does what it does with
      # nothing to aim at. It is spent either way, and being told it found
      # nothing beats losing it in silence.
      @game.perform Action::Aim.new if @aimed
      @aimed = nil

      @examiner.stop
      @examine.aiming = nil
      @map.clear_flight
    end

    # Whether *command* sends a missile across the floor that a creature or a
    # wall can stop.
    private def shot_at_all?(command : Aiming) : Bool
      command.fire? || command.throw?
    end

    # Every monster in sight, nearest first.
    #
    # Ties go to the lower row and then to the lower column, so `Tab` walks
    # the same ring in the same order every time.
    #
    # Aiming a shot or a throw leaves out any monster the missile would not
    # reach, because a wall or another creature is in the line. The cursor
    # can still be moved onto one by hand.
    private def targets : Array({Int32, Int32})
      aimed = @aiming
      targets only_reachable: !!aimed && shot_at_all?(aimed)
    end

    # :ditto:, leaving out what a missile would not reach when
    # *only_reachable* is set.
    private def targets(only_reachable : Bool) : Array({Int32, Int32})
      here = @game.player.at

      found = @game.monsters_in_sight.map(&.at)
      found.select! { |spot| @game.reachable? spot } if only_reachable

      found.sort_by! do |spot|
        across = spot[0] - here[0]
        down = spot[1] - here[1]

        {across * across + down * down, spot[1], spot[0]}
      end
    end

    # Draws the line the shot would take and says where it would stop.
    #
    # A square picked to walk to gets the way there instead.
    private def show_aim : Nil
      @map.clear_flight
      @examine.aiming = nil

      return unless @aiming
      return if @aiming.try &.read?
      return show_travel if @aiming.try &.travel?

      target = @examiner.spot
      return unless target

      shot = @game.flight target, @reach
      shot.path.each { |spot| @map.aim spot[0], spot[1], Palette.flight }

      stop = shot.at
      @map.aim stop[0], stop[1], Palette.impact unless stop == @game.player.at

      @examine.aiming = aimed shot
    end

    # Lights up the way to the square under the cursor, the way a first
    # click on it does. No turn is taken.
    private def show_travel : Nil
      @map.clear_highlights
      target = @examiner.spot
      return unless target && target != @game.player.at
      return unless @game.knowledge.crossable? target

      @map.highlight target[0], target[1]
      @game.route_to(target).each_with_index do |spot, index|
        @map.highlight spot[0], spot[1] unless index.zero?
      end
    end

    # What the readout says about *shot*.
    private def aimed(shot : Flight) : String
      return "The shot is clear." if shot.clear?

      case shot.landing
      in .struck?
        in_the_way = @game.floor.monster shot.at[0], shot.at[1]
        "The #{in_the_way.try(&.label) || "creature"} is in the way."
      in .blocked? then "Something is in the way."
      in .spent?   then "That is out of range."
      in .reached? then "The shot is clear."
      end
    end

    # ---------------------------------------------------------- consumables

    # Asks which potion to drink, then drinks it. `q` does this.
    def quaff : Nil
      offer "Drink what?", "You have nothing to drink.",
        ->(item : Item) { item.kind.item_class.potion? } do |letter|
        quaff_at letter
      end
    end

    # Drinks the potion under *letter*, or asks what the oil under it goes
    # on.
    private def quaff_at(letter : Char) : Nil
      return rub_with letter if @game.carried(letter).try &.kind.oil?

      id = id_under letter
      @game.perform Action::Quaff.new(id) if id
    end

    # Asks which carried item the oil under *letter* goes on, then puts it
    # there.
    #
    # Every other carried item is offered, because what an oil does is not
    # known until it is used. With nothing else carried the oil is poured
    # out.
    private def rub_with(letter : Char) : Nil
      id = id_under letter
      return unless id

      found = @game.player.inventory.entries.reject { |held, _item| held == letter }
      if found.empty?
        @game.perform Action::Quaff.new(id)
        return
      end

      choose("Put the oil on what?", found) do |key|
        next if key.nil? && modern_controls?

        choice = key ? id_under(key) : nil
        @game.perform Action::Quaff.new(id, choice) if choice
        refresh
      end
    end

    # Asks which scroll to read, then reads it. `r` does this.
    #
    # A scroll of identify needs a second question: which carried item it
    # names. `Game#effect_of` says so before the turn is spent.
    def read : Nil
      complaint = @game.cannot_read
      if complaint
        say complaint
        return
      end

      offer "Read what?", "You have nothing to read.",
        ->(item : Item) { item.kind.item_class.scroll? } do |letter|
        read_at letter
      end
    end

    # Reads the scroll under *letter*, and asks whatever it needs asked.
    private def read_at(letter : Char) : Nil
      if @game.marks_first? letter
        bless_with letter
      elsif @game.target_needed? letter
        aim_with letter
      elsif @game.choice_needed? letter
        @game.effect_of(letter).repair? ? repair_with(letter) : identify_with(letter)
      else
        read_now letter
      end
    end

    # Reads a scroll that wants a square, then puts the cursor up.
    #
    # The scroll is spent and the turn is taken before the question, because
    # what the scroll wants a square for depends on the blessing on it, and
    # reading it is how the character finds that out. Backing out of the aim
    # gives up what the scroll had left to do.
    private def aim_with(letter : Char) : Nil
      read_now letter
      refresh
      scroll = @game.asking
      return unless scroll

      @aimed = scroll
      start_aiming Aiming::Read, nil, 0
    end

    # Reads a scroll of blessing or of remove curse, then asks what it works
    # on.
    #
    # The scroll is spent and the marks are made before the question goes up,
    # because the marks are what the character picks by. `#refresh` between
    # the two puts them on screen.
    private def bless_with(letter : Char) : Nil
      read_now letter
      refresh
      scroll = @game.asking
      return unless scroll

      ask_the_target scroll
    end

    # Asks which carried item the spent *scroll* works on.
    #
    # Backing out of this gives up what the scroll had left to do, so it asks
    # again before it lets go.
    private def ask_the_target(scroll : Item) : Nil
      found = @game.anointable
      if found.empty?
        @game.perform Action::Choose.new
        refresh
        return
      end

      title = scroll.kind.effect.remove_curse? ? "Lift a curse from what?" : "Bless what?"
      choose(title, found) do |key|
        if key
          @game.perform Action::Choose.new(id_under key)
          refresh
        else
          confirm_giving_up scroll
        end
      end
    end

    # Checks that backing out of the scroll's question was meant.
    #
    # The scroll is gone either way. What is being given up is the one thing
    # it had left to do.
    private def confirm_giving_up(scroll : Item) : Nil
      ask("Give up what the scroll has left? The marks stay either way.",
        "yn", default: 'n') do |key|
        if key == 'y'
          @game.perform Action::Choose.new
          refresh
        else
          ask_the_target scroll
        end
      end
    end

    # Asks which carried item the scroll under *letter* names, then reads it.
    #
    # Only what has something left to learn is offered, and each row says
    # what that is. With nothing to offer the scroll goes to `Game`, which
    # refuses a known scroll and keeps it, and reads an unknown one. Backing
    # out of the menu leaves the scroll unread.
    private def identify_with(letter : Char) : Nil
      found = @game.identifiable letter
      if found.empty?
        read_now letter
        return
      end

      reading = @game.player.inventory[letter].try &.kind
      note = ->(entry : {Char, Item}) do
        "(#{Play.unlearned @game.unlearned(entry[1], reading)})".as(String?)
      end

      choose("Identify what?", found, note) do |key|
        next unless key

        read_now letter, id_under(key)
        refresh
      end
    end

    # What a row of the identify menu says is left to learn.
    #
    # The note names the item type as "kind", then the blessing, then the
    # rolled stats of a weapon or a piece of armor as "stats", as in
    # "kind, blessing and stats unknown".
    def self.unlearned(left : Game::Unlearned) : String
      words = [] of String
      words << "kind" if left.kind?
      words << "blessing" if left.blessing?
      words << "stats" if left.stats?

      listed = words.size < 2 ? words.join : "#{words[...-1].join ", "} and #{words.last}"
      "#{listed} unknown"
    end

    # Asks which carried item the scroll under *letter* mends.
    #
    # Only what is damaged is offered. A condition is written into an item's
    # name, so this is a list the character can already read off their own
    # pack, and there is nothing to be gained by offering what is whole.
    private def repair_with(letter : Char) : Nil
      ask_which letter, "Repair what?" do |item|
        item.mendable? && item.condition.damaged?
      end
    end

    # Asks which carried item answering the block the scroll under *letter*
    # works on, then reads the scroll.
    #
    # The scroll itself is not offered. It is about to be used up.
    #
    # Nothing to work on reads the scroll anyway. It is used up either way,
    # and saying so is clearer than refusing to read it.
    private def ask_which(letter : Char, title : String, & : Item -> Bool) : Nil
      found = @game.player.inventory.entries.select do |held, item|
        held != letter && yield item
      end

      if found.empty?
        read_now letter
        return
      end

      choose(title, found) do |key|
        next if key.nil? && modern_controls?

        read_now letter, key ? id_under(key) : nil
        refresh
      end
    end

    # Asks which wand to zap, then zaps it. `z` does this.
    #
    # A wand that needs a square to aim at puts the targeting cursor up
    # instead. A second press of `z` looses it.
    def zap : Nil
      if shooting?
        loose
        return
      end

      offer "Zap what?", "You have nothing to zap.",
        ->(item : Item) { item.kind.item_class.wand? } do |letter|
        zap_at letter
      end
    end

    # Zaps the wand under *letter*, or puts the cursor up for one that is
    # aimed.
    private def zap_at(letter : Char) : Nil
      item = @game.player.inventory[letter]
      return unless item

      if @game.effect_of(letter).aimed?
        start_aiming Aiming::Zap, letter, item.kind.reach
      else
        id = id_under letter
        @game.perform Action::Zap.new(id) if id
      end
    end

    # ------------------------------------------------------------ equipment

    # Asks which carried item to wield or wear, then wields or wears it.
    #
    # Weapons and armor are both offered. `Game#don` decides by what the item
    # is, and takes off what is in its slot first.
    def wield : Nil
      offer "Wield or wear what?", "You have nothing to wield or wear.",
        ->(item : Item) { !Slot.for(item).nil? } do |letter|
        wield_at letter
      end
    end

    # Wields or wears what is under *letter*.
    private def wield_at(letter : Char) : Nil
      id = id_under letter
      @game.don id if id
    end

    # Asks what to take off, then takes it off.
    #
    # One thing readied needs no question. More than one does. Nothing is
    # said and nothing else happens.
    def take_off : Nil
      held = @game.readied

      case held.size
      when 0
        say "You are not wearing or holding anything."
      when 1
        @game.perform Action::Remove.new(held.first[0])
        refresh
      else
        choose_slot held
      end
    end

    # Takes off what is under *letter*, if it is readied.
    private def take_off_at(letter : Char) : Nil
      slot = @game.slot_of letter
      @game.perform Action::Remove.new(slot) if slot
    end

    # Asks which of *held* to take off.
    private def choose_slot(held : Array({Slot, Item})) : Nil
      worn = held.map_with_index do |(slot, item), index|
        Listing.new Widgets::Menu.letter(index), item, slot
      end

      choose_by_class("Take off what?", worn, about(held.map &.[1])) do |key|
        next unless key

        found = held[Widgets::Menu.index key]?
        next unless found

        @game.perform Action::Remove.new(found[0])
        refresh
      end
    end

    # Lights or puts out a torch, a candle or a wall sconce, or drives an
    # iron spike into a shut door.
    #
    # One thing to apply needs no question. More than one does. Nothing is
    # said and nothing else happens.
    def apply : Nil
      found = @game.appliable

      case found.size
      when 0
        say "You have nothing to light or spike, and there is no sconce beside you."
      when 1
        @game.perform lighting(found.first)
        refresh
      else
        choose_target found
      end
    end

    # Everything the item under *letter* could be applied to now.
    private def appliable_at(letter : Char) : Array(Apply)
      @game.appliable.select { |target| target.letter == letter }
    end

    # Applies the item under *letter*. Several targets for it ask which, as
    # `a` does.
    private def apply_at(letter : Char) : Nil
      found = appliable_at letter

      case found.size
      when 0
        refresh
      when 1
        @game.perform lighting(found.first)
        refresh
      else
        choose_target found
      end
    end

    # Asks which of *found* to apply.
    private def choose_target(found : Array(Apply)) : Nil
      about = applying_about found
      entries = found.each_with_index.map do |target, index|
        key = Widgets::Menu.letter index
        if listing = about[key]?
          listed([listing]).first.copy_with(text: applying(target))
        else
          Widgets::Menu::Entry.new key, applying(target)
        end
      end

      choose("Apply what?", entries, about) do |key|
        next unless key

        target = found[Widgets::Menu.index key]?
        next unless target

        @game.perform lighting(target)
        refresh
      end
    end

    # What each row of the apply menu is about.
    #
    # A row for a wall sconce is about no carried item, so it is left out and
    # the highlight on it hangs no box.
    private def applying_about(found : Array(Apply)) : Hash(Char, Listing)
      detail = {} of Char => Listing

      found.each_with_index do |target, index|
        letter = target.letter
        next unless letter

        item = @game.player.inventory[letter]
        next unless item

        letter_of = Widgets::Menu.letter index
        detail[letter_of] = Listing.new letter_of, item,
          @game.slot_of(letter)
      end

      detail
    end

    # *target* as the action that lights it or puts it out.
    #
    # `Roguelike::Apply` names a carried light by its letter, a sconce by its
    # square and a spike by both. `Action::Apply` is divided the same way.
    # This method is a translation and nothing more.
    private def lighting(target : Apply) : Action::Apply
      letter = target.letter
      return Action::Apply.new(at: {target.x, target.y}) unless letter
      return Action::Apply.new(item: id_under(letter), at: {target.x, target.y}) if target.aimed?

      Action::Apply.new(item: id_under letter)
    end

    # What one row of the apply menu says.
    private def applying(target : Apply) : String
      letter = target.letter

      if letter && target.aimed?
        way = Direction.between @game.player.at, {target.x, target.y}
        item = @game.carried letter
        name = item ? item_menu_text(item) : "nothing"
        return "#{name} — spike the door #{way.try(&.label) || "beside you"}"
      end

      if letter
        item = @game.carried letter
        return item ? item_menu_text(item) : "nothing"
      end

      fitting = @game.floor.fixture target.x, target.y
      return "nothing" unless fitting

      where = target.x == @game.player.x && target.y == @game.player.y ? "here" : "beside you"

      "the #{fitting.label} #{where}"
    end

    # Asks which carried item answering *wanted* to use. Runs *chosen* with
    # the letter. Says *nothing* when the character carries none.
    private def offer(title : String, nothing : String, wanted : Item -> Bool,
                      &chosen : Char -> Nil) : Nil
      found = @game.player.inventory.select { |item| wanted.call item }

      if found.empty?
        say nothing
        return
      end

      choose(title, found) do |key|
        next unless key

        chosen.call key
        refresh
      end
    end

    # Puts the camera on the character.

    # Puts what the game holds back on the screen.
    #
    # Everything shown comes from `Game`. This method is the one place the two
    # are put in step. It runs after anything that changes the game.
    #
    # A command that sent missiles across the floor is drawn in flight first,
    # and the screen is drawn from the run once the last has landed. A
    # flight still in the air from before is taken off, because the key
    # pressed part way through it has taken a turn of its own.
    def refresh : Nil
      start_command
      keep_now_and_then
      stop_flying

      pending = @frames
      unless pending.empty?
        @frames = [] of Frame
        return take_off pending
      end

      redraw
    end

    # Writes the run once `AUTOSAVE_EVERY` turns have passed since the last
    # save. It says nothing, so a walk or a rest goes on through it.
    #
    # A recorded run being watched is not written. A run that is over is
    # written by `#show_ending`, which retires it as well.
    private def keep_now_and_then : Nil
      return if @viewer || @game.over?
      return if @game.turn - @kept_turn < AUTOSAVE_EVERY

      keep send: false
    end

    # Draws the screen from the run as it stands.
    private def redraw : Nil
      arrive_on_floor unless @map.floor.same? @game.floor
      come_home if @home && @home_turn != @game.turn
      @screen.rule.label = Play.floor_name(@game.floor)
      @map.clear_marks
      @map.clear_highlights
      drop_stale_hover

      # A turn passing takes the map's pointer off. The route was worked out
      # over a floor that has since moved.
      unless @pointing.try(&.turn) == @game.turn && @pointing.try(&.floor) == @game.floor.id
        @pointing = nil
      end
      unless @trail.try(&.turn) == @game.turn && @trail.try(&.floor) == @game.floor.id && @pending.nil?
        @trail = nil
      end
      @map.clear_trail
      seen = @game.look
      @map.sight = seen
      @map.knowledge = @game.knowledge

      refresh_info seen
      @tooltip.hide unless @tooltip.hanging?
      restate_examine

      # The pane reads the floor for what is lying about and the knowledge for
      # what was lying about. A mark is something standing on a square, which
      # is the character now and the monsters later.
      @map.mark @game.player.x, @game.player.y, Palette.player
      offer_directions
      show_trail
      show_found
      show_route
      show_aim
      show_noise
      refresh_log
      restate_rule
      land

      show_ending
      restate_transport
      pan_after_teleport
    end

    # Shows the floor the character is on, with them in the middle of the
    # window.
    #
    # A staircase leads to another map, often of another size, so there is
    # nowhere to pan from. The camera goes straight there, before the new
    # floor is first drawn.
    private def arrive_on_floor : Nil
      @drag = nil
      @home = nil
      @map.floor = @game.floor
      @map.center_on @game.player.x, @game.player.y
    end

    # The teleport the last action made, if the camera has not panned for it.
    private def teleport : Event::Teleported?
      found = @game.events.find(&.is_a?(Event::Teleported)).as(Event::Teleported?)
      found unless found.same? @panned
    end

    # Pans the camera onto the character after a teleport.
    #
    # The pan ends with the character as near the middle of the window as the
    # edges of the floor allow. Where the character landed is the one thing a
    # person wants to find, and a camera that jumps there leaves them hunting
    # for it.
    private def pan_after_teleport : Nil
      found = teleport
      return unless found

      @panned = found
      return unless @map.pan_to @game.player.x, @game.player.y

      start_panning
    end

    # Takes the keyboard and arms the first frame of the pan.
    #
    # An application with no clock cannot arm one, and `--no-flicker` asks
    # for nothing to move on a clock, so the camera arrives at once in both.
    private def start_panning : Nil
      app = @app
      return stop_panning unless app && @flicker.burning?

      @hurry.grab app
      arm_pan app
    end

    # Arms the next frame of the pan on *app*.
    private def arm_pan(app : Widgets::App) : Nil
      @pan_timer = app.after(PAN) { pan_on }
      stop_panning unless @pan_timer
    end

    # Moves the camera one frame and arms the next.
    private def pan_on : Nil
      @pan_timer = nil
      app = @app
      return stop_panning unless app && @map.pan

      arm_pan app
    end

    # Puts the camera where the pan ends and gives the keyboard back.
    private def stop_panning : Nil
      timer = @pan_timer
      @pan_timer = nil
      @app.try &.cancel(timer) if timer

      @map.finish_pan
      @hurry.let_go
    end

    # Whether the camera is panning.
    def panning? : Bool
      @map.panning?
    end

    # Writes the readout under the pointer again.
    #
    # Two things go stale between one refresh and the next. What is on the
    # square changes: a creature dies, an item is picked up, a door opens. And
    # the camera moves under a pointer that did not, so the cell the pointer
    # sits over is no longer the square the readout names.
    #
    # The keyboard cursor is moved by neither. It is held to a square rather
    # than to a cell, and `Examiner#move` brings that square into view rather
    # than letting the camera carry it off.
    private def restate_examine : Nil
      here = @pointer.spot
      return @examiner.restate if @examiner.cursoring? || here.nil?
      return if @examiner.point_at_screen here[0], here[1]

      @examiner.restate
    end

    # Puts the screen the run ends with up, once.
    #
    # Everything that changes the game ends with `#refresh`, so this is the
    # one place that has to notice. Dying, climbing down and climbing out all
    # arrive here, and the heading is what tells them apart.
    #
    # An owner that has not built an `App` yet has nowhere to put a modal.
    # `#initialize` refreshes before there is one, and a run cannot be over at
    # that point anyway.
    private def show_ending : Nil
      return unless @game.over?
      return if @ended || @app.nil?

      # A recorded run ends on the banner. The box asks whether to play
      # again, and a recorded run has nothing to play again.
      return if @viewer

      @ended = true
      stop_aiming
      keep

      @placard.on_answer = ->(key : Char?) do
        @again = key == 'y'
        @finished = true
        nil
      end

      if modern_controls?
        choices = [
          Widgets::Prompt::Choice.new('y', "Play again"),
          Widgets::Prompt::Choice.new('n', "Quit"),
        ]
        @placard.show_named application, Placards.heading(@game.outcome),
          Placards.ending(@game), choices, 'n',
          footer: "A/D · f choose · Esc=Quit"
      else
        @placard.show application, Placards.heading(@game.outcome),
          Placards.ending(@game), Placards::AGAIN_KEYS,
          default: Placards::AGAIN_DEFAULT, footer: Placards::AGAIN_FOOTER
      end
    end

    # Lights up the way to wherever the map is pointing.
    #
    # The square the person picked is lit whether or not a way there is
    # known, so a staircase with no route to it is still marked. The
    # character's own square is left alone: they can see where they are.
    private def show_route : Nil
      found = @pointing
      return unless found

      @map.highlight found.goal[0], found.goal[1]

      found.route.each_with_index do |spot, index|
        next if index.zero?

        @map.highlight spot[0], spot[1]
      end
    end

    # Draws the way explore is heading, past the character's own square.
    private def show_trail : Nil
      found = @trail
      return unless found && @pointing.nil?

      found.route.each_with_index do |spot, index|
        @map.trail_on spot[0], spot[1] unless index.zero?
      end
    end

    # Lights up every square the command waiting for a direction would take.
    #
    # Four doors around one square are four answers, and a person has to see
    # which is which before they pick one.
    private def offer_directions : Nil
      waiting = @pending
      return unless waiting

      answers(waiting).each do |direction|
        spot = direction.from @game.player.x, @game.player.y
        @map.highlight spot[0], spot[1]
      end
    end

    # Answers a mouse report the widgets did not claim.
    #
    # The right button held down on the map drags the view, or opens the
    # context menu when it comes up on the square it went down on. Every other
    # report goes to `#pointed`.
    #
    # Answers the sequence the terminal needs, as `#pointed` does.
    def reported(report : TermBuf::Events::Mouse) : String?
      x = report.x
      y = report.y

      # A button going down takes the hover box down, and so does a drag.
      drop_hover if report.action.press? || @drag
      return pointed(x, y, Play.click?(report)) unless dragging? report

      if report.action.press?
        @drag = Drag.new({x, y}, @map.camera) if @map.cell_at_screen(x, y)
      elsif report.action.release?
        held = @drag
        @drag = nil
        right_clicked held, x, y if held
      else
        drag_to x, y
      end

      pointed x, y
    end

    # Whether *report* is a button going down on the map rather than the
    # pointer moving.
    #
    # A wheel notch arrives as a press too, and it says nothing about where
    # the person wants to look. The right button drags the view instead.
    def self.click?(report : TermBuf::Events::Mouse) : Bool
      report.action.press? && !report.button.wheel? && !report.button.right?
    end

    # Whether *report* starts, moves or ends a drag of the view.
    #
    # A drag starts with the right button going down and moves with the
    # pointer while it is held. Any release ends it, because some terminals
    # do not say which button came up. A modal box owns the screen, so no
    # drag starts while one is up.
    private def dragging?(report : TermBuf::Events::Mouse) : Bool
      return !@drag.nil? if report.action.release?
      return false unless report.button.right?
      return !@drag.nil? if report.action.motion?

      !modal? && !@menu.showing?
    end

    # Whether *one* and *other* are the same cell or neighbors. A right press
    # that stays this close to where it went down is a click.
    def self.near?(one : {Int32, Int32}, other : {Int32, Int32}) : Bool
      Math.max((one[0] - other[0]).abs, (one[1] - other[1]).abs) <= 1
    end

    # Moves the camera so that the square the drag started on sits under
    # *x*, *y*.
    #
    # The pointer has to leave the cells beside where it went down first. A
    # click that wobbles a cell does not move the view.
    #
    # The grid stops the camera at the edges of the floor.
    private def drag_to(x : Int32, y : Int32) : Nil
      found = @drag
      return unless found

      unless found.moved
        return if Play.near? found.from, {x, y}

        @drag = found = found.copy_with moved: true
      end

      wanted = {found.camera[0] + found.from[0] - x, found.camera[1] + found.from[1] - y}
      before = @map.camera
      @map.camera = wanted
      leave_home before unless @map.camera == before
    end

    # Records that the camera left *before* by hand, so the next turn can
    # put it back.
    #
    # A drag and a scroll key both use this. The first move of a stretch
    # keeps its place, and a later one leaves it be.
    private def leave_home(before : {Int32, Int32}) : Nil
      return if @home

      @home = before
      @home_turn = @game.turn
    end

    # Puts the camera back where it was before the view was dragged, then
    # brings the character into view.
    #
    # The character may have moved since, so the camera follows them from
    # where it was rather than staying where it was.
    private def come_home : Nil
      found = @home
      return unless found

      @home = nil
      @drag = nil
      @map.camera = found
      @map.follow @game.player.x, @game.player.y
    end

    # Records that the pointer is at *x*, *y* of the buffer. *click* says the
    # person pressed a button rather than moved the pointer.
    #
    # Answers the sequence the terminal needs. Answers `nil` when it needs
    # none.
    #
    # A pointer moving over the map points the readout, until `x` puts the
    # cursor on the map. A person who pressed `x` is reading with the
    # keyboard. A pointer brushing past would take the cursor off what they
    # are reading. So while the cursor is on the map, only a click moves it.
    def pointed(x : Int32, y : Int32, click : Bool = false) : String?
      # A menu owns the screen while it is up, and it puts its own box up
      # from the row the highlight is on. The report has already moved that
      # highlight, so this leaves the box where the menu put it. What the
      # sidebar rows wrote down is dropped: they are behind the menu.
      if @menu.showing?
        @detailed = nil
        @nearby.unmark
        spotlight nil
        drop_hover
        return @pointer.away
      end

      # Every other modal box owns the screen the same way, and none of them
      # has a box of its own to keep up. The item search's bar over the map
      # counts as off the map.
      if held_off_map?(x, y)
        @nearby.unmark
        spotlight nil
        return pointer_away
      end

      # The sidebar rows have already had this event and written down what
      # the pointer is over. A row with something to say puts the box up and
      # takes the pointer off the map: the pointer is not on the map.
      found = @detailed
      @detailed = nil
      held = hovered found, x, y
      @nearby.keep held ? held[0] : nil
      spotlight @nearby.spot
      app = @app

      if held && app
        @tooltip.show app, held[0], held[1]
        if found
          drop_hover
          return @pointer.away
        end
      else
        @tooltip.hide
      end

      if @examiner.cursoring? && !click
        # The shape still follows the pointer. The pointer is over the map,
        # whatever the readout is pointing at.
        drop_hover
        return @map.cell_at_screen(x, y) ? @pointer.over(x, y) : pointer_away
      end

      return pointer_away unless @examiner.point_at_screen x, y

      walk_toward @examiner.spot if click

      shape = @pointer.over x, y
      rest_on x, y
      shape
    end

    # Lights *spot* on the map, and blinks it, for the Seen row under the
    # pointer. `nil` puts the light out.
    #
    # The square blinks on `BLINK` while the flames move. Under `--no-flicker`
    # nothing moves on a clock, and it stays lit.
    private def spotlight(spot : {Int32, Int32}?) : Nil
      return if spot == @spotted

      stop_blinking
      @spotted = spot
      @map.spotlight = spot
      arm_blink if spot
    end

    # Arms the next blink, when there is a clock and the flames move.
    private def arm_blink : Nil
      app = @app
      return unless app && @flicker.burning?

      @blink_timer = app.after(BLINK) { blink }
    end

    # Turns the lit square off if it is on, and on if it is off.
    private def blink : Nil
      @blink_timer = nil
      @map.spotlight = @map.spotlight ? nil : @spotted
      arm_blink
    end

    # Cancels the next blink.
    private def stop_blinking : Nil
      timer = @blink_timer
      @blink_timer = nil
      @app.try &.cancel(timer) if timer
    end

    # Answers a click on a square of the map, or on the Seen row of what is
    # there.
    #
    # The first click draws the way there. A second click on the same square
    # walks it. A click on any other square draws the way to that one
    # instead, so changing your mind costs one click rather than two.
    #
    # A square the character knows nothing about is read out and no more.
    # There is no way to a square nobody has seen.
    private def walk_toward(goal : {Int32, Int32}?) : Nil
      return interrupted if walking? || resting?

      stop_trailing
      return if goal.nil? || @game.over?
      return if goal == @game.player.at

      found = @pointing
      return walk found if found && found.goal == goal && found.walkable?

      draw_route goal
    end

    # Works out the way to *goal* and lights it up. No turn is taken.
    private def draw_route(goal : {Int32, Int32}) : Nil
      return unless @game.knowledge.crossable? goal

      route = @game.route_to goal
      if route.size < 2
        say "You know no way there."
        return
      end

      aim_at goal, route
      arm_fade
      refresh
    end

    # Arms the timer that takes the route just drawn off the map, and
    # cancels the one for the route before it.
    private def arm_fade : Nil
      stop_fading
      app = @app
      return unless app

      drawn = @pointing
      @fade_timer = app.after(ROUTE_FADE) { fade drawn }
    end

    # Takes the route off the map if it is still the one the timer was armed
    # for.
    private def fade(drawn : Pointing?) : Nil
      @fade_timer = nil
      stop_pointing if drawn && @pointing == drawn
    end

    # Cancels the timer that fades the route.
    private def stop_fading : Nil
      timer = @fade_timer
      @fade_timer = nil
      @app.try &.cancel(timer) if timer
    end

    # Sets `#trail` from the way the explore step just taken was planned.
    #
    # It reads `Game#explore_plan` and plans nothing, so the walk takes the
    # same steps whether or not anything draws it. The route is cut at the
    # character's square. A way shorter than `TRAIL_STEPS` is not drawn.
    private def follow_trail : Nil
      @trail = nil
      route = @game.explore_plan
      return unless route

      here = route.index @game.player.at
      return unless here && route.size - 1 - here >= TRAIL_STEPS

      @trail = Trail.new @game.floor.id, route[here..], @game.turn
    end

    # Arms the timer that takes the trail off once an explore walk is over.
    private def arm_trail_fade : Nil
      return unless @trail && @pointing.nil?

      stop_fading
      app = @app
      return unless app

      drawn = @trail
      @fade_timer = app.after(ROUTE_FADE) { fade_trail drawn }
    end

    # Takes the trail off the map if it is still the one the timer was
    # armed for.
    private def fade_trail(drawn : Trail?) : Nil
      @fade_timer = nil
      stop_trailing if drawn && @trail == drawn
    end

    # Takes the trail off the map at once.
    private def stop_trailing : Nil
      return unless @trail

      @trail = nil
      stop_fading
      refresh
    end

    # Walks to where the map is pointing.
    #
    # The pointer comes off first. The walk takes turns, and a route drawn
    # before them is stale by the time they are over. The walk plans each
    # step again as it goes, so what it finds on the way can shorten it.
    private def walk(pointing : Pointing) : Nil
      @pointing = nil
      stop_fading
      stop_gliding

      start_walking @game.travelling(pointing.goal)
    end

    # ------------------------------------------------------ context menu

    # Answers the right button coming up where it went down.
    #
    # A press that stayed within a cell of where it went down is a click, and
    # opens the menu for that square. A press that went further was a drag,
    # and has already moved the view. A click while a walk or a rest runs
    # stops it, as a left click does.
    private def right_clicked(held : Drag, x : Int32, y : Int32) : Nil
      return if held.moved || !Play.near?(held.from, {x, y})
      return interrupted if walking? || resting?
      return unless @mousing

      spot = @map.cell_at_screen held.from[0], held.from[1]
      show_context_menu spot, held.from if spot
    end

    # Opens the menu for the square under the examine cursor. `m` does this.
    #
    # It does nothing while the cursor is off the map or is aiming a shot.
    def context_menu_at_cursor : Nil
      return unless @examiner.cursoring? && @aiming.nil?

      spot = @examiner.spot
      anchor = @examiner.screen_spot
      show_context_menu spot, anchor if spot && anchor
    end

    # Puts the menu for *spot* up beside *anchor*, a cell of the buffer.
    #
    # Nothing opens while a box is up, while the run is over or being
    # watched, or for a square the character knows nothing about. A square
    # beyond the character's reach has its route drawn while the menu is up.
    private def show_context_menu(spot : {Int32, Int32}, anchor : {Int32, Int32}) : Nil
      return if @viewer || @game.over? || modal? || @pending || @aiming

      rows = ContextMenu.rows @game, spot, control_scheme
      return if rows.empty?

      stop_trailing
      @context_rows = rows
      @context_spot = spot
      @context_menu.items.replace(rows.map do |row|
        Widgets::DropdownMenu::Item.new row.label, hint: row.hint, enabled: row.enabled
      end)

      preview_route spot
      @context_menu.open_at application, anchor[0], anchor[1]
    end

    # Draws the way to *spot* without arming the timer that takes it off. The
    # menu takes it off when it goes down.
    private def preview_route(spot : {Int32, Int32}) : Nil
      return if Notice.touching?(@game.player.at, spot)
      return unless @game.knowledge.crossable? spot

      route = @game.route_to spot
      return if route.size < 2

      stop_fading
      aim_at spot, route
      refresh
    end

    # Takes the route the menu drew off the map when the menu goes down with
    # no choice made.
    private def dismissed_context : Nil
      spot = @context_spot
      @context_spot = nil
      stop_pointing if spot && @pointing.try(&.goal) == spot
    end

    # Does what choosing row *index* of the menu does.
    private def chose_context(index : Int32) : Nil
      row = @context_rows[index]?
      spot = @context_spot
      @context_spot = nil
      return unless row && spot

      case row.verb
      in .examine?
        @examiner.start spot unless @examiner.cursoring?
        @examiner.point_at spot[0], spot[1]
        refresh
      in .walk?
        @pointing = nil
        go_to spot
      in .open?, .close?, .spike?, .descend?, .ascend?, .drink?, .fill?, .pick_up?
        run_errand row.verb, spot
      end
    end

    # Does *verb* on *target*, walking to where it can be done first.
    private def run_errand(verb : ContextVerb, target : {Int32, Int32}) : Nil
      @pointing = nil
      here = ContextErrand.new verb, target, @game.player.at, @game.floor.id
      return do_errand here if ContextMenu.reached?(verb, @game, target)

      stand = ContextMenu.stand_for verb, @game, target
      unless stand
        refresh
        return say "You know no way there."
      end

      start_walking @game.travelling(stand),
        ContextErrand.new(verb, target, stand, @game.floor.id)
    end

    # Does *errand* if the walk that carried it ended on the square it was
    # sent to and nothing else stopped it. Any other end drops it without a
    # word.
    #
    # Stepping onto a staircase writes a line, and a line stops a walk with
    # `Halt::Told`. That line is the arrival, so it counts as one for a verb
    # done on the staircase.
    def finish_errand(walk : Game::Walk, errand : ContextErrand) : Nil
      halt = walk.halt
      return unless halt
      return unless halt.arrived? || (halt.told? && stairs_arrival?(errand))
      return unless @game.player.at == errand.stand
      return unless ContextMenu.reached?(errand.verb, @game, errand.target)

      do_errand errand
    end

    # Whether *errand* is a verb done on the staircase the character stands
    # on.
    private def stairs_arrival?(errand : ContextErrand) : Bool
      errand.verb.reach.on? && @game.standing_on.stairs?
    end

    # Does the verb of *errand* where the character now stands.
    private def do_errand(errand : ContextErrand) : Nil
      return if @game.over? || errand.floor != @game.floor.id

      target = errand.target
      case errand.verb
      in .examine?, .walk? then nil
      in .open?            then open_there target
      in .close?           then close_there target
      in .spike?           then spike_there target
      in .descend?         then descend
      in .ascend?          then ascend
      in .drink?           then drink_fountain
      in .fill?            then fill_skin
      in .pick_up?         then pick_up
      end
    end

    # Opens the door on *spot*, which the character stands beside. A door
    # already open is said the way `o` says it.
    private def open_there(spot : {Int32, Int32}) : Nil
      way = Direction.between @game.player.at, spot
      unless way && @game.doors(Terrain::ClosedDoor).includes?(way)
        return say "There is nothing to open beside you."
      end

      act Pending::Open, way
    end

    # Shuts the door on *spot*, which the character stands beside.
    private def close_there(spot : {Int32, Int32}) : Nil
      way = Direction.between @game.player.at, spot
      unless way && @game.doors(Terrain::OpenDoor).includes?(way)
        return say "There is nothing to close beside you."
      end

      act Pending::Close, way
    end

    # Offers to drive a spike into the shut door on *spot*, which the
    # character stands beside. It asks the question `c` asks.
    private def spike_there(spot : {Int32, Int32}) : Nil
      way = Direction.between @game.player.at, spot
      spike = @game.spike_carried
      unless spike && way && @game.doors(Terrain::ClosedDoor).includes?(way)
        return say "There is nothing to spike beside you."
      end

      if @game.floor.spiked? spot[0], spot[1]
        return say "The door already has a spike in it."
      end

      ask_to_spike spike, spot
    end

    # Records that the pointer is off the map. Also used when the mouse is
    # turned off and when the walk ends.
    #
    # The tooltip goes with it. A box left hanging over a map nobody is
    # pointing at is a box in the way.
    def pointer_away : String?
      @tooltip.hide
      drop_hover
      @pointer.away
    end

    # Turns hover mode on or off and writes it to the `hover` option. `` ` ``
    # does this.
    def toggle_hover : Nil
      self.hovering = !@hovering
      keep_hover
    end

    # Turns hover mode on or off for this run alone.
    #
    # A change takes the box down. With hover mode on, the next rest of the
    # pointer on a square puts it up.
    def hovering=(wanted : Bool) : Bool
      return wanted if wanted == @hovering

      @hovering = wanted
      drop_hover
      @examiner.hovering = wanted
      wanted
    end

    # Writes hover mode to the options file. Without `Options.current` there
    # is no file to write.
    private def keep_hover : Nil
      options = Options.current
      return unless options

      options.hover = @hovering
      options.write @options_screen.root
    rescue error : IO::Error
      report_warning "Hover mode could not be saved. It applies for this session: #{error.message}"
    end

    # Takes the hover box down and stops the wait for it. Nothing puts it up
    # again until the pointer comes to rest on a square.
    def drop_hover : Nil
      timer = @dwell_timer
      @dwell_timer = nil
      @app.try &.cancel(timer) if timer
      @dwell_cell = nil
      @hover_box.hide
    end

    # Starts the wait for the hover box on the cell *x*, *y* of the buffer,
    # which is the square under the pointer.
    #
    # A report from the cell already waited on changes nothing. A report from
    # any other cell takes the box down and starts the wait again. An
    # application with no clock puts the box up at once.
    private def rest_on(x : Int32, y : Int32) : Nil
      return unless @hovering
      return if @dwell_cell == {x, y}

      drop_hover
      return if @examiner.cursoring? || @drag || modal?

      app = @app
      return unless app

      @dwell_cell = {x, y}
      @dwell_turn = @game.turn
      @dwell_timer = app.after(HOVER_DWELL) { dwelt }
      dwelt unless @dwell_timer
    end

    # Puts the hover box up once the pointer has rested long enough.
    #
    # It checks again that nothing has changed: the pointer still on the cell,
    # the readout still on its square, no turn gone by and no box holding the
    # screen.
    private def dwelt : Nil
      @dwell_timer = nil
      cell = @dwell_cell
      app = @app
      return unless cell && app && @hovering
      return if @examiner.cursoring? || @drag || modal?
      return unless @dwell_turn == @game.turn && @pointer.spot == cell
      return unless @examiner.spot && @map.cell_at_screen(*cell) == @examiner.spot

      @hover_box.show_at app, @screen.map, cell, @examine.items, @examine.feature,
        @examine.enemy, @examine.wound
    end

    # Takes the hover box down once a turn has passed since the pointer came
    # to rest. What is on the square may have changed.
    private def drop_stale_hover : Nil
      drop_hover if @dwell_cell && @dwell_turn != @game.turn
    end

    # Takes in an event before the widgets see it.
    #
    # A key takes the hover box down, whatever the key goes on to do. A
    # button pressed on the mouse moves the focus.
    #
    # Answers whether the widgets see *event*. A key, a click or a paste is
    # held back while the log holds lines to read. See `#holds?`.
    def delivered(event : TermBuf::Event) : Bool
      if holds? event
        flash_badge
        return false
      end

      mark_command event
      drop_hover if event.is_a?(TermBuf::Events::Key)
      focus_under event
      true
    end

    # Answers the layout to a screen of *columns* by *rows*.
    #
    # A menu that is up is sized again. The owner calls this before it tells
    # the application about the new size, so the new rectangle is passed
    # rather than read back off the tree.
    def fit(columns : Int32, rows : Int32) : Nil
      @columns = columns
      @rows = rows
      @context_menu.close
      @screen.fit columns, rows
      @ring.fit
      @news_page.screen_rows = rows
      fit_log columns

      @prompt.refit Rect.new(0, 0, columns, rows)
      @placard.fit_into Rect.new(0, 0, columns, rows)
      @entry.fit_into Rect.new(0, 0, columns, rows)
      @console.try do |pane|
        pane.fit_into Rect.new(0, 0, columns, rows)
        pane.redraw
      end

      app = @app
      @menu.refit Rect.new(0, 0, columns, rows), app.tree.policy if app
      @options_screen.refit Rect.new(0, 0, columns, rows)
      @search_pane.try { |pane| pane.fit_into Rect.new(0, 0, columns, rows) if pane.showing? }

      # A box of messages holds its lines wrapped to the width it was opened
      # at, so a window that changed size is filled again rather than sized
      # again. It goes back to the newest message, which is where a box just
      # opened stands anyway.
      @history.show application, @game.log.lines if app && @history.showing?

      # A smaller window can leave the character outside the map. The camera
      # brings them back unless it was moved by hand.
      keep_in_view
      refresh
    end

    # Starts *command*. Finds the one door beside the character it acts on,
    # or asks which one.
    private def start(command : Pending, verb : String) : Nil
      found = answers command

      case found.size
      when 0
        say "There is nothing to #{verb} beside you."
      when 1
        act command, found.first
      else
        @pending = command
        say "Which way? Press a direction, or Escape."
      end
    end

    # Runs *command* on the door *direction*.
    #
    # `Game` says what happened either way. A door that will not shut says
    # why, and this method must not write over that with a guess.
    private def act(command : Pending, direction : Direction) : Nil
      case command
      in .open?  then @game.perform Action::Open.new(direction)
      in .close? then return close_toward direction
      in .run?   then dash direction
      end

      refresh
    end

    # The directions *command* acts on. The map lights up their squares.
    #
    # A walk takes all eight, so lighting up the ones it would take would
    # light up the whole ring. It lights up none.
    private def answers(command : Pending) : Array(Direction)
      case command
      in .open?  then @game.doors(Terrain::ClosedDoor)
      in .close? then @game.closeable
      in .run?   then [] of Direction
      end
    end

    # Closes the door *direction*, or offers to spike it when it is shut.
    #
    # A door with a spike in it already is said so and left alone. Nothing
    # is spiked without a yes.
    private def close_toward(direction : Direction) : Nil
      spot = direction.from @game.player.x, @game.player.y
      spike = @game.spike_carried
      unless spike && @game.floor.tile?(spot[0], spot[1]).try(&.terrain.closed_door?)
        @game.perform Action::Close.new(direction)
        return refresh
      end

      if @game.floor.spiked? spot[0], spot[1]
        return say "The door already has a spike in it."
      end

      ask_to_spike spike, spot
    end

    # Asks before *spike* goes into the shut door on *spot*. A no changes
    # nothing.
    private def ask_to_spike(spike : Item, spot : {Int32, Int32}) : Nil
      ask("Spike the door?", "yn", default: 'n') do |key|
        next unless key == 'y'

        @game.perform Action::Apply.new(item: spike.id, at: spot)
        refresh
      end
    end

    # Walks *direction*. `G` and then a direction key does this.
    #
    # A walk is not an action of its own. It is a series of steps.
    # `Game#stride` takes each step through the rule `Action::Move` reaches.
    # The person commits to the series. Each step of it is an action of its
    # own.
    private def dash(direction : Direction) : Nil
      start_walking @game.running(direction)
    end

    # Starts *walk* and takes its first step.
    #
    # The keyboard goes to `#interrupt` while the walk goes on. Every binding
    # the application has is out of reach until the walk stops, so a key
    # pressed part way through stops it rather than doing what it usually
    # does.
    #
    # *errand* is done when the walk ends on the square it names.
    private def start_walking(walk : Game::Walk, errand : ContextErrand? = nil) : Nil
      stop_walking
      stop_trailing
      @walk = walk
      @errand = errand
      @interrupt.grab @app
      @doing = errand ? going_to(errand) : walking_to(walk)

      # The pane piles the walk's messages up and holds once it is over. A page
      # held part way through would take the keyboard from the walk, and two
      # things pushing focus scopes at once cannot both put theirs away.
      @pager.deferred = true

      stride
    end

    # Takes one step, draws it, and arms the next.
    #
    # An application with no clock cannot arm one, so the whole walk happens
    # inside this call instead. A spec then reads where the character ended up
    # without having to drive a timer.
    private def stride : Nil
      loop do
        walk = @walk
        return unless walk

        wrote = @game.log.written
        interval = frame_interval
        started = @clock.call if FrameRate.on? && interval.positive?
        going = @game.stride walk
        @map.follow @game.player.x, @game.player.y
        follow_trail if walk.exploring?
        held = walk.exploring? && note_doing(walk, @game.log.written != wrote)

        # The walk is put away before the screen is drawn, so the pane is free
        # to hold on the lines the last step wrote.
        unless going
          errand = @errand
          stop_walking
          finish_errand walk, errand if errand
          arm_trail_fade
        end
        refresh
        return unless going

        app = @app
        if app
          return if @walk_timer.after(app, pause(held, interval, started)) { stride }
        end
      end
    end

    # How long the character rests on the square a walk just reached.
    # *held* says whether an explore step in place waits `HOLD`.
    #
    # Every other step waits what is left of *interval* since *started*,
    # the moment the step began. It waits nothing when *started* is `nil`,
    # because the frame rate is off or is zero. It still waits on a timer,
    # so a key can stop the walk between any two steps. Motion being off
    # changes none of this.
    private def pause(held : Bool, interval : Time::Span,
                      started : Time::Instant?) : Time::Span
      return HOLD if held
      return Time::Span.zero unless started

      FrameRate.wait interval, started, @clock.call
    end

    # Sets `#doing` from the explore step *walk* just took. Answers whether
    # the walk waits `HOLD` before its next step.
    #
    # A step that walked says where the explore is heading. When there is
    # nothing new to say, such as on the step that took the pile it was
    # heading for, the rule stays as it was. A step taken in
    # place that wrote to the log, such as a drink from the skin, leaves the
    # rule as it was, since the log says what it did. One that wrote nothing
    # says what it did and holds, so a person can read it. A line said again
    # only puts a count on the last line, and counts as nothing written, as
    # `MessageLog#written` counts it. Only the first such step of a run of
    # the same step holds.
    private def note_doing(walk : Game::Walk, logged : Bool) : Bool
      taken = walk.taken
      @held = nil unless taken == @held
      if taken && taken.stayed?
        return false if logged

        said = Play.doing_in_place taken
        return false unless said

        @doing = said
        return false if @held

        @held = taken
        return true
      end

      @doing = heading_for || @doing
      false
    end

    # What the rule under the map says an explore step taken in place by
    # *step* is doing. `nil` for a step that is not taken in place.
    def self.doing_in_place(step : Step) : String?
      case step
      when .drew?    then "Filling your waterskin"
      when .drank?   then "Drinking from your waterskin"
      when .ate?     then "Eating"
      when .dropped? then "Dropping rotten food"
      when .opened?  then "Opening a door"
      when .struck?  then "Fighting"
      end
    end

    # What the rule under the map says about where the last explore step
    # was heading, or `nil` when it was heading nowhere.
    #
    # It reads `Game#explore_reason` and plans nothing.
    private def heading_for : String?
      reason = @game.explore_reason
      route = @game.explore_plan
      return unless reason && route && route.size >= 2

      names = @game.explore_items(route.last, reason).map do |remembered|
        @game.called remembered.item, remembered.regard
      end
      Play.heading_for reason, names
    end

    # What the rule under the map says about an explore heading somewhere
    # for *reason*. *names* are the items there that it is heading for, as
    # the character names them, the one the map draws first. One item is
    # named, and "and more" stands for the rest.
    #
    # `nil` for a pile or an unread item with no names. The character no
    # longer remembers anything there to head for.
    def self.heading_for(reason : Explore::Reason, names : Array(String) = [] of String) : String?
      named = names.first?
      named = "#{named} and more" if named && names.size > 1
      case reason
      in .pile?     then "Picking up #{named}" if named
      in .well?     then "Walking to fountain"
      in .room?     then "Searching this room"
      in .passage?  then "Following the passage"
      in .frontier? then "Exploring unknown areas"
      in .unread?   then "Going to look at #{named}" if named
      end
    end

    # What the rule under the map says during a travel *walk*. `nil` for
    # every other walk, and for a visit.
    private def walking_to(walk : Game::Walk) : String?
      goal = walk.goal
      return if goal.nil? || walk.visiting?

      Play.walking_to @game.knowledge[goal].try(&.terrain)
    end

    # What the rule under the map says during the walk that carries
    # *errand*.
    private def going_to(errand : ContextErrand) : String
      verb = errand.verb
      if verb.descend? || verb.ascend?
        return Play.walking_to @game.knowledge[errand.target].try(&.terrain)
      end

      names = [] of String
      if verb.pick_up?
        memory = @game.knowledge[errand.target]
        if memory
          first = memory.shown
          ahead, rest = memory.items.partition(&.item.same?(first))
          names = (ahead + rest).map { |remembered| @game.called remembered.item, remembered.regard }
        end
      end
      Play.going_to verb, names
    end

    # What the rule under the map says during the walk to do *verb*. *names*
    # are the items a pick up walks to, the one the map draws first. One is
    # named, and "and more" stands for the rest.
    def self.going_to(verb : ContextVerb, names : Array(String) = [] of String) : String
      named = names.first? || "items"
      named = "#{named} and more" if names.size > 1
      case verb
      in .open?            then "Going to open door"
      in .close?           then "Going to close door"
      in .spike?           then "Going to spike door"
      in .drink?           then "Going to drink from fountain"
      in .fill?            then "Going to fill waterskin"
      in .pick_up?         then "Going to pick up #{named}"
      in .descend?         then walking_to Terrain::StairsDown
      in .ascend?          then walking_to Terrain::StairsUp
      in .walk?, .examine? then walking_to nil
      end
    end

    # What the rule under the map says during a travel to a square the
    # character remembers as *terrain*.
    def self.walking_to(terrain : Terrain?) : String
      case terrain
      when Terrain::StairsDown then "Walking to stairs down"
      when Terrain::StairsUp   then "Walking to stairs up"
      else                          "Walking to chosen location"
      end
    end

    # Ends the walk being drawn and gives the keyboard back.
    #
    # It says nothing. A person who pressed a key to stop a walk knows they
    # stopped it, and the line that would say so is a line that pushes what
    # the walk found off the pane.
    private def stop_walking : Nil
      @walk_timer.cancel
      @errand = nil
      @doing = nil
      @held = nil

      return unless @walk

      @walk = nil
      @interrupt.let_go
      @pager.deferred = false
    end

    # Stops the walk and draws where it got to. A key pressed during one does
    # this, and so does a click.
    private def interrupted : Nil
      stop_walking
      stop_resting
      arm_trail_fade
      refresh
    end

    # Whether a walk is being drawn a step at a time.
    def walking? : Bool
      !@walk.nil?
    end

    # Records whether the terminal is reporting the mouse.
    #
    # Nothing writes it on the screen now. The status row it was on is gone,
    # and `M` says what it did in the log. A mouse turned off takes the hover
    # box down.
    def mousing=(wanted : Bool) : Nil
      @mousing = wanted
      drop_hover unless wanted
    end

    # :ditto:
    getter? mousing : Bool = false

    # Moves the flames on one tick.
    #
    # This changes nothing the game decides. No square comes into sight or
    # goes out of it, nothing is remembered, and no turn is taken. The next
    # frame draws the same map a shade differently.
    def waver : Nil
      @flicker.tick += 1
    end

    # The id of what is under *letter*. `nil` when nothing is under it.
    #
    # A key press names a letter. An action names an id. `Action` holds an id
    # because a letter moves between items, and a replay has to name the same
    # item on the second run that it named on the first. This method is where
    # the one becomes the other.
    private def id_under(letter : Char) : Int32?
      @game.carried(letter).try &.id
    end

    # Reads the scroll under *letter*, working on the item *choice*.
    private def read_now(letter : Char, choice : Int32? = nil) : Nil
      id = id_under letter
      return unless id

      @game.perform Action::Read.new(id, choice)
    end

    # ------------------------------------------------------ the panel keys

    # The scrolls the map, the info panel and the log answer alike. Each one
    # acts on the panel the focus ring names.

    # Scrolls the focused panel *rows* rows, up when negative.
    # `Shift+Up` and `Shift+Down` do this.
    def scroll_rows(rows : Int32) : Nil
      case @ring.current
      in .map?  then scroll_map 0, rows
      in .info? then scroll_info rows
      in .log?  then scroll_log rows
      end
    end

    # Scrolls the map *columns* columns, left when negative.
    # `Shift+Left` and `Shift+Right` do this. The other panels do not
    # scroll sideways.
    def scroll_columns(columns : Int32) : Nil
      scroll_map columns, 0 if @ring.map?
    end

    # Scrolls the focused panel *pages* pages, up when negative.
    # `PageUp` and `PageDown` do this.
    def scroll_pages(pages : Int32) : Nil
      case @ring.current
      in .map?  then scroll_map 0, pages * @map.grid.page
      in .info? then scroll_info pages * @screen.info.page
      in .log?  then scroll_log pages * @pager.page
      end
    end

    # Scrolls the focused panel to its top, or to its bottom with *bottom*.
    # `Home` and `End` do this. The map scrolls to the top or bottom of the
    # floor and keeps its column.
    def scroll_to_edge(bottom : Bool) : Nil
      row = bottom ? Int32::MAX : 0

      case @ring.current
      in .map?  then scroll_map_to @map.camera[0], row
      in .info? then scroll_info_to row
      in .log?  then bottom ? scroll_log_to_end : scroll_log_to(row)
      end
    end

    # Answers `Enter` for the focused panel.
    #
    # A shot or a square waiting for `Enter` comes first, whichever panel
    # has the focus, so a click on another panel cannot strand it. With
    # nothing waiting, the map brings the character into view, the info
    # panel does what a click on its selection does, and the log scrolls to
    # its newest line.
    def enter : Nil
      return loose if @aiming

      case @ring.current
      in .map?  then recenter
      in .info? then press_selection
      in .log?  then scroll_log_to_end
      end
    end

    # Answers `Up`. The info panel moves its selection up. The other panels
    # do nothing with it.
    def up : Nil
      select_by { @info_panel.up } if @ring.current.info?
    end

    # Answers `Down`, the same way as `#up`.
    def down : Nil
      select_by { @info_panel.down } if @ring.current.info?
    end

    # Answers `Left`. The info panel closes the selected section or goes back
    # to its header. In the replay viewer the other panels step back an
    # action.
    def left : Nil
      return select_by { @info_panel.left } if @ring.current.info?

      view_back if @viewer
    end

    # Answers `Right`. The info panel opens the selected section or goes into
    # its rows. In the replay viewer the other panels step on an action.
    def right : Nil
      return select_by { @info_panel.right } if @ring.current.info?

      view_forward if @viewer
    end

    # Scrolls the camera by *dx* and *dy* cells.
    private def scroll_map(dx : Int32, dy : Int32) : Nil
      now = map_glide.heading
      scroll_map_to now[0] + dx, now[1] + dy
    end

    # Scrolls the camera to *x*, *y*, stopping at the edges of the floor.
    #
    # The camera stops following the character, the way a drag stops it.
    # The next turn puts it back and follows the character from there.
    private def scroll_map_to(x : Int32, y : Int32) : Nil
      goal = map_glide.clamp x, y
      return if goal == map_glide.heading

      leave_home @map.camera
      map_glide.to goal[0], goal[1], @app, Motion.on?
    end

    # Centers the camera on the character when they are off screen.
    #
    # The camera follows them from there, so what a drag or a scroll key
    # left behind is let go.
    private def recenter : Nil
      player = @game.player
      return if @map.screen_of player.x, player.y

      @home = nil
      @drag = nil
      goal = @map.center_for player.x, player.y
      map_glide.to goal[0], goal[1], @app, Motion.on?
    end

    # The scroll that moves the camera.
    private def map_glide : Widgets::EasedScroll
      @map_glide ||= Widgets::EasedScroll.new(
        -> { @map.camera },
        ->(x : Int32, y : Int32) { @map.camera = {x, y}; nil },
        -> { @map.grid.max_scroll })
    end

    @map_glide : Widgets::EasedScroll? = nil

    # ------------------------------------------------------ the info panel

    # The sections of the info panel, and which of them are open.
    getter info_panel : InfoPanel

    # Gives the run *store*. The info panel keeps its sections' state in the
    # same state directory.
    def store=(store : Save::Store?) : Save::Store?
      @store = store
      @info_panel.path = store.try { |held| held.root / InfoPanel::FILE }
      store
    end

    # Puts the pointer hooks on the rows of the info panel.
    #
    # A row says what it is about when the pointer crosses it. `#pointed`
    # decides what to do with that once the event has been through the tree.
    # A section header says nothing, so the box comes down over it. A pack
    # row pressed puts up what can be done with what is on it.
    #
    # `NearbyPane` builds its rows afresh every turn, so the hook goes on the
    # pane rather than on the rows, and the pane hands over whichever row the
    # pointer found.
    private def watch_the_sidebar : Nil
      @nearby.on_point = ->(row : Line, lines : Array(String)?) { detail row, lines }
      @nearby.on_press = ->(spot : {Int32, Int32}) { pressed_seen spot }

      Slot.listed.each do |slot|
        row = @character.slot_row slot
        row.on_point = -> { detail row, Detail.about(@game, slot); nil }
      end

      @character.pack.each_with_index do |row, index|
        row.on_point = -> { detail row, carried_detail(index); nil }
        row.on_press = -> { pressed_carried index; nil }
      end

      @info_panel.sections.each do |section|
        section.on_point = -> { detail nil, nil; nil }
      end
      @info_panel.on_toggle = ->(_section : Widgets::Section) { refresh; nil }

      before = @ring.on_change
      @ring.on_change = ->(was : FocusRing::Panel, now : FocusRing::Panel) do
        before.try &.call(was, now)
        refocused was, now
        nil
      end
    end

    # Whether the pointer was over the info panel at its last report.
    #
    # The pointer and the selection both put the box up. The pointer has
    # it while it is over the panel. The selection takes it back when the
    # pointer leaves the panel or a selection key is pressed.
    @over_info = false

    # Shows the selection when the info panel gains the focus, and hides it
    # when the panel loses the focus.
    private def refocused(was : FocusRing::Panel, now : FocusRing::Panel) : Nil
      return show_selection if now.info?
      return unless was.info?

      @info_panel.show false
      return if @over_info

      @tooltip.hide
      @nearby.unmark
      spotlight nil
    end

    # Runs *move* on the selection, then draws the selection, hovers it and
    # scrolls it into view. A selection key takes the box back from the
    # pointer.
    private def select_by(& : -> _) : Nil
      @over_info = false
      yield
      @app.try &.tree.layout_if_needed
      show_selection
      reveal_selection
    end

    # Draws the selection, and hovers it the way the pointer hovers a row.
    #
    # The box and the map highlight follow the selected row while the info
    # panel has the focus and the pointer is not over it. A menu or another
    # modal box keeps the box it put up.
    private def show_selection : Nil
      focused = @ring.current.info?
      @info_panel.show focused
      return if !focused || @over_info
      return if @menu.showing? || modal?

      found = selected_detail
      @nearby.keep found ? found[0] : nil
      spotlight @nearby.spot
      app = @app

      if found && app
        @tooltip.show app, found[0], found[1]
      else
        @tooltip.hide
      end
    end

    # What the pointer hovering *found* answers, or what the selection
    # answers once the pointer is off the info panel at *x*, *y*. `#pointed`
    # calls this.
    private def hovered(found : {Widgets::Widget, Array(String)}?,
                        x : Int32, y : Int32) : {Widgets::Widget, Array(String)}?
      @over_info = @ring.under(x, y).try(&.info?) || false
      return found if found || @over_info || !@ring.current.info?

      selected_detail
    end

    # What the selected row is about, as its pointer hook reports it. `nil`
    # for a header or a row about nothing.
    #
    # The hook is the one the pointer runs, so a Seen row is marked and its
    # square found the same way.
    private def selected_detail : {Widgets::Widget, Array(String)}?
      row = @info_panel.selected_row
      return unless row.is_a? Line

      held = @detailed
      @detailed = nil
      row.on_point.try &.call
      found = @detailed
      @detailed = held
      found
    end

    # Does what a click on the selection does. A header opens or closes its
    # section. A row runs its press hook, so a pack row puts up its menu and
    # a Seen row walks to its square.
    private def press_selection : Nil
      row = @info_panel.selected_row
      return select_by { @info_panel.section.toggle } unless row

      line = row.as? Line
      line.try &.on_press.try &.call
    end

    # Scrolls the info panel as little as it takes to show the selection.
    #
    # `Scrollable#scroll_to` works out the offset. The offset goes back
    # where it was, and the panel scrolls there through `#info_glide`.
    private def reveal_selection : Nil
      info = @screen.info
      now = info.scroll_y
      info.scroll_y = info_glide.heading[1]
      info.scroll_to @info_panel.selected
      wanted = info.scroll_y
      info.scroll_y = now

      scroll_info_to wanted
    end

    # What the pack row at *index* is about, or `nil` for an empty row.
    private def carried_detail(index : Int32) : Array(String)?
      found = @game.player.inventory.entries[index]?
      return unless found

      Detail.about @game, found[1]
    end

    # Answers a click on the pack row at *index* with the menu of what can be
    # done with what is on it.
    #
    # A recorded run takes no actions but its own, so a click there does
    # nothing. A click during a walk or a rest stops it, as a click on the map
    # does.
    private def pressed_carried(index : Int32) : Nil
      return interrupted if walking? || resting?
      return if @viewer || @game.over? || modal? || @aiming

      found = @game.player.inventory.entries[index]?
      return unless found

      @tooltip.hide
      if modern_controls?
        show_item_actions found[1].id
      else
        act_on found[0]
      end
    end

    # Answers a click on the Seen row about *spot*, the way a click on
    # *spot* itself is answered.
    #
    # The box beside the row comes down. The refresh that follows builds the
    # rows again, and the box would hang beside a row that is gone.
    private def pressed_seen(spot : {Int32, Int32}) : Nil
      @tooltip.hide
      walk_toward spot
    end

    # Records what the pointer is over. `nil` for a row about nothing.
    private def detail(row : Widgets::Widget?, lines : Array(String)?) : Nil
      @detailed = row && lines ? {row, lines} : nil
    end

    # Opens the pack section unless it is open already.
    def open_pack : Nil
      @info_panel.open @character.packed
    end

    # Pins the vitals and stacks the sections in the info panel, and hooks
    # their rows.
    private def build_info : Nil
      @screen.show_info @character.vitals, @info_panel.sections
      watch_the_sidebar
    end

    # Draws the info panel from the run as it stands, with *seen* the
    # squares in sight.
    #
    # Every section draws all its rows, and the panel scrolls.
    private def refresh_info(seen : Vision) : Nil
      @character.show @game
      @nearby.show @game, seen
      spotlight @nearby.spot
      hold_info_scroll
      show_selection
    end

    # Pulls the info panel's scroll back inside its content.
    #
    # A section that closed or a list that shrank leaves less to show, and
    # the scroll does not follow the content by itself. The tree is laid out
    # first so the content is measured as it now stands.
    private def hold_info_scroll : Nil
      info = @screen.info
      return if info.scroll_y.zero?

      @app.try &.tree.layout_if_needed
      info.scroll_y = info.scroll_y.clamp 0, info.max_scroll[1]
    end

    # Scrolls the info panel *rows* rows, up when negative.
    private def scroll_info(rows : Int32) : Nil
      info_glide.by 0, rows, @app, Motion.on?
    end

    # Scrolls the info panel to row *row* of its content.
    private def scroll_info_to(row : Int32) : Nil
      info_glide.to 0, row, @app, Motion.on?
    end

    # The scroll that moves the info panel.
    private def info_glide : Widgets::EasedScroll
      @info_glide ||= Widgets::EasedScroll.over @screen.info
    end

    @info_glide : Widgets::EasedScroll? = nil

    # ------------------------------------------------------------ the log

    # Puts every message of the run up, or takes the box down.
    # `Ctrl+P` does this.
    #
    # The box is filled from the log each time it opens, so what it shows is
    # what has been said up to now.
    def toggle_history : Nil
      @history.toggle application, @game.log.lines
    end

    # Writes the transport on the banner.
    private def restate_transport : Nil
      line = @screen.banner
      found = @viewer
      return unless line && found

      line.text = Play.transport found, @playing_back, @view_speed
    end

    # What the banner says.
    def self.transport(viewer : Replay::Viewer, playing : Bool,
                       speed : Int32) : String
      state = viewer.done? ? "end" : playing ? "playing" : "paused"

      String.build do |text|
        text << "turn " << viewer.turn
        text << "   action " << viewer.at << " of " << viewer.size
        text << "   " << state
        text << "   speed " << speed
        text << "   " << TRANSPORT_KEYS
      end
    end

    # What the banner lists after the numbers.
    TRANSPORT_KEYS = "Space play   h l step   g turn   1-5 speed   S save   Q leave"

    # How many lines the log had written when the pager last saw it.
    #
    # The pager is told how many lines arrived rather than left to match the
    # new log against the old. A capped log that gains more lines in one
    # action than it keeps shares nothing with what was shown, and matching
    # would take the whole flood as already read.
    @shown_written : Int32 = 0

    # Shows the first *count* lines of the log on the pager, which were all
    # written by the time the log had written *written* lines.
    private def show_log(count : Int32, written : Int32) : Nil
      lines = @game.log.lines
      log_panel.show lines.first(count.clamp(0, lines.size)), written - @shown_written
      @shown_written = written
    end

    # Adds *line* to the log.
    #
    # It goes to the log rather than through `Game#say`. Every line from here
    # is about the interface. A prompt, a refusal from a menu and a note that
    # a save failed did not happen in the dungeon, and `Game#events` holds
    # what happened in the dungeon.
    private def say(line : String) : Nil
      @game.log.add line
      refresh
    end

    # The log pane: the pager, its scrollbar, and how tall it is.
    private def log_panel : LogPanel
      @log_panel ||= LogPanel.new @screen
    end

    @log_panel : LogPanel? = nil

    # Builds the pager the log is read in and puts it in the log pane.
    private def build_log : Widgets::Pager
      panel = log_panel
      pager = panel.pager
      pager.fresh_style = Palette.message_new
      pager.accents = ->BlessingWords.accents(String)
      pager.badge_style = Palette.newer_badge
      @screen.show_log panel.root
      pager
    end

    # Hooks the pager once `@pager` is set.
    private def watch_the_log : Nil
      @pager.on_badge = -> { scroll_log_to_end }
      @pager.on_park = -> { start_log_hold }
      @pager.on_move = -> { restate_rule }
      log_panel.on_resize = -> { keep_in_view }

      before = @ring.on_change
      @ring.on_change = ->(was : FocusRing::Panel, now : FocusRing::Panel) do
        before.try &.call(was, now)
        log_panel.focused = now.log?
        nil
      end
    end

    # Keeps the character in view after the log pane changed height and the
    # map with it.
    #
    # The map learns its new size when the tree is laid out, so the tree is
    # laid out first. A camera somebody moved by hand stays where it is.
    private def keep_in_view : Nil
      app = @app
      return unless app

      app.tree.layout_if_needed
      return if @home || @map.panning? || @map.drifting? || @examiner.cursoring?

      @map.follow @game.player.x, @game.player.y
    end

    # Shows the log as the run has it, and marks the lines of the last
    # command.
    private def refresh_log : Nil
      show_log @game.log.lines.size, @game.log.written
      @pager.fresh = fresh_lines @game.log.written
    end

    # How much the log has written, what turn it is, and its newest line.
    # A command that changed any of these has done something.
    private alias LogState = {Int32, Int32, String?}

    # The log as it stood when the person last pressed a key with nothing
    # under way. `nil` once a command has started from it.
    @command_mark : LogState? = nil

    # The count of lines written when the last command began.
    @command_start : Int32 = 0

    # The run `#command_start` counts in. A run loaded or replaced counts
    # its log from a new start.
    @command_game : Game? = nil

    # Whether a command has started in this run since it was loaded.
    @commanded : Bool = false

    # How many of the newest lines to draw bright when the log has taken
    # *written* lines.
    #
    # That is every line the last command wrote, however many turns it
    # took. A command that spent no turn has its own lines too, so a
    # refusal is drawn bright alone and the next command's lines replace
    # it. A recorded run holds actions and not the keys that asked for
    # them, so it marks the last turn's lines that `MessageLog#current`
    # counts. So does a run before its first command.
    private def fresh_lines(written : Int32) : Int32
      behind = @game.log.written - written
      turn = Math.max @game.log.current - behind, 0
      return turn if @viewer
      return Math.max(turn, written - @command_start) unless @commanded

      Math.max written - @command_start, 0
    end

    # The log as it stands.
    private def log_state : LogState
      {@game.log.written, @game.turn, @game.log.last?}
    end

    # Whether the game is waiting for a new command.
    #
    # A walk, a rest or a flight is a command still going. A question, a
    # menu, a command waiting for a direction and the aiming cursor all
    # belong to the command that put them up.
    private def between_commands? : Bool
      @walk.nil? && @rest.nil? && @flying.nil? && @frames.empty? &&
        @pending.nil? && @aiming.nil? && !modal?
    end

    # Starts counting from the log of a run that was loaded or replaced.
    private def follow_log : Nil
      return if @command_game.same? @game

      @command_game = @game
      @command_start = @game.log.written
      @command_mark = nil
      @commanded = false
    end

    # Notes where the log stands when a key, a click or a paste arrives with
    # no command under way. `#delivered` calls this.
    private def mark_command(event : TermBuf::Event) : Nil
      follow_log
      return unless between_commands?
      return unless event.is_a?(TermBuf::Events::Key) || event.is_a?(TermBuf::Events::Mouse) ||
                    event.is_a?(TermBuf::Events::Paste)

      @command_mark = log_state
    end

    # Starts the last command's lines at the mark once the log has moved
    # past it. A key that changed nothing leaves the lines of the command
    # before it bright.
    #
    # A line said again adds no line. It puts a count on the newest line,
    # and that line then belongs to the new command.
    private def start_command : Nil
      follow_log
      mark = @command_mark
      now = log_state
      return unless mark && mark != now

      repeated = mark[0] == now[0] && mark[2] != now[2]
      @command_start = repeated ? mark[0] - 1 : mark[0]
      @command_mark = nil
      @commanded = true
    end

    # ------------------------------------------------------ the log hold

    # What the rule under the map says while the log holds lines to read.
    LOG_HOLD_STATUS = "Press space to view log"

    # How long each change of the badge's style lasts when it flashes.
    FLASH_SPAN = 120.milliseconds

    # The styles a flash of the badge steps through: swapped, resting,
    # swapped, resting.
    FLASH_STEPS = 4

    # The keys that work while the log holds lines to read, whatever the
    # controls. They scroll and page the log, move the focus, and put up the
    # help, the message history and the debug console. `M` turns the mouse
    # on and off.
    LOG_HOLD_KEYS = {
      "Space", "PageUp", "PageDown", "Shift+Up", "Shift+Down", "Home", "End",
      "Tab", "Shift+Tab", "Escape", "F1", "?", "M",
      HistoryPane::TOGGLE, ConsolePane::TOGGLE,
    }

    # The keys that also work with the classic controls. `Q` asks whether to
    # leave and `O` opens the options. The modern controls walk on `Q`.
    LOG_HOLD_CLASSIC_KEYS = {"Q", "O"}

    # Whether the last command wrote more lines than the log pane shows, and
    # the person has not yet seen the last of them.
    @log_hold : Bool = false

    # Whether the badge stays in its flash style until the hold ends. With
    # motion off, a held key does this in place of a flash.
    @badge_emphasized : Bool = false

    # The steps of the flash not yet drawn.
    @flash_left : Int32 = 0

    @flash_timer : Widgets::RecurringTimer = Widgets::RecurringTimer.new

    # Whether the log holds lines to read and holds commands back until they
    # are read.
    #
    # The hold waits while anything else has the keyboard: a question, a
    # menu, a command waiting for a direction, the aiming cursor, or a box
    # such as the help screen. A run that is over and a recorded run never
    # hold.
    def log_held? : Bool
      return false unless log_unread?
      return false if @viewer || @game.over?
      return false if @pending || @aiming || modal?

      app = @app
      return false unless app

      app.focus.scopes.count { |scope| !scope.root.same?(@interrupt) && !scope.root.same?(@hurry) } == 1
    end

    # Whether lines a command wrote are still below the log's window. The
    # hold ends once the window reaches the last of them.
    private def log_unread? : Bool
      return false unless @log_hold
      return true if @pager.newer > 0

      end_log_hold
      false
    end

    # Starts the hold when a batch of lines parks the log's window. The
    # pager parks only a window that was at the end, so a log the person
    # scrolled back by hand never starts one. A recorded run never holds.
    # A new run's opening lines hold when they are taller than the pane. A
    # loaded run's log does not, since it arrives as lines already read.
    private def start_log_hold : Nil
      return if @viewer || @app.nil?

      @log_hold = true
      restate_rule
    end

    # Ends the hold, and puts the badge back in its resting style.
    private def end_log_hold : Nil
      @log_hold = false
      @badge_emphasized = false
      @flash_timer.cancel
      @flash_left = 0
      @pager.badge_style = Palette.newer_badge
    end

    # Sets the rule under the map. The hold's status replaces any other.
    private def restate_rule : Nil
      @screen.rule.aside = log_held? ? LOG_HOLD_STATUS : @doing
    end

    # Whether *event* is held back by the hold.
    #
    # A key is held unless it is one of `LOG_HOLD_KEYS`, `Enter` with the
    # log focused, or, with the modern controls and the log focused, a
    # movement key that scrolls the log. A paste is held. A button pressed
    # on the mouse is held unless it is the wheel or lands in the log pane.
    # The pointer moving and a button coming up go through, since neither
    # starts a command. A resize, a timer and anything else go through.
    private def holds?(event : TermBuf::Event) : Bool
      case event
      when TermBuf::Events::Key
        log_held? && !log_hold_key?(Widgets::Keymap::Alias.normalise(event.key))
      when TermBuf::Events::Paste
        log_held?
      when TermBuf::Events::Mouse
        return false if !event.action.press? || event.button.wheel?

        log_held? && !@ring.under(event.x, event.y).try(&.log?)
      else
        false
      end
    end

    # Whether *key* works during the hold.
    private def log_hold_key?(key : TermBuf::Key) : Bool
      return true if LOG_HOLD_KEYS.any? { |name| TermBuf::Key.parse_one(name) == key }
      return true if !modern_controls? && LOG_HOLD_CLASSIC_KEYS.any? { |name| TermBuf::Key.parse_one(name) == key }
      return false unless @ring.current.log?
      return true if key == TermBuf::Key.parse_one("Enter")
      return false unless modern_controls?

      Controls.moves(control_scheme).any? do |name, direction|
        (direction.north? || direction.south?) && TermBuf::Key.parse_one(name) == key
      end
    end

    # Flashes the badge, so a person sees why the key did nothing.
    #
    # With motion on, the badge swaps its colors and back twice. With motion
    # off, or no clock, it takes the swapped colors and keeps them until the
    # hold ends.
    private def flash_badge : Nil
      app = @app
      unless Motion.on? && app
        @badge_emphasized = true
        @pager.badge_style = Palette.newer_badge_flash
        return
      end

      @flash_left = FLASH_STEPS
      flash_step
    end

    # Draws the next style of the flash and arms the one after it.
    private def flash_step : Nil
      if @flash_left <= 0 || !@log_hold
        @pager.badge_style = resting_badge
        return
      end

      @flash_left -= 1
      @pager.badge_style = @flash_left.odd? ? Palette.newer_badge_flash : resting_badge
      return if @flash_timer.after(@app, FLASH_SPAN) { flash_step }

      @badge_emphasized = true
      @pager.badge_style = Palette.newer_badge_flash
    end

    # The badge's style between flashes.
    private def resting_badge : TermBuf::Style
      @badge_emphasized ? Palette.newer_badge_flash : Palette.newer_badge
    end

    # Sizes the log to a screen *columns* wide, on the screen `#fit` was
    # last given.
    private def fit_log(columns : Int32) : Nil
      log_panel.fit Screen.log_width(columns), @rows
    end

    # Scrolls the log *rows* lines, up when negative. A page the log is
    # holding is not scrolled.
    private def scroll_log(rows : Int32) : Nil
      log_panel.finish
      log_glide.by 0, rows, @app, Motion.on?
    end

    # Scrolls the log to line *row* of what it has said.
    private def scroll_log_to(row : Int32) : Nil
      log_panel.finish
      log_glide.to 0, row, @app, Motion.on?
    end

    # Scrolls the log to its newest line.
    #
    # A long way back, the scroll inserts a sample of the lines between.
    def scroll_log_to_end : Nil
      log_glide.cancel
      log_panel.to_end
    end

    # Pages the log down, whichever panel has the focus. `Space` does this.
    # At the newest line it does nothing, and it never takes a turn.
    def page_log : Nil
      return if @pager.back == 0

      scroll_log @pager.page
    end

    # The scroll that moves the log.
    private def log_glide : Widgets::EasedScroll
      @log_glide ||= Widgets::EasedScroll.over @pager
    end

    @log_glide : Widgets::EasedScroll? = nil
  end
end
