require "../roguelike"

module Roguelike
  # Where one thing a character has readied is held.
  #
  # Three slots are weapons and five are armor. `ArmorSlot` names the five
  # on its own, because `ItemFacts#slot` says where a piece of armor is worn
  # and nothing but armor is worn anywhere.
  #
  # A member is never removed and never reordered. A save file holds the
  # member name.
  #
  # The order is the order a readout writes them. The weapon comes first
  # because it is the one a person checks every turn.
  enum Slot
    # What the character swings.
    Melee

    # What the character shoots with.
    Ranged

    # What the character shoots.
    Quiver

    Head
    Body
    Hands
    Feet
    Shield

    # What the slot is called, for a readout.
    def label : String
      case self
      in .melee?  then "weapon"
      in .ranged? then "ranged weapon"
      in .quiver? then "quiver"
      in .head?   then "head"
      in .body?   then "body"
      in .hands?  then "hands"
      in .feet?   then "feet"
      in .shield? then "shield"
      end
    end

    # Three columns or fewer, for the sidebar.
    #
    # The sidebar is 22 columns wide and an item's name needs all of them it
    # can get. `#label` is the whole word, which the tooltip writes.
    def short : String
      case self
      in .melee?  then "wpn"
      in .ranged? then "rng"
      in .quiver? then "qvr"
      in .body?   then "bod"
      in .head?   then "hd"
      in .hands?  then "hnd"
      in .feet?   then "ft"
      in .shield? then "shd"
      end
    end

    # The order the sidebar lists the slots in.
    #
    # What is in a hand first, then what is worn. The order never changes, so
    # a person learns where to look rather than reading the labels.
    def self.listed : Array(Slot)
      LISTED_SLOTS.to_a
    end

    # What the inventory writes beside an item held here.
    #
    # NetHack's wording. A person reading the list has to see which sword is
    # in their hand.
    def note : String
      case self
      in .melee?  then "weapon in hand"
      in .ranged? then "ranged weapon in hand"
      in .quiver? then "in quiver"
      in .head?   then "being worn"
      in .body?   then "being worn"
      in .hands?  then "being worn"
      in .feet?   then "being worn"
      in .shield? then "being worn"
      end
    end

    # What is said when *name* goes into this slot.
    #
    # A sword is held, a helmet is worn, and arrows go in the quiver. One
    # sentence for all three would say arrows are held, which would send a
    # reader looking for them in their hand.
    def readied(name : String) : String
      case self
      in .quiver?                                  then "You put #{name} in your quiver."
      in .melee?, .ranged?                         then "You are now holding #{name}."
      in .head?, .body?, .hands?, .feet?, .shield? then "You are now wearing #{name}."
      end
    end

    # What is said when *name* comes out of this slot.
    def released(name : String) : String
      case self
      in .quiver?                                  then "You take #{name} out of your quiver."
      in .melee?, .ranged?                         then "You are no longer holding #{name}."
      in .head?, .body?, .hands?, .feet?, .shield? then "You are no longer wearing #{name}."
      end
    end

    # What is said when somebody empties this slot and it is already empty.
    #
    # `Game#cannot_fire` says the same thing about an empty quiver.
    def vacant : String
      case self
      in .melee?                                   then "You are not holding a weapon."
      in .ranged?                                  then "You are not holding a ranged weapon."
      in .quiver?                                  then "Your quiver is empty."
      in .head?, .body?, .hands?, .feet?, .shield? then "You have nothing on your #{label}."
      end
    end

    # Whether this slot holds a weapon rather than armor.
    def weapon? : Bool
      melee? || ranged? || quiver?
    end

    # Whether this slot holds armor.
    def armor? : Bool
      !weapon?
    end

    # Which piece of armor goes here. `nil` for a weapon slot.
    def armor_slot : ArmorSlot?
      case self
      in .head?                      then ArmorSlot::Head
      in .body?                      then ArmorSlot::Body
      in .hands?                     then ArmorSlot::Hands
      in .feet?                      then ArmorSlot::Feet
      in .shield?                    then ArmorSlot::Shield
      in .melee?, .ranged?, .quiver? then nil
      end
    end

    # Whether *item* can go here.
    def accepts?(item : Item) : Bool
      wanted = Slot.for item
      return false unless wanted

      wanted == self
    end

    # Where *item* goes when the character readies it.
    #
    # One key readies anything. A sword goes in the hand, a bow goes in the
    # other hand, and arrows go in the quiver. A person should not have to
    # remember which key each of those takes.
    #
    # Darts and rocks go in the quiver too, so `f` throws them and the sword
    # stays in the hand.
    #
    # Answers `nil` for anything that is not readied at all. A potion is
    # drunk rather than held.
    def self.for(item : Item) : Slot?
      case item.kind.item_class
      when .melee?                then Melee
      when .ranged_weapon?        then Ranged
      when .ammunition?, .thrown? then Quiver
      when .armor?                then item.kind.slot.try { |worn| Slot.for worn }
      else                             nil
      end
    end

    # The slot a piece of armor worn at *slot* goes in.
    def self.for(slot : ArmorSlot) : Slot
      case slot
      in .head?   then Head
      in .body?   then Body
      in .hands?  then Hands
      in .feet?   then Feet
      in .shield? then Shield
      end
    end

    # The key a JSON object uses for this slot.
    #
    # `Monster#gear` is a `Hash(Slot, Item)`. A save holds the member name,
    # so inserting a member later does not change what an old key means.
    def to_json_object_key : String
      to_s
    end

    # :ditto:
    def self.from_json_object_key?(key : String) : Slot?
      parse? key
    end

    # Every weapon slot, in order.
    def self.weapons : Array(Slot)
      values.select &.weapon?
    end

    # Every armor slot, in order.
    def self.armors : Array(Slot)
      values.select &.armor?
    end
  end

  # The slots in the order `Slot.listed` gives, made once. A constant inside
  # an enum is a member, so this stands beside it.
  LISTED_SLOTS = {Slot::Melee, Slot::Ranged, Slot::Quiver, Slot::Body, Slot::Head,
                  Slot::Hands, Slot::Feet, Slot::Shield}
end
