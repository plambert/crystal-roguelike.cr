# To do

What has been asked for and where it stands. An item moves from Considered to Planned when it is
next up, to Unplanned when it is decided against, and to Completed when it has shipped. Each
item says what a player would notice, not how it is built.

## Next release

Faults and small changes that Paul has reported and that are not yet on main. Each line gives his
words and the date he reported it. A line is removed when its fix lands on main, because the
changelog carries it from there. The release procedure reads this section before a tag. Anything
left moves to the following release or holds the tag, as Paul decides.

* 2026-12-09: "When walking along a wall, stop just before the opening, so it's on a diagonal,
  not directly in front."
* 2026-12-09: "When picking up ammo similar to what is in my quiver, keep track of previous things
  in the quiver and use the best. Meaning, I have 7 blessed masterwork fine arrows, and 500+
  blessed fine arrows. When I use all the masterwork arrows I switch automatically to the
  non-masterwork. When I pick up the masterwork arrows again, I want to switch back."
* 2026-12-09: "Ideally, a replay option to save a new, valid save-game file would be pretty
  awesome. Then I could use the interactive replay to find the right point, create the save file,
  and go from there." Then: "Call the cheating flag "disqualified". If the release could load
  the game in the first place, in order to continue it, the replay should work as well, right? If
  not, then maybe when the game version changes at load time, a new-version snapshot should be
  added to the save, so the replay can at least start from that snapshot. Add this to the next
  release."

## Planned

### Enchantments are learned over time, and only partly at first

An item's enchantment is hidden when it is picked up and comes out in steps as the character uses
it, the way blessings are learned by handling today. Each step says what is known so far. "You
realize that your dagger (z) is at least +1!" shows the item as "+1? dagger"; later "at least +2"
shows "+2? dagger"; and "You realize that your dagger is exactly +2." drops the mark. What is known
can also be relative, such as "You realize that your dagger (z) is better than your +1 dagger
(c)!", which lifts the lower bound. A scroll of identify learns it outright. How the steps are
timed, and what a negative enchantment reveals as, is to be settled when this is built.

### A tutorial for new players

A guided first run that introduces moving, fighting, picking things up, the pack, doors, stairs
and saving, one at a time, with the game pausing to explain each when it first matters. It is
reachable from the title screen and never shown unasked after the first time.

### Spells

A mana pool that comes back over time, two starting spells to choose between at creation, and
spellbooks found on the floor that each teach one more. The first two spells are a lock that holds
a door shut for a while and a blinding that stops a creature seeing for a few turns.

### Shouting and footsteps make noise

Creatures that shout and a character who walks make noise, as fighting does. A quiet player then
goes unnoticed for longer. Creatures calling out to each other, as in the band communication item
below, has an effect only once shouting makes noise.

### Band communication and languages

Today every band shares what any member sees, at any range. Instead, only insects with a queen
share like that. Other creatures share with band members who speak a common language and are
within range or were seen recently, and call out to the rest. Languages are per creature, with
properties such as silent, sight-based or sound-based, and a clever goblin might speak Orc.

### Modular monster AI

Monster AI becomes pluggable and modular, so each kind of creature can have its own behavior. Today
one movement routine in `pursuit.cr` serves every creature, adjusted by per-kind settings such as
paths, persistence and opens_doors. This starts with a design document, in the style of
`plans/OPTIONS.md`. The golem's guard, leash and return-home behavior, which is being built now, is
the first example of a per-kind behavior.

### Kobolds

Kobolds are skirmishers. They keep their distance and run away quickly. They throw rocks from a
distance, or fire bows if they find one.

### Giant carrion worms

Giant carrion worms smell corpses from a long distance and are drawn to them. They do not attack
the character unless provoked. Eating a corpse gives a worm hit points. Their acid destroys
potions, scrolls, wands and non-metal items, and damages metal items. A possible later step is that
a worm with enough hit points forms a cocoon, and some time later it emerges as a much more
aggressive and dangerous monster.

### Creatures with their own behavior

Some creatures need a behavior of their own, as in the modular monster AI item. Blink dogs teleport.
Black puddings split. Giant spiders spin webs. Giant spiders with plain stats and no webs are being
added separately.

### Creatures scavenge when a floor is built

When a floor is built, each creature knows the area around it. Creatures that can use weapons and
armor are assumed to have scavenged the best ones nearby.

### Smart creatures use potions

Very smart creatures gather healing and haste potions and drink them in fights. Orcs, hobgoblins and
kobolds are very smart. They do not need to identify the potions, because they already know what
they are.

### Explore chooses its next goal by distance and importance

Explore takes the character halfway across the floor for a piece of fresh meat that the character
knows is already rotten. It also takes the character halfway across the floor for a stone or an
iron spike, when it should keep exploring nearby. The character should be smarter than that. The
order of priority is local pickups first, then local exploration, then anything remote. A
simulation may be worth running to find an algorithm that meets guidelines written for the player.
Two examples are "explores relatively efficiently" and "only goes long distances for important
items, like food known to still be good when food is low or the character is hungry". This is not
to be started yet.

### A scroll of resizing

The scroll of resizing works like the oil of resizing, but without the metal restriction, so it can
be used to resize chain mail and other metal armor.

### A greater spread of armor types

The game has a greater spread of armor types, such as iron chain mail, steel chain mail, mithril
chain mail, leather cap, leather helmet, iron helmet, and the same for boots, gloves and the other
armor types. Some have different names when they are metal, such as greaves. Most of these do not
appear in the current ten-floor dungeon yet. They are made ready for when the dungeon grows.

For now the spread goes up to iron, and iron is very rare, perhaps appearing only on floors 9 and
10. Iron is somewhat overpowered, while leather covers the current range. The current chain mail
becomes iron chain mail. A very rare steel chain mail appears on floors 9 and 10, and it is
overpowered for the floors it shows up on.

### Frame rate in the options

The minimum time between moves that are not the result of player input, such as runs, errands and
exploration, is called the frame rate. The options screen lets the player choose it from very slow,
slow, default, fast, very fast and unlimited. Very slow is about 2 moves per second, which is 500 ms
between moves. Slow is 200 ms, default is 60 ms, fast is 45 ms, very fast is 30 ms, and unlimited is
0 ms.

### An item's name follows its quality

A masterwork item is never worse than a plain one. Today a pair of "blessed masterwork gloves (AC
0.5)" can have a lower armor class than a pair of "blessed gloves (AC 0.6)". The reason is that the
condition word in the name and a hidden quality roll are two separate properties, and the hidden
quality range is wider than the masterwork bonus. For items that have a quality roll, the condition
stops being a separate multiplier, and the word in the name comes from the quality. The top of the
range reads "masterwork". The bottom reads "crude" or "damaged". The middle has no word. Each item
has one property and one word, so the name never contradicts the numbers.

A second case is two stacks of arrows, "fine arrows (1.1-6.6)" and "masterwork arrows (1.1-6.6)".
They have the same damage range and different names, so they do not stack together. With one
property and one word, two stacks with the same numbers have the same name and merge.

### `?` always shows which keys are available

The `?` key is always accepted, and it shows what keys are currently available. At the top level,
which is the map, it also shows the bindings in the other modes, so it is a complete reference. In
any other context it shows only the keys available in that context.

### Item lists sort by dps and AC

The sort orders of item lists gain two orders, labeled "dps" and "AC". The "dps" order is damage per
turn, and the "AC" order is armor class. Both sort from highest to lowest. An order is grayed out
when no item in the list has that attribute. Items without the attribute sort after the items that
have it.

### Every help screen offers the manual

Every help screen also has an option to open the manual. The manual is a reference to everything
in the game, without spoilers. It has a glossary that explains what each term means, so the first
time a player sees "heavy dagger" they can see what the heavy modifier means on a weapon. It gives
no numbers, but it shows the order of crude through superb, for example. The `?` item above covers
the keys that a help screen shows.

### Item detail panes use color for buffs and debuffs

The item detail panes use colors to highlight buffs and debuffs. Text in the default theme keeps a
contrast of at least 4.5:1.

### The food bar shows a detail pane

Hovering the mouse over the food bar shows a detail pane.

### The `/` key searches other floors

The `/` key, in both control modes, searches the seen and remembered items on the current floor and
on other floors. This includes fountains and the other fittings of a floor.

### Mimics

Mimics are enemies that come in several tiers. A tiny mimic can appear as a small item that does
not flex, such as a dagger or a wand. A small mimic can appear as a long sword or a small suit of
chain mail. A mimic can appear as a treasure chest or a full suit of chain mail. A large mimic can
appear as a wall. It tends to stay in a 3-way or 4-way intersection, so that the intersection looks
like a corner or a 3-way from one direction and a dead end from the other. If a large mimic in an
intersection hears the character coming, it might move so that the character finds an intersection
and not a dead end. A gargantuan mimic lines an entire small room and leaves a treasure in the
middle. When the character is near the middle, it begins to close off the exits and traps the
character, tightening around them.

Mimics move very slowly, and they are sticky. Depending on the size of the mimic and the strength of
the character, a mimic either moves with the character on its turn and stays with it, or prevents
the character from moving away. A mimic has relatively high hit points and does acid damage that
scales with its tier. A regular mimic and the tiers above it also do bludgeoning damage. A mimic
bigger than large can also do piercing damage. It chooses between piercing and bludgeoning attacks
and remembers which seems more effective, guessing from the character's obvious armor. Mimics need
other mechanics that the game does not have yet, so they can be built in part first, and the rest
added as those mechanics arrive. New enemies are held until the combat revamp lands.

A gargantuan mimic is a different type of multi-square enemy from the segmented enemies in the item
below. Segmented enemies are always in some sort of line with head, body and tail segments. A
gargantuan mimic has no differentiated parts, and can move them all independently. So travel over a
long distance is no faster than normal, but a surrounding room can collapse one ring inward with
every turn, leaving some pieces on the outer ring. This is a hacky example of what that means.

```text
% - wall
* - mimic
@ - character

First turn: "Oh look, a normal room!"

%%%%% %%%%%
%%%%% %%%%%
%%%%% %%%%%
%%       %%
%%*******%%
%%*     *%%
%%*  $  *%%
%%*     *%%
%%*** ***%%
%%%%% %%%%%
%%%%%@%%%%%
%%%%% %%%%%

A few turns later: "Let's grab this convenient treasure!"

%%%%% %%%%%
%%%%% %%%%%
%%%%% %%%%%
%%       %%
%%*******%%
%%*     *%%
%%*  @  *%%
%%*     *%%
%%*** ***%%
%%%%% %%%%%
%%%%% %%%%%
%%%%% %%%%%

Next turn: "Uh oh! The walls are all a mimic!"

The &'s are the *'s that didn't move, so would still look like % to the character, if it could
see them.

%%%%% %%%%%
%%%%% %%%%%
%%%%% %%%%%
%%       %%
%%&&   &&%%
%% ***** %%
%% * @ * %%
%% ***** %%
%%&    &&%%
%%%%% %%%%%
%%%%% %%%%%
%%%%% %%%%%
```

The character sees every segment as % until it moves. Then that individual segment is known to be
part of the mimic, and becomes the * (or whatever character is chosen, like M?). Now the mimic can
attack from the segments that are adjacent to the character, and on its next chance to move, the
ones to the east and west approach to be able to attack as well. The character has time to move
though. Such a mimic should move at probably less than half the speed of a normal character.

### Long enemies made of segments

Giant serpents, nagas, worms and similar enemies take 2, 3, 4 or more squares and have a head, a
tail and body segments. Each segment can have a different AC and DR and so forth. They move with
each segment following the last. A gargantuan mimic, in the mimics item above, is a different type
of multi-square enemy, and this stays a separate item.

Need to figure out how to handle reversing direction in a tight space, maybe allow the head and
tail to move to the middle of the body (i.e. a 5 segment snake in a long hallway might start TBBBH
where T is tail, H is head, B is body. Then when reversing direction go TBBBH -> BTBHB -> BTHBB ->
BHTBB -> HBBTB -> HBBBT). New enemies are held until the combat revamp lands.

### Large enemies with a head and a body

A third type of multi-square enemy would be perhaps a giant lizard, a centaur or a dragon. At the
smallest multi-square size it has a head segment and a body segment, and each has unique attacks.
Attacking a centaur's flanks might be a horrible idea, since the head has ranged attacks that can
be used with the kick attack behind it. A centaur does not get larger than that. A dragon might
have another size that is a 4x4 body square with a single head. It cannot squeeze into a
single-square passageway. It gets wing and claw attacks from the body, and the head can move at
will to any edge, which makes its bite and breath nearly impossible to avoid. A passage that is 2
squares wide would perhaps prevent this and leave only the occasional breath weapon. There might
be more types, as they are thought of.

This is a different type from the segmented enemies and from the gargantuan mimic, in the items
above. New enemies are held until the combat revamp lands.

### Campfires and bonfires

Campfires and bonfires cast much larger lights than a torch does. Either one can optionally have a
cooking pot, as in the dwarven cook item below.

### Subterranean forests

Subterranean forests have large, large caverns filled with trees, giant mushrooms, and stalactites
and stalagmites. A forest is at least a quarter of a floor, and often a lot more. Intelligent
enemies might intentionally introduce these into a room near their camp. The mushrooms are
inedible unless cooked. The trees offer wood for crafting and for fueling fires. There is a simple
mechanic that allows fires to be lit and extinguished easily, to conserve fuel. The fires are the
campfires and bonfires in the item above.

### Uses for light wands

Light wands have several uses. Some enemies refuse to enter areas of magical light, and creep along
the boundaries instead. Bands with encampments use light wands to light the area, and take a torch
or candle only when leaving the magical light. Some enemies attack in darkness and are adapted to
it, so light removes their bonuses or counteracts their abilities. A torch has a small effect on
these enemies, but a full region of magical light strips them significantly. The wand of light is
in the light, darkness and burning squares item below.

### Skills

Each weapon has a skill, such as archer for bows, that increases as the character uses it. Time
equipped also very slowly increases it. Armor types have skills as well.

Arcane knowledge is a skill that increases the chance that the character recognizes a magical item
as magical upon examining it, close enough to know "masterwork", for example. Maybe a normal
character has a 1% chance, while a character with high arcane has a 20% chance.

Levels give skill points that can be assigned to skills, which is the fastest way to raise them.
There has to be a trade-off, with not enough skill points to max more than a few, at the cost of any
skill in the others.

### An examine action

An examine action lets the character spend a lot of time examining an item, with a chance to
identify at least some aspects. It triggers curses that come from use, such as a cursed weapon
ending up stuck in the slot. Prompts make clear the amount of time required. The time scales with
the arcane knowledge skill in the skills item above. Until skills are implemented, it uses the
character level.

### Stamina and sleep

A stamina system. The character's actions deplete a stamina bar, which represents a day's worth of
effort. The primary way to replenish it is to sleep. The character is assumed to have a bedroll, but
improved bedrolls are allowed, with less time for equal stamina recovery, or some sort of long-lived
buff. There are also buffs for camping near a campfire or bonfire, in a bed, and so on. The
campfires and bonfires are in the item above.

Need to implement wandering enemies soon before or after, as in the item below.

### Wandering enemies

Some enemies arrive on a floor randomly, either from a spawner which can be destroyed, such as giant
ant tunnels or wolf dens, or from the floor below. Those already spawned may wander carefully,
either dumbly, like jellies, or carefully, like goblins, orcs and werewolves. Golems might have a
patrol path every 4 hours, for example, especially when part of a set piece like a wizard's
laboratory. The spawners are in the item below.

Balance is critical here. If the floor below is full of orcs, surrounding the stairs, goblins should
not appear from it. But for now, until there is much better enemy AI in place, encampments could
spawn scouts or patrols, for example.

These would affect the ability of the player to sleep. If they see a door closed that was open
before, they investigate. The character wakes based on perception, or maybe uses an "alarm scroll"
or "grease potion" to notify them. Or the character sets a noise trap made from bones and coins, or
something like that.

### Spawners

Spawners have to have mitigations, though they can be difficult to mitigate sometimes. A jelly
spawner produces one every N turns, on a random bell curve, and might be a "disgusting pond". A
"swampy patch" might spawn giant frogs. Those can be mitigated by closing a door. Spawners have
population caps, so they do not necessarily fill the room.

A spawner might be more of a trap. It is dormant until it falls into torchlight, then it spawns an
unlimited number of annoying little enemies until the player destroys it. It is easy to destroy, but
hard to reach if the player does not realize it activated for a while. Some spawners are easy to
destroy, like a dung heap or burial mound being set on fire, or an ant tunnel being collapsed with a
pickaxe.

### The log highlight shows good and bad news

The log highlight changes color with the kind of message. A positive message and a negative message
get different highlights. Orange marks a miss, a reason why the command cannot be done, and a hit
against the player. Text in the default theme keeps a contrast of at least 4.5:1. This is separate
from the colors for buffs and debuffs in the item detail panes.

### A scroll of detect magic

A scroll of detect magic tells the player which carried items are magical. An item detected as
magical has "(magic?)" in its name. A cursed scroll lies, so the player wastes identifies on non-
magical items, and it does not say it is cursed. A blessed scroll does the same for every item the
player can see or remember, including those only seen through item detection.

### A scroll of summon ally

A scroll of summon ally should have variants for which ally comes. The lowest version picks at
random a goblin warrior, a giant ant, or another very low level enemy to fight for the player. The
ally stays for a certain number of turns and then disappears. It follows the player, but not too
closely. Allies are underlined in the map view, to tell them from enemies. The scroll needs the
teammate maneuvering in the item below.

### Teammate maneuvering

A player, enemy or ally may move through an ally's square when it wants to and has enough movement
to end up on the other side. If it is interrupted while in the ally's square, the ally moves to the
square it came from, and the two trade places. The scroll of summon ally in the item above needs
this.

Trading places could let a wounded orc swap with a fresh one. That gives the character a free
attack, because for one turn neither orc attacks. Enemies that are intelligent might do it, such as
orcs, werewolves, wolves and goblins. Jellies and ants would not, because they each fight to the
death. By the same token, trading places lets enemies run away more easily too.

### Golems fight other enemies

A golem on its way home attacks whatever blocks its way. Paul saw an iron golem chase the character
past its leash and turn to walk home. Three orcs stood in the one-square corridor on its way,
wanting to reach the character. The golem waited for the orcs and the orcs waited for the golem, and
neither attacked the other. Today a construct fights the character and nothing else, and nothing
else fights a construct. The player should be able to pit golems and other enemies against each
other.

A golem attacks any enemy that triggers it, not only the character. It attacks the closest creature,
and prefers the character in a tie. Intelligent enemies such as orcs know to avoid the squares
around a golem.

## Considered

### Sorting the pack

A key re-letters the pack in a chosen order, and the order is kept in the save so later pickups slot
in where they belong. Four orders. Alphabetically by name. By type, then alphabetically within the
type. By value, once items have values. By rarity, which for now is the highest enchantment first,
with a blessed item counting one higher and a cursed one lower; later it can be worked out at
compile time from the loot tables as the median floor an item first appears on, adjusted the same
way for enchantment and blessing. Readied items keep their slots, only their letters change, and the
message pane says the pack was sorted.

### A minimap

A corner of the screen shows the whole floor at four by two squares per cell, or as an image where
the terminal draws them.

### Smoother bars

Where the terminal draws images, the health and other bars move by a pixel rather than a cell.

### A bot that plays well enough to trust

The trial bots shut doors and back away when hurt, but neither spikes a door or decides whether a
fight is worth having, so what the trials measure is still narrow.

### A safety map for fleeing creatures

A way for fleeing creatures to choose where to run, in case the escape-first rule needs tuning or
costs too much. Take the band's distance map from the character, negate it, scale it by about 1.2,
and relax it once so that no square is more than one above its best neighbor. A fleeing creature
then rolls downhill on that map. The relaxation carries the value of a long corridor back through
its door. A door nearer the character than a corner still pulls the creature toward it, because
what lies past the door is farther away than the corner. This takes two passes over the floor per
fleeing band per turn, with no second flood per creature, and the darkness and band tie-breakers
still settle equal squares. The cost is a tuning constant with no exact meaning, and decisions that
are harder to explain in a spec. Brogue's monster flight works this way.

### Mining

The character can dig through walls. Any weapon can do it, but badly, and a pickaxe does it far
better. Each kind of wall takes a different amount of damage to destroy, so soft rock gives way in a
few blows and the hardest stone takes a long time. Now and then a dig runs into a gold ore vein,
which is rare. A vein yields gold ore, an item of its own that is not gold and does not stack.

### Secret doors

A secret door looks like wall until the character finds it. On the early floors a secret door never
stands between the two staircases, so the way down is never hidden. How many floors count as early
is to be settled when this is built. A scroll of reveal secret doors shows every secret door within
a short range of the reader. A blessed one shows every secret door on the floor.

A search command gives the character a chance to find each secret door in sight. The chance falls
as the distance grows. An auto-search works a little like explore. It can walk along one wall, or it
can search a whole room, floor included. Someday a band will add a secret door to a nearby dead end
and use the room behind it to store supplies, weapons, armor and treasure. The treasure chests item
and the map set pieces item below both rely on secret doors.

### Treasure chests

A treasure chest stands only in an area that the character cannot reach without going through a
secret door, as in the secret doors item. A chest is worth more when the character must find and
pass two or more secret doors to reach it from the stairs. A chest can be locked, trapped, or both.
What opens a lock, which traps there are, and what a chest holds are to be settled when this is
built.

### Map set pieces

A set piece is a map layout that was designed by hand and is placed into a floor. A set piece can be
mirrored from top to bottom, from left to right, or both, so one layout gives up to four. Some set
pieces have fixed monsters and treasure. Others have tables that choose among monsters and
treasure, and the choices can be tied together. If the table picks the goblin sapper, his chest
holds sapper gear. If it picks the werewolf king, the chest holds a magic item that belongs to the
werewolf. The choices can also be independent of each other.

This calls for monster tables and item tables that are built first and then linked in different
ways. Each set piece says whether the normal scatter of monsters and items still applies, either in
chosen regions of the set piece or across all of it. A set piece can be marked unique, or given a
frequency that says how often it appears. The final mini boss room is a set piece. So is an
S-shaped hallway that can end up anywhere. So is a goblin camp, with a campfire, low-level goblin
sized gear lying about, a chieftain's room with better loot, and a shaman's room with better loot.
A secret door in the camp leads to the best loot, which sits in a locked chest. The camp uses the
secret doors and treasure chests items above.

A set piece can also hold regions that a special generator fills in. The generators are a small set
made for this purpose. A wandering hallway generator takes a region, a start and an end, and finds a
random path between them. A parameter says how windy the path is. This lets a set piece be mostly
random and still have very specific monsters or treasure. A giant ant colony is an example. Random
passages run around the outside with no scatter. A central room holds the ant queen, many ant
soldiers, and a dense scatter of specific treasure, such as the shiny things the ants kept from dead
creatures.

An S-shaped hallway is a small hand-drawn set piece. In this sketch `#` is wall and a space is
floor.

```text
########################################################################
   ####          ###########                          #####       #
## #### ######## ########### ######################## ##### ##### # ####
##      ######## #####    ## ######                   #   # #     # ####
################ ##### ## ## #      ################### # # # ##### ####
################ ##### ##    # ######                   # # # #   # ####
################       #######        ###################   #   #   ####
########################################################################
```

The sketch could also be built with the wandering hallway generator. Boulders, in the item below,
suit set pieces well.

### Boulders

A boulder acts as a wall that the character can push. A push moves the boulder one square when the
square beyond it is free. A set piece can use boulders to make sokoban-style puzzles. A boulder
would also appear very rarely in caverns, outside any set piece. What a boulder does to explore, to
creatures and to a stair that it blocks is to be settled when this is built.

### A floating pack window

The pack in the left sidebar becomes a toggle that opens a floating pack window. The window can be
dragged to the left or the right side of the map. A reveal toggle on it shrinks the window to a
very few lines, and toggles it back to full size. The sidebar then has room for other things.

### Light, darkness and burning squares

Each square holds a light timer and a dark timer. A permanent effect is a sentinel value that the
tick leaves alone. Both timers count down every turn. Light set alone shows light, dark set alone
shows darkness, and both set or neither set shows nothing. Light and darkness cancel each other
and do not stack. The square keeps no record of which came second. While both are present the
square is neutral, and when one expires the other shows for the turns it has left. A neutral
square behaves as an ordinary one, so a torch lights it and a creature in it is seen normally.
Magical darkness blocks light and line of sight like a wall.

A cast of the same kind raises that timer to the new value if the new value is larger. A permanent
cast over the opposite kind clears both timers, so permanent light destroys darkness and permanent
darkness destroys light. A temporary cast over the opposite kind writes its own timer, and that
suppresses the other kind until it runs out. The permanent glow that the floor keeps today becomes
the light kind with a permanent timer.

The wand of light is an aimed burst centered on a targeted square, with radius 6 as the glow has
now, and it makes passable squares permanently light. Any square may be targeted, not only a known
empty one. The bolt travels in a line from the character and bursts where it reaches the target or
hits a wall. A cursed wand makes temporary magical darkness over the same area for 100 turns, and
that darkness swallows natural light such as sconces and torches inside it.

Each square also holds a burning timer, and a permanent one uses the same sentinel. Permanent
burning is the reason it exists, since a floor with a lava channel across the whole map is a later
idea. Whether lava burns by itself or sets a timer is to be decided when lava arrives. A creature
that ends its turn on a burning square takes fire damage, whether it moved there or stayed. A cast
also deals damage at once to the creatures on the squares it sets alight. For now creatures treat
burning squares as walls when they plan a path, and later a desperate creature may choose to cross.
Each burning square is a light source of radius 3. Flammable items on a burning square are
destroyed. Burning stacks by addition, so a second zap adds its turns to the squares chosen both
times, and some squares burn longer. The display uses the existing flicker clock as another flame,
with a red underline and overline where the terminal supports them and a changed background color
where it does not.

The wand of fire sets half of the squares within radius 6 of the character alight at random, for 3
turns, and never the square under the character. A blessed wand chooses every square that holds a
creature in range first and then fills the rest at random up to half. It does double damage and
destroys no items. A cursed wand burns for 5 turns, its draw can include the character's square,
and it never chooses a square that holds an enemy.

The wand of lightning strikes along a straight line up to 24 squares long in the aimed direction.
The line and one square on each side of it are lit for one turn. The first creature struck takes
high damage, and each creature after it along the line takes less. A blessed wand does damage to
every creature in the lit area, not only on the center line. A cursed wand centers the line on the
character at the same angle, and the character takes the damage too.

### The potion of fire breathing and the scroll of darkness

The potion of fire breathing breathes a cone 45 degrees wide and 12 squares long, aimed at any
square within 12 of the character. Each creature in the cone takes 1d4 fire damage. When the
potion is blessed, creatures in the cone are also set aflame, and each takes 1 damage a turn for 4
turns after the breath. A few of these potions soften a group without breaking the game.

The scroll of darkness makes a burst of permanent magical darkness centered on the character, with
radius 3. It follows the light and darkness rules above. It destroys permanent light under it,
suppresses temporary light, and blocks light and sight like a wall.

### Potions, flasks and oils

Three words say how a liquid is used. A potion is drunk by the character. A flask is thrown at an
enemy. An oil is thrown, or used on the character or on an item. The inventory and the other
screens still call all of them potions, so they stay one class of item. Only the name of each kind
changes, as in potion of healing, flask of acid, and oil of blessing.

The first flasks are acid, poison and alchemist's fire. Acid damages the items it hits. The first
oils are blessing and enchantment. Each oil gives a temporary effect, either blessed or an added
enchantment. A scroll with the same name has a permanent effect. An unidentified liquid reads as a
purple potion, a flask of green liquid, or a vial of orange oil. The oil of true form is in the
werewolf item below. Which other flasks and oils there are is to be settled when this is built.

### Werewolves change form

A werewolf changes between a human form and a beast form. Today a werewolf is one fixed form. An oil
of true form thrown at a werewolf forces it back to its human form, as in the potions, flasks and
oils item above. Whether the human form is peaceful again is to be settled, and it may depend on
the werewolf. When a werewolf changes form on its own is also to be settled when this is built.

### Pets

The character can have a pet, a creature that follows the character from floor to floor and fights
on the character's side. How a player gets one, what kinds there are, how a pet is told what to do,
and what happens when it dies are to be settled when this is built.

### Item values in gold pieces

Every item has a value in gold pieces. The player sees the value worked out from what the player
knows about the item, so an item with an unknown enchantment or blessing shows the value of what is
known and the value changes as the item is learned. Sorting the pack by value, in the item above,
waits for this.

A positive enchantment is a large and non-linear boost. The bonus for +3 is double the bonus for
+1, and the bonus for +5 is double that again. The even values lie on the same curve, so the bonus
doubles with every two points, and +2 and +4 are worth about 1.4 and 2.8 times the bonus for +1. A
negative enchantment makes an item effectively worthless. A masterwork item gets the bonus of half a
point of enchantment on the same curve. This holds for armor too, since masterwork armor is
expected to gain a boon from blessings later, even though the game has none yet.

A blessed item is worth significantly more, by how much extra use or how many extra points the
blessing gives it. A cursed item that is purely negative is worthless. A cursed item that is still
usable is worth very little. A damaged item loses more value than the loss in its stats would
suggest.

### A crafting pouch and crafting materials

Crafting materials are small things found in the dungeon. They are fungi scraped from walls, very
rare cave flowers, and other very small items. They do not go in the pack. They go in a crafting
pouch, which is a separate store with very little room at first. Without the pouch the character
cannot carry them. The pouch comes from an NPC, as in the quests item below.

More materials turn up among the items scattered about the floors. At first they are mostly
ingredients for cooking recipes, as in the dwarven cook item below.

Later, samples of copper, tin, iron, gold and platinum ore are crafting materials too. A sample is
very large and heavy, so it does not fit in the pouch. It needs a cart pulled behind the character,
as in the carts item below, and a cart holds only two or perhaps three samples. The gold ore that
the mining item above produces is the first such sample.

### NPCs with quests

Non-player characters give the character quests. A simple quest asks for a named weapon or armor
piece, which is placed one to three floors deeper than the NPC. A complex quest asks for the
crafting components of one recipe, which the character gathers over several floors. The first NPC
is the dwarven cook in the item below, and the cook's first request is a complex quest. It gives
the character the crafting pouch, as in the crafting item above. Which other NPCs there are, where
they stand, and how a quest is accepted and paid are to be settled when this is built.

### A dwarven cook

The first NPC is a dwarven cook. Once the character has finished the cook's first quest, the cook
offers to cook recipes in return for the ingredients and a little gold. The cook takes monster
corpses and special monster items and makes them into dishes. A dish gives sustenance, quenches
thirst, and gives a buff that ranges from very minor to very powerful. The buff shows on a temporary
effect bar like any other.

Monsters already leave corpses, and food and drink systems are in the game. The cook also needs a
well-rounded list of special components that various monsters can leave behind, so each kind of
creature has something worth taking. Which components there are, which dishes they make, and what
each buff does are to be settled when this is built.

### A farmer and the fertilizer bag

The farmer is an NPC, as in the NPCs with quests item. The farmer gives the character a fertilizer
bag. Putrid masses go into the bag, and in the bag they change into fertilizer.

### Magic staves

A magic staff casts one particular spell using the character's mana pool, so it waits for the mana
pool in the Spells item. Each staff has a cooldown that is long, and that varies from one staff to
the next. A blessed staff casts either its normal spell or a much more advanced version of it. The
advanced cast costs more mana and sets a longer cooldown.

### Sledges, carts and cart trains

The character can pull a sledge, a cart or a cart train. It starts on the square next to the
character and follows behind, and a train spans several squares. A sledge, a cart and a cart train
can be reversed. When the character moves onto a square that the cart holds, the character and the
cart change places. A cart carries the valuable items found in the dungeon, and the ore samples of
the crafting item above. A cart makes a lot of noise, as in the sound and noise item, and makes more
when it is full of small items.

### Wagons and draft animals

A wagon, or a train of wagons, is pulled by one or more draft animals instead of by the character,
so it can be some distance from the character. The character can release a wagon, and it stays
where it is until the character comes back for it. A wagon with a trained draft animal comes to the
character when the character calls. A wagon carries what a cart does, and it is as noisy. A draft
animal is a kind of pet, as in the pets item. This item follows the carts item and builds on it.

### Where the game is drifting

Light, stealth, detection range and shutting doors move survival most, which pulls play toward
stealth. Whether that is wanted should be looked at again once creatures do more than walk at the
character and swing.

## Unplanned

Nothing is here yet. This section records items we decided not to follow up on, so the decision
is not made twice.

## Completed

### A pickup filter

A "Pickup rules" row on the options screen opens an ordered list of rules that say what the
character picks up when walking. Each rule names a sort of item, or anything. It may also ask
whether the character put the item down, knows it is cursed or blessed, has identified it, carries a
pile it stacks with, holds it in the quiver, or whether it has spoiled. It may ask whether the item
is a melee weapon or armor better than the one in use. The first rule that matches an item says take
or leave, and a last row says what happens to everything else. `+` adds a rule, `-` removes one,
`[` and `]` move one up and down, and Enter edits one. The starting rules pick up what the game
always picked up, and Reset puts them back. Gold is a rule like any other, so a list without it
leaves gold on the floor and `X` does not walk to gold. The rules are kept in the save and the
replay. From the title screen they set what a new character starts with. A bot can change them at
any point with the `configure` action, and that takes no turn.

### The oil of resizing

The oil of resizing is the first oil. It sets a piece of armor that is not metal to the character's
size, so the character can wear the small armor that goblins drop. Chain mail is the only metal
armor, and shields are wooden. The character applies the oil with `q`, which asks for a target among
the carried items. The oil is always used up and always identified. Until it is used, it shows as
a vial of colored oil. 7 in 100 of the potions and scrolls on the floors become an oil, and
monsters never carry one.

### A small shield can be wielded

The character can wield a shield of the wrong size, such as a small one that a goblin dropped. A
shield of any other size gives 1 less armor class, large ones too, and its description shows the
loss, as in "armor 2 - 1 (wrong size)". Monsters follow the same rule. Other armor still fits only
its own size. Goblins can now carry a shield of the character's size.

### Thirst, fountains and waterskins

The character carries a waterskin of 10 units, which starts full, and sips from it as time passes.
When it runs dry, thirst builds through the stages thirsty, parched, dehydrated and dying of thirst,
and kills about 6000 turns after the skin ran dry. About three floors in five below the first have a
fountain, drawn as `{` in a room. Floor 1 and the amulet chamber have none. Fountain water is always
safe. Standing on a fountain, the character fills the waterskin one unit a turn until it is full or
a creature comes into view, and drinks from it for free when thirsty. `D` drinks one unit from the
skin, and `Ctrl+D` does it under modern controls. A drink is refused, with no turn spent, when the
character is not thirsty. Any potion also quenches thirst. The explore settings include "Drink when
thirsty", which is on by default. `X` also walks to a known fountain once the skin is empty or the
character is thirsty, drinks, and fills the skin before it goes on.

### Hunger, food and corpses

Hunger builds every turn and passes through the stages hungry, famished and starving, and it kills
at about 9000 turns without food. Each stage of hunger and thirst has its own penalty in place of
the one before it. The first slows natural healing, the next takes 1 off to hit, and famished also
takes 1 off melee and thrown damage. The third takes 10 off pace, and the last stops healing and
takes hit points away. The character pane names each stage in its own bar, shows the waterskin as
`water 7/10`, and a death from hunger or thirst has its own line on the end screen.

Fourteen kinds of food lie about the floors, in five families. They are grain, meat, fruit, nuts and
cheese, and roots and herbs. Food goes in a food bag that holds weight 40, takes no pack letter and
costs no pace. The character starts with two rations. Food goes stale and then rotten as it ages,
except rations, which keep. Stale food feeds half as much, and eating rotten food makes the
character sick for a while, so every blow and shot lands less often. Fresh food gives a buff for 300
turns by family. Meat makes the character quicker, fruit eases thirst, nuts and cheese steady the
aim, and roots and herbs steady the hand. Grain feeds the most and gives no buff. A buff does not
stack with itself, and stale food gives half of it. Food buffs and sickness each get a bar in the
character pane. Eating stops when the character is full, and the rest stays in the bag, partly
eaten.

Beasts, goblins, orcs and ants leave a corpse when they die, and the undead leave rotten flesh and
bones. A fresh corpse can be eaten where it lies or cut into fresh meat for the bag, and it rots
away about 300 turns after death. A food bag screen, opened with `e`, lists what the bag holds and
any corpse underfoot, and lets the player eat, cut up or drop each item. Trial games run without
hunger and thirst, because the trial bot never eats or drinks, and `--trial-sustenance` turns them
on. Bots get events for drinking and for each stage, a `drink` action, and the food bag and
waterskin in the observation.

### Sound and noise

Fighting, missiles, wand bolts, doors struck and broken, and shattering make noise. Noise goes
around walls and is muffled by shut doors. A sleeping creature that hears it stirs, stands still
for a turn, and then searches toward the sound. An awake creature heads for the sound. A thrown
rock draws creatures to where it lands. The character hears noise from out of sight, with its
direction, once every ten turns for each kind of sound, and a blinking note on the map points
toward it. A noise bar in the character pane shows how far the character's recent noise carried and
falls as turns pass. For one turn after the character makes noise, the map tints the squares it
reached, brightest at the source.

### Armor weight slows the character

Body armor has a weight class that sets how fast the character walks and attacks. With nothing on,
the character walks a tenth quicker than a turn a step. Leather armor walks at a normal pace, and
chain mail a little slower. Chain mail adds a tenth of a turn to each melee blow. A shield adds a
tenth to each blow and does not slow walking. Creatures in armor follow the same rule. A padded
jacket is a light armor that protects less than leather and is easier to move in. The Scores
section shows the walking pace and the melee damage per turn. A weapon's description gives the
damage per turn in the character's armor, and an armor's description says how much it slows
walking and attacks.

### Settings for explore

An "Explore" row on the options screen opens the settings for `X`. They set how far a small pocket
may be and still come first, how large a pocket may be, and whether `X` walks to gold, to what
automatic pickup takes, and to items too far off to read. They also say whether `X` finishes a room
or a corridor before it leaves. Each thing that stops a walk can be turned off. Two stops can be
turned on, a creature attacking the character and finding the stairs down. During play the settings
belong to the character and are kept in the save and the replay. From the title screen they set
what a new character starts with. `--explore` sets them for one run, and a bot can change them at
any point with the `configure` action, which takes no turn. The defaults are the explore that
existed before.

### Events for every change to a character stat

The game emits a `stat_changed` event each time one of the character's stats changes. It names the
stat, the old and new values, and the cause. It covers hit points, maximum hit points, experience,
level, the attributes, gold, armor class, to-hit, melee and ranged damage dice, ranged to-hit and
speed, which it calls `pace`. Bots read the events in the stream, and the events file holds them.

### Temporary effects show their time remaining

A haste, a slow or a blindness on the character gets its own bar in the character pane, below the
experience bar. The bar shows the effect's name and the turns it has left, empties as the effect
wears off, and goes away when it ends. The three bar colors are in the theme editor.

### Ten floors, new creatures and Ulgroth

The dungeon is ten floors deep, and the amulet chamber lies under floor 10. Below floor 5 the
slimes, goblins, ants and shallow beasts give out one by one. Floors below floor 5 are drawn
larger, rooms hold more creatures, and gold piles are larger. Items on floors 8 to 10 can be up to
+4. Experience levels past 9 need half again as much as the level before, so the character keeps
gaining levels on the deeper floors.

Thirteen new creatures arrive in four new factions. Beasts are rats, wolves, boars, snakes, bears
and werewolves, and they fight every other band, other beasts included. Undead are skeletons and
zombies, and they fight every band that is not undead. Imps are fast, hard to hit and run when
hurt. Gelatinous cubes are slow and tough. Stone and iron golems guard the lower floors and fight
only the character. Ulgroth, the orc warlord, guards the amulet with two orcs and an orc archer.
The chamber is a landing behind a shut door and a long pillared hall, and his band hears the
character on the stairs and comes to the door.

### A modern control configuration

A second control scheme, called modern, sits beside the classic one. The first interactive launch
offers the choice, and the options screen switches schemes while the game runs. Movement is on
`WASD`, with `Q`, `E`, `Z` and `X` for the diagonals, and the shifted letters walk in that
direction. `r` opens the full catalog of actions. `f` opens the actions available right now, and a
second `f` confirms a target. `g` picks up, `.` waits, `Ctrl+X` explores, and `<` and `>` use the
stairs or route to them. Menus and forms move their selection with the movement keys. `F2` opens
the catalog in either scheme. The help screen shows the scheme in use.

### A color theme

The game reads its colors from `theme.json` in its state directory when that file exists, one
color per line written as `#rrggbb`. A color the file leaves out keeps the game's own. "Color theme"
on the options screen lists every color the game draws, grouped as Map, Creatures, Light, Items,
Text, Panels and Bars. `Enter` on a color opens a picker, and the screen behind changes as the
choice moves, with a preview of map glyphs, an item line and a message at the top. `r` puts one
color back, and "Reset every color" puts them all back after asking. Each change is saved. On a
terminal without 24 bit color the picker offers the 256 colors it can draw.

### An options screen

Preferences live in `options.json` in the state directory, read at start. They are motion, flicker,
mouse reporting, the update check, sending runs, and the bar color, which is `gradient` or `bands`.
`--motion`, `--flicker`, `--update-check` and `--autosubmit` override the file for one run and leave
it unchanged. `o` on the title screen and `O` during play open the options screen, which also holds
the tester name. A change is kept as soon as it is made and takes no turn. Motion, flicker, bar
color and the mouse change while the screen is open, and the update check and sending runs take
effect at the next start. A setting that a flag overrode for this run says so, and changing it on
the screen keeps the player's choice.

### Learning a kind says so

When the character finds out what a potion, scroll or wand is, the message pane says so, as in
"You learn that a scroll THARR is a scroll of identify." The line comes after what the item did,
and it replaces the old "It was ..." line. A blessed scroll of identify gives one line for each
new kind, in letter order.

### `F` fires at the nearest enemy

`F` fires the readied ranged weapon at the nearest monster in sight, with no aiming step. It gives
the same refusals as `f` for no ranged weapon, an empty quiver or the wrong ammunition. With no
monster in sight it says "There is nothing to fire at.", and with monsters in sight but none in a
clear line it says "There is no clear shot." Neither spends a turn.
It works in both control schemes.

### The Seen list is sorted by distance

The Seen list shows the nearest creature or item first. Two that are equally far apart are ordered
by row and then by column, so the list reads the same way every turn.

### `replay dump`

`replay dump` writes the messages of a recorded run, one per line with the turn it came on.
Dumping one replay with two builds and comparing the files shows a change of wording that
`replay verify` cannot see. It stops with a report where the run differs from the recording.
`--output` names a file, and standard output is the default.

### A progress line for uploads

A replay upload shows a line on standard error for each file it sends, with the file's name, the
bytes sent of the total, and a bar. On a terminal the line redraws in place. When standard error is
a file or a pipe, each file gets one line.

### A what's new screen

The title screen has a "what's new" entry that shows the release notes for the versions newer than
the one last run, or the newest release when there is nothing newer. `--whats-new` prints the same
notes and stops. The game keeps the last version run in the state directory, and `--no-save` leaves
it alone.

### An action menu on an inventory letter

Pressing an item's letter in the inventory lists what can be done with it: wield or wear, take off,
drink, read, zap, apply, throw and drop. The list is always in that order with the same keys as on
the map, and entries that do not apply are dimmed. Clicking an item in the sidebar's pack opens the
same list. The inventory shows one class of item at a time, such as weapons, armor, potions or
scrolls, and the left and right arrows move between classes. The first class shows everything, and
each item keeps its letter.

### Routes fade, and the Seen list points and walks

A route drawn by clicking the map or the Seen list fades after four seconds with no move and no
other click, and a second click on the same square within that time still walks it. Pointing at a
creature or an item in the Seen list lights its square on the map, blinking about twice a second,
or steady with `--no-flicker`. Clicking a row draws the way to it, and a second click walks it.

### Explore clears the small side first

`X` looks into a dead end or a small pocket beside it before it walks on into open ground, so the
pocket is not left to walk back to at the end of the floor. A pocket counts as small when
everything around it has been seen. `X` also no longer stops in a doorway or the neck of a cave
while the room beside it still has ground left to see.

### Explore commits to a passage once it enters one

Once `X` steps into a corridor, it follows that corridor to its end before it goes back for another
exit. It no longer opens a door, looks into the corridor, and turns around.

### One key wields and wears, and swaps armor by itself

`w` wields a weapon or wears armor, by what is chosen, and `W` does the same and is no longer on the
help screen. When the slot is already full, the old piece comes off first and the new one goes on
after it, each over the turns it takes. A creature coming into view or a blow landing between the
two stops the swap, leaving the old piece off and the new one in the pack, and the last line says
so, as in "You are interrupted, and have not put on the chain mail yet!". A cursed piece that will
not come off stops the swap before it starts, and no turn passes.

### Arrows and darts wear out

Each arrow or dart that lands has a 1 in 10 chance to become damaged, and a damaged one has a 1 in
20 chance to break. Damaged ammunition is named as damaged, hits a little less hard, and does not
stack with sound ammunition. Masterwork ammunition has half the chance of damage or breaking, and
blessed ammunition half again. Stones and rocks never wear out, and arrows that creatures shoot
wear out the same way. A damaged arrow of the quiver's own kind is still picked up on the way and
goes under its own letter. Other items cannot be damaged yet, since nothing in the game does it.

### Right-click and drag pans the map

Holding the right mouse button on the map and dragging moves the view, so the player can look at
another part of the floor without moving. The view stays where it was left until the next turn or
`Escape` brings it back to the character. A right click no longer draws a route.

### Explore ignores items seen from far away

`X`, `_` and `v` no longer stop for an item seen from too far off to read. The walk goes on, and
it stops when the character comes within eight squares and can make out what the item is. Once
nothing is left to see on a floor, `X` walks toward such an item and stops when it can read it.

### Blessed and cursed are underlined in the message pane

The words "blessed" and "cursed" in the message pane are underlined, white for blessed and red for
cursed. A terminal that cannot color an underline draws a plain one. "Uncursed" is not marked.

### The quiver refills itself from the pack

When the last of the quiver's ammunition is fired or thrown, the best stack of the same kind in
the pack goes into the quiver, and the message pane says so. It ranks by the known enchantment,
then a known blessing, then the larger stack. Ammunition known to be cursed is never chosen. With
nothing of that kind in the pack, the quiver stays empty and remembers what it held.

### A key to walk to what explore just saw

`v` walks to the items `X` last stopped for, nearest first, and the next `v` walks to the next
one. It never walks to a creature, and it says "There is nothing more to walk to." when the list is
used up. An item that comes into sight on the way joins the list, and running in a direction
clears it. The list is kept in the save.

### Explore does not stop for torches

`X` and `_` no longer stop when a torch comes into sight, and they leave torches out of the items
they name when they stop for something else.

### Explore collects the quiver's ammunition

`X` walks to arrows or stones that match what is in the quiver, or what an empty quiver
remembers, the way it walks to gold. Known piles come before unseen squares, nearest first, and
the pickup on arrival goes into the quiver without stopping the walk. Other ammunition is left
where it lies, and `_` does not turn aside for any of it.

### Stairs down land far from the arrival

The down staircase is placed in a room at least half the floor's longest walk from the up
staircase, so a floor is no longer over in a few steps. A floor too small for that uses the
farthest room. An existing seed keeps its layout and its up staircase, but creatures, sconces and
loot may sit on different squares where the down staircase moved.

### Explore walks to gold it sees

`X` walks to gold the character can see or remembers before the next unseen square, nearest pile
first, picks it up and carries on in the same walk. Gold found gone on arrival is forgotten, gold
out of reach is passed over, and `_` does not turn aside for gold.

### The quiver remembers its ammunition

Firing or throwing the last arrow or stone leaves the quiver remembering what it held, and the
memory is kept in the save. Walking over matching ammunition, or picking it up with `,`, puts it
back in the quiver. The equipment panel shows the empty quiver dimmed as "no stones", and keeps the
row when a short screen hides the empty slots. Wielding another kind or taking the quiver off with
`T` forgets it.

### Windows support

The game builds and runs on Windows, in WezTerm and Windows Terminal, and every release carries a
Windows zip. Saves and state live where Windows keeps them, and the specs run on Windows in CI.
Anything that runs an external command is compiled out on Windows, so a Windows build has no
process chain in `--dump-terminal-info`.

### Explore picks up gold and stops for new items only

`X` and `_` pick up gold they walk over and walk over other items without stopping. They stop when
an item the character has not seen before comes into sight, and say what it is, such as "A pink
potion and a long sword come into sight". Items already seen, on the floor or in the pack, are
ignored, so a floor already walked explores in one go.

### Five floors and the amulet

The dungeon has five floors with a sixth holding The Mighty Amulet of MacGuffin, deeper floors
spawn more and tougher creatures, and the staircases do not line up between floors.

### Floors of varied size and shape

A floor is anywhere from a quarter to four times the usual area, square or long, and is dug as a
tree of rooms, a looped grid, a cave, or a mix, sometimes mirrored. Wall-following fails on some
floors.

### Creature variety, factions and gear

Each species has variants that appear at different depths. Creatures belong to factions that fight
each other, shoot slings and bows, flee when hurt and regain health, open doors, and pick up and
wear gear better than their own. Ants swarm with flanking and jellies split.

### Doors and spikes

Doors can be shut and spiked, and a band treats a shut door as a wall until something opens it.

### Weapon speed

Actions cost different amounts of time by weapon and by creature, so a dagger strikes more often
than a great axe.

### Smarter pathing

Creatures route around each other and take detours rather than queueing in a corridor.

### A matchup table

`--matchup` prints how each kind of creature fares against a character of each of five kits.

### The minor healing potion

A potion of minor healing that the character starts with, common on the first floor and rare
after.

### Small fixes

The viewport follows a teleport and a floor change, a fight with several archers no longer
scrolls messages past without `--More--`, stacks recombine when an item becomes known, and a bare
`crystal-roguelike` starts a game.

### Test builds and releases

A test build records every run, is built statically for macOS and Linux beside each release and
nightly, and the release page carries the version's changelog entry.

### Replay submission

With agreement given once, each run's replay log and save are sent to the developer when the game
exits, and anything that could not be sent goes out next time. The replay commands read the
gzipped logs that arrive.

### The update check

The game says when a newer release is out and where to get it, asking GitHub at most once a day.

### The colour requirement and the terminal report

The game requires 256 colours and refuses to draw without them, saying what it found.
`--dump-terminal-info` prints one line of JSON about the terminal for a bug report.

### Do not shoot missiles into walls

Aiming a shot or a throw offers only monsters the missile can reach, and `Tab` skips the rest. The
cursor stays on the character with a note when nothing can be reached, and can still be moved onto
a covered monster by hand.

### Paths look natural

A route to a square in view runs along the straight line to it, and a route around something bends
once and runs straight after. Routes are the same length as before and no rule changed.

### Highlight the current turn's messages

Messages from the current round are drawn bright, and earlier ones in the usual colour, so what just
happened stands apart from history.

### The targeting key aborts targeting

A second `f` or `t` while the target picker is up closes it with no shot and no turn, the same as
Escape.

### `X` for explore

`X` walks toward the nearest unseen square and sweeps a room before leaving it, stopping and saying
why when a creature appears, the character is hurt, they step onto something, or nothing is left to
see. `_` picks a square to travel to. Both are recorded as actions, and knowledge is cut into
chambers.

### Balance of the first floor

Goblin scouts are one creature in seven on the first floor instead of one in three, and carry
1d4+1 stones. Over 200 bot runs deaths fell from 43% to 24% and leaving floor 1 alive rose from
64% to 83%. Deeper floors are unchanged.

### The seed on the help screen

`?` shows the run's seed and a diagram of the eight movement keys with arrows.

### Missiles fly before they land

A shot, a thrown item, a bolt from a wand and a creature's arrow or stone are seen crossing the
floor before the hit, the damage and the message appear. The map, the bars and the log show the
result once the missile has landed, and the death screen waits for it. A creature's shot was not
drawn before.
