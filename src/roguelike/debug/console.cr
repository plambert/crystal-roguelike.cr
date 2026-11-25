require "../../roguelike"

module Roguelike::Debug
  # A line typed into the debug console, and what it does.
  record Command,
    name : String,
    usage : String,
    summary : String,
    run : Proc(Console, Game, Array(String), Nil)

  # The commands the debug console runs, and what they have written.
  #
  # This class owns no widget and no terminal. `Ui::ConsolePane` draws what is
  # in `#lines` and hands typed lines to `#run`. A spec drives this class on
  # its own.
  #
  # Two rules hold for every command here.
  #
  # * A command takes no turn. Nothing else on the floor acts, so setting a
  #   test up does not change what is being tested.
  # * A command rolls nothing. No command touches an `Rng`, so `--seed N`
  #   plays out the same way whether or not the console was opened.
  class Console
    # How many lines are kept. Older ones are dropped.
    KEPT = 400

    # What the commands have written, oldest first.
    getter lines : Array(String) = [] of String

    # The caps on the size the game draws in. The session that owns the
    # terminal sets this. `nil` where nothing draws, which is a spec.
    property size_cap : SizeCap? = nil

    # Runs *line* against *game* and writes what it did.
    #
    # A blank line does nothing at all, the way a shell treats one.
    def run(line : String, game : Game) : Nil
      words = line.split
      return if words.empty?

      say "> #{line}"

      name = words.shift.downcase
      found = TABLE.find { |command| command.name == name }
      unless found
        say "no such command: #{name}. Type help."
        return
      end

      found.run.call self, game, words
    end

    # Writes *line*.
    def say(line : String) : Nil
      @lines << line

      while @lines.size > KEPT
        @lines.shift
      end
    end

    # The number *words* start with. `nil` when they start with none.
    def self.number(words : Array(String)) : Int32?
      words.first?.try &.to_i?
    end

    # The square *words* name, as `x,y` or as `x y`. `nil` for neither.
    def self.square(words : Array(String)) : {Int32, Int32}?
      parts = words.join(' ').split(/[\s,]+/).reject &.empty?
      return unless parts.size == 2

      across = parts[0].to_i?
      down = parts[1].to_i?
      return unless across && down

      {across, down}
    end

    # ------------------------------------------------------------ the table

    # Every command, in the order `help` lists them.
    TABLE = [
      Command.new("help", "help", "list these commands",
        ->(console : Console, _game : Game, _words : Array(String)) : Nil do
          console.list_commands
        end),

      Command.new("heal", "heal [N]", "put N hit points back, or fill up",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          player = game.player
          amount = number(words)
          put_back = player.heal(amount ? Fixed.whole(amount) : player.max_hit_points)

          console.say "healed #{put_back}, now on " \
                      "#{player.hit_points}/#{player.max_hit_points}."
        end),

      Command.new("hurt", "hurt N", "take N hit points off, down to one",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          console.wound game, number(words)
        end),

      Command.new("spawn", "spawn <item>", "make an item and carry it",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          console.spawn game, words
        end),

      Command.new("identify", "identify <letter>", "learn one item, or a class",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          console.identify game, words
        end),

      Command.new("remove-curse", "remove-curse <letter>", "take a curse off",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          console.remove_curse game, words
        end),

      Command.new("kill", "kill <x>,<y>", "kill the creature on a square",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          console.slay game, square(words)
        end),

      Command.new("inspect", "inspect [<x>,<y>]", "print a creature, or you",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          console.inspect_at game, words
        end),

      Command.new("goto", "goto <x>,<y>", "put the character on a square",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          spot = square words
          console.say spot ? console.walk_to(game, spot) : "say a square, as x,y."
        end),

      Command.new("reveal", "reveal", "remember the whole floor",
        ->(console : Console, game : Game, _words : Array(String)) : Nil do
          floor = game.floor
          floor.each do |column, row, _tile|
            game.player.knowledge.touch floor, column, row, game.turn
          end

          console.say "remembered #{floor.columns * floor.rows} squares."
        end),

      Command.new("light", "light [N]", "set the floor's ambient light",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          wanted = number words
          game.floor.ambient = wanted if wanted

          console.say "ambient light is #{game.floor.ambient}."
        end),

      Command.new("max-columns", "max-columns [N|off]", "draw in at most N columns",
        ->(console : Console, _game : Game, words : Array(String)) : Nil do
          console.cap words, columns: true
        end),

      Command.new("max-rows", "max-rows [N|off]", "draw in at most N rows",
        ->(console : Console, _game : Game, words : Array(String)) : Nil do
          console.cap words, columns: false
        end),

      Command.new("motion", "motion [on|off]", "animate the panels, or not",
        ->(console : Console, _game : Game, words : Array(String)) : Nil do
          console.motion words
        end),

      Command.new("save-copy", "save-copy [-f] <path>", "write a copy of this game to a file",
        ->(console : Console, game : Game, words : Array(String)) : Nil do
          console.save_copy game, words
        end),
    ]

    # --------------------------------------------------------- the long ones

    # Writes every command with its summary.
    #
    # This is a method rather than the body of `help`'s own proc. A proc in
    # `TABLE` that reads `TABLE` is a constant that refers to itself, and the
    # compiler recurses until it runs out of stack on one.
    def list_commands : Nil
      TABLE.each do |command|
        say "  #{command.usage.ljust 20} #{command.summary}"
      end
    end

    # Sets the cap on the columns, or on the rows, to the number *words*
    # start with, and says what it is now.
    #
    # `off` and zero clear it. No number says what it is.
    def cap(words : Array(String), columns : Bool) : Nil
      name = columns ? "max-columns" : "max-rows"
      size_cap = @size_cap
      return say "#{name} needs a terminal, and there is none here." unless size_cap

      wanted = words.first?.try &.downcase
      if wanted
        value = wanted == "off" ? 0 : wanted.to_i?
        return say "say a number, or off." unless value && value >= 0

        columns ? (size_cap.columns = value) : (size_cap.rows = value)
      end

      held = columns ? size_cap.columns : size_cap.rows
      say "#{name} is #{held || "none"}."
    end

    # Turns the panels' animations on or off, as *words* say, and says
    # which they are now. No word says which they are.
    def motion(words : Array(String)) : Nil
      case words.first?.try &.downcase
      when nil   then nil
      when "on"  then Ui::Motion.on = true
      when "off" then Ui::Motion.on = false
      else            return say "say on or off."
      end

      say "motion is #{Ui::Motion.on? ? "on" : "off"}."
    end

    # Writes a copy of *game* to the path *words* name, and says where.
    #
    # The words are joined with single spaces, so a name with a space in it
    # works. `-f` first lets the copy replace a file already there. The copy
    # adds nothing to the replay log and sends nothing.
    def save_copy(game : Game, words : Array(String)) : Nil
      overwrite = words.first? == "-f"
      words = words[1..] if overwrite
      return say "usage: save-copy [-f] <path>" if words.empty?

      written = Save.copy game, Path[words.join(' ')], overwrite
      say "saved a copy to #{written}."
    rescue error : Save::Occupied
      say "#{error.path} already exists. Use save-copy -f to replace it."
    rescue error : IO::Error
      say "could not save a copy: #{error.message}"
    end

    # Takes *amount* hit points off, leaving at least one.
    #
    # A character at zero is dead, and ending the run belongs to the blow that
    # killed them. The console deals no blows. So this stops at one and the
    # last point is left to something that can end a run.
    def wound(game : Game, amount : Int32?) : Nil
      return say "say how much to hurt for." unless amount

      player = game.player
      taken = player.hurt Math.min(Fixed.whole(amount), player.hit_points - Fixed.whole(1))

      say "took #{taken} off, now on " \
          "#{player.hit_points}/#{player.max_hit_points}."
    end

    # Makes what *words* name and puts it in the pack.
    #
    # Gold is counted rather than carried, so it goes to the purse. Food goes
    # in the food bag. Anything else lands underfoot when every inventory
    # letter is taken.
    def spawn(game : Game, words : Array(String)) : Nil
      made = Debug.item words
      return say made if made.is_a? String

      if made.kind.item_class.treasure?
        game.player.take_gold made.count
        return say "gave #{made.count} gold, now carrying #{game.player.gold}."
      end

      made.enroll game.next_id
      return spawn_food(game, made) if made.food?

      letter = game.player.inventory.add made
      unless letter
        game.floor.drop game.player.x, game.player.y, made
        return say "every letter is taken, so #{game.name made} is underfoot."
      end

      say "#{letter} - #{game.name made}"
    end

    # Puts *made* in the food bag, or underfoot when the bag has no room for
    # it. A corpse always goes underfoot.
    private def spawn_food(game : Game, made : Item) : Nil
      held = game.player.food_bag.add made
      return say "#{game.name made} is in the food bag." if held

      game.floor.drop game.player.x, game.player.y, made
      say "#{game.name made} is underfoot."
    end

    # Learns one carried item, or every kind of one class.
    def identify(game : Game, words : Array(String)) : Nil
      wanted = words.first?.try &.downcase
      return say "say a letter, or potions, scrolls, wands or all." unless wanted

      classes = CLASSES[wanted]?
      return learn_classes game, classes if classes
      return say "say one letter, not #{wanted}." unless wanted.size == 1

      letter = wanted[0]
      item = game.player.inventory[letter]
      return say "nothing is under #{letter}." unless item

      game.lore.learn item.kind
      item.reveal_blessing
      say "#{letter} - #{game.name item}"
    end

    # What each word `identify` takes names.
    CLASSES = {
      "potions" => [ItemClass::Potion],
      "scrolls" => [ItemClass::Scroll],
      "wands"   => [ItemClass::Wand],
      "all"     => [ItemClass::Potion, ItemClass::Scroll, ItemClass::Wand],
    }

    # Learns every kind of each of *classes*.
    private def learn_classes(game : Game, classes : Array(ItemClass)) : Nil
      learned = classes.sum do |item_class|
        ItemKind.of_class(item_class).count { |kind| game.lore.learn kind }
      end

      say "learned #{learned} kinds."
    end

    # Takes the curse off one carried item, or off every one.
    def remove_curse(game : Game, words : Array(String)) : Nil
      wanted = words.first?.try &.downcase
      return say "say a letter, or all." unless wanted

      inventory = game.player.inventory

      if wanted == "all"
        lifted = inventory.entries.count { |_letter, item| item.uncurse }
        return say "lifted #{lifted} curses."
      end

      return say "say one letter, not #{wanted}." unless wanted.size == 1

      letter = wanted[0]
      item = inventory[letter]
      return say "nothing is under #{letter}." unless item
      return say "#{letter} was not cursed." unless item.uncurse

      say "#{letter} - #{game.name item}"
    end

    # Kills whatever stands on *spot*.
    def slay(game : Game, spot : {Int32, Int32}?) : Nil
      return say "say a square, as x,y." unless spot

      creature = game.floor.monster spot[0], spot[1]
      return say "nothing is standing on #{spot[0]},#{spot[1]}." unless creature

      game.kill creature
      say "killed the #{creature.label}."
    end

    # Prints the creature on the square *words* name, or the character.
    def inspect_at(game : Game, words : Array(String)) : Nil
      return describe_player game if words.empty?

      spot = Console.square words
      return say "say a square, as x,y." unless spot

      creature = game.floor.monster spot[0], spot[1]
      return say "nothing is standing on #{spot[0]},#{spot[1]}." unless creature

      describe game, creature
    end

    # The combat numbers of one side, for `#describe`.
    def self.fighting(offense : Offense, defense : Defense) : String
      "accuracy #{offense.accuracy}, damage #{offense.damage}, AC #{defense.ac}, " \
      "DR #{defense.dr}, dodge #{defense.dodge}, parry #{defense.parry}"
    end

    # Writes what *creature* is.
    private def describe(game : Game, creature : Monster) : Nil
      say "#{creature.label} at #{creature.x},#{creature.y}, " \
          "#{game.floor.awareness(creature).label}"
      say "  #{creature.hit_points}/#{creature.max_hit_points} hit points, " \
          "#{Console.fighting creature.offense, creature.defense}"
      say "  #{creature.attributes}, band #{creature.band}, " \
          "worth #{creature.kind.experience}"

      creature.gear.each do |slot, item|
        say "  #{slot.label}: #{game.name item}"
      end
      describe_pack game, creature.carrying
    end

    # Writes what the character is.
    private def describe_player(game : Game) : Nil
      player = game.player

      say "you at #{player.x},#{player.y} on #{game.floor.id}, turn #{game.turn}"
      say "  #{player.hit_points}/#{player.max_hit_points} hit points, " \
          "#{Console.fighting player.offense, player.defense}"
      say "  #{player.attributes}, level #{player.level}, " \
          "#{player.experience} experience, #{player.gold} gold"

      describe_pack game, player.inventory.entries.map &.last
    end

    # Writes *carrying*, one item to a line.
    private def describe_pack(game : Game, carrying : Array(Item)) : Nil
      return say "  carrying nothing" if carrying.empty?

      say "  carrying:"
      carrying.each { |item| say "    #{game.name item}" }
    end

    # Puts the character on *spot*. Answers what to write.
    def walk_to(game : Game, spot : {Int32, Int32}) : String
      floor = game.floor
      unless floor.contains? spot[0], spot[1]
        return "#{spot[0]},#{spot[1]} is off the floor."
      end

      unless floor.passable? spot[0], spot[1]
        return "#{spot[0]},#{spot[1]} cannot be walked onto."
      end

      creature = floor.monster spot[0], spot[1]
      return "the #{creature.label} is standing there." if creature

      game.player.move_to spot
      "moved to #{spot[0]},#{spot[1]}."
    end
  end
end
