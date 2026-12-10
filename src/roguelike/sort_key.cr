require "../roguelike"

module Roguelike
  class Lore
    # What a list sorted by name compares *item* by.
    #
    # The first part is the word that tells the item apart from others of
    # its class, then the class word:
    #
    #     identify, scroll of     a scroll of identify
    #     zelgo mer, scroll       an unread scroll ZELGO MER
    #     swirly, potion          a swirly potion nobody has drunk
    #     bread, loaf of          2 loaves of bread
    #     meat, piece of          a piece of stale meat
    #     goblin, corpse          a goblin corpse
    #     rapier                  a true rapier of piercing
    #
    # It comes from the item type and what the character knows, never from
    # the name on the screen. The count, the article, the plural, the
    # blessing, the condition and quality words, the freshness, the affixes
    # and the numbers are all left out of it. An item nobody has found out
    # is keyed by its look, so the order says nothing the name does not.
    #
    # The other parts break ties between items of the same first part. They
    # are the affix words with no affixes first, the size from small to
    # large, the quality and the condition best first, and food from fresh
    # to putrid with whole food before bitten. Each of these counts only
    # where the name shows it. The caller adds the list position last, so
    # equal keys keep the order they came in.
    #
    # *regard* short of `Regard::Everything` keys a potion, a wand or a
    # scroll by its class word alone, and breaks no ties, as the name does.
    def sort_key(item : Item, regard : Regard = Regard::Everything) : {String, String, Int32, Int32, Int32, Int32}
      kind = item.kind
      return {proper_name(kind).downcase, "", 0, 0, 0, 0} if kind.proper?

      unless regard.everything?
        word = kind.disguised? ? Lore.bare_noun(item) : Lore.type_key(item)
        return {word, "", 0, 0, 0, 0}
      end

      unless known? kind
        return {Lore.type_key(item), "", 0, 0, 0, 0} unless look = appearance kind

        word = kind.oil? ? "oil" : Lore.bare_noun(item)
        return {"#{look.downcase}, #{word}", "", 0, 0, 0, 0}
      end

      affixes = shown_affixes item, false
      words = Lore.affix_words(affixes, AffixForm::Prefix) + Lore.affix_words(affixes, AffixForm::Suffix)
      quality = kind.stacks? && kind.sized? ? -item.quality.value : 0
      food = item.food? ? item.freshness.value * 2 + (item.bitten? ? 1 : 0) : 0
      {Lore.type_key(item), words.join(' ').downcase, item.size.value, quality, -item.condition.value, food}
    end

    # The first part of `#sort_key` for an item the character knows.
    #
    # A type named "X of Y" is keyed "Y, X of". A corpse is keyed by the
    # creature it was, then "corpse". Any other type is keyed by its name.
    # The word "fresh" is left out, because the name on the screen puts how
    # fresh the food is in its place.
    def self.type_key(item : Item) : String
      label = item.kind.label.downcase
      if item.food? && freshened?(label)
        label = label.split(' ').reject(&.==(Freshness::Fresh.word)).join ' '
      end
      if creature = item.creature
        return "#{creature.label.downcase}, #{label}"
      end

      head, of, tail = label.partition(" of ")
      of.empty? ? label : "#{tail}, #{head} of"
    end
  end
end
