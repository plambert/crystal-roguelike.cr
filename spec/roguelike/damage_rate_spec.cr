require "../spec_helper"

Spectator.describe "what a fighter does in a turn" do
  alias Combat = Roguelike::Combat
  alias Dice = Roguelike::Dice
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Player = Roguelike::Player
  alias Slot = Roguelike::Slot

  # A character of plain scores holding *weapon* and wearing *armor*.
  def fighter(weapon : Kind?, armor : Array(Kind) = [] of Kind) : Player
    player = Player.new "room", 0, 0
    ([weapon].compact + armor).each do |kind|
      item = Item.new kind, blessing_known: true
      letter = player.inventory.add(item) || raise "pack full"
      player.equipment.put(Slot.for(item) || raise("no slot"), letter)
    end
    player
  end

  alias Chance = Roguelike::Chance
  alias Defense = Roguelike::Defense
  alias Fixed = Roguelike::Fixed
  alias Offense = Roguelike::Offense
  alias Ratio = Roguelike::Ratio
  alias Reach = Roguelike::Reach
  alias Span = Roguelike::Span

  # An attack at *accuracy* for *low* to *high* hundredths.
  def attack(accuracy : Int32, low : Int32 = 300, high : Int32 = 300,
             crit : Int32 = 0, multiplier : Int32 = 15_000,
             reach : Reach = Reach::Melee) : Offense
    Offense.new Fixed.new(accuracy), Span.new(Fixed.new(low), Fixed.new(high)),
      crit: Chance.new(crit), crit_multiplier: Ratio.new(multiplier),
      lucky: Chance.new(100), reach: reach
  end

  describe "the chance to land" do
    it "is the hit chance plus a lucky roll on what misses" do
      expect(Combat.land_chance(attack(1_000), Defense.new(ac: Fixed.new(600))).value).to eq 6_288
    end

    it "takes dodge and parry off a blow" do
      defense = Defense.new ac: Fixed.new(600), dodge: Chance.new(1_000), parry: Chance.new(1_000)

      expect(Combat.land_chance(attack(1_000), defense).value).to eq 5_112
    end

    it "takes deflect and not parry off a missile" do
      defense = Defense.new ac: Fixed.new(600), parry: Chance.new(5_000), deflect: Chance.new(1_000)
      missile = attack 1_000, reach: Reach::Missile

      expect(Combat.land_chance(missile, defense)).to eq Combat.land_chance(attack(1_000), Defense.new(ac: Fixed.new(600), parry: Chance.new(1_000)))
    end
  end

  describe "the damage of an attack" do
    it "is the chance to land times the mean of the span" do
      offense = attack 1_000, 200, 400
      defense = Defense.new ac: Fixed.new(600)

      expect(Combat.mean_damage(offense, defense).value).to eq (6_288 * 300 + 5_000) // 10_000
    end

    it "counts crits at their multiplier" do
      offense = attack 1_000, crit: 5_000, multiplier: 20_000
      defense = Defense.new ac: Fixed.new(600)

      expect(Combat.mean_damage(offense, defense).value).to eq (6_288 * 450 + 5_000) // 10_000
    end

    # The rolled soak table in the plan, at DR 2.0.
    it "soaks a blow as the rolled soak does on average" do
      defense = Defense.new ac: Fixed.new(1), dr: Fixed.whole(2)
      land = Combat.land_chance(attack(1_000_000), defense).value

      {100 => 20, 300 => 109, 500 => 300, 700 => 500}.each do |blow, through|
        offense = attack 1_000_000, blow, blow
        expect(Combat.mean_damage(offense, defense).value).to eq (land * through + 5_000) // 10_000
      end
    end
  end

  describe "the rate" do
    it "is the damage of an attack over its cost in turns" do
      offense = attack 1_000, 200, 400
      defense = Defense.new ac: Fixed.new(600)
      each = Combat.mean_damage(offense, defense).value

      expect(Combat.per_turn(offense, defense, 75).value).to eq (each * 100 * 2 + 75) // 150
    end

    it "gives a short sword in leather armor its rate against the reference" do
      player = fighter Kind::ShortSword, [Kind::LeatherArmor]

      expect(player.swing).to eq 100
      expect(player.per_turn Combat.reference(1)).to eq Combat.per_turn(player.offense, Combat.reference(1), 100)
    end

    it "pays for chain mail and a shield in the rate" do
      player = fighter Kind::Mace, [Kind::ChainMail, Kind::Shield]

      expect(player.swing).to eq 145
      expect(player.per_turn Combat.reference(1)).to eq Combat.per_turn(player.offense, Combat.reference(1), 145)
    end

    it "rates a weapon in the pack as if it were in the hand" do
      player = fighter Kind::Dagger, [Kind::ChainMail]
      sword = Item.new Kind::LongSword

      expect(player.per_turn Combat.reference(1), sword).to eq fighter(Kind::LongSword, [Kind::ChainMail]).per_turn(Combat.reference(1))
    end
  end
end
