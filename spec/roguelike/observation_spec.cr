require "../spec_helper"

Spectator.describe Roguelike::Observation do
  alias Direction = Roguelike::Direction
  alias Floor = Roguelike::Floor
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Lore = Roguelike::Lore
  alias Monster = Roguelike::Monster
  alias Observation = Roguelike::Observation
  alias Player = Roguelike::Player
  alias Regard = Roguelike::Regard
  alias Rng = Roguelike::Rng
  alias Size = Roguelike::Size
  alias Species = Roguelike::Species
  alias Terrain = Roguelike::Terrain
  alias World = Roguelike::World

  # The seed every example here runs on. A failure names a run somebody can
  # start.
  SEED = 20260924_u64

  # A game on *lines*, with the character on the up staircase.
  #
  # *light* lights every square, for an example that is not about light.
  # *items* go in the pack and *creatures* on the floor before the run is
  # built, so that both are enrolled and have an id. *bag* goes in the food
  # bag, and an example that reads its ids calls `Game#enroll`.
  def played(lines : Array(String),
             light : Bool = true,
             items : Array(Item) = [] of Item,
             creatures : Array(Monster) = [] of Monster,
             bag : Array(Item) = [] of Item) : Game
    floor = Floor.parse "room", lines
    floor.ambient = 1 if light
    creatures.each { |creature| floor.place creature }

    player = Player.new floor.id, *Game.entrance(floor)
    items.each { |item| player.inventory.add item }
    bag.each { |item| player.food_bag.add item }

    Game.new World.new(SEED, {floor.id => floor}), player,
      lore: Lore.roll(Rng.new SEED)
  end

  # Two rooms with a wall between them. The character starts in the left one.
  ROOMS = [
    "#########",
    "#...#...#",
    "#.<.#...#",
    "#...#...#",
    "#########",
  ]

  describe "a creature the character cannot see" do
    it "is left out for one behind a wall" do
      hidden = Monster.new Species::Goblin, 6, 2, "band-one"
      game = played ROOMS, creatures: [hidden]

      expect(Observation.of(game).monsters).to be_empty
    end

    it "is kept for one in the same room" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      game = played ROOMS, creatures: [near]
      found = Observation.of(game).monsters

      expect(found.size).to eq 1
      expect(found.first.id).to eq near.id
      expect(found.first.pos).to eq({1, 1})
    end

    it "writes nothing about one behind a wall into the JSON" do
      hidden = Monster.new Species::Slime, 6, 2, "band-one"
      game = played ROOMS, creatures: [hidden]

      expect(Observation.of(game).to_json.includes? "slime").to be_false
    end
  end

  describe "a creature the character can see" do
    it "gives its species, how hurt it is and what it is doing" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      game = played ROOMS, creatures: [near]
      found = Observation.of(game).monsters.first

      expect(found.regard).to eq Regard::Everything
      expect(found.species).to eq Species::Goblin
      expect(found.name).to eq "goblin fighter"
      expect(found.condition).to eq Observation::Health::Unhurt
      expect(found.awareness).to eq Roguelike::Awareness::Asleep
    end

    it "gives a condition and the hit points the threat bar writes" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      near.hurt near.max_hit_points - hp(1)
      game = played ROOMS, creatures: [near]
      found = Observation.of(game).monsters.first

      expect(found.condition).to eq Observation::Health::NearDeath
      expect(found.hit_points).to eq hp(1)
      expect(found.max_hit_points).to eq near.max_hit_points
      expect(JSON.parse(found.to_json)["hit_points"].as_i).to eq 100
    end

    it "gives the rates the examine pane writes, both ways" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      game = played ROOMS, creatures: [near]
      found = Observation.of(game).monsters.first
      odds = Roguelike::Odds.of game, near

      expect(found.lands).to eq odds.lands
      expect(found.dps).to eq odds.dps
      expect(found.lands_on_you).to eq odds.lands_on_you
      expect(found.dps_on_you).to eq odds.dps_on_you
      expect((found.lands || raise "no lands").value).to be > 0
      expect((found.dps || raise "no dps").value).to be > 0
      rate = odds.dps || raise "no rate"
      expect(Roguelike::Ui::ExaminePane.measure(game, near)[1])
        .to eq "you land #{odds.lands} for #{Roguelike::Ui::Detail.dps rate} dps"
    end

    it "is exact for a creature with no gear" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      game = played ROOMS, creatures: [near]

      expect(Observation.of(game).monsters.first.exact).to be_true
    end

    it "is not exact while the creature's gear is unidentified" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      near.outfit [Item.new(Kind::LongSword, uses_to_know: 3)]
      game = played ROOMS, creatures: [near]
      found = Observation.of(game).monsters.first

      expect(near.gear_known?).to be_false
      expect(found.exact).to be_false
      expect(found.lands).to eq Roguelike::Odds.of(game, near).lands
    end

    it "gives no rate on the character while their armor is unidentified" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      mail = Item.new Kind::ChainMail, uses_to_know: 3
      game = played ROOMS, items: [mail], creatures: [near]
      game.player.equipment.put Roguelike::Slot::Body, 'a'
      found = Observation.of(game).monsters.first

      expect(found.lands_on_you).not_to be_nil
      expect(found.dps_on_you).to be_nil
    end
  end

  # A dark corridor with a lit torch at the east end.
  #
  # The torch throws six squares, so the east end is lit and the west end is
  # dark. A creature standing in the dark part of it shows against the light
  # behind it and is made out as a shape.
  CORRIDOR = ["#" * 24, "#<" + "." * 21 + "#", "#" * 24]

  # Where the torch lies, and where the creature stands.
  TORCH_LIT = {20, 1}
  SHAPE_AT  = {7, 1}

  # A game in the dark corridor with one creature standing in the dark.
  def corridor(species : Species = Species::Goblin) : {Game, Monster}
    creature = Monster.new species, SHAPE_AT[0], SHAPE_AT[1], "band-one"
    game = played CORRIDOR, light: false, creatures: [creature]
    game.floor.drop TORCH_LIT[0], TORCH_LIT[1],
      Item.new(Kind::Torch, lit: true)

    {game, creature}
  end

  describe "a creature made out only as a shape" do
    it "gives its size and not its species" do
      game, creature = corridor
      found = Observation.of(game).monsters.first

      expect(found.id).to eq creature.id
      expect(found.regard).to eq Regard::Shape
      expect(found.size).to eq Size::Small
      expect(found.species).to be_nil
      expect(found.name).to eq "a small shape"
    end

    it "gives no hit points and no rates" do
      game, _creature = corridor
      text = Observation.of(game).monsters.first.to_json

      %w[hit_points lands dps exact].each do |key|
        expect(text.includes? key).to be_false
      end
    end

    it "gives no condition and nothing about what it is doing" do
      game, _ = corridor
      found = Observation.of(game).monsters.first

      expect(found.condition).to be_nil
      expect(found.awareness).to be_nil
    end

    it "writes nothing about its species into the JSON" do
      game, _ = corridor Species::Slime

      expect(Observation.of(game).to_json.includes? "slime").to be_false
    end

    it "gives a bigger creature a bigger shape" do
      game, _ = corridor Species::Slime
      found = Observation.of(game).monsters.first

      expect(found.size).to eq Size::Medium
    end
  end

  describe "an unidentified item in the pack" do
    it "gives its appearance and not its kind" do
      game = played ROOMS, items: [Item.new(Kind::HealingPotion)]
      found = Observation.of(game).inventory.first

      expect(game.lore.appearance Kind::HealingPotion).not_to be_nil
      expect(found.identified?).to be_false
      expect(found.kind).to be_nil
      expect(found.appearance).to eq game.lore.appearance(Kind::HealingPotion)
      expect(found.item_class).to eq Roguelike::ItemClass::Potion
    end

    it "writes nothing about its kind into the JSON" do
      game = played ROOMS, items: [Item.new(Kind::HealingPotion)]

      expect(Observation.of(game).to_json.includes? "healing").to be_false
    end

    it "gives its kind once the character has found it out" do
      game = played ROOMS, items: [Item.new(Kind::HealingPotion)]
      game.lore.learn Kind::HealingPotion
      found = Observation.of(game).inventory.first

      expect(found.identified?).to be_true
      expect(found.kind).to eq Kind::HealingPotion
      expect(found.appearance).to be_nil
    end
  end

  describe "an item in the pack" do
    it "gives the letter it is under and the slot holding it" do
      game = played ROOMS, items: [Item.new(Kind::ShortSword)]
      game.wield 'a'
      found = Observation.of(game).inventory.first

      expect(found.letter).to eq "a"
      expect(found.slot).to eq Roguelike::Slot::Melee
      expect(found.kind).to eq Kind::ShortSword
    end

    it "gives its blessing once the character knows it" do
      item = Item.new Kind::ShortSword, blessing: Roguelike::Blessing::Cursed
      game = played ROOMS, items: [item]

      expect(Observation.of(game).inventory.first.blessing).to be_nil

      item.reveal_blessing
      expect(Observation.of(game).inventory.first.blessing)
        .to eq Roguelike::Blessing::Cursed
    end

    it "counts everything under one letter" do
      game = played ROOMS, items: [Item.new(Kind::Arrow, count: 3)]
      found = Observation.of(game).inventory.first

      expect(found.count).to eq 3
    end
  end

  describe "what a weapon does" do
    alias Fixed = Roguelike::Fixed

    # A short sword hits for 3.5 on average and swings in one turn, so the
    # rate and the mean are equal.
    it "gives the mean and what it does in a turn" do
      game = played ROOMS, items: [Item.new(Kind::ShortSword)]
      found = Observation.of(game).inventory.first

      expect(found.damage_average).to eq Fixed.new(350)
      expect(found.damage_per_turn).to eq Fixed.new(350)
    end

    it "divides by the turns a swing takes" do
      game = played ROOMS, items: [Item.new(Kind::Dagger)]
      found = Observation.of(game).inventory.first

      expect(found.damage_average).to eq Fixed.new(250)
      expect(found.damage_per_turn).to eq Fixed.new(333)
    end

    it "gives no rate where it gives no damage" do
      game = played ROOMS, items: [Item.new(Kind::Bow), Item.new(Kind::LeatherArmor)]

      expect(Observation.of(game).inventory.map &.damage_per_turn)
        .to eq [nil, nil]
    end

    it "puts the quality and the condition in the mean" do
      game = played ROOMS, items: [Item.new(Kind::ShortSword,
        quality: Roguelike::Ratio.new(5_000), condition: Roguelike::Condition::Masterwork)]
      found = Observation.of(game).inventory.first

      expect(found.damage_average).to eq Fixed.new(424)
      expect(found.damage_per_turn).to eq Fixed.new(424)
    end

    it "gives the mean of the span the readout writes" do
      item = Item.new Kind::Spear, quality: Roguelike::Ratio.new(5_000)
      game = played ROOMS, items: [item]
      found = Observation.of(game).inventory.first

      expect(Roguelike::Ui::Detail.about(game, item)).to contain "damage #{item.span}"
      expect(found.damage_average).to eq Fixed.new(495)
    end

    it "gives ammunition and a thrown thing their mean" do
      arrows = Item.new Kind::Arrow, count: 3
      darts = Item.new Kind::Dart, count: 2
      game = played ROOMS, items: [arrows, darts]
      found = Observation.of(game).inventory

      expect(found.map &.damage_average)
        .to eq [arrows, darts].map { |item| (item.span || raise "no span").mean }
    end

    # What a shot does comes from the arrow. `Ui::Detail` writes no damage
    # for a bow either.
    it "gives a bow none" do
      game = played ROOMS, items: [Item.new(Kind::Bow)]
      found = Observation.of(game).inventory.first

      expect(found.damage_low).to be_nil
      expect(found.damage_average).to be_nil
    end

    it "gives a potion none" do
      game = played ROOMS, items: [Item.new(Kind::HealingPotion)]
      game.lore.learn Kind::HealingPotion
      found = Observation.of(game).inventory.first

      expect(found.identified?).to be_true
      expect(found.damage_average).to be_nil
      expect(found.ac).to be_nil
    end

    it "gives the swing the detail pane writes" do
      sword = Item.new Kind::LongSword
      game = played ROOMS, items: [sword]
      found = Observation.of(game).inventory.first

      expect(Roguelike::Ui::Detail.about(game, sword).any? &.includes?("(#{sword.swing})")).to be_true
      expect(found.swing).to eq sword.swing
    end

    it "gives a thrown thing and a bow a swing, and ammunition and armor none" do
      kinds = [Kind::Dart, Kind::Bow, Kind::Arrow, Kind::LeatherArmor]
      game = played ROOMS, items: kinds.map { |kind| Item.new kind }

      expect(Observation.of(game).inventory.map &.swing)
        .to eq [Kind::Dart.swing, Kind::Bow.swing, nil, nil]
    end

    it "gives a bow its draw, and nothing else one" do
      bow = Item.new Kind::Bow
      game = played ROOMS, items: [bow, Item.new(Kind::ShortSword)]
      found = Observation.of(game).inventory

      expect(Roguelike::Ui::Detail.about(game, bow)).to contain "draw #{bow.draw}"
      expect(found.map &.draw).to eq [bow.draw, nil]
    end

    it "gives the crit multiplier, the DR it ignores and the lucky chance" do
      sword = Item.new Kind::LongSword, blessing: Roguelike::Blessing::Blessed, blessing_known: true
      game = played ROOMS, items: [sword]
      found = Observation.of(game).inventory.first

      expect(found.crit_multiplier).to eq sword.crit_multiplier
      expect(found.penetration).to eq sword.penetration
      expect(found.lucky).to eq sword.lucky
      expect(found.lucky.try &.zero?).to be_false
    end
  end

  describe "the stats of an item" do
    alias Affix = Roguelike::Affix
    alias AffixKind = Roguelike::AffixKind
    alias Ratio = Roguelike::Ratio

    # An unidentified long sword with one obvious affix and one hidden one.
    def unmeasured : Item
      Item.new Kind::LongSword, level: 4, quality: Ratio.new(5_000), uses_to_know: 3,
        affixes: [Affix.new(AffixKind::Heavy, Ratio.new(5_000)),
                  Affix.new(AffixKind::Fortune, Ratio.new(5_000))]
    end

    it "gives every stat of a weapon as the item gives it" do
      sword = Item.new Kind::LongSword, level: 3, quality: Ratio.new(5_000)
      game = played ROOMS, items: [sword]
      found = Observation.of(game).inventory.first
      span = sword.span || raise "no span"

      expect(found.stats_known?).to be_true
      expect(found.level).to eq 3
      expect(found.quality).to eq Ratio.new(5_000)
      expect(found.to_hit).to eq sword.to_hit
      expect(found.crit).to eq sword.crit
      expect(found.damage_low).to eq span.low
      expect(found.damage_high).to eq span.high
      expect(found.damage_average).to eq span.mean
      expect(found.damage_per_turn).to eq sword.per_turn
      expect(found.parry).to eq sword.parry
      expect(found.ac).to eq Roguelike::Fixed::ZERO
      expect(found.affixes).to eq [] of Observation::Affixed
    end

    it "gives every stat of a piece of armor" do
      mail = Item.new Kind::ChainMail, level: 2
      game = played ROOMS, items: [mail]
      found = Observation.of(game).inventory.first

      expect(found.ac).to eq mail.ac(Player::SIZE)
      expect(found.dr).to eq mail.dr
      expect(found.dodge).to eq mail.dodge
      expect(found.deflect).to eq mail.deflect
      expect(found.damage_low).to be_nil
      expect(found.damage_average).to be_nil
    end

    it "writes each number as a raw fixed-point integer" do
      sword = Item.new Kind::ShortSword, level: 2
      game = played ROOMS, items: [sword]
      written = JSON.parse(Observation.of(game).inventory.first.to_json)

      expect(written["damage_high"].as_i).to eq (sword.span || raise "no span").high.value
      expect(written["to_hit"].as_i).to eq sword.to_hit.value
      expect(written["stats_known"].as_bool).to be_true
    end

    it "gives every affix with its value once the item is identified" do
      sword = unmeasured
      sword.identify
      game = played ROOMS, items: [sword]
      found = Observation.of(game).inventory.first

      expect(found.affixes).to eq [
        Observation::Affixed.new("heavy", Roguelike::AffixStat::Damage,
          sword.affixes[0].value(4)),
        Observation::Affixed.new("of fortune", Roguelike::AffixStat::Lucky,
          sword.affixes[1].value(4)),
      ]
    end

    it "gives no stat while the item is unidentified" do
      game = played ROOMS, items: [unmeasured]
      found = Observation.of(game).inventory.first

      expect(found.stats_known?).to be_false
      expect(found.level).to be_nil
      expect(found.quality).to be_nil
      expect(found.to_hit).to be_nil
      expect(found.crit).to be_nil
      expect(found.damage_low).to be_nil
      expect(found.damage_high).to be_nil
      expect(found.damage_average).to be_nil
      expect(found.damage_per_turn).to be_nil
      expect(found.swing).to be_nil
      expect(found.crit_multiplier).to be_nil
      expect(found.ac).to be_nil
      expect(found.dr).to be_nil
      expect(found.dodge).to be_nil
      expect(found.parry).to be_nil
      expect(found.deflect).to be_nil
    end

    it "writes no stat into the JSON while the item is unidentified" do
      game = played ROOMS, items: [unmeasured]
      written = JSON.parse(Observation.of(game).inventory.first.to_json).as_h

      %w[level quality to_hit crit crit_multiplier penetration lucky damage_low damage_high
        damage_average damage_per_turn swing ac dr dodge parry deflect].each do |key|
        expect(written).not_to have_key key
      end
      expect(written["stats_known"].as_bool).to be_false
    end

    it "names only the obvious affixes, with no value, while unidentified" do
      game = played ROOMS, items: [unmeasured]
      found = Observation.of(game).inventory.first

      expect(found.affixes).to eq [
        Observation::Affixed.new("heavy", Roguelike::AffixStat::Damage),
      ]
    end

    it "gives the stats once use identifies it" do
      sword = unmeasured
      3.times { sword.use }
      game = played ROOMS, items: [sword]
      found = Observation.of(game).inventory.first

      expect(found.stats_known?).to be_true
      expect(found.level).to eq 4
    end

    it "gives a potion no stats and no affixes" do
      game = played ROOMS, items: [Item.new(Kind::HealingPotion)]
      game.lore.learn Kind::HealingPotion
      found = Observation.of(game).inventory.first

      expect(found.stats_known?).to be_true
      expect(found.level).to be_nil
      expect(found.to_hit).to be_nil
      expect(found.affixes).to be_nil
    end

    it "gives no stats for an item too far off to read" do
      game = played HALL
      game.floor.drop FAR[0], FAR[1], Item.new(Kind::ShortSword)
      found = Observation.of(game).items.first

      expect(found.regard).not_to eq Regard::Everything
      expect(found.stats_known?).to be_false
      expect(found.to_hit).to be_nil
      expect(found.affixes).to be_nil
    end

    it "leaves an unknown blessing out of the stats" do
      mail = Item.new Kind::ChainMail, blessing: Roguelike::Blessing::Blessed
      game = played ROOMS, items: [mail]
      found = Observation.of(game).inventory.first

      expect(found.dr).to eq mail.shown.dr
      expect(found.dodge).to eq mail.shown.dodge
    end
  end

  describe "where armor goes" do
    it "gives the slot the detail pane writes" do
      cap = Item.new Kind::Cap
      game = played ROOMS, items: [cap, Item.new(Kind::Shield), Item.new(Kind::ShortSword)]
      found = Observation.of(game).inventory

      expect(Roguelike::Ui::Detail.about(game, cap)).to contain "worn on the head"
      expect(found.map &.worn_on).to eq [Roguelike::Slot::Head, Roguelike::Slot::Shield, nil]
    end

    it "gives the slot before the stats are known" do
      mail = Item.new Kind::ChainMail, uses_to_know: 3
      game = played ROOMS, items: [mail]
      found = Observation.of(game).inventory.first

      expect(found.stats_known?).to be_false
      expect(found.worn_on).to eq Roguelike::Slot::Body
      expect(JSON.parse(found.to_json)["worn_on"].as_s).to eq "body"
    end
  end

  # One long lit room. The far end is past `Regards::READING`, so an item
  # lying there is made out as its kind and no more.
  HALL = ["#" * 20, "#<" + "." * 17 + "#", "#" * 20]

  # Where an item lies too far off to read.
  FAR = {18, 1}

  describe "an item lying in view" do
    it "gives its kind and not its appearance from across the room" do
      game = played HALL
      game.floor.drop FAR[0], FAR[1], Item.new(Kind::HealingPotion)
      found = Observation.of(game).items.first

      expect(found.pos).to eq FAR
      expect(found.regard).to eq Regard::Kind
      expect(found.kind).to be_nil
      expect(found.appearance).to be_nil
      expect(found.name).to eq "a potion"
    end

    it "gives its appearance from a square the character can read it on" do
      game = played HALL
      game.floor.drop 3, 1, Item.new(Kind::HealingPotion)
      found = Observation.of(game).items.first

      expect(found.regard).to eq Regard::Everything
      expect(found.appearance).to eq game.lore.appearance(Kind::HealingPotion)
    end

    it "names a thing that is what it looks like from any distance" do
      game = played HALL
      game.floor.drop FAR[0], FAR[1], Item.new(Kind::Spear)
      found = Observation.of(game).items.first

      expect(found.regard).to eq Regard::Kind
      expect(found.kind).to eq Kind::Spear
      expect(found.stats_known?).to be_false
      expect(found.name).to eq "a spear"
    end

    # The damage follows the quality and the condition, and a spear across a
    # hall shows neither.
    it "gives no damage for a weapon too far off to read" do
      game = played HALL
      game.floor.drop FAR[0], FAR[1], Item.new(Kind::Spear, quality: Roguelike::Ratio.new(10_000))
      found = Observation.of(game).items.first

      expect(found.damage_average).to be_nil
      expect(found.damage_per_turn).to be_nil
    end

    it "gives no armor for a suit too far off to read" do
      game = played HALL
      game.floor.drop FAR[0], FAR[1], Item.new(Kind::ChainMail, quality: Roguelike::Ratio.new(10_000))
      found = Observation.of(game).items.first

      expect(found.kind).to eq Kind::ChainMail
      expect(found.ac).to be_nil
      expect(found.worn_on).to be_nil
    end

    it "writes no damage into the JSON from across the room" do
      game = played HALL
      game.floor.drop FAR[0], FAR[1], Item.new(Kind::Spear, quality: Roguelike::Ratio.new(10_000))

      expect(Observation.of(game).to_json.includes? "damage").to be_false
    end

    it "is left out for a square the character cannot see" do
      game = played ROOMS
      game.floor.drop 6, 2, Item.new(Kind::HealingPotion)

      expect(Observation.of(game).items).to be_empty
    end
  end

  describe "an item the character remembers" do
    # A torch throws six squares. Walking eight squares past a potion puts it
    # in the dark, so it leaves sight and stays on the map.
    it "gives the turn it was last seen on" do
      game = played CORRIDOR, light: false, items: [Item.new(Kind::Torch, lit: true)]
      game.floor.drop 3, 1, Item.new(Kind::HealingPotion)

      seen_on = 0
      12.times do
        game.step Direction::East
        game.look
        found = Observation.of game
        seen_on = game.turn if found.items.any? { |item| item.pos == {3, 1} }
      end

      found = Observation.of(game)
      recalled = found.remembered_items.find { |item| item.pos == {3, 1} }

      expect(seen_on).to be > 0
      expect(found.items.map &.pos).not_to contain({3, 1})
      expect(recalled).not_to be_nil
      expect(recalled.try &.last_seen_turn).to eq seen_on
    end

    # The right room is behind the wall, so the pile there is out of view.
    it "gives every item of a pile, not the top one alone" do
      game = played ROOMS
      potion = Item.new Kind::HealingPotion
      gold = Item.new Kind::Gold, count: 9
      game.floor.drop 6, 2, potion
      game.floor.drop 6, 2, gold
      game.look
      game.player.knowledge.see game.floor, 6, 2

      found = Observation.of(game).remembered_items.select { |item| item.pos == {6, 2} }

      expect(found.map &.item_class).to eq [potion.kind.item_class, gold.kind.item_class]
    end

    it "is left out while it is in view" do
      game = played HALL
      game.floor.drop 3, 1, Item.new(Kind::HealingPotion)
      game.look
      found = Observation.of game

      expect(found.items.size).to eq 1
      expect(found.remembered_items).to be_empty
    end
  end

  describe "a fitting" do
    # A sconce stands on the open square beside the wall it is bolted to.
    def sconce(lit : Bool = false,
               attached : Direction? = Direction::North) : Roguelike::Fixture
      Roguelike::Fixture.new Roguelike::FixtureKind::Sconce, lit, attached
    end

    it "is kept for one the character can see" do
      game = played ROOMS
      game.floor.set_fixture 1, 1, sconce(lit: true)
      found = Observation.of(game).fixtures

      expect(found.size).to eq 1
      expect(found.first.pos).to eq({1, 1})
      expect(found.first.kind).to eq Roguelike::FixtureKind::Sconce
      expect(found.first.lit?).to be_true
      expect(found.first.name).to eq "lit sconce"
      expect(found.first.last_seen_turn).to be_nil
    end

    it "is left out for one behind a wall" do
      game = played ROOMS
      game.floor.set_fixture 6, 2, sconce(lit: true)

      expect(Observation.of(game).fixtures).to be_empty
    end

    it "says whether it is bolted to a wall" do
      game = played ROOMS
      game.floor.set_fixture 1, 1, sconce
      game.floor.set_fixture 3, 1, sconce(attached: nil)
      found = Observation.of(game).fixtures.sort_by &.pos

      expect(found.map &.mounted?).to eq [true, false]
    end

    # A torch throws six squares. Walking eight squares past a sconce puts it
    # in the dark, so it leaves sight and stays on the map.
    it "gives the turn one out of view was last seen on" do
      game = played CORRIDOR, light: false,
        items: [Item.new(Kind::Torch, lit: true)]
      game.floor.set_fixture 3, 1, sconce

      seen_on = 0
      12.times do
        game.step Direction::East
        game.look
        found = Observation.of(game).fixtures.first
        seen_on = game.turn if found.last_seen_turn.nil?
      end

      found = Observation.of(game).fixtures.first

      expect(seen_on).to be > 0
      expect(found.pos).to eq({3, 1})
      expect(found.last_seen_turn).to eq seen_on
    end

    # Blindness takes every square but the character's own out of view, so
    # what is left comes from the map.
    it "remembers the state one out of view was last seen in" do
      game = played ROOMS
      game.floor.set_fixture 1, 1, sconce(lit: true)
      game.look

      expect(Observation.of(game).fixtures.first.lit?).to be_true

      game.player.blind 5
      game.floor.fixture(1, 1).try &.douse
      found = Observation.of(game).fixtures.first

      expect(found.lit?).to be_true
      expect(found.last_seen_turn).to eq 0
    end

    # A sconce set alight throws light on its own square, so one lit from
    # across the floor comes back into view by its own flame.
    it "comes back into view once it is alight" do
      game = played CORRIDOR, light: false,
        items: [Item.new(Kind::Torch, lit: true)]
      game.floor.set_fixture 3, 1, sconce
      game.look

      12.times do
        game.step Direction::East
        game.look
      end

      expect(Observation.of(game).fixtures.first.last_seen_turn).not_to be_nil

      game.floor.fixture(3, 1).try &.kindle
      found = Observation.of(game).fixtures.first

      expect(found.lit?).to be_true
      expect(found.last_seen_turn).to be_nil
    end
  end

  # A floor drawn only with terrains the map pane draws with the same
  # character the game writes them with.
  #
  # The pane draws all three rocks as `#` and both floors as `.`, and tells
  # them apart by color. The observation keeps the terrain, so a floor with
  # sandstone, shale or dirt in it would differ from the pane by design.
  MAZE = [
    "##########",
    "#.<..#...#",
    "#....+...#",
    "#...##...#",
    "#........#",
    "##########",
  ]

  # The pane over *game*, drawn at the size of the floor.
  #
  # `Headless::Session#rows` trims the blanks off the end of every row, so
  # the rows the observation carries are trimmed the same way before they are
  # compared.
  def drawn(game : Game) : Array(String)
    pane = Roguelike::Ui::MapPane.new game.floor
    pane.sight = game.sight
    pane.knowledge = game.knowledge

    session = Headless.open pane.grid, game.floor.columns, game.floor.rows
    session.render
    session.rows
  end

  describe "the remembered map" do
    it "matches what the map pane draws before anything has moved" do
      game = played MAZE
      game.look
      found = Observation.of game

      expect(drawn(game).first).to eq "######"
      expect(found.map.rows.map &.rstrip).to eq drawn(game)
    end

    it "matches what the map pane draws after the character has walked" do
      game = played MAZE
      game.look
      3.times do
        game.step Direction::South
        game.look
      end
      found = Observation.of game

      expect(found.map.rows.map &.rstrip).to eq drawn(game)
    end

    it "leaves a square nobody has seen unknown" do
      game = played MAZE
      game.look
      found = Observation.of game

      expect(found.map.rows[2][7]).to eq Observation::UNKNOWN
      expect(found.map.rows[1][2]).to eq Terrain::StairsUp.mark
    end

    it "is the size of the floor" do
      game = played MAZE
      game.look
      found = Observation.of(game).map

      expect(found.width).to eq game.floor.columns
      expect(found.height).to eq game.floor.rows
      expect(found.rows.size).to eq game.floor.rows
      expect(found.rows.all? { |row| row.size == game.floor.columns }).to be_true
    end

    it "keeps a terrain the pane draws as another" do
      game = played ["###", "#,#", "#<#", "###"]
      game.look
      found = Observation.of(game).map

      expect(found.rows[1][1]).to eq Terrain::DirtFloor.mark
      expect(drawn(game)[1][1]).to eq '.'
    end
  end

  describe "the visible grid" do
    it "marks the squares the map pane draws live" do
      game = played MAZE
      found = Observation.of game
      pane = Roguelike::Ui::MapPane.new game.floor
      pane.sight = game.sight

      game.floor.rows.times do |row|
        game.floor.columns.times do |column|
          wanted = pane.seen?(column, row) ? Observation::SHOWN : Observation::HIDDEN
          expect(found.visible.rows[row][column]).to eq wanted
        end
      end
    end

    it "marks nothing but the character's own square while they are blind" do
      game = played MAZE
      game.player.blind 5
      found = Observation.of(game).visible

      lit = found.rows.sum &.count(Observation::SHOWN)
      expect(lit).to eq 1
      expect(found.rows[game.player.y][game.player.x]).to eq Observation::SHOWN
    end
  end

  describe "the player block" do
    it "gives what the sidebar gives" do
      game = played ROOMS
      found = Observation.of(game).player

      expect(found.pos).to eq game.player.at
      expect(found.hit_points).to eq game.player.hit_points
      expect(found.max_hit_points).to eq game.player.max_hit_points
      expect(found.level).to eq game.player.level
      expect(found.experience).to eq game.player.experience
      expect(found.gold).to eq game.player.gold
    end

    it "gives the hit points unrounded, as raw fixed-point integers" do
      game = played ROOMS
      game.player.hurt hp(1) - Roguelike::Fixed.new(50)
      found = Observation.of(game).player
      written = JSON.parse(found.to_json)

      expect(found.hit_points).to eq game.player.hit_points
      expect(written["hit_points"].as_i).to eq game.player.hit_points.value
      expect(written["max_hit_points"].as_i).to eq game.player.max_hit_points.value
      expect(written.as_h).not_to have_key "armor_class"
    end

    it "gives the attack and the defenses the character pane writes" do
      game = played ROOMS, items: [Item.new(Kind::ShortSword)]
      game.player.equipment.put Roguelike::Slot::Melee, 'a'
      found = Observation.of(game).player
      blow = game.player.offense
      guard = game.player.defense shown: true

      expect(found.accuracy).to eq blow.accuracy
      expect(found.crit).to eq blow.crit
      expect(found.crit_multiplier).to eq blow.crit_multiplier
      expect(found.lucky).to eq blow.lucky
      expect(found.ac).to eq guard.ac
      expect(found.dr).to eq guard.dr
      expect(found.dodge).to eq guard.dodge
      expect(found.parry).to eq guard.parry
      expect(found.deflect).to eq guard.deflect
    end

    it "counts an unidentified piece as it is shown" do
      mail = Item.new Kind::ChainMail, level: 9, uses_to_know: 3,
        affixes: [Roguelike::Affix.new(Roguelike::AffixKind::Sturdy, Roguelike::Ratio.new(5_000))]
      game = played ROOMS, items: [mail]
      game.player.equipment.put Roguelike::Slot::Body, 'a'
      found = Observation.of(game).player

      expect(found.ac).to eq game.player.defense(shown: true).ac
      expect(found.ac || raise "no ac").to be < game.player.defense.ac
    end

    it "names a status without saying how long it lasts" do
      game = played ROOMS
      game.player.blind 5
      game.player.pace.hurry 3
      found = Observation.of(game).player

      expect(found.statuses).to contain Observation::Status::Blind
      expect(found.statuses).to contain Observation::Status::Hurried
      expect(found.statuses).not_to contain Observation::Status::Dragging
      expect(Observation.of(game).to_json.includes? "turns_left").to be_false
    end

    it "gives hunger and thirst by stage name, and the waterskin" do
      game = played ROOMS
      body = game.player.sustenance
      Roguelike::Sustenance::Tuning::HUNGER_HUNGRY.times { body.tick }
      found = Observation.of(game).player
      written = JSON.parse(Observation.of(game).to_json)["player"]

      expect(found.hunger).to eq body.hunger_stage
      expect(found.thirst).to eq body.thirst_stage
      expect(found.water).to eq body.water
      expect(found.water_max).to eq Roguelike::Sustenance::Tuning::SKIN_UNITS
      expect(written["hunger"].as_s).to eq "hungry"
      expect(written["thirst"].as_s).to eq "thirsty"
    end

    it "gives the exact debts and the severity" do
      game = played ROOMS
      body = game.player.sustenance
      body.hunger = Roguelike::Sustenance::Tuning::HUNGER_HUNGRY
      body.thirst = Roguelike::Sustenance::Tuning::THIRST_SERIOUS
      written = JSON.parse(Observation.of(game).to_json)["player"]

      expect(written["hunger_debt"].as_i).to eq Roguelike::Sustenance::Tuning::HUNGER_HUNGRY
      expect(written["thirst_debt"].as_i).to eq Roguelike::Sustenance::Tuning::THIRST_SERIOUS
      expect(written["severity"].as_f).to eq 0.5
    end

    it "leaves hunger, thirst and the waterskin out while they are off" do
      game = played ROOMS
      game.sustenance = false
      written = JSON.parse(Observation.of(game).to_json)["player"].as_h

      %w[hunger thirst water water_max hunger_debt thirst_debt severity].each do |key|
        expect(written).not_to have_key key
      end
    end

    it "gives the food bag, one entry a stack" do
      apples = Item.new Kind::Apple, count: 3, blessing_known: true
      ration = Item.new Kind::Ration, blessing_known: true
      game = played ROOMS, bag: [apples, ration]
      game.enroll
      found = Observation.of(game).player.food || raise "no food bag"
      apple = found.items.find!(&.category.fruit?)
      written = JSON.parse(Observation.of(game).to_json)["player"]["food"]

      expect(found.count).to eq 4
      expect(found.weight).to eq game.player.food_bag.weight
      expect(found.weight_max).to eq Roguelike::FoodBag::LIMIT
      expect(apple.id).not_to eq 0
      expect(apple.count).to eq 3
      expect(apple.freshness).to eq Roguelike::Freshness::Fresh
      expect(apple.spoils?).to be_true
      expect(apple.satiety).to eq apples.nourishment
      expect(found.items.find!(&.category.grain?).spoils?).to be_false
      expect(written["items"][0]["category"].as_s).to eq "fruit"
      expect(written["items"][0]["name"].as_s).to eq game.lore.name(apples)
    end

    it "reads a player block written before there was hunger or thirst" do
      game = played ROOMS
      written = JSON.parse(Observation.of(game).to_json).as_h
      block = written["player"].as_h
      %w[hunger thirst water water_max].each { |key| block.delete key }

      expect(Observation.from_json(written.to_json).player.hunger).to be_nil
    end
  end

  describe ".of" do
    # A snapshot that wrote to `Knowledge` would give a headless run and a
    # replay of the same actions two different hashes.
    it "leaves the run as it found it" do
      game = played MAZE
      game.look
      before = game.fingerprint

      Observation.of game

      expect(game.fingerprint).to eq before
    end

    # `Game#knowledge` puts an empty `Knowledge` in the character's table for
    # a floor they have not looked at, and the save holds it. The snapshot
    # reads `Player#knowledge?`, which stores nothing.
    it "puts no knowledge in a run nobody has looked at" do
      game = played MAZE
      before = game.fingerprint

      Observation.of game

      expect(game.fingerprint).to eq before
      expect(game.player.knowledge? game.floor.id).to be_nil
    end

    # `Game#look` is the one way anything gets into `Knowledge`. A caller
    # that does not call it reads a map one turn behind what the character
    # can see. The visible grid is not behind, because it comes from
    # `Game#sight`.
    it "takes a field of view the caller has already worked out" do
      game = played MAZE
      seen = game.look

      expect(Observation.of(game, seen).to_json).to eq Observation.of(game).to_json
    end

    it "reads the map the caller has looked at and no more" do
      game = played MAZE
      game.look
      3.times { game.step Direction::South }

      stale = Observation.of game
      game.look
      fresh = Observation.of game

      expect(stale.map.rows).not_to eq fresh.map.rows
      expect(stale.visible.rows).to eq fresh.visible.rows
    end
  end

  describe "#to_json" do
    it "reads back what it wrote" do
      near = Monster.new Species::Goblin, 1, 1, "band-one"
      game = played ROOMS, items: [Item.new(Kind::HealingPotion)],
        creatures: [near]
      game.floor.drop 1, 3, Item.new(Kind::Spear)
      found = Observation.of game

      expect(Observation.from_json(found.to_json).to_json).to eq found.to_json
    end

    it "gives the depth of a dug floor" do
      game = Roguelike::Game.dug Roguelike::Rng.new(5000_u64)
      found = Observation.of game

      expect(found.depth).to eq 1
      expect(JSON.parse(found.to_json)["depth"].as_i).to eq 1
    end

    it "leaves the depth out on a floor outside the numbering" do
      game = Roguelike::Game.start Roguelike::Rng.new(5000_u64)
      found = Observation.of game

      expect(found.depth).to be_nil
      expect(JSON.parse(found.to_json).as_h).not_to have_key "depth"
    end

    it "reads an observation written before there was a depth" do
      game = Roguelike::Game.dug Roguelike::Rng.new(5000_u64)
      written = JSON.parse(Observation.of(game).to_json).as_h
      written.delete "depth"

      expect(Observation.from_json(written.to_json).depth).to be_nil
    end

    it "reads a player block written without the combat numbers" do
      game = played ROOMS
      written = JSON.parse(Observation.of(game).to_json).as_h
      block = written["player"].as_h
      %w[accuracy crit crit_multiplier lucky ac dr dodge parry deflect].each { |key| block.delete key }

      found = Observation.from_json(written.to_json).player
      expect(found.accuracy).to be_nil
      expect(found.hit_points).to eq game.player.hit_points
    end

    it "gives the turn and the floor" do
      game = played ROOMS
      found = Observation.of game

      expect(found.turn).to eq game.turn
      expect(found.floor).to eq game.floor.id
    end
  end
  describe "the chamber" do
    it "names the chamber the character stands in, and whether it is seen" do
      game = played ROOMS
      game.look
      found = Observation.of game

      expect(found.chamber).to eq({2, 2})
      expect(found.chamber_seen).to be_true
    end

    it "says a chamber with squares beside it unseen is not seen" do
      wide = ["#" * 22, "#" + "." * 20 + "#", "#.<" + "." * 18 + "#", "#" + "." * 20 + "#", "#" * 22]
      candle = Item.new Kind::Candle, lit: true
      game = played wide, light: false, items: [candle]
      game.look
      found = Observation.of game

      expect(found.chamber).not_to be_nil
      expect(found.chamber_seen).to be_false
    end

    it "leaves both out in a corridor" do
      game = played ["#######", "#<....#", "#######"]
      game.look
      text = Observation.of(game).to_json

      expect(text.includes? "chamber").to be_false
    end
  end
end
