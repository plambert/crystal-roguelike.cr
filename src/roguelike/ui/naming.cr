require "../../crystal-roguelike"

module Roguelike::Ui
  # What an item is called where there is no room for what it is called.
  #
  # `Lore#name` writes the whole thing: "a blessed masterwork +1 chain mail".
  # The sidebar has 22 columns and a slot word takes six of them, so it writes
  # "mwk +1 chain" instead. Every word is shortened rather than left out, so
  # two items that read differently in full read differently here. The
  # blessing is the one word left out, because the sidebar draws it as a mark
  # in a column of its own.
  #
  # A tooltip and every menu write the whole name. This is for the column.
  #
  # A creature goes in the same column, so it is named here too.
  module Naming
    # What each condition is shortened to.
    CONDITIONS = {
      Condition::Damaged    => "dmg",
      Condition::Plain      => "",
      Condition::Masterwork => "mwk",
    }

    # The kinds whose own label is too long for a column.
    #
    # Everything else keeps its label. A dagger is a dagger in both.
    KINDS = {
      ItemKind::ShortSword         => "short swd",
      ItemKind::LongSword          => "long swd",
      ItemKind::PaddedJacket       => "padded",
      ItemKind::LeatherArmor       => "leather",
      ItemKind::ChainMail          => "chain",
      ItemKind::HealingPotion      => "healing potion",
      ItemKind::MinorHealingPotion => "minor heal potion",
      ItemKind::IdentifyScroll     => "identify scroll",
      ItemKind::MappingScroll      => "mapping scroll",
      ItemKind::BlessingScroll     => "blessing scroll",
      ItemKind::RemoveCurseScroll  => "uncurse scroll",
      ItemKind::TreasureScroll     => "treasure scroll",
      ItemKind::DetectionScroll    => "detect scroll",
      ItemKind::DarknessScroll     => "dark scroll",
      ItemKind::BlindnessScroll    => "blind scroll",
      ItemKind::TeleportScroll     => "teleport scroll",
      ItemKind::RepairScroll       => "repair scroll",
      ItemKind::HastePotion        => "haste potion",
      ItemKind::ResizingOil        => "resizing oil",
      ItemKind::SlowScroll         => "slow scroll",
      ItemKind::HasteScroll        => "haste scroll",
      ItemKind::LightWand          => "light wand",
      ItemKind::StrikingWand       => "striking wand",
      ItemKind::Gold               => "gold",
      ItemKind::Bread              => "bread",
      ItemKind::FreshMeat          => "fresh meat",
      ItemKind::DriedMeat          => "dried meat",
      ItemKind::DriedFruit         => "dried fruit",
      ItemKind::Berries            => "berries",
      ItemKind::Nuts               => "nuts",
      ItemKind::Cheese             => "cheese",
      ItemKind::Herbs              => "herbs",
      ItemKind::RottenFlesh        => "rotten flesh",
      ItemKind::Bones              => "bones",
      ItemKind::SnakeEyes          => "snake eyes",
      ItemKind::AntJelly           => "ant jelly",
    }

    # How many cells the field in front of a name takes at the narrowest.
    #
    # Two cells hold "an" and a count up to ninety-nine. A list with a
    # larger count widens the field on every one of its rows. The names then
    # stay in line.
    LEAD = 2

    # What goes in that field: the count, the article, or nothing.
    #
    # The field is blank for a kind that takes no article. "leather armor"
    # is not "a leather armor".
    def self.lead(lore : Lore, item : Item) : String
      return item.count.to_s if item.count > 1
      return "" if item.kind.uncountable? || item.kind.proper?

      Lore.article lore.noun_for(item, blessing: false)
    end

    # What *item* is called in a list. It is the whole name with the count,
    # the article and the blessing word left out.
    #
    # The count and the article are in the field `.lead` fills. The blessing
    # is a mark in a column of its own, and the word beside it would be the
    # same thing twice.
    def self.listed(lore : Lore, item : Item) : String
      lore.noun_for item, blessing: false, numbers: true
    end

    # What *item* is called, as *lore* knows it, short enough for a column.
    #
    #     14 fine arrow
    #     mwk chain
    #     swirly potion
    #     ZELGO MER scroll
    #
    # The count goes in front and the noun stays singular. "14 arrow" is one
    # column shorter than "14 arrows" and says the same thing in a list.
    #
    # The blessing is left out. Every row that writes this name draws the
    # blessing as a mark beside it, from `Palette.blessing`.
    #
    # *regard* says how well the character has made the item out. Anything
    # short of `Regard::Everything` writes the kind and no more. A cursed
    # damaged spear is "spear". The default makes everything out.
    def self.short(lore : Lore, item : Item,
                   regard : Regard = Regard::Everything) : String
      return lore.proper_name(item.kind) if item.kind.proper?

      words = [] of String
      words << item.count.to_s if item.count > 1

      if regard.everything?
        words << CONDITIONS[item.condition]
        item.quality_word.try { |word| words << word }
        words.concat Lore.food_words(item)
        words << Lore.freshened(noun(lore, item), item)
      else
        words << Lore.bare_noun item
      end

      words.reject(&.empty?).join ' '
    end

    # What *creature* is called, as *regard* has made it out, for a column.
    #
    #     goblin
    #     med shape
    #
    # A creature the character has made out to its kind or better is named by
    # its species. One they have only made out as an outline is named by how
    # big it is, because that is all that has reached them.
    def self.creature(creature : Monster, regard : Regard) : String
      return creature.label if regard >= Regard::Kind

      creature.kind.size.short
    end

    # What *item* is, without the count and without the variants.
    #
    # A kind nobody has found out is named by what it looks like: "swirly
    # potion" rather than "potion of healing". A kind with no look rolled for
    # it at all falls back to its own name, which is what a floor built by
    # hand for a spec gives.
    private def self.noun(lore : Lore, item : Item) : String
      kind = item.kind
      look = lore.known?(kind) ? nil : lore.appearance(kind)
      return KINDS[kind]? || kind.label unless look

      case kind.item_class
      when .potion? then kind.oil? ? "#{look} oil" : "#{look} potion"
      when .wand?   then "#{look} wand"
      when .scroll? then "#{look} scroll"
      else               KINDS[kind]? || kind.label
      end
    end
  end
end
