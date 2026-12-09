# Glossary

This project uses the ordinary English word for a thing. An enemy is an "enemy". A range of target
values is a "target range". A term that a reader can only understand by looking it up here is the
wrong term, and the fix is to change the term.

This file lists the plain phrase for each concept, and the words that were used for it before and
are not used now.

## Rules

* Use the phrase in the "Say" column, in documents, reports, commit messages and comments.
* Use one phrase for one concept. Do not alternate between two words for the same thing.
* Use one meaning for one word. A word that already means something else in the game is taken.
* Do not shorten a phrase into a new noun. "Chance to cause damage" does not become "land chance".
* The words a player sees on the screen are fine, because the game teaches them. They are listed
  under "Words from the game's screens".
* A code name such as `PAR` appears only where the text points at the code. It goes in backticks,
  next to the plain phrase, and never stands in for the plain phrase.
* Names of roles, runs and options are labels. State what a label stands for where it first appears
  in a document.

## Characters and enemies

| Say | Do not say | Meaning |
| --- | --- | --- |
| character | hero, player (for the character) | The one the player controls. |
| player | | The person playing. |
| enemy | kind, monster, species, mob | Anything the character fights. "The orc is an enemy with 9–19 hit points." "Three enemies are in the room." |
| creature | | Anything alive on the map, hostile or not. Use it only when the statement includes creatures that are not enemies. |
| kind of enemy | class, family | A set of enemies with something in common. "Slimes are a kind of enemy." |
| armed enemy | armed kind | An enemy that wields a weapon. |
| group of enemies | pack, band | Enemies that the character meets together. |
| group size | | The average number of enemies in a group. |
| role | | A named set of enemies that share target ranges, such as "bruiser". A document that uses roles lists them. |
| natural attack | blow | An enemy's attack without a weapon, such as a bite. |
| typical character | par, par character | The median character of the bot's games on first arriving at a floor. It is the character that computed figures are measured against. |
| shallowest floor | first floor (of an enemy) | The shallowest floor on which an enemy appears. |
| three floors deeper | three floors down, the easing | The same enemy met three floors below its shallowest floor. |
| reference enemy | reference kind | A made-up median enemy for a floor, used by the game's own estimates. Code name `Combat::REFERENCE`. |

## Fights

| Say | Do not say | Meaning |
| --- | --- | --- |
| cause damage | land | An attack causes damage when it passes the to-hit roll and is not dodged, parried or deflected, or when a lucky hit saves it. |
| chance to cause damage | land chance, chance to land | The computed chance that one attack causes damage. |
| share of attacks that caused damage | land share | The same thing, counted in played games. |
| to-hit roll | | The first roll of an attack, accuracy against AC. Passing it is not the same as causing damage. |
| lucky hit | | A miss that the attacker's luck turns into a hit. |
| minimum share of a hit | DR floor, soak floor | The 20% of a hit that DR cannot take off. "Floor" means only a dungeon floor. |
| damage range | blow, span, dice | The least and most damage of one attack, such as 2.6–6.8. Weapons and natural attacks both have one. |
| damage per turn | dps (in prose) | Average damage divided by the time an attack takes. |
| turns to kill an enemy | turns to kill, TTK | The turns the typical character needs to kill one enemy. |
| turns to kill the character | turns to die, TTD | The turns one enemy needs to kill the typical character. |
| target range | band, kill band, die band | The range a figure should fall inside. "The target range for turns to kill an orc is 4.0–7.0." |
| hit points one encounter costs | encounter share, encounter cost | The share of the typical character's hit points that one group of enemies should take. |
| 72% as many turns | ×0.72 easing | How a figure compares between two floors. Use "×0.72" only in tables. |
| bonus for each character level | level term | Anything the character gains at each level. |
| percentage damage bonus | increased damage | A bonus stated in percent. All of them add together, and the sum multiplies the damage. |
| percentage accuracy bonus | increased accuracy | The same for accuracy. |
| melee attack, shot, throw | mode | The three ways to attack. |

## Items

| Say | Do not say | Meaning |
| --- | --- | --- |
| item type | kind (of item) | Long sword, chain mail, sling. |
| base numbers | base lines | The numbers an item gets from its item type before quality and affixes: damage range, to-hit, AC, DR and a launcher's damage multiplier. |
| item level | | The level of an item, 1 to 10. |
| item level multiplier | `PAR` (alone), par | The table that says how much bigger a number is at each item level, from ×1.00 at level 1 to ×2.60 at level 10. Code name `PAR`. |
| share of item level growth | `BASE_SHARE` (alone) | How much of the item level multiplier's growth a base number receives. At 10%, a level 10 item is ×1.16. Code name `BASE_SHARE`. |
| launcher | | A bow or a sling. |
| launcher damage multiplier | draw | What a launcher multiplies its ammunition's damage range by. Code name `draw`. |
| attack time | swing cost | The time one attack takes. 100 is one turn. The screen calls it "swing". |
| equipment | kit, gear | What a character or an enemy wields and wears. |
| affix | | A named property on a magic item, such as "keen" or "of piercing". |
| harmful affix | bane | An affix that makes the item worse. |
| blessing bonus | blessed line | The extra stat a blessing adds to an item. |
| weaker version, stronger version | tier, superseded tier | Two affixes that do the same thing at different strengths, such as "keen" and "razor". |
| minimum item level | gate, gate level | The lowest item level at which an affix can appear. |
| chance that an item is magic | `MAGIC` (alone) | By floor. Code name `MAGIC`. |
| chance of a second affix | `SECOND` (alone) | By floor. Code name `SECOND`. |
| affix weight | | How often one affix is picked relative to the others. |

## Balance work

| Say | Do not say | Meaning |
| --- | --- | --- |
| computed table | matrix | A table worked out from the combat rules, with no games played. |
| fit | solve, the solve | To choose an enemy's numbers so that it meets its target ranges. "The fit sets the orc's AC to 15.5." |
| proposed numbers | candidate | The enemy numbers a proposal puts forward. |
| temporary values | stand-ins | Numbers that are in the game only until the rebalance replaces them. |
| temporary damage bonus | stopgap | The flat damage that weapons and launchers get by item level. Code name `Item::STOPGAP`. |
| temporary damage multipliers | damage factors | The multipliers on the damage of twelve enemies. Code name `KindFacts#damage`. |
| the game as it is | "now" scenario | Column header "As is". |
| the game without the temporary values | "bare" scenario | Column header "Without temporary values". |
| the game with the plan's numbers | "plan" scenario | Column header "With plan's numbers". |
| the stage 6 fit | stage 6 solve | The fit in stage 6 of the combat revamp that set the enemies' present accuracy and AC. |
| baseline games | base11, baseline arm | The bot's games that later games are compared with. State the count, seeds and commits once. |
| the 40-game run | move4 | A named earlier run. Any run is named by its size or purpose, never by its directory. |
| games under the old combat rules | stage 4 (alone) | The bot's games from before the new to-hit rules. Column header "Old rules". |
| first arrival at a floor | arrival | The moment a character first reaches a floor. |
| game | run (one game) | One game the bot plays. A "run" is a whole batch of games. |

## Moving about

| Say | Do not say | Meaning |
| --- | --- | --- |
| frame rate | stride, run pace | The minimum time between moves that are not the result of player input, such as runs, errands and exploration. Code name `Play::FRAME_INTERVAL`. |

## Words from the game's screens

These appear in the game, so a reader who has played knows them. Use them as the game does.

| Word | Meaning |
| --- | --- |
| accuracy | The attacker's number in the to-hit roll. |
| to hit | An item's addition to accuracy. |
| AC | Armor class, the defender's number in the to-hit roll. The chance to pass the roll is accuracy / (accuracy + AC). |
| DR | Damage reduction, taken off each hit. At least 20% of a hit always gets through. |
| dodge, parry, deflect | Chances to stop an attack that passed the to-hit roll. Deflect works against shots. |
| crit | A hit that does more damage. |
| lucky | The chance of a lucky hit. |
| quality | How well made an item is, from worst to best. |
| blessed, cursed | As shown on items. |
| dps | The game's label for damage per turn. Write "damage per turn" in prose. |
| foe | The game's short word for an enemy, used on screens where space is tight. Write "enemy" everywhere else. |
| swing | The game's label for attack time. |
