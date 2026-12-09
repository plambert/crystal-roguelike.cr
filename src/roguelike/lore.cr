require "json"
require "../roguelike"

module Roguelike
  # What a run looks like, and what the character has found out about it.
  #
  # A potion is a color until somebody drinks one. The color is rolled per
  # run, so a swirly potion is the same thing all game and a different thing
  # in the next game. A person who learned the colors once would otherwise
  # never have to learn them again.
  #
  # Identification is per kind. Drinking one swirly potion names every swirly
  # potion.
  class Lore
    include JSON::Serializable

    # The stream the appearances are rolled from.
    DOMAIN = "appearance"

    # What a potion looks like before anybody drinks one.
    POTION_LOOKS = %w[swirly murky bubbling fizzy cloudy smoky golden silver
      ruby emerald inky pearly milky dark bright]

    # What color an oil is. An oil is a potion, but its look is its own, so
    # adding an oil leaves the color of every potion where it was.
    OIL_LOOKS = %w[orange amber green blue red yellow violet black brown pink]

    # What a wand is made of.
    WAND_LOOKS = %w[oak iron glass bone silver crystal ebony copper bronze
      walnut brass tin]

    # What is written on a scroll.
    SCROLL_LOOKS = %w[ZELGO MER JUYED GARVEN THARR VENZAR KIRJE ELBIB YLOH
      VERR PRIRUTSENIE ANDOVA HACKEM MUCK VELOX NEB DAIYEN FOOLS XIXAXA
      XOXAXA GNIK SISI TEMOV FOOBIE BLETCH]

    # What the amulet is called. `.amulet` picks one per run from the seed.
    AMULETS = [
      "The Mighty Amulet of MacGuffin",
      "The Dire Amulet of Direness",
      "The One, True Amulet",
      "The Fabled Amulet of Plot Device",
      "The Amulet of Unspecified Power",
      "The Ancient Amulet of Antiquity",
      "The Extremely Important Amulet",
      "The Amulet at the Bottom of the Dungeon",
      "The Legendary Amulet of Legend",
      "The Amulet of Gosh, Whatever, Sheesh",
    ]

    # The stream the amulet's name is drawn from.
    AMULET_DOMAIN = "amulet"

    # What each disguised kind looks like this run.
    @[JSON::Field(converter: Roguelike::Sorted(Hash(Roguelike::ItemKind, String)))]
    getter appearances : Hash(ItemKind, String)

    # Which kinds the character has found out.
    @[JSON::Field(converter: Roguelike::Sorted(Set(Roguelike::ItemKind)))]
    getter known : Set(ItemKind)

    # Whether this lore names every item in full, hidden affixes included.
    # Only `#revealed` sets it, and a save never holds it.
    @[JSON::Field(ignore: true)]
    @all_seen : Bool = false

    # What the amulet is called this run.
    #
    # A save never holds it. `Game` sets it from the world's seed, which the
    # save does hold, so a loaded run and a replay name the amulet the same.
    @[JSON::Field(ignore: true)]
    property amulet : String = AMULETS.first

    def initialize(@appearances : Hash(ItemKind, String) = {} of ItemKind => String,
                   @known : Set(ItemKind) = Set(ItemKind).new)
    end

    # Rolls the appearances for a run on *rng*.
    #
    # The stream is derived by name, so the appearances do not depend on what
    # anything else rolled first.
    def self.roll(rng : Rng) : Lore
      stream = rng.derive DOMAIN
      table = {} of ItemKind => String

      POOLS.each do |pool|
        kinds = pool.kinds
        if kinds.size > pool.looks.size
          raise ArgumentError.new "#{pool.name} has #{kinds.size} kinds and " \
                                  "#{pool.looks.size} looks to disguise them with"
        end

        looks = pool.looks.shuffle stream
        kinds.each_with_index { |kind, index| table[kind] = looks[index] }
      end

      new table
    end

    # The amulet's name for a run on *seed*.
    #
    # It draws on a stream of its own, derived from the seed by name, so no
    # other roll of the run moves.
    def self.amulet(seed : UInt64) : String
      AMULETS[Rng.new(seed).derive(AMULET_DOMAIN).below(AMULETS.size)]
    end

    # What *kind* is called when it is a proper name.
    def proper_name(kind : ItemKind) : String
      kind.amulet? ? @amulet : kind.label
    end

    # One set of disguised kinds and the looks they are dealt from.
    record Pool, name : String, looks : Array(String), oil : Bool, item_class : ItemClass do
      # The kinds dealt a look from this pool, in enum order.
      def kinds : Array(ItemKind)
        ItemKind.of_class(item_class).select { |kind| kind.oil? == oil }
      end
    end

    # The pools in the order `.roll` deals them. Each one shuffles on the
    # same stream, so a new pool goes last and leaves the others alone.
    POOLS = [
      Pool.new("potions", POTION_LOOKS, false, ItemClass::Potion),
      Pool.new("wands", WAND_LOOKS, false, ItemClass::Wand),
      Pool.new("scrolls", SCROLL_LOOKS, false, ItemClass::Scroll),
      Pool.new("oils", OIL_LOOKS, true, ItemClass::Potion),
    ]

    # Deals a look to any disguised kind a save has none for.
    #
    # A save from before a kind existed holds no look for it. The kind takes
    # the first look in its pool that no other kind has. That rolls nothing,
    # so loading a save never moves a stream. A lore with no looks at all,
    # which a floor built by hand for a spec has, is left with none.
    def after_initialize : Nil
      return if @appearances.empty?

      POOLS.each do |pool|
        pool.kinds.each do |kind|
          next if @appearances.has_key? kind

          taken = @appearances.values.to_set
          pool.looks.find { |look| !taken.includes? look }.try { |look| @appearances[kind] = look }
        end
      end
    end

    # What *kind* looks like. `nil` for a kind nobody has to find out.
    def appearance(kind : ItemKind) : String?
      @appearances[kind]?
    end

    # Whether the character knows what *kind* is.
    #
    # A kind nobody has to find out is known from the start.
    def known?(kind : ItemKind) : Bool
      return true unless kind.disguised?

      @known.includes? kind
    end

    # A copy that knows every kind and names every affix.
    #
    # The screen a run ends with names what the character was carrying whether
    # or not they ever found out what it was. A person who died holding a wand
    # they never zapped is told what it was.
    def revealed : Lore
      found = Lore.new @appearances.dup, ItemKind.values.to_set
      found.amulet = @amulet
      found.see_all
      found
    end

    # Makes this lore name every affix.
    protected def see_all : Nil
      @all_seen = true
    end

    # Records that the character has found out what *kind* is. Answers whether
    # that was news.
    def learn(kind : ItemKind) : Bool
      return false unless kind.disguised?
      return false if @known.includes? kind

      @known << kind
      true
    end

    # What *item* is called.
    #
    #     a damaged short sword
    #     a blessed masterwork keen dagger of piercing
    #     3 cursed arrows
    #     a swirly potion
    #     a potion of healing
    #
    # An item the character has not identified shows its obvious affixes
    # and no others. See `Item#shown_affixes`.
    #
    # *blessing* false leaves the blessing word out, however much the
    # character knows. A line that has already said a thing is cursed does
    # not want to call it "a cursed dagger" as well.
    # *identified* true names the kind whether or not the character has found
    # it out, and its hidden affixes too, and teaches them nothing by it. A scroll that says what it
    # destroyed says what it was; it does not say what color that kind comes
    # in for the rest of the run.
    #
    # *regard* says how well the character has made the item out. Anything
    # short of `Regard::Everything` writes the kind and no more: "a spear"
    # rather than "a cursed -2 spear", and "a scroll" rather than "a scroll
    # YLOH". The default makes everything out, so a caller that is
    # not about distance writes what it has always written.
    #
    # *numbers* ends the name of an identified weapon or piece of armor, or
    # of ammunition, with its numbers. See `.numbers`.
    def name(item : Item, blessing : Bool = true,
             identified : Bool = false,
             regard : Regard = Regard::Everything,
             numbers : Bool = false) : String
      noun = noun_for item, blessing, identified, regard, numbers
      return noun if item.kind.proper?
      return "#{item.count} #{noun}" if item.count > 1
      return noun if item.kind.uncountable?

      "#{Lore.article noun} #{noun}"
    end

    # What one of *kind* is called by somebody who has not found it out.
    #
    #     a scroll THARR
    #     an oak wand
    #
    # `nil` for a kind with no appearance.
    def unknown_name(kind : ItemKind) : String?
      return unless appearance kind

      noun = disguised_noun Item.new(kind), plural: false, blessing: false
      "#{Lore.article noun} #{noun}"
    end

    # :ditto:, without the article or the count.
    def noun_for(item : Item, blessing : Bool = true,
                 identified : Bool = false,
                 regard : Regard = Regard::Everything,
                 numbers : Bool = false) : String
      return proper_name(item.kind) if item.kind.proper?
      return Lore.food_name(item) if (item.food? || item.reagent? || item.refuse?) && regard.everything?

      noun = composed_noun item, blessing, identified, regard
      return noun unless numbers && regard.everything? && (identified || known?(item.kind))

      Lore.numbers(item).try { |found| "#{noun} #{found}" } || noun
    end

    # The numbers an item's name ends with, or `nil` for an item that has
    # none or is not identified. They are the item's own, with nothing of
    # its wielder's in them.
    #
    #     (+1.1, 3.9dps)      a melee weapon: to-hit and dps
    #     (+1.6, ×1.1)        a launcher: to-hit and draw
    #     (2.5–6.0)           ammunition or a thrown thing: damage
    #     (AC 6.2, DR 1.5)    armor: AC, and DR when it has any
    #
    # A blessing nobody knows adds nothing. See `Item#shown`.
    def self.numbers(item : Item) : String?
      return unless item.identified?

      shown = item.shown
      case item.kind.item_class
      when .melee?
        return unless shown.span

        "(#{signed shown.to_hit}, #{shown.per_turn}dps)"
      when .ranged_weapon?
        "(#{signed shown.to_hit}, #{shown.draw})"
      when .ammunition?, .thrown?
        shown.span.try { |span| "(#{span})" }
      when .armor?
        shown.dr.zero? ? "(AC #{shown.ac})" : "(AC #{shown.ac}, DR #{shown.dr})"
      end
    end

    # *value* with its sign, as in "+1.5".
    private def self.signed(value : Fixed) : String
      value < Fixed::ZERO ? value.to_s : "+#{value}"
    end

    private def composed_noun(item : Item, blessing : Bool,
                              identified : Bool, regard : Regard) : String
      kind = item.kind
      plural = item.count > 1

      return Lore.bare_noun item, plural unless regard.everything?

      unless identified || known?(kind)
        return disguised_noun item, plural, blessing
      end

      words = [] of String
      words << item.blessing.label if blessing &&
                                      (identified || item.blessing_known?)
      words << (item.condition.label || "") unless item.condition.plain?
      item.quality_word.try { |word| words << word }
      words << item.size.word unless item.size.medium?
      shown = shown_affixes item, identified
      words.concat Lore.affix_words(shown, AffixForm::Prefix)
      words << (plural ? kind.plural : kind.label)
      words.concat Lore.affix_words(shown, AffixForm::Suffix)

      words.reject(&.empty?).join ' '
    end

    # The affixes the name of *item* shows. All of them with *identified*
    # or on a lore that `#revealed` made, and `Item#shown_affixes` otherwise.
    private def shown_affixes(item : Item, identified : Bool) : Array(Affix)
      identified || @all_seen ? item.affixes : item.shown_affixes
    end

    # The names of the affixes of *form* in *affixes*.
    def self.affix_words(affixes : Array(Affix), form : AffixForm) : Array(String)
      affixes.compact_map { |affix| affix.kind.name if affix.kind.facts.form == form }
    end

    # What an unidentified item is called.
    #
    # A known blessing still shows. A character can be told a potion is cursed
    # without being told what is in it.
    private def disguised_noun(item : Item, plural : Bool,
                               blessing : Bool = true) : String
      kind = item.kind
      look = appearance kind
      noun = look ? looking(kind, look, plural) : (plural ? kind.plural : kind.label)

      blessing && item.blessing_known? ? "#{item.blessing.label} #{noun}" : noun
    end

    # What one or several of *kind* that look like *look* are called.
    private def looking(kind : ItemKind, look : String, plural : Bool) : String
      return (plural ? "vials of #{look} oil" : "vial of #{look} oil") if kind.oil?

      case kind.item_class
      when .potion? then plural ? "#{look} potions" : "#{look} potion"
      when .wand?   then plural ? "#{look} wands" : "#{look} wand"
      when .scroll? then plural ? "scrolls #{look}" : "scroll #{look}"
      else               plural ? kind.plural : kind.label
      end
    end

    # What *item* is called by somebody who made out its kind and no more.
    #
    #     spear
    #     scroll
    #     potion
    #
    # A thing that is what it looks like keeps its own name: a spear is a
    # spear from any distance, and so is chain mail. A potion, a wand and a
    # scroll are a bottle, a stick and a sheet until somebody is near enough
    # to read them, so each of those is called by its class.
    def self.bare_noun(item : Item, plural : Bool = false) : String
      kind = item.kind

      case kind.item_class
      when .potion? then plural ? "potions" : "potion"
      when .wand?   then plural ? "wands" : "wand"
      when .scroll? then plural ? "scrolls" : "scroll"
      else               food_noun item, plural
      end
    end

    # What a food is called, made out whole: no blessing, and how fresh it
    # is in place of a condition.
    def self.food_name(item : Item) : String
      (food_words(item) << food_noun(item, item.count > 1)).join ' '
    end

    # The words before a food's name: how fresh it is and whether it has
    # been bitten. None for anything that is not food.
    #
    # A name that holds "fresh" says how fresh the food is by itself, so it
    # gets no freshness word in front.
    def self.food_words(item : Item) : Array(String)
      found = [] of String
      return found unless item.food?

      item.freshness.label.try { |word| found << word } unless freshened? item.kind.label
      found << "partly eaten" if item.bitten?
      found
    end

    # What *item* is called, without any word before it. A corpse names the
    # creature it was.
    def self.food_noun(item : Item, plural : Bool) : String
      kind = item.kind
      noun = freshened (plural ? kind.plural : kind.label), item
      creature = item.creature
      creature ? "#{creature.label} #{noun}" : noun
    end

    # Whether *name* holds the word "fresh".
    def self.freshened?(name : String) : Bool
      name.split(' ').includes? Freshness::Fresh.word
    end

    # *name* with the word "fresh" in it changed to how fresh *item* is.
    #
    #     piece of fresh meat
    #     piece of stale meat
    #     piece of rotten meat
    #
    # A name without the word comes back as it was.
    def self.freshened(name : String, item : Item) : String
      return name unless item.food? && freshened?(name)

      name.split(' ').map { |word| word == Freshness::Fresh.word ? item.freshness.word : word }.join ' '
    end

    # Words that start with a vowel letter and take `a` anyway.
    #
    # The letter is not the sound. "unicorn" and "one-handed" both start with
    # a consonant sound. The list is short because the catalog is short, and
    # a word added to one is added to the other.
    CONSONANT_SOUNDS = %w[uni use uso eu one]

    # `a` or `an`, by the sound *noun* starts with.
    def self.article(noun : String) : String
      word = noun.downcase
      first = word[0]?
      return "a" unless first
      return "a" unless "aeiou".includes? first
      return "a" if CONSONANT_SOUNDS.any? { |sound| word.starts_with? sound }

      "an"
    end

    # *words* joined with commas and a last "and".
    def self.listing(words : Array(String)) : String
      return words.join if words.size < 2

      "#{words[...-1].join ", "} and #{words.last}"
    end

    # *text* with its first letter in upper case and the rest as it was.
    #
    # `String#capitalize` lowers the rest, and an unread scroll's title is
    # written in capitals.
    def self.sentence(text : String) : String
      return text if text.empty?

      text[0].upcase + text[1..]
    end
  end
end
