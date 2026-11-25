# Prints how each kind fights the par character on its first floor.
#
#     crystal run script/combat-matrix.cr
#
# Every figure is closed form, from `Combat.land_chance` and
# `Combat.mean_damage`, so it runs in a moment and draws no numbers. Each row
# puts the d20 figures of the build before the combat revamp beside the
# figures of this build.
#
# The par character is the median character on arrival at each floor, from
# 400 baseline bot runs. Its gear is a dagger and leather armor, with
# enchantments that give the median aim, damage bonus and armor class. A
# kind carries its average kit: the weapon and the garb it always has, a
# short sword when it is armed half the time or more, and plain condition.
#
# Columns, each way: the chance to land, the mean damage of one attack,
# damage per turn, and the turns it takes to kill. "you" is the character
# attacking the kind, and "it" is the kind attacking the character.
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
  player = Player.new "par", 0, 0, level: par.level
  weapon = floor == 1 ? Item.new(ItemKind::ShortSword) : Item.new(ItemKind::Dagger, par.bonus)
  weapon = Item.new(ItemKind::Dagger, par.bonus, blessing: Blessing::Blessed) if par.aim > par.bonus
  armor = Item.new ItemKind::LeatherArmor, par.armor - ItemKind::LeatherArmor.armor

  {weapon => Slot::Melee, armor => Slot::Body}.each do |item, slot|
    letter = player.inventory.add item
    player.equipment.put slot, letter if letter
  end
  player
end

# A creature of *kind* in its average kit.
def creature(kind : Kind) : Monster
  monster = Monster.new kind, 0, 0, "matrix"
  kit = [] of Item
  weapon = kind.weapon || (kind.armed >= 50 ? ItemKind::ShortSword : nil)
  kit << Item.new(weapon) if weapon
  kind.garb.try { |garb| kit << Item.new(garb, size: kind.size) }
  kit << Item.new(ItemKind::LeatherArmor, size: kind.size) if Loot::GARBS[kind]?
  if kind.orc_warlord?
    kit << Item.new(ItemKind::ChainMail, size: kind.size)
    kit << Item.new(ItemKind::Shield, size: kind.size)
  end
  monster.outfit kit
  monster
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

puts "kind              fl  | you: land  each  /turn  turns | it: land  each  /turn  turns"
Kind.values.sort_by! { |kind| {kind.depths.begin, kind.to_s} }.each do |kind|
  floor = Math.min kind.depths.begin, PAR.keys.max
  par = PAR[floor]
  player = character floor
  monster = creature kind
  old = OLD[kind]
  health = kind.hit_points.value / 100.0
  mine = Costs::TURN / player.swing
  theirs = kind.speed / monster.swing

  you = faces(par.aim, old.armor_class)
  yours = mean(player.damage)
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
