require "../spec_helper"

Spectator.describe Roguelike::Loot do
  alias Condition = Roguelike::Condition
  alias Item = Roguelike::Item
  alias ItemClass = Roguelike::ItemClass
  alias Kind = Roguelike::ItemKind
  alias Loot = Roguelike::Loot
  alias Rng = Roguelike::Rng
  alias Creature = Roguelike::Kind

  # How many creatures of each kind the distribution examples roll.
  ROLLS = 10_000

  # The seed they roll on. A failure names a run somebody can repeat.
  SEED = 20260912_u64

  # Everything *species* comes up with over `ROLLS` creatures.
  #
  # The body armor a kind always wears is left out. It is not a draw, and it
  # would count toward the armor draw.
  def rolled(species : Creature, seed : UInt64 = SEED) : Array(Array(Item))
    rng = Rng.new(seed).derive "loot:#{species}"
    worn = species.garb || Loot::GARBS.has_key?(species) ? 1 : 0

    Array.new(ROLLS) { Loot.for(species, rng)[worn..] }
  end

  describe ".for" do
    it "rolls the same loot twice from the same generator" do
      first = Loot.for Creature::GoblinWarrior, Rng.new(7_u64)
      second = Loot.for Creature::GoblinWarrior, Rng.new(7_u64)

      expect(first).to eq second
    end

    it "gives a creature nothing it should not have" do
      Creature.values.each do |species|
        allowed = Loot.kinds species

        rolled(species).each do |carried|
          carried.each { |item| expect(allowed.includes? item.kind).to be_true }
        end
      end
    end

    # A slime has no hands. It has swallowed things, and it has coins in it.
    it "gives a slime no weapon and no armor" do
      Roguelike::Species::Slime.kinds.each do |slime|
        rolled(slime).each do |carried|
          carried.each do |item|
            expect(item.kind.item_class.melee?).to be_false
            expect(item.kind.item_class.armor?).to be_false
          end
        end
      end
    end

    it "always gives a kind the weapon it carries" do
      Creature.values.each do |creature|
        weapon = creature.weapon
        next unless weapon

        rolled(creature).each do |carried|
          expect(carried.count &.kind.== weapon).to eq 1
        end
      end
    end

    it "arms a goblin scout with a dagger" do
      expect(Creature::GoblinScout.weapon).to eq Kind::Dagger
    end

    it "lights whatever burns" do
      Creature.values.each do |species|
        rolled(species).each do |carried|
          carried.each { |item| expect(item.lit?).to be_true if item.burns? }
        end
      end
    end

    it "never gives a creature two of the same draw" do
      rolled(Creature::Orc).each do |carried|
        weapons = carried.count &.kind.item_class.melee?

        expect(weapons).to be <= 1
      end
    end

    # A curse comes up 5 times in 100. Over `ROLLS` pieces that lands
    # within one of 5 nearly every time. Each creature has a stream of its
    # own, as `Game#equip` gives it.
    it "curses the body armor a kind always wears as often as anything else" do
      [Creature::GoblinWarrior, Creature::GoblinScout, Creature::GoblinSkirmisher].each do |creature|
        root = Rng.new(SEED)
        worn = Array.new(ROLLS) { |which| Loot.for(creature, root.derive("garb:#{creature}:#{which}"), 4).first }
        cursed = worn.count(&.cursed?) * 100.0 / ROLLS

        expect(worn.all?(&.kind.item_class.armor?)).to be_true
        expect(cursed).to be_within(1.0).of(5.0)
        expect(worn.max_of(&.level)).to be <= 3 + 2
      end
    end
  end

  describe "the level of what a monster carries" do
    it "rolls a floor shallower than the floor it lives on" do
      rng = Rng.new(SEED).derive "levels"
      levels = [] of Int32
      2_000.times do
        Loot.for(Creature::Orc, rng, 6).each { |item| levels << item.level if item.kind.sized? && !item.kind.stacks? }
      end

      expect(levels.min).to be >= 4
      expect(levels.max).to be <= 7
      expect(levels.count(5)).to be > levels.size // 2
    end

    it "holds the level at 1 on the first floor" do
      expect(Loot.carried 1).to eq 1
      expect(Loot.carried 6).to eq 5
      expect(Loot.carried nil).to be_nil
    end
  end

  describe "plate armor" do
    it "waits for floor 6" do
      expect(Loot.from Kind::PlateArmor).to eq 6
    end
  end

  describe "the share of healing potions that are minor" do
    # Minor potions as a percentage of every healing potion of either kind
    # that *table* gates to *depth* and rolls *count* times.
    def minor_share(table : Hash(Kind, Int32), depth : Int32, count : Int32 = 20_000) : Float64
      rng = Rng.new(SEED).derive "shares:#{depth}"
      weights = Loot.gated table, depth

      healing = minor = 0
      count.times do
        case Roguelike::Items.pick rng, weights
        when Kind::HealingPotion      then healing += 1
        when Kind::MinorHealingPotion then minor += 1
        end
      end

      minor * 100.0 / (healing + minor)
    end

    it "is about a quarter on floor 1" do
      expect(minor_share Roguelike::Items::WEIGHTS, 1).to be_close 25.0, 2.0
      expect(minor_share Loot::SWALLOWED, 1).to be_close 25.0, 2.0
    end

    it "is about three in a hundred on floor 3" do
      expect(minor_share Roguelike::Items::WEIGHTS, 3).to be_close 3.0, 1.5
      expect(minor_share Loot::SWALLOWED, 3).to be_close 3.0, 1.5
    end

    it "is the same on every floor from 2 down" do
      weights = (2..5).map { |depth| Loot.gated(Roguelike::Items::WEIGHTS, depth)[Kind::MinorHealingPotion] }

      expect(weights.uniq.size).to eq 1
    end

    it "leaves the other weights as they were" do
      gated = Loot.gated Roguelike::Items::WEIGHTS, 1

      expect(gated[Kind::HealingPotion]).to eq Roguelike::Items::WEIGHTS[Kind::HealingPotion]
    end

    it "samples whole items at the depth asked for" do
      rng = Rng.new SEED
      kinds = Array.new(6_000) { Roguelike::Items.random(rng, 1).kind }
      deeper = Array.new(6_000) { Roguelike::Items.random(rng, 3).kind }

      minor = ->(found : Array(Kind)) { found.count(&.minor_healing_potion?).to_f }
      healing = ->(found : Array(Kind)) { found.count(&.healing_potion?).to_f }

      expect(minor.call(kinds) * 100 / (minor.call(kinds) + healing.call(kinds))).to be_close 25.0, 5.0
      expect(minor.call(deeper) * 100 / (minor.call(deeper) + healing.call(deeper))).to be_close 3.0, 3.0
    end
  end

  describe "how often a draw comes up" do
    # How far from the stated chance a share of ten thousand may land.
    #
    # Three points. The standard error of a share of ten thousand is under
    # half a point at any chance, so three is six of them: a table that
    # changed by a point would not fail this, and one that changed by five
    # would.
    TOLERANCE = 3.0

    # What share of *carried* holds a kind from *draw*.
    def share(carried : Array(Array(Item)), kinds : Hash(Kind, Int32)) : Float64
      held = carried.count do |items|
        items.any? { |item| kinds.has_key? item.kind }
      end

      held * 100.0 / carried.size
    end

    it "matches what each species' draws say" do
      Creature.values.each do |species|
        carried = rolled species

        Loot.draws(species).each do |draw|
          expect(share carried, draw.kinds).to be_close draw.chance, TOLERANCE
        end
      end
    end

    it "holds from a second seed" do
      carried = rolled Creature::GoblinWarrior, 99_u64

      Loot.draws(Creature::GoblinWarrior).each do |draw|
        expect(share carried, draw.kinds).to be_close draw.chance, TOLERANCE
      end
    end
  end

  describe "which kind a draw comes up with" do
    # How far from its stated weight a kind's share of one draw may land.
    TOLERANCE = 3.0

    # What share of the items drawn from *kinds* is each kind.
    def shares(carried : Array(Array(Item)), kinds : Hash(Kind, Int32)) : Hash(Kind, Float64)
      found = carried.flatten.select { |item| kinds.has_key? item.kind }

      kinds.keys.to_h do |kind|
        {kind, found.count(&.kind.== kind) * 100.0 / Math.max(found.size, 1)}
      end
    end

    it "matches the weights in the weapon table" do
      found = shares rolled(Creature::Orc), Loot::WEAPONS
      total = Loot::WEAPONS.values.sum

      Loot::WEAPONS.each do |kind, weight|
        expect(found[kind]).to be_close weight * 100.0 / total, TOLERANCE
      end
    end

    it "matches the weights in the armor table" do
      found = shares rolled(Creature::Orc), Loot::ARMOR
      total = Loot::ARMOR.values.sum

      Loot::ARMOR.each do |kind, weight|
        expect(found[kind]).to be_close weight * 100.0 / total, TOLERANCE
      end
    end
  end

  describe "how well made it is" do
    TOLERANCE = 3.0

    # Most of what a monster carries is battered, which is a different table
    # from the one the floor litter rolls on.
    it "matches the condition table" do
      made = rolled(Creature::Orc).flatten.select &.kind.sized?
      total = Loot::CONDITIONS.sum { |pair| pair[1] }

      Loot::CONDITIONS.each do |condition, weight|
        share = made.count(&.condition.== condition) * 100.0 / made.size

        expect(share).to be_close weight * 100.0 / total, TOLERANCE
      end
    end

    it "leans further toward damaged than what is lying about the floor" do
      carried = Loot::CONDITIONS.to_h
      littered = Roguelike::Items::CONDITIONS.to_h

      expect(carried[Condition::Damaged]).to be > littered[Condition::Damaged]
    end
  end

  # What each kind carries, written out.
  #
  # Every number the tables hold is in here: how often each draw comes up and
  # what share of it each kind takes. A change to any of them shows as a diff
  # rather than as a spec nobody can read.
  describe "drawn" do
    def table : Array(String)
      lines = [] of String

      Creature.values.each do |species|
        carried = rolled species
        lines << "#{species.label} over #{ROLLS} of them"

        Loot.draws(species).each do |draw|
          held = carried.count { |items| items.any? { |item| draw.kinds.has_key? item.kind } }
          lines << "  %5.1f%% of the time (%d%% stated)" % [
            held * 100.0 / carried.size, draw.chance,
          ]

          found = carried.flatten.select { |item| draw.kinds.has_key? item.kind }
          draw.kinds.each_key do |kind|
            taken = found.count &.kind.== kind
            lines << "    %-16s %5.1f%%" % [
              kind.label, taken * 100.0 / Math.max(found.size, 1),
            ]
          end
        end
      end

      lines
    end

    it "rolls what it rolled last time" do
      drawn = table.join "\n"

      expect(drawn).to eq Fixture.expected("loot/tables.txt", drawn)
    end
  end
end
