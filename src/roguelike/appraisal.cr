require "../roguelike"

module Roguelike
  # Whether one item is better than another, as far as the character can
  # tell.
  #
  # Everything here reads what the character knows. The stats of a thing
  # are known once it is identified, and a blessing is known only when the
  # item says so. An answer the character could not reach is `nil`.
  module Appraisal
    # Whether *item* is better than what *player* has readied where it
    # would go. `nil` when that cannot be known, and for anything that is
    # not a melee weapon or a piece of armor.
    #
    # A melee weapon is better when it does more damage in a turn than the
    # weapon in the hand, or than bare hands. Armor is better when it takes
    # more off an attack than the piece in its slot, or than nothing. A
    # shield of the wrong size counts what `Item#misfit` costs it.
    #
    # A thing known to be cursed is never better, and neither is armor
    # that does not fit.
    def self.better?(item : Item, player : Player, lore : Lore) : Bool?
      return unless lore.known? item.kind
      return false if item.known_cursed?
      return unless item.identified?

      case item.kind.item_class
      when .melee? then sharper? item, player, lore
      when .armor? then stouter? item, player, lore
      end
    end

    # What bare hands do in one turn.
    def self.bare_hands : Fixed
      mean = Combat::Bridge.mean(Player::UNARMED).value.to_i64
      Fixed.new FixedPoint.divide(mean * Costs::TURN, Costs.swing(nil).to_i64).to_i32
    end

    # Whether the weapon *item* does more in a turn than what is swung now.
    private def self.sharper?(item : Item, player : Player, lore : Lore) : Bool?
      held = player.wielded
      return item.per_turn > bare_hands unless held && Player.swung?(held)
      return unless lore.known?(held.kind) && held.identified?

      item.per_turn > held.per_turn
    end

    # Whether the armor *item* takes more off an attack than what is worn in
    # its slot now.
    private def self.stouter?(item : Item, player : Player, lore : Lore) : Bool?
      slot = Slot.for item
      return unless slot
      return false unless item.fits? Player::SIZE

      worn = player.in_slot slot
      return item.ac(Player::SIZE) > Fixed::ZERO unless worn
      return unless lore.known?(worn.kind) && worn.identified?

      item.ac(Player::SIZE) > worn.ac(Player::SIZE)
    end
  end
end
