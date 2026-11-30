# Prints the rebalance matrix: every kind on every floor of its range against
# the par character, under a set of trial constants.
#
#     crystal run --release script/rebalance-matrix.cr -- ARRIVALS MODE [options]
#
# ARRIVALS is what `script/par-character.cr` printed for a set of recorded
# bot runs. The par character on a floor is built from the characters that
# arrived there. Its level, hit points and attributes are the medians. Each
# slot that at least half of them filled holds the kind most of them had
# there, at the median item level of that slot, quality 0, plain and
# uncursed, with no affix.
#
# A kind carries its average kit, as in `script/combat-matrix.cr`: the
# weapon and garb it always has, a short sword when it is armed half the
# time or more, at the floor's item level.
#
# Modes:
#
# * `par` prints the par character by floor, and beside it the medians of
#   the characters that arrived, under the trial constants.
# * `matrix` prints, for every kind and floor, the chance to land and the
#   damage per turn each way, the turns to kill and the turns to die.
# * `summary` prints, for every kind, the turns to kill and to die on its
#   first floor and three floors below it.
# * `floors` prints, for every floor, the par character's accuracy, AC and
#   damage per turn, and the mean turns to kill and to die over the kinds
#   that live there. Armed kinds are averaged apart.
# * `shots` prints, for every floor, the par character's melee beside a
#   shot from a plain bow and a plain sling at the median launcher level,
#   raw and against the kinds that live there.
# * `solve` prints, for every kind, the accuracy and AC that put its turns
#   to kill and to die on its first floor at the middle of its role's band.
#   Where that would push a chance to land outside `Tuning.you_land` or
#   `Tuning.it_land`, or accuracy past `MOST_ACCURACY`, the figure stops at the
#   edge and the kind's hit points or damage are scaled instead.
#
# Every figure is closed form, from `Combat.land_chance` and
# `Combat.mean_damage`. The character's side is melee. A kind that shoots
# also has its shot shown in `matrix`, and its turns to die are from the
# better of its blow and its shot.
#
# Options change the trial constants. Nothing in the game changes.
require "option_parser"
require "../src/roguelike"

include Roguelike

# The trial constants.
module Tuning
  # Whether the stage 6 stand-ins are in place: `Item::STOPGAP`, each kind's
  # damage factor, and the iron golem's DR of 3.0.
  class_property? stand_ins = true

  # How much of the rise in `PAR` a base line follows, in basis points.
  class_property base_share = Item::BASE_SHARE

  # The share a weapon's span and a launcher's draw follow instead, if set.
  class_property span_share : Int32? = nil

  # The par table.
  class_property par : Array(Int32) = Item::PAR.dup

  # The character's accuracy and AC for each level after the first.
  class_property level_accuracy : Fixed = Combat::LEVEL_ACCURACY
  class_property level_ac : Fixed = Combat::LEVEL_AC

  # The character's increased damage for each level after the first, in
  # basis points.
  class_property level_damage = 0

  # Whether the level damage term applies to shots as well as blows.
  class_property? level_damage_shots = false

  # Each launcher's draw at level 1, in basis points, that replaces its
  # kind's.
  class_property draws = {} of ItemKind => Int32

  # The chances to land each way that `solve` keeps a kind inside, the
  # character's on it and its on the character. Past either end it scales
  # the kind's hit points, or its damage, instead.
  class_property you_land = 0.40..0.85
  class_property it_land = 0.15..0.70

  # Each kind's numbers that replace its own.
  class_property kinds = {} of Kind => Override
end

# The numbers of a kind that replace its own. `nil` keeps the kind's.
record Override,
  accuracy : Fixed? = nil,
  ac : Fixed? = nil,
  dr : Fixed? = nil,
  dodge : Chance? = nil,
  parry : Chance? = nil,
  attack : Span? = nil,
  health : Span? = nil,
  damage : Ratio? = nil

module Roguelike
  class Item
    def self.par(level : Int32) : Int32
      table = Tuning.par
      table[(level - 1).clamp(0, table.size - 1)]
    end

    def scaled(line : Fixed) : Fixed
      sized line, Tuning.base_share
    end

    # *line* sized by level with *share* of the rise in `PAR`, and by
    # quality and condition.
    def sized(line : Fixed, share : Int32) : Fixed
      scale = Ratio::SCALE.to_i64
      growth = scale + FixedPoint.divide((Item.par(@level) - scale) * share, scale)
      made = scale + FixedPoint.divide_signed(@quality.value.to_i64 * QUALITY_SWING, scale)
      worth = line.clamp_positive.value.to_i64 * growth * made * @condition.factor.value

      Fixed.new FixedPoint.divide(worth, scale * scale * scale).to_i32
    end

    def span : Span?
      found = @kind.facts.span
      return unless found

      share = Tuning.span_share || Tuning.base_share
      change = Ratio.new Math.max(Ratio::SCALE + affixed(AffixStat::Damage), 0)
      Span.new sized(found.low, share) * change, sized(found.high, share) * change, found.spread
    end

    def draw : Ratio
      base = Tuning.draws[@kind]? || @kind.facts.draw.value
      Ratio.new sized(Fixed.new(base), Tuning.span_share || Tuning.base_share).value
    end

    def stopgap : Fixed
      return Fixed::ZERO unless Tuning.stand_ins?

      found = @kind.item_class
      return Fixed::ZERO unless found.melee? || found.ranged_weapon?

      Fixed.whole STOPGAP[(@level - 1).clamp(0, STOPGAP.size - 1)]
    end
  end

  class Player
    def base_accuracy : Fixed
      Combat::BASE_ACCURACY + Tuning.level_accuracy * (@level - 1)
    end

    def base_ac : Fixed
      Combat::BASE_AC + Tuning.level_ac * (@level - 1)
    end

    def shot_damage(weapon : Item, ammunition : Item) : Span
      found = previous_def
      return found unless Tuning.level_damage_shots?

      change = Ratio.new Ratio::SCALE + Tuning.level_damage * (@level - 1)
      Span.new found.low * change, found.high * change, found.spread
    end

    def melee_span(held : Item? = wielded) : Span
      found = previous_def
      change = Ratio.new Ratio::SCALE + Tuning.level_damage * (@level - 1)
      Span.new found.low * change, found.high * change, found.spread
    end
  end

  enum Kind
    def facts : KindFacts
      found = Kinds::FACTS[self]
      unless Tuning.stand_ins?
        found = found.copy_with(damage: Ratio::ONE)
        found = found.copy_with(dr: Fixed.whole(6)) if iron_golem?
      end
      override = Tuning.kinds[self]?
      return found unless override

      found.copy_with(
        accuracy: override.accuracy || found.accuracy,
        ac: override.ac || found.ac,
        dr: override.dr || found.dr,
        dodge: override.dodge || found.dodge,
        parry: override.parry || found.parry,
        attack: override.attack || found.attack,
        health: override.health || found.health,
        damage: override.damage || found.damage)
    end
  end
end

# The plan's example kinds: accuracy, AC, DR, dodge and parry, with the
# plan's own hit points for the golem.
PLAN = {
  Kind::WhiteSlime       => Override.new(Fixed.new(700), Fixed.new(300), Fixed::ZERO, Chance.new(0), Chance.new(0)),
  Kind::Rat              => Override.new(Fixed.new(900), Fixed.new(600), Fixed::ZERO, Chance.new(1_000), Chance.new(0)),
  Kind::GoblinSkirmisher => Override.new(Fixed.new(1_000), Fixed.new(500), Fixed::ZERO, Chance.new(1_500), Chance.new(0)),
  Kind::Orc              => Override.new(Fixed.new(1_300), Fixed.new(700), Fixed::ZERO, Chance.new(0), Chance.new(0)),
  Kind::Skeleton         => Override.new(Fixed.new(1_200), Fixed.new(700), Fixed.new(100), Chance.new(0), Chance.new(800)),
  Kind::Imp              => Override.new(Fixed.new(1_500), Fixed.new(900), Fixed::ZERO, Chance.new(3_000), Chance.new(0)),
  Kind::GelatinousCube   => Override.new(Fixed.new(1_600), Fixed.new(100), Fixed::ZERO, Chance.new(0), Chance.new(0)),
  Kind::IronGolem        => Override.new(Fixed.new(2_200), Fixed.new(800), Fixed.new(600), Chance.new(0), Chance.new(0)),
}

# One character on arrival at a floor, as `script/par-character.cr` printed
# it.
class Arrival
  include JSON::Serializable

  getter seed : UInt64
  getter floor : Int32
  getter level : Int32
  getter max_hit_points : Int32
  getter attributes : Attributes
  getter worn : Hash(String, JSON::Any)

  # The character, kitted out as it arrived.
  def player : Player
    player = Player.new "arrival", 0, 0, attributes: @attributes, level: @level
    @worn.each do |slot, item|
      equip player, Slot.parse(slot), Item.from_json(item.to_json)
    end
    player
  end
end

# Puts *item* in *slot* of *player*.
def equip(player : Player, slot : Slot, item : Item) : Nil
  letter = player.inventory.add item
  player.equipment.put slot, letter if letter
end

# The middle value of *values*, the lower of the two middle ones for an even
# count.
def median(values : Array(Int32)) : Int32
  sorted = values.sort
  sorted[(sorted.size - 1) // 2]
end

# :ditto:
def median(values : Array(Float64)) : Float64
  sorted = values.sort
  sorted[(sorted.size - 1) // 2]
end

# A character's melee damage per turn before its target's defenses: the
# mean of its span, with crits, over its swing.
def raw_dps(player : Player) : Float64
  offense = player.offense
  crits = 1 + offense.crit.value / 10_000.0 * (offense.crit_multiplier.value / 10_000.0 - 1)
  offense.damage.mean.value / 100.0 * crits * Costs::TURN / player.swing
end

# What the arrivals on one floor have, as medians: accuracy and raw damage
# per turn, and each defense.
record Medians, accuracy : Fixed, dps : Float64, ac : Fixed, dr : Fixed, dodge : Chance,
  parry : Chance, deflect : Chance

# The par character for one floor: a level, hit points, attributes, a plain
# kit, and the medians of the arrivals.
#
# The kit gives the swing, the crit lines and the shape of the span. The
# accuracy, the defenses and the raw damage per turn are the medians, since
# the plain kit leaves out quality and affixes.
record Par, floor : Int32, count : Int32, level : Int32, hit_points : Float64,
  attributes : Attributes, kit : Array({Slot, ItemKind, Int32}), medians : Medians do
  # The character in the plain kit.
  def player : Player
    player = Player.new "par", 0, 0, attributes: attributes, level: level
    kit.each { |(slot, kind, item_level)| equip player, slot, Item.new(kind, level: item_level) }
    player
  end

  # Its melee blow, at the median accuracy and damage.
  def offense(player : Player) : Offense
    found = player.offense
    ratio = Ratio.new (medians.dps / raw_dps(player) * Ratio::SCALE).round.to_i
    span = found.damage
    found.copy_with accuracy: medians.accuracy,
      damage: Span.new(span.low * ratio, span.high * ratio, span.spread)
  end

  # Its defense, at the medians.
  def defense(player : Player) : Defense
    player.defense.copy_with ac: medians.ac, dr: medians.dr, dodge: medians.dodge,
      parry: medians.parry, deflect: medians.deflect
  end
end

# The medians of the characters in *here*.
def medians(here : Array(Arrival)) : Medians
  players = here.map &.player
  defenses = players.map &.defense
  Medians.new Fixed.new(median(players.map &.offense.accuracy.value)),
    median(players.map { |player| raw_dps player }),
    Fixed.new(median(defenses.map &.ac.value)), Fixed.new(median(defenses.map &.dr.value)),
    Chance.new(median(defenses.map &.dodge.value)), Chance.new(median(defenses.map &.parry.value)),
    Chance.new(median(defenses.map &.deflect.value))
end

# The par character for each floor, from *arrivals*.
def pars(arrivals : Array(Arrival)) : Hash(Int32, Par)
  found = {} of Int32 => Par
  arrivals.group_by(&.floor).each do |floor, here|
    attributes = Attributes.new(
      strength: median(here.map &.attributes.strength),
      dexterity: median(here.map &.attributes.dexterity),
      constitution: median(here.map &.attributes.constitution))
    kit = [] of {Slot, ItemKind, Int32}
    Slot.values.each do |slot|
      next if slot.quiver?

      held = here.compact_map { |one| one.worn[slot.to_s]? }
      next if held.size * 2 < here.size

      kinds = held.map { |item| ItemKind.parse(item["kind"].as_s.camelcase) }
      kind = kinds.tally.max_by(&.[1])[0]
      levels = held.select { |item| ItemKind.parse(item["kind"].as_s.camelcase) == kind }
        .map { |item| item["level"]?.try(&.as_i) || 1 }
      kit << {slot, kind, median(levels)}
    end
    ranged = kit.find { |(slot, _, _)| slot.ranged? }
    if ranged
      ammunition = ranged[1] == ItemKind::Bow ? ItemKind::Arrow : ItemKind::Stone
      kit << {Slot::Quiver, ammunition, 1}
    end
    found[floor] = Par.new floor, here.size, median(here.map &.level),
      median(here.map &.max_hit_points.to_f) / 100, attributes, kit, medians(here)
  end
  found
end

# A creature of *kind* in its average kit on *floor*.
def creature(kind : Kind, floor : Int32) : Monster
  monster = Monster.new kind, 0, 0, "matrix"
  kit = [] of Item
  weapon = kind.weapon || (kind.armed >= 50 ? ItemKind::ShortSword : nil)
  kit << Item.new(weapon, level: floor) if weapon
  kind.garb.try { |garb| kit << Item.new(garb, size: kind.size, level: floor) }
  kit << Item.new(ItemKind::LeatherArmor, size: kind.size, level: floor) if Loot::GARBS[kind]?
  if kind.orc_warlord?
    kit << Item.new(ItemKind::ChainMail, size: kind.size, level: floor)
    kit << Item.new(ItemKind::Shield, size: kind.size, level: floor)
  end
  monster.outfit kit
  monster
end

# The figures of one fight between the par character and one creature.
record Fight, you_land : Float64, you_dps : Float64, it_land : Float64, it_dps : Float64,
  kill : Float64, die : Float64, shot_land : Float64? = nil, shot_dps : Float64? = nil,
  aim_land : Float64? = nil, aim_dps : Float64? = nil

# How *kind* on *floor* fights *par*.
def fight(kind : Kind, floor : Int32, par : Par) : Fight
  player = par.player
  monster = creature kind, floor
  mine = Costs::TURN / player.swing
  theirs = kind.speed / monster.swing
  you = par.offense player
  guard = monster.defense
  it = monster.offense
  shield = par.defense player

  you_dps = Combat.mean_damage(you, guard).value / 100.0 * mine
  it_dps = Combat.mean_damage(it, shield).value / 100.0 * theirs
  shot_land = shot_dps = nil
  kind.ranged_weapon.try do |launcher|
    ammunition = launcher == ItemKind::Bow ? ItemKind::Arrow : ItemKind::Stone
    shot = monster.shot Item.new(launcher, level: floor), Item.new(ammunition)
    shot_land = Combat.land_chance(shot, shield).value / 10_000.0
    shot_dps = Combat.mean_damage(shot, shield).value / 100.0 * kind.speed / Costs::TURN
  end

  aim_land = aim_dps = nil
  launcher = player.ranged_weapon
  ammunition = player.quivered
  if launcher && ammunition
    shot = player.shot launcher, ammunition
    aim_land = Combat.land_chance(shot, guard).value / 10_000.0
    aim_dps = Combat.mean_damage(shot, guard).value / 100.0 * Costs::TURN / Costs.loose(launcher)
  end

  threat = Math.max it_dps, shot_dps || 0.0
  Fight.new Combat.land_chance(you, guard).value / 10_000.0, you_dps,
    Combat.land_chance(it, shield).value / 10_000.0, it_dps,
    kind.hit_points.value / 100.0 / you_dps, par.hit_points / threat, shot_land, shot_dps,
    aim_land, aim_dps
end

# The roles a kind can have. Each sets a band for the turns to kill one on
# its first floor, and the share of the par character's hit points one
# encounter with it should cost there.
enum Role
  Fodder
  Skirmisher
  Bruiser
  Shooter
  Elite
  Boss

  # The turns to kill, low and high, and the share of hit points.
  def bands : {Float64, Float64, Float64}
    case self
    in .fodder?     then {1.5, 3.0, 0.10}
    in .skirmisher? then {2.5, 4.5, 0.20}
    in .shooter?    then {3.0, 5.0, 0.20}
    in .bruiser?    then {4.0, 7.0, 0.30}
    in .elite?      then {8.0, 14.0, 0.45}
    in .boss?       then {25.0, 40.0, 0.80}
    end
  end
end

# How many of a kind fight the character at once, on average, from 400
# stage 4 bot runs: creatures of one kind that attacked or were attacked
# within ten turns of each other.
GROUPS = {
  Kind::Ant              => 3.66,
  Kind::Werewolf         => 2.85,
  Kind::Rat              => 2.01,
  Kind::Wolf             => 1.97,
  Kind::Orc              => 1.77,
  Kind::GiantRat         => 1.58,
  Kind::GreenSlime       => 1.55,
  Kind::GoblinWarrior    => 1.53,
  Kind::GoblinShaman     => 1.49,
  Kind::OrcArcher        => 1.46,
  Kind::Boar             => 1.45,
  Kind::RedSlime         => 1.39,
  Kind::Zombie           => 1.31,
  Kind::Skeleton         => 1.30,
  Kind::WhiteSlime       => 1.25,
  Kind::GoblinSkirmisher => 1.20,
  Kind::BlueSlime        => 1.17,
}

# The band for turns to kill one of *kind* on its first floor, and for
# turns to die to one.
#
# A group of *n* fought one at a time costs `n × (n + 1) / 2` times what
# one costs, since every member hits until its turn to die comes. The
# turns to die that make one encounter cost the role's share are
# `kill × n × (n + 1) / 2 / share`, at the middle of the kill band. The die
# band runs from 0.8 to 1.25 times that.
def bands(kind : Kind) : {Float64, Float64, Float64, Float64}
  low, high, share = ROLES[kind].bands
  group = GROUPS[kind]? || 1.0
  die = (low + high) / 2 * group * (group + 1) / 2 / share
  {low, high, die * 0.8, die * 1.25}
end

ROLES = {
  Kind::WhiteSlime       => Role::Fodder,
  Kind::BlueSlime        => Role::Fodder,
  Kind::RedSlime         => Role::Fodder,
  Kind::GreenSlime       => Role::Fodder,
  Kind::Jelly            => Role::Fodder,
  Kind::Rat              => Role::Fodder,
  Kind::Ant              => Role::Fodder,
  Kind::GoblinShaman     => Role::Fodder,
  Kind::GiantRat         => Role::Skirmisher,
  Kind::GoblinSkirmisher => Role::Skirmisher,
  Kind::GoblinWarrior    => Role::Skirmisher,
  Kind::Wolf             => Role::Skirmisher,
  Kind::Boar             => Role::Skirmisher,
  Kind::Imp              => Role::Skirmisher,
  Kind::GoblinScout      => Role::Shooter,
  Kind::OrcArcher        => Role::Shooter,
  Kind::Orc              => Role::Bruiser,
  Kind::Skeleton         => Role::Bruiser,
  Kind::Zombie           => Role::Bruiser,
  Kind::GiantSnake       => Role::Bruiser,
  Kind::Bear             => Role::Bruiser,
  Kind::Werewolf         => Role::Bruiser,
  Kind::GelatinousCube   => Role::Bruiser,
  Kind::StoneGolem       => Role::Elite,
  Kind::IronGolem        => Role::Elite,
  Kind::OrcWarlord       => Role::Boss,
}

# The floors *kind* is shown on: its range, no deeper than the deepest par.
def floors(kind : Kind, pars : Hash(Int32, Par)) : Array(Int32)
  deepest = pars.keys.max
  (kind.depths.begin..Math.min(kind.depths.end, deepest)).to_a.select { |floor| pars[floor]? }
end

# The value in `low..high`, in steps of ten hundredths, at which *figure*
# comes closest to *target*.
def closest(target : Float64, low : Int32, high : Int32, & : Int32 -> Float64) : Int32
  (low // 10..high // 10).min_by { |step| (yield(step * 10) - target).abs } * 10
end

# The highest AC and accuracy `solve` tries.
MOST_AC       = 6_000
MOST_ACCURACY = 4_000

# A band mark: below, inside or above.
def mark(value : Float64, low : Float64, high : Float64) : String
  return "<" if value < low
  return ">" if value > high

  " "
end

# *health* times *scale* basis points.
def grown(health : Span, scale : Int32) : Span
  ratio = Ratio.new scale
  Span.new health.low * ratio, health.high * ratio, health.spread
end

# Reads `kind accuracy ac [dr dodge parry hp damage]` lines, in display
# units, as overrides. `hp` multiplies the kind's hit points and `damage`
# its blows. A `-` keeps the kind's
# own value.
def candidates(path : String) : Hash(Kind, Override)
  found = {} of Kind => Override
  File.each_line path do |line|
    line = line.split('#').first.strip
    next if line.empty?

    words = line.split
    kind = Kind.parse words[0]
    number = ->(index : Int32) { words[index]?.try { |word| word == "-" ? nil : (word.to_f * 100).round.to_i } }
    found[kind] = Override.new(
      accuracy: number.call(1).try { |value| Fixed.new value },
      ac: number.call(2).try { |value| Fixed.new value },
      dr: number.call(3).try { |value| Fixed.new value },
      dodge: number.call(4).try { |value| Chance.new value },
      parry: number.call(5).try { |value| Chance.new value },
      health: number.call(6).try { |value| grown(kind.facts.health, value * 100) },
      damage: number.call(7).try { |value| Ratio.new value * 100 })
  end
  found
end

kinds = Kind.values.sort_by! { |kind| {kind.depths.begin, kind.to_s} }
plan_only = false

parser = OptionParser.new do |options|
  options.banner = "usage: rebalance-matrix ARRIVALS MODE [options]"
  options.on("--bare", "Remove the stage 6 stand-ins") { Tuning.stand_ins = false }
  options.on("--plan", "Use the plan's kind values, and show only those kinds") do
    Tuning.kinds.merge! PLAN
    plan_only = true
  end
  options.on("--kinds FILE", "Kind values from FILE") { |path| Tuning.kinds.merge! candidates(path) }
  options.on("--share N", "Base share, in basis points") { |value| Tuning.base_share = value.to_i }
  options.on("--span-share N", "Share for spans and draws") { |value| Tuning.span_share = value.to_i }
  options.on("--par LIST", "The par table, comma separated basis points") do |value|
    Tuning.par = value.split(',').map(&.to_i)
  end
  options.on("--level-accuracy N", "Accuracy per level, display units") do |value|
    Tuning.level_accuracy = Fixed.new (value.to_f * 100).round.to_i
  end
  options.on("--level-damage-shots", "Apply the level damage term to shots too") do
    Tuning.level_damage_shots = true
  end
  options.on("--draw KIND=N", "A launcher's draw at level 1, basis points") do |value|
    name, number = value.split('=')
    Tuning.draws[ItemKind.parse(name)] = number.to_i
  end
  options.on("--level-damage N", "Increased damage per level, basis points") do |value|
    Tuning.level_damage = value.to_i
  end
  options.on("--it-land LOW,HIGH", "Range for a kind's chance to land in solve") do |value|
    low, high = value.split(',').map(&.to_f)
    Tuning.it_land = low..high
  end
  options.on("--you-land LOW,HIGH", "Range for the character's chance to land in solve") do |value|
    low, high = value.split(',').map(&.to_f)
    Tuning.you_land = low..high
  end
  options.on("--level-ac N", "AC per level, display units") do |value|
    Tuning.level_ac = Fixed.new (value.to_f * 100).round.to_i
  end
end
parser.parse

path = ARGV[0]? || abort parser.to_s
mode = ARGV[1]? || "matrix"
arrivals = File.read_lines(path).reject(&.blank?).map { |line| Arrival.from_json line }
pars = pars arrivals
kinds.select! { |kind| PLAN.has_key? kind } if plan_only

case mode
when "par"
  puts "The par character: medians of the arrivals, then the plain kit that gives its swing and crit."
  puts "fl   n lvl    hp |  acc    AC   DR  dodge  parry deflect   dps | plain acc    AC   dps | shot acc   dps | kit"
  pars.keys.sort!.each do |floor|
    par = pars[floor]
    middle = par.medians
    player = par.player
    shots = arrivals.select(&.floor.== floor).compact_map do |arrival|
      one = arrival.player
      launcher = one.ranged_weapon
      ammunition = one.quivered
      next unless launcher && ammunition

      shot = one.shot launcher, ammunition
      {shot.accuracy.value, shot.damage.mean.value / 100.0 * Costs::TURN / Costs.loose(launcher)}
    end
    shot = shots.size * 2 >= par.count ? "%8.1f %5.2f" % {median(shots.map &.[0]) / 100.0, median(shots.map &.[1])} : " " * 14
    kit = par.kit.reject(&.[0].quiver?).map { |(_, kind, level)| "#{kind.to_s.underscore} #{level}" }.join(", ")
    puts "%2d %3d %3d %5.1f | %4.1f %5.1f %4.1f %5.1f%% %5.1f%% %6.1f%% %5.2f | %9.1f %5.1f %5.2f | %s | %s" %
         {floor, par.count, par.level, par.hit_points, middle.accuracy.value / 100.0, middle.ac.value / 100.0,
          middle.dr.value / 100.0, middle.dodge.value / 100.0, middle.parry.value / 100.0,
          middle.deflect.value / 100.0, middle.dps, player.offense.accuracy.value / 100.0,
          player.defense.ac.value / 100.0, raw_dps(player), shot, kit}
  end
when "matrix"
  puts "kind             fl | you land   dps  kill | it land   dps   die | your shot  dps | its shot  dps"
  kinds.each do |kind|
    floors(kind, pars).each do |floor|
      one = fight kind, floor, pars[floor]
      aim = (aimed = one.aim_land) ? "| %7.1f%% %5.2f " % {aimed * 100, one.aim_dps} : "|" + " " * 15
      shot = (shooting = one.shot_land) ? "| %6.1f%% %5.2f" % {shooting * 100, one.shot_dps} : ""
      puts "%-16s %2d | %7.1f%% %5.2f %5.1f | %6.1f%% %5.2f %5.1f %s%s" %
           {kind.label, floor, one.you_land * 100, one.you_dps, one.kill, one.it_land * 100,
            one.it_dps, one.die, aim, shot}
    end
  end
when "summary"
  puts "Turns to kill and to die on the first floor and three floors below it, with the role's band."
  puts "kind             role       fl |  kill  band       die  band     | fl+3  kill  die  | ×kill ×die"
  kinds.each do |kind|
    range = floors kind, pars
    next if range.empty?

    role = ROLES[kind]
    kill_low, kill_high, die_low, die_high = bands kind
    first = fight kind, range.first, pars[range.first]
    deeper = range.first + 3
    later = pars[deeper]? && range.includes?(deeper) ? fight(kind, deeper, pars[deeper]) : nil
    after = later ? "| %4d %5.1f %5.1f | %5.2f %4.2f" % {deeper, later.kill, later.die,
                                                         later.kill / first.kill, later.die / first.die} : "|"
    puts "%-16s %-10s %2d | %5.1f%s %4.1f-%-4.1f %5.1f%s %4.0f-%-4.0f %s" %
         {kind.label, role.to_s.downcase, range.first, first.kill,
          mark(first.kill, kill_low, kill_high), kill_low, kill_high, first.die,
          mark(first.die, die_low, die_high), die_low, die_high, after}
  end
when "floors"
  puts "fl | acc    AC  raw dps | kinds  kill   die | armed  kill   die  its dps"
  pars.keys.sort!.each do |floor|
    par = pars[floor]
    player = par.player
    offense = player.offense
    raw = offense.damage.mean.value / 100.0 * Costs::TURN / player.swing
    here = kinds.select(&.depths.includes?(floor))
    fights = here.map { |kind| {kind, fight(kind, floor, par)} }
    armed = fights.select { |(kind, _)| kind.weapon || kind.armed >= 50 }
    mean = ->(list : Array({Kind, Fight}), pick : Fight -> Float64) do
      list.empty? ? Float64::NAN : list.sum { |(_, one)| pick.call(one) } / list.size
    end
    puts "%2d | %4.1f %5.1f %6.2f | %5d %5.1f %5.1f | %5d %5.1f %5.1f %6.2f" %
         {floor, offense.accuracy.value / 100.0, player.defense.ac.value / 100.0, raw,
          fights.size, mean.call(fights, ->(one : Fight) { one.kill }), mean.call(fights, ->(one : Fight) { one.die }),
          armed.size, mean.call(armed, ->(one : Fight) { one.kill }), mean.call(armed, ->(one : Fight) { one.die }),
          mean.call(armed, ->(one : Fight) { one.it_dps })}
  end
when "shots"
  puts "Par's melee and its shot from a plain bow or sling at the median launcher level, by floor."
  puts "raw: damage per turn before defenses. vs kinds: the mean over the kinds on the floor of the"
  puts "chance to land and the damage per turn. ratio: shot over melee, damage per turn against kinds."
  puts "fl | melee raw  land   dps | launcher lvl  acc   raw  land   dps ratio"
  pars.keys.sort!.each do |floor|
    par = pars[floor]
    here = kinds.select(&.depths.includes?(floor))
    next if here.empty?

    player = par.player
    mine = Costs::TURN / player.swing
    blow = par.offense player
    lands = here.map { |kind| Combat.land_chance(blow, creature(kind, floor).defense).value / 10_000.0 }
    dps = here.map { |kind| Combat.mean_damage(blow, creature(kind, floor).defense).value / 100.0 * mine }
    melee = dps.sum / dps.size
    puts "%2d | %9.2f %4.0f%% %5.2f |" % {floor, par.medians.dps, lands.sum / lands.size * 100, melee}
    {ItemKind::Bow, ItemKind::Sling}.each do |launcher|
      levels = arrivals.select(&.floor.== floor).compact_map do |arrival|
        held = arrival.worn["Ranged"]?
        held["level"]?.try(&.as_i) if held && held["kind"].as_s == launcher.to_s.underscore
      end
      levels = arrivals.select(&.floor.== floor).compact_map { |one| one.worn["Ranged"]?.try(&.["level"]?.try(&.as_i)) } if levels.empty?
      level = levels.empty? ? 1 : median(levels)
      ammunition = launcher.bow? ? ItemKind::Arrow : ItemKind::Stone
      bow = Item.new launcher, level: level
      shot = player.shot bow, Item.new(ammunition)
      shot = shot.copy_with accuracy: shot.accuracy + (par.medians.accuracy - player.offense.accuracy)
      rate = Costs::TURN / Costs.loose(bow)
      crits = 1 + shot.crit.value / 10_000.0 * (shot.crit_multiplier.value / 10_000.0 - 1)
      raw = shot.damage.mean.value / 100.0 * crits * rate
      lands = here.map { |kind| Combat.land_chance(shot, creature(kind, floor).defense).value / 10_000.0 }
      dps = here.map { |kind| Combat.mean_damage(shot, creature(kind, floor).defense).value / 100.0 * rate }
      mean = dps.sum / dps.size
      puts "   |                       | %-8s %3d %4.1f %5.2f %4.0f%% %5.2f %5.2f" %
           {launcher.to_s.downcase, level, shot.accuracy.value / 100.0, raw, lands.sum / lands.size * 100,
            mean, mean / melee}
    end
  end
when "solve"
  puts "kind             fl | accuracy    AC  hp × dmg × | kill   die | land you  it | member"
  kinds.each do |kind|
    range = floors kind, pars
    next if range.empty?

    floor = range.first
    par = pars[floor]
    kill_low, kill_high, die_low, die_high = bands kind
    kill = (kill_low + kill_high) / 2
    die = (die_low * die_high) ** 0.5
    kept = Tuning.kinds[kind]? || Override.new

    try = ->(change : Override) do
      Tuning.kinds[kind] = change
      fight kind, floor, par
    end

    ac = closest(-kill, 0, MOST_AC) { |value| -try.call(kept.copy_with(ac: Fixed.new(value))).kill }
    land = try.call(kept.copy_with(ac: Fixed.new(ac))).you_land
    scale = Ratio::SCALE
    unless Tuning.you_land.includes?(land)
      wanted = land.clamp(Tuning.you_land.begin, Tuning.you_land.end)
      ac = closest(-wanted, 0, MOST_AC) { |value| -try.call(kept.copy_with(ac: Fixed.new(value))).you_land }
      health = kept.health || kind.facts.health
      scale = closest(kill, 500, 40_000) do |value|
        try.call(kept.copy_with(ac: Fixed.new(ac), health: grown(health, value))).kill
      end
      kept = kept.copy_with(health: grown(health, scale))
    end
    kept = kept.copy_with(ac: Fixed.new(ac))

    accuracy = closest(-die, 100, MOST_ACCURACY) { |value| -try.call(kept.copy_with(accuracy: Fixed.new(value))).die }
    land = try.call(kept.copy_with(accuracy: Fixed.new(accuracy))).it_land
    unless Tuning.it_land.includes?(land)
      wanted = land.clamp(Tuning.it_land.begin, Tuning.it_land.end)
      accuracy = closest(wanted, 100, MOST_ACCURACY) { |value| try.call(kept.copy_with(accuracy: Fixed.new(value))).it_land }
    end
    damage = kept.damage || Ratio::ONE
    off = try.call(kept.copy_with(accuracy: Fixed.new(accuracy))).die
    if (off - die).abs > die * 0.05
      found = closest(-die, 500, 40_000) do |value|
        -try.call(kept.copy_with(accuracy: Fixed.new(accuracy), damage: Ratio.new(value))).die
      end
      damage = Ratio.new found
    end
    kept = kept.copy_with(accuracy: Fixed.new(accuracy), damage: damage)
    Tuning.kinds[kind] = kept
    one = fight kind, floor, par
    puts "%-16s %2d | %8.1f %5.1f %4.2f  %4.2f | %4.1f %5.1f | %7.1f%% %5.1f%% | %s" %
         {kind.label, floor, accuracy / 100.0, ac / 100.0, scale / 10_000.0, damage.value / 10_000.0,
          one.kill, one.die, one.you_land * 100,
          one.it_land * 100, kind}
  end
else
  abort parser.to_s
end
