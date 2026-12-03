require "../spec_helper"

Spectator.describe "drinking, reading and zapping" do
  alias Effect = Roguelike::Effect
  alias Floor = Roguelike::Floor
  alias Game = Roguelike::Game
  alias Item = Roguelike::Item
  alias Kind = Roguelike::ItemKind
  alias Lore = Roguelike::Lore
  alias Monster = Roguelike::Monster
  alias Player = Roguelike::Player
  alias Rng = Roguelike::Rng
  alias Species = Roguelike::Species
  alias World = Roguelike::World

  # The seed every example here rolls on. A failure names a run somebody can
  # start.
  SEED = 20260912_u64

  # One hall with the character at the west end.
  #
  # The wall at column 5 of row 3 is what a bolt with something in the way
  # meets. Row 1 is clear the whole way.
  HALL = [
    "############",
    "#<.........#",
    "#..........#",
    "#....#.....#",
    "#..........#",
    "############",
  ]

  # Where the character stands.
  HERE = {1, 1}

  # How far east a bolt goes before it hits the end wall.
  EAST = {10, 1}

  # A game with the character carrying *held*.
  #
  # The floor is lit unless *dark*. A *torch* puts light on the character's
  # own square and the few round it, which is what somebody reading in a dark
  # dungeon is doing. The character has *hit_points*, so an example about
  # healing can start somebody short of full.
  def carrying(held : Array(Item) = [] of Item,
               dark : Bool = false,
               torch : Bool = false,
               hit_points : Roguelike::Fixed? = nil) : Game
    floor = Floor.parse "hall", HALL
    Playing.daylight floor unless dark

    player = Player.new floor.id, *HERE, hit_points: hit_points
    game = Game.new World.new(SEED, {floor.id => floor}), player,
      lore: Lore.roll(Rng.new SEED)
    held.each { |item| player.inventory.add item }
    player.inventory.add Playing.torch if torch
    game
  end

  # A goblin standing at *at*.
  def goblin(at : {Int32, Int32}, hit_points : Roguelike::Fixed? = nil) : Monster
    Monster.new Species::Goblin, at[0], at[1], "band-one", hit_points: hit_points
  end

  # What *game* calls what is under *letter*.
  def named(game : Game, letter : Char) : String
    item = game.player.inventory[letter]
    raise "nothing is under #{letter}" unless item

    game.name item
  end

  # How many charges are left in what is under *letter*.
  def charges(game : Game, letter : Char) : Int32
    item = game.player.inventory[letter]
    raise "nothing is under #{letter}" unless item

    item.charges || 0
  end

  describe "what an item says it does" do
    it "names an effect for each kind that has one" do
      expect(Kind::HealingPotion.effect).to eq Effect::Heal
      expect(Kind::IdentifyScroll.effect).to eq Effect::Identify
      expect(Kind::MappingScroll.effect).to eq Effect::MapFloor
      expect(Kind::LightWand.effect).to eq Effect::Light
      expect(Kind::StrikingWand.effect).to eq Effect::Strike
    end

    it "names none for everything else" do
      Kind.values.reject(&.disguised?).each do |kind|
        expect(kind.effect).to eq Effect::None
      end
    end

    it "says which effects need a square and which need an item" do
      expect(Effect::Strike.aimed?).to be_true
      expect(Effect::Identify.chosen?).to be_true
      expect(Effect::Heal.aimed?).to be_false
      expect(Effect::Heal.chosen?).to be_false
    end
  end

  describe "a potion of minor healing" do
    # What each of *count* draughts puts back, drunk by somebody hurt to
    # one hit point.
    def gains(blessing : Roguelike::Blessing, count : Int32 = 120) : Array(Int32)
      game = carrying [Item.new(Kind::MinorHealingPotion, count: count,
        blessing: blessing)]

      Array.new(count) do
        game.player.hurt game.player.hit_points - hp(1)
        game.quaff 'a'
        (game.player.hit_points - hp(1)).ceil
      end
    end

    it "is a drunk, healing potion that takes a colour of its own" do
      look = Lore.roll(Rng.new SEED).appearance Kind::MinorHealingPotion

      expect(Kind::MinorHealingPotion.effect).to eq Effect::Heal
      expect(Kind::MinorHealingPotion.label).to eq "potion of minor healing"
      expect(look).not_to be_nil
      expect(look).not_to eq Lore.roll(Rng.new SEED).appearance(Kind::HealingPotion)
    end

    it "weighs what a potion of healing does" do
      expect(Kind::MinorHealingPotion.facts.weight).to eq Kind::HealingPotion.facts.weight
    end

    it "puts back one die of four and one" do
      found = gains Roguelike::Blessing::Uncursed

      expect(found.min).to eq 2
      expect(found.max).to eq 5
    end

    it "puts back half as much when it is cursed" do
      found = gains Roguelike::Blessing::Cursed

      expect(found.min).to eq 1
      expect(found.max).to eq 2
    end

    it "puts back double when it is blessed" do
      found = gains Roguelike::Blessing::Blessed

      expect(found.min).to eq 4
      expect(found.max).to eq 10
    end
  end

  describe "Game#quaff" do
    it "puts hit points back" do
      game = carrying [Item.new(Kind::HealingPotion)], hit_points: hp(1)

      game.quaff 'a'

      expect(game.player.hit_points).to be > hp(1)
      expect(game.log.lines).to contain "You feel better."
    end

    it "never goes past full health" do
      game = carrying [Item.new(Kind::HealingPotion)]
      full = game.player.max_hit_points

      game.quaff 'a'

      expect(game.player.hit_points).to eq full
    end

    it "uses the potion up" do
      game = carrying [Item.new(Kind::HealingPotion)]

      game.quaff 'a'

      expect(game.player.inventory.has? 'a').to be_false
    end

    it "drinks one of a stack" do
      game = carrying [Item.new(Kind::HealingPotion, count: 3)]

      game.quaff 'a'

      expect(game.player.inventory['a'].try &.count).to eq 2
    end

    it "counts a turn" do
      game = carrying [Item.new(Kind::HealingPotion)]
      before = game.turn

      game.quaff 'a'

      expect(game.turn).to eq before + 1
    end

    it "refuses anything that is not a potion" do
      game = carrying [Item.new(Kind::Dagger)]
      before = game.turn

      expect(game.quaff 'a').to be_false
      expect(game.turn).to eq before
      expect(game.log.last?.to_s).to contain "cannot drink"
    end
  end

  describe "finding out what a thing is" do
    it "names the potion by drinking it" do
      game = carrying [Item.new(Kind::HealingPotion)]
      expect(game.lore.known? Kind::HealingPotion).to be_false

      game.quaff 'a'

      look = game.lore.unknown_name Kind::HealingPotion
      expect(game.lore.known? Kind::HealingPotion).to be_true
      expect(game.log.lines).to contain "You learn that #{look} is a potion of healing."
    end

    it "says what the scroll did before what it was" do
      game = carrying [Item.new(Kind::IdentifyScroll), Item.new(Kind::Dagger)]
      look = game.lore.appearance Kind::IdentifyScroll

      game.read 'a', 'b'

      expect(game.log.lines.last(2)).to eq [
        "It is an uncursed dagger (+1.5, 3.3dps).",
        "You learn that a scroll #{look} is a scroll of identify.",
      ]
      learned = game.events.compact_map(&.as?(Roguelike::Event::Learned))
      expect(learned.map(&.name)).to eq ["a scroll of identify"]
      expect(learned.map(&.appearance)).to eq [look]
    end

    it "names the kind alone, without the blessing" do
      cursed = Item.new Kind::RemoveCurseScroll, blessing: Roguelike::Blessing::Cursed, blessing_known: true
      game = carrying [cursed]
      look = game.lore.appearance Kind::RemoveCurseScroll

      game.read 'a'

      expect(game.log.lines).to contain "You learn that a scroll #{look} is a scroll of remove curse."
    end

    it "says nothing about a scroll whose kind is known" do
      game = carrying [Item.new(Kind::IdentifyScroll), Item.new(Kind::Dagger)]
      game.lore.learn Kind::IdentifyScroll

      game.read 'a', 'b'

      expect(game.log.lines.last).to eq "It is an uncursed dagger (+1.5, 3.3dps)."
      expect(game.log.lines.any? &.starts_with? "You learn").to be_false
      expect(game.events.any?(Roguelike::Event::Learned)).to be_false
    end

    it "learns each kind once, in letter order, from a blessed scroll of identify" do
      game = carrying [Item.new(Kind::IdentifyScroll, blessing: Roguelike::Blessing::Blessed),
                       Item.new(Kind::LightWand), Item.new(Kind::HealingPotion, count: 2),
                       Item.new(Kind::Dagger)]
      game.lore.learn Kind::IdentifyScroll
      wand = game.lore.unknown_name Kind::LightWand
      potion = game.lore.unknown_name Kind::HealingPotion

      game.read 'a'

      expect(game.log.lines.last(3)).to eq [
        "You now know all about 3 of them.",
        "You learn that #{wand} is a wand of light.",
        "You learn that #{potion} is a potion of healing.",
      ]
    end

    it "calls it by its look before anybody drinks one" do
      game = carrying [Item.new(Kind::HealingPotion)]
      look = game.lore.appearance Kind::HealingPotion

      expect(named game, 'a').to eq "#{Lore.article look.to_s} #{look} potion"
    end

    # Identification is per kind, so one potion names every potion that
    # looks the same.
    it "names every other potion of the same kind" do
      game = carrying [Item.new(Kind::HealingPotion, count: 3)]
      expect(named game, 'a').to contain "potion"

      game.quaff 'a'

      expect(named game, 'a').to eq "2 potions of healing"
    end

    it "says nothing the second time" do
      game = carrying [Item.new(Kind::HealingPotion, count: 2)]

      game.quaff 'a'
      before = game.log.lines.size
      game.quaff 'a'

      said = game.log.lines[before..]
      expect(said.any? &.starts_with? "You learn").to be_false
    end

    it "names the wand by zapping it" do
      game = carrying [Item.new(Kind::LightWand)]

      game.zap 'a'

      expect(game.lore.known? Kind::LightWand).to be_true
    end

    it "names the scroll by reading it" do
      game = carrying [Item.new(Kind::MappingScroll)]

      game.read 'a'

      expect(game.lore.known? Kind::MappingScroll).to be_true
    end
  end

  # Whether *x*, *y* has something walkable beside it.
  def walling?(game : Roguelike::Game, x : Int32, y : Int32) : Bool
    Roguelike::Direction.values.any? do |direction|
      beside = direction.from x, y
      game.floor.passable? beside[0], beside[1]
    end
  end

  describe "a scroll of magic mapping" do
    # The walls and nothing else, so what a person has walked is still what
    # they can tell apart from what they have only been told about.
    it "remembers every wall" do
      game = carrying [Item.new(Kind::MappingScroll)], dark: true, torch: true

      game.read 'a'

      walls = 0
      game.floor.each do |column, row, tile|
        next unless tile.terrain.rock?
        next unless walling? game, column, row

        walls += 1
        expect(game.knowledge.seen? column, row).to be_true
      end

      expect(walls).to be > 0
    end

    it "remembers a wall the character has never seen" do
      game = carrying [Item.new(Kind::MappingScroll)], dark: true, torch: true
      wall = nil.as({Int32, Int32}?)
      game.floor.each do |column, row, tile|
        next if wall
        next unless tile.terrain.rock?
        next if game.knowledge.seen? column, row

        wall = {column, row} if walling? game, column, row
      end
      raise "no unseen wall" unless wall

      game.read 'a'

      expect(game.knowledge[wall[0], wall[1]].try &.terrain)
        .to eq game.floor.terrain(wall[0], wall[1])
    end

    it "says nothing about the floors and the doors" do
      game = carrying [Item.new(Kind::MappingScroll)], dark: true, torch: true
      before = game.knowledge.size

      game.read 'a'

      learned = 0
      game.floor.each do |column, row, tile|
        next unless game.knowledge.seen? column, row

        learned += 1
        expect(tile.terrain.rock?).to be_true
      end

      expect(learned).to be > before
      expect(learned).to be < game.floor.columns * game.floor.rows
    end

    # A floor cut out of thick rock. The shipped one is an outline one
    # square thick, so every wall in it touches something walkable.
    it "says nothing about the rock behind the walls" do
      floor = Floor.parse "block", "#####\n#####\n##.##\n#####\n#####"
      Playing.daylight floor
      player = Player.new floor.id, 2, 2
      game = Game.new World.new(SEED, {floor.id => floor}), player,
        lore: Lore.roll(Rng.new SEED)
      player.inventory.add Item.new(Kind::MappingScroll)

      game.read 'a'

      expect(game.knowledge.seen? 1, 1).to be_true
      expect(game.knowledge.seen? 0, 0).to be_false
      expect(game.knowledge.seen? 4, 4).to be_false
    end

    # The scroll records the terrain and what is fixed to it, and nothing
    # that is lying about.
    it "says nothing about what is lying on the floor" do
      game = carrying [Item.new(Kind::MappingScroll)], dark: true, torch: true
      game.floor.drop 10, 4, Item.new(Kind::LongSword)

      game.read 'a'

      expect(game.knowledge[10, 4].try &.shown).to be_nil
    end

    # A dark hall with a fountain and a down staircase at the far end, out
    # of the torch's reach.
    def watered(blessing : Roguelike::Blessing) : Game
      floor = Floor.parse "watered", "############\n#<........{#\n#.........>#\n############"
      player = Player.new floor.id, 1, 1
      game = Game.new World.new(SEED, {floor.id => floor}), player,
        lore: Lore.roll(Rng.new SEED)
      player.inventory.add Item.new(Kind::MappingScroll, blessing: blessing)
      player.inventory.add Playing.torch
      game
    end

    it "remembers a fountain the character has never seen, whatever its blessing" do
      Roguelike::Blessing.each do |blessing|
        game = watered blessing
        expect(game.knowledge.seen? 10, 1).to be_false

        game.read 'a'

        expect(game.knowledge[10, 1].try &.terrain).to eq Roguelike::Terrain::Fountain
      end
    end

    it "never shows the stairs, whatever its blessing" do
      Roguelike::Blessing.each do |blessing|
        game = watered blessing

        game.read 'a'

        expect(game.knowledge.seen? 10, 2).to be_false
      end
    end

    it "uses the scroll up" do
      game = carrying [Item.new(Kind::MappingScroll)]

      game.read 'a'

      expect(game.player.inventory.has? 'a').to be_false
    end
  end

  # A scroll is words on paper.
  describe "reading in the dark" do
    it "refuses, and costs neither the scroll nor a turn" do
      game = carrying [Item.new(Kind::MappingScroll)], dark: true
      before = game.turn

      expect(game.read 'a').to be_false
      expect(game.player.inventory.has? 'a').to be_true
      expect(game.turn).to eq before
      expect(game.log.last?).to eq "It is too dark to read."
    end

    it "says so before anything is chosen" do
      game = carrying [] of Item, dark: true

      expect(game.cannot_read).to eq "It is too dark to read."
    end

    it "says nothing when the character carries a lit torch" do
      game = carrying [] of Item, dark: true, torch: true

      expect(game.cannot_read).to be_nil
    end

    it "reads by the light of a carried torch" do
      game = carrying [Item.new(Kind::MappingScroll)], dark: true, torch: true

      expect(game.read 'a').to be_true
      expect(game.player.inventory.has? 'a').to be_false
    end

    it "reads by the light a wand of light left behind" do
      game = carrying [Item.new(Kind::LightWand), Item.new(Kind::MappingScroll)],
        dark: true
      expect(game.cannot_read).not_to be_nil

      game.zap 'a'

      expect(game.cannot_read).to be_nil
      expect(game.read 'b').to be_true
    end

    it "stops the character reading once the torch goes out" do
      game = carrying [Item.new(Kind::MappingScroll)], dark: true, torch: true
      torch = game.player.inventory['b']
      expect(game.cannot_read).to be_nil

      torch.try &.douse

      expect(game.cannot_read).to eq "It is too dark to read."
    end

    it "leaves drinking and zapping alone" do
      game = carrying [Item.new(Kind::HealingPotion), Item.new(Kind::LightWand)],
        dark: true, hit_points: hp(1)

      expect(game.quaff 'a').to be_true
      expect(game.zap 'b').to be_true
    end
  end

  describe "a scroll of identify" do
    it "names the item it is read on" do
      game = carrying [Item.new(Kind::IdentifyScroll), Item.new(Kind::HealingPotion)]

      game.read 'a', 'b'

      expect(game.lore.known? Kind::HealingPotion).to be_true
      expect(game.log.lines).to contain "It is an uncursed potion of healing."
    end

    it "is not offered another scroll of its own kind to name" do
      game = carrying [Item.new(Kind::IdentifyScroll),
                       Item.new(Kind::IdentifyScroll, blessing: Roguelike::Blessing::Blessed, blessing_known: true),
                       Item.new(Kind::HealingPotion)]
      game.enroll
      scroll = game.carried('a').try(&.id) || 0
      potion = game.carried('c').try(&.id) || 0

      choices = game.legal.select(Roguelike::Action::Read).select { |read| read.item == scroll }.map(&.choice)

      expect(choices).to eq [potion]
    end

    it "says whether the item is cursed" do
      cursed = Item.new Kind::HealingPotion, blessing: Roguelike::Blessing::Cursed
      game = carrying [Item.new(Kind::IdentifyScroll), cursed]

      game.read 'a', 'b'

      expect(cursed.blessing_known?).to be_true
      expect(game.log.lines.find(&.starts_with? "It is").to_s).to contain "cursed"
    end

    it "reveals the blessing on an item whose kind is known" do
      dagger = Item.new Kind::Dagger, blessing: Roguelike::Blessing::Blessed
      game = carrying [Item.new(Kind::IdentifyScroll), dagger]
      game.enroll
      scroll = game.carried('a').try(&.id) || 0

      choices = game.legal.select(Roguelike::Action::Read).select { |read| read.item == scroll }.map(&.choice)
      expect(choices).to eq [dagger.id]

      game.read 'a', 'b'

      expect(dagger.blessing_known?).to be_true
      expect(game.log.lines).to contain "It is a blessed dagger (+1.5, 3.3dps)."
    end

    it "is not offered an item with nothing left to learn" do
      dagger = Item.new Kind::Dagger, blessing_known: true
      game = carrying [Item.new(Kind::IdentifyScroll), dagger, Item.new(Kind::HealingPotion)]

      expect(game.identifiable('a').map(&.[0])).to eq ['c']
    end

    it "is refused, and kept, when known and there is nothing left to learn" do
      game = carrying [Item.new(Kind::IdentifyScroll), Item.new(Kind::Dagger, blessing_known: true)]
      game.lore.learn Kind::IdentifyScroll
      game.enroll
      turn = game.turn

      expect(game.read 'a').to be_false
      expect(game.player.inventory.has? 'a').to be_true
      expect(game.turn).to eq turn
      expect(game.log.lines).to contain "There is nothing you do not know about what you carry."
      expect(game.legal.select(Roguelike::Action::Read)).to be_empty
    end

    it "is read and named when unknown and there is nothing left to learn" do
      game = carrying [Item.new(Kind::IdentifyScroll), Item.new(Kind::Dagger, blessing_known: true)]
      game.enroll
      turn = game.turn
      look = game.lore.unknown_name(Kind::IdentifyScroll)
      expect(look).not_to be_nil

      expect(game.legal.select(Roguelike::Action::Read).size).to eq 1
      expect(game.read 'a').to be_true
      expect(game.player.inventory.has? 'a').to be_false
      expect(game.turn).to be > turn
      expect(game.lore.known? Kind::IdentifyScroll).to be_true
      expect(game.log.lines).to contain "You learn that #{look} is a scroll of identify."
      expect(game.log.lines).not_to contain "There is nothing you do not know about what you carry."
    end

    it "is refused by the action, which spends nothing" do
      game = carrying [Item.new(Kind::IdentifyScroll)]
      game.lore.learn Kind::IdentifyScroll
      game.enroll
      turn = game.turn

      found = game.perform Roguelike::Action::Read.new(game.carried('a').try(&.id) || 0)

      expect(found.refused?).to be_true
      expect(game.turn).to eq turn
      expect(game.player.inventory.has? 'a').to be_true
    end

    it "is refused when blessed, known and there is nothing left to learn" do
      game = carrying [Item.new(Kind::IdentifyScroll, blessing: Roguelike::Blessing::Blessed)]
      game.lore.learn Kind::IdentifyScroll

      expect(game.read 'a').to be_false
      expect(game.player.inventory.has? 'a').to be_true
    end

    # A refusal that depended on the hidden curse would give the curse away.
    it "is refused when cursed, known and there is nothing left to learn" do
      game = carrying [Item.new(Kind::IdentifyScroll, blessing: Roguelike::Blessing::Cursed)]
      game.lore.learn Kind::IdentifyScroll

      expect(game.read 'a').to be_false
      expect(game.player.inventory.has? 'a').to be_true
    end

    it "names everything carried when blessed, and asks nothing" do
      dagger = Item.new Kind::Dagger, blessing: Roguelike::Blessing::Cursed
      wand = Item.new Kind::LightWand
      game = carrying [Item.new(Kind::IdentifyScroll, blessing: Roguelike::Blessing::Blessed),
                       Item.new(Kind::HealingPotion), dagger, wand]

      expect(game.choice_needed? 'a').to be_false

      game.read 'a'

      expect(game.lore.known? Kind::HealingPotion).to be_true
      expect(game.lore.known? Kind::LightWand).to be_true
      expect(game.player.inventory.items.all? { |_letter, item| item.blessing_known? }).to be_true
      expect(game.log.lines).to contain "You now know all about 3 of them."
    end

    it "picks its own target when cursed" do
      dagger = Item.new Kind::Dagger, blessing: Roguelike::Blessing::Blessed
      game = carrying [Item.new(Kind::IdentifyScroll, blessing: Roguelike::Blessing::Cursed), dagger]

      expect(game.choice_needed? 'a').to be_false

      game.read 'a'

      expect(dagger.blessing_known?).to be_true
      expect(game.log.lines.any? &.starts_with?("The scroll picks out")).to be_true
    end

    # The wand keeps the second read from being refused once the potion is
    # known.
    it "says so when the character already knew" do
      game = carrying [
        Item.new(Kind::IdentifyScroll, count: 2),
        Item.new(Kind::HealingPotion),
        Item.new(Kind::LightWand),
      ]

      game.read 'a', 'b'
      game.read 'a', 'b'

      expect(game.log.lines.last?.to_s).to contain "knew that already"
    end
  end

  describe "a wand of light" do
    it "leaves the floor glowing where the character stood" do
      game = carrying [Item.new(Kind::LightWand)], dark: true
      expect(game.floor.glow_at 3, 1).to eq 0

      game.zap 'a'

      expect(game.floor.glow_at 3, 1).to be > 0
    end

    it "lights the room and keeps it lit with no torch" do
      game = carrying [Item.new(Kind::LightWand)], dark: true
      expect(game.sight.lit? 4, 1).to be_false

      game.zap 'a'

      expect(game.sight.lit? 4, 1).to be_true
    end

    it "leaves the walls alone and lets the glow spill onto them" do
      game = carrying [Item.new(Kind::LightWand)], dark: true

      game.zap 'a'

      expect(game.floor.glow_at 0, 1).to eq 0
      expect(game.sight.lit? 0, 1).to be_true
    end

    it "does not light the far end of the hall" do
      game = carrying [Item.new(Kind::LightWand)], dark: true

      game.zap 'a'

      expect(game.floor.glow_at 10, 1).to eq 0
    end

    it "stays lit after the run is written out and read back" do
      game = carrying [Item.new(Kind::LightWand)], dark: true
      game.zap 'a'

      again = Game.from_json game.to_json

      expect(again.floor.glow_at 3, 1).to be > 0
    end
  end

  describe "a wand of striking" do
    it "hits a creature in the line" do
      game = carrying [Item.new(Kind::StrikingWand)]
      game.floor.place goblin({6, 1}, hit_points: hp(200))

      game.zap 'a', EAST

      said = game.log.lines.find(&.includes? "goblin fighter").to_s
      expect(said).to match /bolt (hits|misses) the goblin/
    end

    it "kills a creature it takes to zero" do
      game = carrying [Item.new(Kind::StrikingWand, charges: 40)]
      game.floor.place goblin({6, 1}, hit_points: hp(3))

      40.times { game.zap 'a', EAST }

      expect(game.log.lines).to contain "You kill the goblin fighter."
    end

    it "leaves nothing on the floor" do
      game = carrying [Item.new(Kind::StrikingWand)]

      game.zap 'a', EAST

      expect(game.floor.items(*EAST).empty?).to be_true
    end

    it "says what it hit when there was no creature" do
      game = carrying [Item.new(Kind::StrikingWand)]

      game.zap 'a', EAST

      expect(game.log.lines.any? &.starts_with? "The bolt strikes").to be_true
    end

    it "goes nowhere with no square to aim at" do
      game = carrying [Item.new(Kind::StrikingWand)]

      game.zap 'a'

      expect(game.log.lines).to contain "The bolt goes nowhere."
    end
  end

  describe "charges" do
    it "gives a new wand what its kind says" do
      expect(Item.new(Kind::LightWand).charges).to eq Kind::LightWand.charges
    end

    it "uses one up per zap" do
      game = carrying [Item.new(Kind::LightWand)]
      before = charges game, 'a'

      game.zap 'a'

      expect(charges game, 'a').to eq before - 1
    end

    it "keeps the wand in the inventory" do
      game = carrying [Item.new(Kind::LightWand)]

      game.zap 'a'

      expect(game.player.inventory.has? 'a').to be_true
    end

    it "says so once it is spent" do
      game = carrying [Item.new(Kind::LightWand, charges: 1)]

      game.zap 'a'
      before = game.log.lines.size
      game.zap 'a'

      expect(game.log.lines[before..].last?.to_s).to contain "Nothing happens"
    end

    # A person cannot know a wand is empty until they try it. Trying takes
    # the turn.
    it "still costs a turn once it is spent" do
      game = carrying [Item.new(Kind::LightWand, charges: 0)]
      before = game.turn

      expect(game.zap 'a').to be_true
      expect(game.turn).to eq before + 1
    end

    it "refuses anything that is not a wand" do
      game = carrying [Item.new(Kind::Dagger)]
      before = game.turn

      expect(game.zap 'a').to be_false
      expect(game.turn).to eq before
    end
  end

  describe "the stream a use rolls on" do
    # A potion rolls on its own stream. The swings that follow it come up the
    # same as they would have.
    it "leaves the swings where they were" do
      plain = carrying
      drinking = carrying [Item.new(Kind::HealingPotion)]
      drinking.quaff 'a'

      [plain, drinking].each do |game|
        game.floor.place goblin({2, 1}, hit_points: hp(500))
        3.times { game.step Roguelike::Direction::East }
      end

      expect(plain.blows).to eq drinking.blows
      expect(plain.log.lines.select(&.includes? "goblin fighter"))
        .to eq drinking.log.lines.select(&.includes? "goblin fighter")
    end

    it "counts every use" do
      game = carrying [Item.new(Kind::HealingPotion, count: 3)]

      3.times { game.quaff 'a' }

      expect(game.uses).to eq 3
    end

    it "carries the count through serialization" do
      game = carrying [Item.new(Kind::HealingPotion, count: 2)]
      game.quaff 'a'

      expect(Game.from_json(game.to_json).uses).to eq game.uses
    end
  end
end
