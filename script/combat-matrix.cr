# Prints how each kind fights the par character on its first floor.
#
#     crystal run script/combat-matrix.cr
#     crystal run script/combat-matrix.cr -- par
#     crystal run script/combat-matrix.cr -- solve
#     crystal run script/combat-matrix.cr -- plan
#
# Every figure is closed form, from `Combat.land_chance` and
# `Combat.mean_damage`, so it runs in a moment and draws no numbers. Each row
# puts the d20 figures of the build before the combat revamp beside the
# figures of this build.
#
# The par character is the median character on arrival at each floor, from
# 400 baseline bot runs. Under the d20 its gear was a dagger and leather
# armor, with enchantments that gave the median aim, damage bonus and armor
# class. Its gear now is the same dagger and leather armor at item level
# `item_level`, quality 0, plain. A kind carries its average kit: the weapon
# and the garb it always has, a short sword when it is armed half the time
# or more, plain condition, at `item_level` as well.
#
# Columns, each way: the chance to land, the mean damage of one attack,
# damage per turn, and the turns it takes to kill. "you" is the character
# attacking the kind, and "it" is the kind attacking the character.
#
# `par` prints the par character's accuracy and AC by floor, under the d20
# and now. `solve` prints, for each kind, the accuracy and AC that give each
# side the mean damage per attack it had under the d20, crits and DR
# included, so the turns to kill match. An accuracy
# goes no lower than what brings the kind and its weapon to
# `Combat::LEAST_ACCURACY`. A kind held there lands more often than under
# the d20, so `solve` also prints the damage factor, in basis points, that
# brings its mean damage per attack back down. `plan` prints
# how the example kinds in the plan would land against the par character.
require "../src/roguelike"

include Roguelike

# The par character on arrival at a floor.
record Par, level : Int32, armor : Int32, aim : Int32, bonus : Int32, hit_points : Int32

PAR = {
   1 => Par.new(1, 2, 0, 0, 12),
   2 => Par.new(5, 8, 2, 1, 28),
   3 => Par.new(7, 9, 3, 2, 36),
   4 => Par.new(7, 12, 3, 2, 36),
   5 => Par.new(8, 13, 3, 2, 40),
   6 => Par.new(9, 14, 4, 3, 44),
   7 => Par.new(10, 14, 4, 3, 48),
   8 => Par.new(11, 18, 4, 3, 52),
   9 => Par.new(11, 19, 4, 3, 52),
  10 => Par.new(12, 20, 4, 3, 56),
  11 => Par.new(12, 20, 3, 3, 56),
}

# The item level of the par kit and a kind's average kit on *floor*, which
# is the floor itself.
def item_level(floor : Int32) : Int32
  floor
end

# A kind's d20 numbers in its average kit, before the revamp.
record Old, to_hit : Int32, armor_class : Int32, damage : String

OLD = {
  Kind::WhiteSlime       => Old.new(-3, 0, "1d4-1"),
  Kind::BlueSlime        => Old.new(-3, 0, "1d4-1"),
  Kind::RedSlime         => Old.new(-3, 0, "1d8-1"),
  Kind::GreenSlime       => Old.new(-3, 0, "2d6-1"),
  Kind::GoblinScout      => Old.new(2, 2, "1d4-1"),
  Kind::GoblinWarrior    => Old.new(1, 3, "1d6+1"),
  Kind::GoblinShaman     => Old.new(0, 1, "1d3-2"),
  Kind::Orc              => Old.new(0, 4, "1d6+2"),
  Kind::OrcArcher        => Old.new(2, 5, "1d6+1"),
  Kind::Ant              => Old.new(0, 2, "1d3"),
  Kind::Jelly            => Old.new(-2, 0, "1d6"),
  Kind::Rat              => Old.new(1, 1, "1d3-2"),
  Kind::GiantRat         => Old.new(1, 2, "1d4-1"),
  Kind::Wolf             => Old.new(2, 3, "1d4"),
  Kind::Werewolf         => Old.new(2, 6, "2d4+2"),
  Kind::Bear             => Old.new(-1, 2, "2d6+4"),
  Kind::Boar             => Old.new(0, 3, "1d6+1"),
  Kind::GiantSnake       => Old.new(1, 4, "1d8+2"),
  Kind::Skeleton         => Old.new(0, 3, "1d6"),
  Kind::Zombie           => Old.new(-2, 0, "1d8+2"),
  Kind::Imp              => Old.new(3, 6, "1d4-1"),
  Kind::GelatinousCube   => Old.new(-2, 0, "2d6+2"),
  Kind::StoneGolem       => Old.new(0, 6, "2d8+4"),
  Kind::IronGolem        => Old.new(0, 8, "2d8+5"),
  Kind::OrcWarlord       => Old.new(1, 12, "1d8+4"),
  Kind::GoblinSkirmisher => Old.new(2, 2, "1d4"),
}

# The par character for *floor*, kitted out.
def character(floor : Int32) : Player
  par = PAR[floor]
  level = item_level floor
  player = Player.new "par", 0, 0, level: par.level
  weapon = Item.new floor == 1 ? ItemKind::ShortSword : ItemKind::Dagger, level: level
  armor = Item.new ItemKind::LeatherArmor, level: level

  {weapon => Slot::Melee, armor => Slot::Body}.each do |item, slot|
    letter = player.inventory.add item
    player.equipment.put slot, letter if letter
  end
  player
end

# A creature of *kind* in its average kit on *floor*.
def creature(kind : Kind, floor : Int32) : Monster
  level = item_level floor
  monster = Monster.new kind, 0, 0, "matrix"
  kit = [] of Item
  weapon = kind.weapon || (kind.armed >= 50 ? ItemKind::ShortSword : nil)
  kit << Item.new(weapon, level: level) if weapon
  kind.garb.try { |garb| kit << Item.new(garb, size: kind.size, level: level) }
  kit << Item.new(ItemKind::LeatherArmor, size: kind.size, level: level) if Loot::GARBS[kind]?
  if kind.orc_warlord?
    kit << Item.new(ItemKind::ChainMail, size: kind.size, level: level)
    kit << Item.new(ItemKind::Shield, size: kind.size, level: level)
  end
  monster.outfit kit
  monster
end

# The d20 weapon dice of the par character on *floor*.
def old_dice(floor : Int32) : Dice
  floor == 1 ? ItemKind::ShortSword.damage : ItemKind::Dagger.damage.with_bonus(PAR[floor].bonus)
end

# The par character's accuracy under the d20 build's stand-in, from level
# and aim.
def old_accuracy(floor : Int32) : Fixed
  par = PAR[floor]
  Combat::BASE_ACCURACY + Combat::LEVEL_ACCURACY * (par.level - 1) + Fixed.whole(par.aim)
end

# The par character's AC under the d20 build's stand-in, from level and
# armor points.
def old_ac(floor : Int32) : Fixed
  par = PAR[floor]
  Combat::BASE_AC + Combat::LEVEL_AC * (par.level - 1) + Fixed.whole(par.armor)
end

# The value in `low..high`, in steps of ten hundredths, at which *figure*
# comes closest to *target*. *figure* rises with the value.
def closest(target : Float64, low : Int32, high : Int32, & : Int32 -> Float64) : Int32
  (low // 10..high // 10).min_by { |step| (yield(step * 10) - target).abs } * 10
end

# The first floor of *kind*.
def first_floor(kind : Kind) : Int32
  Math.min kind.depths.begin, PAR.keys.max
end

# The d20 chance that the par character lands on *kind*, and that *kind*
# lands on it.
def old_lands(kind : Kind) : {Float64, Float64}
  par = PAR[first_floor kind]
  old = OLD[kind]
  {faces(par.aim, old.armor_class), faces(old.to_hit, par.armor)}
end

# The share of d20 faces that land with *bonus* on armor class *against*.
def faces(bonus : Int32, against : Int32) : Float64
  (1..Combat::SIDES).count { |roll| Combat.lands? roll, bonus, against } / Combat::SIDES
end

# The mean of *dice*, never below `Combat::LEAST`.
def mean(dice : Dice) : Float64
  Combat::Bridge.mean(dice).value / 100.0
end

# One side's figures: land chance, mean damage per attack, per turn, and
# turns to kill *health*.
def side(land : Float64, each : Float64, per_turn : Float64, health : Float64) : String
  turns = per_turn > 0 ? health / per_turn : Float64::INFINITY
  "%5.1f%% %5.2f %5.2f %6.1f" % {land * 100, each, per_turn, turns}
end

# What *kind*'s own accuracy, AC and damage factor would be, solved against the par
# character on its first floor.
def solve(kind : Kind) : {Fixed, Fixed, Ratio}
  floor = first_floor kind
  player = character floor
  monster = creature kind, floor
  you, it = old_lands kind

  offense = player.offense
  defense = monster.defense
  gear_ac = defense.ac - kind.facts.ac
  wanted = you * mean(old_dice(floor))
  ac = closest(-wanted, 0, 300_000) do |value|
    -Combat.mean_damage(offense, defense.copy_with(ac: gear_ac + Fixed.new(value))).value / 100.0
  end

  attack = monster.offense
  guard = player.defense
  weapon = monster.wielded
  gear_hit = weapon && Player.swung?(weapon) ? weapon.to_hit : Fixed::ZERO
  increased = Combat.dexterity_accuracy monster.attributes.dexterity
  wanted = it * mean(Dice.parse(OLD[kind].damage))
  least = Math.max Combat::LEAST_ACCURACY.value - gear_hit.value, 0
  accuracy = closest(wanted, least, 10_000) do |value|
    sharper = attack.copy_with(accuracy: Combat.accuracy(gear_hit + Fixed.new(value), increased))
    Combat.mean_damage(sharper, guard).value / 100.0
  end

  damage = kind.facts.damage
  if accuracy == least
    sharper = attack.copy_with(accuracy: Combat.accuracy(gear_hit + Fixed.new(accuracy), increased))
    span = sharper.damage
    share = closest(wanted, 0, Ratio::SCALE * 2) do |value|
      scale = Ratio.new value
      lighter = sharper.copy_with(damage: Span.new(span.low * scale, span.high * scale, span.spread))
      Combat.mean_damage(lighter, guard).value / 100.0
    end
    damage = Ratio.new (damage.value.to_i64 * share // Ratio::SCALE).to_i32
  end

  {Fixed.new(accuracy), Fixed.new(ac), damage}
end

# The plan's example kinds: accuracy, AC, DR, dodge and parry.
PLAN = {
  Kind::WhiteSlime       => {700, 300, 0, 0, 0},
  Kind::Rat              => {900, 600, 0, 1_000, 0},
  Kind::GoblinSkirmisher => {1_000, 500, 0, 1_500, 0},
  Kind::Orc              => {1_300, 700, 0, 0, 0},
  Kind::Skeleton         => {1_200, 700, 100, 0, 800},
  Kind::Imp              => {1_500, 900, 0, 3_000, 0},
  Kind::GelatinousCube   => {1_600, 100, 0, 0, 0},
  Kind::IronGolem        => {2_200, 800, 600, 0, 0},
}

kinds = Kind.values.sort_by! { |kind| {kind.depths.begin, kind.to_s} }

case ARGV[0]?
when "par"
  puts "fl  lvl | d20 acc    AC | now acc    AC  dodge | item level"
  PAR.each do |floor, par|
    player = character floor
    defense = player.defense
    puts "%2d  %3d | %7s %5s | %7s %5s %6s | %d" % {floor, par.level, old_accuracy(floor),
                                                    old_ac(floor), player.offense.accuracy,
                                                    defense.ac, defense.dodge, item_level(floor)}
  end
  exit
when "solve"
  puts "kind             fl  acc now  acc new |  AC now   AC new | dmg now dmg new | member"
  kinds.each do |kind|
    accuracy, ac, damage = solve kind
    puts "%-16s %2d %8s %8s | %7s %8s | %7d %7d | %s" % {kind.label, first_floor(kind),
                                                         kind.facts.accuracy, accuracy, kind.facts.ac,
                                                         ac, kind.facts.damage.value, damage.value, kind}
  end
  exit
when "plan"
  puts "kind             fl | d20 you  plan you | d20 it  plan it"
  PLAN.each do |kind, (accuracy, ac, dr, dodge, parry)|
    floor = first_floor kind
    player = character floor
    monster = creature kind, floor
    you, it = old_lands kind
    defense = monster.defense
    gear_ac = defense.ac - kind.facts.ac
    planned = defense.copy_with(ac: gear_ac + Fixed.new(ac), dr: Fixed.new(dr),
      dodge: Chance.stack([Chance.new(dodge)]), parry: Chance.stack([Chance.new(parry)]))
    weapon = monster.wielded
    gear_hit = weapon && Player.swung?(weapon) ? weapon.to_hit : Fixed::ZERO
    increased = Combat.dexterity_accuracy monster.attributes.dexterity
    attack = monster.offense.copy_with(accuracy: Combat.accuracy(gear_hit + Fixed.new(accuracy), increased))
    puts "%-16s %2d | %6.1f%% %8s | %5.1f%% %8s" % {kind.label, floor, you * 100,
                                                    Combat.land_chance(player.offense, planned),
                                                    it * 100, Combat.land_chance(attack, player.defense)}
  end
  exit
end

puts "kind              fl  | you: land  each  /turn  turns | it: land  each  /turn  turns"
kinds.each do |kind|
  floor = first_floor kind
  par = PAR[floor]
  player = character floor
  monster = creature kind, floor
  old = OLD[kind]
  health = kind.hit_points.value / 100.0
  mine = Costs::TURN / player.swing
  theirs = kind.speed / monster.swing

  you = faces(par.aim, old.armor_class)
  yours = mean(old_dice(floor))
  it = faces(old.to_hit, par.armor)
  its = mean(Dice.parse(old.damage))
  puts "%-16s %2d old | %s | %s" % {kind.label, floor,
                                    side(you, you * yours, you * yours * mine, health),
                                    side(it, it * its, it * its * theirs, par.hit_points.to_f)}

  offense = player.offense
  defense = monster.defense
  land = Combat.land_chance(offense, defense).value / 10_000.0
  each = Combat.mean_damage(offense, defense).value / 100.0
  against = Combat.land_chance(monster.offense, player.defense).value / 10_000.0
  taken = Combat.mean_damage(monster.offense, player.defense).value / 100.0
  puts "%-16s %2d new | %s | %s" % {"", floor,
                                    side(land, each, each * mine, health),
                                    side(against, taken, taken * theirs, par.hit_points.to_f)}
end
