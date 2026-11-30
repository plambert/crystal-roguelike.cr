require "../../roguelike"

module Roguelike
  # The debug console and what it runs.
  #
  # Nothing here is reachable in a normal run. `--debug-console` builds the
  # panel and binds the key that opens it. Without the flag the panel is never
  # made and the key is never bound.
  module Debug
    # The words that name a blessing.
    BLESSINGS = {
      "cursed"   => Blessing::Cursed,
      "uncursed" => Blessing::Uncursed,
      "blessed"  => Blessing::Blessed,
    }

    # The words that name a condition. "mwk" is what a person types.
    CONDITIONS = {
      "damaged"    => Condition::Damaged,
      "plain"      => Condition::Plain,
      "masterwork" => Condition::Masterwork,
      "mwk"        => Condition::Masterwork,
    }

    # The words that cut a piece of armor for another size.
    SIZES = {
      "small"  => Size::Small,
      "medium" => Size::Medium,
      "large"  => Size::Large,
    }

    # The words that name a quality step.
    QUALITIES = {
      "crude"  => Ratio.new(Item::STEPS[0]),
      "rough"  => Ratio.new(Item::STEPS[1]),
      "fine"   => Ratio.new(Item::STEPS[3]),
      "superb" => Ratio.new(Item::STEPS[4]),
    }

    # The word that sets a torch or a candle alight.
    ALIGHT = "lit"

    # What *words* name, or a sentence saying why they name nothing.
    #
    # The parts come in this order and each one may be left out:
    #
    #     [count] [blessing] [condition] [quality] [lN] [lit] [size] [prefix] <kind> [suffix]
    #
    # So `l5 bow`, `mwk sh sword`, `12 fine arrow`, `cursed chain mail`,
    # `lit torch`, `small shield`, `keen dagger of piercing` and `pot heal`
    # all name something. `lN` is item level N. A size means nothing on
    # anything but armor. An affix the kind cannot carry is dropped.
    #
    # Nothing here rolls. A level nobody typed is 1, a quality nobody typed
    # is zero and an affix rolls the middle of its range, so spawning an
    # item leaves every stream of the run where it was.
    def self.item(words : Array(String)) : Item | String
      left = words.map &.downcase
      return "say what to make." if left.empty?

      count = take_count left
      blessing = take BLESSINGS, left
      condition = take CONDITIONS, left
      quality = take QUALITIES, left
      level = take_level left
      lit = take_alight left
      size = take SIZES, left
      affixes = [take_affix(left, AffixForm::Prefix), take_affix(left, AffixForm::Suffix)].compact

      found = kinds left
      return "nothing is called #{left.join ' '}." if found.empty?
      return "#{left.join ' '} could be #{listed found}." if found.size > 1

      Item.new found.first, condition || Condition::Plain,
        count || 1, blessing: blessing || Blessing::Uncursed,
        blessing_known: !blessing.nil?, lit: lit, size: size || Size::Medium,
        level: level || 1, quality: quality || Ratio::ZERO,
        affixes: affixes.select(&.kind.facts.fits.fits?(found.first))
    end

    # The affix of *form* named at the front of *words* for a prefix, or at
    # the back for a suffix, taken off it. `nil` when there is none.
    private def self.take_affix(words : Array(String), form : AffixForm) : Affix?
      AffixKind.values.each do |kind|
        facts = kind.facts
        next unless facts.form == form

        named = facts.name.split ' '
        next if words.size <= named.size

        at = form.prefix? ? 0 : words.size - named.size
        next unless words[at, named.size] == named

        words.delete_at at, named.size
        return Affix.new(kind, Ratio.new(Ratio::SCALE // 2))
      end
    end

    # Every kind *words* could name.
    #
    # A kind matches when its member name with the spaces taken out is exactly
    # what was typed, so `shortsword` names one thing. It also matches when
    # each word in turn is the start of a later word of its label, so
    # `sh sword` names a short sword and `pot heal` a potion of healing. When
    # several labels match, the ones that skip the fewest of their words win,
    # so `pot heal` leaves out the potion of minor healing.
    def self.kinds(words : Array(String)) : Array(ItemKind)
      return [] of ItemKind if words.empty?

      joined = words.join
      exact = ItemKind.values.select do |kind|
        kind.to_s.downcase == joined || kind.label.delete(' ') == joined
      end
      return exact unless exact.empty?

      matches = ItemKind.values.compact_map do |kind|
        skipped = skipped_by words, kind.label
        {kind, skipped} if skipped
      end
      fewest = matches.min_of?(&.[1])

      matches.select { |match| match[1] == fewest }.map(&.[0])
    end

    # How many words of *label* *words* step over, or `nil` when they are
    # not the starts of words of *label*, in order.
    #
    # Words of the label between them are skipped, which is what lets
    # `pot heal` reach "potion of healing".
    private def self.skipped_by(words : Array(String), label : String) : Int32?
      rest = label.split ' '
      skipped = 0

      words.each do |word|
        found = rest.index &.starts_with?(word)
        return unless found

        skipped += found
        rest = rest[(found + 1)..]
      end

      skipped
    end

    # The leading count, taken off *words*. `nil` when there is none.
    private def self.take_count(words : Array(String)) : Int32?
      word = words.first?
      return if !word || word.starts_with?('+') || word.starts_with?('-')

      found = word.to_i?
      return unless found && found > 0

      words.shift
      found
    end

    # The value *table* gives the first of *words*, taken off it.
    private def self.take(table, words : Array(String))
      found = words.first?.try { |word| table[word]? }
      words.shift if found

      found
    end

    # The leading `lN`, taken off *words*. `nil` when there is none.
    private def self.take_level(words : Array(String)) : Int32?
      word = words.first?
      return unless word && word.starts_with?('l')

      found = word[1..].to_i?
      return unless found && found > 0

      words.shift
      found
    end

    # Whether `lit` leads *words*, taken off it.
    private def self.take_alight(words : Array(String)) : Bool
      return false unless words.first? == ALIGHT

      words.shift
      true
    end

    # *found* as a sentence: `a, b or c`.
    def self.listed(found : Array(ItemKind)) : String
      labels = found.map &.label
      return labels.join if labels.size <= 1

      "#{labels[0..-2].join ", "} or #{labels[-1]}"
    end
  end
end
