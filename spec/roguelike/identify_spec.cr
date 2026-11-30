require "../spec_helper"

# A weapon or a piece of armor hides its rolled stats and hidden affixes
# until use or a scroll identifies it.
Spectator.describe "identification" do
  alias Affix = Roguelike::Affix
  alias AffixKind = Roguelike::AffixKind
  alias Appraisal = Roguelike::Appraisal
  alias Awareness = Roguelike::Awareness
  alias Detail = Roguelike::Ui::Detail
  alias Event = Roguelike::Event
  alias Floor = Roguelike::Floor
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias ItemKind = Roguelike::ItemKind
  alias Items = Roguelike::Items
  alias Kind = Roguelike::Kind
  alias Lore = Roguelike::Lore
  alias Monster = Roguelike::Monster
  alias Observation = Roguelike::Observation
  alias Player = Roguelike::Player
  alias Ratio = Roguelike::Ratio
  alias Slot = Roguelike::Slot
  alias World = Roguelike::World

  SEED = 20261129_u64

  # An unidentified item of *kind* that *uses* uses identify, carrying
  # *affixes* rolled at the middle of their range.
  def unmeasured(kind : ItemKind, *affixes, uses : Int32 = 3,
                 level : Int32 = 1) : Item
    Item.new kind, level: level, uses_to_know: uses,
      affixes: affixes.to_a.map { |affix| Affix.new(affix.as(AffixKind), Ratio.new(5_000)) }
  end

  # A lit room with the character at 2,1 and *creature* beside them at 3,1,
  # hunting them. *wielded* and *worn* go on the character. *id* names the
  # floor, and "floor-5" puts it at depth 5.
  def beside(creature : Monster, wielded : Item? = nil, worn : Item? = nil,
             id : String = "room") : Game
    floor = Floor.parse id, ["#######", "#.<...#", "#######"].join('\n')
    floor.ambient = 1
    floor.place creature
    floor.band(creature.band).try &.awareness=(Awareness::Hunting)

    player = Player.new(id, 2, 1, hit_points: hp(5_000))
    wielded.try do |item|
      letter = player.inventory.add item
      player.equipment.put Slot::Melee, letter if letter
    end
    worn.try do |item|
      letter = player.inventory.add item
      player.equipment.put Slot::Body, letter if letter
    end
    Game.new World.new(SEED, {id => floor}), player
  end

  # A creature of *kind* that cannot die of a few blows.
  def sturdy(kind : Kind) : Monster
    Monster.new kind, 3, 1, "band-one", hit_points: hp(5_000), max_hit_points: hp(5_000)
  end

  # A goblin with *sword* at 10,1 and an orc in *mail* at 11,1, hunting each
  # other on a lit floor. *apart* puts the character in a room of their own
  # behind a wall, where they see neither.
  def brawlers(sword : Item, mail : Item, apart : Bool = false) : {Game, Monster, Monster}
    lines = if apart
              ["##############", "#<.#..........#", "#..#..........#", "##############"]
            else
              ["##############", "#<............#", "#.............#", "##############"]
            end
    floor = Floor.parse "brawl", lines.join('\n')
    floor.ambient = 1
    goblin = Monster.new Kind::GoblinWarrior, 10, 1, "goblins", hit_points: hp(5_000),
      max_hit_points: hp(5_000)
    orc = Monster.new Kind::Orc, 11, 1, "orcs", hit_points: hp(5_000), max_hit_points: hp(5_000)
    goblin.outfit [sword]
    orc.outfit [mail]
    floor.place goblin
    floor.place orc
    {goblin => orc, orc => goblin}.each do |creature, foe|
      band = floor.band(creature.band) || raise "#{creature.label} has no band"
      band.knowledge(floor.id).saw Roguelike::Knowledge.creature(foe.id), *foe.at, 0
      band.awareness = Awareness::Hunting
    end

    player = Player.new floor.id, 1, 1, hit_points: hp(5_000)
    game = Game.new World.new(SEED, {floor.id => floor}), player
    game.enroll
    {game, goblin, orc}
  end

  # Every event of *type* in *game*'s last turn.
  def all(game : Game, type : T.class) : Array(T) forall T
    game.events.compact_map { |event| event.as?(T) }
  end

  describe "an item" do
    it "comes from Items.make unidentified when it has rolled stats" do
      rng = Roguelike::Rng.new SEED
      swords = Array.new(200) { Items.make rng, ItemKind::LongSword, depth: 3 }

      expect(swords.none? &.identified?).to be_true
      expect(swords.map(&.uses_to_know).uniq!.sort!).to eq (3..10).to_a
    end

    it "comes from Items.make identified when it stacks or has no stats" do
      rng = Roguelike::Rng.new SEED

      expect(Items.make(rng, ItemKind::Arrow, depth: 3).identified?).to be_true
      expect(Items.make(rng, ItemKind::HealingPotion, depth: 3).identified?).to be_true
    end

    it "is identified when it is made by hand" do
      expect(Item.new(ItemKind::LongSword).identified?).to be_true
    end

    it "is identified by its last use and not before" do
      sword = unmeasured ItemKind::LongSword, uses: 3

      expect(sword.use).to be_false
      expect(sword.use).to be_false
      expect(sword.use).to be_true
      expect(sword.identified?).to be_true
      expect(sword.use).to be_false
    end

    it "keeps its count of uses through a split and a save" do
      sword = unmeasured ItemKind::LongSword, uses: 5
      sword.use
      sword.use

      again = Item.from_json sword.copy.to_json

      expect(again.identified?).to be_false
      expect(again.uses).to eq 2
      expect(again.uses_to_know).to eq 5
    end

    it "seems an average one of its kind until it is identified" do
      sword = unmeasured ItemKind::LongSword, AffixKind::Heavy, AffixKind::Piercing, level: 6
      seeming = sword.seeming 3

      expect(seeming.affixes).to be_empty
      expect(seeming.level).to eq 3
      expect(seeming.quality).to eq Ratio::ZERO
      expect(seeming.identified?).to be_true

      sword.identify
      expect(sword.seeming 3).to be sword
    end
  end

  describe "the name" do
    it "shows only the obvious affixes before identification" do
      lore = Lore.new

      expect(lore.name unmeasured(ItemKind::LongSword, AffixKind::Keen, AffixKind::Piercing))
        .to eq "a long sword"
      expect(lore.name unmeasured(ItemKind::LongSword, AffixKind::Heavy, AffixKind::Piercing))
        .to eq "a heavy long sword"
    end

    it "shows every affix once identified, and on the screen a run ends with" do
      sword = unmeasured ItemKind::LongSword, AffixKind::Keen, AffixKind::Piercing

      expect(Lore.new.revealed.name sword).to eq "a keen long sword of piercing"
      sword.identify
      expect(Lore.new.name sword).to eq "a keen long sword of piercing"
    end
  end

  describe "the detail pane" do
    it "leaves out the numbers of an unidentified weapon" do
      game = beside sturdy(Kind::Orc)
      lines = Detail.about game, unmeasured(ItemKind::LongSword, AffixKind::Keen)

      expect(lines.none? &.starts_with?("to hit")).to be_true
      expect(lines.none? &.starts_with?("damage")).to be_true
      expect(lines.none? &.includes?("dps")).to be_true
      expect(lines.none? &.includes?("keen")).to be_true
      expect(lines).to contain "swing slow (120)"
      expect(lines).to contain Detail::UNMEASURED
    end

    it "says in words what an obvious affix does" do
      game = beside sturdy(Kind::Orc)
      lines = Detail.about game, unmeasured(ItemKind::Shield, AffixKind::Spiked)

      expect(lines.first).to eq "a spiked shield"
      expect(lines).to contain "its spikes hurt an attacker it parries (spiked)"
      expect(lines.none? &.starts_with?("AC")).to be_true
    end
  end

  describe "comparing gear" do
    it "cannot tell whether an unidentified piece is better" do
      player = Player.new("room", 1, 1)

      expect(Appraisal.better? unmeasured(ItemKind::ChainMail), player, Lore.new).to be_nil
      expect(Appraisal.better? Item.new(ItemKind::ChainMail), player, Lore.new).to be_true
    end
  end

  describe "by use" do
    it "counts every attack on the character toward their armor" do
      armor = unmeasured ItemKind::LeatherArmor, uses: 4
      game = beside sturdy(Kind::GoblinScout), worn: armor
      attacks = 0

      until armor.identified? || attacks > 50
        game.perform Roguelike::Action::Wait.new
        attacks += all(game, Event::Attack).count &.target.nil?
      end

      expect(attacks).to eq 4
      expect(game.log.lines.any? &.starts_with?("You have the measure of the leather armor.")).to be_true
    end

    it "counts a blow of the character's weapon only when it lands" do
      sword = unmeasured ItemKind::LongSword, uses: 6
      orc = sturdy Kind::Orc
      game = beside orc, wielded: sword
      swing = Roguelike::Action::MeleeAttack.new(orc.at)
      landed = 0
      missed = 0

      until sword.identified? || landed + missed > 200
        game.perform swing
        all(game, Event::Attack).select(&.attacker.nil?).each do |attack|
          attack.hit? ? (landed += 1) : (missed += 1)
        end
      end

      expect(landed).to eq 6
      expect(missed).to be > 0
      expect(all(game, Event::Measured).map &.item).to eq [sword.id]
    end

    it "identifies a creature's armor and names it with the line" do
      orc = sturdy Kind::Orc
      mail = unmeasured ItemKind::ChainMail, AffixKind::Sturdy, uses: 3
      orc.outfit [mail]
      game = beside orc
      swing = Roguelike::Action::MeleeAttack.new(orc.at)

      3.times { game.perform swing }

      expect(mail.identified?).to be_true
      expect(all(game, Event::Measured).map &.holder).to eq [orc.id]
      expect(game.log.lines.any? &.includes?("You have the measure of the orc's chain mail. " \
                                             "It is sturdy chain mail (AC ")).to be_true
    end
  end

  describe "by watching a brawl" do
    it "counts the attacker's landed blows and every attack on the defender's armor" do
      sword = unmeasured ItemKind::ShortSword, uses: 10
      mail = unmeasured ItemKind::ChainMail, uses: 10
      game, goblin, orc = brawlers sword, mail
      landed = 0
      missed = 0
      at_orc = 0

      40.times do
        break if landed >= 6 || at_orc >= 8

        game.perform Roguelike::Action::Wait.new
        all(game, Event::Attack).each do |attack|
          next unless attack.attacker == goblin.id

          attack.hit? ? (landed += 1) : (missed += 1)
          at_orc += 1 if attack.target == orc.id
        end
      end

      expect(at_orc).to be > 0
      expect(landed).to be > 0
      expect(sword.identified?).to be_false
      expect(mail.identified?).to be_false
      expect(sword.uses).to eq landed
      expect(mail.uses).to eq at_orc
      expect(missed).to be > 0
    end

    it "counts nothing the character does not see" do
      sword = unmeasured ItemKind::ShortSword, uses: 3
      mail = unmeasured ItemKind::ChainMail, uses: 3
      game, goblin, orc = brawlers sword, mail, apart: true

      40.times { game.perform Roguelike::Action::Wait.new }

      expect(goblin.hit_points < goblin.max_hit_points || orc.hit_points < orc.max_hit_points)
        .to be_true
      expect(sword.uses).to eq 0
      expect(mail.uses).to eq 0
      expect(sword.identified? || mail.identified?).to be_false
    end

    it "says when the character has watched a creature's armor become identified" do
      sword = unmeasured ItemKind::ShortSword, uses: 10
      mail = unmeasured ItemKind::ChainMail, uses: 3
      game, _goblin, orc = brawlers sword, mail
      measured = [] of Event::Measured

      40.times do
        break if mail.identified?

        game.perform Roguelike::Action::Wait.new
        measured.concat all(game, Event::Measured)
      end

      expect(mail.identified?).to be_true
      expect(measured.map { |event| {event.item, event.holder} }).to contain({mail.id, orc.id})
      expect(game.log.lines.any? &.starts_with?("You have the measure of the orc's chain mail."))
        .to be_true
    end
  end

  describe "a scroll of identify" do
    it "counts an unidentified weapon as something left to learn, and identifies it" do
      sword = unmeasured ItemKind::LongSword, AffixKind::Keen
      game = beside sturdy(Kind::Orc)
      sword_letter = game.player.inventory.add(sword).as(Char)
      scroll = Item.new(ItemKind::IdentifyScroll, blessing_known: true)
      scroll_letter = game.player.inventory.add(scroll).as(Char)
      game.lore.learn ItemKind::IdentifyScroll

      expect(game.identifiable(scroll_letter).map &.[0]).to eq [sword_letter]

      game.read scroll_letter, sword_letter

      expect(sword.identified?).to be_true
      expect(game.log.lines.any? &.includes?("It is an uncursed keen long sword (")).to be_true
    end
  end

  describe "what the character is shown" do
    it "counts unidentified armor as an average piece for the floor, and marks the AC" do
      mail = unmeasured ItemKind::ChainMail, AffixKind::Sturdy, level: 9
      game = beside sturdy(Kind::Orc), worn: mail, id: "floor-5"
      player = game.player
      average = Item.new(ItemKind::ChainMail, level: 5).ac(Player::SIZE)

      expect(game.depth).to eq 5
      expect(average).to be > Item.new(ItemKind::ChainMail).ac(Player::SIZE)
      expect(player.armor_class(seeming: 5)).to eq average.rounded
      expect(player.armor_class).to be > average.rounded
      expect(Roguelike::Ui::CharacterPane.armor_class player, game.depth)
        .to eq "~#{player.base_ac + average}"
      expect(Observation::Character.of(player, game.depth).ac).to eq player.defense(5).ac
      expect(Observation.of(game).player.ac).to eq player.defense(5).ac
    end

    it "counts an unidentified weapon in hand as an average one for the floor" do
      sword = unmeasured ItemKind::LongSword, AffixKind::True, level: 9
      orc = sturdy Kind::Orc
      game = beside orc, wielded: sword, id: "floor-5"
      player = game.player
      average = Item.new ItemKind::LongSword, level: 5

      expect(average.to_hit).not_to eq Item.new(ItemKind::LongSword).to_hit
      expect(player.to_hit(seeming: 5)).to eq player.to_hit(average)
      expect(Observation.of(game).player.accuracy).to eq player.offense(average).accuracy
      expect(Roguelike::Odds.of(game, orc).lands)
        .to eq Roguelike::Combat.land_chance(player.offense(average), orc.defense(5))
    end

    it "gives the bot no stats of an unidentified item" do
      mail = unmeasured ItemKind::ChainMail, AffixKind::Sturdy, level: 9
      seen = Observation::Seen.of Lore.new, mail, Roguelike::Regard::Everything

      expect(seen.stats_known?).to be_false
      expect(seen.ac).to be_nil
    end

    it "writes no dps while the weapon in hand is unidentified" do
      game = beside sturdy(Kind::Orc), wielded: unmeasured(ItemKind::LongSword)
      against, _whom, _exact = Detail.target game

      expect(Roguelike::Ui::CharacterPane.rate game.player, against, true, game.depth).to eq "? dps"
    end
  end
end
