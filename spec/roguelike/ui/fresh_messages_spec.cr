require "../../spec_helper"

Spectator.describe "the messages of the current turn" do
  alias Palette = Roguelike::Ui::Palette

  # The style the buffer drew the first cell of *text* in, on whichever row
  # holds it.
  def drawn(run : Playing::Run, text : String) : TermBuf::Style
    row = run.rows.index(&.includes?(text))
    raise "#{text.inspect} is not on the screen" unless row

    found = run.buffer.hit run.rows[row].index!(text), row
    raise "nothing is drawn at #{text.inspect}" unless found

    run.buffer.styles[found.cell.style]
  end

  # Writes *line* the way an action does and draws it.
  def write(run : Playing::Run, line : String) : Nil
    run.game.log.add line
    run.play.refresh
    run.render
  end

  describe "the log" do
    it "stamps a line with the round it was written in" do
      log = Roguelike::MessageLog.new
      log.add "first"
      log.next_round
      log.add "second"

      expect(log.round_of 0).to eq 0
      expect(log.round_of 1).to eq 1
    end

    it "counts the lines of the last closed round and later ones as current" do
      log = Roguelike::MessageLog.new
      log.add "first"
      log.next_round
      log.add "second"
      log.next_round
      log.add "third"

      expect(log.current).to eq 2
    end

    it "lets a line fall back two rounds after it was written" do
      log = Roguelike::MessageLog.new
      log.add "first"
      2.times { log.next_round }

      expect(log.current).to eq 0
    end

    it "keeps the rounds through a save and a load" do
      log = Roguelike::MessageLog.new
      log.add "first"
      log.next_round
      log.add "second"
      log.next_round

      back = Roguelike::MessageLog.from_json log.to_json

      expect(back.lines).to eq ["first", "second"]
      expect(back.rounds).to eq [0, 1]
      expect(back.current).to eq 1
    end

    it "reads a log saved without rounds as older than any round" do
      back = Roguelike::MessageLog.from_json %({"lines":["old","older"]})
      back.add "new"

      expect(back.rounds).to eq [-1, -1, 0]
      expect(back.current).to eq 1
    end

    it "drops the round with the line when the log is full" do
      log = Roguelike::MessageLog.new
      (Roguelike::MessageLog::LIMIT + 5).times { |count| log.add "line #{count}" }

      expect(log.rounds.size).to eq log.lines.size
    end

    it "keeps a run's rounds through a save and a load" do
      run = Playing.open
      run.press "h"
      before = run.game.log.rounds.dup

      back = Roguelike::Game.from_json run.game.to_json

      expect(back.log.rounds).to eq before
      expect(back.log.current).to eq run.game.log.current
    end
  end

  describe "the message pane" do
    it "draws a line from this turn in the bright colour" do
      run = Playing.open
      write run, "Something just happened."

      expect(drawn run, "Something just happened.").to eq Palette.message_new
    end

    it "draws a line from an earlier turn in the ordinary colour" do
      run = Playing.open
      run.clear_monsters
      write run, "Something happened before."
      2.times { run.press "." }
      write run, "Something happens now."

      expect(drawn run, "Something happened before.").not_to eq Palette.message_new
      expect(drawn run, "Something happens now.").to eq Palette.message_new
    end

    it "brings a repeated line back into the current round" do
      log = Roguelike::MessageLog.new
      log.add "The granite blocks your way."
      2.times { log.next_round }
      log.add "The granite blocks your way."

      expect(log.size).to eq 1
      expect(log.current).to eq 1
    end

    it "keeps the bright colour distinct from the ordinary one" do
      run = Playing.open
      run.clear_monsters
      write run, "Old news."
      2.times { run.press "." }
      write run, "New news."

      old = drawn run, "Old news."
      fresh = drawn run, "New news."

      expect(fresh.foreground).not_to eq old.foreground
      expect(fresh.attributes).to eq TermBuf::Attributes::Bold
    end

    it "lets a turn's lines fall back when the next command is taken" do
      run = Playing.open
      run.clear_monsters
      20.times { run.press "h" }
      bumped = run.said

      expect(drawn run, bumped).to eq Palette.message_new

      run.press "."
      run.press "."
      run.press "."

      expect(drawn run, bumped).not_to eq Palette.message_new
    end

    it "draws every line a turn wrote in the bright colour" do
      run = Playing.open
      write run, "Alpha happened."
      write run, "Beta happened."

      expect(drawn run, "Alpha happened.").to eq Palette.message_new
      expect(drawn run, "Beta happened.").to eq Palette.message_new
    end

    it "parks on the first new line of a turn that says more than fits" do
      run = Playing.open
      6.times { |number| run.game.log.add "Something number #{number} happened." }
      run.play.refresh
      run.render

      expect(run.rows[20]).to contain "Something number 0 happened."
      expect(run.rows[23]).to contain "\u2193 2 newer"
    end
  end

  describe "the lines of a command" do
    alias Item = Roguelike::Item
    alias Kind = Roguelike::ItemKind

    HALL = [
      "############",
      "#<.........#",
      "#..........#",
      "############",
    ]

    after_each { Roguelike::Options.current = nil }

    # A food that turns *left* turns from now.
    def turning(kind : Kind, left : Int32) : Item
      Item.new kind, blessing_known: true, age: Roguelike::Food.facts(kind).keeps - left
    end

    # A hungry character in a lit hall with *bag* in the food bag, played
    # with the classic controls or the *modern* ones.
    def stocked(bag : Array(Item), modern : Bool = false) : Playing::Run
      floor = Playing.daylight Roguelike::Floor.parse("hall", HALL)
      player = Roguelike::Player.new floor.id, 1, 1
      player.sustenance.hunger = 2000
      bag.each { |item| player.food_bag.add item }
      options = Roguelike::Options.new
      options.control_scheme = Roguelike::Options::ControlScheme::Modern if modern
      Roguelike::Options.current = options
      Playing.open Roguelike::Game.new(Roguelike::World.new(Playing::SEED, {floor.id => floor}), player)
    end

    # Eats everything in the bag that is about to turn, one turn each.
    # Answers the lines that wrote.
    def eat_turning(run : Playing::Run) : Array(String)
      before = run.game.log.written
      run.press "E", "+"
      run.log.last(run.game.log.written - before)
    end

    # Whether every one of *lines* is drawn bright. The pane may be parked
    # part way through them, so they are read where it stands and again
    # from the top and the bottom of the log.
    def all_bright(run : Playing::Run, lines : Array(String)) : Bool
      bright = Set(String).new
      [0, -10_000, 20_000].each do |rows|
        run.play.pager.scroll_by 0, rows
        run.render
        lines.each do |line|
          next unless run.rows.any? &.includes?(line)
          return false unless drawn(run, line) == Palette.message_new

          bright << line
        end
      end
      bright.size == lines.uniq.size
    end

    it "draws every line of a command that took several turns bright" do
      run = stocked [turning(Kind::Berries, 10), turning(Kind::Bread, 100), turning(Kind::Apple, 50)]
      lines = eat_turning run

      expect(run.turn).to eq 3
      expect(run.game.log.current).to be < lines.size
      expect(run.pager.fresh).to eq lines.size
      expect(all_bright run, lines).to be_true
    end

    it "draws every line of a command chosen from a menu bright" do
      run = stocked [turning(Kind::Berries, 10), turning(Kind::Bread, 100)], modern: true
      before = run.game.log.written
      run.press "i", "s", "f"
      run.press "s", "s", "f"
      lines = run.log.last(run.game.log.written - before)

      expect(run.turn).to eq 2
      expect(run.game.log.current).to be < lines.size
      expect(run.pager.fresh).to eq lines.size
      expect(all_bright run, lines).to be_true
    end

    it "draws the lines of a command that took one turn as before" do
      run = stocked [turning(Kind::Berries, 10), Item.new(Kind::Ration, blessing_known: true)]
      lines = eat_turning run

      expect(run.turn).to eq 1
      expect(run.pager.fresh).to eq run.game.log.current
      expect(all_bright run, lines).to be_true
    end

    it "keeps the last command's lines bright through a key that does nothing" do
      run = stocked [turning(Kind::Berries, 10), turning(Kind::Bread, 100), turning(Kind::Apple, 50)]
      lines = eat_turning run
      written = run.game.log.written
      run.press "Space"

      expect(run.game.log.written).to eq written
      expect(run.pager.fresh).to eq lines.size
      expect(all_bright run, lines).to be_true
    end

    it "lets a command's lines fall back as before after a turn that says nothing" do
      run = stocked [turning(Kind::Berries, 10), turning(Kind::Bread, 100), turning(Kind::Apple, 50)]
      eat_turning run
      10.times { run.press "Space" if run.play.log_held? }
      written = run.game.log.written
      run.press "."

      expect(run.game.log.written).to eq written
      expect(run.pager.fresh).to eq run.game.log.current
    end

    # Whether *line* is drawn in the ordinary color wherever the pane shows
    # it.
    def dim(run : Playing::Run, line : String) : Bool
      [0, -10_000, 20_000].each do |rows|
        run.play.pager.scroll_by 0, rows
        run.render
        next unless run.rows.any? &.includes?(line)
        return false if drawn(run, line) == Palette.message_new
      end
      true
    end

    # Presses *keys* and answers the lines they wrote.
    def lines_of(run : Playing::Run, *keys : String) : Array(String)
      before = run.game.log.written
      run.press *keys
      run.log.last(run.game.log.written - before)
    end

    it "draws a refusal bright alone, without the turn before it" do
      run = stocked [turning(Kind::Berries, 10), turning(Kind::Bread, 100), turning(Kind::Apple, 50)]
      eaten = eat_turning run
      10.times { run.press "Space" if run.play.log_held? }
      turn = run.turn
      run.press "f"

      expect(run.turn).to eq turn
      expect(run.said).to eq "You have nothing readied to shoot or throw."
      expect(run.pager.fresh).to eq 1
      expect(all_bright run, [run.said]).to be_true
      expect(dim run, eaten.last).to be_true
    end

    it "draws a refusal said twice in a row bright" do
      run = stocked [] of Item
      run.press "f"
      run.press "."
      run.press "f"

      expect(run.said).to eq "You have nothing readied to shoot or throw. (x 2)"
      expect(run.pager.fresh).to eq 1
      expect(all_bright run, [run.said]).to be_true
    end

    it "draws an interface line bright alone" do
      run = stocked [turning(Kind::Berries, 10), Item.new(Kind::Ration, blessing_known: true)]
      eaten = eat_turning run
      run.press "o"

      expect(run.said).to eq "There is nothing to open beside you."
      expect(run.pager.fresh).to eq 1
      expect(dim run, eaten.last).to be_true
    end

    it "keeps a question and its cancel as one command" do
      run = stocked [turning(Kind::Berries, 10), Item.new(Kind::Ration, blessing_known: true)]
      eaten = eat_turning run
      run.press "G", "Escape"

      expect(run.said).to eq "Run which way? Press a direction, or Escape."
      expect(run.pager.fresh).to eq 1
      expect(dim run, eaten.last).to be_true
    end

    it "leaves the highlight alone for a key the log hold swallows" do
      run = stocked [turning(Kind::Berries, 10), turning(Kind::Bread, 100), turning(Kind::Apple, 50)]
      lines = eat_turning run

      expect(run.play.log_held?).to be_true
      run.press "f"

      expect(run.play.log_held?).to be_true
      expect(run.pager.fresh).to eq lines.size
      10.times { run.press "Space" if run.play.log_held? }
      expect(run.pager.fresh).to eq lines.size
      expect(all_bright run, lines).to be_true
    end

    describe "a refused pick-up and then a meal" do
      # The refusal wraps in the pane, so it is found by how it starts.
      REFUSAL_START = "There is not enough room"

      # A hungry character, played with the modern controls, one step west
      # of a wolf corpse. The food bag is too full for the wolf's meat.
      def beside_corpse : Playing::Run
        floor = Playing.daylight Roguelike::Floor.parse("hall", HALL)
        player = Roguelike::Player.new floor.id, 1, 1
        player.sustenance.hunger = 2000
        player.food_bag.add Item.new(Kind::FreshMeat, count: Roguelike::FoodBag::LIMIT // 4, blessing_known: true)
        game = Roguelike::Game.new Roguelike::World.new(Playing::SEED, {floor.id => floor}), player
        game.floor.drop 2, 1, Roguelike::Game.remains_of(Roguelike::Kind::Wolf).first
        game.enroll
        options = Roguelike::Options.new
        options.control_scheme = Roguelike::Options::ControlScheme::Modern
        Roguelike::Options.current = options
        Playing.open game
      end

      it "draws the refusal bright alone after g" do
        run = beside_corpse
        walked = lines_of run, "d"
        refused = lines_of run, "g"

        expect(refused).to eq ["There is not enough room in your food bag for the meat from the wolf corpse."]
        expect(run.turn).to eq 1
        expect(run.pager.fresh).to eq 1
        expect(all_bright run, [REFUSAL_START]).to be_true
        walked.each { |line| expect(dim run, line).to be_true }
      end

      it "draws only the meal's lines bright after Ctrl+E" do
        run = beside_corpse
        run.press "d"
        refused = lines_of run, "g"
        eaten = lines_of run, "Ctrl+E"

        expect(run.turn).to eq 2
        expect(eaten).not_to be_empty
        expect(run.pager.fresh).to eq eaten.size
        expect(all_bright run, eaten).to be_true
        expect(refused.first).to start_with REFUSAL_START
        expect(run.rows.any? &.includes?(REFUSAL_START)).to be_true
        expect(dim run, REFUSAL_START).to be_true
      end
    end
  end
end
