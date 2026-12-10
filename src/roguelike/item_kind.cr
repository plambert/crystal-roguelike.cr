require "json"
require "../roguelike"

module Roguelike
  # What sort of thing an item is.
  #
  # The class decides what a character can do with an item. A `Melee` weapon
  # goes in the hand. `Ammunition` goes in the quiver and needs a
  # `RangedWeapon`. `Thrown` needs nothing but an arm.
  enum ItemClass
    Melee
    RangedWeapon
    Ammunition
    Thrown
    Armor
    Potion
    Scroll
    Wand
    Light

    # Used on something else rather than worn, drunk or swung. A spike is
    # one. Nothing here goes in a slot.
    Tool

    # Coins. A character counts them rather than carrying them.
    Treasure

    # Worn about the neck. The one amulet there is ends the run.
    Amulet

    # Eaten. It goes in the food bag rather than the pack, and it spoils.
    Food

    # What is left of a creature that nothing eats and the food bag does not
    # hold. It goes in the pack and does not stack.
    Remains

    # A part of a beast worth eating for what it does. It goes in the food
    # bag like food and spoils the way fresh meat does. Each one gives a buff
    # of its own. `Parts::TABLE` holds which.
    Delicacy

    # A part of a beast that nothing eats, kept for alchemy. It goes in the
    # pack, stacks by kind and never spoils. It does nothing yet.
    Reagent

    # What spoiled food and dead flesh end as. Nothing eats it. It goes in
    # the pack, stacks and never spoils. It does nothing yet.
    Refuse

    # Whether level, quality and condition size this class's lines.
    def sized? : Bool
      melee? || ranged_weapon? || ammunition? || thrown? || armor?
    end

    # Whether a blessing or a curse can touch one of these.
    #
    # A blessing changes what a weapon, armor, a potion, a scroll, a wand or
    # a light does, and a curse holds one in a slot. Nothing in the game
    # reads the blessing of any other class. An item of another class is
    # always uncursed, and the character always knows it.
    def blessable? : Bool
      sized? || potion? || scroll? || wand? || light?
    end

    # Whether several of these are held as one entry with a count.
    #
    # Ammunition and thrown weapons stack because a person carries dozens.
    # Potions and scrolls stack because two potions of one kind are
    # interchangeable. Tools stack because one spike is the same as another.
    # Wands do not, because two wands have different charges left.
    def stacks? : Bool
      ammunition? || thrown? || potion? || scroll? || tool? || treasure? || food? ||
        delicacy? || reagent? || refuse?
    end

    # Whether a character has to find out what one of these is.
    #
    # A sword is a sword on sight. A potion is a color until somebody drinks
    # one.
    def disguised? : Bool
      potion? || scroll? || wand?
    end
  end

  # Where a piece of armor is worn.
  enum ArmorSlot
    Head
    Body
    Hands
    Feet
    Shield

    # What the slot is called, for a readout.
    def label : String
      to_s.downcase
    end
  end

  # How heavy the body armor is, which sets what a step and a melee blow
  # cost.
  #
  # `None` is no body armor. A cap, gloves, boots and a shield do not change
  # the class. A creature with nothing on its body walks in its hide, which
  # is a class of its own. The costs are in `Costs::PACES`.
  enum Bulk
    None
    Light
    Medium
    Heavy
    VeryHeavy

    # Plate armor.
    Plate

    # What the class is called, for a readout.
    def label : String
      very_heavy? ? "very heavy" : to_s.downcase
    end

    # What one step costs in this class, in energy.
    def step : Int32
      Costs::PACES[self][0]
    end

    # What this class adds to one melee blow, in energy.
    def blow : Int32
      Costs::PACES[self][1]
    end
  end

  # How well made an item is, or how badly worn.
  #
  # A condition changes what an item does and what it is called. A damaged
  # sword hits for less. A masterwork one hits for more.
  enum Condition
    Damaged
    Plain
    Masterwork

    # What this condition multiplies an item's sized lines by.
    def factor : Ratio
      case self
      in .damaged?    then Ratio.new 8_500
      in .plain?      then Ratio::ONE
      in .masterwork? then Ratio.new 11_000
      end
    end

    # The word that goes in an item's name. `nil` for a plain one, which is
    # called nothing at all.
    def label : String?
      case self
      in .damaged?    then "damaged"
      in .plain?      then nil
      in .masterwork? then "masterwork"
      end
    end
  end

  # Whether a god has touched an item, and which way.
  #
  # This is not the same thing as `Condition`. A condition is how well the
  # item was made and how worn it is. A blessing is what happens when it is
  # used, and whether it can be put down again.
  #
  # A blessing is hidden on each item until the character finds out. Two
  # identical swords may be blessed and cursed, so this cannot be learned per
  # kind the way a potion's color is.
  enum Blessing
    Cursed
    Uncursed
    Blessed

    # The word that goes in an item's name, once the character knows.
    def label : String
      to_s.downcase
    end

    # Whether the item refuses to be taken off or put down.
    def sticks? : Bool
      cursed?
    end

    # What this does to how strongly an item works, as a percentage.
    #
    # A cursed potion of healing puts back half and a blessed one puts back
    # double. The item still works: a curse makes a thing worse rather than
    # useless.
    def potency : Int32
      case self
      in .cursed?   then 50
      in .uncursed? then 100
      in .blessed?  then 200
      end
    end
  end

  # What a blessing adds to an item, on top of its kind's lines.
  #
  # *dr* is sized like the item's own DR. *lucky* adds to the lucky chance
  # of an attack made with the item. *lucky_shift* is added to the lucky
  # chance of an attack on its wearer, in basis points. *blow* replaces
  # what body armor adds to a melee blow.
  record BlessedLine,
    lucky : Chance = Chance::NEVER,
    dr : Fixed = Fixed::ZERO,
    dodge : Chance = Chance::NEVER,
    parry : Chance = Chance::NEVER,
    deflect : Chance = Chance::NEVER,
    lucky_shift : Int32 = 0,
    blow : Int32? = nil

  # Everything one kind of item is.
  #
  # *to_hit*, *span*, *draw*, *ac* and *dr* are level 1 values at quality 0,
  # and `Item` sizes them. *span* is what a melee weapon, ammunition or a
  # thrown thing hits for. *draw* is what a ranged weapon multiplies its
  # ammunition's span by. *damage* is the old dice, which only a door blow
  # and the observation read.
  #
  # *crit*, *crit_multiplier* and *penetration* are what a weapon adds to
  # an attack. *dodge*, *parry*, *parry_effects* and *deflect* are what a
  # piece of armor or a wielded weapon adds to a defense. Level and quality
  # never size these lines. *blessed* is what a blessing adds.
  record ItemFacts,
    label : String,
    plural : String,
    item_class : ItemClass,
    damage : Dice = Dice::NONE,
    to_hit : Fixed = Fixed::ZERO,
    span : Span? = nil,
    draw : Ratio = Ratio::ZERO,
    ac : Fixed = Fixed::ZERO,
    dr : Fixed = Fixed::ZERO,
    slot : ArmorSlot? = nil,
    bulk : Bulk = Bulk::None,
    ranged_weapon : ItemKind? = nil,
    charges : Int32 = 0,
    weight : Int32 = 10,
    light : Int32 = 0,
    range : Int32 = 0,
    melee_reach : Int32 = 1,
    swing : Int32 = Costs::TURN,
    effect : Effect = Effect::None,
    power : Dice = Dice::NONE,
    uncountable : Bool = false,
    proper : Bool = false,
    brittle : Bool = false,
    oil : Bool = false,
    metal : Bool = false,
    crit : Chance = Chance::NEVER,
    crit_multiplier : Ratio = Ratio::ZERO,
    penetration : Chance = Chance::NEVER,
    dodge : Chance = Chance::NEVER,
    parry : Chance = Chance::NEVER,
    parry_effects : Array(ParryEffect) = [] of ParryEffect,
    deflect : Chance = Chance::NEVER,
    blessed : BlessedLine = BlessedLine.new do
    # How far a thing nobody made for throwing goes, before its weight is
    # taken off.
    ARM = 10

    # How much weight costs one square of that.
    BURDEN = 20

    # How far a thing goes however heavy it is. It lands at the thrower's
    # feet.
    NEAR = 1

    # How far one of these goes when it is let go.
    #
    # A thing made for the job says so. A bow and a sling say how far they
    # shoot, and a dart and a rock say how far an arm sends them.
    #
    # Anything else goes as far as its weight allows. A dagger crosses a
    # room and a suit of chain mail goes one square.
    def reach : Int32
      return range if range > 0

      Math.max ARM - weight // BURDEN, NEAR
    end

    # Whether level, quality and condition size this kind's lines.
    def sized? : Bool
      item_class.sized?
    end

    # Whether several of these are held as one entry with a count.
    def stacks? : Bool
      item_class.stacks?
    end

    # Whether a character has to find out what one of these is.
    def disguised? : Bool
      item_class.disguised?
    end

    # Whether the name takes no article.
    def uncountable? : Bool
      uncountable
    end

    # Whether the label is a proper name.
    #
    # A proper name takes no article, no plural, and none of the blessing,
    # condition or quality words.
    def proper? : Bool
      proper
    end

    # Whether one of these can be set alight.
    def light? : Bool
      light > 0
    end

    # Whether one of these wears out from being fired or thrown.
    def brittle? : Bool
      brittle
    end

    # Whether this potion is an oil, which is put on an item rather than
    # drunk.
    def oil? : Bool
      oil
    end

    # Whether this armor is made of metal. An oil of resizing does nothing
    # to metal.
    def metal? : Bool
      metal
    end
  end

  # Every kind of item there is.
  #
  # A member is never removed and never reordered. A save file holds the
  # member name, and an old save has to keep meaning what it meant.
  enum ItemKind
    # Melee weapons.
    Dagger
    ShortSword
    LongSword
    Rapier
    Mace
    Spear

    # Ranged weapons and what they fire.
    Sling
    Bow
    Stone
    Arrow

    # Thrown by hand.
    Rock
    Dart

    # Armor.
    Cap
    LeatherArmor
    ChainMail
    Gloves
    Boots
    Shield

    # Drunk, read and zapped.
    HealingPotion
    IdentifyScroll
    MappingScroll
    LightWand
    StrikingWand

    # Carried for the light.
    Torch
    Candle

    # Counted rather than carried.
    Gold

    # Driven under a door.
    Spike

    # Read to bless one thing, or everything.
    BlessingScroll

    # Read to take a curse off.
    RemoveCurseScroll

    # Read to find the gold.
    TreasureScroll

    # Read to find what is lying about.
    DetectionScroll

    # Read to put the lights out.
    DarknessScroll

    # Read to blind something.
    BlindnessScroll

    # Read to go somewhere else on this floor.
    TeleportScroll

    # Read to take the damage out of something.
    RepairScroll

    # Drunk to move faster for a while.
    HastePotion

    # Read to hold a creature back.
    SlowScroll

    # Read to hurry one along.
    HasteScroll

    # What the run is for. Picking it up wins.
    Amulet

    # Drunk to heal a little. The character starts with one.
    MinorHealingPotion

    # Light body armor, quicker to walk in than leather.
    PaddedJacket

    # Food. `Food::FACTS` holds what each one feeds and how fast it spoils.
    Ration
    Bread
    Oatcake
    FreshMeat
    DriedMeat
    Sausage
    Apple
    DriedFruit
    Berries
    Nuts
    Cheese
    Turnip
    Herbs
    Mushroom

    # What a dead creature leaves. A corpse is eaten or cut up where it
    # lies. Bones have no use yet. Bones are `Remains` and go in the pack.
    # Rotten flesh is left by nothing now. A save that holds some turns it
    # into a `PutridMass` when it loads.
    Corpse
    RottenFlesh
    Bones

    # Parts of a beast, left beside its corpse by chance. `Parts::TABLE`
    # says which beast leaves which.
    WolfLiver
    BearHeart
    BoarLiver
    SnakeEyes
    AntJelly
    WolfFang
    BearClaw
    BoarTusk
    SnakeSkin
    AntMandible
    RatTail

    # What spoiled food and a rotted corpse end as. It is `Refuse` and goes
    # in the pack.
    PutridMass

    # Rubbed on armor that is not metal, to cut it for the character.
    ResizingOil

    # The heaviest body armor, and the only base kind with DR.
    PlateArmor

    # What this kind is.
    def facts : ItemFacts
      ItemKinds::FACTS[self]
    end

    # What one of these is called, when the character knows.
    def label : String
      facts.label
    end

    # What several are called.
    def plural : String
      facts.plural
    end

    # What sort of thing it is.
    def item_class : ItemClass
      facts.item_class
    end

    # Whether a blessing or a curse can touch one of these. See
    # `ItemClass#blessable?`.
    def blessable? : Bool
      item_class.blessable?
    end

    # What it does to whatever it hits.
    def damage : Dice
      facts.damage
    end

    # Its AC at level 1 and quality 0.
    def ac : Fixed
      facts.ac
    end

    # What it adds to the crit chance of an attack made with it.
    def crit : Chance
      facts.crit
    end

    # What it adds to the crit multiplier of an attack made with it.
    def crit_multiplier : Ratio
      facts.crit_multiplier
    end

    # How much of the target's DR an attack made with it ignores.
    def penetration : Chance
      facts.penetration
    end

    # What it adds to its wearer's dodge.
    def dodge : Chance
      facts.dodge
    end

    # What it adds to its holder's parry against a blow.
    def parry : Chance
      facts.parry
    end

    # What it does to an attacker whose blow it parried.
    def parry_effects : Array(ParryEffect)
      facts.parry_effects
    end

    # What it adds to its wearer's deflect against a missile.
    def deflect : Chance
      facts.deflect
    end

    # Where it is worn. `nil` for anything that is not armor.
    def slot : ArmorSlot?
      facts.slot
    end

    # How heavy it is as body armor. `None` for anything that is not body
    # armor.
    def bulk : Bulk
      facts.bulk
    end

    # What fires it. `nil` for anything that is not ammunition.
    def ranged_weapon : ItemKind?
      facts.ranged_weapon
    end

    # What this fires. `nil` for anything that is not a ranged weapon.
    #
    # The other way round from `#ranged_weapon`. The table names the weapon
    # the ammunition, because ammunition is what needs one.
    def ammunition : ItemKind?
      return unless item_class.ranged_weapon?

      ItemKind.values.find { |kind| kind.ranged_weapon == self }
    end

    # What one swing, shot or throw of this costs, in energy.
    def swing : Int32
      facts.swing
    end

    # How many times it can be used before it is spent.
    def charges : Int32
      facts.charges
    end

    # How far one of these throws light once it is lit. Zero for anything
    # that does not burn.
    def light : Int32
      facts.light
    end

    # Whether one of these can be set alight.
    def light? : Bool
      facts.light?
    end

    # How far one of these goes when it is thrown or fired.
    def reach : Int32
      facts.reach
    end

    # How many squares away one of these lands a blow.
    #
    # It is 1 for every kind in the game. A polearm is the kind that sets it
    # higher. A character with nothing in hand swings 1.
    def melee_reach : Int32
      facts.melee_reach
    end

    # What using one of these does. `None` for most things.
    def effect : Effect
      facts.effect
    end

    # How strong that effect is. The dice a potion heals for and the dice a
    # wand hits for.
    def power : Dice
      facts.power
    end

    # Whether level, quality and condition size this kind's lines.
    def sized? : Bool
      facts.sized?
    end

    # Whether one of these wears out from being fired or thrown.
    #
    # An arrow and a dart do. A stone and a rock do not.
    def brittle? : Bool
      facts.brittle?
    end

    # Whether several are held as one entry with a count.
    def stacks? : Bool
      facts.stacks?
    end

    # Whether a character has to find out what one of these is.
    def disguised? : Bool
      facts.disguised?
    end

    # Whether the name takes no article.
    #
    # "chain mail" is a substance and "boots" is a pair. Neither takes "a".
    def uncountable? : Bool
      facts.uncountable?
    end

    # Whether the label is a proper name.
    def proper? : Bool
      facts.proper?
    end

    # Whether this is an oil, put on an item rather than drunk.
    def oil? : Bool
      facts.oil?
    end

    # Whether this is armor made of metal.
    def metal? : Bool
      facts.metal?
    end

    # The key a JSON object uses for this kind.
    #
    # `Lore` holds a `Hash(ItemKind, String)`. A JSON object key has to be a
    # string, and a save file that held the member number would break the
    # first time a member was inserted.
    def to_json_object_key : String
      to_s
    end

    # :ditto:
    def self.from_json_object_key?(key : String) : ItemKind?
      parse? key
    end

    # Every kind of the given class.
    def self.of_class(item_class : ItemClass) : Array(ItemKind)
      values.select { |kind| kind.item_class == item_class }
    end
  end

  # The table behind `ItemKind`. An enum body cannot hold it.
  module ItemKinds
    # What a blessing adds to anything swung, shot or thrown.
    WEAPON_BLESSED = BlessedLine.new lucky: Chance.new(300)

    FACTS = {
      ItemKind::Dagger => ItemFacts.new("dagger", "daggers", ItemClass::Melee,
        damage: Dice.new(1, 4), to_hit: Fixed.new(150), span: Span.whole(1, 4),
        weight: 10, swing: 75, crit: Chance.new(400), blessed: WEAPON_BLESSED),
      ItemKind::ShortSword => ItemFacts.new("short sword", "short swords", ItemClass::Melee,
        damage: Dice.new(1, 6), to_hit: Fixed.whole(1), span: Span.whole(2, 5),
        weight: 30, swing: 100, crit: Chance.new(150), blessed: WEAPON_BLESSED),
      ItemKind::LongSword => ItemFacts.new("long sword", "long swords", ItemClass::Melee,
        damage: Dice.new(1, 8), to_hit: Fixed.whole(1),
        span: Span.new(Fixed.new(250), Fixed.new(650)),
        weight: 40, swing: 120, crit: Chance.new(100), blessed: WEAPON_BLESSED),
      ItemKind::Rapier => ItemFacts.new("rapier", "rapiers", ItemClass::Melee,
        damage: Dice.new(1, 6, 1), to_hit: Fixed.whole(2), span: Span.whole(3, 6),
        weight: 25, swing: 115, crit: Chance.new(300), parry: Chance.new(600),
        blessed: WEAPON_BLESSED),
      ItemKind::Mace => ItemFacts.new("mace", "maces", ItemClass::Melee,
        damage: Dice.new(1, 6, 1), to_hit: Fixed.new(50),
        span: Span.new(Fixed.new(350), Fixed.new(550), Spread::Centered),
        weight: 60, swing: 125, crit: Chance.new(50),
        crit_multiplier: Ratio.new(5_000), penetration: Chance.new(2_000),
        blessed: WEAPON_BLESSED),
      ItemKind::Spear => ItemFacts.new("spear", "spears", ItemClass::Melee,
        damage: Dice.new(1, 8), to_hit: Fixed.whole(1), span: Span.whole(2, 7, Spread::Even),
        weight: 50, swing: 125, crit: Chance.new(100), blessed: WEAPON_BLESSED),

      ItemKind::Sling => ItemFacts.new("sling", "slings",
        ItemClass::RangedWeapon, to_hit: Fixed.new(50), draw: Ratio.new(13_000), weight: 5,
        range: 12, crit: Chance.new(100), blessed: WEAPON_BLESSED),
      ItemKind::Bow => ItemFacts.new("bow", "bows",
        ItemClass::RangedWeapon, to_hit: Fixed.whole(1), draw: Ratio.new(11_000), weight: 30,
        range: 16, swing: 120, crit: Chance.new(200), blessed: WEAPON_BLESSED),
      ItemKind::Stone => ItemFacts.new("stone", "stones", ItemClass::Ammunition,
        damage: Dice.new(1, 4), span: Span.whole(1, 4, Spread::Even),
        ranged_weapon: ItemKind::Sling, weight: 5, blessed: WEAPON_BLESSED),
      ItemKind::Arrow => ItemFacts.new("arrow", "arrows", ItemClass::Ammunition,
        damage: Dice.new(1, 6), span: Span.whole(1, 6, Spread::Even),
        ranged_weapon: ItemKind::Bow, weight: 2, brittle: true, blessed: WEAPON_BLESSED),

      ItemKind::Rock => ItemFacts.new("rock", "rocks", ItemClass::Thrown,
        damage: Dice.new(1, 3), span: Span.whole(1, 3, Spread::Even), weight: 10,
        range: 10, blessed: WEAPON_BLESSED),
      ItemKind::Dart => ItemFacts.new("dart", "darts", ItemClass::Thrown,
        damage: Dice.new(1, 4), span: Span.whole(1, 4, Spread::Even), weight: 2,
        range: 14, brittle: true, blessed: WEAPON_BLESSED),

      ItemKind::Cap => ItemFacts.new("cap", "caps", ItemClass::Armor,
        ac: Fixed.new(60), slot: ArmorSlot::Head, weight: 10,
        blessed: BlessedLine.new(lucky_shift: -50)),
      ItemKind::PaddedJacket => ItemFacts.new("padded jacket", "padded jackets",
        ItemClass::Armor, ac: Fixed.new(120), slot: ArmorSlot::Body, bulk: Bulk::Light,
        weight: 50, dodge: Chance.new(600), blessed: BlessedLine.new(dodge: Chance.new(300))),
      ItemKind::LeatherArmor => ItemFacts.new("leather armor", "suits of leather armor",
        ItemClass::Armor, ac: Fixed.new(240), slot: ArmorSlot::Body, bulk: Bulk::Medium,
        weight: 100, uncountable: true, dodge: Chance.new(500),
        blessed: BlessedLine.new(dr: Fixed.new(30))),
      ItemKind::ChainMail => ItemFacts.new("chain mail", "suits of chain mail",
        ItemClass::Armor, ac: Fixed.new(450), slot: ArmorSlot::Body, bulk: Bulk::Heavy,
        weight: 300, uncountable: true, metal: true, blessed: BlessedLine.new(dr: Fixed.new(50))),
      ItemKind::PlateArmor => ItemFacts.new("plate armor", "suits of plate armor",
        ItemClass::Armor, ac: Fixed.whole(6), dr: Fixed.new(150), slot: ArmorSlot::Body,
        bulk: Bulk::Plate, weight: 400, uncountable: true, metal: true,
        blessed: BlessedLine.new(blow: 25)),
      ItemKind::Gloves => ItemFacts.new("gloves", "pairs of gloves", ItemClass::Armor,
        ac: Fixed.new(50), slot: ArmorSlot::Hands, weight: 10, uncountable: true,
        blessed: BlessedLine.new(parry: Chance.new(200))),
      ItemKind::Boots => ItemFacts.new("boots", "pairs of boots", ItemClass::Armor,
        ac: Fixed.new(50), slot: ArmorSlot::Feet, weight: 20, uncountable: true,
        dodge: Chance.new(200), blessed: BlessedLine.new(dodge: Chance.new(200))),
      ItemKind::Shield => ItemFacts.new("shield", "shields", ItemClass::Armor,
        ac: Fixed.whole(2), slot: ArmorSlot::Shield, weight: 60,
        parry: Chance.new(1_200), deflect: Chance.new(1_000),
        parry_effects: [ParryEffect.new(Chance.new(1_000), stun: Costs::TURN, source: "shield")],
        blessed: BlessedLine.new(deflect: Chance.new(300))),

      ItemKind::HealingPotion => ItemFacts.new("potion of healing", "potions of healing",
        ItemClass::Potion, weight: 20,
        effect: Effect::Heal, power: Dice.new(2, 4, 2)),
      ItemKind::MinorHealingPotion => ItemFacts.new("potion of minor healing",
        "potions of minor healing", ItemClass::Potion, weight: 20,
        effect: Effect::Heal, power: Dice.new(1, 4, 1)),
      ItemKind::IdentifyScroll => ItemFacts.new("scroll of identify", "scrolls of identify",
        ItemClass::Scroll, weight: 5, effect: Effect::Identify),
      ItemKind::MappingScroll => ItemFacts.new("scroll of magic mapping",
        "scrolls of magic mapping", ItemClass::Scroll, weight: 5,
        effect: Effect::MapFloor),
      ItemKind::LightWand => ItemFacts.new("wand of light", "wands of light",
        ItemClass::Wand, charges: 6, weight: 7, effect: Effect::Light),
      ItemKind::StrikingWand => ItemFacts.new("wand of striking", "wands of striking",
        ItemClass::Wand, charges: 5, weight: 7, range: 12,
        effect: Effect::Strike, power: Dice.new(2, 4)),

      ItemKind::Torch => ItemFacts.new("torch", "torches", ItemClass::Light,
        weight: 20, light: 6),
      ItemKind::Candle => ItemFacts.new("candle", "candles", ItemClass::Light,
        weight: 5, light: 3),

      ItemKind::Gold => ItemFacts.new("gold piece", "gold pieces", ItemClass::Treasure,
        weight: 1),

      ItemKind::Spike => ItemFacts.new("iron spike", "iron spikes", ItemClass::Tool,
        weight: 8),

      ItemKind::BlessingScroll => ItemFacts.new("scroll of blessing",
        "scrolls of blessing", ItemClass::Scroll, weight: 5,
        effect: Effect::Bless),
      ItemKind::RemoveCurseScroll => ItemFacts.new("scroll of remove curse",
        "scrolls of remove curse", ItemClass::Scroll, weight: 5,
        effect: Effect::RemoveCurse),
      ItemKind::TreasureScroll => ItemFacts.new("scroll of treasure detection",
        "scrolls of treasure detection", ItemClass::Scroll, weight: 5,
        effect: Effect::DetectTreasure),
      ItemKind::DetectionScroll => ItemFacts.new("scroll of item detection",
        "scrolls of item detection", ItemClass::Scroll, weight: 5,
        effect: Effect::DetectItems),
      ItemKind::DarknessScroll => ItemFacts.new("scroll of darkness",
        "scrolls of darkness", ItemClass::Scroll, weight: 5,
        effect: Effect::Darkness),
      ItemKind::BlindnessScroll => ItemFacts.new("scroll of blindness",
        "scrolls of blindness", ItemClass::Scroll, weight: 5,
        effect: Effect::Blind),
      ItemKind::TeleportScroll => ItemFacts.new("scroll of minor teleport",
        "scrolls of minor teleport", ItemClass::Scroll, weight: 5,
        effect: Effect::Teleport),
      ItemKind::RepairScroll => ItemFacts.new("scroll of repair",
        "scrolls of repair", ItemClass::Scroll, weight: 5,
        effect: Effect::Repair),
      ItemKind::HastePotion => ItemFacts.new("potion of haste",
        "potions of haste", ItemClass::Potion, weight: 20,
        effect: Effect::Haste, power: Dice.new(3, 6, 12)),
      ItemKind::SlowScroll => ItemFacts.new("scroll of slow monster",
        "scrolls of slow monster", ItemClass::Scroll, weight: 5,
        effect: Effect::Slow, power: Dice.new(4, 6, 20)),
      ItemKind::HasteScroll => ItemFacts.new("scroll of haste monster",
        "scrolls of haste monster", ItemClass::Scroll, weight: 5,
        effect: Effect::HasteOther, power: Dice.new(4, 6, 20)),
      ItemKind::Ration => ItemFacts.new("ration", "rations", ItemClass::Food, weight: 4),
      ItemKind::Bread  => ItemFacts.new("loaf of bread", "loaves of bread", ItemClass::Food,
        weight: 3),
      ItemKind::Oatcake   => ItemFacts.new("oatcake", "oatcakes", ItemClass::Food, weight: 2),
      ItemKind::FreshMeat => ItemFacts.new("piece of fresh meat", "pieces of fresh meat",
        ItemClass::Food, weight: 4),
      ItemKind::DriedMeat => ItemFacts.new("strip of dried meat", "strips of dried meat",
        ItemClass::Food, weight: 2),
      ItemKind::Sausage    => ItemFacts.new("sausage", "sausages", ItemClass::Food, weight: 3),
      ItemKind::Apple      => ItemFacts.new("apple", "apples", ItemClass::Food, weight: 2),
      ItemKind::DriedFruit => ItemFacts.new("handful of dried fruit",
        "handfuls of dried fruit", ItemClass::Food, weight: 1),
      ItemKind::Berries => ItemFacts.new("handful of berries", "handfuls of berries",
        ItemClass::Food, weight: 1),
      ItemKind::Nuts => ItemFacts.new("handful of nuts", "handfuls of nuts",
        ItemClass::Food, weight: 1),
      ItemKind::Cheese => ItemFacts.new("wedge of cheese", "wedges of cheese",
        ItemClass::Food, weight: 2),
      ItemKind::Turnip => ItemFacts.new("turnip", "turnips", ItemClass::Food, weight: 3),
      ItemKind::Herbs  => ItemFacts.new("bunch of herbs", "bunches of herbs",
        ItemClass::Food, weight: 1),
      ItemKind::Mushroom    => ItemFacts.new("mushroom", "mushrooms", ItemClass::Food, weight: 1),
      ItemKind::Corpse      => ItemFacts.new("corpse", "corpses", ItemClass::Food, weight: 150),
      ItemKind::RottenFlesh => ItemFacts.new("lump of rotten flesh", "lumps of rotten flesh",
        ItemClass::Food, weight: 4),
      ItemKind::Bones => ItemFacts.new("pile of bones", "piles of bones", ItemClass::Remains,
        weight: 3),
      ItemKind::Amulet => ItemFacts.new("The Mighty Amulet of MacGuffin",
        "The Mighty Amulet of MacGuffin", ItemClass::Amulet, weight: 5,
        proper: true),

      ItemKind::WolfLiver => ItemFacts.new("wolf liver", "wolf livers", ItemClass::Delicacy,
        weight: 2),
      ItemKind::BearHeart => ItemFacts.new("bear heart", "bear hearts", ItemClass::Delicacy,
        weight: 3),
      ItemKind::BoarLiver => ItemFacts.new("boar liver", "boar livers", ItemClass::Delicacy,
        weight: 2),
      ItemKind::SnakeEyes => ItemFacts.new("pair of snake eyes", "pairs of snake eyes",
        ItemClass::Delicacy, weight: 1),
      ItemKind::AntJelly => ItemFacts.new("glob of ant jelly", "globs of ant jelly",
        ItemClass::Delicacy, weight: 1),
      ItemKind::WolfFang => ItemFacts.new("wolf fang", "wolf fangs", ItemClass::Reagent,
        weight: 1),
      ItemKind::BearClaw => ItemFacts.new("bear claw", "bear claws", ItemClass::Reagent,
        weight: 1),
      ItemKind::BoarTusk => ItemFacts.new("boar tusk", "boar tusks", ItemClass::Reagent,
        weight: 2),
      ItemKind::SnakeSkin => ItemFacts.new("snakeskin", "snakeskins", ItemClass::Reagent,
        weight: 2),
      ItemKind::AntMandible => ItemFacts.new("ant mandible", "ant mandibles",
        ItemClass::Reagent, weight: 1),
      ItemKind::RatTail => ItemFacts.new("rat tail", "rat tails", ItemClass::Reagent,
        weight: 1),
      ItemKind::PutridMass => ItemFacts.new("putrid mass", "putrid masses", ItemClass::Refuse,
        weight: 1),

      ItemKind::ResizingOil => ItemFacts.new("oil of resizing", "oils of resizing",
        ItemClass::Potion, weight: 10, effect: Effect::Resize, oil: true),
    }
  end
end
