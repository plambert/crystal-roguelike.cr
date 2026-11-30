require "../roguelike"

module Roguelike
  # Where items come from.
  #
  # Everything here rolls on an `Rng`. A run reproduces from its seed, so a
  # spec that rolls ten thousand items twice gets the same ten thousand both
  # times.
  module Items
    # How often each condition comes up, out of the total of the three.
    CONDITIONS = {
      {Condition::Damaged, 25},
      {Condition::Plain, 65},
      {Condition::Masterwork, 10},
    }

    # How often each blessing comes up.
    #
    # Most things nobody has touched. A blessing is twice as common as a
    # curse. Both were equally common and the curse was halved, because an
    # item that cannot be put down again is the harshest thing a floor hands
    # out and it was handing one out every tenth item.
    BLESSINGS = {
      {Blessing::Cursed, 5},
      {Blessing::Uncursed, 85},
      {Blessing::Blessed, 10},
    }

    # How often each quality step comes up on a stack nobody has touched.
    STEP_WEIGHTS = {
      {-10_000, 2},
      {-5_000, 8},
      {0, 76},
      {5_000, 12},
      {10_000, 2},
    }

    # The same, on a cursed stack. A curse takes the lower half.
    CURSED_STEPS = {
      {-10_000, 15},
      {-5_000, 45},
      {0, 40},
    }

    # The same, on a blessed stack. A blessing takes the upper half.
    BLESSED_STEPS = {
      {0, 40},
      {5_000, 45},
      {10_000, 15},
    }

    # How many of a stacking kind turn up at once.
    #
    # A potion and a scroll stack but are not here. One turns up at a time.
    # A torch and a candle are not here either. Each burns down on its own, so
    # two of them are two entries rather than one stack of two.
    STACKS = {
      ItemKind::Arrow => 8..20,
      ItemKind::Stone => 6..15,
      ItemKind::Rock  => 2..6,
      ItemKind::Dart  => 3..8,
      ItemKind::Spike => 2..4,
    }

    # How often each kind turns up, out of the total of all of them.
    #
    # A dagger is common. A wand of striking is not. The numbers are relative
    # and nothing depends on their sum.
    WEIGHTS = {
      ItemKind::Dagger     => 40,
      ItemKind::ShortSword => 30,
      ItemKind::LongSword  => 14,
      ItemKind::Rapier     => 8,
      ItemKind::Mace       => 16,
      ItemKind::Spear      => 14,

      ItemKind::Sling => 12,
      ItemKind::Bow   => 10,
      ItemKind::Stone => 30,
      ItemKind::Arrow => 28,

      ItemKind::Rock => 30,
      ItemKind::Dart => 20,

      ItemKind::Cap          => 20,
      ItemKind::PaddedJacket => 14,
      ItemKind::LeatherArmor => 18,
      ItemKind::ChainMail    => 6,
      ItemKind::PlateArmor   => 3,
      ItemKind::Gloves       => 16,
      ItemKind::Boots        => 16,
      ItemKind::Shield       => 12,

      ItemKind::HealingPotion      => 34,
      ItemKind::MinorHealingPotion => 11,
      ItemKind::IdentifyScroll     => 16,
      ItemKind::MappingScroll      => 10,
      ItemKind::RemoveCurseScroll  => 8,
      ItemKind::BlessingScroll     => 6,
      ItemKind::TreasureScroll     => 9,
      ItemKind::DetectionScroll    => 9,
      ItemKind::DarknessScroll     => 6,
      ItemKind::BlindnessScroll    => 7,
      ItemKind::TeleportScroll     => 8,
      ItemKind::RepairScroll       => 8,
      ItemKind::HastePotion        => 10,
      ItemKind::SlowScroll         => 7,
      ItemKind::HasteScroll        => 4,
      ItemKind::LightWand          => 8,
      ItemKind::StrikingWand       => 5,

      ItemKind::Torch  => 22,
      ItemKind::Candle => 18,

      ItemKind::Spike => 7,
    }

    # One item of *kind*, with its variants rolled on *rng*.
    #
    # The blessing is rolled first. The level and the quality then roll
    # the way that blessing leans, so a cursed sword is usually worse than a
    # plain one.
    #
    # *conditions* is the table the condition rolls on. `Loot` passes a
    # different one, because what a monster is carrying is more battered than
    # what is lying about the floor.
    #
    # *depth* is the floor the item's level rolls from. `nil` rolls level 1.
    #
    # *size* is who a piece of armor is cut for. It rolls nothing, and
    # anything that is not armor ignores it.
    #
    # The affixes roll next, and only with a *depth*. *shallower* rolls them
    # as if the floor were that many floors shallower. See `Affixes.roll`.
    #
    # An item that has rolled stats rolls last how many uses identify it,
    # and starts unidentified.
    def self.make(rng : Rng, kind : ItemKind, conditions = CONDITIONS,
                  depth : Int32? = nil, size : Size = Size::Medium,
                  shallower : Int32 = 0) : Item
      blessing = pick rng, BLESSINGS
      condition = kind.sized? ? pick(rng, conditions) : Condition::Plain
      level, quality = made rng, kind, blessing, depth
      count = STACKS[kind]?.try { |range| rng.rand range } || 1
      affixes = depth ? Affixes.roll(rng, kind, level, depth, blessing, shallower) : Item::NO_AFFIXES

      Item.new kind, condition, count, blessing: blessing, size: size,
        level: level, quality: quality, affixes: affixes, uses_to_know: uses_to_know(rng, kind)
    end

    # How many uses identify an item of *kind*, rolled on *rng*. `nil`
    # without a roll for a kind that has no rolled stats.
    def self.uses_to_know(rng : Rng, kind : ItemKind) : Int32?
      return unless Affixes.carries? kind

      range = Item::USES_TO_KNOW
      range.begin + rng.below(range.size)
    end

    # The level and the quality of one item of *kind* with *blessing*,
    # rolled on *rng* for the floor at *depth*. Nothing rolls for a kind
    # that is not sized.
    #
    # A kind that stacks has no level and picks a quality step. Anything
    # else rolls its level as `Loot.level` says and its quality from two
    # draws, so it is centered. A curse takes the lower half of the quality
    # range and a blessing the upper half.
    def self.made(rng : Rng, kind : ItemKind, blessing : Blessing,
                  depth : Int32?) : {Int32, Ratio}
      return {1, Ratio::ZERO} unless kind.sized?
      return {1, Ratio.new(pick(rng, steps_for(blessing)))} if kind.stacks?

      level = depth ? Loot.level(rng, depth, blessing) : 1
      drawn = rng.below(Ratio::SCALE + 1) + rng.below(Ratio::SCALE + 1) - Ratio::SCALE
      drawn = -drawn.abs if blessing.cursed?
      drawn = drawn.abs if blessing.blessed?

      {level, Ratio.new(drawn)}
    end

    # Which quality step table a stack with *blessing* rolls on.
    def self.steps_for(blessing : Blessing)
      case blessing
      in .cursed?   then CURSED_STEPS
      in .uncursed? then STEP_WEIGHTS
      in .blessed?  then BLESSED_STEPS
      end
    end

    # How often armor lying about is cut for each size.
    #
    # Most of it is cut for somebody the character's size. No kind is large,
    # so none is cut large. `NEAR_GOBLINS` leans it small near a goblin.
    SIZES = {
      {Size::Small, 10},
      {Size::Medium, 90},
      {Size::Large, 0},
    }

    # The same, within `NEARBY` squares of a goblin.
    NEAR_GOBLINS = {
      {Size::Small, 60},
      {Size::Medium, 40},
      {Size::Large, 0},
    }

    # How often a potion or a scroll lying about is an oil of resizing
    # instead, out of a hundred.
    OILED = 7

    # The item lying about that *item* is, once *rng* has rolled whether it
    # is an oil of resizing.
    #
    # The oil takes the place of a potion or a scroll rather than having a
    # weight of its own, so the floor holds the same number of things in the
    # same places. Only those two classes roll, so the stream moves only for
    # them. The oil keeps the blessing the item rolled.
    def self.oiled(rng : Rng, item : Item) : Item
      return item unless item.kind.item_class.potion? || item.kind.item_class.scroll?
      return item unless rng.rand(100) < OILED

      Item.new ItemKind::ResizingOil, blessing: item.blessing
    end

    # How near a creature armor lies for it to be cut for that creature.
    NEARBY = 8

    # Which table armor lying at *spot* on *ground* rolls its size on.
    #
    # The nearest goblin or orc within `NEARBY` squares decides. A goblin
    # leans it small. An orc is the character's size, so armor near one, and
    # armor with neither near, rolls on `SIZES`.
    def self.sizes_at(ground : Floor, spot : {Int32, Int32})
      nearest = nil.as({Int32, Species}?)

      ground.each_monster do |column, row, creature|
        next unless creature.species.goblin? || creature.species.orc?

        apart = Math.max (column - spot[0]).abs, (row - spot[1]).abs
        next if apart > NEARBY
        next if nearest && nearest[0] <= apart

        nearest = {apart, creature.species}
      end

      nearest.try(&.[1]).try(&.goblin?) ? NEAR_GOBLINS : SIZES
    end

    # One item of any kind, rolled on *rng*.
    #
    # *depth* is the floor it lies on. `Loot` says what waits for a deeper
    # one and how deep its level rolls. `nil` holds nothing back.
    def self.random(rng : Rng, depth : Int32? = nil) : Item
      return make rng, pick(rng, WEIGHTS) unless depth

      make rng, pick(rng, Loot.gated(WEIGHTS, depth)), depth: depth
    end

    # One of *choices*, picked by weight.
    #
    # *choices* is anything that yields a value and a weight. A weight of zero
    # or less is never picked.
    def self.pick(rng : Rng, choices)
      total = choices.sum { |pair| Math.max pair[1], 0 }
      raise ArgumentError.new "nothing to pick from" if total <= 0

      roll = rng.rand total

      choices.each do |value, weight|
        next if weight <= 0
        return value if roll < weight

        roll -= weight
      end

      raise "picked #{roll} of #{total} and fell off the end"
    end
  end
end
