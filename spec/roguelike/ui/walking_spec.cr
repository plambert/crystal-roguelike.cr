require "../../spec_helper"

Spectator.describe "a run drawn a step at a time" do
  alias Game = Roguelike::Game

  # A hall the character can walk the length of, with no junction in it.
  HALL = [
    "###############",
    "#<............#",
    "###############",
  ]

  # A run on `HALL` with a clock a spec fires by hand.
  def walking(columns : Int32 = 60, rows : Int32 = 20) : Playing::Run
    floor = Playing.daylight Roguelike::Floor.parse("hall", HALL)
    run = Playing.open Game.new(
      Roguelike::World.new(Playing::SEED, {"hall" => floor}),
      Roguelike::Player.new("hall", *Game.entrance(floor),
        hit_points: hp(40))), columns, rows, clock: true
    run.clear_monsters
    run
  end

  # Where *spot* of the floor is drawn.
  def on_screen(run : Playing::Run, spot : {Int32, Int32}) : {Int32, Int32}
    found = run.map.screen_of spot[0], spot[1]
    raise "#{spot} is not on the screen" unless found

    found
  end

  describe "G" do
    it "takes one step and then waits" do
      run = walking

      run.press "G", "l"

      expect(run.at).to eq({2, 1})
      expect(run.play.walking?).to be_true
    end

    it "takes one more step for each tick of the clock" do
      run = walking

      run.press "G", "l"
      run.tick
      run.tick

      expect(run.at).to eq({4, 1})
    end

    it "takes one turn a step" do
      run = walking
      before = run.turn

      run.press "G", "l"
      run.tick

      expect(run.turn).to eq before + 2
    end

    it "goes to the end when the clock is left to run" do
      run = walking

      run.press "G", "l"
      run.run_timers

      expect(run.at).to eq({13, 1})
      expect(run.play.walking?).to be_false
    end

    it "arms nothing more once it has stopped" do
      run = walking

      run.press "G", "l"
      run.run_timers

      expect(run.armed).to be_empty
    end

    # A walk that could not take a step at all never starts.
    it "does not start against a wall" do
      run = walking

      run.press "G", "h"

      expect(run.play.walking?).to be_false
      expect(run.said).to eq "The granite blocks your way."
    end
  end

  describe "a key pressed while a walk is going" do
    it "stops the walk" do
      run = walking

      run.press "G", "l"
      run.tick
      run.press "j"

      expect(run.play.walking?).to be_false
    end

    it "leaves the character where the walk had got to" do
      run = walking

      run.press "G", "l"
      run.tick
      here = run.at
      run.press "j"

      expect(run.at).to eq here
    end

    it "does not do what the key usually does" do
      run = walking

      run.press "G", "l"
      run.tick
      before = run.turn
      run.press "i"

      expect(run.menu.showing?).to be_false
      expect(run.turn).to eq before
    end

    it "takes no more steps once it is stopped" do
      run = walking

      run.press "G", "l"
      run.tick
      run.press "j"
      here = run.at
      run.run_timers

      expect(run.at).to eq here
    end

    it "gives the keyboard back" do
      run = walking

      run.press "G", "l"
      run.press "j"
      before = run.at
      run.press "l"

      expect(run.at).to eq({before[0] + 1, before[1]})
    end

    it "says nothing about having been stopped" do
      run = walking
      run.press "G", "l"
      said = run.said

      run.press "j"

      expect(run.said).to eq said
    end
  end

  describe "frame rate" do
    alias Play = Roguelike::Ui::Play
    alias FrameRate = Roguelike::Ui::FrameRate

    # A run on a hall longer than `HALL`, with the frame rate on and a
    # clock that moves *cost* every time it is read. The clock is read when
    # a step begins and again when it has been drawn, so each step takes
    # *cost*.
    def paced(cost : Time::Span,
              lines : Array(String) = ["#" * 40, "#<" + "." * 37 + "#", "#" * 40]) : Playing::Run
      floor = Playing.daylight Roguelike::Floor.parse("hall", lines)
      run = Playing.open Game.new(
        Roguelike::World.new(Playing::SEED, {"hall" => floor}),
        Roguelike::Player.new("hall", *Game.entrance(floor),
          hit_points: hp(40))), 60, 20, clock: true, frame_rate: true
      run.clear_monsters

      now = Time.instant
      run.play.clock = -> { now += cost }
      run
    end

    it "is off in the spec harness" do
      run = walking

      expect(FrameRate.on?).to be_false
      run.press "G", "l"

      expect(run.armed_for Time::Span.zero).not_to be_empty
    end

    it "lets a long run go with no wait at all when it is off" do
      lines = ["#" * 106, "#<" + "." * 103 + "#", "#" * 106]
      floor = Playing.daylight Roguelike::Floor.parse("long", lines)
      run = Playing.open Game.new(
        Roguelike::World.new(Playing::SEED, {"long" => floor}),
        Roguelike::Player.new("long", *Game.entrance(floor),
          hit_points: hp(40))), 60, 20, clock: true
      run.clear_monsters

      run.press "G", "l"
      waits = 0
      while run.play.walking?
        expect(run.armed_for Time::Span.zero).not_to be_empty
        waits += 1
        run.tick
      end

      expect(run.at).to eq({104, 1})
      expect(waits).to eq 103
    end

    it "waits what is left of the frame rate after a quick step" do
      run = paced 15.milliseconds

      run.press "G", "l"

      expect(run.armed_for Play::FRAME_INTERVAL - 15.milliseconds).not_to be_empty
    end

    it "waits the whole pace after a step that took no time" do
      run = paced Time::Span.zero

      run.press "G", "l"

      expect(run.armed_for Play::FRAME_INTERVAL).not_to be_empty
    end

    it "adds no wait after a step slower than the frame rate" do
      run = paced Play::FRAME_INTERVAL + 20.milliseconds

      run.press "G", "l"

      expect(run.armed_for Time::Span.zero).not_to be_empty
    end

    it "keeps the same wait on every step" do
      run = paced 15.milliseconds

      run.press "G", "l"
      5.times do
        expect(run.armed_for Play::FRAME_INTERVAL - 15.milliseconds).not_to be_empty
        run.tick
      end
    end

    it "is measured from the start of the step" do
      started = Time.instant

      expect(FrameRate.wait 60.milliseconds, started, started + 25.milliseconds)
        .to eq 35.milliseconds
      expect(FrameRate.wait 60.milliseconds, started, started + 90.milliseconds)
        .to eq Time::Span.zero
    end

    it "holds a walk to a clicked square to it as well" do
      run = paced 15.milliseconds
      spot = on_screen run, {10, 1}

      run.click spot[0], spot[1]
      run.click spot[0], spot[1]

      expect(run.armed_for Play::FRAME_INTERVAL - 15.milliseconds).not_to be_empty
    end

    it "holds an explore to it as well" do
      run = paced 15.milliseconds, ["#" * 40, "#<" + "." * 18 + "+" + "." * 18 + "#", "#" * 40]

      run.press "X"

      expect(run.play.walking?).to be_true
      expect(run.armed_for Play::FRAME_INTERVAL - 15.milliseconds).not_to be_empty
    end

    # A frame rate of zero is no limit. The clock is not read and nothing
    # waits.
    it "waits for nothing and reads no clock at zero" do
      run = paced 15.milliseconds
      reads = 0
      run.play.clock = -> { reads += 1; Time.instant }
      run.play.frame_interval = Time::Span.zero

      run.press "G", "l"
      expect(run.armed_for Time::Span.zero).not_to be_empty
      run.run_timers

      expect(run.at).to eq({38, 1})
      expect(reads).to eq 0
    end

    it "takes the same turns with the frame rate on as with it off" do
      paced_run = paced 15.milliseconds
      paced_run.press "G", "l"
      paced_run.run_timers

      quick_run = paced 15.milliseconds
      FrameRate.on = false
      quick_run.press "G", "l"
      quick_run.run_timers

      expect(paced_run.at).to eq({38, 1})
      expect(quick_run.at).to eq paced_run.at
      expect(quick_run.turn).to eq paced_run.turn
    end

    # The next step waits on a timer. A key withdraws it, so the character
    # stands where they were when the key arrived.
    it "takes no step after a key, however long the clock runs" do
      run = paced 15.milliseconds

      run.press "G", "l"
      run.tick
      here = run.at
      run.press "j"

      expect(run.armed).to be_empty
      expect(run.run_timers).to eq 0
      expect(run.at).to eq here
    end

    it "stops on a key with motion turned off" do
      run = paced 15.milliseconds
      Roguelike::Ui::Motion.on = false

      run.press "G", "l"
      expect(run.play.walking?).to be_true
      run.tick
      here = run.at
      run.press "j"

      expect(run.play.walking?).to be_false
      expect(run.at).to eq here
    end
  end

  # The pane and the walk both push a focus scope. Only one of them may have
  # one up at a time, or the one underneath can never take its own away.
  describe "messages piling up during a walk" do
    # A hall with something lying on every square the walk crosses, all of it
    # already on the character's map. Each square writes a line and none of
    # them stops the walk.
    #
    # The kinds alternate because `MessageLog#add` drops a line identical to
    # the one before it, and a hall of daggers would collapse into one line.
    def littered : Playing::Run
      run = walking
      (2..12).each do |column|
        kind = column.even? ? Roguelike::ItemKind::Dagger : Roguelike::ItemKind::Cap
        run.game.floor.drop column, 1, Roguelike::Item.new(kind)
      end
      run.play.refresh
      run
    end

    it "holds nothing while the walk is going" do
      run = littered

      run.press "G", "l"
      run.tick
      run.tick
      run.tick
      run.tick
      run.tick

      expect(run.play.walking?).to be_true
      expect(run.pager.back).to eq 0
    end

    it "parks on the first line the walk said once it is over" do
      run = littered

      run.press "G", "l"
      run.run_timers

      expect(run.play.walking?).to be_false
      expect(run.pager.back).to be > 0
    end

    it "gives the keyboard back once the walk is over and its lines are read" do
      run = littered
      run.press "G", "l"
      run.run_timers
      10.times { run.press "Space" if run.play.log_held? }

      before = run.at
      run.press "h"

      expect(run.at).to eq({before[0] - 1, before[1]})
    end
  end

  describe "a route walked by clicking" do
    it "is drawn a step at a time as well" do
      run = walking
      spot = on_screen run, {10, 1}

      run.click spot[0], spot[1]
      run.click spot[0], spot[1]

      expect(run.at).to eq({2, 1})
      expect(run.play.walking?).to be_true
    end

    it "arrives when the clock is left to run" do
      run = walking
      spot = on_screen run, {10, 1}

      run.click spot[0], spot[1]
      run.click spot[0], spot[1]
      run.run_timers

      expect(run.at).to eq({10, 1})
    end

    it "stops on a key" do
      run = walking
      spot = on_screen run, {10, 1}

      run.click spot[0], spot[1]
      run.click spot[0], spot[1]
      run.tick
      run.press "j"
      here = run.at
      run.run_timers

      expect(run.at).to eq here
      expect(here[0]).to be < 10
    end
  end

  # A run that has been played a long time has a full log. Every line it
  # writes then drops the oldest one, so the log stops growing.
  describe "a route walked in a run with a full log" do
    # A run whose log holds every line it keeps, with a dagger on one square
    # of the hall. The character remembers the dagger.
    def crowded : Playing::Run
      run = walking
      run.game.floor.drop 6, 1, Roguelike::Item.new(Roguelike::ItemKind::Dagger)
      run.play.refresh

      Roguelike::MessageLog::LIMIT.times do |count|
        run.game.log.lines << "Line #{count}."
      end

      run.play.refresh

      run
    end

    it "crosses an item the character remembers" do
      run = crowded
      spot = on_screen run, {10, 1}

      run.click spot[0], spot[1]
      run.click spot[0], spot[1]
      run.run_timers

      expect(run.at).to eq({10, 1})
    end
  end
end
