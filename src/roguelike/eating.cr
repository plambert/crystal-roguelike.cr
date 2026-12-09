require "../roguelike"

module Roguelike
  class Game
    # ----------------------------------------------------------------- food

    # Puts food about *ground*, on a stream of its own, and gives it ids.
    #
    # The stream is named by the floor, so the litter and the ammunition
    # fall where they always fell. Each food comes out somewhere between
    # just made and just short of stale. `Food.stocked` says how many, in
    # whole numbers, so the draws are the same on every machine.
    #
    # It runs once everything else on the floor has its id. The food takes
    # the ids after them, so nothing else is numbered differently for it.
    def stock(rng : Rng, ground : Floor = floor) : Nil
      stream = rng.derive "pantry:#{ground.id}"
      squares = [] of {Int32, Int32}
      ground.each { |column, row, tile| squares << {column, row} if tile.terrain.floor? }
      return if squares.empty?

      Food.stocked(squares.size, World.depth(ground.id) || 1).times do
        spot = squares.sample stream
        kind = Items.pick stream, Food::LITTER
        keeps = Food.facts(kind).keeps
        age = keeps > 0 ? stream.rand(keeps) : 0
        made = Item.new kind, blessing_known: true, age: age
        made.enroll next_id
        ground.drop spot[0], spot[1], made
      end
      clear_bearers
    end

    # Puts what *creature* leaves on the square it died on: its remains, and
    # any parts it left by chance.
    #
    # The parts are rolled on a stream named by the creature, so one death
    # rolls the same whatever else happened first. *shown* says the
    # character saw it die, and only then is there an event.
    private def leave_remains(creature : Monster, shown : Bool) : Nil
      root = (@root ||= Rng.new @world.seed)
      left = Game.remains_of(creature.kind) + Parts.roll(creature.kind, root.derive("parts", creature.id))
      return if left.empty?

      left.each do |item|
        item.enroll next_id
        floor.drop creature.x, creature.y, item
      end
      return unless shown

      record Event::CorpseLeft.new(creature.id, left.map(&.id), creature.at)
    end

    # What a creature of *kind* leaves where it dies.
    def self.remains_of(kind : Kind) : Array(Item)
      case kind.remains
      in .nothing? then [] of Item
      in .corpse?  then [Item.new(ItemKind::Corpse, blessing_known: true, creature: kind)]
      in .flesh_and_bones?
        [Item.new(ItemKind::PutridMass, blessing_known: true),
         Item.new(ItemKind::Bones, blessing_known: true)]
      in .bones? then [Item.new(ItemKind::Bones, blessing_known: true)]
      end
    end

    # Ages the food in the bag and on this floor, turns what has reached
    # its end into putrid masses, and counts the buffs down. `#tick` calls
    # this once a turn.
    #
    # Other floors wait for the character, the way their creatures do.
    private def keep_food : Nil
      bag = @player.food_bag
      bag.ripen.each { |item| spoiled item unless item.putrid? }
      bag.items.select(&.putrid?).each { |item| putrefied item }
      age_the_floor
      @player.pass_buffs.each { |status| buff_ended status }
    end

    # Says that *item* in the bag has gone stale or rotten.
    #
    # The line names the food as it was before it turned. An explore and a
    # travel go on past the line. `#told?` overlooks it.
    private def spoiled(item : Item) : Nil
      wrote = @log.written
      noun = name item.unripened
      verb = item.count > 1 ? "have" : "has"
      say "#{Lore.sentence noun} in your food bag #{verb} gone #{item.freshness.label}.",
        Event::FoodSpoiled.new(item.id, noun, item.freshness)
      @overlooked += @log.written - wrote
    end

    # Takes the putrid *item* out of the bag and puts as many putrid masses
    # in the pack. A full pack drops them at the character's feet.
    #
    # The line names the food as it was before it turned. An explore and a
    # travel go on past the line. `#told?` overlooks it.
    private def putrefied(item : Item) : Nil
      return unless @player.food_bag.remove item

      wrote = @log.written
      noun = name item.unripened
      mass = Game.putrid_mass item
      letter = @player.inventory.add mass
      held = if letter
               taken_id letter, mass
             else
               floor.drop @player.x, @player.y, mass
               pile_id @player.x, @player.y, mass
             end
      @pack_moves += 1
      clear_bearers

      verb = item.count > 1 ? "have" : "has"
      say "#{Lore.sentence noun} in your food bag #{verb} gone putrid. " \
          "#{putrid_where mass.count, letter.nil?}",
        Event::FoodSpoiled.new(item.id, noun, Freshness::Putrid, mass: held,
          fell: letter ? nil : true)
      @overlooked += @log.written - wrote
    end

    # Where the putrid masses from the food bag went.
    private def putrid_where(count : Int32, fell : Bool) : String
      one = count == 1
      what = one ? "a putrid mass" : "#{count} putrid masses"
      return "#{one ? "It is" : "They are"} now #{what} in your pack." unless fell

      "Your pack is full, so #{what} #{one ? "falls" : "fall"} at your feet."
    end

    # The putrid masses *item* turns into. A corpse leaves one, and a stack
    # of other food one for each. They keep the id of *item*.
    def self.putrid_mass(item : Item) : Item
      count = item.corpse? ? 1 : item.count
      mass = Item.new ItemKind::PutridMass, count: count, blessing_known: true
      mass.enroll item.id
      mass
    end

    # The id of the pile on *x*, *y* that *mass* lies in. It is another
    # pile's id when *mass* joined one already there.
    private def pile_id(x : Int32, y : Int32, mass : Item) : Int32
      floor.items(x, y).find(&.stacks_with?(mass)).try(&.id) || mass.id
    end

    # Ages every food lying on this floor, and turns each that has reached
    # its end into putrid masses on its square. A putrid mass that has lain
    # there for `Food::PUTRID_FADES` turns vanishes without a word.
    private def age_the_floor : Nil
      ended = [] of {Int32, Int32, Item}
      faded = [] of {Int32, Int32, Item}

      floor.each_pile do |column, row, pile|
        pile.each do |item|
          faded << {column, row, item} if item.fade
          next unless item.food?

          item.ripen
          ended << {column, row, item} if item.putrid?
        end
      end

      faded.each do |column, row, item|
        clear_bearers if floor.take column, row, item
      end

      ended.each do |column, row, item|
        next unless floor.take column, row, item

        mass = Game.putrid_mass item
        floor.drop column, row, mass
        clear_bearers
        next unless item.corpse? && can_see?(column, row)

        record Event::CorpseRotted.new(item.id, {column, row}, pile_id(column, row, mass))
      end
    end

    # Says that the buff *status* has worn off.
    private def buff_ended(status : Event::Status) : Nil
      line = case status
             when .well_fed?    then "The meal you ate no longer quickens you."
             when .refreshed?   then "The fruit you ate wears off."
             when .steady_aim?  then "Your aim is no longer as steady."
             when .steady_hand? then "Your hand is no longer as steady."
             when .sick?        then "You feel better."
             when .mending?     then "Your wounds no longer close as fast."
             when .mighty?      then "The strength leaves your arms."
             when .night_eyes?  then "Your eyes lose their edge in the dark."
             when .quickened?   then "You no longer feel as quick."
             else                    "An effect wears off."
             end
      say line, Event::StatusEnd.new(status)
    end

    # Takes up to *points* of satiety. Answers how many were taken.
    private def satisfy(points : Int32) : Int32
      @player.sustenance.eat points
    end

    # The food the character can eat now: what is in the bag, and a corpse
    # underfoot that has not rotted while the character is starving.
    def edible : Array(Item)
      found = @player.food_bag.items.select &.edible?
      here.each { |item| found << item if eats_in_place?(item) } if starving?
      found
    end

    # The food in the bag to eat next, or `nil` when there is none.
    #
    # It is the food that changes freshness soonest, so food is eaten before
    # it turns. `e` eats it, and so does an explore. Rotten food is left out
    # unless *rotten* is true and nothing else is left. See `.meal_rank`.
    def meal(rotten : Bool = false) : Item?
      food = @player.food_bag.items.select do |item|
        item.edible? && !item.corpse? && item.nourishment > 0
      end
      kept = food.reject &.freshness.rotten?
      food = kept unless kept.empty? && rotten
      food.each_with_index.min_by? { |item, index| {Game.meal_rank(item), index} }.try &.[0]
    end

    # Where *item* comes in the order `#meal` eats food, lowest first.
    #
    # Food that turns soonest comes first. Between two that turn on the same
    # turn, the one further along comes first. Stale goes before fresh, and
    # then the one with more of its stage gone. Food that never spoils, such
    # as a ration, comes after everything that does. Rotten food comes last.
    def self.meal_rank(item : Item) : {Int32, Int32, Int32, Int32, Int32}
      rotten = item.freshness.rotten? ? 1 : 0
      turning = FoodBag.turning item
      return {rotten, 1, 0, 0, 0} unless turning

      {rotten, 0, turning[1], -item.freshness.value, -FoodBag.ripeness(item)}
    end

    # Whether nothing threatens the character.
    #
    # No creature is in sight in *seen*, which is the rule that refuses a
    # rest. No blow either way has been struck for `FIGHT_LASTS` turns,
    # which is the rule that keeps a fight on the sidebar. A creature out of
    # sight that just struck still counts.
    def unthreatened?(seen : Vision = sight) : Bool
      @turn - @fought_turn >= FIGHT_LASTS && monsters_in_sight(seen).empty?
    end

    # Whether *item* is rot: a putrid mass, or rotten food that is not a
    # corpse.
    def self.rot?(item : Item) : Bool
      item.kind.putrid_mass? || (item.food? && !item.corpse? && item.freshness.rotten?)
    end

    # The rot to drop next, or `nil` for none. The pack comes first, then
    # the food bag, each in order.
    def rot : Item?
      @player.inventory.each_item { |_, item| return item if Game.rot? item }
      @player.food_bag.items.find { |item| Game.rot? item }
    end

    # Drops the next of `#rot`, taking the turn, when the run's settings
    # drop rot and nothing threatens the character. Answers whether it
    # dropped anything.
    #
    # An explore step and a wait call this. The caller excuses the line, so
    # neither stops for it.
    private def drop_rot : Bool
      return false unless explore_settings.drop_rot?

      item = rot
      return false unless item && unthreatened?

      letter = letter_of item.id
      letter ? drop(letter) : drop_food(item)
    end

    # The food in the bag about to turn, in the order `#meal` eats it.
    #
    # That is food that is not rotten and changes freshness within
    # `Food::TURNING_SOON` turns.
    def turning_soon : Array(Item)
      found = @player.food_bag.items.select do |item|
        next false if !item.edible? || item.nourishment <= 0 || item.freshness.rotten?

        turning = FoodBag.turning item
        !turning.nil? && turning[1] <= Food::TURNING_SOON
      end
      found.each_with_index.to_a.sort_by! { |item, index| {Game.meal_rank(item), index} }.map &.[0]
    end

    # Eats the food `#turning_soon` holds, soonest first, one `Action::Eat`
    # a turn. Answers what stopped it, or `nil` when it ran out.
    #
    # It runs out when nothing is about to turn, or when the last meal left
    # the character full or was refused. A character full from the start is
    # told so by the first eat, as `e` tells them. `#chores` says what else
    # stops it.
    def eat_turning : Halt?
      eaten = 0
      chores do
        item = turning_soon.first?
        next if item.nil? || (eaten > 0 && !ate_whole?)

        eaten += 1
        Action::Eat.new item.id
      end
    end

    # Whether the last action ate a whole item, so the character has room
    # left for more.
    private def ate_whole? : Bool
      @events.any? { |event| event.is_a?(Event::Ate) && event.whole? }
    end

    # Drops every rotten food and putrid mass in the pack and the bag, one
    # `Action::Drop` a turn, in `#rot` order. Answers what stopped it, or
    # `nil` when it ran out. `#chores` says what stops it.
    #
    # The person asked for it, so it drops whatever the run's settings say
    # and whatever is in sight.
    def drop_all_rot : Halt?
      chores { rot.try { |item| Action::Drop.new item.id } }
    end

    # Performs the actions the block gives, one at a time, each its own
    # turn. Answers what stopped it, or `nil` once the block gives `nil`.
    #
    # It stops the way a walk stops. A wound stops it, and so does a
    # creature coming into view that was not in view before. Each stop
    # writes the line a walk writes.
    private def chores(& : -> Action?) : Halt?
      loop do
        return Halt::Over if over?

        action = yield
        return unless action

        before = Watch.on self, sight
        return Halt::Blocked if perform(action).refused?

        halt = chore_stopped before
        return halt if halt
      end
    end

    # What stopped a chore on the turn that began with *before*, saying so.
    # `nil` when nothing did.
    private def chore_stopped(before : Watch) : Halt?
      return Halt::Over if over?

      if @player.hit_points < before.health
        say "You stop. You have been hurt.", Event::Stopped.new(Halt::Hurt)
        return Halt::Hurt
      end
      return unless arrived_in_sight? before.seen, sight

      came_into_view before
      Halt::Creature
    end

    # Whether the character is full, so eating anything is refused.
    def full? : Bool
      @player.sustenance.hunger <= 0
    end

    # Whether the character is hungry enough to eat a corpse where it lies.
    def starving? : Bool
      @player.sustenance.hunger_stage.starving?
    end

    # Whether *item* is a corpse that can be eaten where it lies once the
    # character is starving.
    private def eats_in_place?(item : Item) : Bool
      item.corpse? && !item.freshness.rotten?
    end

    # One row of the pick-up menu: an item underfoot and what choosing it
    # does.
    #
    # *open* is false for a row the menu shows dimmed, as a corpse is while
    # the character is not starving. *cannibal* marks a corpse of the
    # character's own species.
    record PickUpRow, item : Item, way : Way, open : Bool = true, cannibal : Bool = false do
      # What choosing a row does.
      enum Way
        # Picks the item up, as `#pick_up` does.
        Take

        # Cuts the corpse into meat, as picking it up does.
        Cut

        # Eats some of the corpse where it lies.
        Eat
      end
    end

    # The rows of the pick-up menu, in the order the pile lies.
    #
    # A fresh beast corpse is cut. Any other corpse is an eat row, dimmed
    # while the character is not starving. A starving character also gets
    # an eat row for a fresh beast corpse, after its cut row.
    def pick_up_rows : Array(PickUpRow)
      rows = [] of PickUpRow
      starving = starving?
      here.each do |item|
        unless item.corpse?
          rows << PickUpRow.new(item, :take)
          next
        end

        cuts = butchers? item
        rows << PickUpRow.new(item, :cut) if cuts
        next if cuts && !starving
        next unless eats_in_place? item

        rows << PickUpRow.new(item, :eat, open: starving, cannibal: cannibalism?(item))
      end
      rows
    end

    # Whether eating *item* is eating one of the character's own species.
    def cannibalism?(item : Item) : Bool
      item.corpse? && item.creature.try(&.species.label) == @player.species
    end

    # Whether thirst holds still this turn. Fruit makes it build at half
    # rate, so it holds on every other turn while `Refreshed` runs.
    private def thirst_held? : Bool
      @player.buff_power(Event::Status::Refreshed) > 0 && @turn.odd?
    end

    # Whether the food bag holds anything or a corpse lies underfoot.
    def food_at_hand? : Bool
      !@player.food_bag.empty? || here.any?(&.corpse?)
    end

    # The corpses underfoot that cut into meat: fresh, and of a beast.
    def cuttable : Array(Item)
      here.select { |item| butchers? item }
    end

    # Whether *item* is a corpse that cuts into meat.
    private def butchers?(item : Item) : Bool
      item.corpse? && item.butchery.beast? && item.freshness.fresh?
    end

    # Eats *item*, from the bag or from a corpse underfoot. Answers whether
    # any of it was eaten.
    #
    # A corpse is eaten where it lies only by a starving character.
    #
    # Eating stops when the character is full. A partly eaten item keeps
    # what is left. Nothing eaten leaves everything as it was and spends no
    # turn.
    def eat(item : Item) : Bool
      noun = name item
      unless item.edible?
        say "You cannot eat #{noun}.",
          Event::Refused.new(:not_edible, item: item.id, name: noun)
        return false
      end

      if item.corpse? && !starving?
        say "You are not hungry enough to eat that where it lies.",
          Event::Refused.new(:not_starving, item: item.id, name: noun)
        return false
      end

      offered = item.nourishment
      taken = offered > 0 ? satisfy(offered) : 0
      if taken <= 0
        say "You are too full to eat.", Event::Refused.new(:full, item: item.id, name: noun)
        return false
      end

      freshness = item.freshness
      kind = item.kind
      full = item.full_satiety * freshness.worth // 100
      eaten = the item.with_count(1)
      whole = taken >= offered
      one = item.corpse? ? item : (@player.food_bag.take_one(item, next_id) || item)
      kept = one.bite(taken) && !whole
      eaten_id = one.id
      put_away one, kept

      @pack_moves += 1
      line = whole ? "You eat #{eaten}." : "You eat some of #{eaten} and are full."
      say line, Event::Ate.new(eaten_id, eaten, taken, whole)
      nourished kind, freshness
      meat_water kind, freshness, taken, full
      defiled item, eaten_id, eaten
      cannibalized item, eaten_id, eaten
      spend_turn
      true
    end

    # Pays the thirst debt a piece of fresh meat carries, or adds the debt a
    # piece of rotten meat costs. *full* is what a whole piece feeds at
    # *freshness*, so a meal of part of a piece pays its share.
    private def meat_water(kind : ItemKind, freshness : Freshness, taken : Int32, full : Int32) : Nil
      return unless kind.fresh_meat? && full > 0

      water = case freshness
              in .fresh?            then Sustenance::Tuning::MEAT_FRESH_WATER
              in .stale?            then Sustenance::Tuning::MEAT_STALE_WATER
              in .rotten?, .putrid? then Sustenance::Tuning::MEAT_ROTTEN_WATER
              end
      share = water.abs * taken // full
      sustenance = @player.sustenance
      water < 0 ? sustenance.parch(share) : sustenance.quench(share)
    end

    # Takes a point of maximum hit points for good when *item* was a
    # humanoid corpse. Each meal of one costs a point, however much it fed.
    private def defiled(item : Item, id : Int32, noun : String) : Nil
      return unless item.corpse? && item.butchery.humanoid?

      lost = @player.waste(1).ceil
      return if lost.zero?

      say "Eating #{noun} weakens you for good. Your maximum hit points drop by #{lost}.",
        Event::Weakened.new(id, noun, lost)
    end

    # Makes the character a cannibal for good when *item* was a corpse of
    # their own species. Only the first such meal says so.
    private def cannibalized(item : Item, id : Int32, noun : String) : Nil
      return unless cannibalism?(item) && @player.become_cannibal

      say "You have eaten #{noun}, one of your own kind. You are a cannibal now.",
        Event::Cannibal.new(id, noun)
      earn Achievement::CANNIBAL
    end

    # Gives the character the achievement *name* on this turn, once, and
    # says so.
    private def earn(name : String) : Nil
      return unless @player.earn Achievement.new(name, @turn, Time.utc)

      say "You earn an achievement: #{name}.", Event::Achieved.new(name, @turn)
    end

    # Puts what is left of *one* back, or takes it away when it is all
    # eaten.
    private def put_away(one : Item, kept : Bool) : Nil
      if one.corpse?
        floor.take @player.x, @player.y, one unless kept
        clear_bearers
        return
      end

      @player.food_bag.put_back one if kept
      clear_bearers
    end

    # Gives what eating a *kind* at *freshness* gives.
    #
    # Fresh food gives its buff whole. Stale food gives half of it, and a
    # half that rounds to nothing is no buff. Rotten food makes the
    # character sick. A part of a beast gives its own buff for
    # `Parts::BUFF_TURNS`.
    private def nourished(kind : ItemKind, freshness : Freshness) : Nil
      if freshness.rotten?
        offer_buff Event::Status::Sick, Food::SICK_AIM, Food::SICK_TURNS
        return
      end

      status = Food.buff kind
      return unless status

      part = Parts.facts? kind
      power = part ? part.power : Game.buff_power(status)
      power //= 2 if freshness.stale?
      return if power <= 0

      offer_buff status, power, part ? Parts::BUFF_TURNS : Food::BUFF_TURNS
    end

    # How strong the buff *status* is from fresh food.
    def self.buff_power(status : Event::Status) : Int32
      case status
      when .well_fed?                  then Food::PACE
      when .steady_aim?, .steady_hand? then Food::AIM
      else                                  1
      end
    end

    # Offers the buff *status* and says what came of it.
    private def offer_buff(status : Event::Status, power : Int32, turns : Int32) : Nil
      taken = @player.buff status, power, turns
      return if taken.weaker?

      again = !taken.started?
      say buff_line(status, again), Event::StatusStart.new(status, again: again)
    end

    # What the character is told when each buff starts, first time and
    # again.
    BUFF_LINES = {
      Event::Status::WellFed    => {"You feel well fed and quick on your feet.", "You feel well fed again."},
      Event::Status::Refreshed  => {"The fruit refreshes you.", "The fruit refreshes you again."},
      Event::Status::SteadyAim  => {"Your aim feels steady.", "Your aim feels steady again."},
      Event::Status::SteadyHand => {"Your hand feels steady.", "Your hand feels steady again."},
      Event::Status::Sick       => {"You feel sick.", "You feel sicker."},
      Event::Status::Mending    => {"Warmth spreads through you. Your wounds close faster.",
                                 "Your wounds close faster again."},
      Event::Status::Mighty    => {"Strength floods your arms.", "Your arms feel strong again."},
      Event::Status::NightEyes => {"Your eyes sharpen. The dark nearby gives up its shapes.",
                                   "Your eyes sharpen again."},
      Event::Status::Quickened => {"You feel quick and light.", "You feel quick again."},
    }

    # What the character is told when the buff *status* starts.
    private def buff_line(status : Event::Status, again : Bool) : String
      lines = BUFF_LINES[status]?
      return "You feel different." unless lines

      again ? lines[1] : lines[0]
    end

    # Cuts the corpse *item* underfoot into meat for the bag. Answers
    # whether it was cut.
    #
    # A corpse of each size cuts into `Food::CUTS` pieces, fewer for one
    # partly eaten. The meat is aged by `Food.cut_age`.
    #
    # A bag with no room for any of the meat leaves the corpse uncut. A bag
    # with room for only some of it leaves the corpse uncut too, unless
    # *partly* is true. Then the meat that fits goes in the bag and the rest
    # lies on the floor. A refusal spends no turn.
    def cut(item : Item, partly : Bool = false) : Bool
      noun = the item
      if item.butchery.humanoid?
        say "You will not cut up #{noun}.",
          Event::Refused.new(:not_butchered, item: item.id, name: noun)
        return false
      end

      unless item.freshness.fresh?
        say "#{Lore.sentence noun} is too far gone to cut up.",
          Event::Refused.new(:too_old, item: item.id, name: noun)
        return false
      end

      fits, pieces = meat_room item
      if fits.zero?
        say "There is not enough room in your food bag for the meat from #{noun}.",
          Event::Refused.new(:bag_full, item: item.id, name: noun)
        return false
      end

      if fits < pieces && !partly
        say room_line(item), Event::Refused.new(:bag_short, item: item.id, name: noun)
        return false
      end

      floor.take @player.x, @player.y, item

      kept = [] of Int32
      left = [] of Int32
      pieces.times do
        meat = Item.new ItemKind::FreshMeat, blessing_known: true, age: Food.cut_age(item.age)
        meat.enroll next_id
        held = @player.food_bag.add meat
        if held
          kept << held.id unless kept.includes? held.id
        else
          floor.drop @player.x, @player.y, meat
          left << meat.id
        end
      end

      @pack_moves += 1
      clear_bearers
      say cut_line(noun, left.size),
        Event::Butchered.new(item.id, noun, kept, left)
      spend_turn
      true
    end

    # How many pieces of meat the corpse *item* cuts into.
    private def pieces_of(item : Item) : Int32
      full = item.full_satiety
      Math.max (Food::CUTS[item.size] * item.satiety + full - 1) // full, 1
    end

    # How many pieces of meat from the corpse *item* the food bag has room
    # for, and how many it cuts into. Both are zero for a corpse that does
    # not cut.
    #
    # The interface asks this before it picks a corpse up, so it can ask
    # the player when only some of the meat fits.
    def meat_room(item : Item) : {Int32, Int32}
      return {0, 0} unless butchers? item

      pieces = pieces_of item
      each = Item.new(ItemKind::FreshMeat).weight
      return {pieces, pieces} unless each > 0

      spare = Math.max FoodBag::LIMIT - @player.food_bag.weight, 0
      {Math.min(spare // each, pieces), pieces}
    end

    # What the game says when the food bag has room for only some of the
    # meat from the corpse *item*.
    def room_line(item : Item) : String
      fits, pieces = meat_room item
      "Your food bag has room for #{fits} of the #{pieces} pieces of meat from #{the item}."
    end

    # What cutting up a corpse says. *left* is how many pieces lie on the
    # floor.
    private def cut_line(noun : String, left : Int32) : String
      cut = "You cut up #{noun}"
      return "#{cut} and put the meat in your food bag." if left.zero?

      "#{cut}. Your food bag has no room for some of the meat, so it lies on the floor."
    end

    # Puts *item*, already taken off the floor, in the food bag. Answers
    # whether it went in.
    #
    # What the bag has no room for goes back where it was. A corpse never
    # comes here. `#pick_up` cuts it instead.
    private def bag(item : Item) : Bool
      noun = name item
      left = item.dropped?
      item.take_up
      held = @player.food_bag.add item
      unless held
        item.set_down if left
        floor.drop @player.x, @player.y, item
        say "Your food bag has no room for #{noun}.",
          Event::Refused.new(:bag_full, item: item.id, name: noun)
        return false
      end

      @pack_moves += 1
      say "You put #{noun} in your food bag.",
        with_facts(Event::PickedUp.new(held.id, noun), item_facts(item))
      spend_turn
      true
    end

    # Puts the stack *item* from the food bag on the floor.
    def drop_food(item : Item) : Bool
      return false unless @player.food_bag.remove item

      noun = name item
      item.set_down
      floor.drop @player.x, @player.y, item
      @pack_moves += 1
      say "You drop #{noun}.", Event::Dropped.new([item.id], noun)
      spend_turn
      true
    end

    # Whether the food bag has a place for food automatic pickup wants.
    #
    # Food that fits. No corpse, and none of the refuse.
    private def bag_takes?(item : Item) : Bool
      item.edible? && !item.corpse? && @player.food_bag.room_for?(item)
    end

    # The verbs that eat and cut up food.
    private def feeding(action : Action::Eat | Action::Cut) : Verdict
      case action
      in Action::Eat
        item = @player.food_bag[action.item] ||
               here.find { |lying| lying.corpse? && lying.id == action.item }
        return Verdict.refused unless item
        return Verdict.refused unless edible.any?(&.same?(item)) || eats_in_place?(item)

        eat item
        Verdict.done
      in Action::Cut
        item = cuttable.find &.id.==(action.item)
        return Verdict.refused unless item

        cut item, partly: true
        Verdict.done
      end
    end

    # What the food bag and the corpses underfoot offer.
    private def legal_food(found : Array(Action)) : Nil
      edible.each { |item| found << Action::Eat.new item.id }
      cuttable.each do |item|
        found << Action::Cut.new item.id if meat_room(item)[0] > 0
      end
      @player.food_bag.items.each { |item| found << Action::Drop.new item.id }
    end
  end
end
