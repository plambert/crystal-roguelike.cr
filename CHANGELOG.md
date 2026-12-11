# Changelog

All notable changes to this project are recorded here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and the project uses
[Semantic Versioning](https://semver.org/spec/v2.0.0.html). The version is written in `shard.yml`,
and a tag of the form `vX.Y.Z` builds and publishes a release.

## [Unreleased]

### Added

* The hover box shows a bar under a hurt enemy's name, with ten cells and no numbers. The full
  cells are solid blocks and the lost ones are light shade, so the bar reads without color.
* `S` in the replay viewer saves the game as it stands at that point, as a new character. It asks
  for a name and offers the recorded name with the turn after it, such as "Ketaern-41360". A name
  already in the saves directory is refused. The viewer says where the save went and how to
  carry it on. It saves only a point the replay has checked against the recording.
* `replay save --turn N [--name NAME] FILE` writes the same save from the command line, at the
  last point at or before turn N.
* A game carried on from such a save is marked "disqualified", for good. The title screen, the
  ending screen, `--saves` and the message after the game all say so, and its uploaded runs carry
  the mark.
* A game saved under one version and loaded under another keeps a packed copy of itself beside its
  replay, as it was loaded. The replay viewer and the other replay commands start from the latest
  such copy, and say that the turns before it were played under an earlier version and are not
  shown. Uploaded runs carry the copy.
* Uploaded runs carry the player's settings from the options screen, except the tester name, plus
  the theme and the terminal size. A theme the player named is sent as "custom". The question
  that asks whether to send runs says so.
* A saved game can be open in only one window at a time. Loading it in a second window, from the
  title screen or with `--character`, says "Sparky is already open in another window." and goes
  back to the title screen. The title screen and `--saves` mark a game that is open elsewhere. A
  game that crashed or was killed does not stay locked. The replay commands still read the replay
  of a game that is open.

### Changed

* The hover box is a setting, "Hover box" under Input on the options screen, and the game
  remembers it between sessions and for every character. `` ` `` still turns it on and off, and
  now saves the choice.
* Replays recorded by version 0.8.0 and earlier no longer load. The game says which version still
  plays them. Saved games from 0.8.0 still load.
* Readying darts or rocks puts them in your quiver, and your melee weapon stays in your hand.
  With darts or rocks in the quiver, `f` aims a throw and `F` throws at the nearest enemy in
  reach, with no bow or sling needed. A throw this way does a thrown dart's or rock's damage, even
  with a bow in your other hand, and `T` remembers it. When the stack runs out, the next stack of
  the same darts is readied. Darts and arrows share the one quiver.
* With nothing in the quiver and no bow or sling, `f` says "You have nothing readied to shoot or
  throw." With arrows or stones in the quiver and no launcher, it names the launcher you need.
* Cursed darts or rocks in the quiver can be thrown, as cursed arrows can be shot.
* When your best arrows, darts or rocks run out and the quiver readies a lesser stack, picking up
  the better ones again puts them back in the quiver, and the lesser stack goes back to your pack.
  This takes no extra turn. Readying ammunition or emptying the quiver yourself stops it, so the
  quiver keeps what you chose. Cursed ammunition is never readied this way.
* A run along a wall stops one square before an opening or a door in the wall, so the opening is
  diagonally ahead and you are not yet in line with what is beyond it. The same goes for a side
  corridor, a junction, and a corridor opening into a room. Run again to go on past it. In the
  dark, a run still stops level with an opening it could not see from the square before.
* A run that starts on a door crosses the room beyond it. It goes past openings and doors in the
  walls beside it, and stops at the far wall, on a door there, or for anything else that stops a
  run. If it reaches a corridor on the far side, it follows the corridor as any run does.

### Fixed

* An explore going to pick up an item no longer stops when that item comes into sight, and walks
  on to pick it up. This happened for an item found by a scroll of item detection, or seen from too
  far off to read. Walking to a square with the mouse or from the item search no longer stops for
  the items you are walking to either. A different item, or food that has rotted since you saw it,
  still stops the walk.
* Gold, iron spikes, the amulet, food, beast parts such as rat tails and wolf fangs, bones and
  putrid masses can no longer be blessed or cursed. A blessing did nothing on them, and a blessed
  stack took a pack letter of its own beside the plain one. A scroll of blessing or of remove
  curse does not offer them, and a blessed scroll of blessing passes them over.
* Iron spikes found in the dungeon join the spikes you carry at once, rather than sitting apart
  until you work out that they are uncursed.
* A saved game that holds blessed or cursed items of these types loads them as plain, and puts
  stacks that are then alike back together. In the pack, the stack keeps the first letter.
* A grayed-out row in a menu, such as a corpse in the pick-up list that you are not hungry enough
  to eat, now shows the highlight when you move onto it. The row keeps its gray text on a dark
  blue bar, so you can see both that it is highlighted and that it cannot be chosen. The theme
  editor has a new color for that text.
* The hover box names an enemy you can see on the square, and what it is doing, above the items
  and the terrain. Before, it left the enemy out, and a square with only an enemy showed no box.
* Sorting a list of items by name puts each item under the word that tells it apart, so a scroll
  of repair comes after two scrolls of blessing, and a loaf of bread sorts under "bread". The
  count, the plural, and words such as damaged, fine or keen no longer change the
  order. Items that are alike put the better one first. This holds in the pack, the pick-up list
  and the food bag, and for items the same distance away in the item search. Sorting by weight,
  by class or by type puts items that tie in the same order.
* The game no longer hangs when a long game ends or is saved for sending. This happened to a game
  carried on from a save that names no replay, whose replay begins with the whole game written
  out. Saving that game read the whole replay back, and the game could stop there for good.
  Saving a large game also uses far less memory.

## [0.8.0] - 2026-12-09

The dungeon grows to ten floors with new creatures and an orc warlord, and adds hunger, thirst and
food, new combat rules, magic and unidentified equipment, noise, and pickup and explore settings.

### Added

* The dungeon has a name, different each game, one of sixteen such as The Infamous Dungeon or The
  Dungeon of Doom. A new game's log starts with a line that names the dungeon and the amulet you
  came for, as in "After many adventures and travels, you arrive at the fabled Dungeon of Doom,
  where you believe you can find The Dire Amulet of Direness. Will you survive and return in
  triumph, or die like so many others before you?" On a terminal too small to show the whole
  opening, the game waits for you to page through it with Space before you play.
* The dungeon is ten floors deep, and the amulet chamber lies under floor 10. Below floor 5 the
  slimes, goblins, ants and shallow beasts give out one by one. Orcs grow commoner with depth.
  Werewolves and stone golems hold floors 6 to 10, and iron golems floors 8 to 10.
* From floor 5 down, rooms hold more creatures, and from floor 7 down more rooms hold any. Floors
  below floor 5 are drawn larger, up to a third larger on floor 10. Gold piles below floor 5 are
  larger.
* Ulgroth, the orc warlord, guards the amulet with two orcs and an orc archer. The chamber is now
  a landing behind a shut door and a long pillared hall. His group hears you on the stairs and
  comes to the door. He wears chain mail and a shield, swings a long sword, and does not run.
* Experience levels past 9 need half again as much as the level before, in place of twice as
  much, so you keep gaining levels on the deeper floors.
* Rats come in groups from the first floor and giant rats from the second. Wolves hunt in groups
  of two or three from the third floor and circle round to your back. Boars come from the third
  floor, giant snakes lie alone from the fourth and bears from the fifth. Werewolves lead groups of
  wolves from the sixth floor down to the tenth. Rats dodge some attacks.
* Beasts fight every other creature, other kinds of beast included.
* Skeletons and zombies share rooms from the second floor. They walk straight at you, never run
  and go on looking for you a long time. A skeleton often carries an old weapon and fights with it.
  It parries some attacks and turns a little of every hit. The undead fight every creature that is
  not undead.
* Imps come alone from the fourth floor. They are fast and hard to hit, dodge some attacks, open
  doors, run when hurt and fight every other creature.
* Gelatinous cubes come from the fifth floor. They are slow and tough, and often hold coins and
  potions.
* Stone and iron golems guard the floors below the fifth, and stone golems go down to the tenth.
  A golem fights only you, and no other creature fights it.
  + A golem guards a post. It stands in a doorway or a corridor and sleeps there through anything
    it sees or hears. It wakes when you step beside it or hit it.
  + A golem woken by a shot, a thrown thing or a bolt launches itself at you with surprising speed
    for a few turns.
  + An awake golem follows you round corners, searches for you when it loses sight of you, and
    breaks a shut door down in two to four blows. About eight steps from its post it gives up,
    walks back, and goes to sleep there. It pays no heed to you on the way back, and it never
    heals, so you can wear one down over several trips.
  + Golems walk slowly, so you can get away from one even in chain mail.
  + An iron golem shrugs off part of every hit, a wand bolt included. A wand of striking is its
    bane. Its bolts hit an iron golem far more often and do three times the damage.
* A new goblin warrior comes alone or in pairs on the first four floors. It has a dagger, strikes
  quickly, dodges some attacks and dies quickly. Most wear small leather armor, some a masterwork
  suit, and a few a padded jacket, which makes them quicker still.
* Some creatures wear body armor and are slowed by it as you are. Goblin scouts wear small leather
  armor. The armor a creature always wears can be cursed or blessed and rolls its level and
  quality, as other armor does. A creature that wears none counts its own hide as its armor. Rats,
  wolves and imps walk a tenth quicker than a turn a step. Bears and zombies walk a little slower,
  and gelatinous cubes and golems slower still.
* Fighting, missiles, wand bolts and breaking doors make noise. A sleeping creature that hears it
  stirs, stands still for a turn, then searches toward the sound. Awake creatures head for the
  sound. Noise goes around walls and is muffled by shut doors. Breaking a door down, and each
  swing at the door, is heard along the floor's corridors. A thrown rock draws creatures to where
  it lands.
* You hear fighting and other noise from out of sight, with the direction it came from, once
  every ten turns for each kind of sound. A blinking note on the map points toward it.
* A noise bar, marked with a note, shows how far your recent noise carried and falls as turns
  pass. For one turn after you make a noise, the map tints the squares it reached, brightest at
  the source. A ring spreads out from you first unless motion is off. The colors are in the
  theme editor.
* You get hungry and thirsty. Both build every turn, and a turn is ten seconds. Eating takes
  hunger away by what the food feeds, and drinking takes thirst away. Hunger first tells on you
  after 6 hours, makes you hungry at 12, famished at 24 and starving at 60, and kills you after
  six weeks. Thirst makes you thirsty at 7 hours, parched at 24 and dehydrated at 48, and kills
  you at 72. Dying of thirst shows a few hours before that. A death from hunger or thirst has its
  own line on the end screen.
* Hunger and thirst wear you down by degrees rather than in steps, and the two add together. As
  they grow you walk and act more slowly, heal more slowly, cause damage less often, hit for less,
  and your scores sink toward 3. A little hunger is a small drag. Starving and dehydrated together
  leave you nearly helpless. Near the end you stop healing and lose hit points, faster as it gets
  worse.
* A waterskin of 20 units starts full. Each drink from it takes away 75 minutes of thirst, so a
  full skin is about a day of water. You drink only when you choose to. `D` drinks one unit, and
  `Ctrl+D` does it under modern controls. The action catalog lists it as Drink water. You cannot
  drink when you are not thirsty at all, and that costs no turn.
* Fountains, drawn as `{`, give water. Floor 1 always has one in the room you start in, a few steps
  from the stairs. Below it a floor has one in a room: three floors in four on floors 2 to 4, one
  in four on floors 5 to 7, and a little under half on floors 8 to 10. You never go more than three
  floors in a row without one on floors 2 to 4, two on floors 5 to 7, or four on floors 8 to 10.
  The amulet chamber has none. A scroll of magic mapping shows the fountains on the floor, though
  still not the stairs. The fountain color is in the theme editor and reads at 4.5 to 1 in every
  built-in theme.
* Standing on a fountain you can fill your waterskin, one turn for each unit, until it is full or a
  creature comes into view, and drink from it for free, which takes away all your thirst. In the
  traditional controls `U` drinks and then fills. In the modern controls both are in the `f`
  actions list.
* Drinking any potion also eases your thirst a little, by about 15 minutes.
* Fourteen kinds of food lie about the floors in five families: grain, meat, fruit, nuts and
  cheese, and roots and herbs. Food you pick up goes in a food bag that holds weight 40, takes
  no pack letter and costs no pace. If the bag has no room, the food stays on the floor.
  Automatic pickup and `X` take food when the bag has room. You start with two rations.
* Floors 1 to 3 hold the most food. Floors 4 to 7 hold very little, often one item, so you live
  on what you carry down and what you kill. Floors 8 to 10 hold a little more again.
* Food goes stale, then rotten, then putrid as it ages, except rations, which keep. Stale food
  feeds half as much. Rotten food stays in the bag, and eating it makes you sick for a while, so
  your attacks cause damage less often. The line that says food in your bag has turned names the
  food as it was before it turned. Meat names its freshness, as in "a piece of stale meat".
* Food goes putrid at three times the turns it keeps fresh. Putrid food in your food bag turns
  into putrid masses in your pack, or at your feet when the pack is full, and the message log
  says so. Food on the floor turns into putrid masses where it lies. Putrid masses stack without
  limit, weigh 1, never spoil and cannot be eaten. Automatic pickup takes one only when it stacks
  with one you carry. Putrid masses on the floor vanish after 1,000 turns there, so floors do not
  fill up with them. Those in your pack keep.
* Eating fresh food gives a buff for 300 turns by family. Meat makes you quicker, fruit eases
  thirst, nuts and cheese steady your aim, and roots and herbs steady your hand. Grain feeds the
  most and gives no buff. A buff does not stack with itself. Stale food gives half the buff.
* Eating stops when you are full. Food you could not finish stays in the bag, partly eaten. If
  you are too full to eat at all, you are told so and no turn passes.
* Beasts, goblins, orcs and ants leave a corpse when they die. Undead leave a putrid mass and
  bones, or bones alone for a skeleton. Bones go in your pack, one pile to a letter. A corpse
  stays fresh for 600 turns and rots to a putrid mass at 1,200.
  + Picking up a fresh beast corpse cuts it into meat for the bag. A small or medium beast gives
    one piece and a large one gives two. The meat is as far through its fresh time as the corpse
    was, and fresh meat keeps for 300 turns. A piece feeds less than an apple, so meat helps but
    does not feed you on its own. A fresh piece also eases your thirst by 15 minutes, a stale one
    does nothing for it, and a rotten one makes you 30 minutes thirstier.
  + When your food bag has no room for the meat, the corpse stays where it lies and the game
    says so. When the bag has room for only some of it, the game says how many pieces fit and
    asks whether to cut the corpse up. Yes cuts it, and the meat that does not fit lies on the
    floor. No leaves the corpse and takes no turn.
  + Picking up everything on a square passes over a corpse that cannot be cut, and says why only
    when nothing else was picked up. Automatic pickup never cuts a corpse.
* You can eat a corpse where it lies only when you are starving, after 60 hours without food. Until
  then the pick-up menu shows it as a dimmed row that says "eat when starving". Once you are
  starving the row says "eat some (starving!)", and a fresh beast corpse gets that row as well as
  the one that cuts it.
* Goblin, orc and werewolf corpses are never cut up. When you are starving you can eat one where
  it lies, but each meal of one takes 1 off your maximum hit points for good, and you are told
  so.
* Your character is human. Eating a human corpse is cannibalism. The pick-up menu marks the row
  "cannibalism", and the first meal of one makes you a cannibal for good, which the game tells
  you and keeps in your save. No human corpses turn up in the dungeon yet.
* Beasts sometimes leave a part beside their corpse. Wolves leave a liver or a fang, bears a heart
  or a claw, boars a liver or a tusk, snakes their eyes or their skin, and ants a glob of jelly or
  a mandible. Each part turns up about one death in four. Rats leave a tail about one death in
  ten. Goblins, orcs and werewolves never leave parts.
  + The edible parts go in the food bag, spoil like fresh meat and feed only a little. Eating a
    fresh one gives a strong buff for 600 turns. A liver closes your wounds three times as fast,
    a bear heart adds 2 to your melee damage, snake eyes let you see 4 squares around you in the
    dark, and ant jelly makes you quicker than a meal of meat does. Each buff shows as a pill.
  + The inedible parts go in the pack on the food page and stack by kind. They never spoil. They
    are kept for alchemy and do nothing yet.
* A food bag screen lists what is in the bag, with stale, rotten and partly eaten food named so,
  and what each stack weighs. It also lists any corpse you are standing on. Each row shows how
  long the stack feeds and, for food that spoils, about how long until it turns stale, rotten or
  putrid. The title shows the water in the skin and how long it lasts. A row too wide for the
  screen drops the spoiling time first, and then the feeding time.
  + It opens sorted in the order `e` eats, so the food `e` would eat is first and rotten food
    last. Left and Right sort it instead by weight, type, value, name or freshness, and the bag
    opens on that sort until you quit.
  + Pick a row to eat it or drop it. Picking rotten food and choosing eat asks first.
  + Two rows end every page. `+` eats all the food that turns within the hour, soonest first,
    until you are full. `-` drops all the rotten food and putrid masses in the bag and the pack.
    Each meal or drop takes its turn, and either stops at once if you are hurt or a creature
    comes into view.
  + Press `E` to open it, or pick the food bag row at the end of the inventory. With modern
    controls it is in the inventory and in the action catalog under Items.
* `e`, or `Ctrl+E` with modern controls, eats with no menu. It eats the food that will next go
  stale, rotten or putrid, and between two that turn together, the one further along. Rotten food
  is passed over while anything else is left. When only rotten food is left, you are asked first.
* The character pane has a food line and a water line, below your temporary effects. The food
  line gives about how long until you next grow hungrier. The water line gives the water in the
  skin out of 20 and about how long until you next grow thirstier. Once you are hungry or
  thirsty, the stage name starts the line, and the time runs to the next stage or, at the last
  one, to death. Times count ten seconds to a turn and round down to ten minutes, as "50m" or
  "4h10m". From ten hours up they show whole hours, as "20h".
* Food buffs and being sick each show as a short labeled pill in the character pane, with no bar
  and no count. Pills sit side by side and wrap to the next line when a line fills. Buffs are
  green and debuffs are red. Both colors are in the theme editor, and the pills and their text
  read at 4.5 to 1 or more in every built-in theme.
* Your save keeps each achievement you earn, with the turn and the time you earned it. The
  game tells you when you earn one, and the character pane lists them under your scores. The
  screen a run ends with lists them too. The first is "cannibal", for the first meal of your own
  kind.
* Weapons and armor can be magic. A magic piece carries a named bonus before its name, after it, or
  both, as in "keen long sword of piercing" or "sturdy leather armor of the eel". There are twenty
  of them, from more to hit, crit, damage and quicker blows to penetration, parry, a stun on a
  parry, AC, DR, dodge, deflect and spikes that cut an attacker you parry. Magic is rare on floor 1
  and common by floor 10, where more pieces carry two bonuses, the bonuses are larger, and stronger
  ones such as "razor", "of sundering" and "adamant" turn up. A named bonus is rare on the
  shallowest item level it can appear on and grows common over the next two. Once "razor", "of
  sundering", "of the wind" or "adamant" is common, its weaker form, "keen", "of piercing", "of the
  eel" or "tempered", turns up half as often. A blessed piece is magic more often and rolls toward
  the top of each range. What enemies carry is magic as often as it would be one floor higher. Each
  bonus has its own line in the item's description. When one piece has more than one source of
  dodge, parry, deflect or DR penetration, they combine as the chance that at least one comes
  through.
* Each named bonus on a cursed piece is a bane half the time: "clumsy" to hit, "dull" damage,
  "leaden" blows, "thin" AC, or "of misfortune", which lets attackers get lucky more often. A named
  bonus on a cursed piece rolls anywhere in its range. A scroll of remove curse lifts the curse and
  leaves the bane.
* Weapons and armor you find are unidentified. Until you identify one, its name shows only the
  bonuses you can see on it, which are "heavy", "adamant", "spiked" and "leaden", and its
  description gives none of its numbers: no to hit, damage, AC, DR or damage per turn. A bonus you
  can see is described in words. Its swing, weight and slot still show. Your starting equipment is
  identified.
* A piece identifies itself after 3 to 10 uses, a different number for each piece. A weapon is
  used by an attack that causes damage, and armor and shields by every attack on whoever wears
  them. Uses count whoever holds the piece, so an orc's sword that has hit you is partly known
  when you pick it up. Watching two creatures fight counts when you can see both. The log says
  "You have the measure of the long sword." and gives the full name when it changed.
* A scroll of identify identifies a weapon or a piece of armor. The "Identify what?" menu marks
  one with its stats left to learn, as in "(stats unknown)" or "(blessing and stats unknown)".
* Weapons and armor you use but have not identified count as an average piece for the floor you are
  on. The character pane writes the AC with a "~", as "~10.5", and the to-hit and crit the same
  way. While you wield an unidentified weapon it writes "? dps". Against a creature whose equipment
  is unidentified the rate is counted with average equipment, written "~2.10 dps" in the pane and
  "about 2.10 dps" in a weapon's description.
* Plate armor, the heaviest body armor, turns up from floor 6. It has the most AC and is the one
  armor that turns part of every blow. You attack two fifths slower in it and walk slower than in
  chain mail. Blessed plate slows your attacks only a quarter.
* Body armor has a weight class that sets how fast you walk and attack. With nothing on you walk
  a tenth quicker than a turn a step. Leather armor walks at a normal pace, and chain mail a
  little slower. Chain mail adds a tenth of a turn to each melee blow. A shield adds a tenth to
  each blow and does not slow your walking. An armor's description says how much it slows your
  walking and your attacks, and putting it on or taking it off says what changed.
* A padded jacket is a light body armor that is easier to move in than leather and protects less.
* You can use a shield cut for another size, such as a small one a goblin dropped. It gives 1.0
  less AC, and its description shows the loss, as in "AC 2.0 - 1.0 (wrong size)". Other armor
  still fits only its own size. Goblins can now carry a shield of your size the same way.
* The oil of resizing is the first oil. It turns up in place of some of the potions and scrolls
  lying about, as a vial of colored oil until you know it. Use it with `q` and pick what to put it
  on. It cuts a piece of armor that is not metal for you, so you can wear the small armor goblins
  drop. Chain mail and plate armor are metal, and the oil runs off them. The oil is used up
  either way.
* `/` opens a search panel listing every item you remember on this floor, nearest walk first,
  with how far away each is and how long ago you saw it. Items are named only as well as you made
  them out. Typing narrows the list, and choosing an item shows the way to it on the map without
  walking. Tab, Enter or the panel's Map button hides the panel and lights every match on the map,
  where the movement keys pan the view and hover mode is on so pointing at a match shows what lies
  there. Tab, Escape or a click on the bar brings the list back. While the search is open, matching
  items come first in a pile's lists. It is in the modern action catalog as Find an item.
* A key in a list of items puts up a menu of orders, `r` in the modern scheme and `=` in the
  traditional one. The inventory, drop and other lists of what you carry sort by inventory, name,
  weight or class, and the pick-up list by as found, name or class. Inventory order and as found
  are the defaults. Sorted by class, a heading names each class, and the highlight steps over the
  headings. In the food bag the key picks one of its six sorts. Each list keeps its order until
  you quit.
* A "Pickup rules" row on the options screen opens an ordered list of rules that say what you pick
  up as you walk. Each rule names a sort of item, or anything, and may ask whether you put it down,
  know it is cursed or blessed, have identified it, carry a pile it stacks with, hold it in your
  quiver, whether it has spoiled, and whether it is a melee weapon or armor better than the one you
  use. The first rule that matches an item says take or leave, and a last row says what happens to
  everything else. `+` adds a rule, `-` removes one, `[` and `]` move one up and down, and Enter
  edits one. The rules you start with pick up what the game always picked up, and Reset puts them
  back.
  + A rule that asks whether a weapon or a piece of armor is better than yours counts one you
    have not identified as better, since it is worth a look.
  + Gold is a rule like any other, so a list without it leaves gold on the floor, and `X` then
    does not walk to gold.
  + During play the rules change your character and are kept in the save and the replay. From
    the title screen they set what a new character starts with, in `options.json`.
  + A bot can change the rules at any point in a run with the `configure` action, in a new
    optional `pickup` field. It takes no turn.
* An "Explore" row on the options screen opens the settings for `X`. They set how far a small
  pocket may be and still come first, how large a pocket may be, and whether `X` walks to gold, to
  what automatic pickup takes, and to items too far off to read. They also say whether it
  finishes a room or a corridor before it leaves. Each thing that stops a walk can be turned off.
  Two new stops can be turned on, for a creature attacking you, hit or miss, and for finding
  the stairs down. The defaults are the explore you know.
  + Drink when thirsty is on by default. With it on, `X` drinks from the skin just before thirst
    sets in and walks on, and never drinks more than it needs. With it off, or with an empty skin,
    `X` stops when you grow thirsty. `X` also walks to a fountain it knows of once your waterskin
    is empty or you are thirsty, drinks, and fills the skin before it goes on. It tops the skin up
    at any fountain it crosses.
  + Eat when hungry is on by default. With it on, `X` eats from the food bag once hunger first
    tells on you, at 6 hours, and walks on. It eats what `e` eats, the food that will spoil first,
    and keeps rations for last. It eats rotten food only when you are starving and nothing else is
    left, and it never eats a corpse. With an empty bag, `X` walks on. With the setting off, `X`
    stops when hunger sets in.
  + Drop rot when safe is on by default. With it on, rotten food and putrid masses in your pack or
    food bag are dropped, one stack a turn, when you wait, rest or explore. It happens only while
    no creature is in sight and no blow has been struck either way for 8 turns. Each drop writes
    one line, and a rest or an explore goes on past it.
  + During play these settings change your character and are kept in the save and the replay.
    From the title screen they set what a new character starts with, in `options.json`.
  + `--explore` sets them for one run, as in `--explore reach=2,gold=off,stop=attacked+stairs`,
    and leaves the file unchanged. It also applies to a character you carry on.
  + A bot can change them at any point in a run with the `configure` action, which takes no
    turn.
* While `X` explores, the line under the map says what it is doing beside the floor, such as
  "Floor 7 - Walking to fountain" or "Picking up 3 arrows". Items are named as well as you have
  made them out. Filling the waterskin pauses a moment at the start so you can read it. On a narrow
  screen the floor stays and the rest is cut short. When the walk stops the floor shows alone.
* A walk to the stairs or to a square you picked says where it is going under the map, as `X`
  does: "Walking to stairs down", "Walking to stairs up" or "Walking to chosen location". A walk
  started from the right-click menu names its errand, such as "Going to open door" or "Going to
  pick up a dagger". A rest says "Resting", and filling the waterskin at a fountain says
  "Filling your waterskin". Each goes away when the walk or the rest ends.
* While `X` explores, the map shows the way to the square it is heading for, in a fainter green
  than a way you draw. It shows only when more than two steps are left, and changes when explore
  changes its mind. When the walk stops it stays a few seconds and then fades. Your own route,
  a click, a new walk or a turn takes it off at once. Themes have a new color for it.
* A right click on a square of the map opens a menu of what you can do there. It offers Examine,
  Walk here, Open, Close, Spike, the stairs, Drink and Fill at a fountain, and Pick up, shown with
  their keys and dimmed when they cannot be done now. A square out of reach shows the way to it
  while the menu is open. Choosing a verb walks you there first and does it on arrival, and any
  key, click or interruption on the way drops it. Spike asks "Spike the door?" before the spike
  goes in, as `c` does. With the examine cursor on the map, `m` opens the same menu in both
  control schemes. A right click that moves more than a cell still drags the view.
* The backquote turns hover mode on and off. With it on, the items on the map square under the
  pointer show in a box beside the pointer instead of in the info panel. The box's first line names
  a sconce, door, staircase or fountain on the square, so a square with one of those and no items
  gets a box too. The box waits until the pointer has rested on a square for a third of a second,
  so moving the mouse across the map draws nothing. It sits beside the square, turns to the other
  side near an edge, and comes down on any key, a click, a turn, a menu or the pointer leaving the
  map. It is in the modern action catalog as Hover box.
* With the modern controls, `t` throws something, and `T` throws the item you last threw at the
  nearest enemy with no aiming. If you have none of it left, `T` asks what to throw first. The
  action menus offer Throw at nearest enemy too.
* The color theme editor opens on a Themes list: the game's three themes, then every theme in the
  `themes` folder by name. Press `Enter` on one to use it. The theme you are using is marked, and a
  theme file you drop into the folder shows up the next time the editor opens.
* The color theme editor has a Share section. It copies the theme you are using to the clipboard
  as an `rltheme:` link, and saves it under a name you type as a file in the `themes` folder of
  the state directory. Paste an `rltheme:` link, or the JSON from a theme file, into its Paste
  theme row to use it at once. A pasted theme that has a name is saved in the `themes` folder
  too. A paste that does not read, or has a color that is not `#rrggbb`, says what is wrong and
  changes nothing.
* Two new color themes. High contrast has a black ground and bright colors. Paper has a light
  ground and dark ink, for a terminal with a light background. Every text color in both is at
  least 4.5 to 1 against what it is drawn on.
* At startup the game writes its three themes, Default, High contrast and Paper, into the `themes`
  folder, and puts a file back when it has been changed. To change one of them, save it under
  another name. The editor offers a new name when the theme you are using is one of these.
* A haste, a slow or a blindness on you gets its own bar in the character pane, below the
  experience bar. The bar shows the effect's name and the turns it has left, empties as it wears
  off, and goes away when it ends. The three bar colors are in the theme editor.
* Menu rows you cannot choose have a color of their own in the theme editor. In the Default theme
  it is brighter than before and reads at 6 to 1 against the ground.
* The debug console's `spawn` takes a size, as in `spawn small shield`, an item level, as in
  `spawn l5 long sword`, a quality word, as in `spawn 12 fine arrow`, and a named bonus, as in
  `spawn keen dagger of piercing`.
* The debug console's `save-copy <path>` writes a copy of the game to a file, from the working
  directory or at an absolute path, and says where it went. It refuses to replace a file unless
  given `-f`. The copy loads like any save, and the running game and its replay log do not
  change. Tab completes the path.
* The game emits a `stat_changed` event each time one of the character's stats changes. It names
  the stat, the old and new values, and the cause. It covers hit points, maximum hit points,
  experience, level, the five attributes, gold, armor class, to-hit, melee and ranged damage
  dice, ranged to-hit and speed, which it names `pace`. Bots read it in the event stream and the
  events file holds it.
* Bots get `drank`, `hunger_stage` and `thirst_stage` events, and `drink` and `cut` actions. The
  `drank` event says how many turns of thirst the drink took away, and a potion that eases
  thirst writes one with source `potion`. The `over` event names the cause of a death from hunger
  or thirst. A `pickup` of a corpse is refused with `bag_full` when the food bag has no room for
  any of its meat, and with `bag_short` when it has room for only some. `cut` cuts a corpse with
  room for some of its meat and leaves the rest on the floor. It is refused with `bag_full` when
  there is no room, and `legal` lists it only when there is room.
* The bot observation gives the character's hunger stage, thirst stage, the water in the
  waterskin with its capacity, the exact hunger and thirst debts in turns, and the severity the
  penalties read, from 0 to 1. The keys are left out when hunger and thirst are off.
* The bot observation gives the food bag: how many items it holds, its weight and limit, and each
  stack's id, name, count, family, freshness, whether it spoils, how much it feeds and its weight.
* The bot observation gives the new combat numbers. An item gives its level, quality, to hit,
  crit, crit multiplier, the share of DR it ignores, lucky, damage range, AC, DR, dodge, parry,
  deflect and affixes, and `stats_known`. A weapon gives its swing, and a ranged weapon its draw.
  Its stats are left out until it is identified, and only its obvious affixes are named. A piece
  of armor gives the slot it goes in, `worn_on`, as soon as its kind is known. The character gives
  accuracy, crit, crit multiplier, lucky, AC, DR, dodge, parry and deflect. A creature in full
  view gives its hit points, each side's chance to cause damage, the damage per turn each way, and
  whether its equipment is identified. Every new number is a raw fixed-point integer.
* `--no-frame-rate` draws runs, explores and travels as fast as the game can work them out, for a
  session nobody is watching.
* `--trial` games run without hunger and thirst, because the trial bot never eats or drinks.
  `--trial-sustenance` turns them on.
* Replay exports are format 4. The header gives `scale` and `chance_scale`, the numbers a
  fixed-point value and a chance are divided by.

### Changed

* The amulet has a different name each game, one of ten: The Mighty Amulet of MacGuffin, The Dire
  Amulet of Direness, The One, True Amulet, The Amulet of Blatant Plot Device, The Amulet of
  Unspecified Power, The Ancient Amulet of Antiquity, The Extremely Important Amulet, The Amulet
  at the Bottom of the Dungeon, The Legendary Amulet of Legend, or The Amulet of Gosh, Whatever,
  Sheesh. A saved game and a replay keep their names.
* Combat runs on new rules. A blow can take a fraction of a hit point. Messages show the damage
  rounded to a whole number, and a hit that rounds to 0 is a graze, as in "You graze the orc."
* Hit points are kept in hundredths, for you and for every creature. The screen still shows whole
  numbers, rounded up.
* A creature's hit points are rolled from a range for its type, most often near the middle,
  instead of from dice.
* Every enemy has fixed fighting numbers of its own, the same on every floor. Your accuracy grows
  with your level, and so does your armor, so an enemy you meet again deeper down causes damage
  less often and falls faster. Three floors deeper, the same enemy dies in about two thirds as
  many turns. Creatures fight each other more slowly than before.
* Enemies below the first floor are retuned. On the shallowest floor where it lives, each one
  takes a planned number of turns to kill and costs you a planned share of your hit points, by
  what sort of enemy it is: quick fodder, skirmishers, shooters, tough bruisers, the two golems,
  and the orc warlord. Deep enemies cause damage far more often than before, and many hit harder.
  Orcs keep the full damage of their swords, so a group of them is a hard fight.
* The enemies of the first floor fight as before. The goblin scout aims worse, so that its
  stronger sling wears you down no faster than it did.
* Weapons and armor no longer carry a plus. Each piece has an item level from the floor it turns
  up on, and a quality that says how good this one is. Both size its numbers: to hit, damage, AC
  and DR. A deeper weapon does much more damage, and a level 10 weapon, bow or sling does 2.6
  times the damage of a level 1 one. To hit, AC and DR grow little, about a sixth by level 10.
  Quality moves a piece up to a fifth either way. Dodge, parry, deflect and crit stay the same on
  every piece of a kind.
* You do 3% more damage for each level after the first, with blows, shots and throws.
* A plain bow multiplies its arrow's damage by 1.1, and a plain sling its stone's by 1.3, so a
  shot does most of what a blow does.
* Arrows, stones, darts and rocks come crude, rough, plain, fine or superb in place of a plus,
  and their name says which. An orc archer's arrows are fine more often the deeper it lives.
* A cursed piece is from no deeper than the floor and is worse than most. A blessed one is better
  than most.
* A blessing no longer adds a hidden point to hit. A blessed weapon, bow, sling or missile gets
  lucky more often. Blessed leather armor and chain mail turn part of every blow, a blessed
  shield deflects more, a blessed padded jacket and boots dodge more, blessed gloves parry, and a
  blessed cap makes attackers get lucky less often.
* A damaged piece has 15% less of its numbers and a masterwork piece 10% more, in place of one
  point either way.
* A shield parries some blows and deflects some arrows, stones and darts, for you and for any
  creature carrying one. A rapier parries some blows. A parried blow says so, as in "The orc
  parries your blow."
* A parry with a shield can stagger the attacker, who loses a turn, as in "Your shield staggers
  the goblin scout." It works against you too. A shield's description says what a parry with it
  does, as "a parry has a 10% chance to stun".
* Dexterity makes you dodge more instead of adding to your armor. Leather armor, a padded jacket
  and boots help you dodge.
* Some blows crit and do half as much damage again, yours and every creature's. A dagger crits
  most often. A mace ignores part of the armor that soaks blows.
* The log says how each attack went. A crit hits hard, as "You hit the orc hard for 11.", and a
  lucky hit says so, as "You get lucky and hit the orc for 3.". A dodge reads "The orc dodges."
  and a shot turned by a shield reads "The arrow glances off the orc's shield.", where both read
  as misses before. The same holds for attacks on you and for fights between creatures.
* A weapon's description has a line for each of its numbers: to hit, damage as a range, as
  "damage 2.5–6.5", crit, crit multiplier, how much of DR it ignores, parry, and lucky. A named
  bonus shows on the line of the number it changes, as "crit +4.2% (keen +3.2%)", and so does a
  known blessing. It gives what the weapon does in a turn on its own, as "3.8 dps", and in your
  armor against the creature you are fighting, or against a typical creature of the floor when
  you are fighting nothing, which reads "against a typical foe here".
* A piece of armor's description shows its AC and any DR, dodge, parry and deflect, as "AC 2.4,
  dodge 5.0%".
* The name of an identified weapon or piece of armor ends with its numbers: to hit and damage per
  turn for a weapon, as "long sword (+1.1, 3.9dps)", to hit and draw for a bow or a sling, and AC,
  with any DR, for armor, as "plate armor (AC 6.2, DR 1.5)". Arrows, stones and other things you
  shoot or throw show their damage, as "fine arrows (2.5–6.0)". The short names in the equipment
  and pack rows and the lines about a shot in flight leave them out.
* The character pane shows your AC as combat counts it, your own from your level and your armor's,
  to one decimal, as "AC 9.4". Under it a row shows your dodge and parry, with DR before them and
  deflect after them when you have any. The Scores section shows your walking pace, and under it a
  row shows your to-hit and your crit chance with what you hold, and your melee damage per turn,
  as "1.57 dps".
* Looking at a creature shows its AC, and its DR, dodge, parry and deflect when they are above
  zero, as "AC 21.8, parry 12.0%". It shows your chance to cause damage to it and your damage per
  turn, and the same for it on you, as "you land 53.7% for 2.11 dps". While its equipment is
  unidentified the figures are worked out with average equipment and say "about". While your own
  weapon or armor is unidentified, the rate that reads it is left out.
* Goblin scouts are rarer on the first floor.
* The goblin warrior is now the goblin fighter, a stocky goblin in small chain mail with a mace.
  It strikes more slowly than the warrior did and takes longer to kill, and is about as dangerous.
* Each item on a square is remembered on its own. An item you looked at closely stays known
  however the pile around it changes, and an item that turns up on a pile you read is only a
  "spear" or a "potion" until you come close again. The look readout and the bot observation
  name each item as well as you made it out.
* The map shows the most interesting item on a pile rather than the one on top. Magic comes
  first, then weapons and armor, then tools, light, gold and food, and a putrid mass or a
  corpse never hides a spear.
* When one command writes more messages than the message pane shows, the game waits for you to
  read them. The line under the map says "Press space to view log", and Space pages the messages.
  Until the last one shows, a key or a click that would act does nothing, and the "newer" label
  under the messages flashes. The keys that scroll the messages, Tab, Escape, help, the options,
  the message history and leaving still work.
* The message pane draws every line your last command wrote in the bright color, however many
  turns it took. A rest, an explore or a walk shows all of its lines bright, not only the last
  turn's.
* Running goes on until you have a choice to make. A run follows a corridor round its bends, and
  stops where the corridor divides or opens into a room. Running beside a wall, you stop level with
  a gap or a door in it, open or shut, so you can go through. A run decides only from what you can
  see or remember, so in the dark it stops at a bend it cannot see round. A run has no limit on its
  length.
* Moves you do not make one key at a time keep to a frame rate of one move every 60 ms, about
  sixteen a second, whatever the speed of the machine. That covers runs, explores, travels,
  visits, walks to a clicked square and walks to do something on a far square. You can see where
  you are going and press a key to stop close to where you want.
* Pressing `>` or `<` before you have seen a staircase that way now says "You have not yet found
  a staircase down." or "You have not yet found a staircase up." Once you have seen all of a floor
  that has none, it says "There is no staircase down on this floor." The command menu gives the
  same reasons.
* With the modern controls, Throw is on the Combat page of the action menus as well as the Items
  page, after Fire and Fire at nearest enemy.
* The debug console opens and closes on `~` instead of the backquote.
* A description or a menu's item box no longer cuts off lines that do not fit. A long line wraps
  onto the next row, and a box shows up to twenty lines. When the room beside a menu is too
  narrow for the box to fit the screen's height, the box goes over the menu instead.
* Saves from earlier versions cannot be loaded. The title menu still lists each one, faint, with
  the version that wrote it, and picking it says why. The file is left untouched on disk, and the
  version that wrote it still loads it.
* Replays recorded by earlier versions cannot be played, checked or upgraded. The message names
  the version that recorded the replay, which still plays it.
* In the bot observation, the character's `hit_points` and `max_hit_points`, and an item's
  `damage_average` and `damage_per_turn`, are raw fixed-point integers in place of rounded or
  decimal numbers.

### Removed

* The bot observation no longer gives an item's `enchantment`, `damage` dice or `armor`, or the
  character's `armor_class`. An unidentified item no longer gives the numbers of an average one.

### Fixed

* `F` fires at the nearest enemy in the modern control scheme, as it does in the traditional
  one.
* With the modern controls, when you drop or use up an item from the inventory, the next opening
  highlights the row that took its place, not the first row of the page.
* With the classic controls, Escape from an item's actions goes back to that item's row in the
  inventory, not to the first row of the page.
* Menus laid out across the screen, such as save and quit, now move with the left and right
  arrows and `a` and `d`. `w`, `s` and the up and down arrows still move them. The control
  scheme chooser also takes `h` and `l`.
* The detail box beside a menu row goes away when the menu closes, however it closes. Before,
  leaving the modern pick-up list with Escape left the box for the last row on the screen until
  the pointer moved.
* A scroll of identify you have not yet named is read when nothing you carry has anything left to
  learn. It is used up and you learn what it is. Before, it was refused and stayed unknown.
* A blessed scroll of minor teleport only takes you to a square you have seen. Aimed at a square
  you have never seen, it fades with nowhere to go, as it does at a wall. Before, it took you
  there whenever the hidden ground was open. A bot may aim it at any square it has seen, not
  only at the creatures the legal actions list.
* Explore no longer goes round the same squares forever when it learns nothing. It turns
  toward somewhere else, and if it still comes back it stops with "You stop. You keep coming
  back to the same places." Explore is offered again once you move or see something new. Bots
  get the halt as `circling`. Your save keeps where explore stands in this, so a run you save
  and load carries on the same way.
* Explore no longer stops with "You stop. You have been here already." when it has a reason to
  turn back, such as after reading an item it walked over to read. Before, that stopped the walk,
  and pressing `X` again carried on.

## [0.7.0] - 2026-10-28

Modern controls add spatial movement and action menus beside the traditional scheme, with saved
display preferences, editable colors, and more reliable exploring, replays and uploads.

### Security

* Uploads replace local save and replay paths with logical names, and the consent prompt explains
  the tester identity, saved game state and event details that may be sent.

### Added

* `F` fires your ranged weapon at the nearest monster in sight, with no aiming step. With
  nothing to shoot at, it says so and no turn passes.
* When you find out what a potion, scroll or wand is, the message pane says so, as in "You learn
  that a scroll THARR is a scroll of identify." The line comes after what the item did. This
  replaces the old "It was ..." line. A blessed scroll of identify gives one line for each new kind,
  in letter order.
* The game keeps your preferences in `options.json` in its state directory and reads it at
  start. It holds motion, flicker, mouse reporting, the update check, sending runs, and a new bar
  color choice, `gradient` or `bands`. `--motion`, `--flicker`, `--update-check` and
  `--autosubmit` override the file for one run and leave it unchanged. `--tester-name` still
  sets the name in `tester.json`.
* `o` on the title screen and `O` during play open an options screen with these settings and
  your tester name. A change is kept as soon as you make it and takes no turn. Motion, flicker,
  bar color and the mouse change while you watch. The update check and sending runs take effect
  at the next start. A setting a flag overrode for this run says so, and changing it on the
  screen keeps your choice.
* Modern controls are available beside the traditional scheme. The first interactive launch
  offers the choice, and Options switches schemes live. Modern movement uses `WASD` with `Q`,
  `E`, `Z` and `X` for diagonals; `r` opens the action catalog, `f` opens available actions, and
  `g` picks up items. `.` waits. `F2` opens the catalog in either scheme. Space pages messages;
  `Shift+Space` waits only when kitty keyboard support is active.
* The game reads its colors from `theme.json` in its state directory when that file exists. The
  file holds one color per line, written as `#rrggbb`. Without the file, or for a color the file
  leaves out, the game uses its own colors.
* "Color theme" on the options screen lists every color the game draws, grouped as Map,
  Creatures, Light, Items, Text, Panels and Bars. `Enter` on a color opens a picker, and the
  screen behind changes as you choose, so you see the color in place. A preview at the top shows
  map glyphs, an item line and a message in the current colors. `r` puts one color back, and
  "Reset every color" puts them all back after asking. Each change is saved to `theme.json`. On a
  terminal without 24 bit color the picker offers the 256 colors it can draw.

### Changed

* Action menus list Rest before Wait, and Pick up first in Items. Help keeps Application,
  Panels and Movement at the top before the focused panel's section.
* The equipment and pack lists on the left show an item's blessing with the same marks as the
  inventory menu, in place of the words "bls" and "crs". An uncursed item you know about now has
  its mark there too.
* An explore or travel that starts going round in circles now stops with "You stop. You have
  been here already." The old line said there was nothing new to see, even on a floor with
  ground left to explore.

### Fixed

* Every item menu includes its equipment icon and full stack count or singular article,
  including the Equip, Remove, Drop, Throw and Apply pickers.
* The modern play-again screen uses A/D or Left/Right to select its horizontal choices.
* Pressing a staircase key twice follows its route, just like clicking the staircase twice.
  Keyboard and mouse share the same route preview, which fades or can be canceled with Escape.
* Explore is offered only when it can reach something to see or collect.
* Pausing or interrupting playback, walking, or resting cancels its pending step. Restarting keeps
  one steady pace; autoplay survives saved-pause rewinds, and camera glides do not accelerate
  when pointed at again.
* Saving twice with no turn between, as when you take the stairs and then quit, sends one
  parcel instead of two copies of the same one.
* Explore no longer stops with "You have been here already" after it picks something up on the
  way.
* Explore no longer walks back to pick up something you just dropped.
* Travel to a square you can see across ground you have not walked no longer steps back and forth
  between two squares. It takes the way you remember, or the line you can see when you remember
  no way there.
* Explore no longer steps back and forth between two squares when you have no light. Without a
  light it walks only to places where light would show you something new, and says "It is too
  dark to explore any further." when none are left.
* Explore walks over to read an item it saw from too far off when the item lies under gold, as it
  already did when the item lay on top. The headless interface lists every item of a remembered
  pile out of view, not the top one alone.
* Replay exports and event backfills reject a final state, turn or ending that differs from the log.
* Incomplete replay or required-save uploads stay out of the send queue, and a failed final-save
  update leaves the earlier parcel intact.
* Replay viewing now uses your saved theme and display preferences.
* Canceling a modern identify or repair follow-up returns to the action menu. A repair scroll stays
  unread until you choose an item.
* Modern inventory groups show the full perceived quantity and details for the highlighted item.
* Apply choices identify the doorway they use, and only spike the selected doorway.
* Closing a modern catalog utility returns to the catalog and its selection. Color Theme opens
  directly from the catalog.
* In modern forms, `f` activates the focused row without stealing text input. The theme editor
  offers a selectable reset for each color.
* End-screen choices remain visible at 40×16, with an indicator when summary lines are omitted.
* Clicking a carried item in the sidebar opens its modern contextual action menu.

## [0.6.0] - 2026-10-18

The game asks for a tester name that labels uploaded runs, and a recorded run writes a gzipped
events file beside its replay log, with the dice of every blow, the facts of every item and each
change to the character's numbers.

### Added

* The first time you start the game it asks for a tester name, and an empty answer is
  "anonymous". The name labels your uploaded runs on the developer's dashboard. The game asks
  once and keeps the answer, with a random id, in `tester.json` in its state directory.
* `--tester-name TEXT` sets the tester name, and `--tester-id UUID` sets the tester id, so one
  tester on two machines can be one row on the dashboard. Either flag skips the question.
* A recorded run writes every event it emits to a gzipped JSON Lines file beside its replay log,
  with the dice of each blow, the facts of each item and the character's numbers whenever they
  change. A sent run carries the file, and `--no-events` turns it off.
* `replay events LOG` writes the events file for a replay log that was recorded without one.

## [0.5.0] - 2026-10-16

The screen has a new layout, with the character panel down the left in sections that close and
scroll, the message log under the map without `--More--` stops, and `Tab` to move the focus
between them; carried-item lists all have class pages, and a scroll of identify can name blessings.

### Added

* `--max-columns N` and `--max-rows N` make the game draw in at most that many columns and rows,
  in the top left corner of the terminal, for testing layouts without resizing the window. The
  debug console's `max-columns N` and `max-rows N` change them during play, and `off` clears one.
* `--no-motion` turns off the animations of the panels, so each change draws at once. It is for
  slow connections and for anyone who finds the motion distracting. `replay view` takes it too,
  and the debug console's `motion on` and `motion off` change it during play.
* `Tab` moves the focus from the map to the character panel, then to the message log, and back
  to the map. `Shift+Tab` goes the other way, and `Escape` returns to the map. A left click in
  the map or the log moves the focus there; a click in the character panel acts on its row and
  leaves the focus alone. Every game key works whichever panel has the focus. The help screen
  lists these keys under "panels".
* The focused character panel or message log is drawn on a gray ground, which flashes blue as
  the focus arrives. The rule beside the focused panel turns light blue, so you can see when the
  map has the focus too.
* `Shift+Up` and `Shift+Down` scroll the panel that has the focus by a row, and `PageUp` and
  `PageDown` by a page. `Home` and `End` go to the top and the bottom. `Shift+Left` and
  `Shift+Right` scroll the map sideways. The scrolls glide, unless motion is off. A turn that
  passes puts the map back on the character, as a drag of the view does.
* `Enter` brings the map back to the character when they have scrolled off screen, and scrolls
  the message log to its newest line when the log has the focus. A shot or a walk that is waiting
  for `Enter` still goes first.
* A message log scrolled back shows a badge such as "↓ 7 newer" at the right end of its last row,
  counting the messages below. Click it to go to the newest line. A scrollbar at the right of the
  log shows whenever it holds more than it shows.
* With the character panel focused, `Up` and `Down` pick a section or a row, and `Left` and
  `Right` close and open it. `Enter` does what a click does: it opens the menu for a pack row and
  walks to a Seen row. A picked row shows its tooltip and lights its square on the map, as the
  pointer does, and the panel scrolls to keep it in view.

### Changed

* Every list of carried items has the class pages the inventory has: drop, wield or wear, take
  off, drink, read, zap, throw, and the lists a scroll asks from. Only classes in that list get a
  page, and a list of one class has none. Each list opens on the page you left it on.
* The inventory always shows every class, and opens even when you carry nothing. A class you
  carry none of shows "nothing".
* A list with class pages opens near the top of the window and stays the same size, so its title
  and class names do not move as you change pages.
* A scroll of identify offers everything you carry that has something left to learn, and each
  row says what that is: the kind, the blessing, or both. An item of known kind whose blessing you
  do not know is offered now. Putting the menu away keeps the scroll unread.
* A blessed scroll of identify names everything you carry, kind and blessing, and asks nothing. A
  cursed one picks its own target, and sometimes picks something you already knew all about.
* A replay recorded with an earlier version stops verifying at the first blessed or cursed scroll
  of identify read, or the first one read with nothing left to name.
* The character panel is on the left, the full height of the window. It scrolls under the wheel
  when what it holds does not fit, and a thumb on the rule beside it shows where you are. On a
  wide window it grows up to 36 columns, so item names stop wrapping.
* The message log sits under the map instead of across the whole window. It has six rows on a
  window more than 40 rows tall.
* The message log grows when it has the focus, to show more of what was said, up to a quarter of
  the window. When the focus leaves, it shrinks and stays where you left it.
* The message log no longer stops with `--More--` and waits for a key. When more arrives than
  fits, it shows the first of the new lines with a "↓ N newer" badge for the rest, and every key
  works as usual. `Space` pages the log down from any panel, and once you reach the newest line
  the log follows new messages again. While you are scrolled back, new messages leave it where it
  is and the badge counts them. `Enter`, `End` and a click on the badge go to the newest line.
* Your name, level, hit points and experience stay at the top of the character panel. The rest
  of the panel scrolls under them, and every list in it shows in full.
* The character panel is in sections: Scores, Equipment, Pack, Here, Seen and Look. Each starts
  with a colored header row, so no rows are spent on rules and blank lines between them.
* A click on a section's header closes the section, and another opens it. A closed header shows
  a short summary, such as how many things are in your pack or in sight.
* The game remembers which sections you closed, in the state directory beside your saves, so
  they stay closed the next time you play. Equipment and the pack start closed, and `i` opens
  the pack.
* The help screen lists the keys for the panel you are in first.

### Fixed

* The Look readout at the bottom of the character panel is no longer cut off on an 80 by 24
  window.
* Shrinking the window brings the character back onto the map instead of leaving them off its
  edge.
* `X` no longer stops with "Walking on would show you nothing new." beside a pile your full
  pack has no letter for. It walked to the pile, could not take it, and turned back to it again.
  It now leaves such a pile and goes on to what is left to see.
* A scroll of identify read when nothing you carry has anything left to learn says "There is
  nothing you do not know about what you carry." and stays in your pack, with no turn spent. It
  was used up before, to no effect.

## [0.4.3] - 2026-10-15

Wooden doors that are spiked shut can be broken down, the inventory shows one class at a time and
lists what you can do with an item, creatures step round each other to reach you and flee toward
doors, `X` checks small pockets first, and the game saves every 500 turns.

### Added

* The game saves your character every 500 turns, so a crash or a closed window loses less. These
  saves stay on your computer and are not uploaded.
* A replay upload shows a progress line on standard error for each file it sends, with the file's
  name, the bytes sent of the total, and a bar. On a terminal the line redraws in place. When
  standard error is a file or a pipe, each file gets one line.
* `replay dump` writes the messages of a recorded run, one per line with the turn it came on.
  Dumping one replay with two builds and comparing the files shows a change of wording that
  `replay verify` cannot see. It stops with a report where the run differs from the recording.
  `--output` names a file, and standard output is the default.
* A "what's new" entry on the title screen shows the release notes for the versions newer than the
  one you last ran, or for the newest release when there is nothing newer. `--whats-new` prints the
  same notes and stops. The game keeps the version you last ran in the state directory, and
  `--no-save` leaves it alone.
* Pressing an item's letter in the inventory lists what you can do with it: wield or wear, take
  off, drink, read, zap, apply, throw and drop. The list is always in that order with the same
  keys as on the map, and what does not apply to the item is dimmed. `Escape` goes back to the
  inventory.
* Clicking an item in the sidebar's pack lists what you can do with it, the same way.
* The inventory shows one class of item at a time, such as weapons, armor, potions or scrolls.
  The left and right arrows move between them, and the first one shows everything. Each item keeps
  its letter. A click on a class name shows that class.
* You can break down a wooden door that will not open because it is spiked from the other side.
  Walking into it asks "Break it down?". A yes swings your weapon at it, and each later step into
  it swings again without asking. The sidebar shows the door's hit points while you work on it.
  A broken door leaves an open doorway that nobody can shut or spike, and the spike falls on the
  far side. Creatures near the door hear it break and learn where you are. You need a weapon, and
  creatures do not break doors.

### Changed

* `c` on a shut door asks "Spike the door?" when you carry a spike, and drives one in on yes.
  `c` still closes open doors. The apply menu still offers spikes as well.
* Driving a spike takes half a turn.
* A replay recorded with an earlier version stops verifying at the first spike driven.
* A route drawn by clicking the map or the Seen list fades after four seconds with no move and no
  other click. A second click on the same square within that time still walks it.
* `X` looks into a dead end or a small pocket beside you before it walks on into open ground, so
  it does not leave the pocket to walk back to at the end of the floor. A pocket counts as small
  when everything around it has been seen.
* Automatic pickup takes a turn for each item, the same as `,`. It stops when something attacks
  you, and the rest stays on the floor.
* Automatic pickup also takes a stack that would join one you carry, or that might be the same as
  one. Unknown arrows are taken when you carry blessed ones, and blessed arrows when you carry
  unknown ones. The enchantment and whether it is masterwork or damaged must match. Nothing known
  to be cursed counts, on the floor or in your pack.
* A replay recorded with an earlier version stops verifying at its first automatic pickup.
* A creature that flees runs for a door or a corridor it can reach before you do, rather than the
  far corner of the room. A door into ground its band has not seen counts as the best way out.
  Where you are nearer the door, it still runs for the far side of the room.
* A replay recorded with an earlier version stops verifying at the first turn a creature flees.
* Leaving a saved run prints the character's name, level, hit points and floor under the seed
  line, so the scrollback says who was saved and where.
* The replay sent when a run ends now carries the final save with it, so the state the run ended
  in is on the server beside the log.

### Fixed

* Looking at a remembered square lists everything you saw lying there, where it named only the top
  item before.
* A scroll of item or treasure detection no longer makes you forget a spike you saw in a door.
* The messages of one move are the only ones drawn in the bright color. The line about what you
  stepped onto no longer stays bright through the next move, and a move that picks things up keeps
  all of its lines together.
* `X` no longer stops in a doorway or the neck of a cave with "You stop. Walking on would show you
  nothing new." while the room beside it still has ground left to see.
* `X` walks to gold or to something it would pick up when it lies under other items in a pile. A
  scroll of item detection remembers every item of a pile it finds, so `X` goes to those as well.
* A second creature now finds a way round the first to reach you instead of waiting behind it.
  When you stand in a doorway and the corridor outside runs past it, or you stand just inside a
  room, the creature in front steps along to another square beside you and lets the next one in.
  A creature that cannot reach any free square beside you waits where it is, instead of stepping
  back and forth. A slime steps to a free square beside you when another creature is in its way.
  A replay recorded with an earlier version stops verifying at the first turn a creature does this.

## [0.4.2] - 2026-10-14

The Seen list lights and walks to what you point at, the right mouse button pans the map, arrows and
darts wear out and the quiver refills from the pack, `w` swaps weapons and armor, `X` follows a
corridor to its end, and the game idles while its window is in the background.

### Added

* The words "blessed" and "cursed" in the message pane are underlined, white for blessed and red
  for cursed. A terminal that cannot color an underline draws a plain one. "Uncursed" is not
  marked.
* When the last of the quiver's ammunition is fired or thrown, the best stack of the same kind in
  the pack goes into the quiver, as in "You ready 12 +1 arrows (c).". It ranks by the known
  enchantment, then a known blessing, then whether it is damaged, then the larger stack. Ammunition
  known to be cursed is never chosen. With nothing of that kind in the pack, the quiver stays empty
  and remembers what it held.
* Arrows and darts wear out. Each one that lands has a 1 in 10 chance to become damaged, and a
  damaged one has a 1 in 20 chance to break, as in "The damaged arrow breaks.". Damaged arrows and
  darts are named as damaged, hit a little less hard, and do not stack with sound ones. A masterwork
  one has half the chance, and a blessed one half again, of being damaged or of breaking. A
  masterwork one that is damaged is damaged from then on. Stones and rocks never wear out. Arrows
  that creatures shoot wear out the same way. A damaged one of the quiver's own arrows is still
  picked up on the way, by a walk and by `X`, and goes under its own letter.
* Pointing at a creature or an item in the Seen list lights its square on the map, blinking about
  twice a second. With `--no-flicker` the square stays lit without blinking.
* Clicking a creature or an item in the Seen list draws the way to it, and a second click walks
  it, the same as clicking its square on the map.
* Holding the right mouse button on the map and dragging moves the view, so you can look at another
  part of the floor without moving. The view stays where you leave it until your next turn or
  `Escape` brings it back to the character. A right click no longer draws a route.

### Changed

* A run that records a replay pauses every 25 turns to write a checkpoint, and that pause is now
  much shorter, so a long run no longer stalls on a key press. Replays recorded by earlier builds
  still verify.
* `X`, `_` and `v` no longer stop for an item seen from too far off to read. The walk goes on, and
  stops when the character comes within eight squares and can make out what the item is.
* Once nothing is left to see on a floor, `X` walks toward an item seen from too far off to read,
  and stops when it can read it.
* Once `X` steps into a corridor, it follows that corridor to its end before it goes back for
  another exit. It no longer opens a door, looks into the corridor, and turns around.
* `w` wields a weapon or wears armor, by what you choose. `W` does the same and is no longer listed
  on the help screen.
* Choosing a weapon or armor for a slot that is already full takes the old piece off first, then
  puts the new one on, each over the turns it takes. A creature coming into view or a blow landing
  between the two stops the swap. The old piece is then off and the new one is still in the pack,
  and the last line says so, as in "You are interrupted, and have not put on the chain mail yet!".
* A cursed piece that will not come off stops a swap before it starts, and no turn passes.
* The game uses much less of the processor while its window does not have the focus. The flames
  on the map keep moving. This needs a terminal that reports focus, and most do.

### Fixed

* The game builds with Crystal 1.22, whose compiler checks the type of an HTTP form overload
  that nothing in the game calls.
* A game built with Crystal 1.22.0 no longer dies on its first keypress. That compiler's
  isolated fiber wakes without an event, and the game restates the one method at fault for that
  version only.
* The observation's `damage_per_turn` now divides by the weapon's swing cost, so a dagger does more
  in a turn than one blow and a long sword or spear does less.
* The line that says what lies on your square, such as "You see a scroll of identify here.", is
  said again each time you arrive. It no longer carries a count that reads as a quantity.
* The Ctrl+P message history underlines "blessed" and "cursed" the same way the message pane does.
* A tooltip left up beside a sidebar row while a turn passes no longer jumps to the top left corner
  of the screen. It comes down with the redraw, and the next movement of the pointer puts it back.

## [0.4.1] - 2026-10-12

Repeated messages show a count, and the pack restacking no longer stops `X`, `_` or `v`, which
now also walks to items seen on the way.

### Changed

* A message said again right after itself shows a count instead of being dropped, as in
  "You organize your pack more efficiently. (x 5)".

### Fixed

* "You organize your pack more efficiently." no longer stops `X`, `_` or `v` when gold or
  ammunition picked up on the way makes the pack restack.
* `v` now adds an item that comes into sight on the way to the list, so after picking up what it
  walked to, the next `v` goes to that item instead of saying there is nothing more to walk to.
  Running in a direction now clears the list, as `X` and `_` do.

## [0.4.0] - 2026-10-07

Exploring gathers gold and matching ammunition and stops only for items not seen before, `v` walks
to what it stopped for, the down staircase is placed far from the up staircase, and missiles are
seen in flight.

### Added

* Each release is announced in Discord with its changelog and a link to the release page.
* The quiver remembers the ammunition it held after the last arrow or stone is fired or thrown.
  Walking over that ammunition, or picking it up with `,`, puts it back in the quiver, and the
  equipment panel shows the empty quiver dimmed as "no stones" or "no arrows". Wielding another
  kind of ammunition, or taking the quiver off with `T`, forgets it.
* `v` walks to the items `X` last stopped for, the nearest first, and the next `v` walks to the
  next one, the way `_` walks to a square. It stops for what would stop `_`. Stepping aside by
  hand does not lose the list, and the next `X` or `_` replaces it. It never walks to a creature,
  and it says "There is nothing more to walk to." once the list is used up. The list is kept in
  the save.

### Changed

* The message log keeps 5000 messages instead of 200, so Ctrl+P scrolls back through most of a
  run.
* The release page and the Discord announcement show the version's entry from `NEWS.md`, written
  for players, with a link to the changelog.
* A shot, a thrown item and a bolt from a wand are seen crossing the floor before the hit, the
  damage and the message appear. The map, the hit point bars, the fight bar and the message log
  all show the result once the missile has landed, and the death screen waits for it as well. The
  animation itself is as it was, and a key pressed while a missile is in the air still takes its
  turn at once.
* The down staircase is placed far from the arrival, in a room at least half the floor's longest
  walk from the up staircase, so a floor is no longer over in a few steps. An existing seed keeps
  its layout and its up staircase. Where its down staircase moves, the creatures, sconces and loot
  may sit on different squares.
* A creature's arrow or stone is seen crossing the floor from the creature to the character before
  its hit or miss is reported. It was not drawn at all. When more than one creature shoots in a
  turn, the shots fly one after the other and each is reported once it has landed.
* `X` and `_` pick up gold they walk over without stopping, and walk over other items without
  stopping. They stop when an item the character has not seen before comes into sight, and say
  what it is: "A pink potion and a long sword come into sight." An item seen before, lying on the
  floor or carried in the pack, does not stop them, and neither does gold, so a floor already
  walked explores in one go. What the character has seen is kept in the save.
* `X` walks to gold the character can see or remembers, nearest first, before it goes on to the
  next square left to see, so a pile at the side of a room is no longer walked past. Gold that is
  gone when the character gets there, or that lies where they cannot reach, is passed over. `_`
  does not turn aside for gold.
* `X` walks to arrows or stones that match what is in the quiver, or what an empty quiver remembers,
  the way it walks to gold, nearest first, and puts them in the quiver without stopping. Other
  ammunition is left where it lies, and `_` does not turn aside for any of it.
* `X` and `_` do not stop when a torch comes into sight, and leave torches out of the items they
  name when they stop for something else.

### Fixed

* Reading a scroll of identify no longer offers another scroll of the same kind as the thing to
  name. Reading it names that kind anyway.
* An action that writes more messages at once than the log keeps, such as a blessed scroll of item
  detection on a littered floor, now holds at `--More--` through all of them instead of showing
  only the last page.
* Finding out what an item was by using it names the blessing with the kind when it is known, so
  the line reads "It was a cursed scroll of remove curse."

## [0.3.0] - 2026-10-05

The game runs on Windows, in Windows Terminal and in WezTerm, and each release carries a Windows
build.

### Added

* The game runs on Windows, in Windows Terminal and in WezTerm. Each release carries a
  `windows-x86_64` zip holding a statically linked `crystal-roguelike.exe`, which needs no DLL
  beside it, and a test build zip. The README says how to fetch and check it in PowerShell.

### Changed

* On Windows, saves go in `%LOCALAPPDATA%\roguelike` when `XDG_STATE_HOME` is not set.
  `XDG_STATE_HOME` is taken when it is any absolute path; it used to be taken only when it began
  with a slash.
* A character whose name Windows keeps for a device, such as `Con`, `Nul` or `Com1`, is saved
  with an underscore after its name, on every platform, so a save copied between platforms keeps
  its name.
* `script/build_id.cr` answers the build stamp in place of the `script/build-id` shell script, and
  the compiler runs it with the `run` macro. It answers the same things in the same cases, and
  needs no shell, which a Windows build has none of for a macro's command.

### Fixed

* `VERSION` is read on Windows too. The single quotes around the source directory reached `shards`
  as part of the path there, because the compiler runs a macro's command with no shell, and the
  build stopped. Windows gets the directory in double quotes; elsewhere nothing changes.
* `replay upgrade` writes its temporary file beside the log it replaces. It wrote it in the
  temporary directory and renamed it into place, but a rename cannot cross drives, and on
  Windows the temporary directory is often on another drive.

## [0.2.5] - 2026-10-05

The sidebar shows the whole turn and scrolls the equipment and the pack, and the help screen
scrolls by key.

### Changed

* The sidebar writes the armor class, the gold and the turn on two rows, the names above the
  numbers. The gold is labelled `Gold`, and the turn sits against the right edge so it is never cut
  short.
* The help screen scrolls on the arrow keys, the page keys, `Home` and `End`. `Space` scrolls it
  half a window down and does nothing at the bottom.
* The equipment and the pack in the sidebar scroll under the mouse wheel when the terminal is too
  short for them, instead of being left out. Opening or shutting the pack scrolls back to the top.

### Fixed

* Clicking `Pack` on a short terminal turned the arrow but showed nothing, because the pack was the
  first thing the sidebar gave up. An open pack now stays, and the sidebar scrolls to it.

### Removed

* The nightly build and its `nightly` release. Tagged releases are the only published builds.

## [0.2.4] - 2026-10-04

Uploads and the update check work on a Mac without Homebrew, `X` explores, `_` travels, and the
first floor is kinder.

### Added

* `X` explores. The character walks toward the nearest square they have not seen and sweeps a room
  before leaving it, opening shut doors on the way. The walk stops when a creature comes into view,
  when the character is hurt, when they step onto something, or when nothing on the floor is left
  to see, and each stop says why. `x` is still the examine key.
* `_` puts a cursor on the map to pick a square. `Enter` walks there and `Escape` or a second `_`
  puts the cursor away. The way there is lit as the cursor moves.
* Replay logs record an explore and a travel as `explore` and `travel` actions, one per step, and
  `replay verify` plays them back. The bot protocol takes both, and an observation names the
  chamber the character stands in and whether all of it has been seen.

### Fixed

* On macOS the game trusts the certificates Apple ships in `/etc/ssl/cert.pem`, so sending replay
  logs and checking for a newer release work on a Mac without Homebrew. `SSL_CERT_FILE` and
  `SSL_CERT_DIR` still take precedence when set.

### Changed

* A second click on a square walks there the way `_` does. The way is worked out again at each
  step, and the walk says why it stopped.
* Goblin scouts are rarer on the first floor and carry fewer stones for their slings.

## [0.2.3] - 2026-10-04

The game needs 256 colours, the help screen groups every key, routes walk straight, aiming offers
only clear shots, and this turn's messages stand out.

### Added

* The help screen on `?` and `F1` shows the run's seed and draws the eight movement keys around
  the character with an arrow for each. The keys are grouped by what they are for, the panel grows
  to fit them up to three rows from the top and bottom of the screen, and a scrollbar appears when
  there is more than fits.
* The message pane draws what happened this turn in bright bold yellow, and earlier messages in the
  ordinary colour. A command and the world's answer to it count as one turn. Saves keep which
  messages belong to which turn, and saves written before this read as all earlier.

### Changed

* The game requires a terminal with 256 colours and refuses to start without them, saying what it
  found and which variables it read. Sixteen colours folded the greys onto black and white and made
  lit walls vanish. `--dump-terminal-info` prints one line of JSON about the terminal for a bug
  report.
* Aiming a shot or a throw offers only monsters the missile can reach. `Tab` skips one behind a
  wall, a shut door or another creature, and the cursor stays on the character, with a note that
  there is no clear shot, when none can be reached. The cursor can still be moved onto one by hand.
* A route picked by clicking a square, or the way shown to a staircase, walks the straight line to
  a square in sight when nothing stands on it. Otherwise it changes direction as few times as it
  can, so it bends once at an obstacle and runs straight after, instead of zigzagging. Routes are
  as long as before.
* Pressing `f` or `t` while a target is being picked closes the picker without a shot or a throw,
  as `Escape` does. Before, a second `f` loosed the shot.

## [0.2.2] - 2026-10-03

Replay logs can be sent to the developer, and the game says when a newer release is out.

### Added

* `--autosubmit` sends each run's replay log to the developer when the game exits, with the save
  it was written with, so a bug found in play can be reproduced. The first run with it on prints
  what is sent and asks for a yes or no before anything is, and keeps the answer in the state
  directory. `--no-autosubmit` turns it off for a run. A test build has it on by default, and every
  other build has it off. Records that could not be sent wait in the state directory's `outbox` and
  go out on the next run.
* The `replay` commands read a gzipped log named `.gz`, which is how a sent record is kept.
* The game says when a newer release is out, with the release's address, once before a run and
  once after it. It asks GitHub at most once a day and gives up after three seconds without an
  answer. `--no-update-check` asks nothing.

## [0.2.1] - 2026-10-02

A bare `crystal-roguelike` starts a game again, and the release page carries the changelog entry.

### Changed

* The GitHub release page for a version shows that version's changelog entry, followed by one
  link to the commits since the previous release.

### Fixed

* `crystal-roguelike` with no arguments starts a game again. Since the `replay` subcommand arrived
  it printed the help and stopped, and 0.2.0 shipped that way.

## [0.2.0] - 2026-10-02

Five floors under one another, floors of varied size and layout, creature kinds with factions,
monsters that shoot, flee, open doors and pick up gear, and a test build that records every run.

### Added

* Every release and nightly carries a test build tarball for each platform, beside the regular one.
* `script/build-test` builds a test build for macOS that runs on a Mac without Nix or Homebrew. It
  builds GNU libiconv from source, so it needs no Homebrew libiconv.
* The potion of minor healing puts back 1d4+1 hit points, half as many when cursed and twice as
  many when blessed. It has a colour of its own until one is drunk. About a quarter of the healing
  potions on floor 1 are minor, and about three in a hundred from floor 2 down.
* `--matchup` prints who beats whom and stops. Each kind of creature fights a character of each of
  five kits, one per depth, in an empty room. The tables give the win rate, the mean turns to a
  decision and the mean hit points the character lost. `--matchup-fights N` sets the fights in a
  cell, 2000 by default, and `--seed` names the stream they roll on. A kind added to the game gets
  a row without any other change.
* `R` rests turn after turn until the character is healed. It stops when their hit points are
  full, when a creature comes into sight, when they lose hit points, when a line is written to the
  message log, and on any key. It refuses to start when the character is already at full health or
  when a creature is in sight. A creature the character cannot see does not stop it until that
  creature does something they notice. Each turn of rest is a turn of the run, so everything else
  on the floor acts between one and the next.
* A turn spent standing still and a hit point regenerated are each reported as an event. Neither
  writes a line to the message log.
* A melee attack is a verb of its own. It names the square the blow is aimed at rather than a
  direction. A replay log records a step into a creature the character can see as a `melee` line
  rather than a `move` line, and a step into a creature they cannot see stays a `move` line.
  `Game#legal` offers one attack for each creature in sight within the weapon's reach, and leaves
  out the step into that creature. The keys are the same. A movement key into a creature still
  swings at it.
* `--replay-log PATH` writes every run the process plays to a file, as JSON Lines. The file holds
  the seed, the versions it was recorded under, one line per action, the fingerprint of the run
  every so many turns, and how the run ended. Each line is flushed as it is written, so a run that
  ends in a crash leaves a file that reads. `%s` in `PATH` is the character's name as a slug, `%d`
  is a number that rises until the name is free, and `%02d` pads it. A `PATH` that names a
  directory takes `<started_at>_<seed>_<player>.jsonl` inside it.
* `--replay-every N` sets how many turns there are between two fingerprints in a replay log. The
  default is 25.
* `crystal-roguelike replay view FILE` plays a recorded run back in the game's own interface.
  Space plays it and stops it, `l` and the right arrow perform one action, `h` and the left arrow
  take one action back, `g` goes to a turn, and `Q` leaves. `1` to `5` set the speed, from two
  seconds between actions to no pause at all, and `+` and `-` step the same ladder. `x` reads a
  square while the run stands still. A banner under the map holds the turn, the action number,
  whether the run is playing and the speed. Nothing is recorded and nothing is saved. A file whose
  fingerprints disagree with this build still plays, and the first disagreement is written to the
  message log.
* `crystal-roguelike replay export FILE...` writes out what a recorded run saw and what it did,
  as JSON Lines. One line per action holds the turn, the observation, the actions that were legal
  and the action that was taken. It is for learning a policy from runs somebody else played. The
  fingerprints are checked as the run is played again, so a file that no longer plays out the way
  it was recorded stops the export rather than producing pairs from a run nobody played.
  `--no-legal` leaves the legal actions out. `--output` names a file, and a name ending `.gz` is
  compressed, which is about forty times smaller.
* `crystal-roguelike replay upgrade SOURCE TARGET` writes a recorded run out again under this
  build's fingerprints. It is for a file this build refuses, which is one recorded before the
  message log came out of the fingerprint. The actions, the seed, the character, and the times the
  run started and ended all carry over, and the checkpoints stay on the turns they were on. The new
  file records what this build does with those actions, so what the build that recorded it did is
  no longer there to compare against. A file already at the target name stops the command.
* `crystal-roguelike replay verify FILE...` plays the runs in those files again and compares them
  against what was recorded. It names the turns a difference is between, and exits 1 when any file
  differs. It refuses a file recorded by a build whose draw sequences have since moved, and
  `--force` checks it anyway.
* An arrow, a thrown item and a bolt from a wand are drawn crossing the squares between. A missile
  moves three times as fast as the character walks.
* A hit point bar in the sidebar for the creature the character last traded blows with. It is red
  at full strength and shades to yellow as the creature falls, the other way round from the
  character's own bar. It names the creature by its species when the character can see it, and by
  the size of the shape when the creature is only an outline. A swing, a shot and a blow taken all
  raise it, whether they land or miss. It goes when the creature dies and after eight turns with no
  blow either way.
* Pointing at a row of the `Here` or `Seen` sections writes out what is on it. A creature gives its
  name, a sentence about it, its hit points and what it is doing; an item gives its whole name and
  what it does; a fixture and the terrain each give a sentence.
* A creature the character makes out only as a shape against light behind it reads as its size in
  its tooltip, as it already does in the `Seen` list and the `Look` readout. The tooltip says
  nothing about its species, its hit points or what it is doing.
* Clicking a square highlights the route to it. Clicking it again walks the route, one step at a
  time. The route crosses doorways and junctions without stopping, and stops for anything the
  character has not seen.
* `>` and `<` pressed away from a staircase highlight the remembered staircase and the route to it,
  and scroll the map to it. Neither costs a turn. The highlight clears when the `--More--` prompt
  is dismissed.
* The character regenerates hit points. Regeneration stops for ten turns after taking damage. The
  interval per point then comes from constitution: eight turns at 18, twenty at 10, thirty-two at
  3.
* Potion of haste. It speeds the drinker up for a while. Blessed it lasts
  twice as long, cursed half.
* Scroll of slow monster. Uncursed, it slows the targeted creature. Blessed, it slows every
  creature in sight. Cursed, it slows the reader.
* Scroll of haste monster. Uncursed, it hastes the targeted creature. Blessed, it hastes the
  reader. Cursed, it hastes every creature in sight.
* Scroll of repair. It mends one damaged carried item. Blessed, it mends everything carried, worn
  and lying underfoot. Cursed, it damages one item that was undamaged.
* Scroll of treasure detection, scroll of item detection, scroll of darkness, scroll of blindness
  and scroll of minor teleport.
* Blindness, for the character and for a creature. A blind character sees only their own square.
* `Ctrl+P` opens a scrollable pager over every message of the run. Arrows, `jk`, the page keys,
  space, `Home`, `End` and the wheel scroll it.
* The mouse wheel scrolls the message pane back over earlier lines.
* Ammunition matching the readied quiver is picked up on the step onto its square, with no turn of
  its own.
* Gold is picked up on the step onto its square, with no turn of its own.
* The title screen lists saved characters. Picking one resumes that run.
* Playing again after a run ends offers the name of the character that just finished.
* Clicking a menu row picks it, the same as typing the row's letter.
* The name prompt suggests a randomly generated name.
* Installation instructions in the README: the Homebrew tap, a release binary, or building from
  source.
* A `nightly` release, rebuilt from the head of the default branch on each night that anything was
  committed. It holds the same three platform tarballs as a tagged release, under names that do not
  change, so a download link goes on working. The release notes give the commit it was built from
  and the commits since the last nightly.
* The dungeon is five floors deep. The down staircase on each floor leads to the up staircase of
  the floor below, which is dug the first time the character reaches it. The up staircase leads
  back to the floor above, as it was left. Creatures stay on their own floor. A save file holds
  every floor visited.
* A small chamber under floor 5 holds an ancient amulet. Picking it up wins the run.
* The sidebar shows the depth beside the character's level, and the rule under the map names the
  floor.
* `--trial` reports the deepest floor each run reached, how many runs reached each floor, and how
  many runs did not die on floor 1. Its bot walks to a down staircase it remembers.
* Each species comes in kinds. Slimes are white, blue, red and green. A blue slime has more hit
  points and chills what it touches. A red slime scalds for more damage, and a green slime eats at
  its target for the most. Goblins are scouts, warriors and shamans. A scout is quick, carries a
  dagger, has poor armor and always appears alone. A shaman fights weakly and heals a hurt goblin
  beside it for 1d4 once every few turns. Orcs are orcs and orc archers.
* Every kind of a species shares its letter and has a colour of its own. The examine pane, the
  sidebar and the message log name the kind.
* Each kind has the depths it appears at. Red slimes and goblin warriors appear from floor 2, green
  slimes, goblin shamans and orcs from floor 3, and orc archers from floor 4. The weaker kinds
  thin out deeper down: goblin scouts stop after floor 2, white slimes after floor 3, and blue
  slimes and goblin warriors after floor 4.
* `a` drives an iron spike into a shut door beside the character. The spike holds the door shut
  against anything on the far side. Opening the door from the spiked side pulls the spike out and
  puts it back in the pack. A spiked door draws as `ǂ`, and the examine pane calls it a spiked
  door.
* `--trial-doors` plays `--trial` with a bot that shuts each door behind it. It combines with
  `--trial-cautious`.
* Goblins and orcs run when they are below a quarter of their hit points. A running creature walks
  away from the character, keeps to the darker squares, and heads for the rest of its band. It
  turns back once it has more than half of its hit points. The log says "The goblin flees!" when
  the character sees it turn. A creature with nowhere left to run fights. One that opens doors
  shuts the door behind it, which takes its turn. Slimes never run.
* Armor is cut for a wearer's size: small for goblins, and medium for the character and for orcs.
  Its name says so when it is not medium, as in "small leather armor". The character cannot
  wear armor of another size and is told why. Armor lying about is medium most of the time and
  mostly small near goblins.
* Goblins and orcs hold a weapon and wear armor. A creature with a weapon in hand hits with the
  weapon's dice, its enchantment and its swing cost rather than its own attack. Worn armor adds to
  its armor class. What a creature starts with goes on it rather than into its pack.
* A goblin or orc that stands on a weapon or a piece of armor better than what it holds picks it up
  and drops the old one where it stands. That takes its turn. A weapon is better when it does more
  damage in the same time, and armor when it stops more. Slimes pick up nothing. A goblin shaman
  picks up a wand of striking.
* The examine pane and the tooltip on a creature say what it wields and wears.
* Goblin scouts carry a sling and 2d4 stones. Orc archers carry a bow and 3d6 arrows, which are
  sometimes +1 on floors 3 and deeper. A creature with something to shoot and a clear line to the
  character stays three to six squares away and shoots. It backs off when the character comes
  within two squares and it has room. Out of ammunition it closes in and fights hand to hand. A
  shot rolls to hit and for damage the way the character's shots do.
* The message log says what shot at the character and from which direction. A shooter the
  character cannot see is "something".
* A shot that hits lands at the character's feet. One that misses lands up to two squares past
  them. Either can be picked up.
* A goblin scout or an orc archer with an empty hand picks up a sling or a bow of its own kind, and
  picks up stones or arrows for it when its quiver is empty or holds the same. It shoots with what
  it readies.
* Giant ants (`a`, orange) hunt in bands of three to five from floor 2. They are fast, bite
  weakly and have few hit points. An ant beside the character walks round to stand across from a
  nestmate, so a band ends up on every side.
* Violet jellies (`J`, lavender) appear alone from floor 3. A jelly that has noticed the character
  and is above half its hit points splits into a second jelly beside it every 40 turns, up to six
  jellies on a floor.
* Flanking. An attacker with another attacker across the target from it, diagonals included, adds
  2 to hit. It works the same whoever the target is. The character is told "You are flanked!" the
  first time it happens in a run, and a flanking blow reads "The giant ant bites you from behind".
* `--matchup` has a row for three giant ants fighting together, flanking from the first swing.
* Creatures fight each other. Goblins and orcs are hostile to each other and to slimes, ants and
  jellies. Slimes, ants and jellies are hostile to everything, other bands of their own kind
  included. A band notices a hostile creature by the same rule it notices the character, wakes,
  and goes after the nearest hostile it knows of. It prefers the character at an equal distance.
  The character sees "The orc hits the goblin warrior for 4." only when they can make out both
  creatures. A creature killed by another drops what it carried and gives the character no
  experience. A monster shoots only at the character.
* The character flanks a creature when another creature hostile to it stands across from them.
* `--trial` reports how many creatures other creatures killed.
* A test build, compiled with `-Dtest_build`, records a replay log of every run it plays into
  `$XDG_STATE_HOME/roguelike/test_logs/`, or `~/.local/state/roguelike/test_logs/`. Each file is
  named for the time the run started, the seed and the character. `--replay-log` still names
  another file. `--version`, `--help` and the title screen say "test build".
* A replay log carries one run across a save and a load. Each save writes a `pause` line and names
  the log in the save file, and the run carried on with `--character` appends a `resume` line to
  the same file. `replay verify`, `view`, `export` and `upgrade` play the whole run from its seed.
  A run whose log is gone starts a new log whose header names the save. The log format is now 3,
  and format 2 files still read.
* A replay log gets a footer when the process is stopped by `SIGTERM`, `SIGINT` or `SIGHUP`.

### Changed

* The character starts with a potion of minor healing, already known, in place of the potion of
  healing. The opening log line says so.
* `--matchup` starts a fight against a kind with a sling or bow six squares apart, with four
  squares behind the creature to back into. The character walks in while it shoots. The table
  lists these kinds above the kits.
* A blow costs what the weapon says rather than one turn. A dagger takes 75 energy, a short sword
  100, a rapier 115, a long sword 120, and a mace or a spear 125. Bare hands take 80. A shot costs
  what the launcher says, 120 for a bow and 100 for a sling, and a throw costs what the thrown item
  says. A hit and a miss cost the same. An orc's swing takes 120 and a goblin's and a slime's take
  100. A recorded run that fought with a dagger, a long sword, a bow or an orc no longer verifies.
* An item's description gives its speed as a word and a number, such as `swing quick (75)` for a
  dagger and `swing slow (120)` for a long sword.
* `--trial` prints what the starting weapon hits for in a blow and in every hundred energy.
* A creature whose way to the character is taken by another creature steps to a square the same
  distance off rather than waiting, so members of a group come at the character from several sides
  instead of queuing behind each other. One that has waited on another for two turns in a row
  treats that creature's square as solid for the next twenty turns and walks round it by another
  route when there is one.
* Floor 1 holds white and blue slimes and goblin scouts only. Orcs appear from floor 3 and grow
  commoner from floor 4, where orc archers join them. Deeper floors hold more creatures.
* Better kinds wait for deeper floors, on the ground and in a monster's hands. A long sword, a
  rapier, a spear, a shield, a wand, a potion of haste and a scroll of blessing appear from the
  second floor down. Chain mail, a wand of striking and a scroll of haste monster appear from the
  third. Nothing on floors 1 and 2 is better than +1, and nothing on floors 3 and 4 is better than
  +2.
* A save written before there were several floors loads as floor 1 of its run.
* The character starts with a potion of healing, and knows what it is.
* `replay export` writes format 2. Each observation carries the depth of the floor the character
  is on, and leaves it out on a floor outside the dungeon's numbering. An observation without it
  reads back with no depth.
* Climbing up from floor 2 or deeper asks nothing. Climbing up from floor 1 still asks before the
  character leaves the dungeon.
* A creature placed on a generated floor rolls its hit points from its kind's hit dice. It
  used to start with a fixed number.
* The creatures in one room belong to one band and are one species. Waking one wakes the others.
* A goblin warrior always carries a short sword and a goblin scout a dagger. A kind's chance of
  carrying a lit torch or candle is its own.
* An orc is drawn in a brighter red, so it stands out further from the ground.
* A save written before kinds existed loads each creature as its species' original kind.
* Goblins and orcs of every kind open shut doors. Walking into one opens it and takes the
  creature's turn, and it steps through on the next. A band of them paths through doors it
  remembers as shut. Slimes do not open doors. A creature that finds a door spiked against it
  stops trying that door. The character is told when they see a door opened.
* Floors vary in size. Most are near the old 216 by 84, and they range from a quarter of that area
  to four times it. A floor is square, or wider than it is tall by half, twice or three times, or
  taller than it is wide by half or twice. The amulet chamber keeps its size.
* Floors are laid out three ways. Most are rooms cut as a tree and joined by corridors, mirrored
  across, down, both ways or neither. Some are a grid of rooms joined to most of their neighbors,
  and some are a natural cave. Part of a tree floor is sometimes a grid or a cave. A grid or a cave
  is full of loops.
* A cut of a tree is joined through its two closest rooms. Two corridors running side by side
  between the same rooms were on every floor and are now on about one floor in sixteen.
* A floor that fails the generator's checks is dug again.
* `--trial` stops a run once `--trial-turns` turns have passed, where it counted the bot's actions.
  One slow blow takes two turns, so a run could go past its limit. The bot readies a better weapon
  on the turn after it picks one up, rather than in the same turn.
* Creatures recover one hit point every ten turns. A creature that ran away comes back healed
  enough to fight again.
* Orcs and orc archers are medium-sized, the same as the character. An orc seen only as a shape
  draws as a medium shape, and the armor an orc carries fits the character.
* The amulet is called The Mighty Amulet of MacGuffin. It takes no article, and no blessing,
  condition or enchantment word, wherever it is named.
* A fingerprint is worked out about a third faster. `replay verify` on a five thousand action run
  takes 9.8 seconds where it took 11.5. The value is the same one, so a run recorded by an earlier
  build of this format still verifies.
* The game works a field of view out once per turn rather than about twice, and holds the answer
  while nothing it reads has moved. Playing a recorded run back, checking one and driving the game
  from a bot are each about twice as fast. What the game does is unchanged, and a recorded run
  verifies to the same fingerprints.
* The fingerprint of a run leaves the message log out. A save still holds the log, and a person who
  comes back to a run reads their last lines. `replay verify` no longer reports a difference for a
  line the game wrote outside an action, such as the one `G` writes when it asks which way to run.
  A replay log is now format 2. `replay verify` refuses a format 1 file and says that its
  fingerprints cover the message log, which this build leaves out. `--force` does not check one
  anyway, because every checkpoint in it differs.
* A rest runs several turns between one repaint and the next. The first turns are drawn one at a
  time, the middle of a rest goes by in batches, and the batches shrink again as the hit points
  fill up. A rest of 220 turns took 5.1 seconds and now takes 1.5. A key still stops the rest, and
  it is read between one batch and the next.
* Every British spelling is now the American spelling. The item is "leather armor". A save file
  written by an earlier build no longer loads, because a save holds the old field names and the
  old enum names.
* In a list of items the blessing is a mark beside the key instead of a word in the name. The marks
  are `✦` blessed, `✘` cursed, `✓` uncursed, and nothing while the blessing is not worked out. The
  slot an item is readied in is a mark against the right edge: `⚔` in the hand, `➶` the ranged
  weapon, `➷` the quiver, `⛊` worn. `⁕` marks a light source that is burning. The count or the
  article are in their own field. The names line up. The tooltip on a row gives each mark and the
  word for it. Its first line names the item without the blessing word.
* The highlighted row of a menu has `⟪` at its near edge and `⟫` at its far edge. The highlight
  covers the name. It no longer covers the key and the mark beside it. The same two marks are used
  on the row of the `Here` or `Seen` list under the pointer.
* A scroll nobody has read is "a scroll YLOH" rather than "a scroll labeled YLOH".
* The character starts knowing their own kit is uncursed. The short sword, the leather armor, the
  torch and the spikes are uncursed from the first turn. None of them waits on a handling roll.
* No message is written when an item is discovered to be uncursed. Only a blessing or a curse is
  written to the log. The pack still moves the item to a letter of its own, which shows it has been
  worked out.
* A name too long for the `Here` or `Seen` column is cut at the edge and marked with an ellipsis,
  the same as every other row of the sidebar.
* Time runs on ticks. Every actor gains energy each tick and every action
  costs energy, so an actor can be faster or slower than another.
* The speeds of creatures relative to the character are 80% for the slime, 95% for the orc, and
  100% for the goblin.
* Putting a suit of body armor on, or taking it off, takes three turns.
  Every other action takes one.
* A scroll of magic mapping reveals walls only. Room and corridor floors stay unknown until the
  character walks them.
* A blessed weapon adds 1 to hit. Damage is unchanged.
* Messages agree in number: "3 iron spikes are not cursed", "1 iron spike is cursed".
* Linux release binaries are stripped, which takes about a megabyte off each.
* The build records the commit it was built from. `script/build-id` answers it while the compiler
  runs, and a build with no repository to ask records `unknown` rather than failing.
* A run no longer stops for an item that was already drawn on the character's map. It still stops
  for one that was not.
* `G` and a walked route are drawn one step at a time, at about the rate of a held movement key,
  rather than all at once. Any key stops a walk in progress and does nothing else.
* An item lying more than eight squares off is named by its kind in the `Look` readout and the
  `Seen` list: "a spear" rather than "a cursed -2 spear", "a scroll" rather than "a scroll YLOH",
  "a potion" rather than "a swirly potion". Walking within eight squares of it names it in
  full from then on.

### Fixed

* `replay upgrade` keeps the checkpoint spacing a file was recorded with when an action of several
  turns ran past a checkpoint. It took the shorter gap after that checkpoint as the spacing.
* A build of the game as another shard's dependency records the game's own commit, which
  `lib/.shards.info` names. It recorded the other shard's commit.
* A route across a floor longer than 320 squares end to end is found. The search stopped at 320
  steps.
* The camera moves to the character after a teleport. It stayed where it was, often with the
  character off the screen. It now pans there over about a quarter of a second and stops with the
  character as near the middle of the window as the edges of the floor allow. A key pressed during
  the pan ends it and then does what it always does. `--no-flicker` puts the camera there at once.
* The camera starts on the character after going up or down a staircase. It showed the top left
  corner of the new floor. It now puts the character as near the middle of the window as the edges
  of the floor allow, in the first frame the new floor is drawn.
* The message pane holds at `--More--` late in a long run. Once the log reached its 200 line limit,
  a turn that wrote more lines than the pane shows scrolled them past without holding.
* Piles of ammunition, potions and the like that become identical once the character learns a
  blessing are put together. Two stacks of `+1` arrows, one with its blessing known and one
  without, stayed under two letters for the rest of the run. They now merge on the turn the second
  blessing is learned, under the letter of the stack that is wielded, worn or quivered, or else the
  earlier letter. The log reads "You organize your pack more efficiently." once for that turn.
* A replay file recorded on a seed above `Int64::MAX` reads. `Rng` rolls a `UInt64`, so about half
  of all runs are on one. `crystal-roguelike replay verify`, `replay view` and `replay upgrade`
  each reported `line 1 is not JSON` for such a file and would not open it.
* Carrying a saved character on no longer pages through their whole message history before showing
  where they are. The log comes back whole and counts as read.
* Healing a character who is above their maximum hit points no longer reduces them to their
  maximum.
* The oval a scroll of item detection reaches was twice the stated size. The span is the width of
  the oval, not its radius.
* A walk no longer stops on an item the character saw earlier in the same walk. It stops on an item
  they have not seen.
* A walk stopped on the first of two identical items and not on the second. It now stops on both.
* A walk in a run of more than two hundred messages stopped on every item it crossed, including
  items the character had already walked over. It stops only on an item they have not seen.
* A route now crosses a door the character remembers, open or shut. A walk along a route opens a
  shut door and carries on, spending a turn on it. A square behind a door the character remembers
  as shut can be picked with the mouse, and so can the door itself. A walk in one direction still
  stops in front of a shut door, and a band of monsters still treats one as a wall.

## [0.1.0] - 2026-09-19

First release. A seeded roguelike played in the terminal, built over 26 phases recorded in
`IMPLEMENTATION.md`.

### Added

* **The floor.** Rooms, corridors, doors and staircases, either generated by binary space partition
  or read from a hand-built map file. Every open square is reachable from the up staircase.
* **Movement.** `hjkl` and `yubn`, `G` to run until something stops the run, `.` to wait, `o` and
  `c` for doors, `<` and `>` for staircases.
* **Sight and light.** Symmetric shadowcasting for the field of view. Torches, candles, wall
  sconces, magically lit rooms and a floor-wide ambient level. A square is seen when it is in the
  field of view and lit. Remembered terrain is drawn dimmer than lit terrain, and a creature on an
  unlit square with light behind it is drawn as a silhouette. Flames flicker, and `--no-flicker`
  disables the animation.
* **Items.** Twenty-five kinds: weapons, ranged weapons and ammunition, thrown weapons, armor,
  potions, scrolls, wands, light sources, iron spikes and gold. Each carries an enchantment, a
  condition and a blessing. Potions, scrolls and wands are disguised until found out. Items are
  carried under a letter, dropped, picked up and scattered on the floor.
* **Blessings and curses.** Hidden per item. Carrying an item long enough reveals its blessed or
  cursed status. A scroll of identify names one kind, a scroll of blessing and a scroll of remove
  curse mark what they find. A cursed item cannot be removed from its slot, and zapping a cursed
  wand welds it into a free hand slot and returns whatever was readied there to the pack.
* **Equipment.** Eight slots: melee, ranged, quiver, head, body, hands, feet and shield. `w`, `W`
  and `T` ready, wear and remove.
* **Combat.** Melee by walking into a creature, ranged with `f`, thrown with `t`, aimed with a
  targeting cursor. One twenty sided die against ten plus armor class.
* **The character.** Five attributes, hit points, experience and levels.
* **Monsters.** Slimes, goblins and orcs, each with their own notice range, stealth, darkvision,
  persistence and clumsiness. They belong to bands, hold their own belief about the floor, path
  toward where they last saw the character, and give up after long enough.
* **Consumables.** `q` drinks, `r` reads, `z` zaps. A potion of healing, scrolls of identify and
  magic mapping, and wands of light and striking.
* **Saved characters.** One JSON file each under the state directory. A finished run moves to the
  deaths or wins directory and frees its name.
* **The screen.** A map pane, a sidebar holding the character block, what is nearby and what is
  under the pointer, and a message log that pauses at each page with `--More--`. Tooltips on the
  sidebar and on menu rows. Mouse hover and a keyboard examine cursor, with `M` to turn mouse
  reporting off.
* **Start, death and victory screens**, each naming the seed.
* **Tooling.** `--seed` reproduces a run, `--trial N` plays N games with a bot for tuning,
  `--debug-console` opens a console for commands that change the running game, and a tag builds
  binaries for linux-x86_64, linux-aarch64 and macos-aarch64.

[Unreleased]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.8.0...HEAD
[0.8.0]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.7.0...v0.8.0
[0.7.0]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.6.0...v0.7.0
[0.6.0]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.5.0...v0.6.0
[0.5.0]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.4.3...v0.5.0
[0.4.3]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.4.2...v0.4.3
[0.4.2]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.4.1...v0.4.2
[0.4.1]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.4.0...v0.4.1
[0.4.0]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.2.5...v0.3.0
[0.2.5]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.2.4...v0.2.5
[0.2.4]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.2.3...v0.2.4
[0.2.3]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.2.2...v0.2.3
[0.2.2]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.2.1...v0.2.2
[0.2.1]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.2.0...v0.2.1
[0.2.0]: https://github.com/plambert/crystal-roguelike.cr/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/plambert/crystal-roguelike.cr/releases/tag/v0.1.0
