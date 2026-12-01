# Prints the character on first arrival at each floor of recorded bot runs.
#
#     crystal run --release script/par-character.cr -- REC/seed-*.jsonl > arrivals.jsonl
#
# Each file is a replay that `play.py --record` wrote. Its actions are played
# again on this build, so the build must be the one that recorded them. Each
# time the character first sets foot on a floor, one JSON line is printed:
# the seed, the floor, the turn, the level, the hit points at full health,
# the attributes, every worn piece and every readied weapon as saved, and the
# combat figures this build gives them.
#
# `script/combat-matrix.cr` reads the lines to build the par character.
require "../src/roguelike"

include Roguelike

# The figures one attack carries, for the line.
def attack_figures(json : JSON::Builder, offense : Offense, swing : Int32) : Nil
  json.object do
    json.field "accuracy", offense.accuracy.value
    json.field "low", offense.damage.low.value
    json.field "high", offense.damage.high.value
    json.field "crit", offense.crit.value
    json.field "multiplier", offense.crit_multiplier.value
    json.field "lucky", offense.lucky.value
    json.field "penetration", offense.penetration.value
    json.field "swing", swing
  end
end

# One line for the character in *game* on arrival.
def arrival(seed : UInt64, game : Game) : String
  player = game.player
  JSON.build do |json|
    json.object do
      json.field "seed", seed
      json.field "floor", game.depth
      json.field "turn", game.turn
      json.field "level", player.level
      json.field "max_hit_points", player.max_hit_points.value
      json.field "attributes", player.worn_attributes
      json.field "worn" do
        json.object do
          player.worn.each { |(slot, item)| json.field slot.to_s, item }
          player.wielded.try { |item| json.field "Melee", item }
          player.ranged_weapon.try { |item| json.field "Ranged", item }
          player.quivered.try { |item| json.field "Quiver", item }
        end
      end
      weapon = player.wielded
      json.field "melee" do
        held = weapon if weapon && Player.swung?(weapon)
        attack_figures json, player.offense, player.swing(held)
      end
      json.field "stopgap", weapon.try(&.stopgap.value) || 0
      ranged = player.ranged_weapon
      ammunition = player.quivered
      if ranged && ammunition
        json.field "ranged" do
          attack_figures json, player.shot(ranged, ammunition), ranged.kind.swing
        end
        json.field "ranged_stopgap", ranged.stopgap.value
      end
      defense = player.defense
      json.field "defense" do
        json.object do
          json.field "ac", defense.ac.value
          json.field "base_ac", player.base_ac.value
          json.field "dr", defense.dr.value
          json.field "dodge", defense.dodge.value
          json.field "parry", defense.parry.value
          json.field "deflect", defense.deflect.value
        end
      end
    end
  end
end

# Only every this many checkpoints is compared. A fingerprint costs more
# than the actions between two checkpoints.
CHECK_EVERY = 20

ARGV.each do |path|
  read = Replay::Reading.read path, fingerprints: false
  checks = 0
  read.records.reject! { |record| record.is_a?(Replay::Check) && !((checks += 1) % CHECK_EVERY).zero? }
  cursor = Replay::PlaybackCursor.new read, Replay::Verifier.rebuild(read.header)
  seed = read.header.seed
  deepest = 0

  loop do
    game = cursor.game
    if game.depth > deepest
      deepest = game.depth
      puts arrival(seed, game)
    end
    step = cursor.advance
    break unless step

    if failure = step.failure
      STDERR.puts "#{path}: turn #{failure.turn}: #{failure.problem}"
      break
    end
  end
  STDOUT.flush
end
