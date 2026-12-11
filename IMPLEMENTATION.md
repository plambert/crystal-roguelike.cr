# Implementation plan

A phased build of a terminal roguelike on [termbuf](https://github.com/plambert/termbuf.cr),
[termbuf-input](https://github.com/plambert/termbuf-input.cr) and
[termbuf-widgets](https://github.com/plambert/termbuf-widgets.cr).

Each phase adds one or a very few features, and each ends at a point where the game runs and the
new thing can be seen working. No phase starts until the one before it is verified.

The target at the end of Phase 25 is a small, complete, winnable game. It is deliberately much
smaller than what this is meant to become — see [Long-term direction](#long-term-direction) for
where it is going, and [Architecture](#architecture) for the handful of early decisions that
exist so the road there stays open.

## How a phase is done

Every phase carries the same two lines:

* **Build** — what the phase adds.
* **Verify** — what proves it works, in the terminal and in `crystal spec`.

A phase is finished when `crystal tool format`, `ameba`, and `crystal spec` are all clean, the
binary builds, the model still round-trips through serialization, and the **Verify** line has
actually been run rather than reasoned about.

## Settled decisions

| Decision | Answer |
|---|---|
| Module namespace | `Roguelike`, not `Crystal::Roguelike` |
| Diagonals | NetHack `y u b n` |
| Run | A `G` prefix; `Shift` is reserved for other commands |
| Inventory | `i` |
| Pick up | `,` |
| Command line | `Shell::AutoComplete`, not `OptionParser` |
| Terminals supported | ghostty (primary), kitty, iTerm2. Terminal.app is not supported |
| Color floor | 256 colors required; 24-bit used wherever it helps |
| Numpad decoding | Deferred until there is a keypad to test it on |
| Git transport | ssh for GitHub, via a global `url.insteadOf` rewrite |
| Level and floor | A `Floor` is one map. A `Player#level` is how far the character has advanced |
| Armor class | Higher is better. It is what is worn plus the dexterity modifier, floored at zero |
| Control schemes | Traditional is the headless default. Interactive startup offers a first-run choice; Options switches schemes live |
| Modern movement | `WASD` plus `Q`, `E`, `Z`, `X`; `.` waits. `Shift+Space` waits only with kitty keyboard support |
| Modern actions | `r` opens the full catalog, `f` opens available or contextual actions, `g` picks up, `t` throws, `T` throws the last thrown item at the nearest enemy, and `F2` opens the catalog in either scheme |
| Modern menus | Rows are selectable and letterless. Escape restores the parent after canceling a pre-use scroll follow-up |
| Modern confirmations | Named choices use safe defaults. Escape cancels; completed actions return to the map unless a model follow-up remains |
| Modern inventory | List perceived group quantities, retain the page and item on reopen, and show only known details |
| Item menu rows | Shared naming and decoration include the perceived group count or article, blessing mark and current equipment icon in every picker |
| Help order | Application, Panels and Movement always precede the focused panel's section |
| Horizontal outcome choices | Modern play-again choices use A/D and Left/Right, with Quit selected by default |
| Catalog utilities | Escape returns to the source catalog and selection. Color Theme opens directly; time-taking actions return to the map |
| Modern forms | `f` activates a row unless its input accepts that key. Resetting one theme color is a selectable action |
| Compact end screen | Keep both named choices and safe Quit visible at 40×16; mark omitted summary lines |
| Readying a weapon | `w` picks the slot from the item, so one key fills melee, ranged and quiver |
| Field of view | Symmetric shadowcasting on exact fractions. If A sees B then B sees A |
| Seen | A square is seen when it is in the field of view and lit. A dungeon floor starts dark |
| Light in the model | `LightKind`, never a color. `Ui::Palette` holds the colors |
| Sconces | A `Fixture` on the open square beside the wall, not a terrain. The wall keeps its rock |
| A mounted flame | Throws the whole radius over the half turned away from its wall |
| A standing flame | Throws every way, one step less far, because the flame is at ankle height |
| Shading | Five steps through `Widgets::Ramp`. The remembered step sits well below the four lit ones |
| Palette brightness | A wall is drawn brighter than the floor beside it, and an item brighter than both |
| Belief | `Knowledge` per believer per floor. `Game#look` is the one way anything gets in |
| Flicker | Drawn, never played. It shifts a shade and decides nothing, so a seed still reproduces a run |
| One flame | Every square one flame lights takes its shift. Overlapping pools add. `--no-flicker` stops it |
| A creature in the dark | Seen by the light on it, or as a shape against light behind it |
| Monsters on a floor | Keyed by square, so one square holds one creature and the lookup is free |
| What a creature knows | Its own `Knowledge` and its band's, never the same one. `Band#sharing` says how the second reaches the first |
| Floor file layers | One character per square. A mark that is not terrain takes its ground from the squares beside it |
| A swing | `d20` plus the attacker's bonus against the defender's armor class. Twenty always lands, one never does |
| Combat rolls | Their own stream per swing, named by how many the run has rolled, so a save file holds a count |
| Noticing | A band notices, not a monster. Reach is the species' own, less stealth, plus the light on the character, a square per point |
| Seeing in the dark | An orc's reach ignores light. A goblin or a slime notices nothing unlit, however close it stands |
| Pursuit | One `Descent` per band per turn, flooded over the band's own `Knowledge`. Its members step to a neighbor nearer the goal |
| A creature's decision | `Pursuit.decide` reads a snapshot holding no floor and no player, and answers an `Action` |
| Seeing across a square | A creature that can see somebody writes down that the ground between can be crossed, and no more |
| Touch | A creature knows the terrain of the eight squares round it and what is fixed to them. Items only where it stands |
| Hands on | A door opened or shut and a sconce lit or put out are remembered as they were left, light or no light |
| Monster loot | Independent draws per species, each with its own chance and table, on a stream named by where the creature stands |
| A carried light | Rolled alight. A monster holding one lights itself, and it goes on burning where the monster fell |
| Swinging back | A creature swings at a sighting no more than a turn old, so one stabbed in the dark hits back |
| Aiming | `f` and `t` put the Phase 4 examine cursor on the map. `Tab` walks the monsters in sight, nearest first. A shot or throw offers only those `Game#reachable?` finds, using the same flight the shot flies |
| A missile's line | Bresenham, the line sight and light already use. It stops at the first creature, the first wall, or its reach |
| Where it lands | On the square it stopped on, hit or miss. A fired arrow is on the floor to be picked up again |
| How far it goes | A bow, a sling, a dart and a rock say. Anything else goes ten squares less one per twenty of weight |
| Sidebar | Three sections: "Here" is the square underfoot, "Seen" is what is in sight now, "Look" is the square pointed at |
| Here and Seen | What is there now, never `Knowledge`. The map draws what was last seen. These two say what is seen |
| Naming the ground | "Here" always names the terrain underfoot. Nobody reads it standing still. Everybody notices it change |
| An item's effect | An `Effect` member. `Game#work` is the whole registry. Nothing in the model holds a block |
| Finding out by use | Using an item names its kind, and every item of that kind with it. Each effect here is one a watcher would understand |
| A use rolls on its own stream | `#draught` is `#exchange` without the fight, so a potion drunk mid-fight does not shift the swings after it |
| An empty wand | Costs the turn and says nothing happened. A person cannot know a wand is spent until they try it |
| Shutting a door | A doorway with a creature or a pile in it stays open. The door swings through that square |
| Who says why | `Game` writes the refusal. `Play` never writes over it with a guess about what went wrong |
| A scattered ranged weapon | Lands with ammunition it fires within three squares, most of the time |
| The supply's stream | Named by the weapon's square, never the litter's own, so adding the rule moved nothing else on the floor |
| Reading in the dark | Refused. A scroll is words on paper. The scroll is not spent and no turn is taken finding that out |
| A shape against light | Drawn by `Species::Size`, in one color for every species. A letter names a species and a shape names none |
| Shooting at a shape | Allowed. `Tab` walks it and a bolt, an arrow or a rock flies at it. Seeing something move is enough to aim |
| Glyphs for a shape | `∙`, `▪` and `◼`. No letters, and none East Asian Ambiguous: a two-cell glyph would tear the map's grid |
| A shape wavers | With the flame lighting the square behind it, not with its own square. Its own square has no light on it |
| How far it wavers | One step up from the dimmest lit step, and never below it. A shape drawn dimmer than that reads as a memory |
| Readying an item | The message follows the slot. A sword is held, a helmet is worn, and arrows go in the quiver |
| Running | `Game#run` takes whole turns, so creatures act between steps. It never swings and never opens a door |
| Digging a floor | Binary space partition. Joining the two halves of every cut is what leaves every square reachable |
| A generated door | Where a corridor crosses the ring one square outside a room, and only with a wall on each side of it |
| Where a run starts | The room with the up staircase holds no creature |
| What stops a walk | The run ending, a wound, a creature coming into sight, a message, a door underfoot, a junction, or an opening or a door diagonally ahead in a wall beside it |
| A bend in a corridor | Turns a walk in one direction. Exactly two open squares of the eight around it, the way back and one at a right angle |
| What counts as a corridor | Two cardinal ways off a square, facing each other. A room corner has two at right angles |
| Naming a bow's slot | "Ranged weapon", never "launcher". `ItemClass::RangedWeapon` and `Player#ranged_weapon` say the same |

## Ground rules

These hold from Phase 0 and are not revisited.

* **One seed, many streams.** A run has one seed and `--seed N` reproduces it exactly, which is
  what makes every later phase testable. It does not have one sequence: `Rng#derive(domain, id)`
  picks an independent PCG32 stream from a stable hash of the name, so what a floor, a loot
  table or a monster band draws does not depend on what anything else drew first. One shared
  stream would make a run deterministic without making it stable — adding a roll anywhere shifts
  every roll after it — and it cannot work at all once planning is parallel, because the
  interleaving between threads is not the same twice. Nothing calls the global `Random`, and a
  derived generator belongs to one fiber.
* **A domain name is part of the seed contract.** Renaming one changes every seed that reaches
  it. The pinned derivation specs are there so that is a decision rather than an accident.
* **The game is headless-testable.** `TermBuf::Widgets::App` takes a `TermBuf::Drawing` and an
  event channel rather than a `Terminal`, so specs drive the whole UI over a bare
  `TermBuf::Buffer` and assert on `Buffer#to_text`. Every phase that draws something gets a
  snapshot spec this way. Nothing needs a tty to test. `Session` owns the terminal, the frame
  loop and the mouse, and `Ui::Play` owns everything shown and everything the keys do, so a spec
  presses keys at the thing that runs rather than at a copy of its wiring.
* **The model knows nothing about the screen.** Floor, player, monsters and items have no
  reference to `TermBuf`. Widgets read the model and draw it. A spec runs a hundred turns with no
  widget tree at all.
* **Turns, not frames.** The loop is `App#wait`, which blocks on the event channel. Nothing
  redraws on a clock. Animation and regeneration are driven by `App#after` timers that arrive on
  the same channel, in order with the keystrokes.
* **Build for 24-bit color and check the fallback.** Styles carry true color; termbuf reduces
  at encode time. Each phase that adds color is also run once under
  `TERMBUF_CAPS=none,+color256` to confirm it is still readable.
* **Level means one thing and floor means another.** The word means two things in a roguelike.
  A `Floor` is one map of the world, and `Player#floor` names which one the character is on. A
  `Player#level` is how far the character has advanced. The types, the fields and the prose all
  follow that split, so neither reading has to be guessed.
* **`shard.yml` names dependencies as `github:`.** Transport is ssh, set once and globally with
  `git config --global url."git@github.com:".insteadOf "https://github.com/"`, which covers
  transitive dependencies as well. Naming a git URL in `shard.yml` does not, and collides with
  the `github:` a dependency's own `shard.yml` uses for the same shard.

## Architecture

Four decisions that cost almost nothing now and are expensive to retrofit. Each exists because of
something in [Long-term direction](#long-term-direction).

### Floors persist, so the model serializes from the start

Floors are not thrown away when they are left, and eventually they live in a save file. So the
world is a `World` holding `Floor`s by id, and every type in the model round-trips through
serialization from Phase 3 onward, with a spec that says so.

The constraint that follows, and an expensive one to discover late: **nothing in the model holds
a `Proc` or a closure**. Behavior is named — an enum, a symbol, a registry key — and
looked up. A monster's attack pattern, an item's effect and a trap's trigger are all identifiers,
not blocks.

Save and load themselves are future work. Serializability is not.

### Belief is modeled apart from truth

What is on a floor and what somebody thinks is on a floor are two different things, and what a
creature does follows from the second. So there is a `Knowledge` type from the first moment
anything needs to remember a floor: terrain seen, where things were when last seen,
where somebody was last known to be, and how stale each of those is.

The player's remembered map in Phase 14 is the same type a monster band uses in Phase 19. It is
written once, for the player, and reused.

### One owner for game state, and AI that proposes rather than mutates

The model is owned by one fiber. Nothing else writes to it. An AI decides what a monster does by
reading a snapshot and answering an `Action`; the owner applies it. Through Phase 25 this is all
one fiber and one thread, and none of it is parallel.

It is written that way regardless, because moving planning into a
`Fiber::ExecutionContext::Parallel` later is then a scheduling change rather than a rewrite. The
rule to keep: **an AI function takes a snapshot and returns an action, and touches nothing.**

### Monsters belong to bands, and bands have factions

A `Monster` carries a `band` and the band carries a `faction`, from Phase 16, even though nothing
reads either until much later. A band is the unit that shares knowledge, and a faction is the
unit that decides who fights whom. Adding the fields to a serialized type later means migrating
save files; adding them now costs two lines. "Creatures that fight each other" is where the
faction is first read.

### A creature knows two things: what it saw and what it was told

Every creature has a `Knowledge` of its own, and so does its band. The two are never the same
object, so that one creature walking into a room can be told apart from the band having been told
about it. `Band#sharing` decides how the second reaches the first:

| `Sharing` | What it is |
|---|---|
| `Inherited` | The band's knowledge seeds a new member's own, and the two go their own ways after that. Most bands. |
| `Hive` | What one member sees, the band and every other member know in the same turn. |
| `Called` | Each member keeps its own and passes it to whichever members are near enough to be told. |

`Knowledge#sightings` is where each creature was last seen, by who, with the turn. A monster goes
to where it saw the character rather than to where the character is. `Knowledge#copy` is what
`Inherited` hands a new member.

The fields are in place from Phase 16. Nothing reads them until Phase 19.

## Keybindings

Settled in Phase 5 and extended as each phase adds a verb. All of it goes through `Keymap`, so
none of it is fixed and a preset can rebind the lot.

| Key | Does |
|---|---|
| `h` `j` `k` `l` | Move west, south, north, east |
| `y` `u` `b` `n` | Move northwest, northeast, southwest, southeast |
| `G` + direction | Walk that way until something stops the walk |
| `X` | Explore. Walk toward what has not been seen until something stops the walk |
| `_` | Travel. Put a cursor on the map, and `Enter` walks to the square under it |
| `.` | Wait one turn |
| `<` `>` | Up stairs, down stairs |
| `,` | Pick up what is here |
| `d` | Drop something |
| `i` | Inventory. `Left` and `Right` show one class of item at a time, here and in every list of carried items; a letter lists what can be done with that item |
| `w` `T` `q` `r` `z` `a` `t` `d` | In the menu on an inventory letter, the same actions on that item, always in that order |
| `w` `T` | Wield a weapon or wear armor, swapping out what is there; take a weapon or armor off |
| `q` `r` `z` | Quaff a potion, read a scroll, zap a wand |
| `D` | Drink one unit from the waterskin. `Ctrl+D` under modern controls |
| `f` `t` | Fire the ranged weapon or throw the darts or rocks in the quiver, throw something |
| `F` | Do what `f` does at the nearest monster in sight, with no aiming step |
| `a` | Apply. Light or put out a torch, a candle, or a wall sconce, or spike a door |
| `o` `c` | Open, close. `c` on a shut door asks to drive a spike into it |
| `x` | Examine. Put a cursor on the map and move it with the movement keys |
| `Escape` | Take back whatever is waiting for a key |
| `M` | Turn mouse reporting on and off |
| `O` | Options. The same screen `o` opens from the title menu |
| `Ctrl+E` | Grant experience. A debug key, removed when there is something to kill |
| `?` or `F1` | Help, from `Router#active_bindings` |
| `Q` | Quit, behind a `[yn]` prompt |

`Shift` plus a letter is deliberately unbound and kept for later commands.

## How the files require each other

Every file under `src/roguelike/` requires one hub, and the hub requires every file. Whichever file
the compiler is handed, the whole model arrives with it, and the order the files load in is the
order the hub lists them in.

### The two hubs

| Hub | What it requires | Who requires it |
| --- | --- | --- |
| `src/roguelike.cr` | Every model file | Every model file |
| `src/crystal-roguelike.cr` | The model hub, then `ui`, `session` and `cli` | Every file under `src/roguelike/ui/`, and `session.cr` and `cli.cr` |

`src/roguelike/ui.cr` and `src/roguelike/replay.cr` list the files of their own directory. They are
hubs of a smaller kind and they each require the model hub as well.

The model hub holds no terminal file. A program that requires only the model hub builds a binary
with none of termbuf in it.

`src/roguelike/termbuf_ext/` requires neither hub. Those six files are written here and moved to
`termbuf-widgets.cr` once their shape settles, and a require pointing back at the game would make
that move more than a move.

### What it fixes

A file used to require the files it named types from, and several named none at all. Every file
under `src/roguelike/ui/` required nothing, so each one compiled only because `ui.cr` listed it
after the files it needed. `game.cr` used `Replay::Log` and required nothing that defined it; the
game binary compiled because `src/crystal-roguelike.cr` required `roguelike/replay` further down
its own list. Fixing that one case took 13 requires across four files.

`script/check-requires` compiles each file under `src` on its own. A file that reaches for a type
without the hub having loaded it fails there rather than in whichever binary happens to notice
first. It takes a couple of minutes, so it is not part of `crystal spec`.

### What it costs

Nothing measurable. A hub means the compiler is handed every model file whatever it was asked for,
and the work of deciding what to compile is small next to compiling it.

| | Before | After |
| --- | --- | --- |
| `crystal build --no-codegen src/main.cr` | 2.6 s | 2.6 s |

## Shard extraction

Six pieces are general-purpose rather than roguelike-specific. They are built here first, in
`src/roguelike/termbuf_ext/`, with their own specs and no dependency on game types, and moved to
`termbuf-widgets.cr` once their shape has settled. Each keeps a `# Extraction candidate:` comment
naming what still has to be decided before it moves.

| Piece | Built in | What it is |
|---|---|---|
| `Cells(T)` and `CellGrid(T)` | Phase 2 | A 2D addressable grid widget with a camera |
| `Prompt` | Phase 6 | `[yn]` answered by one keystroke, in a modal overlay |
| `Entry` | Saves | A question with one line typed into it, in a modal overlay |
| `Pager` | Phase 7 | `--More--` held at a page boundary |
| `Menu` | Phase 10 | A list addressed by letter rather than filtered |
| `Ramp` | Phase 14 | A style per step between one style and a color, from given fractions |

Numpad decoding — the `SS3` keypad keys and a `DECKPAM` `Tty::Mode` for `termbuf-input.cr` — is
deferred until there is a keypad to test it on and it is known which of the three supported
terminals honor the mode.

## Part 1: The harness

Nothing here is a game. It is the ground everything else is built on, and it is the part that
makes the rest cheap to verify.

### Phase 0 — Skeleton, CLI, seeded RNG

* **Build** — Rename the module to `Roguelike`. `Shell::AutoComplete` for the command line:
  `--version`, `--seed N`, `--threads N` as a placeholder, and `--shell-completion` for free.
  A `Roguelike::Rng` over `Random::PCG32`, carrying its seed and its stream, with
  `#derive(domain, id)` for the independent stream a subsystem draws from. The spec helper that
  builds an `App` over a `TermBuf::Buffer` with an `IO::Memory`-backed event channel.
* **Verify** — `shards build` produces a binary. `--version` reports what is in `shard.yml`.
  `--help` and `--shell-completion bash` both produce sensible output. Two runs with the same
  `--seed` draw the same sequence from the RNG; two different seeds do not. A derived generator
  draws the same sequence however much its parent or its siblings have been drawn from, and the
  streams it derives are pinned so a change to the hash fails a spec. The spec helper builds an
  empty app and `Buffer#to_text` comes back blank.

### Phase 1 — Four regions on the screen

* **Build** — `Terminal.open`, a `Widgets::App`, and a root laid out as a row — a map pane that
  grows beside a fixed sidebar of about twenty-four columns — above a one-row status bar and a
  message log of four rows. Placeholder text in each. The sidebar is where Phase 4 puts the
  examine readout and later the character summary. `Q` quits. `HelpOverlay.install`. A minimum
  size: under it the game will not start, and a window shrunk under it during a run shows a
  notice asking for a larger one in place of the whole layout.
* **Verify** — Run it in ghostty. The four regions are there and in proportion; resizing reflows
  them and narrowing past the sidebar's width drops the sidebar rather than overflowing;
  shrinking past the minimum shows the notice and growing again brings the game back; starting
  in a window under the minimum says so and exits without taking the terminal over; `Q` gives
  the terminal back; `?` shows the help overlay. A snapshot spec renders the layout at 80x24, at
  200x50, with no sidebar and with the notice, and compares `Buffer#to_text` against fixtures.

### Phase 2 — `Cells(T)` and `CellGrid(T)`

The one piece of shard-shaped work that has to come before anything can be drawn.

* **Build** — `Cells(T)`, a source answering `#size` and `#cell(x, y)`, modeled on the existing
  `Rows(T)`. `CellGrid(T) < Widget`, including `Scrolls`: an `#on_draw(view, x, y, cell)`
  callback per visible cell, `#center_on(x, y)`, `#reveal(x, y, margin)` for a dead-zone camera,
  `#cell_at(view_x, view_y)` for turning a mouse report back into grid coordinates, and camera
  clamping at the edges.
* **Verify** — Specs on the viewport arithmetic: a grid smaller than the pane is not scrolled; a
  grid larger than it clamps at both edges; `center_on` at a corner clamps rather than showing
  blank; `cell_at` round-trips against `center_on` for a hundred random points; `reveal` with a
  margin moves only when the point is inside the margin. Visually: a 200x200 checkerboard scrolls
  under the arrow keys inside a 40x15 pane and a `Scrollbar` attached to it tracks.

## Part 2: A world to walk in

### Phase 3 — Terrain and a hand-built floor

* **Build** — A `Terrain` enum: `Granite`, `Sandstone`, `Shale` (three rock walls, identical in
  behavior for now, distinct in color), `StoneFloor`, `DirtFloor`, `ClosedDoor`, `OpenDoor`,
  `StairsUp`, `StairsDown`. Each carries the character a floor file writes it as, a label, a
  description, whether it blocks movement and whether it blocks sight — but not a glyph or a
  style, which are the screen's and live in `Ui::Palette`, per the rule that the model knows
  nothing about the screen. A `World` holding `Floor`s by id; a `Floor` holding a grid of `Tile`,
  loaded from a plain-text map file under `data/floors/` so the fixture is readable and diffable
  and read into the binary at build time so the game runs from anywhere. The floor drawn through
  `CellGrid`, by way of a `Ui::LevelCells` adapter that keeps `Floor` free of the widget layer.
  Serialization for everything so far, with the terrain stored as the same text a floor file
  holds.
* **Verify** — The test floor loads and renders, walls in three colors, doors and stairs
  visible. A spec loads the fixture and snapshots the rendered pane. A spec asserts every glyph
  in the file maps to a terrain and that an unknown glyph raises rather than silently becoming
  floor. A spec round-trips the `World` through serialization and gets an identical one back.

### Phase 4 — Mouse hover and the examine pane

* **Build** — `terminal.enable TermBuf::Tty::MOUSE_SGR_ANY`, so motion with no button held is
  reported. Hovering a map cell puts what is there into the sidebar — the terrain's name and
  description, and, once Phase 10 exists, everything lying on that square. It is a permanent
  readout, not a tooltip: it holds the last thing hovered rather than blanking on the way past.

  What it holds is written again on every refresh, through `Examiner#restate`. It used to be
  written only when the pointer or the cursor landed on a square, so everything on that square
  could change without the readout hearing: a creature killed, an item picked up, a door opened.
  The pointer is over a cell of the screen rather than over a square of the floor, so a refresh
  also points it at whatever the camera has slid under the pointer since. The keyboard cursor is
  exempt from that second part: it is held to a square, and `Examiner#move` brings that square into
  view rather than letting the camera carry it off.

  `x` does the same thing from the keyboard with a cursor moved by the movement keys, and `M`
  turns mouse reporting off and on, since a terminal reporting the mouse no longer lets the
  person select text with it. While the pointer is over the map the terminal's own cursor sits
  on the square under it and the pointer becomes a crosshair through `OSC 22`; the cursor is
  hidden again and the pointer asked back to `text` when it leaves, when the mouse is turned
  off, and when the run ends. There is no reset to ask for: kitty takes an empty `OSC 22`
  payload as one and ghostty parses the payload as a shape name and ignores what it does not
  know, so only a named shape works, and `default`, `text` and `pointer` are the three every
  terminal with `OSC 22` supports. The pointer cannot be hidden either — every shape is a CSS
  cursor name and none of them means "no pointer", and auto-hiding is a setting in each terminal
  rather than something an application can ask for.
* **Verify** — Hover across a room; the sidebar tracks the terrain under the pointer. Hover over
  the edge of the pane and nothing is reported. Hover a wide glyph and the lead cell is named,
  not half of one. A spec feeds synthetic `Events::Mouse` at known coordinates and asserts the
  sidebar contents; a second spec does the same through `x` and the movement keys.

### Phase 5 — The player moves

* **Build** — A `Player` with a position. The eight movement bindings. Walls and closed doors
  block. The camera follows with a dead zone via `CellGrid#reveal`, sized in "Where the camera lets
  the character get to" below. A turn counter that advances on a move and not on a blocked one.
* **Verify** — Walk around the test floor in all eight directions. Walking into a wall does not
  move and does not burn a turn. The camera holds still until the player nears an edge, then
  follows. A spec feeds a scripted key sequence into the app and asserts the final position and
  turn count.

### Phase 6 — Doors, stairs, and winning

* **Build** — Walking into a closed door opens it and costs the turn. `o` and `c` do it
  deliberately, asking for a direction only when more than one door is adjacent. `>` on the down
  stairs ends the game as a win. `<` on the up stairs leaves. A one-line `[yn]` prompt, the
  first extraction candidate, behind `Q` and behind `<`. The prompt is an `Overlay`: a small box
  in the middle of the screen, with everything behind it dimmed and still readable. It is modal,
  so a key nothing in it claims stops there, and a click behind it reaches nothing.
* **Verify** — A scripted sequence opens a door, crosses the floor, descends, and the win screen
  appears. `Q` prompts, `n` returns to the game, `y` exits. A spec asserts that `>` anywhere but
  on the stairs says so and does not win.

### Phase 7 — The message log

* **Build** — A `MessageLog` holding a queue of messages, wrapped to the pane width with
  `Layout::TextMeasure.wrap` and shown through a `VirtualList` over `Rows(String)`. The
  `--More--` pager — the second extraction candidate — holding at a page boundary until a key is
  pressed, so a burst of messages in one turn is all read. Messages for everything so far:
  bumping a wall, opening a door, arriving at the stairs.
* **Verify** — Messages appear oldest-first and the pane scrolls. A message longer than the pane
  wraps rather than being cut. A turn producing six messages in a four-row pane holds at
  `--More--` and continues on a key. A spec drives twenty messages through a three-row log and
  asserts the sequence of pages.

## Part 3: The character

### Phase 8 — Attributes, hit points, level, experience

* **Build** — `Attributes`: strength, dexterity, constitution, intelligence, stealth. Hit points
  and maximum hit points, derived from constitution and level. Character level, experience
  points, and the threshold for the next level. The status bar showing all of it. A debug binding
  that grants experience, so leveling can be watched before combat exists.
* **Verify** — The status bar reads correctly and reflows when the window narrows. A spec over
  the leveling table: experience at each threshold raises the level exactly once, maximum hit
  points rise, current hit points rise by the same amount.

### Phase 9 — Items and variants

The model only. Nothing is on the floor yet and nothing can be carried.

* **Build** — An `ItemKind` catalog: healing potion; arrows, stones, rocks, darts; short sword,
  long sword, rapier, dagger, mace, spear; sling, bow; leather armor, chain mail, shield, cap,
  boots, gloves; scrolls; wands. An `Item` carrying a kind plus its variants: an appearance
  (color or material, assigned per seed, so "a swirly potion" means the same thing all game and
  a different thing next game), an enchantment `+N` or `-N` for weapons, armor and ammunition,
  a condition of damaged, plain, or masterwork, and a blessing of blessed, uncursed or cursed.
  The blessing is hidden per item rather than per kind, because two identical swords may be
  blessed and cursed, and a cursed item leans toward a penalty. Naming that composes all of it:
  "a damaged short sword", "a blessed masterwork +1 chain mail", "a swirly potion" before it is
  identified and "a potion of healing" after.
* **Verify** — Specs on naming across the combinations, including the article. Specs that the
  appearance mapping is stable within a seed and differs between seeds. A spec that generating
  ten thousand items under a seed produces the same multiset every time.

### Phase 10 — Floor items, pick up, drop, gold

* **Build** — Items lying on the floor, drawn on the map under the player, and named in the
  examine pane from Phase 4. `,` to pick up, `d` to drop. An inventory with letter slots. The
  inventory screen, addressed by letter — the third extraction candidate, an accelerator list
  rather than a filtered one. Gold as the simplest floor item, counted rather than carried, shown
  in the status bar.
* **Verify** — Walk onto an item, pick it up, see it in the inventory under a letter, drop it,
  see it on the floor again. Two items in one square offer a choice, and the examine pane lists
  both. Gold adds to the total and leaves no inventory slot. A spec asserts letters are assigned
  stably — dropping `b` and picking up something else does not renumber `c`.

### Phase 11 — Equipment slots and derived stats

* **Build** — Slots: melee weapon, ranged weapon, and quiver; shield, body, feet, hands, head.
  `w` to wield, `W` to wear, `T` to take off. Derived stats: armor class from what is worn plus
  dexterity, damage from the wielded weapon plus strength, each adjusted by enchantment and
  condition. The status bar showing armor class and the wielded weapon.
* **Verify** — Wield and wear across every slot; armor class and damage change as expected.
  Wearing a second body armor is refused with a message. Specs over the derived-stat table for a
  matrix of equipment, enchantment and condition.
* **Done.** `Slot` names all eight. `Equipment` holds an inventory letter per slot rather than an
  item, so a readied sword is still listed in the inventory and a save file holds one copy of it.
  `w` picks the slot from the item, which fills melee, ranged and quiver from one key, so the
  quiver needs no key of its own before Phase 21. Armor class is higher-is-better. Dropping a
  readied item is refused until it comes off, and a cursed one announces itself as it goes on.
  The inventory list marks each readied item the way NetHack does.

## Part 4: Sight and light

The largest part, split so that each step is visible on its own.

### Phase 12 — Field of view

* **Build** — Symmetric shadowcasting from the player over the terrain's sight-blocking flag.
  Everything within the field of view is drawn; everything outside it is blank. No light yet —
  the whole floor is treated as lit.
* **Verify** — Standing in a room, the room is visible and the corridor behind the door is not.
  Standing in a corridor, sight runs its length and stops at the corner. Specs against fixture
  maps with the expected visible set written out as a second text file, so a change to the
  algorithm shows as a diff of two maps.
* **Done.** `FieldOfView` is Albert Ford's symmetric shadowcasting over four quadrants. Every
  comparison is on whole numbers: a slope is a `Fraction` of two integers, so a square on the
  edge of a wedge falls the same side of it every time. A spec asserts the symmetry itself over
  every pair of open squares on a map with walls in it. Four fixtures under `spec/fixtures/sight/`
  hold the visible set as a map. A field of view is derived rather than stored, and `Game#sight`
  works it out again each time it is asked, because it depends on where the character stands and
  on which doors are open. The examine pane says "out of sight" for a square the character cannot
  see, so the whole map cannot be read with the pointer.

### Phase 13 — Light sources

* **Build** — A `LightSource` with a position, a radius and a color. Static sources: a wall
  sconce that is unlit until `a` lights it, and a room flagged as magically lit. Carried sources:
  a torch or a candle the player holds, and one set down on the floor. A lighting pass that
  accumulates light per tile, and a visibility rule combining it with the field of view — a tile
  is seen when it is in the field of view and lit, so a distant lit room is visible across a dark
  one and an unlit corridor is not.
* **Verify** — With no light, nothing but the player's own square is visible. Lighting a sconce
  reveals the room. Dropping a lit torch and walking away leaves the pool of light behind and
  visible. Standing in a dark corridor looking into a lit room shows the room and the doorway.
  Specs on the accumulation against fixture maps.
* **Done.** `Lighting` accumulates a level per square; `Vision` is the field of view cut down to
  what is lit, and every pane takes one of those instead of a bare `FieldOfView`. A source lights
  what it can see, so light does not go round a corner. Light comes from three places: a lit
  `Fixture` on the floor, an `Item` that `#burns?` and is lit, carried or lying down, and the
  floor's own `#glow` and `#ambient`. A glowing square spills onto every neighbor, walls and
  doors included, so a lit room has an edge to it and a door in a wall can be found. `a` lights or
  puts out whichever of those is to hand. The proving ground is dark, with four sconces in the
  first room, two in the second, and a magically lit room around the down staircase; the character
  starts holding a lit torch.

A sconce began as two `Terrain` members replacing a wall square. That made a sconce on granite and
a sconce on sandstone the same terrain, and the rock a wall is cut from has to keep mattering:
digging, sound and floor generation all read it. It also made the light shape an accident of
casting from inside a wall rather than a rule.

`Fixture` replaced it. A fixture stands on the open square beside the wall it is bolted to, which
is where the flame is, so the wall keeps its rock and the cast is an ordinary one. `#attached`
names the wall, and a fixture with none stands on its own foot. A floor file writes `|` and `!` on
the open square; `Floor.parse` infers the attachment from the one wall touching it, and takes the
terrain under it from the squares beside it, so a sconce in a dirt room stands on dirt.

### Phase 14 — Knowledge and remembered terrain

The phase that introduces the type monster bands will use in Phase 19.

* **Build** — `Knowledge`: what somebody believes about a floor — which tiles they have seen and
  what was on them, where things were when last seen, where each creature was last seen, and how
  many turns ago each of those was.
  The player gets one. Terrain once seen is remembered and drawn dim; items and monsters are
  remembered as they were, and are not updated while out of sight. The quantized style ramp — the
  fourth extraction candidate — giving a fixed number of steps between lit, dim and unseen, so
  the style table stays bounded no matter how many frames run.
* **Verify** — Walk through a room and out; its shape stays on the map, dimmed, and the item that
  was in it is still drawn where it was even after it is moved. A spec asserts the style table
  stops growing after the first few frames of a long walk. A spec round-trips `Knowledge` through
  serialization.
* **Done.** `Knowledge` holds a `Memory` per square: the terrain, the fixture and the top item as
  they were, and the turn it was seen on. `Memory#under` holds the rest of the pile, bottom first,
  and `Memory#pile` gives the whole of it. Each is a copy, so a torch that burns down or a door
  that shuts after the character looks away does not change what they remember. `Player#memory`
  keeps one per floor, because floors persist. `Game#look` is the one way anything gets in, and
  whatever is about to draw the floor calls it, so what is remembered and what is drawn are never
  out of step. `Game#sight` answers the same thing without recording it, for a spec reading the
  field of view. The map pane draws three states: what is there now, shaded by light; what was
  there when last seen, at the bottom of the ramp; and a blank for a square nobody has seen. The
  examine pane says what a remembered square held and marks it `remembered`.

### Phase 15 — Silhouettes and flicker

* **Build** — A monster standing in an unlit tile is drawn when the player has a line to it and
  there is light behind it, so movement between the player and a distant source is seen. Flicker:
  torch and candle sources vary their radius and color by a small amount on a timer through
  `App#after`, in 24-bit color, which is the one thing in the game driven by a clock rather than
  a turn.
* **Verify** — A goblin crossing a lit doorway is visible from a dark corridor; the same goblin in
  a dark corner with nothing behind it is not. The flicker is visible in ghostty, readable under
  `TERMBUF_CAPS=none,+color256`, and does not make the game redraw when nothing else changed. A
  spec asserts the silhouette rule on a fixture and that flicker is deterministic under a seed.
* **Done.** `Line` walks a straight line, and `Line.beyond` carries on past a square, which is
  what looks for light behind a creature. `Vision#backlit?` is the rule and `#shows?` is the two
  rules together; `Game#can_see_creature?` is what Phase 16 will ask. There is nothing to draw
  yet, because there are no monsters.
  `Ui::Flicker` shifts which step of the ramp a flame-lit square draws at, and nothing else. A
  square comes into sight or goes out of it by the turn, never by the clock, so a run started from
  a seed plays out the same whatever the clock did while it was running. One shift is worked out
  per flame per tick, from the seed, the tick and where the flame stands, and every square that
  flame lights takes it, so a pool wavers as one flame rather than as a field of squares deciding
  for themselves. Two flames are not one flame and do not move together; where their pools overlap
  the squares they share take both shifts, so two guttering at once drop that ground twice as far
  and one guttering against the other flaring leaves it where it was. A lit square never falls to
  the shade a remembered one draws at, however many flames gutter at once. `Lighting`
  records which sort of light is on each square, which is what says whether a square wavers and
  what it is tinted with: firelight warm, a magically lit room cold. `Session` advances the tick
  through `App#after`, and `--no-flicker` holds the flames still. Two seconds idle sends five or
  six frames of about ninety cells each with a torch lit, and nothing at all with it out.

## Part 5: Things that fight back

### Phase 16 — Monsters on the map

* **Build** — A `Monster` with a species, hit points, attributes, a position, a `band` and a
  `faction`. Three species: slime, goblin, orc, each with a glyph, color and base statistics.
  Placed on the floor from the map file, each in a band of one. They block movement and are
  drawn, and the examine pane names them. No behavior at all.
* **Verify** — All three appear, in the right colors, and hovering one describes it. Walking into
  one is refused with a message. A spec snapshots a floor with one of each and round-trips it
  through serialization.
* **Done.** `Species` is the table, `Ui::Palette` holds the glyph and color, and a floor file
  writes `j`, `g` and `o`. `Floor#monsters` is keyed by square, so finding what stands on one
  costs nothing and a square holds one creature; a monster carries its own position as well, and
  `Floor#walk` is the only method that moves a monster, so it writes both. Each is in a `Band` of
  one, and the band carries the `Faction`, because adding either to a serialized type later means
  migrating save files. A creature on a lit square draws in its own color; one on an unlit square
  with light behind it draws as a shape at the dimmest lit step, which is Phase 15's silhouette
  rule applied to the first creatures there are. Nothing is remembered: a monster is drawn where
  it is or not at all, until Phase 19 gives `Memory` a creature.

### Phase 17 — Melee combat, death, experience

* **Build** — Walking into a monster attacks it. To-hit from dexterity, weapon and enchantment
  against armor class; damage from the weapon, strength, enchantment and condition. Hit points
  fall, messages say what happened, a monster at zero dies and is removed. The player at zero
  dies and the game ends. Experience awarded per species, driving the leveling from Phase 8.
* **Verify** — Kill a slime with a short sword; the messages read correctly, experience is
  awarded, the level rises at the threshold. Die to an orc and get the death screen. Specs run a
  fixed seed through a hundred exchanges and assert the exact sequence, so a change to the combat
  maths shows as a diff.
* **Done.** `Combat.swing` is the whole of the maths: one twenty sided die plus what the attacker
  adds, against `Combat::TARGET` plus the defender's armor class, with twenty always landing and
  one never landing so that neither side is ever unhittable or unmissable. It answers a `Blow`,
  which records the face, the bonus, what it was against and the damage, and changes nobody.
  `Game` reads one and takes the hit points off. Every swing draws from its own stream, named by
  `Game#blows`, so a miss and a hit rolling a different count of values shifts nothing after them
  and a save file holds a count rather than a generator's position. `Species` gained an `armor`
  field, so a goblin is harder to hit than a slime. A creature standing beside the character
  swings back on every turn the character takes, which is the whole of monster behavior until
  Phase 18 decides whether one has noticed. `Ctrl+E` is gone: there is something to kill now.

### Phase 18 — Detection, stealth and darkvision

* **Build** — Each species has a base detection radius. It is reduced by the player's stealth and
  raised by how brightly the player's own square is lit. Orcs see in the dark, so their radius
  ignores light; goblins and slimes do not, and cannot notice an unlit player beyond their own
  light. A monster is asleep, alert, or hunting, and says so when it notices. Detection state
  lives on the band rather than the monster, so that waking one wakes the band later without a
  change of shape.
* **Verify** — Sneak past a goblin in a dark corridor with a high stealth and no torch; carry a
  lit torch past the same goblin and it wakes. The orc wakes either way. Specs over the detection
  function across the matrix of stealth, light and species.
* **Done.** `Notice` is the whole rule and holds no state: a reach of the species' own `notice`
  less the stealth modifier plus the light on the character's own square, and a straight line
  comparison against it. Two species traits decide how the last two are read. `Species#darkvision?`
  makes an orc's reach ignore light in both directions, so it reads the same in a lit room and a
  dark corridor. Without it a creature sees by the light on what it looks at, so a character
  standing on an unlit square is not noticed at all, however close. Putting a torch out is then
  worth doing, and the awake check in `Game#creatures_act` has cases where it fires. Being hit
  wakes a band whatever the light, which is `Game#wake` rather than a rule in `Notice`.

  Line of sight costs nothing extra. The field of view is symmetric, so the cast the character
  already makes each turn answers which creatures have a line back, and one cast serves the whole
  floor. `Awareness` lives on the `Band`, not the monster: `Asleep` takes no turn at all, `Hunting`
  can see the character, and `Alert` has lost them and knows where they were. A band that notices
  writes a `Sighting` into its own `Knowledge`, which is the phase 16 field finally having a
  writer. Nothing reads it until Phase 19. The examine pane says which of the three a creature is
  in.

### Phase 19 — Pathfinding and pursuit

* **Build** — A band's `Knowledge` of the floor, seeded with the tiles its monsters have seen. A
  Dijkstra map computed over what the band knows rather than over the truth, which every hunting
  monster descends. Attack when adjacent. Lose the player after a number of turns without seeing
  them and go to the last known square. Slimes do not path — they step toward the player and stop
  at walls. Every AI decision is a function from a snapshot to an `Action`, per the architecture
  rule.
* **Verify** — A goblin on the far side of a wall walks around it rather than into it. Breaking
  line of sight and moving makes it go to where the player was, then give up. A goblin that has
  never seen a shortcut does not use it. Specs on the Dijkstra map over fixture floors, and a
  spec that a hundred turns of pursuit terminates and costs no more than a bounded amount of
  work.
* **Done.** `Descent` is a Dijkstra map: the goal holds zero, every square beside it one, and a
  creature walks a shortest path by stepping to whichever neighbor holds a smaller number. The
  search runs once for a band rather than once for each of its members, and it floods over the
  band's `Knowledge` rather than over the `Floor`, so a shortcut nobody has looked down is not in
  it. `Knowledge#walkable?` is the whole of that: a square never seen answers false. The flood
  stops at `Descent::LIMIT`, which is what bounds the work however much floor a band has walked.

  `Pursuit.decide` is the AI and it keeps the architecture rule exactly: it reads a
  `Pursuit::Snapshot` holding no `Floor` and no `Player` — the band's belief, where the band last
  saw the character, whether it can see them now, the descent, and which neighboring squares are
  taken — and answers an `Action`, which `Game#perform` applies and checks against what is
  actually there. A creature that decides to walk into a wall walks nowhere.

  Every awake creature looks about each turn and writes what it saw into its band's `Knowledge`,
  which is what fills the descent in. A species with darkvision learns the shape of everything it
  has a line to; one without it learns only what is lit. An asleep band looks at nothing, so a
  floor of sleeping monsters costs one cast, the character's own. `Species#paths?` is false for a
  slime, which walks straight at the character and stops against whatever is in the way.

  `Awareness::Alert` now means something: a band walks to the square it last saw the character on
  and gives up `Game::PATIENCE` turns after the sighting, forgetting where they were but keeping
  what it learned of the floor. Being hit writes a sighting as well as waking a band, because a
  band woken with nowhere to go would give up the turn after.

  A creature that can see the character writes down the ground between them. A line of sight that
  reached them ran through every square on the way, so it knows that ground well enough to walk
  it, and it goes on knowing it after the light has gone. That is what lets a goblin in a dark
  corridor walk at somebody standing in a pool of light: it never sees the squares between, but
  it can see across them.

  `Knowledge` holds that apart from what has been seen. `#opening` records that a square can be
  crossed and nothing else — no `Memory`, so `#seen?` still answers false and `#walkable?`
  answers true. Writing a memory there would claim the square is a stone floor, or an open door,
  or a staircase, none of which the creature has looked at. What is remembered wins over what was
  inferred, so a square later seen to be a wall is a wall.

  A creature also knows the ground it could reach out and touch, seen or not, so it can take the
  first step out of a dark square. `#touch` records the shape of that square and what is fixed to
  it, and nothing lying on it. What a creature stands on it knows whole, items and all; what is
  beside it it knows the shape of and no more. Reaching out in the dark says there is a wall
  there, and a bracket bolted to it, not that there is a sword on the floor.

  `#touch` is what a door opened or shut by hand records too, and a sconce lit or put out.
  Somebody who has just shut a door knows it is shut whether or not they can see it.

  One gap, left for later: a creature cannot open a door. A shut door is impassable in a band's
  knowledge, so pursuit stops at one.

### Phase 20 — Monster inventory and drops

* **Build** — Loot tables per species, drawn from the seeded RNG. A slime carries coins and the
  occasional simple treasure. A goblin or an orc usually carries a damaged weapon, sometimes a
  plain one and rarely a good one, sometimes damaged armor and rarely good armor, and sometimes
  a lit torch or candle — which is where Phase 13's carried light sources come from. Everything
  carried drops where the monster died.
* **Verify** — Kill a goblin, pick up what it dropped; kill a goblin carrying a torch and the
  torch is on the floor, still lit. Specs that ten thousand seeded rolls of each table produce
  the stated distribution within tolerance, and that a table never produces an item the species
  should not have.
* **Done.** A species makes several independent draws rather than one. `Loot::Draw` is a table of
  kinds by weight, a chance out of a hundred, and a count; a goblin draws for a weapon, for
  armor, for a light and for coins, and each rolls whether or not the others did. One table of
  everything a goblin might have would make those exclusive, and a goblin with a sword and no
  boots is the ordinary case. A slime has no weapon draw at all rather than one it almost never
  makes.

  Each creature rolls on a stream named by where it stands, which is its stable identity on a
  floor written by hand. Adding an entry to a table shifts what that one creature carries and
  nothing else, and the order the creatures are walked in says nothing.

  `Loot::CONDITIONS` leans toward damaged where `Items::CONDITIONS` leans toward plain, so what is
  taken off a body is more battered than what is lying about the floor. Anything that burns comes
  out alight: a monster carrying a torch is carrying it for the light, `Game#lights` reads it, and
  Phase 13's carried source finally has a carrier. Killing the monster leaves it burning where the
  monster fell.

  Verifying this turned up a hole worth naming. A creature stabbed in the dark stood there and
  took it, because it only swung at a character it could see and it could see nothing. A creature
  now swings at a sighting no more than `Pursuit::FRESH` turns old, and being hit writes one, so
  it fights back at the square the blow came from.

## Part 6: A whole game

### Phase 21 — Ranged and thrown attacks

* **Build** — `f` fires the wielded ranged weapon using ammunition from the quiver — arrows for a
  bow, stones for a sling. `t` throws what is chosen — a rock, a dart, anything. A targeting
  cursor sharing the Phase 4 examine cursor, cycling through visible monsters with `Tab`, drawing
  the Bresenham line to the target and showing whether it is clear. Ammunition that misses lands
  on the floor.
* **Verify** — Shoot a goblin across a lit room; the line draws, the ammunition depletes, the
  arrow that misses is on the floor and can be picked up. Firing a bow with no arrows says so and
  costs no turn. Specs on the line and on what a wall does to it.
* **Done.** `Flight` is the geometry, and it holds nothing else: given a floor, two squares and a
  reach, it answers which squares a missile crosses, where it stops and why. `Landing` names the
  four reasons — it arrived, it met a creature, it met something solid, it ran out of reach. The
  line is `Line.walk`, which is the line sight runs along and the line light comes from, so a shot
  at something visible runs the squares the sight of it ran.

  `Game#fire` and `Game#throw` both end in one private method. It builds the flight, swings at
  whatever is standing where the missile stopped, and drops the missile on that square. A hit and
  a miss leave it in the same place, because an arrow that goes home still ends up on the floor.
  One of a stack goes: a person carrying twenty darts throws one dart, and the last arrow empties
  the quiver slot as well as the letter.

  How far a thing goes is a fact of its kind. A bow, a sling, a dart and a rock each say. Anything
  else goes as far as its weight allows, ten squares less one for every twenty of weight, so a
  dagger crosses a room and a suit of chain mail lands on the thrower's boots. A held weapon can
  be thrown without putting it down first; worn armor has to come off.

  The targeting cursor is the Phase 4 examine cursor. Nothing new draws it, nothing new moves it,
  and it writes the Phase 4 readout with one row added. `f` and `t` put
  it on the nearest monster in sight, `Tab` walks the rest nearest first, and the movement keys
  walk the squares. `MapPane` colors the line one shade and the square the shot stops on another,
  so a shot that will not reach shows the gap rather than having to be described.

  `Tab` already meant "the next widget" in every application `Widgets` builds. The binding takes
  the key only while something is being aimed and hands it back to the focus stack otherwise.

  `Game#cannot_fire` answers the complaint rather than the shot, so `Play` asks it before the
  cursor goes up. A person with an empty quiver is told at once and spends no turn finding out.

### Phase 22 — Consumables

* **Build** — `q` quaffs — a healing potion restores hit points and identifies itself by use. `r`
  reads — a couple of scroll effects, say identify and magic mapping. `z` zaps — a wand of light,
  which places a permanent light source, and one offensive wand. Charges on wands, and a wand at
  zero charges that says so. Every effect is named by an identifier rather than held as a block,
  per the architecture rule.
* **Verify** — Drink a healing potion at low hit points and watch them rise; the potion is
  identified afterwards and every other potion of that appearance is too. Zap a wand of light in
  a dark room and the room stays lit. Specs on charges, on identification propagating, and on
  each effect.
* **Done.** `Effect` is an enum of six members and `Game#work` is the whole registry. An item
  names its effect and nothing holds a block, which is the rule a save file needs. `ItemFacts`
  gained `effect` and `power`, so what a potion heals for and what a wand hits for are table
  entries beside the weight and the label.

  Using an item names its kind, and `Lore` is per kind, so one swirly potion names every swirly
  potion. That holds for all five effects in this phase because each is one somebody watching
  would understand. `Game#found_out` is where the exception goes when there is an effect nobody
  could see.

  A use rolls on its own stream. `#draught` is `#exchange` without the fight: a potion drunk
  between two swings leaves those swings rolling the numbers they would have rolled. A spec
  fights the same goblin in two games, one of which drank first, and compares the messages.

  `Game#effect_of` answers what an item would do before the turn is spent, which is what lets
  `Play` ask the second question first. A scroll of identify asks which carried item it names,
  and leaves itself out of that list: spending it to name itself teaches nobody anything. The
  section on blessings and curses says what the list holds now. A wand
  of striking puts Phase 21's targeting cursor up rather than a second menu, and `Aiming::Zap`
  joins `Fire` and `Throw` on the same three keys.

  A wand of light writes the floor's own `glow` rather than placing anything. That is what the
  proving ground's magically lit room already is, so a zapped room is stored the way a built one
  is and the light survives a save file. Only the passable squares are set. A glowing square
  spills onto every neighbor, so the walls light the way they do round any lit room, and setting
  the glow on them as well would light what is behind them.

  Magic mapping writes `Knowledge#touch` over every square: the terrain and what is fixed to it,
  and not what is lying on the floor. A map shows a person the walls.

### Phase 23 — Running

* **Build** — `G` plus a direction moves repeatedly until something is worth stopping for: a
  monster comes into view, an item or a door or stairs is reached, a corridor branches, hit
  points change, or a message is printed. Each step is a full turn, so monsters act.
* **Verify** — Run down a corridor and stop at the junction. Run into a room and stop at the
  doorway. Run with a goblin in a side passage and stop when it appears. A spec asserts the stop
  condition for each case on a fixture floor.
* **Done.** `Game#run` walks one direction a step at a time and answers a `Running`: how far it
  went and a `Halt` saying what stopped it. Every step is a whole turn, so the creatures on the
  floor act between one step and the next and a walk is as dangerous as walking the same squares
  one key at a time. A walk makes no decisions: it stops in front of a creature and in front of a
  shut door rather than swinging or opening, and a walk that takes no step at all writes the same
  refusal one press of the movement key would have written.

  The eight `Halt` members are the stop conditions, and `Game#stopped_by` asks about them in the
  order a person would name them: the run ended, the character was hurt, a creature came into
  sight, something was written to the log, the character stepped onto a door, the square has more
  ways off it than the corridor behind it. A creature usually writes the message that would have
  stopped the walk on the same step, so the creature is asked about first.

  `Game#corridor?` is the branch rule: a square is a length of corridor when two of its four
  cardinal neighbors can be walked onto and the two face each other. The corner of a room has
  two neighbors as well, at right angles, and counting that would stop a walk along a room wall
  on its first step. Diagonals are not counted, because two squares touching at a corner are not
  a way between rooms and counting them would read every bend in a corridor as a junction.

  A walk in one direction goes on until the person has a choice to make. `Game#onward` settles
  each step that nothing else stopped, and it decides only from what the character can see or
  remembers, never from the floor itself. `Game#corridor?` reads the same knowledge.

  + A bend turns the walk. A bend is a square with a known wall ahead and exactly two open squares
    among all eight around it: the square the walk came from, and one at a right angle. An open
    square is ground or a door, open or shut. The game lets a character step across a corner, so
    a diagonal square counts here. A second corridor touching the bend at a corner makes it a
    choice, and the walk stops. The square across a room corner is open, so a walk along a room
    wall never turns at the corner. The walk steps onto the bend and turns. It does not cut the
    corner. A diagonal walk never turns.
  + An opening stops the walk with `Halt::Branch`, one square before it, with the opening
    diagonally ahead. On that side every side square of the square stepped onto is a known wall,
    the square ahead is open and is not a bend, and a side square of the square ahead is open. A
    junction and a corridor opening into a room are openings on both sides. A walk that starts
    with an opening diagonally ahead goes on past it, because the step from there stops neither
    for that side nor for the junction. When the character cannot see the opening from the
    square before it, the walk stops level with it as a fallback, by the rule below.
  + A walk that starts on a door goes past every opening, by both rules, until it steps onto a
    length of corridor. So it crosses the room beyond the door, along a wall if the door is level
    with one, and stops at the far wall, on a door there, or for any other reason. A door onto a
    corridor gives a walk that is on a length of corridor from its first step, and the rules apply
    as before.
  + An opening level with the walk stops it as that fallback. Each side of the walk is checked.
    The side square is the one at a right angle on that side. For a diagonal walk it is the
    diagonal at a right angle and the two squares beside it that touch the walker. An opening has
    come level when every side square of the square stepped from was a known wall and a side
    square of the square stepped onto is open. A diagonal walk leaving a straight wall has open
    floor on that side, so it never counts that wall.
  + A walk that comes back to a square it has stood on stops with `Halt::Spent`. Only a corridor
    that goes round in a ring does this. It is also what makes every walk in one direction end:
    each step that does not stop it lands on a square it has not stood on. A walk in one direction
    has no limit on its length.
  + A walk from a room into a corridor with no door goes on down the corridor. There is no choice
    on the way in.

  `G` waits for a direction and the next movement key walks. Nothing is lit up while it waits:
  `o` and `c` light the doors they would act on, and every direction is an answer to `G`. The
  whole walk happens inside the one key press and the screen is drawn once at the end, because
  `Ui::Play` holds no terminal and cannot send a frame partway through a handler.
  `spec/fixtures/running/ground.txt` holds where a walk stops from every square of a small floor
  in each of the four directions, so a change to any of the rules shows as a diff of two maps.

  `.` is the other half of that. `Game#wait` spends one turn and moves nobody, so everything else
  on the floor acts and the character does not. A person waits to let something come to them
  rather than walking into it. A run that is over takes no turn: nothing acts after the character
  has died. A command already waiting for a direction takes the key back instead, the way a
  movement key does.

### Phase 24 — Floor generation

Everything before this runs on hand-built floors, so every spec can name the squares it asserts
on. The generator comes last because by now it is clear what it has to place.

* **Build** — Rooms and corridors from the seeded RNG. Doors where a corridor meets a room. Up
  and down stairs in different rooms. Rock type varying by region. Items, gold, monsters, bands
  and light sources placed to a density that scales with nothing yet, since there is one floor.
* **Verify** — `--seed N` twice gives the identical floor. A spec generates a thousand seeded
  floors and asserts for each: every floor tile is reachable from the up stairs, both staircases
  exist and are not in the same room, no door is isolated, and no monster or item is inside rock.
* **Done.** `Generator` cuts a floor by binary space partition. The whole floor starts as one
  rectangle of solid rock, each rectangle is cut in two until it is no larger than `ROOMY`, a room
  is carved in each of the smallest rectangles, and the two halves of every cut are joined by a
  corridor of two straight lengths meeting at a right angle. Joining at every cut is what makes
  every square reachable from every other: the rooms form a tree, and a tree has a path between
  any two of its leaves. No repair pass walks the floor looking for what was left stranded.

  Cutting to a rectangle size rather than to a fixed depth is what lets the floor grow without the
  rooms growing with it. A floor twice as wide holds twice as many rooms of the same size.

  A room keeps a square of rock between itself and the edge of its rectangle, so two rooms never
  touch. Each rectangle takes its own rock, so what a wall is made of changes from one part of
  the floor to another. A door goes where a corridor crosses the ring of squares one outside a
  room, and only where that square has exactly two ways off it facing each other: a door needs a
  wall on each side to hang from. A square inside another room, and one with a door already
  beside it, take no door.

  The room with the up staircase gets no creature. A character who arrives standing next to a
  goblin has been given no turn to decide anything.

  Every roll is on a stream named after the rectangle or the room it is about, never on one
  shared stream walked in order. Adding a roll in one place moves nothing elsewhere: a second
  sconce in one room shifts that room's lights and leaves every other room where it was.

  `Game.dug` plays a floor the generator cut and `Game.start` plays the floor that ships, which
  is what every spec about a named square still reads. `--no-generate` plays the shipped floor.

  A floor is 216 by 84 squares. A dug one holds about 175 rooms of about 35 squares each, 7000
  squares of open ground, 108 creatures, 264 doors, 161 sconces and 200 things to pick up. The
  window shows about a fortieth of it at once.

  `Game::LITTER` is a rate rather than a count: items per hundred squares of open floor. So how
  far a person walks between two things they can pick up does not change with the size of the
  floor. Creatures are already per room and scale the same way.

  A walk asked for the field of view twice a step, and on a floor this size that was most of what a
  step cost. `Game#run` works it out once and passes it to `Game#monsters_in_sight`.

### Phase 25 — Start, death, victory

* **Build** — A title screen naming the seed. A death screen with what killed the player, the
  turn count, the level reached and the gold. A victory screen for reaching the down stairs. A
  final inventory listing on both. Restart without leaving the process.
* **Verify** — Play a full game start to finish, twice, on the same seed and on a different one.
  Win once and die once. A spec drives a scripted game to a win and to a death and snapshots both
  screens.
* **Done.** `Ui::Placard` is a box of lines answered by one keystroke. `Widgets::Prompt` asks a
  question on one row, and both of the screens this phase adds are several rows of text with the
  same one-keystroke answer under them. `Ui::Placards` holds the wording of both, so there is one
  place to read what a person is told at the start and at the end of a run.

  The title screen names the seed. `p` plays and `q` quits, and `Enter` plays. It goes up after the
  first layout, over the map, so a person who has just started a run sees the floor they are about
  to walk behind it.

  One screen ends a run, whichever way it ended, and the heading is what tells the three apart: You
  win, You died, You left the dungeon. Under it go what ended the run, the turn, the level and the
  experience, the gold, what the character was carrying, and the seed. `Game#killer` is new and
  holds the label of what killed the character, so the screen says "Killed by an orc" rather than
  "You die". The label is kept rather than the creature, which is still standing on the floor.

  The pack is listed through `Lore#revealed`, a copy of the run's lore that knows every kind. A
  person who died holding a potion they never drank is told it was a potion of healing. The run is
  over and there is nothing left for them to find out.

  `y` on that screen starts another run and `n` quits, with `n` on `Enter`: a person pressing
  `Enter` to get a screen out of the way is not asking to start a whole new run. `Session.open`
  takes the seed rather than a generator and builds a fresh `Session` for each run, so another run
  costs a new `Game`, a new `Ui::Play` and a new `Widgets::App` over the terminal that is already
  open. A seed named on the command line is replayed every round and a run started without one
  gets a fresh seed each round, so `--seed N` goes on reproducing N. The line printed after the
  terminal is handed back names the last run's seed, which is the one to pass to `--seed` to play
  it again.

  `spec/fixtures/screens/` holds the title screen, the death screen and the victory screen drawn
  out, so a change to any of the wording shows as a diff of three screens.

### Hunger and thirst

`Sustenance` on the character holds two debts and the waterskin. `Game#tick` calls
`Sustenance#tick` once per turn. Nothing in it draws from a generator, so no replay stream moves.
Every number is in `Sustenance::Tuning`, in `src/roguelike/sustenance_tuning.cr`, with one
definition each and a comment on each line.

#### The debts

* `hunger` and `thirst` are debts in turns. Each climbs by one every turn. One turn is ten
  seconds, so 360 turns is an hour.
* Eating pays hunger debt. One satiety point pays one turn. `Sustenance#eat` takes up to the points
  it is given, stops at zero and answers how many it took. Food partly eaten keeps the rest.
* Drinking pays thirst debt. Neither debt goes below zero.
* `water` is the skin, `SKIN_UNITS` = 20 units, starting full. Nothing drinks from it unasked.
  `Sustenance#drink` takes one unit and pays `UNIT_TURNS` = 450 turns. A full skin is 9,000 turns,
  25 hours.
* `Sustenance#tick(thirst: false)` holds thirst for a turn. The fruit buff passes it on every other
  turn, so thirst climbs at half rate while it runs.

| Source | Thirst debt | The skin |
| --- | --- | --- |
| A unit from the skin | pays 450 | one unit less |
| A fountain | pays all of it | filled at the fountain, a turn a unit |
| Any potion | pays `POTION_QUENCH` = 100 | untouched |
| Fresh meat | pays `MEAT_FRESH_WATER` = 90 | untouched |
| Stale meat | `MEAT_STALE_WATER` = 0 | untouched |
| Rotten meat | adds 180, `MEAT_ROTTEN_WATER` = -180 | untouched |

* Meat is `ItemKind::FreshMeat` at its freshness. A meal of part of a piece pays its share: the
  water times the satiety taken over what a whole piece feeds at that freshness.
* `POTION_QUENCH` has no environment or options override. A run with one could not be replayed
  by a build without it.

#### The stages

Each debt has five stage names, kept from before. The thresholds are in turns of debt.

| Hunger | Starts at | Time | Status |
| --- | ---: | ---: | --- |
| Satiated | 0 | | none |
| Fed | `HUNGER_FIRST` 2,160 | 6h | none. The first effect |
| Hungry | `HUNGER_HUNGRY` 4,320 | 12h | hungry |
| Famished | `HUNGER_SERIOUS` 8,640 | 24h | famished |
| Starving | `HUNGER_SEVERE` 21,600 | 60h | starving. A corpse can be eaten where it lies |
| Death | `HUNGER_DEATH` 362,880 | 6 weeks | |

| Thirst | Starts at | Time | Status |
| --- | ---: | ---: | --- |
| Quenched | 0 | | none. Less than a unit's worth of debt |
| Fine | `UNIT_TURNS` 450 | 1h15m | none. A drink would pay a whole unit |
| Thirsty | `THIRST_FIRST` 2,520 | 7h | thirsty. The first effect |
| Parched | `THIRST_SERIOUS` 8,640 | 24h | parched |
| Dehydrated | `THIRST_SEVERE` 17,280 | 48h | dehydrated |
| Dying | `Sustenance::THIRST_DYING` 24,583 | 68h17m | dying of thirst |
| Death | `THIRST_DEATH` 25,920 | 72h | |

* No enum member moved. Fed is hunger's first effect, and the three statuses keep their names for
  the serious and severe stages.
* `THIRST_DYING` is not a tuned number. It is the debt at which thirst alone reaches `WASTING`, so
  the dying status shows when thirst would waste the character away by itself. It moves with the
  severity points.
* The eat-in-place gate stays `Game#starving?`, the Starving stage. Its threshold moved from
  `Sustenance::STARVING` = 5,000 to `Tuning::HUNGER_SEVERE` = 21,600.
* `scratch/stages.cr` plays a character who never eats or drinks and prints the turn each stage
  starts. It is not committed.

#### Severity

Each debt has a severity from 0 to 1. `Sustenance.severity` reads it off a list of points.

* Zero below the first point. A straight line from each point to the next.
* From the last point it climbs as the `CLIMB` = 2 power of the share of the way to death, so it
  starts slowly and is 1 at death.
* `Sustenance#severity` is the two added, no more than 1. Every effect reads it.

| Hunger debt | Severity | | Thirst debt | Severity |
| ---: | ---: | --- | ---: | ---: |
| below 2,160 | 0 | | below 2,520 | 0 |
| 2,160 | 0 | | 2,520 | 0.1 |
| 4,320 | 0.15 | | 8,640 | 0.35 |
| 8,640 | 0.35 | | 17,280 | 0.65 |
| 21,600 | 0.6 | | 25,920 | 1 |
| 362,880 | 1 | | | |

#### Effects

Each size is in `Tuning`. The effects replace the stage debuffs. The hooks are the same ones:
`Player#speed`, `#to_hit` and its siblings, `#damage`, `#regeneration` and `Game#regenerate`.

| Effect | Size at severity s | At 0.15 | At 1 |
| --- | --- | --- | --- |
| Pace | `PACE_LOSS` = 60 times s off, rounded down | -9 | -60, pace 40 |
| To hit | `TO_HIT_LOSS` = 4 times s off, rounded down | 0 | -4 |
| Melee and thrown damage | `DAMAGE_LOSS` = 3 times s off, rounded down | 0 | -3 |
| Attributes | each score loses s of its distance to `Attributes::MINIMUM` | 10 to 9 | all at 3 |
| Regeneration | takes 1 + `REGEN_SLOWING` = 4 times s as long | 1.6 times | stopped |
| Hit points | none below `WASTING` = 0.9 | | one every 10 turns |

* **Attributes.** `Player#worn_attributes` is `Sustenance#wear` of the scores. Every roll reads
  it: the dexterity and strength modifiers in to-hit and damage, armor class, the constitution in
  regeneration and stealth for being noticed. Maximum hit points, the character pane and the
  observation read the scores as they are.
* **At 0.15** the character is a tenth slower and a point down on rolls from a score of 10. That is
  a minor drag.
* **At 1** a character of average scores has pace 40, -8 to hit and -7 to damage, and does not
  regenerate. That is nearly helpless.
* **Wasting.** From `WASTING` the character loses hit points and does not regenerate. The time
  between two falls in a straight line from `WASTE_FIRST` = 100 turns at 0.9 to `WASTE_LAST` = 10
  at 1. `@wear` counts thousandths of a hit point toward the next one, so a changing rate wastes
  no point twice. The save keeps it, and leaves it out when it is zero. Death still comes at the
  debt limits. The death is named for the larger severity, thirst on a tie.

#### Events and display

* A stage that gets worse writes a line and a `hunger_stage` or `thirst_stage` event. Fed and Fine
  have no line, so they write the event alone. One that gets better writes the event alone,
  because the eating or drinking has its own line.
* The old stage's status ends and the new one's starts, through `status_start` and `status_end`.
  The penalties show up as `stat_changed`, since the reading takes them in.
* `Game#restage` compares the stages with the last ones it wrote events for. `#perform` runs it
  after every action, so eating or drinking anywhere gets its events without the rule that did it
  having to ask. The stages it remembers are not saved, so a loaded run writes nothing for the
  stage it is already in.
* A skin running dry writes nothing. The water line shows the units.
* `Lasting` gives a stage no timer. The pane shows its name in a debuff pill with no count. See
  the pills under "Temporary effects in the character pane".
* The water reading is a plain line rather than a bar. Text over the empty part of a bar reads at
  less than 4.5 to 1 in the Default theme.

#### Times the player sees

The player sees food and water as rough game time, never as turns, so they never know the exact
turn a change comes on. The protocol and the observation keep exact numbers.

* `Sustenance::SECONDS_PER_TURN` is 10. Every time shown is counted from it.
* `Sustenance.approximate` rounds down to ten minutes and writes "50m", "4h10m" or "1h". Under
  ten minutes, zero included, it writes "<10m".
* `Sustenance.rough` is the same below ten hours and whole hours from there, as "20h". The budget
  lines use it, so "dehydrated 20/20 20h" fits the 22 columns of the narrow panel.

| Line | Shows | The time counts to |
| --- | --- | --- |
| food | `food`, or the hunger stage | the next hunger stage, fed included; death once starving |
| water | `water`, or the thirst stage, then the skin as units out of 20 | the next thirst stage that shows a status; death once dying |

* `Sustenance#food_left` counts to the next of `HUNGER_FIRST`, `HUNGER_HUNGRY`, `HUNGER_SERIOUS`,
  `HUNGER_SEVERE` and `HUNGER_DEATH`. A satiated character sees the time to the first effect.
* `Sustenance#water_left` counts to the next of `THIRST_FIRST`, `THIRST_SERIOUS`, `THIRST_SEVERE`,
  `THIRST_DYING` and `THIRST_DEATH`. The skin adds nothing, because nothing drinks it unasked.
* The fruit buff that holds thirst every other turn is left out of the time. The wait is longer
  than the time shown while it runs.
* Past the first status, the line starts with the stage word in the style of its pill. Dying of
  thirst is "dying".
* The stage pills stay as they were, under the lines.

On the food bag screen:

* A row's feeding time is `FoodBag.feeds`, the whole stack at its present freshness, which is the
  turns of hunger debt it pays. The first piece may be bitten. The rest are whole.
* For food that spoils, `FoodBag.turning` gives the next freshness and the turns until it. A stack
  shares one age, so every piece turns together. Rotten food has no later stage and shows none.
* The title shows the water in the skin out of 20 and `water * UNIT_TURNS`, the thirst debt the
  skin can pay.
* The rows give up columns to keep the detail box readable. A row has the text room the menu
  leaves when its side margins are `MENU_MARGIN`. When the widest row is too wide for that, the
  spoiling time goes. When it is still too wide, the feeding time goes too. With a long name such
  as "2 handfuls of dried fruit" in the bag, 80 columns shows the name and weight alone, 90 and
  100 add the feeding time, and 120 shows both times.
* The potion list shows no time.
* A death from hunger or thirst sets `Game#perished`. The end screen says "You starved to death."
  or "You died of thirst.", and `over` carries the cause. A trial report counts it as starvation or
  thirst.

#### What drinks and eats on its own

| Where | What it does |
| --- | --- |
| Explore, drink on | drinks one unit from the skin once `Sustenance#drink_due?`: the debt is at least a unit and within a unit of thirsty |
| Explore at a fountain | drinks from the fountain when there is any debt, then fills one unit a turn |
| Explore, eat on | eats from the bag once hunger reaches its first effect, the Fed stage |
| `U` at a fountain | drinks when there is any debt, then fills the skin |
| Travel, visit, rest | nothing |
| Bots | nothing. They send `drink`, `quench`, `refill` and `eat` |
| The trial bot | drinks a potion when badly hurt, which pays 100 turns of thirst |

* `Action::Drink` drinks one unit from the skin. A character with no thirst debt and an empty skin
  are both refused, with a line and no turn. `Game#legal` offers it only while it would be taken.
* Explore drinks before the thirsty stage, so its line never comes while the skin holds water. A
  drink pays a whole unit, so none is wasted.
* With `drink` off, or with an empty skin, a thirst stage that gets worse stops the walk with
  `Halt::Thirsty`. Its line is the reason the walk stopped, so nothing more is written.
* Explore eats at the first hunger effect. A ration of 1,500 or anything smaller is eaten whole
  there. With `eat` off, the hungry stage stops the walk with `Halt::Hungry`.

#### Saves

* The save holds `hunger_debt`, `thirst_debt`, `skin` and, while wasting, `wear`. They sit inside
  the player, so `Fingerprint` counts them as it counts the rest of the player. None is in
  `Fingerprint::UNCOUNTED`.
* A save from before the debts holds `hunger`, `thirst`, `water` and `sipped`. `after_initialize`
  turns them into debts. Hunger carries over as it was. A skin that held water becomes a full skin
  of 20 and no thirst debt. A dry skin stays dry, and the old thirst count becomes the debt. The
  old keys are read and never written, and `sipped` is dropped.

#### Fixtures

* The golden replay, both schemes, was recorded again with `script/record-golden`. Its actions and
  item ids did not move, because the pantry's food takes the ids after everything else.
* The screen fixtures under `spec/fixtures/screen` and `spec/fixtures/screens` that show the
  budget lines were written again with `UPDATE_FIXTURES=1`. They show `water 20/20` and the new
  times.
* `spec/fixtures/floors/dug.txt` holds no food, and floor 1's fountain rule did not change, so it
  did not move.

#### Specs

`spec/support/sustenance.cr` gives `Sustenance` setters for the two debts and the skin, and
`Sustained`, which puts them back where a run starts. A spec that wants a character a day hungry
sets the debt instead of playing the turns. The setters are plain methods, because `setter` would
declare the variables again without their JSON keys.

## Development tools

Not phases. These are for working on the game rather than for playing it, and they are built when
they are needed rather than in the sequence above.

### The debug console

`--debug-console` builds a box that opens on `~` and runs typed commands against the game that
is running. Without the flag nothing is built: there is no box in the widget tree and the key is
not bound, so a normal run cannot reach any of it.

The flag itself is hidden. It is in neither `--help` nor the shell completions, because whoever
plays the game has no use for it. `hidden: true` takes it out of the help; the completion
candidates are generated from the same declarations and do not read that yet, so `Cli` filters its
own spellings out afterwards.

The box opens with `version X build Y` on its first line. `Y` is the short commit the binary was
built from, with a `+` after it when a tracked file differed from that commit. `script/build_id.cr`
answers it and `src/crystal-roguelike.cr` runs that while the compiler expands its macros, beside
the `shards version` call that fills `VERSION`. A build from a release tarball has no repository to
ask and gets `unknown`. A shard that depends on this one holds it under its own `lib/`, where the
nearest repository is the other shard's. There the answer comes from `lib/.shards.info`, which
names the commit `shards install` checked out. Untracked files are not counted: nothing untracked
reaches the binary unless a tracked file was edited to require it, and counting them would mark
every working tree that has a stray note in it. The compiler caches macro expansion, so a rebuild
that changes no source carries the stamp the last full build wrote.

The reason for it is the cost of finding the thing to test. Firing a bow needs a bow and arrows to
turn up on the floor, and a seed that drops them there drops something else after the next change
to the generator. `spawn bow` and `spawn 20 +1 arrow` take two lines instead of twenty minutes of
walking.

The commands are `help`, `heal`, `hurt`, `spawn`, `identify`, `remove-curse`, `kill`, `inspect`,
`goto`, `reveal`, `light`, `max-columns`, `max-rows`, `motion` and `save-copy`. `help` lists
them with what each one takes.

`save-copy <path>` writes the game to *path*, from the working directory, and makes any missing
directories above it. `-f` lets it replace a file already there. It writes the same JSON as a
save, through `Save::Held.unmarked` rather than `Held.of`. `Held.of` writes a pause in the replay
log and clears the log's unsent mark when the save is sent, so a copy built that way would change
the run being copied. The unmarked copy names no pause, and a load of it starts a log of its own.
Nothing goes to the outbox.

`max-columns` and `max-rows` are the exception to the box acting on the game. They change the
`SizeCap`, which belongs to the session. See the size cap below.

Two rules hold for all of them.

* A command takes no turn. Nothing else on the floor acts, so setting a test up does not change
  what is being tested.
* A command rolls nothing. No command touches an `Rng`, so `--seed N` plays out the same way
  whether or not the box was opened. `spawn` therefore takes the enchantment, the condition and
  the blessing from what was typed rather than from `Items.make`, which rolls: `spawn bow` makes a
  plain uncursed `+0` bow every time.

`Debug::Console` holds the commands and everything they do, and owns no widget and no terminal, so
a spec runs a command against a `Game` without drawing anything. `Ui::ConsolePane` is the box: it
takes what was typed, hands it over, and puts what came back on the screen. `Debug.item` turns
words into an item, and matches a kind by its own label, by its member name, or by the starts of
the words of its label, so `mwk sh sword` and `pot heal` each name one thing. Words that could
name more than one thing make nothing and say what they could have meant.

### The size cap

`--max-columns N` and `--max-rows N` make the game draw in the top left corner of the terminal, as
if the terminal were no bigger than N. They are for testing layouts without resizing the window.
The debug console's `max-columns` and `max-rows` change the same caps during play. `off` or `0`
clears one, and no number prints it.

* `SizeCap` holds the caps. `Session.open` makes one and passes it to every run it starts, so a cap
  set in the console carries into the next run.
* `Session#sized` applies a size. A terminal resize and a change of cap both go through it, so the
  two cannot drift. It fits `Ui::Play` and resizes the app and the cursor to the capped rectangle.
  `Ui::Screen.fits?` and the too-small notice judge the capped size.
* The session sets `Debug::Console#size_cap` on the console it owns. The console holds the cap and
  no terminal, so its specs stay pure. A console with no cap says there is no terminal.
* The renderer never clears the screen, so cells outside a shrunk area keep the last frame.
  `#sized` clears the terminal once whenever the new area does not cover the old one. The next
  frame fills the area again.
* `ObservedApp` drops a mouse report outside its screen rectangle before the tree sees it. The
  session sends the pointer away then, so no tooltip or pointer shape stays behind. A button
  pressed inside holds the mouse until it is let go, so a drag of the map goes on past the edge.
* The caps are display settings. No save, replay log or fingerprint holds them, so a run plays out
  the same at any cap.

### The trial harness

`--trial N` plays N games with a bot and prints how they went. No terminal is opened and nothing
is drawn. `--trial-turns` caps one run and `--seed` names the first seed, so two builds are
compared over the same dungeons.

It is an instrument for tuning rather than a way to play. `Trial::Bot` plays badly and plays the
same way every time: it takes the staircase down when it is standing on one, drinks when badly
hurt, swings at whatever is next to it, picks up what is underfoot and holds the heaviest hitting
weapon it is carrying, walks toward a down staircase it remembers, and otherwise steps to a
neighbor it has not stood on. It never retreats, never shuts a door behind it, never shoots and
never puts its torch out, which are the four things that keep a person alive. So the numbers are
the pessimistic end of what the game is.

The size of a number here means little on its own. The difference between two sets of runs is what
to read, and the seeds have to be the same in both.

## Balance

What the numbers are set to, and what was measured to set them. A change here is made against
`--trial` over the same seeds, before and after, and both readings go in this section.

### The level one curve

A character starts at level one with twelve hit points, a short sword and leather armor, all
readied, plus a lit torch. Turns to kill against turns to die, at average attributes:

| | slime | goblin | orc |
|---|---|---|---|
| level 1 | 3.1 / 16.0 wins well | 5.7 / 6.9 wins narrowly | 11.4 / 5.9 loses |
| level 3 | 3.1 / 26.7 wins well | 5.7 / 11.4 wins well | 11.4 / 9.9 loses |

That shape is deliberate. A slime is safe, a goblin is a fight worth picking, and an orc is
something to walk away from until a better weapon turns up. A long sword at level three beats an
orc narrowly, so the answer to an orc is what is lying on the floor rather than another level.

It did not start there. At eight hit points with bare hands, a level one character needed 13.3
turns to kill a goblin and died in 3.8, and lost to all three species with the best common weapon.
Goblins are 45 out of 100 of what is on a floor, so every fight was a loss and there was no way to
reach level two. The bot reached level two in 1% of two hundred runs.

Two hundred runs of at most 1500 turns from seed 5000, before and after:

| | eight hit points, bare hands | twelve, short sword and leather |
|---|---|---|
| died | 87% | 79% |
| turns until death, median | 67 | 96 |
| squares from the start, median | 13 | 17 |
| level reached, best | 2 | 3 |
| gold, mean | 11.5 | 18.3 |
| killed by | goblin 114, orc 33, slime 27 | goblin 104, orc 47, slime 8 |

Slime deaths fell from 27 to 8, which is the change asked for. Orc deaths rose from 33 to 47
because the bot now lives long enough to meet one. The death rate is still high because the bot
never retreats; see the note on what `Trial::Bot` does not do.

### How often a floor curses what it hands out

Two tables decide this. `Items::BLESSINGS` says how often a curse lands at all, and
`Items::ENCHANTMENTS` says how often an item nobody has touched carries a minus. A cursed item
rolls its plus on `Items::CURSED_ENCHANTMENTS` instead, which is where most of the minuses come
from.

Both were halved. `Blessing::Cursed` went from 10 to 5 against the other two, and the `-1` entry in
`ENCHANTMENTS` went from 6 to 3. Five hundred thousand rolls of `Items.random`, before and after:

| | before | after |
|---|---|---|
| items carrying a curse | 10.0 out of 100 | 5.0 out of 100 |
| enchantable items carrying a minus | 11.8 out of 100 | 6.1 out of 100 |

Two hundred runs of at most 1500 turns from seed 5000 read the same either way, which is what was
expected. The bot dies to the first goblin it cannot beat, and that fight is decided by what it
started with rather than by what it found.

| | before | after |
|---|---|---|
| died | 77% | 77% |
| turns until death, median | 96 | 97 |
| squares from the start, median | 18 | 18 |
| gold, mean | 19.9 | 21.1 |
| killed by | goblin 103, orc 47, slime 5 | goblin 94, orc 53, slime 7 |

### Balance of the first floor

The first floor is where a careful new player should survive most of the time and a careless one
should still die. Before this pass the trial bot died in 43 runs out of 100, and goblin scouts
killed 64 of the 87 that died. Goblin scouts were a third of what floor 1 placed.

Two changes, measured one at a time over two hundred runs of at most 1500 turns from seed 5000,
with the matchup from the same seed. The matchup prints how often the character wins, so a scout
row of 62 means the scout wins 38 fights out of 100.

| | died | left floor 1 alive | killed by a scout | matchup, scout at D1 | at D2 |
|---|---|---|---|---|---|
| before | 43% | 64.0% | 64 | 55.4 | 85.1 |
| scout carries 1d4+1 stones, not 2d4 | 42% | 64.5% | 65 | 62.2 | 87.6 |
| and scout weight 15 on floor 1 | 30% | 77.0% | 41 | 62.2 | 87.6 |
| and scout weight 10 on floor 1 | 24% | 83.0% | 27 | 62.2 | 87.6 |

* **Stones.** Fewer stones move the matchup to its target and leave the bot where it was. A probe
  of the baseline runs found that 40 of 64 scout deaths end in melee, with the bot missing the
  scout again and again. The stones soften the opening, and the dagger finishes it.
* **Weight.** The scout's weight on floor 1 went from 30 to 10, so a scout is one creature in
  seven there rather than one in three. Floor 2 keeps 30. This is the change that moves the bot.
* **Left alone.** Stones still hit for 1d4. That value belongs to the stone and the character
  shoots the same stones, so it stays. A scout at speed 100 instead of 110 put the matchup at 63.6
  and the bot at 42% dead, the same as the stones, and is not needed. A quiver of 1d4 stones put
  the matchup at 69.2, past the target, and the bot at 39% dead. The starting potion and the
  potion mix are untouched.

The warrior, the orc and the archer rows do not move, since nothing they read changed. The scout's
row at D2 moves from 85.1 to 87.6 because the quiver is the same on both of its floors.

## Feature checklist

Everything asked for in the basic game, against the phase that delivers it.

| Feature | Phase |
|---|---|
| Hit points | 8 |
| Attributes: strength, dexterity, constitution, intelligence, stealth | 8 |
| Character level and experience points | 8, 17 |
| Weapon slots: melee and ranged | 11 |
| Armor slots: shield, body, feet, hands, head | 11 |
| Terrain: three rock walls, stone floor, dirt floor, doors, stairs | 3 |
| Stairs as the exit that wins the game | 6 |
| Items: potions, ammunition, thrown weapons, melee, ranged weapons, armor, scrolls, wands | 9 |
| Item variants: appearance, `+N`, damaged and masterwork, blessed and cursed | 9 |
| Enemy types: slime, goblin, orc | 16 |
| Enemy kinds: four slimes, three goblins, two orcs | Kinds of creature |
| Enemy pathfinding and attack | 17, 19 |
| Detection range against stealth and light | 18 |
| Orc darkvision, goblin without | 18 |
| Enemy inventory and drops | 20 |
| Light sources: sconce, magical room, wand, dropped torch, carried torch | 13, 22 |
| Flicker | 15 |
| Line of sight and lit areas seen at a distance | 12, 13 |
| Movement seen against a light source | 15 |
| Movement: `hjkl`, `yubn`, and walking | 5, 23 |
| Pick up and drop | 10 |
| Wield and wear weapons, armor, wands, ammunition | 11 |
| Gold | 10 |
| Mouse hover naming terrain and items | 4, 10 |

## Long-term direction

Not scope, and not a plan. This is what the basic game is a foundation for, written down so the
early decisions in [Architecture](#architecture) have a reason attached to them.

### A world that stays put

* Floors persist in the save file rather than being regenerated. Leaving and returning finds
  what was left.
* Enemies respawn, and a floor is not truly safe until whatever is producing them is found and
  dealt with — hidden spawners, nests, unsealed passages.
* Shortcuts matter, because the alternative is walking the same floors repeatedly. Portals are
  placed by the player, where and when they choose, rather than arriving as a teleport spell.
* The best treasure is not portable: ore seams and resource points that have to be found, cleared
  a path to, and then worked by NPCs recruited in town and escorted back.
* Enemies travel between floors, set up new bases, and lay traps in the direction they expect the
  player to return from.

### Enemies that are actually intelligent

The center of the project, and the reason for the snapshot-and-action rule and for `Knowledge`.

* A band — clan, tribe, den, pack — shares a mental map of the floor it lives on, and it knows
  that floor better than the player does. Fleeing into unfamiliar ground is a real risk.
* Pack tactics: wolves that flank, cut off a retreat, and do not all close at once.
* Summoners that watch what the player can do and summon against it.
* Kobolds that set traps in advance, and on learning the player has entered the floor, run to
  prepared stations and wait for a trap to fire before engaging.
* Scouts at the edge of a complex that run to raise the alarm rather than fight, and alarm traps
  set to do the same.
* Stealthy trackers that follow at the edge of vision, avoid combat entirely, record what the
  player is capable of, and report it to a leader who plans around it.
* Leaders whose death changes the band's behavior to something markedly less coordinated.
* Factions, so a goblin can be kited into a room of slimes and shut in, or two monsters shut in
  together.

### Senses told apart

Detection is one reach today. The light on the character raises it, which is what makes standing
in the middle of a lit room or crossing a passage with a torch dangerous. Splitting it is a
change to perception and a change to behavior together.

* Sight and hearing as separate senses, each with its own reach and its own rules. Light belongs
  to the first and says nothing about the second.
* A light noticed as a thing in its own right rather than only as what makes a creature visible.
  A creature would notice a torch coming up a corridor without yet knowing who carries it.
* Noticing a light is then a behavior a species has or does not. A slime round the corner does
  not care that a torch is approaching. A goblin or an orc reads it as somebody arriving and acts
  on that before anything is in sight.
* What such a creature does with it: wait at the mouth of the corridor, move to somewhere it can
  strike from, or fall back and tell the rest of the band.

### Ways of seeing without light

`Species#darkvision?` is one flag on a monster today, and the character has nothing at all. Three
senses replace it, each with its own reach, each carried by the character as well as by a
monster. A creature may have any combination of them and a reach of its own for each.

* **Darkvision.** Every square within reach is treated as dimly lit, which is what the flag
  already does for an orc. Everything a lit square shows is shown: terrain, creatures and items
  alike. The reach is short, and past it the dark is the dark.
* **Low light vision.** Terrain within reach is sensed in the dark, and nothing else. Walls,
  doors, chasms and staircases come through; creatures and items do not. A person with this
  walks a corridor in the dark without a light and without knowing what is standing in it. This
  is close to what `Knowledge#touch` already records, so the shape it writes is settled.
* **Blindsense.** Creatures within reach are sensed in the dark, and nothing else. No terrain,
  no items. The reach is typically much longer than the other two, which makes it the sense that
  answers "something is coming" rather than "here is the room".

Each is a separate reach rather than a rank, because a creature with blindsense and no
darkvision is a different thing to play against than one with both. Drawing has to tell them
apart as well: a creature known only by blindsense is a shape with no name and no detail, the
way a backlit silhouette is drawn now, and terrain known only by low light vision draws the way
remembered terrain draws rather than the way lit terrain does.

### The machinery that needs

* Planning in a `Fiber::ExecutionContext::Parallel`, off the fiber that owns the model and off
  the drawing fiber, sized by `--threads`.
* Plans that span several turns, each carrying the preconditions it depends on, validated by the
  owner each turn and canceled when a dependency no longer holds.
* A monster with no plan ready takes a cheap default action rather than stalling the turn, so a
  fleeing player never waits on a planner.

### A place to come back to

* A town floor whose shops and residents are attracted by what the player does and what they are
  worth.
* A house to build out: storage, decorations.
* Reputation, managed partly through traveling bards.
* Pets.

### Depth and systems

* Many floors, with themes driving terrain, inhabitants and loot together.
* Item and character interactions in the spirit of Wazhack.
* Weapon skills, damage types, resistances, status effects.
* Spells beyond wands; cursed and blessed items; enchanting.
* Traps and searching; locked doors; digging, which is where the three rock types stop being only
  a color.
* Hunger, regeneration, encumbrance.
* Water, lava, and terrain that costs more than one turn to cross.

## Near-term follow-ups

Small things deliberately left out of the basic game, to be picked up once it exists.

* Numpad decoding, once there is a keypad to test it on.
* A full-screen map view for a floor larger than the pane.
* A message history screen.
* Mouse support for targeting and for the inventory, which `CellGrid#cell_at` already allows.
* Glyph and color themes. `Palette::GROUND` is the first color one would want to change.
* A flicker that sleeps. The tick runs whether or not anything is burning. It sends no bytes with
  every flame out, but it still lays out and draws the tree seven times a second.
* A `--replay` mode that re-runs a recorded key sequence against a seed, which would make every
  bug report reproducible.
* Move each of the five general-purpose pieces to `termbuf-widgets.cr` once settled, with the
  specs written here.

## The sidebar

Everything a person reads every turn is in one column on the right. There was a status row along
the foot of the screen; it needed 150 columns to show every pair and cut the last of them on
anything narrower. The map has that row back.

`Ui::CharacterPane` stacks the level, the bars, the numbers that are not on a bar, the five scores,
what is readied and what is in the pack. `Ui::NearbyPane` and `Ui::ExaminePane` sit under it, so
the block that is read every turn is the one that never moves.

`Ui::Meter` is one bar with the count inside it rather than beside it, which is one row instead of
two. The fill runs from green through to red as it empties, mixed between the five levels in
`Palette::HEALTH` rather than stepping at each one. Magic runs the same levels but ends at light
orange: running out of magic is not the same as running out of blood, and the red is worth keeping
for the one bar that means the run is about to end. The experience bar is one color however full
it is, because a bar that changes color says something is wrong and nothing is wrong with being
early in a level. Whether a bar shades or steps should be a person's own choice, and the levels are
written down either way.

`Ui::Naming.short` writes an item for a column: no article, the count in front, the noun singular,
and every word shortened rather than left out, so `mwk +1 chain` is still three separate facts.
The blessing is not a word in it. The slot and pack rows draw it as the same one-cell mark the
item menus use, from `Palette.blessing`, against the slot word or the pack letter, and leave the
cell blank for a blessing not worked out. A name too long for the column is cut and marked. The
whole name belongs in a tooltip.

`Ui::Line` is one row written at columns the caller picks, which is what keeps the numbers under
each other. It is a fixed row rather than a `Widgets::Label` because the layout squeezes a label to
nothing before it squeezes a row of fixed height, and a heading that vanishes under pressure leaves
a rule over a list of nothing in particular.

An empty equipment slot is drawn dimmed rather than left out, so a person learns which row the
weapon is on instead of reading the labels. The pack is shut to begin with, because it is ten rows
and the readouts under it want them.

`CharacterPane#fit` decides what to show in the rows it is given, in the order a person would give
things up: an open pack shuts, then the empty slots go, then the scores, then the pack heading,
then the equipment. The level and the bars never go. At the shortest terminal the game runs in, the
three readouts still keep a heading, a rule and one row each.

### Pointing at the sidebar

`Ui::Line` takes the pointer. A row says what it is about when the pointer crosses it, and
`Ui::Play#pointed` decides what to do with that once the event has been through the whole tree. A
press is claimed so that a click on the sidebar is not also a click on the map; the pointer moving
is not claimed, because whatever tracks where the pointer is has to hear about every report.

`Ui::Tooltip` hangs to the left of the row, over the map, so a person reading it can still see the
row they are pointing at. It takes neither the keyboard nor the pointer: a pointer that crossed it
could never reach the row under it, and the two would take turns. `Ui::Detail` writes what goes in
it — the slot written out, the whole name, and what the character knows about the item. An
unidentified potion is named by its color and nothing is said about what drinking it would do.

The triangle on the pack heading opens and shuts the pack when it is pressed.

### Pointing at a menu

Every menu that lists carried items hangs the same box off the row the highlight is on: `i`, `d`,
`w`, `W`, `T`, `q`, `r`, `z`, `a`, `,`, the second question a scroll of identify asks, and the
menu on an inventory letter, where the box is about the one item the menu acts on. The box
is up the moment the menu is, because the highlight is always on a row. The arrows move it and so
does the pointer crossing a row, so a person reading the list with either one reads the same thing.

`Widgets::Menu::Content` works out which row the pointer is on from how far down the list the
report landed, because a menu row is not a widget and there is nothing under the pointer to ask. A
wheel notch reports as well as a keystroke does: the row did not change but where it is on the
screen did, and the box has to follow it.

The box is painted a layer above a dialog. A box under the menu it belongs to would be covered by
the menu, and dimmed by the wash the menu puts over everything painted below it.

It is sized when the layout asks rather than when it goes up. Where it may sit depends on where the
row it hangs off ends up, and a menu that has only just opened has not been laid out yet. A menu
with a box beside it also leaves twenty columns clear on each side rather than ten, so that there
is somewhere for the box to go on an eighty column terminal. A wide screen never reaches that: the
menu is as wide as its rows and no wider.

## How a creature comes at you

### The angle it comes from

`Descent#toward` used to take the first neighbor, in the order the directions happen to be
declared, that was nearer the goal than the square the creature stood on. A diagonal step costs what
a straight one does, so three or more neighbors are usually the same distance nearer and the
declaration order decided between them. That gave a creature a diagonal leg followed by a straight
one: the same number of turns as a line, and it read as a creature walking at forty-five degrees to
wherever it was going.

`Descent#downhill` now answers every neighbor that is as near as any is, and `Descent.nearest`
picks between them by which one heads most nearly along the line from the creature to the goal.
`Line.step` gives that line, which is Bresenham and is the line an arrow and a thrown dagger already
follow. The diagonal steps are spread along the way instead of taken at one end, so a creature
crosses the ground the way a missile does.

A species that does not path had the same fault for a different reason: it stepped by the sign of
the difference, which is a pure diagonal until one axis lines up. `Pursuit.straight` walks the line
instead.

### The way the character walks

A route the character walks has the same trouble from the other end. `Route.over` used to walk down
the flood from the goal and take whichever neighbor came first. Many routes are the same length, so
that one stepped diagonally, then straight, then diagonally again. It read as the character weaving
round something that was not there.

`Route.sighted` comes first. When the character can see the goal and the line to it is clear, the
route is `Line.between` the two. A line is as short as any route, because it steps once a square
and never backs away on either axis. A square along it that is not remembered counts as clear,
because the line of sight to the goal crossed it, which is what `Route.guessed` says too.

Otherwise `Route.over` searches the squares that lie on some shortest route, outward from the
character a step at a time. It keeps the route that changes direction the fewest times, then the
one that strays least from the straight line between the two ends, then whichever direction
`Direction` names first. A route round a wall bends once at the wall and runs straight after.

None of this touches a creature. `Descent#toward` and the bands that walk it are as they were, and
so are the rules of the game: a diagonal step costs what a straight one does and a route is as long
as it was.

### Putting a foot wrong

`Species#clumsiness` is how often a creature steps somewhere other than the best square, as a
percentage. It falls as intelligence rises: a slime blunders 15 percent of its steps, a goblin 11
and an orc 8. `Game#stumbles?` rolls it on a `wander` stream of its own with its own counter, so how
many creatures are on the floor and how often they trip changes nothing about what a swing rolls.
`Pursuit` rolls nothing; `Snapshot#stumble` arrives already decided.

A creature putting a foot wrong steps sideways rather than nearer, so what it is chasing gains a
square. `Descent#sideways` answers the neighbors that are neither nearer nor further. There are
none of those in a corridor, and a creature in one walks on properly: nothing is shaken off in a
corridor. A species that does not path has no map to step sideways on and loses the turn instead.

Over forty steps of running away across open ground, that opens a gap of about five squares from a
goblin and four from an orc. That is what makes breaking the line of sight possible in the first
place.

A creature already beside the character still swings. What is being modeled is finding the way, not
fighting.

### Whether it gives up

`Species#persistence` is how many turns a creature goes on looking after it has lost the character:
slime 4, goblin 6, orc 30. `Game#patience` takes the most persistent member of the band, and
`Game::PATIENCE` is only what is left for a band with nobody on the floor to ask.

This is not read off intelligence. Three points of intelligence separate a goblin from an orc and
five times as much patience separates them as well; neither number follows from the other. A goblin
is quick and scatterbrained and gives up; an orc keeps its footing and will not let go. Persistence
is what decides whether a person can run away, and an orc follows a cold trail five times as long as
a goblin.

## Where the camera lets the character get to

The character walks about a box in the middle of the window and the camera holds still. The camera
moves once they reach the edge of that box, and stops once it has run out of floor to scroll onto,
so a character in a corner of the floor stands in a corner of the window. How much blank there is
beyond the edge of the floor is one of the things a roguelike leaks about where you are.

`MapPane#box` is a percentage of the window on each axis rather than a count of cells, and starts
at 50. `MapPane#margin` turns it into the cells kept clear on one side, which is half of whatever
the box leaves over. In a 95 by 35 map pane that is 24 columns and 9 rows, so the character crosses
23 squares from the middle before the camera moves.

A count of cells cannot do this job, and the six cells it used to be were the bug. Six cells is
most of the height of a short terminal and a sliver of a tall one, so the same number gave two
windows two different games; on a wide terminal the character reached the edge of the window before
anything scrolled.

`CellGrid#reveal` therefore takes a margin per axis. A window is much wider than it is tall and a
cell is about twice as tall as it is wide, so the two axes never want the same count. A margin at
least half its axis leaves no position that satisfies it, and that axis centers instead.

The examine cursor is followed the same way. Reading the map from the keyboard wants the same
context around the cursor that walking wants around the character.

### After a teleport or a staircase

A teleport puts the character somewhere the camera is not looking. Following them with the dead
zone would leave them at the edge of the box, and jumping there leaves the person hunting for where
they went. So the camera pans instead, to the corner `MapPane#center_on` would pick. The edges of
the floor stop it the same way.

* **Path** — The straight line from the old corner to the new one, over `MapPane::PAN_FRAMES`
  (eight) frames of `Play::PAN` (30 ms). `MapPane.eased` gives each frame a cubic ease-out, so the
  camera slows as it arrives, and the last frame lands on the target exactly.
* **Clock** — Each frame arms the next through `App#after`, the path the flames tick on. An
  application with no clock arms nothing, so a spec with no clock and a run under `--no-flicker`
  both put the camera there at once. A spec with `Playing.open clock: true` steps it with `#tick`.
* **Keys** — `Play#hurry` is a second `Interrupt` that holds the keyboard during the pan. A key
  ends the pan, lets go, and is dispatched again, so it does what it would have done. A `--More--`
  the teleport line raised takes that key, as it does with no pan.
* **Trigger** — `Play#refresh` looks for `Event::Teleported` among the events of the last action,
  once per event. The replay viewer skips its dead-zone follow for that action, so the pan starts
  from where the camera was.
* **Layers** — `Interrupt#let_go` takes off its own focus layer wherever it sits in the stack. A
  layer pushed over it since stays where it is.

A staircase is the other way the character lands somewhere the camera is not looking. The new floor
is another map, often of another size, so there is no line to pan along. `Play#refresh` notices
that the floor it shows is not the character's, swaps it, and centers the camera on the character
before the frame is drawn. `MapPane#floor=` alone leaves the camera at the top left corner.

Nothing in the game reads the camera. Neither change touches a roll, a save or a recording.

## Saved characters

One character is one file, under `$XDG_STATE_HOME/roguelike` when that variable is set and
absolute, and `~/.local/state/roguelike` when it is not. There are three directories under it:
`saves/` holds the characters still being played, `deaths/` the ones who died, and `wins/` the ones
who came out alive. `--saves` prints all three, and whatever is in them.

### What a file holds

The whole `Game` as pretty-printed JSON, under a header naming the character, the build that wrote
it, when it was written, and how far they had got. The header comes first in the file, so `head` on
one says whose it is without reading the rest. One floor is about 270 kilobytes.

Nothing in the file is checked and nothing in it is a secret. A person who wants to edit their
character opens the file and edits it.

Three other ways of saving were weighed. A seed with the list of commands replayed against it makes
a file of a few kilobytes, but every change to a roll, a probability, a domain name or the monster
AI invalidates every save, and this repository changes those numbers constantly. It also costs
about 1.4 milliseconds a turn to load, so the load gets slower the further a run gets. A checkpoint
with the commands since it bounds that cost but inherits the same skew, and buys nothing, because
reading a whole game is already about 1.3 milliseconds. A command log written beside the state file
is still worth having later, for a replay viewer and for running the trial harness over real games
rather than bot games; it is not built.

### When it is written

On the way down a staircase, on the way out of the dungeon, when the run ends, when the person
quits, and every 500 turns. Not on every turn: writing costs about a millisecond and a whole file,
and a turn is worth less than that.

A run that is over is written and then retired: the file moves out of `saves/` and takes the time
it ended with it, so `Sparky.json` becomes `Sparky-20260915-234500.json`. One name can end many
times and every ending is kept; a second ending in the same second takes a count as well.

`Save::Store#ended` says which directory it goes to. A character who died goes among the deaths.
Everyone else goes among the wins: a character who climbed down and out won, and one who climbed
back out the way they came in is alive, which is the thing the two directories tell apart.

The name is free once that happens. A person whose character died starts again under the same name,
and the run that ended is still on disk for them to read. Leaving a finished run in `saves/` would
hold a name nobody can play and offer a game that opens on its own ending screen.

A run that ends on a staircase reaches `#keep` twice, once from the command that ended it and once
from the screen that reports it. `Ui::Play` writes it out once, or two endings would be on disk for
one death.

The file is written beside itself and renamed over the old one, so a crash partway through leaves
the last good save where it was rather than half of a new one. A store that will not take the file
says so in the log and the run goes on. Losing the turn a person is playing because a disk is full
is worse than losing the save.

`Ui::Play` holds a `Save::Store` or holds none. A store is the three directories rather than one of
them, so `Save::Store.under` is what builds one. A spec drives one on a temporary directory, so
nothing a spec does can reach a person's own saved characters. `--no-save` plays without one.

### Every 500 turns

`Ui::Play#refresh` writes the run once `AUTOSAVE_EVERY` turns have passed since the last save of any
kind. `#keep` sets the clock back, so a staircase save at turn 480 puts the next one at turn 980.
A crash, a closed window or a kill then loses about 500 turns at most, and the next load rewinds
the replay log by no more than that.

The save says nothing, so a walk or a rest goes on through it. A line in the log would stop
either one. A rest takes its turns in batches, so the save lands on the first refresh at or past
the mark. A run that is over is retired by the ending screen and is never written here. A recorded
run being watched is never written. A run with no store writes nothing.

The save writes a pause into the replay log, as every save does. The save names that pause, and a
load carries the log on from it through `Save::Held#carried`.

#### Decisions

* **Not uploaded.** `Save::Store#write` takes `send: false`, and no parcel is packed. A parcel
  holds the whole log and a save, and one every 500 turns would fill the outbox with copies of the
  same run. The pause still takes a number, so the uploaded parcels of one run can skip numbers.
  The server takes the highest number. An unsent pause leaves the log marked as acted, so a process
  that ends before the next action still writes a footer and packs a parcel.
* **Turns, not wall time.** A turn count gives the same saves on every replay of a run, and a spec
  can drive it without a clock. A person away from the keyboard takes no turns and loses nothing.
* **A pause costs a fingerprint.** It is the same code path as a staircase save. In a release
  build, a one-floor run at turn 3116 with a 305 KiB save takes 0.84 ms for the pause and 2.63 ms
  for the whole write.

### The name

`Player#name` is what the character is called, as it was typed. The file is named after
`Save.slug` of it: a letter, a digit, a dash, an underscore and a dot survive, every other
character becomes one dash, and a run of dashes becomes one. Letters keep their case and keep their
accents, so `Gúnther the 👹` is kept in the file and the file is called `Gúnther-the.json`.

This is not about what a filesystem allows, which is almost anything. It is about a name a person
can type at a shell without quoting it, and one that cannot be mistaken for a path.

Two names can therefore make one file name. A name whose save belongs to somebody else is refused,
and the question goes back up saying who is in the way, so a person who meant to carry that
character on can see how their name is spelled. Nobody types a new character's name expecting to
lose an old character. A file that will not parse counts as taken as well: a file nobody can read
is still a file a new run must not write over. A name with nothing usable in it is refused the same
way.

Only `saves/` is consulted. An ended character holds no name.

### Asking who is playing

The title screen lists whatever is in the store, so a person can see which names are taken before
they answer. `p` then asks the name through `Widgets::Entry`, a modal box with one line typed into
it. The character's own name carries them on, and the floor that was dug for the run is thrown
away. Any other name starts that run under that name, and writes it at once, so a character
exists from the moment they are named. `Escape` puts the title screen back: a person who is not
sure what to type has not decided to play.

`--character NAME` answers both screens from the command line.

`Ui::Play#resume` swaps one game for another. Everything drawn is built from the game on each
refresh, so no pane is rebuilt; what is reset is the state belonging to no game, which is a command
waiting for a direction, a shot being aimed, and whether the screen a run ends with has been put up.

### The first row of the sidebar

`Sparky             Lv 1`. The name is written from the left and the level against the right edge,
through `Ui::Line#put_right`. A right piece is placed when the row is drawn, because where it lands
depends on how wide the row turned out. A left piece is cut one cell short of it and marked, so a
long name gives way to the level rather than pushing it off the row. A character nobody has named
yet reads as a dash.

## What a scroll of magic mapping tells you

The walls and the fountains, and nothing else. A square is written down when it is rock with
something walkable beside it, so the rooms and the corridors come through as outlines and their
floors stay unknown until somebody walks them. A fountain is written down too, so a thirsty
character knows where the water is and explore can walk to it. The stairs are never shown. A
blessed or a cursed scroll maps the same as any other.

It used to write down every square on the floor. That made a map that had been read
indistinguishable from a floor that had been walked, which is the one thing a map should not do.
The rock behind the walls is left out too: deep rock is not a wall, and writing it down would draw
the whole floor in one color.

## The rest of the scrolls

Six more, each doing three things depending on what has touched it.

### Treasure detection

Writes down where every pile of gold on the floor is. Blessed, it brings the lot to the
character's feet instead. Cursed, it ruins half of what it finds, leaving one coin of each ruined
pile behind and saying how much went; what survives is written down like the rest.

### Item detection

Writes down what is lying inside an oval round the character. The oval is `DETECTION_SPAN` of the
floor across and the same share of it down, so it reaches half that far from the character in each
direction. An oval rather than a circle, because a floor is wider than it is tall
and a circle on one reaches the top and bottom edges while leaving the sides alone. Blessed, it
reaches the whole floor. Cursed, it destroys `DETECTION_RUIN` of what it found, rounded up, so it
always destroys something.

Gold is left out. A scroll of treasure detection is what finds that, and a scroll that found both
would make one of the two pointless.

The list names what it destroyed first, in full, and marks it destroyed. A thing that no longer
exists has no secret left to keep. Naming it teaches nothing: `Lore` is not told, so the color
that kind comes in still means nothing for the rest of the run. `Lore#name` takes an `identified`
argument for exactly this. The rest are named as the character already knows them, nearest first —
nothing in the game has a price yet, so distance is what orders them.

### Darkness

Puts out every sconce, every burning item on the floor and everything the character is carrying
within `DARKNESS`, and takes the glow off those squares. Cursed, it destroys what it puts out
rather than dousing it, and takes the sconces off the walls; a blessing on a carried thing saves
it, and nothing saves what is lying on the floor, because a blessing holds a thing to its owner and
a thing on the floor has none.

Blessed, it survives being read `DARKNESS_KEPT` times in a hundred. It is the only scroll that
does. `Game#use` has already taken it out of the pack, so `#keep_scroll` puts it back.

### Blindness

Blinds the creature it is aimed at. Cursed, it blinds the reader for `BLINDING`. Blessed, it blinds
every creature in sight.

`Player#blinded` and `Monster#blinded` count the turns down, and `Game#blink` passes one of them
each turn. A blind character's `Game#sight` is `Vision.blind`, which holds their own square and
nothing else, so nothing is in line and nothing shows as a shape against a light behind it either.
A blind creature is skipped by `#noticing`, so its band never hears the character.

The character is told when their sight comes back. A creature is not: the character has no way to
tell one that is blind from one that is looking elsewhere.

### Minor teleport

Puts the character on a random square at least `TELEPORT_LEAST` away. Blessed, it puts them where
they said. Cursed, it puts them beside whatever on the floor is worth the most experience, or does
nothing at all when the floor is empty.

### Repair

Takes the damage out of one carried item, leaving it plain rather than better than plain. Mending
undoes wear; it does not make a smith out of the reader, so a masterwork piece is left as it is.

The list offered holds only what is damaged. A condition is written into an item's name, so that is
a list the character can already read off their own pack, and a scroll spent on something whole
would be spent on nothing.

Blessed, it mends everything carried and everything lying on the character's own square, which is
what `Game#within` already answers for a blessed scroll. Cursed, it breaks something whole instead,
picked from what a condition means anything on. A wand is left out of that: the only way a wand is
damaged at all is a cursed one cracking in the hand, and that crack is the way out of the curse.

A letter is mended or broken whole. A stack holds what looks alike, and one arrow of twelve going
dull is not something the character could point at.

### Reading and then aiming

A scroll of blindness and a blessed scroll of minor teleport both want a square, and neither
question can be asked before the scroll is read: what the scroll does depends on the blessing, and
reading it is how the character finds that out.

So `Game#start_aiming_read` spends the scroll and the turn, `Play` puts the targeting cursor up,
and `Game#aim_reading` does the rest with no second turn. It is the shape `#start_reading` and
`#finish_reading` already had for a scroll of blessing, and `Game` holds nothing between the two
calls either way.

Backing out of the aim does what the scroll does with nothing to aim at, which says so. The scroll
is spent whichever way it goes, and being told it found nothing beats losing it in silence.

## Gold underfoot

Stepping onto a square with gold on it puts the gold in the purse. `Game#arrived` does it, before
it describes what is left lying there, and the step onto the square is the turn. Gold is counted
rather than carried, so there is no pack to fill and no way for it to refuse.

Everything else on the square stays where it is and is still picked up with `,`.

A walk stops on the line this writes, the same as it stops on "You see a dagger here." Anything
written to the log stops a walk, and what is underfoot is what a walk is for noticing.

## Ammunition underfoot

The same, for what the readied quiver holds. An arrow fired at something and then walked past is
the whole reason for it.

Only what would sit under the quiver's own letter is taken, which `Item#looks_like?` decides. A `+1`
arrow beside a plain one reads differently in the pack, and taking it would move the quiver's letter
to a stack the character never asked for. A damaged one of the quiver's own arrows is the exception,
because it was a sound one when it was shot. It is taken, goes under a letter of its own, and the
quiver keeps what it holds.

A stack that might be the same as one in the pack is taken too. `Item#might_be?` decides. Kind,
enchantment, condition, light and size must match. An unknown blessing matches any blessing, and
two known blessings must be equal. So unknown arrows are taken beside known blessed ones, and known
blessed arrows beside unknown ones, because some of the unknown ones might be blessed. A known
curse on either side matches nothing. A kind that does not stack is never taken this way.
`Game#auto_takes` joins the two rules, and an explore walks to what either one would take.

Each item taken is one turn, the same as `,`. `Game#step` spends the turn for the move, then takes
one entry a turn, then names what is left. The entries are chosen when the step arrives, so what
one pickup brings into the pack does not widen what the next takes. `@assailed` counts attacks on
the character, hit or miss. The step reads it before it moves, and a pickup is skipped once it has
changed. An attack during the move leaves the whole pile, and an attack during a pickup leaves the
rest. The stop writes no line of its own. The attack line is the news, and it already stops a
walk. A teleport landing takes nothing, because it happens partway through another action.

A replay recorded before this rule stops verifying at its first automatic pickup, because the
step now takes more than one turn there.

## Reading the messages again

The log pane is four rows. Three things now keep a message from going past unread.

`Widgets::Pager` holds at a page boundary and writes `--More--` on the last row, which it already
did. A turn that says twelve things shows three at a time and takes any key for the next page.

`MessageLog` keeps 200 lines and drops the oldest as each new one arrives, so a long run's log
stops growing. `Pager#show` finds where the last source it was shown starts in the new one, and
moves the read mark back by the wrapped lines that fell off the front. Counting unread lines by the
log's size alone would find none once the log was full, and nothing would hold again for the rest
of the run.

The wheel scrolls the pane back over what has already been read. `Pager` is a `Scrolls` now, so the
notch is the one the rest of the widgets answer, and `#back` is how many lines above the newest the
window sits. A held page is not scrolled: what is showing then has not been read, and moving it is
how a line goes unread. A notch down while it holds shows the next page, because that is what the
marker is asking for.

The window goes back to the newest line when a line arrives, and when the turn moves on. A pane left
where it was scrolled to would quietly go stale, and a character who has walked three squares is not
reading about the room they left.

`Ctrl+P` puts every message of the run in a box. It is `Ui::HistoryPane`, a `VirtualList` over the
log wrapped to the box, opened on the newest message and scrolled with the arrows, `jk`, the page
keys, the space bar, `Home`, `End` and the wheel. `Escape`, `q` and `Ctrl+P` close it. The lines are
wrapped rather than cut: a message longer than the box is a message with its end missing.

The box is filled from the log each time it opens, so it holds no copy of anything between one
opening and the next.

## The title screen

It is a menu. The first row starts a new character, which is what `Enter` takes. Every row after it
is a saved character to carry on, most recently played first, which is the order `Store#characters`
already answers in. The last row leaves, and so does `Escape`.

The two ends keep their keys whatever is in the store: `a` starts a new character and `Q` leaves.
The saves take the letters left over, so a store with thirty characters in it still has a row that
leaves.

Picking a save carries it on. A name is picked rather than typed, so somebody coming back to a
character no longer has to spell it the way they spelled it the first time.

The seed and the version go in the menu's title, because that is what a bug report needs and the
title screen is where somebody reads it. `Menu::TITLE_SLACK` keeps the box two cells wider than its
own title, which it did not before: a box sized to its title exactly had the last letter of it cut
by the border corner.

The options screen sits between the saves and "what's new", on `o`, and closing it puts the menu
back.

## The options screen

`o` on the title screen and `O` during play open it. It is an `Overlay` over the whole screen, the
way `Menu` is, modal and dimming what is behind it, and it holds a `Form` built from
`Options::SETTINGS`, one section per heading in the order the settings are listed. The screen
reads the table and names no property, so a new preference is one property and one `Setting`.

Every change applies as it is made, and there is no OK or Cancel. The screen sets the value on
`Options.current`, writes `options.json`, and hands the options to `Play#on_options`, which
`Session` points at `Options#apply`. Motion, flicker, bar color and the mouse change at once. The
update check and sending runs are read at start, so a change to either takes effect on the next
launch. The name goes to `tester.json` through `Options.rename`, which keeps the tester id. A key a
flag set for this run carries a note naming the flag, and changing it on the screen makes it the
person's own, so the file keeps it. Nothing on the screen is game state. It spends no turn and
writes nothing to the replay log.

`j` `k` `h` `l` are bound on the screen and do what the arrows do. A keymap answers before a
widget's own handler, so each of those actions asks `Form#type` first, and a row that takes the key
as text gets it instead. `?` and `F1` show the screen's own keys, from `Keys.options_screen`.

### The theme editor

"Color theme" is an action row at the end of the Display section. It opens `ThemeEditor`, a
second modal overlay over the options screen, which stays up underneath and gets the keyboard back
on `Escape`. The editor holds a `Preview` drawn from `Palette` on every frame, and under it a
`Form` with one section per `Theme::ENTRIES` group and one color row per entry. A change sets the
color with `Theme#with`, writes `theme.json` under the options screen's state directory, runs
`Palette.rebuild`, and calls `Play#retheme`. `r` puts the row's color back to `Theme::DEFAULT`.
The reset row asks through `Play#ask` before it puts every color back.

Most of the screen reads `Palette` as it draws, but a few pieces copy a style or a color when they
are built. `Play#retheme` hands each of them the new one: the focus ring's tint, the info panel's
section headers, the character pane's bars, the marks on the Seen row the pointer is on, the map's
ground, which also drops its kept idle frames, the menu's pointer and disabled styles, the log's
new message and badge styles, and the replay banner. It then redraws.

`Session` sets `Play#color_depth` to `Indexed256`
on a terminal without `TrueColor`, and the picker then offers only the palette. The theme stores
the `Rgb` of the index chosen, through `ThemeEditor.stored`.

## Blessings and curses

A blessing is hidden on each item until the character finds out. There are now three ways they do:
a scroll of identify names one, a scroll of blessing or of remove curse marks what it finds, and
carrying a thing long enough is its own answer.

### A letter holds a list

`Inventory` holds an ordered list under each letter rather than one item. Which letter a thing goes
under is `Item#looks_like?`, which compares only what the character can see: the kind, the `+N`, the
condition, whether it is alight, and the blessing once they know it. Twelve arrows and three more
that differ only in a hidden curse are one row reading "15 arrows".

Inside the letter the items stay apart, decided by `Item#stacks_with?`, which compares the hidden
blessing as well. The list is in the order it was picked up and everything that takes one item takes
the first, so a quiver empties its oldest arrows first.

The letter splits the moment the character works one of them out. What they noticed moves to a
letter of its own. With every letter taken there is nowhere for it to go, so what it was sitting
with goes on the floor and what they noticed keeps the letter.

This replaced a rule that compared the hidden blessing when handing out letters. Two arrows that
differed in a curse took two letters under it, which told the player something differed without
telling them what.

### Piles that become alike

Learning a blessing can make a pile match one it was kept apart from. Known-blessed arrows under
`a` and hidden-blessed arrows under `b` are two letters until the hidden blessing is learned, and
`Inventory#add` only looks for a match at pickup.

`Inventory#restack` puts together every pair that now passes `Item#stacks_with?` and answers the
merges made. The pile that is readied keeps its letter and its id, so no slot has to move. With
neither readied, the earlier letter keeps both. Two readied piles stay apart. `Item#merge` keeps the
id of the pile that stays, the same as a pickup, and `Event::Restacked` lists the ids kept and the
ids that went.

`Game#perform` is the one caller. It compares `Inventory#signature` before and after the action and
restacks when it changed, so identify, blessing, remove curse, a wand cracking and `handle_items`
are all covered without each one calling it. A save holding two such piles keeps them until the
first action that changes the signature. Nothing rolls. A turn that merges anything writes "You
organize your pack more efficiently." once.

### Handling

`Handling` holds four numbers. A turn in a slot is worth 3 and a turn merely carried is worth 1.
Nothing is noticed below 10, and the roll past that is set so the average at which it is noticed is
100. The roll is geometric, so the median is about 72. A worn item is worked out in about 34 turns
and a carried one in about 100.

`Game#handle_items` runs on every turn, on a stream of its own named by `#handled`, so learning that
a sword is cursed does not shift what the next swing rolls. The rolls are collected before any of
them is acted on, because acting on one moves items about.

### What the character says when they work it out

A line is written for a curse and a line is written for a blessing. Nothing else is written.

```text
You realize that an iron spike is cursed!
You realize that 3 iron spikes are blessed!
```

Working out that something is uncursed writes nothing. Almost everything a character carries is
uncursed, and a line for each of them fills the message pane, holds a page behind `--More--` and
stops every walk, because anything written to the log stops one. The item still moves to a letter of
its own, so the pack is where an uncursed item is read.

The verb agrees with the count. A stack of three takes "are" and a single spike takes "is". The
name leaves the blessing word out, because the blessing is already in the sentence. `Lore#name`
takes a `blessing` argument for that. False leaves the word out however much the character knows.

`Game.worked_out` answers the line, or `nil` for an item that turned out to be uncursed.

The character's own kit is known from turn zero. `Game.outfit` marks the short sword, the leather
armor, the torch and the spikes as blessing-known, so none of them waits on a handling roll.
Somebody has owned their own gear long enough to be sure of it. A handling roll on a sword the
character arrived with teaches the player nothing.

### What a blessing does to a weapon

`Item#aim` is what an item adds to a swing or a shot landing: the enchantment, the condition, and
`BLESSED_AIM` for a blessing. `Player#to_hit`, `#to_shoot` and `#to_throw` all read it, so a
blessed bow and a blessed arrow each count.

It adds nothing to the damage. `Item#damage` reads the enchantment and the condition and stops
there, so a blessed sword reads as a plain one in the detail pane and lands more often than one.
Nothing shows a to-hit number anywhere, so the bonus is invisible by construction rather than by
being hidden.

`BLESSED_ENCHANTMENTS` leans harder than it did: 85 out of 100 blessed weapons carry a plus, for a
mean of +1.37 against +0.18 on one nobody has touched. A blessing found on the floor is therefore
worth about a point and a half; a blessing put on with a scroll is worth the one point of aim.

### A curse holds what is in a slot

`Item#sticks?` says only that an item is cursed. Whether it can be let go of is `Game`'s to decide,
and the rule is that a curse holds what is in a slot and nothing else. A cursed spike, potion,
scroll, wand or torch drops at will. A cursed sword in the hand does not.

This replaced a rule that read the item's class. The two give the same answer for everything that
can be readied, and the slot rule also covers a wand, which gets into a hand only through a curse.

### What a curse does to a thing that is used

`Blessing#potency` is a percentage: cursed 50, uncursed 100, blessed 200. A cursed potion of healing
puts back half and a blessed one puts back double. The item still works. Using it reveals its
blessing, because what it did gives that away. An uncursed one has nothing to give away and stays
unmarked.

### A cursed wand takes your hand

Zapping a cursed wand works at full strength, and then the wand puts itself in the weapon hand. It
takes the hand that holds a bow when a curse has the weapon hand already, and with both held the zap
is refused before it spends a charge or a turn. Whatever it displaces goes back to being carried.

While it is in the hand it cannot be taken off, dropped or thrown, and swinging it hits like a fist:
`Player#damage` and `#to_hit` treat anything with no dice of its own as bare hands. A wand in the
ranged slot stops the character shooting, which `#cannot_fire` and `#firing_reach` both check for.

There are two ways out. The last charge uncurses it. Each swing has `BRITTLE` in a hundred of
cracking it, and a cracked wand is dormant: it does nothing, holds nothing, and comes off.

`w` needs no change to keep a wand out of the hand by any other route. `Slot.for` already puts a
wand in no slot, so `Play#wield` never offers one.

### The two scrolls

| | cursed | uncursed | blessed |
|---|---|---|---|
| **blessing** | blesses one item it picks itself | marks every blessed and cursed item in the pack; blesses the chosen item | marks them in the pack and on the square; blesses all of them |
| **remove curse** | uncurses one item it picks itself | marks every cursed item in the pack; uncurses the chosen item | marks them in the pack and on the square; uncurses all of them |

A cursed scroll helps rather than harms, and aims badly. Three times in four it draws from the items
it could change. The fourth time, set by `STRAY`, it draws from everything carried and often lands
on something it does nothing to. A cursed scroll of remove curse over a pack with nothing cursed
always reads "to no effect".

A blessed scroll of blessing is what an uncursed one makes of a second scroll of blessing. Two of
them are worth more than one read twice.

### Reading in two halves

The marks are half of what a scroll of blessing does, and picking without them is picking blind. So
`Play` reads the scroll in two calls. `Game#start_reading` uses the scroll up, makes the marks and
spends the turn. `Play` redraws, puts the question up, and calls `Game#finish_reading`.

`Game` holds nothing between the two, so a game saved while the question is up has spent the scroll
and the turn and given up what the second half would have done. Backing out of the question does the
same, and asks first so it is never done by accident.

A scroll of identify stays one call. Its choice needs no marks, and taking a scroll off somebody who
changed their mind would be worse.

### What a scroll of identify learns

A scroll of identify learns an item's kind and its blessing. A known kind shows the enchantment, so
there is no separate enchantment to learn yet. `Game#unlearned` says which of the two is left on an
item, and `Game#identifiable` lists the carried items with either one left. The scroll's own letter
is not on the list. Another scroll of the same kind is offered only for its blessing, because
reading this one names the kind.

The blessing on the scroll decides what it does, the way it does for a scroll of blessing.

| Blessing | What it does |
| --- | --- |
| Uncursed | `Play` asks which listed item, and each row says what is left to learn |
| Blessed | Names every carried item, with one line counting the letters |
| Cursed | Picks its own target, from everything carried one time in four |

When nothing on the list is left, the scroll is refused before it is read. It stays in the pack and
no turn is spent. The refusal does not depend on the blessing on the scroll. The character cannot
see that blessing, so a refusal that depended on it would give it away. `Game#legal` offers no
read of such a scroll. Backing out of the menu leaves the scroll unread.

The question still goes up before the scroll is read, so the menu tells the player what an unknown
scroll is before the read does. Moving it after the read is the same change `Play#bless_with` made
for a scroll of blessing.

## Spikes

An iron spike is a carryable item. It is the first member of `ItemClass::Tool`, which is the class
for a thing used on something else rather than worn, drunk or swung. A tool takes no `+N`, hides
nothing behind an appearance, and `Slot.for` puts it in no slot. Spikes stack, because one spike is
the same as another, so three of them are one inventory entry rather than three letters.

Nothing drives one under a door yet. That verb arrives with bracing and with creatures that open
doors, which are listed below as three entries that have to land together.

Two keys drive a spike now. `a` lists one row for each shut, unspiked door beside the character.
`c` on a shut door asks "Spike the door?" with `n` as the default, and a yes sends the same
`Action::Apply` the `a` row sends, so a replay holds the same action either way. `c` never spikes
without the question. A door with a spike in it already is said so and left alone. Shut doors count
as answers to `c` only while the character carries a spike, so `c` with no spike still says there
is nothing to close.

Driving a spike costs `Costs::SPIKE`, half a turn. A person can shut a door on something chasing
them and spike it before it arrives. Pulling a spike out is part of opening the door and costs what
opening costs.

The character starts with three. A floor hands them out at a weight of 7 against a table totaling
460, which is 1.5 out of every 100 items it scatters, in stacks of two to four. At that rate a
person who had to find one before learning what it is for would mostly never find one.

## Clicking a menu row

The pointer crossing a row already moves the highlight. A button going down on a row now picks it,
which does what typing that row's letter does. `Menu::Content#handle` moves the highlight first and
then runs `on_click`, which the menu wires to `pick_highlighted`, so the two paths end in the same
place and a row that cannot be picked is left alone by both.

Only the left button, and only the press. A release is not a second answer to a press, and a press
that lands past the last row is not a row. A press that picks is claimed; a bare motion report is
not, because whatever is tracking where the pointer is has to hear about every one of those.

## The menu on an inventory letter

A letter pressed in the inventory puts up what can be done with that item. The rows are fixed, in
this order, and each key is the key that does the same thing from the map:

| Key | Does | Applies when |
|---|---|---|
| `w` | Wield or wear | The item has a slot and is not in it |
| `T` | Take off | The item is in a slot |
| `q` | Drink | A potion |
| `r` | Read | A scroll |
| `z` | Zap | A wand |
| `a` | Apply | `Game#appliable` has a target for the item's letter |
| `t` | Throw | Always |
| `d` | Drop | Always |

There is no row to inspect the item, because the box beside the menu already describes it. There
is no row to identify it, because a scroll of identify does that and is read from its own row.

A row that does not apply is dimmed and unbound, so its key and a click on it do nothing. Every row
keeps its place, so a person learns where `drink` is rather than reading the list each time. The
dimmed rows are drawn in `Palette::FAINT` rather than the terminal's faint attribute, whose
contrast depends on the terminal.

Each row runs the second half of its key's command: what that key does once its own menu has been
answered with the item's letter. `Play#wield_at`, `#quaff_at`, `#read_at` and the rest are those
halves, and both paths call them. A recorded run therefore holds the same actions whichever way the
person went, and the replay format does not change. Reading still checks `Game#cannot_read`
first, the way `r` does, and an item with two targets to apply asks which, the way `a` does.

`Escape` goes back to the inventory, on the page the letter was pressed on. A click on a pack row
in the sidebar puts up the same menu, and `Escape` from that goes back to the map. A recorded run
answers no such click, because it takes no actions but its own.

### Pages by class of item

The inventory is a `Widgets::Menu` with pages. The first page holds everything. The others hold
one class each, in the order of `Play::PACK_CLASSES`: weapons, armor, amulets, potions, scrolls,
wands, tools and treasure. Lights and spikes share the tools page, because both are applied. Every
item keeps its own letter on every page, and only the letters on the page showing are bound.

The inventory always has all nine pages, so the names along the top never move. An empty pack
still opens it. An empty page shows one dimmed row that says "nothing". The box is sized for the
longest page, and a blank box that size reads as a fault in the drawing. The row is unbound, so
`Enter` on it does nothing.

Every other menu of carried items has the same pages, built from the items that menu offers: drop,
wield or wear, take off, drink, read, zap, throw, the scroll of identify and the scroll of repair,
and the target of a blessing or of remove curse. These menus have a page only for a class among
their rows. A menu whose rows are all one class has no pages at all, because the page of that class
would hold the same rows as the first page. `Play#choose` with carried entries builds them, so a
caller that filters the pack gets pages without asking. A caller can pass a note for each item,
such as "(blessing unknown)", and the row ends with it on every page. The take off menu numbers
its rows by slot rather than by letter, and has pages all the same. Pick up lists the floor and
apply lists targets that include wall sconces, so neither has pages.

Each menu opens on the page it was left on, by its title, for as long as the run is being played.
A page the menu does not have this time opens it on the first page. The rows are built once for
every page, so the names line up the same way on each.

Pages change which rows are shown and nothing else. A letter answers the same `on_choose` block it
did before, and that block performs the same action. A recorded run holds the same actions.

`Left` and `Right` turn the page, and go round at either end. A menu with pages gives up the
sideways scroll those keys do in other menus. The names are drawn in a row along the top of the
box, the page showing in brackets and bold, with an arrow at each end. A click on a name turns to
it, and a click on an arrow turns one page that way. The box is sized for the widest row and the
longest page, so it keeps its size as the pages turn. The row of names widens the box only as far
as leaves the detail box beside it the width its widest lines need, and `Play#tabs_room` holds the
arithmetic. A row of names wider than the box slides to keep the page showing in the middle, and
a name cut by either end is drawn as far as it fits. At 80 columns that shows the pages beside
the one showing. At 40 columns a long name fills the row, and only the arrows say there is more.
A menu with pages hangs from the top of the screen, `Widgets::Menu#row_margin` rows down, and its
list keeps the height of the longest page, so the title and the names stay put as the pages turn.

An open overlay pushes its bindings onto the focus stack when it goes up. Turning a page replaces
that copy as well as the menu's own, or the letters of the page before would still answer.

The help screen lists these keys under "in the inventory", and says the pages work in every list
of carried items. `Keys::Section` has notes for keys a
menu answers while it is up, which nothing binds globally.

## A name to start with

The name question offers one. `Names.roll` builds it from a syllable start, one or two vowel
groups, and an ending: "Kaeld", "Brizaend", "Shadioss". Nothing shorter than four letters is
offered, because three letters comes out an English word about as often as not. Nothing here holds
state, and it rolls on an `Rng` derived from the run's own seed, so `--seed N` twice offers the same
name twice.

`Names.free` rolls past a name the store already holds, because the question would otherwise refuse
its own offer.

A run that has ended offers the name it ended under, rather than a rolled one. A character who
died or won has had their file moved to `deaths/` or `wins/`, so the name is free again, and
somebody who answered "play again" usually wants the same name. It is offered once: a second
question rolls one, so a person who wanted a change can get past it. A name the store has taken
since is rolled past like any other.

`Session.open` carries it across the loop, because each run is a new `Play`.

The offer sits where the placeholder goes, dimmed, rather than on the line. A name on the line would
have to be deleted before a person could type their own, and most people have their own. `Enter` on
an empty line takes the offer. A question that comes back after a refusal comes back empty, with a
fresh offer.

## Time, speed and ticks

The clock runs in ticks. Every actor gains energy on every tick and every action costs energy.
`Pace::TICK` is 100, which is both what a normal actor gains in a tick and what a one-tick action
costs. `Pace` holds an actor's base speed and its banked energy, and `Player` and `Monster` each
carry one.

Energy rather than division. Dividing a cost by a speed rounds on every action and the error
accumulates, so "twenty percent slower" would stop being twenty percent over a long run. Leftover
energy carries to the next tick instead, and the ratio holds exactly however long the run is. An
actor at 80 takes 8000 actions in 10000 ticks, not 7998.

`Game#spend` is what a player action ends with. It takes the cost off the character and then runs
ticks until the character can act again. One action of theirs is followed by however many actions
everything else has earned in the meantime.

`Game#tick` counts the turn, banks energy, counts the timers down, and then lets every band look and
the awake ones act. `Game#creatures_act` skips a creature that has not banked a tick's worth, and
takes the cost off the ones that do act.

A creature whose band is asleep is held at one action's worth rather than banking. It acts on the
tick it wakes, which is what the order of `#tick` already gave it: a band that notices the character
on a tick swings on that tick. A band that slept for a hundred turns would otherwise wake with a
hundred actions in hand.

An actor is ready when it has banked `TICK` or more, and an action may cost more than that. A
three-tick action leaves the actor two ticks in debt and it pays that off before it acts again. So
an expensive action delays what comes after it rather than requiring a wait in front of it.

Speed is clamped to `Pace::LEAST`. An actor at no speed at all would never act again and the loop in
`#spend` would not end.

`Game#turn` counts ticks rather than player actions. With every actor at normal speed and every
action at one tick those are the same number, which is why nothing else had to change.
`Memory#turn`, sighting ages, `PATIENCE`, `FRESH`, `Species#persistence`, blindness and `Handling`
all keep the units they had. A save written before any of this loads with a pace at normal speed
and an action in hand.

### What each species is worth

| species | speed | actions per hundred of the character's |
| --- | --- | --- |
| character | 100 | 100 |
| goblin | 100 | 100 |
| orc | 95 | 95 |
| slime | 80 | 80 |

A slime can be walked away from. An orc gains a square every twenty turns on somebody who stops,
and a goblin holds whatever distance it has. Walking forty squares away from a creature three
squares behind leaves the slime thirty squares back, the orc four and the goblin three. The slime
loses sight of the character at four squares and gives up, which is `Species#persistence` doing its
own job on top of the speed.

`Game#creatures_act` sorts the awake creatures by square, north to south and west to east.
`Floor#walk` takes a creature out of the table and puts it back, so the order they were held in
followed what had moved rather than what was there. Two creatures never share a square, so the sort
is total.

Two hundred trial runs from seed 5000, at parity against these speeds:

| | parity | speeds |
| --- | --- | --- |
| died | 76% | 76% |
| turns until death, median | 98 | 102 |
| squares from start, median | 17 | 18 |
| killed by an orc | 51 | 42 |
| killed by a goblin | 96 | 104 |

The death rate does not move. `Trial::Bot` never retreats, so a bot that is faster than what is
chasing it walks into the next fight instead of the same one. Orc deaths fall by a fifth, and
goblin deaths rise by the same runs arriving somewhere else to die.

### What an action costs

`Costs` holds the table. Everything costs one tick but getting a suit of body armor on or off,
which costs three. A cap goes on in a turn and chain mail does not, so changing armor with
something in the room is a decision rather than a keystroke.

An action that costs three ticks leaves the character three ticks in debt, and `Game#spend` runs
three ticks to pay it off. Anything standing beside them swings three times. The character is ready
again when the loop stops, so the cost lands after the action rather than as a wait in front of it.

`Trial::Bot` never wears armor, so the trial report cannot see this change. Two hundred runs from
seed 5000 print what they printed for the species speeds.

### The three items that change a speed

A potion of haste adds `Pace::HASTE` to the drinker for `3d6+12` ticks. `Blessing#potency` scales
the duration the way it scales what a potion of healing puts back, so a cursed one lasts half as
long and a blessed one twice. A second draught runs the timer on rather than raising the speed
again: five potions are five times the time, not five times the speed.

A scroll of slow monster takes `Pace::SLOW` off for `4d6+20` ticks. A scroll of haste monster adds
`Pace::HASTE` for the same. Neither duration is scaled, because the blessing already decides who it
lands on.

| | slow monster | haste monster |
| --- | --- | --- |
| uncursed | the creature aimed at | the creature aimed at |
| blessed | every creature in sight | the reader |
| cursed | the reader | every creature in sight |

Both are read and then aimed, which is `Effect#aims_after?` and the path a scroll of blindness
already takes. `Game#target_needed?` needed nothing new: it asks for a square when the scroll is
uncursed and for none otherwise, which is what these two want.

The character is told when their own haste or slow runs out. A creature is not, the same way a
creature is not told about its blindness: the character cannot tell one that has slowed down from
one that is waiting for them.

A creature that has banked more than one action takes them all in the same tick.
`Game#creatures_act` loops while the creature is ready rather than acting once. `Game#tick` banks
energy last, after everything has acted, so nothing spends energy it earned on the tick it is
spending it in.

Two hundred trial runs from seed 5000, with the three kinds in the tables and without them:

| | without | with |
| --- | --- | --- |
| died | 76% | 77% |
| turns until death, median | 102 | 117 |
| squares from start, furthest | 76 | 151 |
| killed by a slime | 7 | 11 |

`Trial::Bot` drinks a potion when it is badly hurt and does not read what it is holding, so it
swallows a potion of haste in place of a heal and covers more ground before it dies. Some of the
rest is the tables having three more kinds in them, which moves what every roll after them lands on.

### Measuring what a speed is worth

`--trial-speed N` moves every species at `N` instead of its own speed. `--trial-cautious` plays
`Trial::Cautious`, which is `Trial::Bot` with one step in front of the swing: below `Bot::HURT` out
of a hundred hit points, with something beside it, it steps to whichever square takes it furthest
from that creature. The plain bot never retreats, so it takes the same beating whether it could
outwalk what is hitting it or not.

Two hundred runs from seed 5000, every species at one speed:

| every species at | died | turns until death, median |
| --- | --- | --- |
| 70 | 71% | 147 |
| 85 | 75% | 97 |
| 100 | 76% | 95 |
| 115 | 78% | 97 |
| 130 | 83% | 93 |

Above 85 the death rate rises about a point for every five points of speed. The shipped speeds come
out at 77%, between the 85 and the 100 rows, because a goblin is at 100 and goblins are most of
what is on a floor.

The same two hundred runs with the bot that backs away:

| | reckless | cautious |
| --- | --- | --- |
| died, shipped speeds | 77% | 79% |
| died, every species at 100 | 76% | 79% |
| turns until death, shipped | 117 | 106 |

Retreating does not pay. A goblin holds whatever distance it has, so backing away from one is
taking hits without giving any, and a goblin is forty-five out of every hundred creatures on a
floor. The speeds here only buy something against a slime, which is the least dangerous of the
three to begin with. Making the difference matter means slowing what is common rather than what is
rare, or giving the character a way to get faster, which is what the potion of haste is.

## Regeneration

`Player#rested` counts ticks since the last wound. `Player#hurt` sets it back to nothing, so a
character being hit once a turn never regenerates. `Game#regenerate` runs on every tick: past
`Game::REST` ticks of going unhurt, the character regenerates one hit point every
`Player#regeneration` ticks.

Regeneration starts ten turns after a wound whatever the character is made of, and the rate after
that comes from constitution. `Advancement.regeneration` is `REGENERATION` less
`REGENERATION_PER_POINT` for each point of the constitution modifier, with a floor of
`REGENERATION_LEAST`.

| constitution | ticks a hit point |
| --- | --- |
| 3 | 32 |
| 6 | 26 |
| 10 | 20 |
| 14 | 14 |
| 18 | 8 |

Constitution already decides how many hit points there are. This is the other half of the same
idea: a tough character has more hit points and regenerates them faster. At average constitution a
character at one hit point out of twelve regenerates to full in two hundred and twenty turns of
going unhurt, which is long enough that walking away from a fight is a decision rather than a free
heal.

It lives in `Advancement` beside the hit point table, because both are constitution turning into
health and neither rolls anything.

Nothing rolls attributes yet. Every character starts at ten across the board, so every character
regenerates a hit point every twenty ticks today, and the table above is waiting for a character
who is not average.

Regeneration writes nothing to the log. A line a turn saying the character is a little better would
fill the log, and anything written to the log stops a walk.

Only the character regenerates by this rule. A creature recovers one hit point every ten turns
whatever it is made of, which is what lets a creature that ran away come back. See "Creatures that
run".

Losing hit points stops a walk. Gaining one does not, or a character regenerating along a corridor
would stop every twenty steps for good news.

Two hundred trial runs from seed 5000, without regeneration and with it:

| | without | with |
| --- | --- | --- |
| died, the bot that never retreats | 77% | 76% |
| died, the bot that backs away | 79% | 77% |

It is worth more to the bot that retreats, which is what it is for. Scaling the rate by
constitution moves neither number, because every character the trial plays has a constitution of
ten.

## Pointing at a square

Two things ask the same question: where would the character walk to get there, and what does that
look like on the map.

### The route

`Route` floods outward from the character with `Descent`, over `Knowledge` rather than over the
floor. The flood runs once and every question is answered off it. A route to a square is read by
walking downhill from that square, which arrives at the character, and turning the list round.

A band of monsters floods toward what it is chasing. The character is the other way round: they
pick a square and want the squares between. One flood from the character answers any number of
picks, and the fallbacks below need the whole flood anyway.

`Route.chosen` tries three things in order.

1. Over what the character remembers. A square they have never seen is not walked through, and
   neither is a door they remember as shut.
2. Over that plus the squares a line of sight crossed. Light that reached the eye ran through those
   squares, so nothing solid stands in them. This is what reaches a lit room on the far side of a
   dark one: the room is seen and the dark ground between it and the character is not.
3. To whichever square the second flood reached that is nearest the pick. A route to somewhere
   unreachable walks as far as it can rather than refusing.

The inference is written into a copy of `Knowledge` and thrown away. What the character remembers
does not change because they worked out a route. A square on an inferred line is still unseen, and
the map still draws it blank.

The line stops one square short of what was seen. A field of view holds every wall its scan
reached, and a wall is not somewhere to walk. The square at the far end needs nothing from the
inference anyway: looking at it is what put it in `Knowledge`.

Symmetric shadowcasting and Bresenham's line disagree about a square that clips the corner of a
wall, so an inferred route can run into one. `Game#follow` checks each square as it steps onto it
and stops against the wall, which is what it does for a square something has walked onto since.

### Walking it

`Game#follow` is `Game#run` with a list of squares instead of a direction. Every step is a whole
turn, so a route is as dangerous as walking it a key at a time.

A doorway and a junction stop a walk. They do not stop a route: the person picked a square on the
far side of both, and a route that stopped at every door would be a key press a door. What stops a
route is what the person had not seen when they picked.

What is lying on the floor was reworked for both. A walk used to stop on any message, and walking
onto a square with a dagger on it writes one. `Game` now records which squares the character
remembered something lying on when the walk began, and `#told?` subtracts the lines about those
before it decides whether anything was said. The line is still written. Somebody who set a walk
going across a square with a dagger drawn on it is not surprised by the dagger, and somebody who
finds one that was not on their map is.

### On the screen

`Play` holds one `Pointing`: the square picked, the squares to walk, and the turn it was worked out
on. A turn passing drops it, because the floor it was worked out over has moved.

The first click on a square lights the way there. A second click on the same square walks it. A
click anywhere else lights the way to that square instead, so changing your mind costs one click
rather than two. A square the character knows nothing about is read out and no more.

A route drawn by a click also arms a timer through `App#after`, `Play::ROUTE_FADE` long. Another
click cancels it and arms a new one, and a walk cancels it. When it fires and the route is still
the one it was armed for, the route comes off. A route that `>` put up is not on a timer.

`>` and `<` away from a staircase do the same thing without a click. The staircase the character
remembers is lit up, and the way there with it when they know one. A staircase they have seen but
cannot yet reach is still marked: `Route.known` stops at the second try rather than settling for
somewhere near it.

The camera slides a cell at a time rather than jumping, on a timer armed through `App#after`, the
same clock the flames run on. A map that jumps leaves the person hunting for where they were. An
application with no clock finishes the slide at once, which is what a spec sees. The character
moving drops a slide in progress: the window is for them.

`Pager#hold` holds the newest page however few lines arrived, so `The stairs are here.` waits behind
`--More--` until a key is pressed. Nothing else in the game needs one line read before the next
thing happens, so this is the first caller. The key that lets that page go takes the route off the
map with it: reading the line is what the route was up for. `Pager#on_release` is what says so, and
it runs only for a hold somebody asked for. A page held because more lines arrived than fit is
nobody's question.

### One step at a time

A walk used to happen inside one key press. `Play` holds no terminal and cannot send a frame partway
through a handler, so the whole thing was drawn once at the end and the character appeared at the
far end of the corridor without having crossed it.

`Game::Walk` is a walk in progress: where it is going, how far it has got, what could be seen before
the last step, and which squares had something on them the character already knew about.
`Game#stride` takes one step of one. `Game#run` and `Game#follow` build a walk and stride it until
it stops, which is what a spec and the trial harness want and is what they always did. `Play`
strides it on a timer instead, held to the frame rate: the least time between two moves the person
did not make one key at a time. A run, an explore, a travel, a visit, a walk to a clicked square, a
walk to the stairs and an errand's walk all go through `Play#stride`, so one frame rate holds all
of them. `Play::FRAME_INTERVAL` is 60 ms, about sixteen moves a second, so a person can stop a walk
within a square or two of where they meant to. `Play#frame_interval` holds the value in use and
`Play#stride` reads it once a step. A value of zero holds nothing back, reads no clock and waits for
nothing.

The frame rate is measured on `Time.instant` from the moment each step begins. The next step waits
only for what is left of the interval after the step was worked out and drawn, so a dev build and a
release build show the same pace, and a build slower than the frame rate waits for nothing. Neither
it nor `HOLD` depends on the motion option. `HOLD` is a pause of another kind: 250 ms after an
explore step in place that wrote nothing, so a person can read what the step did. A rest has its own
timer, `BREATH`, between batches of rest turns.

`Ui::FrameRate` is the one switch for the frame rate. It is on by default. `--no-frame-rate` turns
it off, for a session nobody watches, such as one driven through a pty. `Playing.open` turns it off
for every spec unless the spec passes `frame_rate: true`, and `Play#clock` takes a clock the spec
moves by hand, so no spec sleeps. With it off, a walk reads no clock and waits on a timer of zero,
which still lets a key in between two steps. A bot drives `Game` and never reaches `Ui::Play`.

A key during a walk withdraws the timer for the next step, so no step is taken after the key is
read. A timer and a key travel the same input channel, and a withdrawn timer delivers nothing even
when it has already gone off. The step being taken when the key arrives is the last one.

A walk carries everything one step needs to know about the step before it, so nothing about a walk
is kept on the game and a walk abandoned part way leaves nothing behind.

`Ui::Interrupt` holds the keyboard while a walk is drawn. It is a widget with no cells that pushes a
focus scope rooted at itself, which is how `Pager` grabs the keyboard while it holds a page:
`Router` reads the top scope's keymap and the chain under it, and a scope rooted at a widget with
neither puts every binding the application has out of reach. Any key then reaches
`Interrupt#handle`, which stops the walk and does nothing else. A click does the same.

Both of those push onto one focus stack, and a stack is only unwound from the top, so only one of
them may have a scope up at a time. A walk whose steps write a line each would otherwise let the
pane hold part way through and leave the walk's own scope buried. `Pager#deferred` is what keeps
them apart: while it is set the pane holds nothing and counts nothing as read, so the lines pile up
unread and the hold happens when the walk is over and the person has the keyboard back.

## How well something is made out

Seeing a thing and knowing what it is are two different things, and until now the game treated them
as one. A spear at the far end of a lit hall was drawn as a spear and named "a cursed -2 spear", and
a creature the character could only make out as an outline against a torch behind it was drawn as a
shape and still called a goblin in every readout. `Regard` is the one answer both of those ask for.

`Regard` is a model type rather than a `Ui` one. How near somebody has to stand to read a label is a
rule of the game: it decides what the map draws, what the `Seen` list says, what the `Look` readout
says and what a tooltip says, and those four have to agree. A rule kept in the drawing code would be
four copies of it.

### The four members

`Regard::Nothing` is a thing the character has never laid eyes on. `Regard::Shape` is a size and no
more, which is what a creature showing against light behind it gives. `Regard::Kind` is what sort of
thing it is and nothing about which one: a spear, a scroll, a potion. `Regard::Everything` is what
standing over a thing gives.

The members run from least made out to most, so `Regard#at_least` can take the better of two looks
and `<` compares them. A member is never removed and never reordered: a save file holds the member
name.

### Eight squares

`Regards::READING` is eight. A torch throws light six squares, so a character carrying one makes a
thing out a step or two before they stand on it. A lit room is wider than eight squares across, so
the far side of one still holds things the character can see and cannot name, which is the point: a
room should be worth walking into. Eight is also what a goblin and an orc notice at, so a person
reads a label at about the range they are noticed at.

The constant lives in `Regards` rather than in the enum because an enum body cannot hold one: a name
with a number after it in one is a member of the enum. `Species` and `Kinds` are split the same way.
`Regards.of_item` is the rule itself, and it takes either a number of steps or two squares.

### What is remembered

`Memory` carries a `regard`, which says how well the item on that square was made out. It has a
default of `Regard::Everything`, so a square written before the field existed loads as one the
character made everything out on. That is what those saves meant: the name was written in full
whatever the distance.

`Knowledge#see` takes a regard and `Knowledge#learn` works one out per square from how far it is
from where the creature stands. A worse look never undoes a better one. A square whose item has not
changed keeps the best regard it has ever been seen with, so walking away from a spear the character
has stood over does not turn a cursed -2 spear back into a spear. The item has to be the same one:
a square where somebody swapped the spear for a potion starts again from whatever the new look
gives.

"Items remembered one by one", further down, replaced the one regard per square with one per
item.

### What the game answers

`Game#regard_of` takes a creature. A creature with light on them is `Regard::Everything`, one
showing against light behind them is `Regard::Shape`, and one that cannot be seen at all is
`Regard::Nothing`. `Game#regard_of_item` takes a square. A square the character can see is answered
by how far off it is, held up against what they remember of it; a square they cannot see is answered
by what they remember alone. Both have an overload taking a `Vision` that has already been worked
out, because working one out is most of what a turn costs and a pane asks this once per row.

### What the names look like

`Lore#name` and `Ui::Naming.short` both take a regard, and both default to `Regard::Everything`.
Nothing that names an item the character is holding passes one, so the pack, every menu and every
message read as they always have. Anything short of `Regard::Everything` writes the kind and no
more: "a spear" rather than "a cursed -2 spear", "a scroll" rather than "a scroll YLOH",
"a potion" rather than "a swirly potion". `Lore.bare_noun` is where that wording lives. A thing that
is what it looks like keeps its own name, because a spear is a spear from any distance; a potion, a
wand and a scroll are a bottle, a stick and a sheet until somebody is near enough to read them.

`Size#label` already wrote a shape in full: "a small shape", "a shape", "a large shape".
`Size#short` writes the same thing for a column, shortened to the three letters the sidebar already
uses for a condition and a blessing: "sml shape", "med shape", "lrg shape".

### What names an item on the floor

The `Look` readout and the `Seen` list both ask `Game#regard_of_item` and hand what it answers to
`Lore#name`. `Look` covers a square the character is pointing at, whether they can see it or only
remember it: `Examiner` asks the game against the field of view the map was drawn from, and
`ExaminePane` writes the name it gets back for the pile that is lying there and for the item the
square remembers alike. `Seen` asks once per item, because each one is lying on a square of its own,
so a spear four squares off and a scroll twelve squares off read differently in the same list.

The `Here` section passes nothing, and neither does the menu that asks which of a pile to pick up.
Both are about the square the character stands on, which is nought steps off and
`Regard::Everything` by the rule. The pack, the equipment slots, every other menu, every tooltip and
every log message pass nothing either: each of those is about a thing the character is holding.

### What names a creature

The `Seen` list, the `Look` readout and the tooltip that hangs off a `Seen` row all ask
`Game#regard_of`, so all three say a size where the map draws a shape. The bar for the creature the
character is fighting asks as well. Each of them is handed the field of view the map was drawn from
rather than working out another, because one cast is most of what a turn costs.

## The creature the character is fighting

The sidebar carries a fourth bar under the character's own three. It is the hit points of the
creature the character last traded blows with, and it is there only while that fight is going on.
A person swinging at something in a dark corridor could read how hurt it was only by counting the
damage numbers in the log. The bar says it.

### Red at full, yellow at zero

`Palette::THREAT` runs the other way from `Palette::HEALTH`. Red is a creature at full strength and
yellow is one about to fall. The character's own bar is green at full because it is about their
safety. This one is about a threat going away, and the two read the same way round once that is
said: green and yellow are good news, red is trouble.

There are three levels rather than the five `HEALTH` has. The bar is one row about one creature and
the only question it answers is how much is left, so the color has to move far enough to be read
at a glance rather than in small steps.

### What the bar says

The label outside the bar is `vs`, two columns, the way `HP`, `MP` and `XP` are. A creature's name
does not fit in two columns, so it goes inside the bar in front of the count: `goblin 7/12`.

`Ui::Naming.creature` writes it. A creature the character has made out to `Regard::Kind` or better
is named by its species. One they have only made out as an outline is named by `Size#short`: `med
shape 7/12`. That is the same wording the sidebar already uses for a shortened item, so the column
reads the same way down its whole length.

### What counts as an exchange

Every blow either way, landed or missed. A miss is a blow aimed at something, and a person who has
just missed wants to know how much is left in what they missed as much as a person who hit does.

A shot counts too. `Game#hit` is where an arrow, a thrown rock and a bolt from a wand all land, so
hooking that one method covers all three. Shooting a creature across a room is trading blows with
it at a distance, and the reading is worth the same there as it is in reach. A wand of light aimed
at a creature is not a blow and does not go through `Game#hit`, so it raises nothing: the
distinction falls out of the code rather than having to be written down as a rule.

### Eight turns

`Game::FIGHT_LASTS` is eight. A creature that breaks off and comes back inside eight turns is the
same fight rather than a new one. Eight turns is long enough to walk the width of a lit room, so a
creature that has not swung in that time is somewhere else. It is also what a goblin and an orc
notice at, so the bar holds for about as long as the creature would need to close again. Every
exchange either way writes the turn down again, so a fight that goes on holds the bar.

### When the bar goes

`Game#fought` answers the creature while it is worth showing and `nil` otherwise. It is `nil` once
the creature is dead, once it is no longer standing where the game last saw it, and once
`FIGHT_LASTS` turns have gone by. A creature that walks out of sight is still answered: the
character has been hitting it, knows it is there, and how hurt it was is worth reading whether or
not they can see it now.

The "standing where the game last saw it" test is what covers a floor change. The creature is
looked for on the floor the character is on, so one left behind on another floor is not found.
Descending ends the run today and there is no second floor to go to, and the rule is already right
for the day there is.

### Naming the creature across a save

`Game` is `JSON::Serializable` and the floor already holds the creature. A second copy in the save
would load as a second creature, and the bar would follow the copy while the floor ran the
original. `#killer` had the same problem and holds a label rather than a creature.

The creature is named by the square it stands on. Two creatures never share a square, so a square
and the floor the character is on name one of them. `@fought` is the live reference and is not
written out. `Game#fought_at` is the square, and `#tick` writes it again at the end of every turn,
after everything has moved, so it still names the creature after it has walked.
`Game#after_initialize` looks the square up and finds it again. A square with nobody on it means the
creature died or the character went elsewhere while the save was cold, and the fight is over either
way.

`Game#fought_regard` is written out too. It keeps the best look the character has had of the
creature, the way a remembered square keeps the closer of two looks. A creature seen in the light
is the same creature once it steps into the dark, so the bar goes on naming it. A blow at a
different creature starts that again.

All three fields carry defaults in their declarations, so a save written before they existed loads
with no fight going.

### Where the bar sits, and what gives way

The bar is a block of its own between the character's vitals and the row of numbers, so a blank row
keeps the creature's hit points from being read as the character's.

`CharacterPane#fit` gives it up last of all, after the pack, the empty slots, the scores and the
equipment. A person in a fight reads how much is left in the thing hitting them more often than
they read what is in their hands. It does go, though: the level, the hit points and the experience
come before it, and `CharacterPane::LEAST` is what it would have pushed off. An eighty by
twenty-four terminal has room for it. Anything shorter drops it.

`#fit` cannot read the row to find out whether there is a fight, because `#fit` is what decides
whether the row is hidden. `#show` records it in `@fighting`, which is the same arrangement
`@filled` already uses for the equipment rows.

## Drawing a shot

An arrow used to appear at its target with nothing drawn in between. `Game#fire` worked the shot
out and applied it inside one key press. The screen was drawn once at the end. The only signs of the
shot were a line in the log and an arrow already lying where it stopped.

`Ui::Play` now draws the missile crossing the squares, one square every `Play::SHOT`. That is
fifteen milliseconds against the forty-five a walked step takes. An arrow crosses ground faster than
a person walks it. A shot drawn at walking pace is too slow to read as a shot.

### Announced before it lands, drawn over the floor it left

The shot is still worked out and applied inside `Game#perform`, with no rule waiting on the screen.
What changed is when the screen hears about it. `Game#loose`, `Game#bolt` and the monster's
`Game#shoot` each call `Game#announce` with a `Missile` before the missile lands and before
anything is said about it. A `Missile` holds the `Flight`, the item crossing the floor and the
shooter's id, or `nil` for the character. `#announce` adds it to `Game#flights`, which `#perform`
empties first, and calls `Game#on_flight`. Neither is written out, and a run with no hook set plays
the same, so the replay verifier and the bot are untouched.

`Ui::Play#announced` is the hook. It is called while the floor still looks the way it did as the
missile left the hand, so it takes the picture then: `MapPane#snapshot` of every square in sight,
the sight itself, the character's square and how many lines the log had taken. Those go in a
`Frame`. When the command is over, `Play#refresh` finds the frames and plays them instead of
redrawing: `MapPane#freeze` draws the snapshot in place of what is on the floor now, the missile
is put on top with `MapPane#mark`, and one frame of the clock moves it a square. The sidebar and
the message pane are left as they were, with the pane deferred the way a walk defers it. The next
missile, when a turn had more than one, is drawn over the picture taken as it left, which already
shows where the one before it ended up, and the pane shows the lines said up to then. When the last
has landed the map thaws and the screen is drawn from the run, so the arrow lying on the floor, the
hit points, the fight bar, the death screen and the messages all arrive together, after the flight.

### A key during a flight

The keyboard is not held. A key pressed while a missile is in the air takes a turn of its own, as it
always did, and the `#refresh` it ends with takes the flight off and draws the run as it stands.
That is also why `#refresh` is the one place that starts a flight: every command ends with it, and a
flight from an earlier command can never outlive the next one. A recorded run is drawn one action at
a time and `#announced` ignores its shots.

## Tooltips on the Here and Seen rows

The `Worn/Wielded` and `Pack` rows raised a tooltip and the `Here` and `Seen` rows did not, which
made the sidebar answer two different ways to the same gesture. Now every row of it answers.

### Rows that take the pointer

`NearbyPane` wrote its rows as `Widgets::Label`, which has nowhere to hang a pointer hook.
They are `Ui::Line` instead, the same widget the character pane writes its rows on, and a `Line`
takes `on_point`. A name too long for the column is now cut with an ellipsis rather than wrapped
away, which is what the rest of the sidebar already did.

The hook goes on the pane rather than on the rows. The character pane holds one row per slot for
the life of the run and `Play` hooks each of them once. `NearbyPane` builds its rows afresh every
turn, so a hook put on a row would be a hook on last turn's row. `NearbyPane#on_point` is read at
the moment the pointer crosses a row, and the pane hands over the row and the lines to write beside
it. `Play#detail` then does what it does for every other sidebar row.

A row about nothing in particular, such as the one saying how much was left out, hands over `nil`
and takes down whatever box was up.

Each row is one cell tall at most and may be squeezed to none. A row that could not be squeezed
would take its cell off the message log on a short screen, which is what the heading of each
section already guards against.

### What a row says

`Ui::Detail` knew about items alone. It knows about four things now:

| Row | What the box says |
| --- | --- |
| Terrain | What it is called, and a sentence about it |
| Fixture | What it is called, lit or not, and a sentence about it |
| Item | Its whole name, what it does, what it weighs, whether it is cursed |
| Creature | Its name, a sentence about it, its hit points, what it is doing |

An item the character has not made everything out of writes its bare kind and one line saying they
are too far off to make out more. A creature they make out only as a shape writes its size and the
sentence the `Look` readout writes for one, and nothing else at all: its species, its hit points and
what it is doing all wait for light on it. A creature they cannot see writes nothing, and the pane
raises no box.

Both panes write the same sentence for a shape because `Detail` reads `ExaminePane::MOVING`. Two
copies of it would drift.

### One field of view per pass

`NearbyPane#show` is already handed the `Vision` the map was drawn from. Every row it writes passes
that same one to `Game#regard_of` and `Game#regard_of_item`, because working a field of view out is
most of what a turn costs and a pane draws twenty rows.

## Marks instead of words in a list

A pack row read `a - a blessed masterwork +1 chain mail (being worn)`. A list of those is hard to
read down. The noun is not in the same place on each row. The article, the count, the blessing, the
condition and the enchantment each come first on some rows. The slot is a phrase at the end of a
line of varying length. Finding the potions in fifteen rows means reading fifteen rows.

Each word with only a few possible values is now a mark in a column of its own.

### The row

```text
⟪ a ✦  a +1 short sword          ⚔ ⟫
  b ✓    masterwork chain mail   ⛊
  c ✘ 23 +1 arrows               ➷
  d      a scroll MUCK
```

The gutter is six cells: the pointer, the key and the blessing mark. The count or the article are
in their own field, right-aligned. The name follows, and the names line up. The slot mark is against
the right edge. The mark facing the pointer is past it.

The gutter does not scroll. A row scrolled sideways slides under it. The key and the mark stay in
place.

### The marks

| Mark | Codepoint | Meaning |
| --- | --- | --- |
| `✦` | U+2726 | blessed |
| `✘` | U+2718 | cursed |
| `✓` | U+2713 | uncursed |
| | | the blessing is not worked out |
| `⚔` | U+2694 | in the hand |
| `➶` | U+27B6 | the ranged weapon in the hand |
| `➷` | U+27B7 | in the quiver |
| `⛊` | U+26CA | worn, in any of the five worn slots |
| `⁕` | U+2055 | a light source that is burning |
| `⟪` | U+27EA | the near edge of the row the pointer or the highlight is on |
| `⟫` | U+27EB | the far edge of that row |

Every item whose blessing is settled has one of the first three marks. An item whose blessing is not
worked out has no mark. Uncursed is the faintest of the three, because most items are uncursed.

Each mark is one cell wide. `⛊` is East Asian Ambiguous. A terminal set to draw ambiguous characters
in two cells draws it in two. termbuf's width policy sets that. `⚔` has `Emoji=Yes` with a text
default. A font stack that substitutes a color glyph draws it in two cells.

### Colors

The marks are not at full brightness. They sit in a column of their own. They are designed to be
distinctive from each other.

| What | Color |
| --- | --- |
| blessed | `90B8D8` |
| cursed | `C08098` |
| uncursed | `6A707C` |
| every slot mark | `88A898` |
| burning | `E4A860` |
| the pointer and the mark facing it | `9AA4B4` |

### What the highlight covers

The highlight covers the text. The gutter holds the key and the blessing mark. The color of the
blessing mark is part of its meaning. Reversing the gutter would invert that color.

### Where the marks are named

The marks are named in the tooltip on the row. The tooltip gives the mark and the word for it:
`✦ blessed`, `✓ uncursed`, `⚔ weapon in hand`, `⁕ burning`. The column is then readable without a
key elsewhere. An item whose blessing is not worked out has `unknown` alone, because it has no
mark.

The first line of the tooltip names the item without the blessing word. The line under it gives the
blessing.

### The Here and Seen rows

The same two marks go on the row under the pointer. Those rows start `Line::INDENT` cells in. The
cells are kept clear on every row, so a row does not move sideways under the pointer. This costs two
of the sidebar's columns. A name long enough to be cut is cut two cells sooner than before.

The mark facing the pointer uses two cells that would otherwise hold text. A name already at the
edge is cut two cells shorter while the pointer is on it. The tooltip is up then and gives the whole
name.

`NearbyPane` builds its rows again every turn. A rebuild takes the mark off, because the row it was
on no longer exists.

## Watching a recorded run

`crystal-roguelike replay view FILE` opens a recorded run in the game's own interface and plays it
back.

Three pieces were there already. `Replay::Reading` reads the file. `Replay::Verifier.rebuild`
restores the run from the header. `Ui::Play` draws a `Game` and owns no device, and `Session` owns
the terminal. The viewer is those pieces with the keyboard changed.

### The transport

Space plays the run and stops it. `l` and the right arrow perform one action. `h` and the left arrow
take one action back. `g` goes to a turn. `Q` leaves.

`1` to `5` set the speed. `+` and `-` step up and down the same ladder.

| Key | Between two actions |
| --- | --- |
| `1` | 2000 ms |
| `2` | 500 ms |
| `3` | 125 ms |
| `4` | 30 ms |
| `5` | no pause |

The four numbers between the ends are a first guess and are meant to be tuned after somebody has
watched a run with them.

The banner under the map holds the turn, the action number, whether the run is playing, the speed
and the keys. It takes the top row of the message pane, so the map keeps every row it has and the
pane shows three lines rather than four.

### Speed

Playback runs on the timer a walk and a rest already use. `app.after` wakes the frame loop, so
`Session#run` needs no change.

One action is about 3.4 ms and one repaint is about 3.1 ms, measured on a release build playing a
5,109 action run one step at a time. Neither one sets the rate on its own. See "What a turn and a
repaint cost".

Speeds `1` to `4` perform one action per repaint and wait the interval between them. Speed `5`
performs actions back to back until `Ui::Play::VIEW_BUDGET` is spent, which is 100 ms, and then
repaints. That is what `Ui::Play.breath_size` does for a rest. Speed `5` plays that run through in
about 18 seconds, at about 28 actions per repaint.

### Going back

A snapshot is `Game#to_json`. One is 116 KB. Writing one is 0.63 ms and reading one back is 1.42 ms,
before the file itself.

`Replay::Viewer::EVERY` is 250, so a snapshot is kept every 250 actions. A jump backwards reads the
nearest snapshot and performs at most 250 actions after it, which is under 300 ms. A run of 5,109
actions needs 21 snapshots and 2.4 MB.

Playing from the start instead would be 6 seconds on that run, which is too slow to scrub with.

A snapshot is a file under `Dir.tempdir`, and its name holds the process id. The viewer removes its
own files as it stops.

A viewer that starts reads the directory first. A file whose process id belongs to no running
process is left over from a viewer that was killed, and it is removed. `Process.exists?` answers
whether the process is there. A process id is handed out again eventually, so a file whose id
belongs to some other running process is left alone.

A jump backwards reads a snapshot into a new `Game`, so `Ui::Play#resume` is what takes it. That
method already existed for a character carried on from a save.

### The keyboard

`Play#bindings` composes `Keys.examining`, `Keys.moving`, `Keys.acting` and `Keys.aiming`. A viewing
run keeps `Keys.examining`, replaces `Keys.acting` and `Keys.aiming` with `Keys.viewing`, and sends
the movement keys to `Play#view_move`. So `x` reads a square while the run stands still, and the
movement keys move that cursor. West and east drive the transport while the cursor is off the map.

The message pane holds nothing while a recorded run is up. One action forward writes several lines
and a jump writes hundreds. A page marker between them would take the keyboard from the transport.

### What reaches the rules

The actions in the file reach `Game#perform`, and nothing else does. `Replay::Log.pattern` is nil in
a viewing process, so nothing is recorded. `Play#store` is nil, so nothing is saved. The screen a
run ends with stays down, because it asks whether to play again and a recorded run has nothing to
play again.

### A seed above Int64::MAX

`Rng` rolls a `UInt64`, so about half of all runs are on a seed above `Int64::MAX`. `JSON.parse`
holds every number it reads as an `Int64` and raises on one of those, so a reader built on it
cannot read the header of half of all replay files.

`Fingerprint.canonical` reads with a `JSON::PullParser` for this reason. `Reading.kind_of` read
with `JSON.parse`, which made `replay verify`, `replay view` and `replay upgrade` all report
`line 1 is not JSON` for such a file. It now reads the one field it wants through
`Reading::Kind`, which is a `JSON::Serializable` struct holding `type` alone. A pull parser steps
over the numbers it is not asked for without holding any of them.

### Writing an old file out again

`crystal-roguelike replay upgrade SOURCE TARGET` reads the actions out of a format 1 file, performs
them, and writes a file in this build's format holding the same actions with the fingerprints this
build takes. `Replay::Upgrade` does the work.

The actions, the seed, the character, what wrote the file, the time the run started and the time it
ended all carry over. The checkpoints land on the turns they landed on before, because
`Upgrade.every_of` reads the spacing out of the file rather than taking the setting in force.

What is lost is the check. The new file records what this build does with those actions. A
difference between the build that first recorded the run and this one is gone, so an upgrade is
worth doing for a run somebody wants to keep and watch rather than for one under test.

The run is written to a file of its own and moved into place once it is whole, so a refused action
leaves the target alone. A file already at the target name stops the command.

### A file this build plays differently

Format 1 is refused, because its fingerprints cover the message log. A format 2 file whose
fingerprints disagree still plays. The viewer writes the first disagreement to the message log and
carries on, because watching a run is worth doing after the build has moved. `replay verify` is what
answers whether a file still matches.

### Files

`src/roguelike/replay/viewer.cr` holds `Replay::Viewer`. `src/roguelike/ui/keys.cr` gained
`Keys.viewing`. `src/roguelike/ui/screen.cr` gained the banner. `src/roguelike/ui/play.cr` gained
the transport. `src/roguelike/cli.cr` gained `Cli::Watching`. `src/roguelike/session.cr` gained
`Session.view`. The specs are `spec/roguelike/replay_view_spec.cr`.

## What a turn and a repaint cost

These are measured rather than reasoned about. The binary is a release build. The run is
`Skikriand-04`, which is 5,109 actions over 5,078 turns and ends in a win. It is played back
through `replay view` in a pty at 120 by 36, with `--no-flicker`. The sections are timed by hand
and the profile is `xctrace` with the Time Profiler template.

### One repaint

A repaint is `Ui::Play#refresh`, then `App#frame`, then `Terminal#paint`.

| | Idle | One action | About 28 actions |
| --- | --- | --- | --- |
| `Play#refresh` | 1.66 ms | 1.56 ms | 1.33 ms |
| `App#frame` | 1.06 ms | 1.12 ms | 1.11 ms |
| `Terminal#paint` | 0.06 ms | 0.44 ms | 2.25 ms |
| Bytes to the terminal | 16 | 931 | 5,475 |

`Terminal#paint` is what termbuf's delta is for, and it behaves that way. It is 0.06 ms with
nothing to send and 2.25 ms when the camera scrolled and most of the map changed.

`App#frame` is about 1.1 ms whatever changed. Laying out is 0.024 ms on a frame that needs it and
nothing on one that does not, so the invalidation works. `Renderer.render` is the rest, and it runs
on every frame. It drew the tree 401 times over a run where nothing moved. That is the largest part
of a repaint in ordinary play.

Nothing waits on that while a person plays, because a keystroke costs one turn and one repaint
together. The flames are the one thing that repaints without being asked. `Flicker::PERIOD` is
140 ms, so an open game renders seven frames a second for as long as it is open. A coming release
of `termbuf-input` reports when the terminal gains and loses focus, and the flames can then slow or
stop while the window is in the background.

### One action

| | One action | About 28 actions |
| --- | --- | --- |
| `Game#perform` | 1.97 ms | 1.37 ms |
| `Game#look` after it | 1.41 ms | 1.19 ms |

### Where the time goes

Of the samples the process spent running, the viewer's own work is 36%. Inside it:

| Frame | Share of running samples |
| --- | --- |
| `Game#sight` | 21.3% |
| `Lighting#pour`, inside `Game#sight` | 19.7% |
| `Game#perform` | 13.2% |
| `Game#fingerprint` | 12.5% |
| `Game#spend` | 11.4% |
| `FieldOfView#scan` | 9.3% |
| `Game#look` | 9.3% |

Three things follow.

**`Game#sight` is the hot path, and the light is what makes it hot.** `Lighting#pour` is 92% of
`sight`. `Lighting.over` walks every glowing square of the floor and then pours every light source,
from nothing, on every call. `FieldOfView#scan` is the smaller half.

**`Game#sight` was worked out about 2.2 times per action.** One of those is `#look`. The rest are
`#can_see?`, `#melee?` and `#monsters_in_sight` inside `#perform`, each of which started again.
"Holding a field of view" below is what answers it.

**The string keys in `Knowledge` are not the cost.** `Knowledge#learn` is 0.03 ms, which is 3% of a
`look` and under 1% of a turn. The `Hash` traffic the profile shows is in `Lighting`, which keys on
`{Int32, Int32}`.

`Game#fingerprint` is 16 ms per call. It is `Game#to_json`, then a canonical re-serialization
through a pull parser, then SHA-256. The viewer takes one at each of the run's 203 checkpoints.
Nothing in ordinary play takes one, so this is a cost to `replay verify` and to recording rather
than to playing.

## Holding a field of view

`Game#sight` gives the same answer every time while nothing it reads has moved, so it holds the
last one and gives that back.

### What it is worked out from

`Vision.from` reads the floor, the square the character stands on and the light sources. A creature
blocks neither sight nor light, so where the creatures stand is not in it except through the flames
they carry.

The key is five parts.

| Part | What it covers |
| --- | --- |
| The floor's id | The floor the character is on |
| `Floor#version` | The walls, the glow and the ambient level |
| The character's square | Where the field of view is cast from |
| Whether they are blind | A blind character sees their own square |
| The light sources | Every flame, wherever it stands and whoever holds it |

`Game#lights` builds the source list by walking the fixtures, the piles, the pack and the
creatures. That walk is 0.03 ms against the 1.1 ms it decides whether to spend, so the key is
cheap enough to take on every ask.

`Floor#version` counts how many times the floor has been written to. Every method that writes to it
raises the number, including ones that change nothing a field of view reads. Raising it too often
throws away an answer that was still good, which is the safe direction to be wrong in.

Neither the held answer nor the version is written to the JSON. A save holds the run, and what was
worked out from the run is not part of it. A run read back works it out again on the first ask.

### What it is worth

| | Before | After |
| --- | --- | --- |
| `replay verify` on a 5,109 action run | 18.4 s | 11.2 s |
| One headless step, whole | 147 a second | 328 a second |
| The Python harness, one worker | 132 steps a second | 317 steps a second |
| `crystal spec` | 4:00 | 2:06 |
| `--trial 100` | 69.7 s | 70.0 s |

`--trial` is unchanged because `Trial::Bot` never calls `#look`. It asks for a field of view, acts,
and the creatures move, so the next ask reads a floor that has changed. The paths that gain are the
ones that look after an action, which are `Ui::Play`, the headless binary, `replay verify` and
`replay view`.

The step phases say where the gain lands.

| Phase | Before | After |
| --- | --- | --- |
| `perform` | 697 a second | 876 a second |
| `look` | 371 a second | 815 a second |
| `sight` | 249 a second | 853 a second |
| `legal` | 199 a second | 825 a second |
| `observation` | 150 a second | 350 a second |

### Checking it

`Knowledge` is what `#look` writes and it is part of `Game#fingerprint`, so a stale answer moves
every checkpoint of a replay. The golden replay and a 5,109 action winning run both verify to the
turn they ended on, which is 203 checkpoints on the longer one.

`spec/roguelike/sight_cache_spec.cr` asks twice and gets one object back, then moves each part of
the key in turn.

## What a fingerprint costs

The canonical scheme writes the run out as JSON, puts the fields of every object in order by name,
and hashes the result. A late turn of a long run is a megabyte and a half of JSON, and the whole of
it goes through on every checkpoint. The first three parts below make that scheme cheaper. The last
part replaces it with a second scheme, which `Game#fingerprint` takes now.

### Where the time went

One fingerprint at turn 5078 of a 5,109 action run, measured over fifty calls of each stage.

| Stage | Before | After |
| --- | --- | --- |
| `Game#to_json` | 8.6 ms | 8.8 ms |
| `Fingerprint.canonical` | 28.4 ms | 16.5 ms |
| SHA-256 over 1.46 MB | 0.6 ms | 0.6 ms |
| `Game#fingerprint`, whole | 39.8 ms | 26.1 ms |

The hash was never the cost. Neither was copying the bytes, because a megabyte and a half of memcpy
is under a millisecond. Reading the JSON takes 7.8 ms of the 16.5, and that is the floor for
anything that reads text.

Four things were paid for and are not any more.

* **A `JSON::Builder` for every name and every string.** `String#to_json(io)` builds one, and that
  turn has 131,439 names and strings in it. `Writer#quote` writes the same bytes and builds
  nothing. `fingerprint_spec.cr` compares the two over every string that needs an escape, which is
  every control byte, the quote, the backslash, the delete byte, and characters of two, three and
  four bytes.
* **A string for every field.** An object's fields have to be read before the first one is written,
  so each field's bytes were held in a `String` of their own. They are now held in one buffer per
  depth of nesting. One object is open at each depth at a time, so those buffers serve the whole
  document.
* **A second array for every object.** `Array#sort_by!` maps the array it sorts into a new one
  first. The names of one object are all different, so `#unstable_sort!` with a comparison leaves
  them in the one order there is and allocates nothing.
* **A megabyte and a half held twice.** `Fingerprint.of` used to build the canonical form as a
  string and then hash it. It now writes those bytes to a `Sink`, which is an `IO` that hands them
  to the digest a block at a time.

### What it is worth

| | Before | After |
| --- | --- | --- |
| One fingerprint, turn 5078 | 39.8 ms | 26.1 ms |
| `replay verify` on a 5,109 action run | 11.5 s | 9.8 s |

A fingerprint is taken once every `--replay-every` turns, which is 25 by default, so it is a
quarter of what `replay verify` does and nothing at all in a run nobody is recording.

### Checking it

The value has to be the one earlier builds wrote, or every recorded replay stops verifying. A
5,109 action winning run recorded before this change verifies to turn 5078, 203 checkpoints. The
cross-process specs still agree, which is what says the value depends on the state and not on
anything the process brought with it.

`Fingerprint.of` and `Fingerprint.canonical` now send the same bytes to different places, so they
could drift apart. Two specs compare them, one on a fresh floor and one on a run part way through
whose character has looked around.

### Two schemes

Even with that work, reading the JSON back and sorting it cost more than writing it. A late run of
4.4 MB took 26 ms to write and 51 ms more to read back and sort, in a release build. A checkpoint
falls between a key press and the screen that answers it, so the screen stalled every 25 turns.

The sort was there so the value depends on the state and not on the order a hash was filled. The
streamed scheme gets the same property at the source. While it writes, every hash and set in the run
is written in a sorted order, and the bytes `to_json` writes go straight into the digest.

| Scheme | Name in a value | How it is made |
| --- | --- | --- |
| Canonical | `sha256:` | `to_json`, read back, every object's fields sorted by name, digested |
| Streamed | `sha256s:` | `to_json` with `log` and `sightings` left out, digested as written |

* **Sorted hashes and sets.** `Sorted(T)` is a JSON converter. A field takes it with one annotation,
  `@[JSON::Field(converter: Roguelike::Sorted(Hash(String, Roguelike::Floor)))]`. While
  `Fingerprint.streaming?` is set, a hash is written in order by the name of each key and a set in
  the order of its elements. The annotation names its types in full, because it is also expanded
  outside the class it sits in.
* **Saves are unchanged.** Every other write, a save included, is the one the hash or set makes
  itself. A set is a JSON array, and the canonical scheme keeps an array in the order it was
  written. Sorting sets in every write moved canonical values that earlier builds recorded over
  `Game#sighted` and `Knowledge#openings`. A recorded run then failed at its first checkpoint. A
  save keeps the order it always had, so a loaded run also fills its hashes the way it did before.
* **The fields it covers.** `World#floors`. On `Floor::Stored`, `litter`, `glow`, `fixtures`,
  `monsters`, `bands` and `spikes`. `Game#sighted`. `Player#memory`, `Band#memory` and
  `Monster#memory`. `Monster#gear`. On `Knowledge`, `memories`, `sightings`, `openings` and
  `barred`. On `Lore`, `appearances` and `known`. `Inventory` and `Equipment` already write a list
  in a fixed order.
* **The fields it leaves out.** `Game` writes `log` and `sightings` only when
  `Fingerprint.streaming?` is unset. `Fingerprint.streaming` sets that thread-local flag for the
  length of a block, and the streamed scheme digests inside one. The save still holds both.
* **The scheme a value names.** Every comparison of a recorded value with a rebuilt run goes through
  `Game#fingerprint(like:)` or `Game#agrees?`, which take the scheme from the value. That covers the
  header, every checkpoint, pause, resume and footer, in `replay verify`, `replay view` and `replay
  export`. A file recorded by an earlier build holds canonical values and still verifies.
* **What this build writes.** A replay log writes streamed values. A log carried on from a save an
  earlier build wrote holds both schemes, and each value is checked with its own.
  `Replay::Log.scheme` can be set to the canonical scheme, and `script/record-golden` does that for
  one fixture alone.

#### Measured

The save of a run at turn 12,881, with four floors and 4.4 MB of JSON. Each number is the median
of seven calls.

| Stage | Debug before | Debug after | Release before | Release after |
| --- | --- | --- | --- | --- |
| `Game#to_json` | 216 ms | 213 ms | 26 ms | 26 ms |
| Canonical scheme | 564 ms | 569 ms | 77 ms | 78 ms |
| Streamed scheme | | 229 ms | | 32 ms |

A save costs what it did. Sorting adds about 5 ms to the streamed write in a release build, and the
checkpoint is then 40% of the canonical scheme.

#### Checked

* `spec/fixtures/replay/golden-sha256.jsonl` is the golden replay as an earlier build recorded it,
  with canonical values. It verifies. This build's canonical values for that run are the same bytes.
* `golden.jsonl` was recorded again with streamed values, and verifies.
* A test build's log of a long run, with sets filled out of order, reaches the same turn under
  `replay verify --force` as the build before this change, with the same value found there.
* Specs pin the canonical value over a set filled out of order to the digest of the canonical text
  of the plain `to_json`.
* The streamed specs mirror the canonical ones. They cover the same value at every turn of a list
  of moves and of a bot's run, in one process and in two, and a different value after one more turn
  and for another seed. They also cover two hashes and two sets filled in different orders, and a
  bot's run saved and loaded again.

## Writing out what a run saw

`replay export FILE...` writes one line per action holding the turn, what the character knew, the
actions that were legal and the action that was taken. It is JSON Lines, the way a replay is.

A policy learned from nothing sees a death long before it sees a staircase, so it is warmed up on
runs somebody else played. This is where those runs come from.

### How it is built

The run is rebuilt from the header and every action performed in the order it was recorded, which
is what `Replay::Verifier` does. The difference is where the writing happens. The observation goes
down *before* the action is performed, because that is what the character knew when they chose it.

The fingerprints are compared as the run goes. A file that no longer plays out the way it was
recorded stops the export and the report says to check it with `replay verify`. Pairs from a run
nobody played are worse than no pairs, because nothing downstream would notice.

### What a line holds

| Line | What it says |
| --- | --- |
| `export` | The build that recorded the run, the build exporting it, the seed, the character, whether a person or a bot played it, and how many actions there are |
| `pair` | The turn, the observation, the legal actions and the action taken |
| `footer` | The turn the run reached, how many pairs there are, and how it ended |

`legal` is there because a loss over a policy is taken against the actions that were open rather
than against every action there is. `--no-legal` leaves it out.

### Size

A pair holds the whole map the character remembers, and the grid saying what they can see this
turn. The floor is 216 by 84, so each of those is about 18 KB and most of it is unexplored.

| | Bytes |
| --- | --- |
| The golden replay, 80 pairs | 3,090,022 |
| The same, gzip | 72,678 |
| The same, `--no-legal` | 3,070,315 |

The map is what costs, and it compresses about forty to one. `--output` with a name ending `.gz`
writes it compressed, which is what a five thousand action run wants. Leaving the legal actions
out saves under one percent.

## Writing out what a run said

`replay dump FILE` writes the messages of a run, one per line, as the turn, a tab and the text.
`--output` names a file and standard output is the default.

The fingerprint leaves the message log out, so `replay verify` cannot see a build that picks a
different sentence and changes nothing else. Dumping one replay with two builds and comparing the
output shows the wording change at the turn it happened.

The run is rebuilt and every action performed the way `Replay::Verifier` does it. The lines each
action adds to the log are held until the next checkpoint agrees. A difference stops the dump with a
report, and the held lines are not written, because messages after a difference say nothing about
the build.

Only lines the game adds inside `Game#perform` are in a replay. A line a run's ui writes outside it
does not appear. A repeated message raises the count on the line already written, and the dump
does not write that line again. The golden replay's dump is a spec fixture.

## Test builds record every run

A test build is compiled with `-Dtest_build`, as `crystal build -Dtest_build src/main.cr` or
`shards build -Dtest_build`. It plays the same game. It records a replay log of every run it plays,
so a bug found in play can be played again here, and the runs can be studied in bulk.

### The flag

`src/main.cr` holds the one line the flag changes. It sets `Replay::Log.always` to
`Replay::Log.test_logs`. Everything that line switches on is ordinary code, and the specs drive it
without compiling with the flag.

`Roguelike::TEST_BUILD` says whether the flag was given. `Roguelike::EDITION` is the version with
"(test build)" after it in a test build. `--version`, `--help` and the title screen all show it.

Trials, matchups and the `replay` commands record nothing. `Cli#run` sets the pattern only on the
path that opens a terminal and plays.

### Where the files go

`$XDG_STATE_HOME/roguelike/test_logs/` when that variable is set and absolute, and
`~/.local/state/roguelike/test_logs/` when it is not. That is the directory the saves are under,
resolved by `Save.state_home`. `Log.pattern_for` makes it on the first run.

A file is named `<started>_<seed>_<character>.jsonl`, where `<started>` is the UTC time recording
began in the compact form `20261001T043135Z`. That is the name `Replay::Naming` already gives a
file inside a directory. The names sort by time, and a second run in the same second takes `-2`.

`--replay-log` still wins when it is given.

### Building one to hand over

`script/build-test` builds `bin/crystal-roguelike-test` on macOS with `-Dtest_build`, so the binary
runs on a Mac that has neither Nix nor Homebrew. It copies `libgc.a`, `libpcre2-8.a`, `libcrypto.a`
and `libz.a` from the Homebrew formulas `bdw-gc`, `pcre2`, `openssl@3` and `zlib` into
`.static-libs/`, which the linker searches first.

GNU libiconv does not come from Homebrew, because its dylib shadows the Nix one and breaks a plain
`shards build`. The script downloads the 1.19 tarball into `.static-libs/src/` with `curl`, checks
it against a SHA-256 pinned in the script, and builds a static copy into `.static-libs/libiconv/`.
It skips each step whose result is already there, so a second run does not rebuild it. The build
sets `MACOSX_DEPLOYMENT_TARGET=14.0`, for libiconv and for the final link. libiconv and the shim
link without warnings. The Homebrew archives were built for the running macOS and still draw
"built for newer macOS version" warnings.

Crystal calls `iconv_open`, `iconv` and `iconv_close`, and GNU libiconv exports them as
`libiconv_*`, so the script compiles a three-function C shim and folds it with the built
`libiconv.a` into `.static-libs/libiconv.a`.

After the build it prints `otool -L` and the version. It exits 1 when the binary links anything but
`/usr/lib/libSystem.B.dylib`. It stops with a message when a formula is missing and installs
nothing. It needs network access on the first run only. On Linux it stops, because the release
workflow builds the static Linux binary in the Alpine image.

### One run across a save

A run that is saved and carried on later with `--character` goes on in the file it began in.
`replay verify` plays it from its seed across the load, and `replay export` sees one run.

| Line | When | What it holds |
| --- | --- | --- |
| `pause` | A save is written | Its number in the file, the turn, the fingerprint, the time |
| `resume` | The first action after a load | The pause it goes on from, the turn, the fingerprint of the loaded run, the time, the build |

* Each save writes a pause, and the save names the file and the pause in its `replay` field. A save
  is written on every staircase as well as on a quit, so a pause does not mean the process stopped.
* A log closed with nothing written since its last pause gets no footer. The run is paused rather
  than over, and a file that ends in a pause says so.
* The first action after a load opens the file the save names, cuts off a last line written part
  way, and appends the resume. The run's actions follow it.
* The checkpoints keep the turns they were due on. The header records the spacing as `every`, and
  the next checkpoint after a load is the first multiple of it past the turn the file began on.
* The save holds a full path. A file not found there is looked for by name in the test logs
  directory, so a state directory that moved still finds its logs.
* `--replay-log` given on the carried run does not split it. A save that names a log continues
  that log.

A replay plays straight through a pause and its resume, because the actions and the rolls are the
same whether or not the process stopped. A save is the whole `Game`, the random streams included.
The fingerprint on the resume is compared with the run at that point. A difference there and none
at the pause means the save did not hold the whole run. That is a bug, and the verifier names it.

### Going back to a save

A process that played on after a save and then went away without another leaves actions the save
does not hold. A crash does this, and so does a kill. The next load carries on from the save, not
from those actions.

The resume then follows actions rather than its own pause. `Reading#rewound` names such pauses.
`Replay::Bookmarks` keeps the run as JSON at each of them while it plays, and a resume puts the run
back to the copy. That is what the process that loaded the save did. Only the pauses a resume goes
back to are kept, at about a hundred kilobytes a floor.

The actions in between stay in the file. `replay verify` checks them, and `replay export` writes
them as pairs. The turns of the pairs after the resume start again from the pause's turn.

### When the log is not there

A save from before this change names no log. A log may have been deleted. Either way the run
starts a new file, and its header's `continued` field names the save, when it was written, its
turn, and the log and pause it named. The header carries the whole run in `run` as it does for any
run the seed does not rebuild, so the file verifies from its own start and not from the seed.

### The readers

`Replay::FORMAT` is 3, and `Replay::READS` is 2 to 3. A format 2 reader would pass over the new
lines and play a file that goes back to a save wrongly, so the number went up. A format 2 file has
neither line and reads as it always did. The golden replay is format 2 and verifies unchanged.

The streamed fingerprint scheme left the format at 3. The lines have the same shape, and a value
says which scheme made it. See "Two schemes" under "What a fingerprint costs".

`replay verify`, `replay view`, `replay export`, `replay dump` and `replay upgrade` all read pauses
and resumes.
The viewer files them under the action they follow, so a step backwards across a load works the way
it does anywhere else. Upgrade writes each pause and resume again where it stood. A footer in the
middle of the file, which ends one process's share, comes out as `truncated` whatever it said.

### A crash, a kill, and what is lost

Every line is flushed as it is written. Whatever ends the process, the file holds every action that
reached `Game#perform`, and a last line cut off part way is passed over by a reader.

| How the process ends | What the file ends with |
| --- | --- |
| The run ends in the game | A footer with the ending and the fingerprint |
| A quit | The pause the save wrote, and no footer |
| An exception | A footer saying `crash`, from the `at_exit` handler |
| `SIGTERM`, `SIGINT` or `SIGHUP` | A footer saying `truncated` with `cause` `signal` |
| `SIGKILL`, or the machine stopping | The last action, and no footer |

termbuf handles the three signals by restoring the terminal and dying of the signal again, so
`at_exit` does not run for them. `Session` adds a hook to termbuf's `before_exit` list, and
`Log.signalled` writes the footer there.

A signal does not save the run. A run killed after its last save goes back to that save on the
next load, as above. Nothing covers a kill the process cannot catch, and nothing calls `fsync`. A
crash of the machine itself can lose what the kernel had not yet written.

### Files

`src/roguelike/replay/lines.cr` gained `Pause`, `Resume`, `Mark` and `Carried`.
`src/roguelike/replay/bookmarks.cr` is new. `src/roguelike/replay/log.cr` gained `.always`,
`.test_logs`, `.pattern_for`, `.signalled`, `#pause` and the constructor that carries a file on.
`Save::Held` gained `replay` and `#carried`. `Game` gained `#carried`, `#carry_on` and `#pause`.
The specs are `spec/roguelike/replay_carry_spec.cr`.

## Who beats whom

`--matchup` prints a table of fights and stops. No terminal is opened. `--matchup-fights N` sets how
many fights a cell holds (2000) and `--seed` names the stream they roll on (5000). The model is
`Trial::Matchup` in `src/roguelike/trial/matchup.cr`. It builds no `Game`.

### What a fight is

One character and one monster, side by side in an empty room. The character swings first. Both swing
until one is dead. The character does not retreat, drink or regenerate, and the monster does not
path, sleep or flee, so a cell measures the two sets of numbers and nothing around them.

Time runs as `Game` runs it. The character swings and pays `Costs.swing` for the weapon in its
hand. The world then ticks until the character can act again. On each tick the monster takes every
action it has banked, paying its species' swing cost for each, and then the two paces gain their
speed. A slime at speed 80 swings four times in five. An orc at 95 with a swing of 120 swings a
little under four times in five. A turn in the table is a tick of the world, counting the tick the
fight ends in. Swings use `Combat.swing` with `Player#to_hit`, `Player#damage`,
`Player#armor_class` and the `Monster` equivalents, so a change to any of them moves the table.

A fight is stopped at 1000 ticks and counts as not won. A landed swing always does damage and a
critical always lands, so none reaches it.

### Kits

`Matchup::KITS` holds five, one per intended depth. A kit is a level and a list of gear. The gear is
readied the way the game's own kit is.

| Depth | Level | Gear |
| --- | --- | --- |
| 1 | 1 | short sword, leather armor |
| 2 | 2 | +1 short sword, leather armor |
| 3 | 3 | +1 short sword, chain mail |
| 4 | 4 | +1 long sword, chain mail, cap |
| 5 | 5 | +2 long sword, +1 chain mail, cap, shield |

Attributes are the defaults for every kit, so depth moves level, weapon and armor only.

### Rows and streams

`Matchup.opponents` returns `Kind.values`. A kind added to the enum is a row with no other edit.
The monster rolls its hit points from its kind's hit dice, as one the generator places does. It
draws its starting gear from `Loot` at the kit's depth and readies it, and pays `Monster#swing`.

Each cell rolls on `Rng.new(seed)` derived through `matchup`, `kit:<depth>` and `kind:<name>`.
Each fight in the cell derives its own stream from that. A table is the same from run to run, and
a new row or column moves no other cell.

### The table

Two thousand fights a cell, from seed 5000. It runs in about one second.

```text
win rate, out of a hundred
                      D1      D2      D3      D4      D5
  white slime      100.0   100.0   100.0   100.0   100.0
  blue slime        99.7   100.0   100.0   100.0   100.0
  red slime         97.0    99.8   100.0   100.0   100.0
  green slime       80.5    94.5    99.4    99.8   100.0
  goblin scout      94.2    99.4   100.0   100.0   100.0
  goblin warrior    59.6    86.4    96.8    98.4   100.0
  goblin shaman    100.0   100.0   100.0   100.0   100.0
  orc               19.3    51.0    74.6    85.5    99.2
  orc archer        29.0    64.2    82.3    89.8    99.6

mean turns to a decision
                      D1      D2      D3      D4      D5
  white slime        3.9     2.9     2.9     3.4     2.8
  blue slime         6.6     4.8     4.9     5.2     4.3
  red slime          3.9     2.9     3.0     3.4     2.7
  green slime        4.9     4.0     4.0     4.5     3.7
  goblin scout       5.3     4.1     4.0     4.5     3.5
  goblin warrior     5.6     5.1     5.4     5.9     4.6
  goblin shaman      4.9     3.7     3.6     4.1     3.3
  orc                6.3     6.5     7.7     8.6     7.4
  orc archer         6.4     6.5     7.5     8.4     6.8

mean hit points the character lost
                      D1      D2      D3      D4      D5
  white slime        1.1     0.7     0.5     0.4     0.1
  blue slime         2.2     1.5     1.0     0.8     0.2
  red slime          2.3     1.5     1.1     0.9     0.2
  green slime        5.0     4.2     2.7     2.2     0.5
  goblin scout       4.1     3.0     2.4     2.5     1.1
  goblin warrior     8.1     7.2     6.1     6.0     2.7
  goblin shaman      1.8     1.2     0.9     0.9     0.3
  orc               10.8    11.5    11.2    11.0     4.6
  orc archer        10.3    10.2     9.8     9.8     4.9
```

The orc row of the damage table rises from D1 to D2. A D1 character dies early in many fights and
loses at most its hit points, so the mean is held down by the deaths.

The long sword at D4 and D5 swings at 120, so those fights take more turns than the short sword's
at D3. The larger die still lifts the win rate against the orc, from 74.6 to 85.5.

### Left out

* Regeneration. A long fight would regenerate a little in the game.
* Potions, light, doors and the room around the fight.
* Attributes other than the default.
* A shaman's mend. It heals another goblin, and a fight holds one monster.

## What a blow costs

Every swing used to cost one tick, so a dagger and a spear attacked equally often and only the
dice told them apart. A blow now costs the energy its weapon, launcher or species names. The
character gains 100 energy a tick, so a dagger at 75 swings four times in three ticks and a long
sword at 120 swings five times in six.

### How it is built

| Piece | Where |
| --- | --- |
| A weapon's cost | `swing` in the `ItemFacts` row, default 100 |
| A species' cost | `swing` in the `SpeciesFacts` row, default 100 |
| Bare hands | `Costs::BARE`, 80 |
| Reading them | `Costs.swing(item)` for a blow in melee, `Costs.loose(item)` for a shot or a throw |
| The character paying | `Game#attack` and `Game#loose` spend the cost where they used to spend a turn |
| A creature paying | `Game#perform` answers what the action cost and `#creatures_act` spends it |

A hit and a miss cost the same, because the cost is spent after the roll and nothing in it reads
the outcome. A thing with no dice of its own, a cursed wand for one, is swung like a fist and costs
`BARE`. A shot costs what the launcher says, so the arrow's own row is unused. A throw costs what
the thrown item says, so a thrown dagger costs 75. A creature that steps, waits or swings at an
empty square pays one turn. Only a swing that reaches the character costs the species' number.

Energy carries over, so the ratio holds over a run of any length. A cost over a tick leaves the
actor in debt until it is paid.

### The numbers

Damage is the weapon's dice alone. The character's strength modifier, an enchantment and a
condition add the same amount to a slow weapon and a quick one, which favors the quick one a little
more than this table says.

| Weapon | Dice | Damage per hit | Swing cost | Damage per 100 energy |
| --- | --- | --- | --- | --- |
| Bare hands | 1d2 | 1.50 | 80 | 1.88 |
| Dagger | 1d4 | 2.50 | 75 | 3.33 |
| Short sword | 1d6 | 3.50 | 100 | 3.50 |
| Mace | 1d6+1 | 4.50 | 125 | 3.60 |
| Spear | 1d8 | 4.50 | 125 | 3.60 |
| Long sword | 1d8 | 4.50 | 120 | 3.75 |
| Rapier | 1d6+1 | 4.50 | 115 | 3.91 |
| Sling, stone | 1d4 | 2.50 | 100 | 2.50 |
| Bow, arrow | 1d6 | 3.50 | 120 | 2.92 |
| Thrown dart | 1d4 | 2.50 | 100 | 2.50 |
| Thrown rock | 1d3 | 2.00 | 100 | 2.00 |

Before this change every cost was 100, so damage per 100 energy equalled damage per hit.

The aim was for damage per 100 energy to rise with damage per hit, by less. From a dagger to a long
sword a hit does 80 percent more and 100 energy does 12 percent more. The dagger is 75 rather than
70 because at 70 it would out-damage a short sword per energy (3.57 against 3.50). The long sword,
spear, mace and rapier all roll 4.5 on average, so they differ only by cost. A heavier weapon is
not faster. The spear and the mace sit under the long sword because they are the heavy ones.

An orc swings at 120. Its speed is 95, so it attacks about 79 times in a hundred ticks where a
goblin attacks 100. A goblin and a slime keep the default.

### What it did to a run

`--trial 300` from seed 5000, the bot that never retreats and the one that backs away.

| | Never retreats, before | after | Backs away, before | after |
| --- | --- | --- | --- | --- |
| Died | 225 (75%) | 225 (75%) | 229 (76%) | 232 (77%) |
| Won | 4 | 3 | 4 | 3 |
| Gave up | 71 | 72 | 67 | 65 |
| Turns until death, median | 96 | 96 | 100 | 100 |
| Killed by goblin, orc, slime | 154, 64, 7 | 158, 57, 10 | 154, 68, 7 | 158, 65, 9 |

The starting short sword costs 100, so the character's own swing is unchanged. What moved is the
orc, and the bot picking up a heavier weapon that swings slower. The deaths do not move outside
what 300 runs can tell apart.

`--trial` now prints what the starting weapon hits for in a blow and in every hundred energy.

### What was left

* A recorded run that fought with a quick or slow weapon, a bow, or an orc plays out differently
  and no longer verifies. No format version is bumped for it.
* The bot holds the weapon with the highest damage per hit. It does not weigh speed.
* Enchantment and condition do not change a swing cost.
* A creature's tooltip does not say how fast it attacks.

## Creatures that path around each other

A member whose way to the character is taken by another creature no longer waits for it to move.
It steps sideways, and after two turns of being held it walks round the blocker.

### What was built

| Piece | What it does |
| --- | --- |
| `Action#hemmed?` | True when every square nearer the quarry holds another creature. The character does not count, because a creature beside the quarry swings or waits |
| `Pursuit.decide` | When hemmed, takes the equal-distance neighbor that `Descent.nearest` prefers, and waits if there is none |
| `Monster#hemmed` | Turns in a row the creature was hemmed. `Game` updates it after every action |
| `Monster#avoiding`, `#detour` | The squares the creature treats as solid, and how many turns it keeps doing so |
| `Descent.toward avoid:` | A flood that treats the given squares as solid |
| `Game#route` | Gives a creature the band's map, or a map built with its blockers left out |
| `Pursuit.sidestep` | Within `Pursuit::CLOSE` steps of the quarry, a hemmed creature takes the first step of the shortest walk over free squares to a free square beside the quarry. It waits when there is none |
| `Pursuit.make_room` | A creature beside its quarry steps to another free square beside it when a bandmate two steps off has no free square beside the quarry |
| `Pursuit.slip` | A creature that does not path, two steps off, takes a free square beside the quarry when a creature stands on its straight step |
| `Snapshot#nearby` | Bandmates beside a creature that is beside its quarry. `Game` fills it only for such a creature |

### Decisions

* **Hemmed means no free nearer square.** A creature with a free nearer square takes it, as before.
  Only one with none left sidesteps. A creature in a dead end is not hemmed, because nothing nearer
  is held by a creature.
* **The detour lasts twenty turns.** A detour that lasted one turn walked the creature a step
  round and then back to the blocker, because the next turn's map had no blocker in it. The
  blocker squares are stored on the monster and held for `Game::DETOUR_LASTS` turns. The flood
  limit is 40, so a detour longer than that finds nothing and the creature goes back to the band's
  map.
* **A sealed creature goes back to the band's map.** When the detour map does not reach the
  creature's own square, the detour ends at once. This is the corridor with nowhere round.
* **Blockers are read from the band's map.** A neighbor counts as a blocker when it is nearer the
  goal than the creature is. The character is excluded.
* **No new rolls.** Nothing here rolls, so no stream was added. Two runs on one seed stay identical.
* **The creature in front makes room.** A doorway with a corridor running past it, or a character
  just inside a room, leaves the second creature no way to a free square except through the
  first. The first gives up one swing to step along, and then two creatures swing every turn.
  Only a bandmate counts, and only one with no free square of its own, so the step happens once.
  A creature that surrounds and already faces a bandmate across the quarry keeps its square.
* **Near the quarry, a hemmed creature walks to a square it can reach.** The equal-distance step
  stepped back and forth when every square beside the quarry was taken. `Pursuit.sidestep`
  searches free squares within one step further out than the creature, and waits when none leads
  to a free square beside the quarry. Further than `Pursuit::CLOSE` steps off the old sideways
  step stays. Ties go to reading order, so a replay verifies.
* **A creature near the quarry sees the crowd.** `Snapshot#blocked` holds the squares beside a
  creature that something stands on. Within `Pursuit::CLOSE` steps of the quarry it also holds
  every creature within one step further out, so the search does not walk through them.
* **Saves.** `hemmed`, `avoiding` and `detour` have defaults, so an older save loads with every
  creature free.
* **The golden replay was recorded again.** Creatures walk differently, so its fingerprints moved.

### Measured

`bin/crystal-roguelike --trial 60 --seed 1`, before and after. The output is identical, line for
line.

| | Before | After |
| --- | --- | --- |
| Died | 46 (76%) | 46 (76%) |
| Gave up | 14 (23%) | 14 (23%) |
| Turns until death | median 118, range 8..1418 | median 118, range 8..1418 |
| Killed by | goblin 25, orc 21 | goblin 25, orc 21 |

The generator puts every creature in a band of its own and places them apart, so no `--trial` run
has two members of one band converging on the character. The feature does nothing there. The
specs are what show it working: two goblins behind a blocker in a corridor reach the character by
the loop, and three goblins in a line converge on all three squares beside a character in a
corner. A trial of the feature needs groups, which arrive with the swarms and species branches.

### Left undone

* A detour around a blocker that is itself a member waiting behind the same target can send the
  creature the long way round to the same queue. It is bounded by the twenty turns.
* Squares are not spread between members ahead of time. Two members pick the same nearer square
  and the second one sidesteps the turn after.

## Five floors and the amulet

### What was built

* Five floors, `floor-1` to `floor-5`. `Game#dig` digs a floor the first time it is asked for and
  answers the one in `World` after that. `World#at` finds a floor by depth.
* `>` on a down staircase puts the character on the up staircase of the floor below. `<` on an up
  staircase puts them on the down staircase of the floor above. Each climb takes a turn and writes
  a `climbed` event with the floor, the depth and the square.
* `<` on floor 1 leaves the dungeon, after asking, as before. `<` deeper down asks nothing.
* A creature standing on the staircase the character arrives on moves nobody. The character lands
  on the nearest free square.
* Nothing follows the character between floors. Only the floor the character is on ticks, so the
  floor they left stands still until they come back.
* Under floor 5 is `floor-6`, the amulet chamber. `Generator.chamber` builds it rather than digging
  it: 31 by 11, one room, the up staircase at the west end, the amulet at the east end, four lit
  sconces, no creatures. It rolls nothing.
* Picking the amulet up ends the run as a win. The ending screen says the character took it.
  The amulet is a proper name, marked by `ItemFacts#proper`, and the namer gives it no article,
  count or condition words. Each run names it with one of the ten names in `World::AMULETS`, and
  names the dungeon with one of the sixteen in `World::DUNGEONS`. `World.amulet` and
  `World.dungeon` pick them from the seed, each on a stream of its own, so no other roll moves and
  all 160 pairs can occur. The save holds both as `World#amulet_name` and `World#dungeon_name`, so
  a run keeps them if the lists change. A save without them takes the names its seed gives. Neither
  is in a fingerprint. A replay's header holds both as optional fields, and a rebuild from the
  header takes them. A header without them gives the names the seed gives. `Game` copies the
  amulet's name onto its lore for the namer. A new run's log starts with `Game.arrival`, which
  names both. `Play#start_as` puts "<name> enters the dungeon." after it and shows the opening as
  one batch. When the batch is taller than the log pane, the pane parks on its first row and the
  unread log hold waits until the person has paged to the end. A loaded run and a recorded run
  never hold at the start.
* The proving ground has no depth. Its down staircase still ends the run as a win, so
  `--no-generate` and every spec written against the shipped floor keep working.
* The first row of the sidebar reads `D2 Lv 1`. The rule under the map names the floor: `Floor 2`,
  or `The amulet chamber`. A floor outside the numbering gets no name.
* `Observation` carries `depth` beside `floor`, so a reader of an export does not parse the floor
  id. It is `nil` for a floor outside the numbering and the key is left out. The export format is 2.
  A format 1 observation has no depth and reads back with `nil`.

### Determinism

* Every stream a floor rolls on is named after the floor's id: `worldgen:floor-3`,
  `litter:floor-3`, `loot:floor-3:x,y` and `ammunition:floor-3:x,y`. The id holds the depth.
* `Game#dig` rolls on the run's root generator, the same one `Game.dug` digs floor 1 on. Floor 3
  of a seed is the same floor whether floor 2 was dug first or not. A spec digs it both ways and
  compares.
* `Game#enroll` numbers a new floor's things when it is dug, so an id depends on the order floors
  were visited. Floors are reached in order, and `Floor#==` does not compare ids.
* Floor 1 is now called `floor-1` and its spawns and loot changed, so the replay stream versions
  for `generator`, `litter`, `loot` and `ammunition` are 2. `golden.jsonl` was recorded again from
  scratch.

### Saves

* `World` holds every floor visited, and a save holds the world.
* A save written before this has one floor called `dungeon`. `World::LEGACY` counts it as depth 1
  and `World#at` looks floors up by depth, so the run goes on as floor 1 and floor 2 is dug below
  it.
* Save size grows with the floors visited, at about 120 KB a floor before the character's memory
  of it:

| floors | bytes |
|---|---|
| 1 | 114,177 |
| 3 | 371,365 |
| 6 | 702,980 |

### The spawn table

`Spawns::TABLE` in `spawns.cr` is a list of rows. A row names a `Kind` and a weight. The floors a
kind appears on are its own `Kind#depths`, so a depth range lives in one place. `Spawns.weights`
answers the rows whose kind appears at a depth, and the generator picks from them.

| kind | depths | weight |
|---|---|---|
| white slime | 1..3 | 40 |
| blue slime | 1..4 | 20 |
| red slime | 2..5 | 20 |
| green slime | 3..5 | 15 |
| goblin scout | 1..2 | 30, and 10 on floor 1 |
| goblin warrior | 2..4 | 45 |
| goblin shaman | 3..5 | 15 |
| orc | 3..5 | 15 |
| orc archer | 4..5 | 10 |

* Floor 1 holds white and blue slimes and goblin scouts. Orcs start on floor 3, and the archer
  joins them on floor 4, so the orc share grows with depth.
* `Spawns::Row#first_floor` gives a kind a different weight on floor 1. The goblin scout is the
  only row that sets it.
* A new kind is a new row and a `KindFacts` entry. A spec holds every kind to exactly one row.
* `Spawns::DENSITY` says, per depth, how often a room is inhabited and how many creatures it holds:
  40, 45, 50, 50 and 55 out of 100, with one or two creatures to floor 3 and one to three below.

Creatures per dug floor, averaged over 20 seeds, measured with the species table before kinds
were merged:

| depth | slime | goblin | orc |
|---|---|---|---|
| 1 | 46.2 | 51.9 | 0 |
| 2 | 47.7 | 54.1 | 13.6 |
| 3 | 51.9 | 56.4 | 15.2 |
| 4 | 59.4 | 70.3 | 34.9 |
| 5 | 68.1 | 72.5 | 38.2 |

### Loot gating

`Loot::GATES` in `loot.cr` is a list of rows. A row names an `ItemKind` or an `ItemClass` and the
shallowest floor it turns up on. A kind covered by a kind row and a class row waits for the deeper
of the two.

| kind or class | from floor |
|---|---|
| long sword, rapier, spear, shield | 2 |
| any wand | 2 |
| potion of haste, scroll of blessing | 2 |
| chain mail, wand of striking, scroll of haste monster | 3 |

* `Loot::SHARES` holds a kind to a share of another kind's weight by depth. The gates cannot do
  this, because a gate only says from which floor a kind appears and never until which. The potion
  of minor healing is 25 in 100 of the healing potions on floor 1 and 3 in 100 from floor 2 down.
  `Loot.gated` works its weight out from the potion of healing's weight in the same table, so the
  share holds in `Items::WEIGHTS` and in `Loot::SWALLOWED` alike. The weight a table lists for the
  kind (11 and 15) is what it gets where no depth is named. A spec samples the shares at floors 1
  and 3.
* The replay stream versions for `litter` and `loot` are 3 and 5, because both tables gained a
  row. `lore` is unchanged, since the new kind is last of the potions and the colours of the other
  two stay where they were. `golden.jsonl` was recorded again from scratch, because the items on
  floor 1 moved and its actions name items by id.
* `Loot::CEILINGS` caps a plus by depth: +1 on floors 1 and 2, +2 on floors 3 and 4, +3 on floor
  5. A minus is never capped.
* The gate and the cap apply to litter, to ammunition beside a ranged weapon, and to what a monster
  carries. `Items.random`, `Items.make` and `Loot.for` take the depth or the cap as an argument, and
  `nil` holds nothing back, so the tables read the same to a spec that passes none.
* A gated kind is left out of the table before the pick. The weights of what remains keep their
  proportions.

### The trial

* `--trial` reports the deepest floor each run reached, a row for how many runs reached each floor,
  and how many runs out of 100 ended anywhere but in a death on floor 1.
* `Trial::Bot` walks toward the nearest down staircase it remembers before it wanders. It looks
  every turn, so what it remembers is what it has seen.

Two hundred runs of at most 1500 turns from seed 5000, default kit:

| | |
|---|---|
| died | 127 (63%) |
| gave up | 73 (36%) |
| survived floor 1 | 37.5% |
| deepest floor, mean | 1.02 |
| reached floor 2 | 4 |
| reached floor 3 | 1 |
| killed by | goblin 122, slime 4, orc 1 |

The bot rarely finds a staircase down on a floor of 216 by 84 squares inside 1500 turns. The
deepest floor says more about how it explores than about how hard the floors are.

### The starting potion

The plan set a bar. If a character at level 1 on the default kit survives floor 1 at least 60 times
in 100 under `--trial`, the kit stays as it is. Otherwise it gains one potion of healing.

Floor 1 without orcs came in at 37.5, under the bar, so the kit holds a potion of healing. The
character knows what it is: `Game.start` marks the kind known in the run's lore.

The kit now holds a potion of minor healing, 1d4+1 against the 2d4+2 of a potion of healing, and
`Game.start` marks that kind known instead. The opening log line reads "You carry three spikes and
a potion of minor healing." The word "iron" is gone so the line fits 80 columns. The numbers in the
table above are from the potion of healing. The same 200 runs on seed 5000, with the full
dungeon and the minor potion:

| | potion of healing | potion of minor healing |
|---|---|---|
| died | 76 (38%) | 87 (43%) |
| survived floor 1 | 69.0% | 64.0% |
| killed by | goblin scout 57, giant ant 6, blue slime 5 | goblin scout 64, giant ant 7, blue slime 6 |

The floors differ between the two runs, because the loot tables changed the draws. The runs share
a seed and not a dungeon, so the five point drop mixes the smaller draught with different loot.

Two hundred runs of at most 1500 turns from seed 5000:

| | one floor, before | five floors, no potion | five floors, potion |
|---|---|---|---|
| died | 152 (76%) | 127 (63%) | 118 (59%) |
| gave up | 44 (22%) | 73 (36%) | 82 (41%) |
| survived floor 1 | 24% | 37.5% | 42.5% |
| deepest floor, mean | — | 1.02 | 1.03 |
| reached floor 2 | 4 won | 4 | 5 |
| reached floor 3 | — | 1 | 1 |
| turns until death, median | 101 | 114 | 137 |
| killed by | goblin 103, orc 43, slime 6 | goblin 122, slime 4, orc 1 | goblin 113, slime 3, orc 2 |

The potion moves survival five points and still leaves it under 60. `Trial::Bot` walks into every
fight and never retreats, so its survival is the pessimistic end. A goblin is still the fight that
kills a character on floor 1. The next lever is the goblin itself, which the species branch splits
into a weaker scout on floors 1 and 2 and the current goblin from floor 2.

### Left undone

* Creatures following the character up or down a staircase.
* Floor themes: terrain, inhabitants and loot chosen together per floor.
* The trial bot explores badly, so the deepest-floor numbers are a floor for comparison between
  builds rather than a measure of the game.

## Ten floors and the warlord

### What was built

* `World::DEEPEST` is 10. The amulet chamber is `floor-11`, `World::VAULT`.
* Floors 1 to 4 dig and stock as they did. Their creatures are the shallow end of the full roster,
  described under "The full roster on ten floors" below. Below floor 5 the shallow kinds give out
  one by one. Werewolves and stone golems hold floors 6 to 10, and floor 10 holds orcs, orc archers,
  werewolves and both golems.
* `Generator.growth` draws a floor below `Generator::GROWN`, floor 5, larger by `GROWTH`, 6 in 100,
  for each floor below it. Floor 10 is drawn 1.3 times `AREA`. The size stream is untouched, so a
  seed's floors 1 to 5 keep their sizes.
* `Spawns::DENSITY` gains rows for floors 6 to 10.
* `Loot::CEILINGS` and `Loot::FLETCHED` gain rows for floors 6 to 10. `Game::PURSE_GROWTH` adds 8
  to the largest gold pile for each floor below floor 5.
* `Advancement::DOUBLING` is 9. Thresholds double up to level 9 and grow by half after it: 3,840 for
  level 10, 5,760 for 11, 8,640 for 12, 12,960 for 13 and 221,433 for 20. Levels 1 to 9 are as they
  were.
* `Trial::Matchup::KITS` gains kits for floors 6 to 10, at levels 7 to 11. `BANDS` gains three orcs.

### Depths and weights

| kind | depths before | depths now | weight |
|---|---|---|---|
| white slime | 1..3 | 1..3 | 40 |
| blue slime | 1..4 | 1..5 | 20 |
| red slime | 2..5 | 2..7 | 20 |
| green slime | 3..5 | 3..8 | 15 |
| goblin scout | 1..2 | 1..2 | 30, and 10 on floor 1 |
| goblin warrior | 2..4 | 2..6 | 45 |
| goblin shaman | 3..5 | 3..7 | 15 |
| orc | 3..5 | 3..10 | 15 |
| orc archer | 4..5 | 4..10 | 10 |
| giant ant | 2..5 | 2..7 | 20 |
| violet jelly | 3..5 | 3..9 | 10 |
| orc warlord | | 11 | 1, never rolled |

| floor | inhabited | crowd | plus ceiling | +1 arrows | largest gold pile |
|---|---|---|---|---|---|
| 1 | 40 | 1..2 | +1 | 0 | 40 |
| 2 | 45 | 1..2 | +1 | 0 | 40 |
| 3 | 50 | 1..2 | +2 | 10 | 40 |
| 4 | 50 | 1..3 | +2 | 20 | 40 |
| 5 | 55 | 2..3 | +3 | 30 | 40 |
| 6 | 55 | 2..3 | +3 | 35 | 48 |
| 7 | 65 | 2..4 | +3 | 40 | 56 |
| 8 | 65 | 2..4 | +4 | 45 | 64 |
| 9 | 60 | 3..5 | +4 | 50 | 72 |
| 10 | 65 | 3..5 | +4 | 50 | 80 |

Twenty seeds from 1000, each floor dug and stocked, before the full roster. The section on the
full roster below has the numbers as the game stands:

| floor | area | creatures | experience on the floor | most common |
|---|---|---|---|---|
| 1 | 18,409 | 74.8 | 285 | white slime, blue slime, goblin scout |
| 2 | 18,880 | 113.1 | 526 | ant, goblin warrior, white slime |
| 3 | 20,539 | 143.6 | 872 | ant, goblin warrior, white slime |
| 4 | 20,395 | 163.8 | 1,242 | goblin warrior, ant, red slime |
| 5 | 20,506 | 203.6 | 1,572 | goblin warrior, ant, blue slime |
| 6 | 17,811 | 206.9 | 1,621 | goblin warrior, ant, red slime |
| 7 | 22,607 | 293.0 | 2,515 | ant, red slime, orc |
| 8 | 25,057 | 298.2 | 3,703 | orc, green slime, orc archer |
| 9 | 25,081 | 375.0 | 5,280 | orc, orc archer, jelly |
| 10 | 20,685 | 403.0 | 5,966 | orc, orc archer |

Floor 5 held 217 creatures and 1,734 experience before. Floor 6 is smaller than floor 5 in this
sample because the size draw is per seed and floor, and the growth is too small to hide that.

Ten winning saves from playtesting reached the amulet at level 6 to 9, with 535 to 4,911
experience against about 4,500 on the first five floors. The ten floors now hold about 23,600. A
character who kills a third to a half of that earns 7,900 to 11,800 and reaches level 11 or 12 by
floor 10 on the new curve. The old curve stopped at level 10 or 11.

### The full roster on ten floors

The thirteen kinds from the creatures branch fill floors 1 to 10. Their depths and stats are that
branch's. This pass changed only the density table and one weight.

| kind | depths | weight |
|---|---|---|
| rat | 1..3 | 20, and 10 on floor 1, crowd 2..4 |
| giant rat | 2..4 | 15, crowd 2..3 |
| skeleton, zombie | 2..5 | 12 each |
| wolf | 3..6 | 12, crowd 2..3 |
| boar | 3..6 | 12, crowd 1..2 |
| imp | 4..7 | 10 |
| giant snake | 4..7 | 10 |
| bear | 5..8 | 8 |
| gelatinous cube | 5..8 | 8 |
| werewolf | 6..10 | 8 |
| stone golem | 6..10 | 10 |
| iron golem | 8..10 | 24, raised from 8 |

* `Spawns::DENSITY` changed on floor 5 from 55 in 100 rooms with 1..3 creatures to 55 with 2..3, on
  floor 7 from 60 with 2..3 to 65 with 2..4, on floor 8 from 60 to 65, and on floor 10 from 60 to
  65. Floors 1 to 4 are untouched.
* The iron golem's weight is 24, so about half the inhabited rooms on floor 10 hold a lone golem.
  A golem is `alone`, so a higher weight puts fewer creatures on floors 8 to 10, not more.
* No draw moved. The tables changed only numbers a draw is compared against, so no stream version
  was raised.

Twenty seeds from 1000, each floor dug and stocked:

| floor | creatures | experience on the floor | most common |
|---|---|---|---|
| 1 | 83.6 | 286 | white slime, blue slime, rat |
| 2 | 125.2 | 562 | ant, goblin warrior, white slime |
| 3 | 156.2 | 936 | ant, goblin warrior, white slime |
| 4 | 159.7 | 1,252 | ant, goblin warrior, red slime |
| 5 | 217.3 | 1,902 | goblin warrior, ant, red slime |
| 6 | 179.4 | 1,976 | goblin warrior, ant, red slime |
| 7 | 287.3 | 3,620 | ant, red slime, green slime |
| 8 | 235.0 | 6,130 | green slime, orc, orc archer |
| 9 | 262.3 | 7,853 | orc, orc archer, werewolf |
| 10 | 274.8 | 7,561 | orc, orc archer, iron golem |

`script/floor-trial.cr` starts the cautious bot on the up staircase of each floor with that floor's
matchup kit and two potions of healing. Eighty seeds from 7000, at most 3000 turns, deaths out of
80. "Orcs only" is the run when this branch first merged, at 40 seeds and doubled. "Full roster" is
main with the thirteen new kinds and the armor step costs. "Tuned" is after this pass:

| floor | orcs only | full roster | tuned | killed most by, tuned |
|---|---|---|---|---|
| 1 | 10 | 15 | 15 | goblin scout 9 |
| 2 | 38 | 41 | 41 | goblin warrior 14, zombie 9 |
| 3 | 34 | 42 | 42 | wolf 9, orc 8, goblin warrior 8 |
| 4 | 52 | 55 | 55 | goblin warrior 16, orc archer 10 |
| 5 | 22 | 24 | 40 | orc archer 13, goblin warrior 7 |
| 6 | 22 | 45 | 44 | werewolf 16, goblin warrior 12 |
| 7 | 4 | 24 | 39 | werewolf 26, orc archer 6 |
| 8 | 12 | 27 | 31 | werewolf 18, iron golem 7 |
| 9 | 22 | 42 | 42 | werewolf 24, iron golem 9 |
| 10 | 12 | 17 | 19 | iron golem 8, orc 6 |
| chamber | 18 | 23 | 23 | orc warlord 11, orc 9 |

Floors 5 and 7 were the dips and now sit with their neighbors. Floor 10 stays low. Raising its
density to 70 rooms in 100 with 4..6 creatures moved it by nothing measurable, because the D10 kit
outfights orcs in any number the bot meets them in.

### The amulet chamber

* `Generator.chamber` builds a 49 by 17 floor. A 7 by 5 landing at the west end holds the up
  staircase. A shut door east of it opens into a 35 by 13 hall of stone floor with two rows of
  four granite pillars, eight lit sconces and the amulet at the middle of the east wall. The landing
  has one lit sconce. It still rolls nothing.
* `Generator.garrison` puts the warlord two squares west of the amulet, an orc on either side of
  him and an orc archer behind them. All four are one band, `floor-11-warlord`. Each rolls hit
  points on a stream named after the chamber and its square.
* `Game#dig` builds the chamber, garrisons it, equips the four from `Loot` and rouses the band.
  `Game#rouse` gives the band the whole chamber in its memory, sets it `Alert`, and writes a
  sighting of the character on the up staircase at the turn the chamber was dug. The band walks to
  the landing, opens the door and hunts once it sees the character. A band that never saw the
  landing has no route to it and stops at the door, which is why it is given the chamber.
* The warlord follows his band's patience of 80 turns, so a character who goes back up and returns
  soon finds them by the stairs. Nothing on the chamber ticks while the character is on floor 10.

### The warlord

* `Kind::OrcWarlord`, species orc, faction orc, size large, glyph `o` in `#FFC080` at 12:1 against
  the ground. 10d8+20 hit points, hide 5, strength 18, dexterity 12, constitution 16, speed 100,
  notice 12 with darkvision, patience 80, 250 experience. He opens doors, wields, and does not run.
* `Loot::OWN` gives a kind draws in place of its species' draws. The warlord always carries a long
  sword, chain mail, a shield, 100 to 200 gold and a light.
* `Game#herald` writes "Ulgroth, the orc warlord, comes to meet you. He guards the amulet, and his
  band is at his back." the first tick the character sees him. `Game#heralded?` holds that it was
  said, and a save holds it. It runs on the tick, after the bands notice, so it lands in the same
  place in the log in a replay.

### Measures

`--matchup` win rate, out of a hundred, for the new rows and the new kits:

| opponent | D5 | D6 | D7 | D8 | D9 | D10 |
|---|---|---|---|---|---|---|
| orc | 98.0 | 99.8 | 100 | 100 | 100 | 100 |
| orc archer | 97.0 | 99.7 | 100 | 100 | 100 | 100 |
| 3 orcs | 27.2 | 55.5 | 90.8 | 99.1 | 99.8 | 100 |
| orc warlord | 1.9 | 8.8 | 33.5 | 66.8 | 74.9 | 91.2 |

The warlord alone costs the D10 kit 20 of its 52 hit points on average, over 62 ticks.

`--trial 200` from seed 5000 is the same before and after, at 1500 turns and at 20000 turns with the
cautious bot, because the bot reaches floor 2 at most and floors 1 to 4 did not change. At 1500
turns 44 runs die and none get past floor 2. At 20000 turns 101 die and 22 reach floor 2.

A cautious bot started on the up staircase of each floor with that floor's matchup kit and two
potions of healing, 40 seeds from 7000, at most 3000 turns:

| floor | kit | died before | died now | killed by, now |
|---|---|---|---|---|
| 1 | D1 | 5 | 5 | goblin scout 4, white slime 1 |
| 2 | D2 | 19 | 19 | goblin warrior 11, ant 5 |
| 3 | D3 | 17 | 17 | orc 7, goblin warrior 4 |
| 4 | D4 | 26 | 26 | goblin warrior 10, orc archer 5 |
| 5 | D5 | 13 | 11 | goblin warrior 5, orc archer 4 |
| 6 | D6 | | 11 | orc 4, orc archer 4, goblin warrior 3 |
| 7 | D7 | | 2 | orc 2 |
| 8 | D8 | | 6 | orc archer 5, orc 1 |
| 9 | D9 | | 11 | orc 7, orc archer 4 |
| 10 | D10 | | 6 | orc 4, orc archer 2 |
| chamber | D10 | 0, 40 won | 9, 31 won | orc 5, orc warlord 4 |

The bot never retreats up the stairs and never fights in the doorway, so the chamber number is the
pessimistic end. Before this change the chamber was floor 6, empty, and was played with the D5 kit.

### Saves

* `Kind::OrcWarlord` is appended to `Kind`. No `Species` or `Faction` was added.
* A save from five floors deep that already holds `floor-6` holds the old chamber there. Its
  amulet still wins the run, and the floor is named "Floor 6". A save that has not been to floor 6
  digs a dungeon floor there and goes on to floor 10.
* `golden.jsonl` and `golden-sha256.jsonl` were recorded again, because the save gained
  `heralded`.

### Left undone

* Floor 10 was the least deadly floor below floor 1 for a bot with the matching kit, when its
  roster was orcs, orc archers and iron golems. Werewolves and stone golems now reach floor 10,
  and floor 10 has not been measured again since.
* The warlord has no ability of his own. A charge, a war cry that hastes the band, or rallying a
  fleeing orc would each need a rule the game does not have.
* The band does not keep to the hall. Once it has lost the character it goes back to sleep where it
  stands.

## Kinds of creature

`Kind` is a species and a variant of it. `Kinds::FACTS` holds one `KindFacts` per kind. `Species`
stays as the family: `Kind#species` names it, and `Species#default` names the kind a bare species
stands for. The default kinds carry the numbers the three species had before, so a floor file's
`j`, `g` and `o` and an old save mean what they always meant.

### The table

| kind | glyph | colour | size | hit dice | avg | AC | damage | speed | dark | light | weapon | depths | alone | xp |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| white slime | `j` | `#EEEEEE` | medium | 2d4+1 | 6 | 0 | 1d4 | 80 | no | 0 | none | 1-3 | no | 3 |
| blue slime | `j` | `#5CB8FF` | medium | 2d6+4 | 11 | 0 | 1d4 | 80 | no | 0 | none | 1-5 | no | 5 |
| red slime | `j` | `#FF5C5C` | medium | 2d4+1 | 6 | 0 | 1d8 | 80 | no | 0 | none | 2-7 | no | 6 |
| green slime | `j` | `#5CF05C` | medium | 2d6+2 | 9 | 0 | 2d6 | 80 | no | 0 | none | 3-8 | no | 10 |
| goblin scout | `g` | `#FFE040` | small | 2d4+2 | 7 | 0 | 1d4 | 110 | no | 40 | dagger, sling | 1-2 | yes | 5 |
| goblin warrior | `g` | `#A8E040` | small | 2d4+4 | 9 | 2 | 1d6 | 100 | no | 25 | short sword | 2-6 | no | 7 |
| goblin shaman | `g` | `#FF70FF` | small | 2d4+2 | 7 | 1 | 1d3 | 100 | no | 50 | none | 3-7 | no | 12 |
| orc | `o` | `#FF6850` | medium | 2d6+7 | 14 | 4 | 1d8 | 95 | yes | 20 | 90% drawn | 3-10 | no | 14 |
| orc archer | `o` | `#60E8E8` | medium | 2d6+4 | 11 | 3 | 1d6 | 95 | yes | 10 | bow | 4-10 | no | 16 |
| orc warlord | `o` | `#FFC080` | large | 10d8+20 | 65 | 5 | 1d10 | 100 | yes | 100 | long sword | 11 | no | 250 |

AC is the hide before the dexterity modifier. Light is the chance, out of a hundred, of carrying a
lit torch or candle. The spawn weights are 40, 20, 20 and 15 for the slimes, 30, 45 and 15 for the
goblins, and 15 and 10 for the orcs. A weight counts only against the other kinds at the same
depth.

### Decisions

* The glyph is the species letter for every kind. The colour names the kind. The colour lives in
  `Ui::Palette::MONSTERS`, keyed by `Kind`, because the model holds no styles.
* Every colour reads at a contrast ratio of at least 6:1 against the map ground `#0C0E12`. The
  lowest is the red slime at 6.4. The orc moved from `#E06050` at 5.5 to `#FF6850` at 6.8. Kinds of
  one species sit far apart in hue: white, blue, red and green slimes; yellow, lime and magenta
  goblins; red and cyan orcs. A spec holds every kind to 4.5:1 and every species to distinct
  colours.
* A creature the generator places rolls its hit points from its hit dice. A creature a floor file
  or a spec places starts at the average. `Monster#max_hit_points` is stored. A save without it
  takes the kind's average on load.
* A save names the kind as well as the species. A save without a kind loads as the species'
  default kind.
* A room's first creature is rolled from `Spawns.weights` at the floor's depth. A kind that appears
  alone has the room to itself. Otherwise the room holds one or two creatures of that species, drawn
  from the kinds that go about in company, and they share one band. Before this every creature had a
  band of its own.
* `Kind#depths` is where a kind's floors live. `Spawns::TABLE` holds only its weight. The
  generator reads the floor's own depth, so no floor draws from every depth.
* `Spawns::DENSITY` decides whether a room is inhabited and how large a crowd is. The kind decides
  whether the crowd is one creature or several. A room is placed once, as one band.
* A kind's swing cost is in `KindFacts#swing`. The orc and the orc archer swing at 120 and every
  other kind at 100.
* With every kind drawn on one floor, before depths were merged, the species shares of a room's
  first creature were 45% slime, 43% goblin and 12% orc. They had been 38%, 43% and 14%.
* A kind's `weapon` is carried every time. A kind without one draws from `Loot::WEAPONS` as often
  as `armed` says. Only the orc does. A creature still hits with its own damage dice rather than
  the weapon it holds.
* Blows land with the kind's verb: a blue slime chills, a red slime scalds, a green slime eats at.
* A shaman heals the most hurt goblin beside it for 1d4, never past full, then waits
  `Game::MEND_WAIT` turns. It does this in place of its action. It does not heal itself. The roll
  is on the `mend` stream. The line is written only when the character can see the shaman.
* `Game#cast_bolt` is the hook for a shaman's bolt. It answers false. A kind that `casts?` asks it
  first on each action.
* The replay stream versions for `generator` and `loot` are 3, one past the floors branch, and
  `mend` joined at 1. The golden replay was recorded again from its seed.

### What it did to a run

Two hundred trial runs from seed 5000, at most 1500 turns each, before and after, on the one floor
that stood for every depth:

| | before | after |
| --- | --- | --- |
| died | 152 (76%) | 119 (59%) |
| won | 4 (2%) | 4 (2%) |
| gave up at the turn limit | 44 (22%) | 77 (38%) |
| turns until death, median | 101 | 123 |
| squares from start, median | 18 | 22 |
| level reached, mean | 1.04 | 1.29 |
| gold, mean | 20.27 | 31.22 |

| killed by, before | runs | killed by, after | runs |
| --- | --- | --- | --- |
| goblin | 103 | goblin warrior | 56 |
| orc | 43 | orc | 26 |
| slime | 6 | orc archer | 14 |
| | | green slime | 9 |
| | | red slime | 7 |
| | | goblin scout | 3 |
| | | goblin shaman | 2 |
| | | blue slime | 1 |
| | | white slime | 1 |

Deaths fall by a fifth. Goblin warriors kill half as often as goblins did, because half of the
goblins are now weaker scouts and shamans. Orc deaths hold at about forty once archers are counted.
The red and green slimes are the first slimes that kill often. More runs reach level two, and more
of them survive to the turn limit.

### Left for later

* The shaman's bolt.
* A creature swinging the weapon it carries.

## Creatures that open doors, and spikes that stop them

Goblins and orcs open shut doors. Slimes do not. The character drives the three iron spikes in the
starting kit into shut doors to hold them.

### What was built

* `KindFacts#opens_doors` says which kinds open doors. It defaults to false. Every goblin and orc
  kind opens doors, and no slime does.
* A creature that walks into a shut door it can open opens it. That is its action, and it steps
  through on the next, the same as the character.
* A band whose members all open doors builds its `Descent` with `doors: true`, so it paths through
  a door it remembers as shut. A band with one member that cannot keeps the old rule, so no member
  is left behind at the first door.
* A creature walking round a blocker builds its own `Descent`. It crosses a shut door when that
  creature opens doors.
* `a` offers an iron spike once for each shut, unspiked door beside the character. `c` on a shut
  door offers the same spike behind a yes or no question. Driving one takes half a turn and one
  spike from the pack.
* A spiked door does not open from the far side. The attempt takes no turn. From the spiked side
  it opens, and the spike goes back into the pack, or to the character's feet when the pack is
  full.
* A goblin or orc on the spiked side opens the door too, and the spike drops at its feet. Monsters
  never drive spikes.
* A spiked door draws as `ǂ` in bright steel. The glyph is not East Asian Ambiguous.
* The examine pane calls a spiked door, seen or remembered, a "spiked door". The nearby pane names
  only the square underfoot, and a shut door is never underfoot.
* `--trial-doors` has the trial bot shut each door it walks through.

### Where a spike lives

A spike is a `DoorSpike` record in `Floor#spikes`, keyed by `Floor.spot`. It holds the spike item
and `side`, the direction from the door toward the square it was driven from. A creature at `from`
is held when the dot product of `from - door` with `side` is zero or less. A square beside the door
along the wall counts as the far side.

New `Terrain` members were the other choice. They would need a member for each side of each
orientation, the terrain mark is part of the floor file format, and the spike item would still need
somewhere to live. A record keeps the item and its id through a save.

### What a band knows

`Knowledge#barred` holds the doors found spiked against whoever holds it. A band member that walks
into one bars it for the band, and `Knowledge#crossable?` stops crossing it. The band's next descent
routes round the door or finds no way. With no way, pursuit falls back to walking straight, meets
the shut door and waits until its persistence runs out. Seeing or touching the door when it is no
longer shut takes it off the list.

The character's knowledge uses the same list. A route that meets a door spiked from the far side
stops crossing it after the first try.

`Memory#spiked?` records whether a remembered door had a spike in it, so the map draws a remembered
spiked door with the right glyph.

### Save files and fingerprints

`Floor::Stored#spikes`, `Knowledge#barred` and `Memory#spiked` are written only when they hold
something. A floor with no spike, and knowledge with no barred door, writes the bytes it wrote
before. Every fingerprint in an existing replay is unchanged, and the golden replay still verifies.
An old save loads with no spikes.

No new roll was added, so no new `Rng` stream was needed.

### What it did to the trial

The stock bot gives the same numbers before and after, to the digit, over `--trial 200 --seed 1`.
It never shuts a door, and a count of door attempts over 30 of those runs found none. The shut
doors the generator leaves never stood between a band that had noticed the character and the
character.

`--trial-doors` is the measurement. The same 200 seeds, with door opening switched off for every
species in a scratch build and then on as committed:

| `--trial 200 --seed 1` | Stock bot | Shuts doors, none open | Shuts doors, goblins and orcs open |
| --- | --- | --- | --- |
| Died | 150 (75%) | 140 (70%) | 144 (72%) |
| Won | 2 | 1 | 1 |
| Gave up | 48 | 59 | 55 |
| Median turns until death | 117 | 121 | 121 |
| Killed by goblin, orc, slime | 92, 56, 2 | 88, 49, 3 | 89, 52, 3 |

Shutting doors saves ten runs of the two hundred. Creatures that open them take four of those back,
all to goblins and orcs, which are the two species that open doors. The effect is small because the
bot only shuts a door it happens to walk through and never runs to one. A bot that retreats through
a door and spikes it would show the rule far more.

### What was left

* No bot spikes a door.
* A band that mixes kinds that open doors with ones that cannot keeps the whole band off doors.
  Every band holds one species today, and every kind of a species agrees, so no band is mixed.

### Breaking a door down

A shut door that will not open for the character can be broken. Today that is a door spiked from
the far side. `Game#stuck` is the one check for why a door will not open, and a lock would be a
second reason added there.

* A step into a stuck door is refused as before. `Ui::Play` then asks "Break it down?" with `n` as
  the default. A no changes nothing. A yes sends `Action::Break` with the direction, which swings
  once and makes the door the target.
* The target is `Game#forcing`, a `ForcedDoor` with the floor id and the square. It is in the save
  and the fingerprint, and it is written only while it is set. Every `Action::Move` into the target
  swings at it without asking. A walk in one direction, or a route, that reaches it swings too, and
  the line the swing writes stops the walk the usual way.
* The target is dropped when the door breaks, when the character is no longer beside it or is on
  another floor, when the door opens or stops holding, and on any blow between the character and a
  creature. `#fought_with` drops it, so a creature attacking and the character attacking a creature
  both count. `#perform` checks the rest after every action.
* A swing rolls `Combat.damage` on the character's melee dice, with the strength modifier and the
  weapon's enchantment and condition. There is no roll to hit. It costs `Costs.swing` for the
  weapon and calls `#jar` the way a swing at a creature does. "You hit the door." above half its hit
  points, "The door splinters." at half or below. Each swing records `Event::DoorStruck`.
* `Floor#battered` holds the hit points left in each damaged door, by `Floor.spot`. A door with no
  entry is whole. `Floor::Stored#battered` is written only when a door is damaged, so a floor with
  none writes what it wrote before.
* A whole wooden door has `Floor::WOODEN_DOOR`, 12 hit points. The expected swings to break one:

  | Weapon | Dice | Swings |
  | --- | --- | --- |
  | Dagger | 1d4 | 5.2 |
  | Short sword, the starting weapon | 1d6 | 3.9 |
  | Rapier, mace | 1d6+1 | 3.1 |
  | Long sword, spear | 1d8 | 3.2 |

* At zero the square becomes `Terrain::BrokenDoor`, written `/` in a floor file and drawn `/` in the
  door's wood color. "The door breaks!" records `Event::DoorBroken`. The spike falls on the square
  it was driven from, or in the doorway when that square is not passable. The hit point entry goes,
  and touching the square takes it off the character's barred list.
* A broken door is passable and transparent like an open door. `Terrain#door?` is true for it, so
  the chambers code keeps it as the neck between two rooms and a walk stops on it as on any
  doorway. It is not `open_door?` or `closed_door?`, so nothing closes it and nothing spikes it.
* `Game#legal` offers `Action::Break` for each stuck door beside an armed character.

#### Decisions

* **Bare hands are refused.** With nothing swung in hand, a step into a stuck door writes
  `Game::BARE_DOOR` and asks nothing. `Action::Break` refuses the same way. No turn passes. Fists
  roll 1d2, so a door would take eight swings or more, and a person would not choose that.
* **The crash is a noise.** Each swing at the door and the door giving way are sounds, made through
  the noise system in "Sound and noise". A band that hears one writes down where the character is
  and wakes.
* **Creatures do not break doors.** A goblin held by a spike waits behind the door the way it did
  before. Breaking doors for creatures would need a rule for when a band decides a door is worth
  the noise. `creature_opens` is unchanged, because a broken door is passable and never reaches it.

## Floors of many sizes and layouts

### Size

* `Generator.size` draws each floor's size on its own stream, `worldgen:<id>` then `size`. A floor
  dug again after a fault keeps its size.
* The area is `AREA` times two to the power of an exponent. The exponent is the mean of four rolls,
  scaled to run from -2 to +2. So the area runs from a quarter of 216 by 84 to four times it, on a
  bell centred on 216 by 84.
* The shape is picked by weight, as columns to rows: 1:1 30, 3:2 25, 2:1 20, 2:3 10, 3:1 10, 1:2 5.
  A floor three times taller than wide is left out, because the window is wider than it is tall.
* No floor is narrower than 32 or shorter than 20.
* Floors below floor 5 are drawn larger by `Generator::GROWTH` for each floor below it. The amulet
  chamber is built at a fixed 49 by 17.

### Layouts

`Generator::LAYOUTS` picks the layout per floor on the stream `layout`: tree 60, grid 20, cave 20.

* **Tree.** The binary space partition as before. Each cut is now joined through the two rooms, one
  on each side, whose middles are closest. The old tree joined fixed representative rooms, so a
  higher cut's corridor often retraced a lower cut's corridor one square over. That was 12 pairs of
  side-by-side corridors a floor.
* **Mirror.** Once the rooms and corridors are dug, every floor is mirrored across, down, both
  ways or neither, rolled on the stream `mirror`. Only the rock, the ground and the room list
  move, because nothing else is placed yet.
* **Grid.** Cells of `CELL`, 14 by 9, each holding a carved room. Each room is joined to its right
  and lower neighbor 65 times in 100. Any neighbors still in separate groups are then joined, in
  reading order, so every room is reached and most by more than one way.
* **Cave.** A cellular automaton over the area: 53 in 100 squares open at the start, four smoothing
  passes, a square with 5 or more rock squares among the nine around it turning to rock. Every body
  of 20 squares or more is kept and joined by a corridor to the nearest square of a larger one. The
  cave is divided into caverns of 20 by 10 for staircases, sconces and creatures. A cavern takes no
  doors.
* **Mixing.** A tree floor draws how many of its rectangles to fill another way: none 60, one 30,
  two 10. A rectangle at least 44 by 24 and no more than 40 in 100 of the floor is filled as a grid
  or a cave 35 times in 100 while any are left to fill.
* Every stream is named after the floor id and the rectangle, room or cell it is about. The id holds
  the depth, so a floor is the same whatever order floors are visited in.
* The replay stream version for `generator` is 4. The golden replay is recorded on seed 4272,
  because the random walk on seed 4271 dies before its 80 actions on these floors.

### The audit and retries

* `Audit.faults(floor, rooms)` reads only the squares, so it judges a floor however it was made.
* It faults: a staircase missing or doubled; any open square the up staircase cannot reach, shut
  doors crossed; a door without open squares on two facing sides; a creature, pile or fixture in
  rock; a stone corridor square with fewer than two ways off it; and, given the rooms, a room under
  4 by 3 or both staircases in one room.
* A square is part of a room when it lies in a block of 3 by 3 open squares. A corridor is any other
  square of stone floor or door. A cave's dirt dead ends are not corridors.
* `Generator.dug` digs up to `TRIES`, 6, times. Each retry derives its streams from `retry:<n>`
  under the floor's stream. The last try is kept whatever it holds, so a floor always comes back.
* Two corridors side by side are measured by `Audit.alongside` rather than faulted. A corridor is
  two straight lengths meeting once, so no corridor doubles back on itself.

### Staircases

The staircases of two floors do not line up. `Generator#stairs` rolls both staircases on the
floor's own stream over the floor's own rooms and caverns. Nothing reads the floor above or below.
A spec digs floors 1 and 2 on 40 seeds and finds no down staircase on the square of the next up
staircase.

### What the size touches

| Place | Finding |
|---|---|
| `Generator` | `COLUMNS` and `ROWS` are now the average. |
| `Route` | `LIMIT` of 320 steps was sized for 216 by 84. `Route.limit(floor)` is the floor's area. |
| Field of view, lighting, knowledge | read the floor's own size |
| Fingerprint, save, replay | walk the floor they are given |
| Map pane and scrolling | read `Floor#columns` and `Floor#rows` |
| `Observation` | builds its grids from the floor |
| Minimap | none exists |

Nothing else in `src` held 216 or 84.

### Density

`Spawns::DENSITY` rolls per room or cavern, and `Game::LITTER` is per hundred open squares, so both
scale with the floor. A tree leaf and a grid cell are about 110 to 130 squares. A cavern is 200, so
a cave holds about half as many creatures for its area. Ten floors of each size and layout:

| size | layout | creatures per 1000 open squares | piles per 1000 open squares |
|---|---|---|---|
| 108 by 42 | tree | 13.8 | 29.2 |
| 216 by 84 | tree | 15.4 | 29.8 |
| 432 by 168 | tree | 14.7 | 30.1 |
| 108 by 42 | grid | 11.6 | 29.9 |
| 432 by 168 | grid | 12.7 | 30.0 |

Those were measured with caverns of 14 by 8. A cave floor 1 killed the trial bot in 89 of 100 runs
with them, against 67 on a tree floor 1. Everything in a cave sees the character from further off.
Caverns of 20 by 10 brought it to 69.

### Measurements

`script/floor-stats.cr`, 1000 floors from seed 1 at depth 1. A loop is a body of rock no edge of the
floor touches. A large loop is one of 40 squares or more.

| | before | after |
|---|---|---|
| area, percent of 216 by 84 | 100 on every floor | p10 63, median 103, p90 169, range 31 to 324 |
| loops per floor, mean | 19.2 | 24.2 |
| large loops per floor, mean | 0.4 | 13.1 |
| corridors side by side | 12,031 pairs, every floor | 67 pairs, 63 floors |
| audit faults on the first try | 0 | 0 |
| unsound after retries | 0 | 0 |

By layout, after:

| layout | floors | loops | large loops | side by side |
|---|---|---|---|---|
| tree | 373 | 8.7 | 3.9 | 0.12 |
| grid | 189 | 34.6 | 33.8 | 0 |
| cave | 189 | 58.7 | 19.5 | 0 |
| tree and cave | 114 | 14.1 | 4.6 | 0.07 |
| tree and grid | 108 | 11.7 | 7.5 | 0.12 |
| tree, cave and grid | 27 | 17.8 | 8.6 | 0 |

Areas by band, after: 34 under 50 percent, 177 at 50 to 75, 258 at 75 to 100, 344 at 100 to 150,
145 at 150 to 200, 41 at 200 to 300, 1 at 300 or more. Shapes: 306 square, 226 wide 3:2, 219 wide
2:1, 96 wide 3:1, 85 tall 3:2, 68 tall 2:1.

The old tree was never loop-free. A corridor from one room's middle to another's crossed corridors
already dug, and each crossing closed a ring round a little rock. Almost all of those rings held a
few squares. A walk along one wall missed little on it. On a grid or a cave, a walk along one wall
misses most of the floor.

No floor of 1000 failed the audit before or after, so the retry has not been needed on a dug floor.
A spec forces it on a 12 by 8 floor with no room for two staircases.

### The trial

`--trial 200 --seed 5000` on a release build. Both columns use this branch's trial harness. Main
with the old harness gave the same numbers. Both were measured before kinds of creature and doors
that open were merged, so they compare with each other and not with later tables.

| | before | after |
|---|---|---|
| died | 122 (61%) | 141 (70%) |
| gave up | 78 (39%) | 59 (29%) |
| survived floor 1 | 40.5% | 35.0% |
| reached floor 2 | 6 | 16 |
| reached floor 3 | 1 | 0 |
| turns until death, median | 137 | 131 |
| squares from the start, median | 21 | 26 |
| gold, mean | 31.4 | 44.2 |
| killed by | goblin 117, slime 4, orc 1 | goblin 134, slime 6, orc 1 |

Floor 1 is harder by about five points. The same 200 runs by the layout and size of floor 1, dying
on floor 1:

| floor 1 | runs | died there |
|---|---|---|
| tree | 108 | 62% |
| grid | 46 | 65% |
| cave | 46 | 69% |
| under 75% of the average area | 52 | 59% |
| 75% to 130% | 100 | 62% |
| over 130% | 48 | 77% |

A large floor is the harder one: more creatures stand between the character and the staircase
down. More runs reach floor 2, because a small floor puts the staircase closer.

### Left undone

* The staircases are placed in any two rooms or caverns, however close. In a cave they can be a
  dozen squares apart.
* A cavern of the arrival zone holds no creature, but the cavern beside it may.
* Room shapes stay rectangles in trees and grids. A cave is the only irregular space.

## Creatures that run

A goblin or an orc below a quarter of its hit points runs from the character. It turns back once
it has more than half. A slime never runs.

### What was built

| Piece | What it does |
| --- | --- |
| `KindFacts#flees` | Says which kinds run. Every goblin and orc kind does, and no slime |
| `Monster#fleeing?` | Whether the creature is running. Saved, and false in a save that lacks it |
| `Monster#shaken?`, `#steadied?` | Below a quarter of its maximum, and above half of it |
| `Game#nerve` | Turns a creature to running before it acts, and says so. Turns it back on recovery |
| `Game#creatures_recover` | Gives every hurt creature one hit point every ten turns |
| `Pursuit.escape` | The first steps toward the best square it reaches before the character |
| `Pursuit.decide` | A running creature runs, shuts a door behind it, or swings when cornered |
| `Event::Fled` | The creature that turned to run |

### Decisions

* **Below a quarter, above half.** The two thresholds leave a band in between where a creature keeps
  doing what it was doing. A goblin warrior with 9 hit points runs at 2 and turns back at 5. A
  creature that healed from 2 to 4 is still running.
* **A place to run to, then the way there.** The character's last sighting is the goal of the
  band's `Descent`. A running creature floods out from its own square over the same knowledge, and
  enters only squares it reaches strictly before the character does. Of those it picks the one
  farthest from the character, nearest itself on a tie, and takes the first step of a shortest way
  there. Each square the flood reaches carries the first steps that lead to it, as one bit for each
  direction. A first step onto another creature is left out. A greedy step one square further from
  the character ended in a corner, because a door across the room is no further away at first.
* **The edge of what the band knows ranks above any known square.** A square beside one the band
  knows nothing about may lead to a corridor that runs on, so it beats a corner the band can see is
  a dead end. A square the character's map never reached ranks above both. Bands start a floor
  knowing nothing and learn only what their members see and feel, so a shut door usually has
  unknown ground behind it.
* **Light, then company, then direction.** Among first steps that lead to equally good squares it
  takes the one with the least light on it. A tie goes to the square nearest another member of its
  band, by squared distance. A tie after that goes to whichever direction `Direction` names first.
  Light is `Lighting.over` the floor's sources, worked out once a turn for the first running
  creature that asks.
* **Cornered means nowhere better.** A creature with no square it reaches first that ranks above
  its own swings when the character is beside it and the sighting is fresh. Otherwise it waits. A
  creature off the character's map has got away as far as the band can see, and waits there.
* **A door behind it.** A running creature whose kind opens doors shuts an open door beside it
  that is nearer the character than it is, unless the character is beside it. It does this before
  anything else, so a creature with nowhere further to go still shuts the door. Shutting takes the
  turn. A door with a creature, the character or an item in the doorway stays open. The band
  writes the door down as shut. A shut door is opened again the way any other is.
* **Messages.** "The goblin warrior flees!" when the character can see the creature turn. "The
  goblin warrior shuts the door." when they can see the door and could see the creature. "A door
  swings shut." when they cannot see the creature.
* **Recovery on no roll.** Every creature on the floor gains one hit point whenever the turn count
  is a multiple of ten, up to full. Nothing is rolled, so no stream was added. The hit points come
  back whether the band is awake or not, and a creature that recovers past half stops running even
  when its band has lost the character.
* **Saves.** `fleeing` has a default, so an older save loads with every creature standing its
  ground. The golden replay was recorded again, because hurt creatures now heal.
* **A spec helper changed.** The drops spec swung at a goblin until it was gone. A goblin now runs,
  so the spec kills it directly.

### The trial

The trial bot never chases. It walks toward the stairs or wanders, and swings at what stands beside
it. A goblin that runs away is left behind, so no run spends its turns on one, and the bot needed
no change.

`--trial 200 --seed 5000` on a release build, at most 1500 turns a run, before and after. Both were
measured before floors of many sizes were merged:

| | Before | After |
| --- | --- | --- |
| Died | 16 (8%) | 16 (8%) |
| Survived floor 1 | 93.5% | 94.0% |
| Turns until death, median | 264 | 265 |
| Killed by | goblin scout 9, white slime 4, goblin warrior 2, blue slime 1 | goblin scout 9, goblin warrior 4, white slime 2, blue slime 1 |

The deaths hold at sixteen. Two white slime deaths became goblin warrior deaths, and the survivors
of floor 1 rose by one run in two hundred. The bot seldom wins a fight against a goblin it does
not then walk away from, so little of the run reaches the rule.

### Left undone

* A running creature does not head for a shaman or a door on purpose. Band members and light are
  the only things it looks at.
* A creature does not call for help, and a band does not cover for a running member.
* Only the floor the character stands on recovers.

## Monsters that use their gear

Goblins and orcs hold a weapon and wear armor in slots, apart from what they carry. They fight with
it, and they pick up better gear they step on. Armor has a size, and only a wearer of that size can
put it on.

### What was built

* `Monster#gear` is a `Hash(Slot, Item)`, one item a slot, apart from `#carrying`. It uses the
  character's `Slot`, so a creature has melee, ranged, quiver and the five armor slots.
* `Monster#wielded`, `#ranged_weapon`, `#ammunition`, `#wand` and `#worn` read the slots.
  `#slot_for(item)` says where an item goes, or `nil`. `#ready(item)` puts it there and answers what
  came out. `#outfit(items)` readies what fits an empty slot and carries the rest.
* A creature with a weapon in hand hits with the weapon's dice, which carry its enchantment and
  condition, plus its strength modifier. `#to_hit` adds the weapon's aim. `#swing` is what
  `Costs.swing` says for the weapon. Without a weapon it hits with its kind's dice and swing, as
  before. `Game#perform` charges `Monster#swing` for a blow.
* `Monster#armor_class` is the kind's hide, plus the worn armor, plus the dexterity modifier.
* `KindFacts#wields` says which kinds ready gear. Every goblin and orc kind does. No slime does.
* `Game#equip` hands what `Loot.for` rolls to `Monster#outfit`. The weapon comes first in that
  list, so it goes in the hand. A scout's dagger and a warrior's short sword are wielded.
* `Game#rearm` runs at the start of a creature's action, before a bolt and a mend. A creature that
  wields and stands on something `Monster#better?` than what it holds takes it up, drops what it
  held on the same square, and spends a turn. It picks the first such item in the pile. Each later
  action can pick again, and each pick is a strict improvement, so it stops.
* The character is told when they can see the creature: "The goblin scout drops a dagger and picks
  up a short sword." An `Event::Rearmed` goes with the line.
* `Monster#drop_everything` answers the slots and the pack, so a kill drops both.
* `Game#lights` and the id index read `Monster#belongings`, which is the slots and then the pack.
* The examine pane has a row saying what a creature wields and wears. The tooltip on a creature in
  the `Seen` list says the same. The debug console lists the slots.

### Better

* A weapon is better when `Monster#offense` is higher: the mean of its damage dice plus the
  strength modifier, per 100 energy of its swing cost. The creature's own attack is the baseline
  when its hand is empty. A creature knows every enchantment and condition.
* Armor is better when its `Item#armor` is higher than what is in that slot, or the slot is empty.
  It must fit.
* A goblin shaman takes up a wand of striking when it holds none, or when the one it holds is
  spent. The wand goes in `Slot::Ranged`. `Game#cast_bolt` still answers false. Zapping it is the
  ranged branch's hook.
* Curses do not hold a creature. It drops a cursed weapon for a better one.

With a strength modifier of 0, a goblin warrior's own 1d6 at 100 is 3.5 per 100 energy. A long
sword at 3.75 beats it and a dagger at 3.33 does not. A goblin scout has strength 8, a modifier
of -1, so its own 1d4 at 100 is 1.5, its dagger is 2.0 and a short sword is 2.5. An orc's own 1d8
at 120 with a modifier of +2 is 5.42, and a dagger at 75 is 6.0.

### Sizes

* `Item` has a size. It is `nil` in the object for medium and for anything that is not armor, so a
  save holds the field only on small and large armor. An item written before sizes loads as medium.
* `Item#fits?(size)` is true for anything that is not armor, for armor of that size, and for a
  shield of any size.
* A shield of the wrong size loses `Item::MISFIT`, one point, from its rating. `Item#armor` takes
  the wearer's size and `Item#misfit` says what it loses. The character, a creature and the bot's
  observation all pass the wearer's size. A plain small shield gives the character 1 rather than 2.
* A large shield on a medium wearer loses the same point. The penalty is for any wrong size, so a
  large kind needs no new rule.
* The tooltip shows the loss as "armor 2 - 1 (wrong size)". A shield that rates 0 shows "armor 0"
  alone.
* `Size` is the creature size the silhouettes already use. Goblins are small, and the character
  (`Player::SIZE`) and orcs are medium. The armor an orc starts with or picks up is medium, so the
  character can wear it, and an orc and the character want the same armor.
* `Game#wear` refuses armor of another size, except a shield: "You cannot wear small leather
  armor, which was made for somebody smaller." `Event::Refused` carries `wrong_size`. `Game#legal`
  offers no wear for it.
* `Lore#name` puts the size before the kind when it is not medium: "a small cap", "large chain
  mail".
* `Loot.for` cuts armor for the creature it is rolled for. That rolls nothing.
* Litter armor rolls its size on the `sizes:<floor>` stream. The litter stream is untouched, so
  everything else on a floor lies where it lay before. `Items.sizes_at` picks the table from the
  nearest goblin or orc within eight squares. An orc is medium, so armor near one rolls on the
  table for anywhere.
* No kind is large, so no armor is cut large. `Size::Large`, the refusal to wear armor of another
  size and the shield's penalty stay, so a large kind needs only a row here.

| Where | Small | Medium | Large |
| --- | --- | --- | --- |
| Anywhere, and near an orc | 10 | 90 | 0 |
| Near a goblin | 60 | 40 | 0 |

### The oil of resizing

* `ItemKind::ResizingOil` is the first oil. It is `ItemClass::Potion`, so every screen that lists
  potions lists it. `ItemFacts#oil?` marks it. Known, it is "an oil of resizing".
* An oil's look comes from `Lore::OIL_LOOKS`, a pool of colors of its own: "a vial of green oil".
  `Lore::POOLS` deals the potions, wands, scrolls and then the oils on the one appearance stream,
  so the potions keep the looks they had.
* A save from before the oil has no look for it. `Lore#after_initialize` gives it the first look
  in its pool nobody has, which is "orange". That rolls nothing.
* `q` takes the oil like a potion. For an oil, `Ui::Play` asks "Put the oil on what?" and offers
  every other carried item, since the oil does nothing that shows before it is used.
  `Action::Quaff` carries the choice as `choice`. `Game#legal` offers one quaff per other carried
  item. With nothing else carried, the oil is poured out on nothing.
* The item menu row for drinking reads "put on something" on an oil.
* The oil is used up whatever it goes on, and the character learns what it is, as with a potion.
  Its blessing does nothing.
* `Effect::Resize` cuts armor that is not metal for the character: "Small leather armor grows to
  fit you." `Event::Resized` records it, with the size it had.
* Metal armor keeps its size: "The oil runs off the metal of small chain mail." Armor already the
  character's size and anything that is not armor say "Nothing about ... changes." Both are
  `Event::Fizzled` with `nothing_to_change`.
* `ItemFacts#metal?` is the only material. A kind is metal or it is not.

| Kind | Metal |
| --- | --- |
| Cap | no |
| Padded jacket | no |
| Leather armor | no |
| Chain mail | yes |
| Gloves | no |
| Boots | no |
| Shield | no, a wooden shield |

* An oil has no weight in `Items::WEIGHTS`. `Items.oiled` turns a potion or a scroll lying about
  into an oil `Items::OILED` (7) times in a hundred, on the `oils:<floor>` stream. The floor holds
  the same number of things, with the same ids, so a replay recorded before the oil still plays.
  The oil keeps the blessing the item rolled. A monster never carries one.
* The debug console's `spawn` takes a size: `spawn small shield`.

### Gates and ceilings

Monster starting gear and litter both roll through `Loot.gated` and `Loot.ceiling`, as the floors
branch left them. A spec rolls 300 scouts on floor 1 and finds nothing gated and no plus above the
ceiling. A creature only picks up what lies on its floor, which was gated when it was dropped.

### Ranged weapons and ammunition

`Slot::Ranged` holds a sling or a bow, read through `Monster#ranged_weapon`. `Slot::Quiver` holds
stones or arrows, read through `Monster#ammunition`, which answers only ammunition for the ranged
weapon in hand. `Monster#outfit` puts both there when `Loot` hands them over, because `Slot.for`
already names those slots. `Monster#better?` takes a ranged weapon of the kind's own
`Kind#ranged_weapon` into an empty hand, and ammunition for it into an empty quiver or one holding
the same. `Monster#ready` merges ammunition that stacks with the quiver rather than swapping it.

### Determinism and saves

* The only new roll is an armor size on `sizes:<floor>`. `Replay::Streams` gains `sizes`, now at 2
  since no armor is cut large.
* `Loot` draws what it drew before. The draws go into slots rather than the pack, which changes
  what a save holds and therefore every fingerprint. The golden replay was recorded again, and the
  six screen fixtures that show the proving ground's gloves were written again. Those gloves are
  medium, since no armor is cut large. The `sizes` stream is at version 2.
* `Monster#gear` is `nil` while it is empty, so a creature with nothing readied writes the bytes it
  wrote before. A save written before this branch loads each creature with its pack as it was and
  nothing readied. Such a creature fights with its own attack until it steps on something better.

### Measured

`--trial 200 --seed 5000` on a release build, before and after:

| | before | after |
| --- | --- | --- |
| died | 16 (8%) | 26 (13%) |
| gave up | 184 | 174 |
| survived floor 1 | 93.5% | 88.5% |
| reached floor 2 | 10 | 10 |
| turns until death, median | 264 | 263 |
| killed by | scout 9, white slime 4, warrior 2, blue slime 1 | scout 19, white slime 3, warrior 2, blue slime 2 |

The goblin scout is the change. Its dagger swings at 75 and its speed is 110, so it now attacks
about one and a half times for each blow the character lands. Its dagger is usually damaged, so
each blow is weaker, but the rate wins. Deaths to scouts double.

`--matchup`, 2000 fights a cell from seed 5000. The monster draws its starting gear from `Loot` at
the kit's depth, on a stream of its own. Win rates, before and after, for the rows that moved:

| kind | D1 | D2 | D3 | D4 | D5 |
| --- | --- | --- | --- | --- | --- |
| goblin scout, before | 94.2 | 99.4 | 100.0 | 100.0 | 100.0 |
| goblin scout, after | 87.2 | 97.6 | 98.8 | 99.3 | 99.9 |
| goblin warrior, before | 59.6 | 86.4 | 96.8 | 98.4 | 100.0 |
| goblin warrior, after | 62.2 | 86.4 | 94.6 | 97.0 | 99.8 |
| orc, before | 19.3 | 51.0 | 74.6 | 85.5 | 99.2 |
| orc, after | 20.4 | 51.2 | 75.0 | 82.0 | 98.0 |
| orc archer, before | 29.0 | 64.2 | 82.3 | 89.8 | 99.6 |
| orc archer, after | 25.2 | 59.3 | 77.5 | 85.9 | 99.2 |

Slime and shaman rows win at the same rates. The warrior is a little weaker on floor 1, where its
short sword is usually damaged, and a little stronger deeper, where armor and a plus appear. Orcs
move little either way. Armor makes them harder to kill, and a weapon that is often a damaged
dagger makes each blow weaker. The archer holds no bow yet, so it draws nothing but armor and gets
harder to kill.

### Left for later

* Monsters do not shoot, zap or throw. The ranged branch fills the ranged slot and `#cast_bolt`.
* A monster does not walk to gear it can see. It picks up only what it steps on in pursuit.
* Nothing weighs a weapon's chance to hit against its damage.
* A creature does not pick up a better item from a pile it was already standing on while asleep.
  A creature acts only once its band is awake.

## Monsters that shoot

Goblin scouts carry a sling and orc archers a bow. Each keeps its distance and shoots until its
ammunition runs out, then closes to melee.

### What was built

* `KindFacts#ranged_weapon` and `KindFacts#quiver` name what a kind shoots with and how much
  ammunition it carries. A scout has a sling and 1d4+1 stones. An archer has a bow and 3d6 arrows.
* `Loot.for` rolls the ranged weapon and the ammunition after every other draw, on the creature's
  own `loot` stream. The weapon rolls its condition and plus the way any carried weapon does. The
  whole stack of ammunition is +1 as often as `Loot::FLETCHED` says for the depth: never on floors
  1 and 2, then 10, 20 and 30 in a hundred.
* `Monster#ranged_weapon`, `#ammunition`, `#shooting_reach` and `#draw_shot` read and spend what is
  in its ranged and quiver slots. `Monster#outfit` readies both from `Loot`, as it readies every
  other piece of gear.
* `Pursuit::Intent::Shoot` joins `Wait`, `Step` and `Strike`. `Action#target` names the square.
* `Pursuit::Snapshot` gains `reach` and `clear`. `Game#plan` fills them. `Game#clear_shot?` asks
  `Flight` whether a shot would arrive, so a wall or another creature in the line means no shot.
* `Game#shoot` rolls with `Combat.aim` and `Combat.shot`, the sums the character's own shots use,
  moved out of `Player` so both sides share them. It costs the ranged weapon's swing: 100 for a
  sling, 120 for a bow.
* `Event::Shot` carries the ammunition's name, the direction the shot came from, and the shooter's
  id when the character can make it out.

### How a shooter decides

A creature with something to shoot and a sighting no older than `Pursuit::FRESH` decides in this
order.

1. Closer than `Pursuit::NEAREST` (3), it steps to the square farthest from the character, by steps
   and then by straight line. It does this only when that square is farther than where it stands.
2. The character beside it and nowhere to back away to, it swings.
3. A clear line and the character within `Pursuit::FARTHEST` (6) and its reach, it shoots.
4. Otherwise it walks as any other creature does. That brings it nearer or round to a clear line.

A creature from two squares with nowhere to go shoots. It shoots from six rather than from the full
reach of a bow. A shot from sixteen squares would come out of the dark with no answer.

### Where a shot lands

A hit lands at the character's feet. A miss flies on along the line for 0 to `Game::OVERSHOOT` (2)
squares past them, rolled on the `stray` stream keyed by the `combat` counter. `Flight` stops it
short of a wall. It lands under a creature it meets. A shot aimed at a square the character has
left misses without a roll and lies where it stopped.

### What the character is told

"The orc archer shoots an arrow at you from the east." when the character can see the shooter, "A
large shape shoots ..." when they see only its outline, and "Something shoots ..." otherwise. A
second line says whether the arrow hit and for how much. The direction is the first step of the
line from the character to the shooter.

### The matchup

A kind with a ranged weapon starts `Matchup::RANGE` (6) squares off with `Matchup::ROOM` (4)
squares behind it. The character walks in a square a turn. The monster follows the rules above,
counting the room as it backs away, and swings once cornered or empty. The table prints which kinds
start at range and with what.

`--matchup`, 2000 fights a cell, seed 5000, measured before monsters used their gear. Since then a
matchup monster draws its whole kit from `Loot` and readies it, the ranged weapon and its
ammunition included:

| Row | D1 | D2 | D3 | D4 | D5 |
| --- | --- | --- | --- | --- | --- |
| Scout win rate, before | 94.2 | 99.4 | 100.0 | 100.0 | 100.0 |
| Scout win rate, after | 57.2 | 88.8 | 98.6 | 100.0 | 100.0 |
| Archer win rate, before | 29.0 | 64.2 | 82.3 | 89.8 | 99.6 |
| Archer win rate, after | 10.9 | 35.2 | 62.6 | 78.0 | 98.8 |
| Scout damage taken, before | 4.1 | 3.0 | 2.4 | 2.5 | 1.1 |
| Scout damage taken, after | 9.4 | 9.2 | 7.8 | 7.3 | 4.1 |
| Archer damage taken, before | 10.3 | 10.2 | 9.8 | 9.8 | 4.9 |
| Archer damage taken, after | 11.5 | 13.8 | 14.4 | 14.8 | 8.4 |

Every other row is unchanged to the digit.

### What it did to the trial

`--trial 200 --seed 5000`, release build:

| Measure | Before | After |
| --- | --- | --- |
| Died | 16 (8%) | 51 (25%) |
| Gave up | 184 | 149 |
| Median turns until death | 264 | 218 |
| Mean level reached | 1.36 | 1.25 |
| Survived floor 1 | 93.5% | 76.0% |
| Reached floor 2 | 10 | 10 |
| Killed by goblin scout | 9 | 43 |

Floor 1 got much harder. A scout at speed 110 backs away as fast as the bot closes, and a
level-one character loses about half the fights against one. Floor 1 still clears the 60% mark the
levels branch set. Fewer stones, or a scout that stops backing away once hurt, would pull it back.

### Decisions

* The `+1` goes on the arrows rather than on the bow. It dies with the archer either way, and a
  +1 stack is the find a character can use with any bow.
* The ranged weapon rolls last on the creature's `loot` stream rather than on a derived stream.
  `Rng#derive` reads nothing from its parent, so a derived stream would give every creature rolled
  from one generator the same quiver. The `loot` stream version is 4.
* A monster's shot goes through `Game#announce` like the character's, so the screen draws it
  crossing the floor before the hit shows. See "Announced before it lands" under the shooting
  phase.
* `Game#cast_bolt` stays as it was. A shaman carries no ranged weapon, and the character's bolt is
  a wand's path rather than a shot's, so filling it here would be new code rather than this code.

### What was left

* A shaman's bolt.
* The trial bot neither shoots back nor picks up what was shot at it.
* A monster's shot is not drawn crossing the floor.

## Ants, jellies and flanking

Two new species, each with one kind, and a to-hit bonus for attackers on opposite sides of a
target.

### The kinds

| kind | glyph | colour | contrast | hit dice | avg | AC | damage | speed | depths | crowd | xp |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| giant ant | `a` | `#FFA040` | 9.5:1 | 1d4+1 | 4 | 2 | 1d3 | 130 | 2-7 | 3-5 | 3 |
| violet jelly | `J` | `#C8A0FF` | 9.1:1 | 3d4 | 8 | 0 | 1d6 | 60 | 3-9 | alone | 6 |

* Contrast is against the map ground `#0C0E12`. Both clear the 6:1 every other kind meets.
* Spawn weights: ant 20, jelly 10.
* The ant: small, paths, no light, no darkvision, does not open doors, carries nothing. Its band
  is `Sharing::Hive`. `Sharing` is not read yet, so this labels the band for when it is.
* The jelly: large, does not path, blunders straight like a slime, does not open doors. It draws
  coins and swallowed items like a slime.
* Both are new `Species` members, `Ant` and `Jelly`, because a species shares one letter.

### What was built

| Piece | What it does |
| --- | --- |
| `KindFacts#sharing`, `#surrounds`, `#splits` | The band's sharing, the flanking walk and the split |
| `Spawns::Row#crowd` | A room's crowd for that kind. `nil` reads `Density#crowd` |
| `Spawns.crowd` | The generator's one call for a crowd size |
| `Floor#place` | Makes a new band with the kind's sharing |
| `Combat.opposite`, `.flanks?`, `.flanking` | The flanking rule, with the hostility test as a block |
| `Game#strike`, `#attack` | Add the bonus. The line reads "from behind" |
| `Pursuit.encircle` | The ant's walk to a square across from a bandmate |
| `Game#creatures_split` | Counts turns and splits jellies |
| `Event::Flanked`, `Event::Split` | The two new lines as events. `Event::Attack#flanking` marks a flanked swing |
| `Trial::Matchup::Opponent` | A matchup row of one kind and a count |

### Flanking

* An attacker flanks when the square across the target from it holds another creature fighting
  the same target. Across is the attacker's square reflected through the target's, so diagonals
  count.
* A flanking attacker adds `Combat::FLANKING`, 2, to hit. Both of a pair get it.
* The rule does not care who the target is. `Game` supplies who counts as fighting it. For the
  character that is any awake creature. For a creature it is an awake creature of another
  faction. Every band is `Faction::Dungeon` today, so the character never flanks anything yet.
  The factions branch makes that test real.
* "You are flanked!" is written once a run, before the first flanking blow. `Game#flanked?`
  remembers it.
* A flanking blow that lands reads "The giant ant bites you from behind for 2."
* Ranged hits never flank.

### How ants surround

`Pursuit.encircle` runs before the swing. It applies to a kind that `surrounds?`, with a fresh
sighting, within `Pursuit::REACH` (2) squares of its quarry, with a bandmate beside the quarry.

* An ant already across from a bandmate stays and swings.
* Otherwise it looks for free squares beside the quarry across from a bandmate. It pairs only with
  a bandmate whose square sorts before its own, north to south then west to east. Of two unpaired
  ants one stays and swings and the other walks. Without that rule two ants chased each other's
  opposite squares.
* It walks a breadth-first map of free squares within `REACH` of the quarry. The quarry and the
  bandmates beside it are solid. It steps only when the step brings it nearer, so it cannot circle.
* The ant sees the other creatures only beside itself, so it can plan through a square a
  bandmate two away holds. The step then fails and the ant spends the turn.

Measured in specs on a lit 13 by 9 room, the character standing still. Turns until every ant that
can pair has a bandmate across the character:

| start | encircle | encircle off |
| --- | --- | --- |
| 4 ants in a corner block | 8 | never, in 60 |
| 3 ants in a row along a wall | 5 | never, in 60 |
| 5 ants in a row along a wall | 5 | never, in 60 |
| 4 ants through a one-wide gap | 12 | never, in 60 |
| 3 ants through a one-wide gap | 5 | never, in 60 |
| 5 ants through a one-wide gap | 11 | never, in 60 |

`Game::DETOUR` at 1, 2 and 3 and `DETOUR_LASTS` at 10, 20 and 40 gave the same turns in every
row, so both stay at 2 and 20. The hem and the sidestep bring ants to the ring. Encircle does the
rest.

### How a jelly splits

* After the creatures act each tick, every awake creature that `splits?` and is above half its
  hit points counts a turn on `Monster#bud`.
* At `Game::SPLIT_EVERY` (40) the count resets and the jelly splits, when the floor holds fewer
  than `Game::JELLIES` (6) jellies. The count is of the species, taken at split time. It is not
  derived from the floor's size.
* The copy goes on a free square beside it. It rolls its hit points from the kind's dice and joins
  the parent's band.
* The square and the hit points roll on the `split` stream, numbered by `Game#splits`.
* A sleeping jelly does not count. A jelly left alone does not fill its floor before the
  character arrives.
* "The violet jelly splits in two." is written when the character can see it.

### Saves and determinism

* `Game#splits`, `Game#flanked?` and `Monster#bud` are backed by fields that are `nil` until
  first set, and `nil` is not written. A run with no split and no flanking saves the bytes it
  saved before, so the golden replay's fingerprints did not move. Its header was written again
  for the stream table.
* `Streams::VERSIONS`: `generator` to 5, because the new rows change depth 2 and deeper and the
  floors branch had already taken 4. `split` joins at 1.
* Specs play two ant fights and two splitting jellies from one seed and compare fingerprints.

### The matchup

A single fight puts one creature against the character. That misrepresents ants, whose threat is
the band and the flanking bonus. `Matchup::BANDS` adds a "3 giant ants" row. The character swings
at one ant until it dies, then the next. The ants stand in opposite pairs from the start, and each
member of a pair adds 2 while two or more are alive. Single-kind cells roll on their old streams,
so no other row moved. Each ant draws its gear from `Loot` on a stream of its own, as a lone
creature does, and an ant carries nothing.

```text
win rate, out of a hundred
                      D1      D2      D3      D4      D5
  giant ant         97.8    99.8   100.0   100.0   100.0
  violet jelly      97.1    99.8   100.0   100.0   100.0
  3 giant ants      28.8    64.0    84.6    88.4    99.6

mean hit points the character lost
                      D1      D2      D3      D4      D5
  giant ant          2.3     1.4     1.1     1.3     0.4
  violet jelly       2.8     1.8     1.3     1.2     0.2
  3 giant ants      10.6    11.1    10.4    12.0     6.0
```

One ant is a slime. Three are an orc archer. The jelly row leaves out splitting, because a fight
is over in four turns and a split takes forty.

### What it did to the trial

`--trial 200 --seed 5000` on a release build, before and after. Both were measured before floors
of many sizes, running creatures, gear and shooting were merged:

| | before | after |
| --- | --- | --- |
| died | 16 (8%) | 17 (8%) |
| gave up at the turn limit | 184 (92%) | 183 (91%) |
| turns until death, median | 264 | 196 |
| survived floor 1 | 93.5% | 93.5% |
| reached floor 2 | 10 (5%) | 10 (5%) |
| deepest floor | mean 1.05, best 2 | mean 1.05, best 2 |

| killed by | before | after |
| --- | --- | --- |
| goblin scout | 9 | 9 |
| white slime | 4 | 4 |
| goblin warrior | 2 | 3 |
| blue slime | 1 | 0 |
| giant ant | 0 | 1 |

The trial bot rarely leaves floor 1, and no run reached floor 3, so no jelly was met. Ants killed
one of the ten runs that reached floor 2. Floor 1 is unchanged apart from flanking between two
slimes of one band, which moved one death from a blue slime to a later one.

### Left undone

* The character flanks only with a creature hostile to the target. "Creatures that fight each
  other" fills in who that is.
* Nothing reads `Sharing` yet.
* The proving ground floor file holds no ant or jelly. Only the generator places them.
* A monster does not prefer an approach square that flanks. Only an ant already within two squares
  of its quarry moves for it.

## Creatures that fight each other

Goblins, orcs and slimes fight each other as well as the character. A band notices a hostile
creature by the rule it notices the character by, and goes after the nearest hostile it knows of.

### Who is hostile to whom

| | goblin | orc | slime | ant | jelly | character |
| --- | --- | --- | --- | --- | --- | --- |
| goblin | no | yes | yes | yes | yes | yes |
| orc | yes | no | yes | yes | yes | yes |
| slime | yes | yes | another band | yes | yes | yes |
| ant | yes | yes | yes | another band | yes | yes |
| jelly | yes | yes | yes | yes | another band | yes |

* `Faction` gains `Goblin`, `Orc`, `Slime`, `Ant` and `Jelly`. `Faction#wild?` names the three that
  fight every other band, their own kind included. `Dungeon` stays, because an old save names it. A
  `Dungeon` band is hostile to the character and to nothing else, so an old save plays as it did.
* `KindFacts#faction` names each kind's faction. `Floor#place` gives a new band its first member's
  faction.
* `Faction#hostile?` holds the table. `Band#hostile?` adds that a band never fights itself.

### What was built

| Piece | What it does |
| --- | --- |
| `Game#spotting` | Pairs each creature with every hostile creature it notices this tick |
| `Game#creatures_cast` | The per-creature cast `creatures_look` already made, taken out so `spotting` reads it too |
| `Game#creatures_notice` | Writes a sighting per target, wakes the band, and forgets cold sightings one by one |
| `Knowledge.creature` | The sighting key for a monster, `creature-<id>`. The character keeps `player` |
| `Game#chases` | Each awake band's quarry and its fresh foes, worked out once a tick |
| `Pursuit::Snapshot#foes` | Squares of fresh hostiles other than the quarry. A member swings at one beside it |
| `Game#brawl` | One creature's swing at another, on the `brawl` stream |
| `Game#felled` | How many creatures other creatures have killed. The trial prints it |

### Decisions

* **Noticing a creature uses `Notice.notices?`.** The target's stealth and the light on its square
  go in where the character's would. A goblin in the dark does not see a slime in the dark.
* **The quarry is the nearest sighting.** Distance is king moves from whichever member is nearest.
  The character wins a tie, then the lower key. Freshness does not count, so a band can walk to a
  stale sighting next to it before a fresh one further off.
* **A member swings at any fresh hostile beside it.** The quarry comes first. Other foes follow, the
  character first. A foe is fresh within `Pursuit::FRESH` turns, the rule the character had.
* **Sightings go cold one at a time.** Each sighting older than the band's patience is dropped. A
  searching band with none left sleeps. With only the character tracked this is the old rule, turn
  for turn.
* **A dead creature is forgotten at once.** Every band on the floor drops its sighting, whoever
  killed it.
* **Being hit wakes the victim's band** and records where the attacker stands, as the character's
  blows do.
* **Messages.** "The orc hits the goblin warrior for 4." and the miss and kill lines are written
  only when the character makes out both creatures in full. A shape is not named, so nothing is
  said. The events go with the lines, so a recording learns of nothing the character did not see.
* **The readout.** A band that knows where the character is reads "hunting you" and "looking for
  you" as before. One that does not reads "hunting" and "searching".
* **No experience.** A kill by a creature drops the victim's gear on its square and awards nothing.
* **Streams.** Creature-on-creature swings roll on `brawl`, version 1, counted by `Game#brawls`. The
  character's own fights roll the same numbers they did. The golden replay was recorded again,
  because every band's faction is in the fingerprint and the header's stream table gained `brawl`.
* **`Sharing` is still not read.** Every band shares what one member sees with all of them.
* **A monster shoots only at the character.** A band after another creature gives its shooters no
  reach, so they fight it hand to hand. Shooting at a creature needs `Game#shoot` to hit, report
  and provoke a creature, which it does not do yet.
* **Flanking reads the faction table.** `Game#against?` asks `#hostile?`, so a creature fighting the
  character's target from across it gives the character the flanking bonus. A swing between two
  creatures takes no flanking bonus.
* **A running creature runs from the character.** Its band may be after another creature. Once the
  band knows where the character is, `Game#plan` hands a running creature the character's
  sighting and a `Descent` toward it, and it runs uphill from that. A band that has never seen the
  character runs from its own quarry.

### What a line costs

The character's own cast stays the only cast an asleep floor makes. No cast was added.

* An awake creature already cast a field of view each tick for `creatures_look`. That cast is now
  made first and read twice. A creature that cast answers from its own field.
* Symmetric shadowcasting means a creature standing in another's field has a line back to it. An
  asleep creature is seen by an awake hostile's field for free.
* Two creatures that neither cast have a line when both stand in the character's field and
  `Line` crosses nothing opaque between them. That is one Bresenham walk per pair, and only for
  pairs the character can see.
* Two asleep creatures out of the character's sight never notice each other. A floor does not wake
  itself up before the character arrives.

This is cheaper than the radius-limited line check that was proposed for bands out of the
character's view, because those bands are awake and their casts are already paid for. The notice
reach bounds the distance, so no separate radius is applied.

The first build looked each band up by its string id, and the floor by its own, for every pair. That
put the turn at 1.98 ms. Looking each creature's band up once and comparing bands by identity
brought it to 1.68 ms.

| Twenty trial runs from seed 5000, 27,630 turns, release | ms a turn, three runs |
| --- | --- |
| Before | 1.63, 1.60, 1.60 |
| After | 1.68, 1.69, 1.67 |

The timing section above was measured by hand with `xctrace`, and no tool for it is in the tree.
These numbers come from a scratch program that times `Trial::Bot#turn` over those twenty runs, the
two builds run alternately. `Game#sight` is still most of a turn.

### What it did to a run

`--trial 200 --seed 5000`, release, before and after. Both were measured before floors of many
sizes and the rest of wave 2 were merged:

| | before | after |
| --- | --- | --- |
| died | 16 (8%) | 13 (6%) |
| gave up at the turn limit | 184 | 187 |
| turns until death, median | 264 | 133 |
| survived floor 1 | 93.5% | 95.0% |
| reached floor 2 | 10 | 10 |
| killed by creatures | not counted | 24 |

| killed by, before | runs | killed by, after | runs |
| --- | --- | --- | --- |
| goblin scout | 9 | goblin scout | 8 |
| white slime | 4 | white slime | 3 |
| goblin warrior | 2 | goblin warrior | 2 |
| blue slime | 1 | | |

Twenty-four creatures died to other creatures over two hundred runs. The generator places each
room's creatures as one band, in rooms apart, so two bands seldom stand in sight of each other.
Three runs fewer end in a death, and the median turn of death halves.

### Left undone

* A ranged monster does not shoot at another creature.
* A band's quarry ignores how fresh a sighting is.
* A creature runs only when badly hurt, and only from the character. It does not judge a losing
  fight or run from another creature.
* `Sharing` is not read, and bands have no languages.

## Replay submission

A recorded run can be sent to the developer, with the save it was written with. `Submit` is the
module. It is a feature of the base game, and the test build differs only in having it on by
default.

### What was built

| Piece | What it does |
| --- | --- |
| `Submit.arrange` | Decides whether this process sends. Asks once through `Consent`, and only when stdin is a terminal |
| `Submit::Consent` | The `autosubmit` file in the state directory, `yes` or `no` with a time. The text of the question |
| `Submit::Parcel` | One send, as a directory `<log>-<seq>` holding `meta.json`, a gzipped copy of the log and, after a save, a gzipped copy of the save |
| `Submit::Outbox` | The `outbox` directory the parcels wait in. `#flush` sends each one and removes it when it went |
| `Submit::Client` | The upload protocol. Asks the upload URL for a presigned form for one file, then posts the file as that form |
| `Submit::Progress` | The progress line for each piece on standard error. `Counter` wraps the request body and counts reads, `Reporter` draws, `.line` renders |
| `Submit::Meta` | Version, platform, outcome, turn, seed, character and log identity, sent beside each log |
| `Submit.log_id` | 32 hex digits from the header's start time, seed and name, so a run carried on in another process keeps its identity |
| `Submit.saved` | Called by `Save::Store#write`. Packs the log and the save as sequence number of the pause. The save of a run that is over goes into the parcel `Submit.closed` packed |
| `Submit.closed` | Called by `Replay::Log#finish` when a footer was written. Packs the log as one past the last pause |
| `--autosubmit`, `--no-autosubmit` | The switch. `--submit-url` is hidden and names another server for a run |

### Decisions

* **Parcels are packed during the run and sent after it.** `Cli#run` flushes the outbox once the
  terminal is handed back, so a send never holds up a turn, and a line per parcel stays in the
  scrollback. A process that dies leaves its parcels for the next one.
* **Copies are taken when the parcel is packed.** What is sent is the run as it stood at the save or
  the end, whatever the live file does afterwards.
* **The sequence number is the pause number.** A save is `seq` of its pause, and the end of the run
  is one past the last pause. Both are read from the file, so they rise across processes without
  any state of their own. The save written once the run is over has no pause, because the footer
  closed the log first. `Replay::Log#ending` names the footer's parcel and the save is packed into
  it, so the last parcel of a finished run holds the log and the state it ended in.
* **Agreeing turns recording on.** A build that would otherwise record nothing records to the test
  logs directory once the person says yes, since there is nothing to send without a log.
* **The question is asked before the terminal is taken over**, in plain text on stdout, so it stays
  in the scrollback and reads the same with or without `--character`. Enter alone is no.
* **The body is streamed so it can be counted.** `Client#upload` builds the form in memory, names
  its `Content-Length`, and posts it through a `Progress::Counter`. The bytes on the wire are the
  same as for a string body. The total on the line is the form's size, a little over the file's.
* **A terminal gets a bar, anything else gets a line.** On a terminal the line is redrawn with a
  carriage return as the percentage moves. Otherwise each piece writes one line when it is done. A
  write that fails turns the line off and the upload goes on. There is no `--quiet` flag, and under
  `--no-autosubmit` nothing is sent, so nothing shows.
* **The address is a constant.** `Submit::ENDPOINT` is empty until the upload stack exists. An empty
  address sends nothing and says nothing, and parcels wait.
* **The meta carries the person's settings.** `Submit.settings` writes each `Options::SETTINGS` key
  with its value, so a setting added later is sent with no change in `Submit`. Text settings are
  left out, because they hold what the person typed. `Session#reported` adds `theme` (a built-in
  name or `custom`), `terminal.columns` and `terminal.rows`. A process without options, such as
  the bot, sends no `settings` key. Saves, replay logs and events files do not change, and a meta
  without settings still reads.

## The events file

Every recorded run writes the events it emits to a file beside its replay log, one JSON line each,
gzipped. The file is `<log stem>.events.jsonl.gz`, so `run.jsonl` has `run.events.jsonl.gz`.
`Events::Writer` writes it and `Replay::Log` opens, pauses and closes it with itself.
`--no-events` turns it off. A parcel carries a copy as `events.jsonl.gz`, and its meta says
`"events":true`.

### Lines

| Line | What it holds |
| --- | --- |
| `header` | `format` (1 today), `game_version`, and `log`, the id `Submit.log_id` gives the replay log |
| An event | `turn`, `floor` (the depth), `kind`, the event's own fields, its facts, and `text` last |
| `stats` | The character's numbers, after any event that moved one |
| `stat_changed` | One stat that moved, with its old and new values and the cause |
| `pause` | `pause` and `turn`, written with each pause in the replay log |
| `resume` | `pause`, `turn` and `game_version`, when a run is carried on from a save |
| `footer` | `turn` and `outcome`, when the replay log gets a footer |

Header, pause, resume and footer lines have a `type`. Event and stats lines have a `kind` and no
`type`. An event line parses as its `Event` class once `floor_id` is read back as `floor`.
`Event::Climbed` names the floor's id `floor`, and the line already uses that name for the depth.

### Facts

The game's `Event`s hold only what the character knows, because a bot reads `Game#events`. Each
event also carries `Event#facts`, which its JSON leaves out and the writer merges into the line. A
fact never replaces a field the event has.

| Kind | Facts added |
| --- | --- |
| `attack` | `attacker_species`, `target_species`, `roll`, `weapon`, `launcher`, `left`, and `attacker` for a shooter the character could not see |
| `slain` | `attacker` when a creature killed it, `attacker_species`, `target_species`, `weapon`, `launcher` |
| `over` | The same, for a death |
| `climbed` | `level`, and `hp` as current and maximum |
| `picked_up`, `used`, `identified`, `learned` | `item_facts` |

* A species is the creature's kind as its JSON spells it, such as `goblin_warrior`. The character
  is `player`. The events' own `species` and `killer_species` fields stay the labels they were.
* `roll` is `{"dice":"1d6+1","total":4}`. A miss rolls no damage and has the dice alone.
* `left` is the target's hit points after the blow, the character's or a creature's.
* An item is `kind`, `count`, `enchantment`, `blessing` and `condition`, plus `known` with one flag
  each for `kind`, `enchantment` and `blessing`. The kind flag comes from the lore and the blessing
  flag from `Item#blessing_known?`. Enchantment is always known today. A creature's item has no
  `known`, since nothing it holds is the character's to learn.

### Stats

A `stats` line holds `level`, `ac`, `hp_max`, `to_hit`, `damage` as dice, `damage_bonus`,
`ranged_to_hit` and `ranged_damage` when a ranged weapon is readied with ammunition it shoots,
`pace` as the speed, and `attributes`. Current hit points and gold are left out. The attack and
heal lines give the hit points, and the gold events give the gold.

The writer checks the numbers after every event and again once the action is written. A line is
written when they differ from the last line, and always after `climbed`, `level_up` and `over`.
`cause` is the kind of the event that moved them, the action's `t` when no event did, and `start`
or `resume` for the line that opens a session.

### Stat changes

A `stat_changed` event is in `Game#events` and in the file. It holds `stat`, `old`, `new` and
`cause`.

```json
{"turn":41,"floor":1,"kind":"stat_changed","stat":"hp","old":14,"new":11,"cause":"attack"}
{"turn":7,"floor":1,"kind":"stat_changed","stat":"ac","old":0,"new":2,"cause":"readied"}
```

| Stats | Values |
| --- | --- |
| `hp`, `hp_max`, `experience`, `level`, `gold` | Integers |
| `strength`, `dexterity`, `constitution`, `intelligence`, `stealth` | Integers |
| `ac`, `to_hit`, `pace` | Integers. `pace` is `Pace#speed`, as in the `stats` line |
| `damage` | Melee dice as a string, such as `1d6+1` |
| `ranged_to_hit`, `ranged_damage` | An integer and dice, or `null` with no ranged weapon and ammunition it shoots |

* **When.** `Game#perform` reads the stats as it starts, after every event it records, and once
  the action is done. Each stat that differs from the last reading gets one event, in the order of
  the table. Nothing outside `#perform` records one.
* **Cause.** The kind of the event just recorded, since the game records an event right after the
  change it describes. A blow is `attack`, wearing armor is `readied`, a potion or regeneration is
  `healed`, and a level up is `level_up` for all of level, `hp_max`, `hp` and `experience`. A kill
  that gains no level gives `slain` for the experience. A change with no event after it, within
  the action, takes the action's `t`.
* **Replays.** The readings come from the game's state, so a replay of the log records the same
  events. They are left out of the save and of `Game#fingerprint`.
* **The `stats` line stays.** It holds the whole set at once, and its `cause` is never
  `stat_changed`.

### When lines are written

* **An action's lines wait for the replay log.** They are written when the log writes the action. A
  refused action is not in the log, and its lines are dropped. So is anything emitted outside
  `Game#perform`. A replay of the log rebuilds the same lines.
* **A pause ends a gzip member.** The file reads whole after every save. A process killed between
  saves loses the lines since the last one.
* **A resume appends.** A run carried on from a save goes on in the file beside its log, after a
  `resume` line naming the pause. A file whose last member was cut off is first written again from
  the lines that read whole. Lines between that pause line and the resume line are a branch the
  save went back past, and a reader drops them. A log that starts afresh starts a new events file.
* **The client skips an events piece a server refuses.** A server that answers 400 to the request
  for an events form does not take them yet. The rest of the parcel still goes.

`spec/fixtures/events/run.events.jsonl` is 25 lines of one headless run, unzipped.

### Rebuilding the file

`replay events LOG` writes the events file a replay log would have had. `Replay::Backfill` rebuilds
the run the way `Replay::Verifier` does and gives it a `Backfill::Sink` as its log. The sink is a
`Replay::Log` that writes no replay file, so `Game#perform` hands `Events::Writer` each event and
each action at the moments the live game did. A rebuilt file unpacks to the same lines as the live
one. `--out PATH` names the file.

* **Pauses, resumes and footers.** Each one in the log writes the same line. A footer followed by
  a resume closes the file, and the resume opens it again in append mode.
* **A run that spans versions.** The command stops at the header or the first resume whose
  version, without its `+g` build, is not this binary's. It prints the turn and that version to
  standard error and exits 3. That version's binary goes on with `--from-save FILE --from-turn N`.
  It loads the save, skips to the resume on turn N, and appends to the file without a header.
* **A run that differs.** A checkpoint, pause or resume that does not match, or a refused action,
  stops the command with the turn on standard error and exit status 2.

## The update check

`Update.notice` asks GitHub for the latest release and answers one line naming it and its address
when it is newer than `VERSION`. `Cli#run` prints the line before the terminal is taken over and
again after the run, where the person reads the outcome. `--no-update-check` skips it.

* **Once a day.** The answer is kept in `latest-release` under the state directory with the time it
  was fetched, and GitHub is asked again only when that is more than a day old. A failed fetch is
  not kept, so the next run asks again.
* **Three seconds.** Connect, read and write each wait three seconds and no more. A machine with no
  network loses that once a day and nothing else.
* **Newer means a greater `X.Y.Z`.** A build whose version is ahead of the latest release is a build
  of unreleased work and hears nothing, which is what makes a release version the only kind that
  is told. A version with a suffix is never newer than anything.

## The what's new screen

The title screen offers the release notes, and `--whats-new` prints them. Both read `NEWS.md`,
which `WhatsNew::NEWS` embeds when the game is compiled, so a binary carries the notes for every
release up to its own.

`WhatsNew.sections` splits the file at its `## [X.Y.Z]` lines, newest first. It joins wrapped
lines, drops backticks and keeps bullets and `###` headings as blocks. `WhatsNew.lines` wraps the
blocks to a width, and `WhatsNew.text` joins them for the command line.

* **Last run.** `LastRun` keeps the version in `last-version` under the state directory, beside
  `latest-release` and `autosubmit`. The file holds the version and the time it was written, and is
  written only when the version changes.
* **What is shown.** `WhatsNew.since` gives every section newer than the last run. When there is
  none, or no file, it gives the newest section alone.
* **When it is recorded.** `WhatsNew.arrive` reads the last run, then writes the current version.
  The run, or `--whats-new`, is shown what was newer than the version before it. `--no-save` reads
  the file and does not write it. `replay view` never calls it.
* **The screen.** `Ui::NewsPage` is `Ui::Help` with the notes for rows, so it scrolls the same
  way. The title menu gets a row on `W` only when `Play#news` has sections. Closing the page puts
  the title menu back.

## The colour requirement, and the terminal report

The palette is greys. A terminal found to have sixteen colours folds them onto black, dark grey and
white, and the two lit shades of a wall land on black, so the wall disappears as the flicker moves.
Rather than draw that, `Session.open` and `Session.view` read `Terminal#capabilities` as soon as
termbuf has probed, hand the terminal back without drawing when `Color256` is missing, and print
`Ui::Screen.too_few_colors` to stderr. The message names the depth found and the variables
detection read, since those are what a person can change.

`--dump-terminal-info` is hidden. It prints one line of JSON with the build and
`TermBuf::TerminalInfo.gather`, which is written in `TermBuf` under `termbuf_ext/` as an extraction
candidate. The report carries which streams are terminals, the size, the variables detection reads
that are set, the capabilities the environment alone suggests, the probed capabilities, the
terminal's own name when it gave one, warnings, quirks, and the names of the processes above this
one. The probe runs the way `Terminal.open` runs it, in raw mode on the alternate screen, and the
terminal is handed back before the line is printed. The process chain comes from `ps`, which is
compiled out on Windows.

## Exploring, and travelling to a square

`X` walks the character toward what they have not seen. `_` puts a cursor on the map, and `Enter`
walks to the square under it. Both are walks in the sense `G` is. Each step is a whole turn, and the
walk stops when something is worth stopping for and says why.

### Chambers

`Knowledge#chambers` cuts what somebody knows of a floor into chambers and the passages between
them. `Chambers` holds the cut.

* A square is open when it and the eight squares around it are all known ground. Ground is walkable
  and is not a door.
* Open squares that touch, across all eight ways, flood into one chamber. A door and a corridor one
  or two squares wide hold no open square, so they cut chambers apart.
* The walkable squares beside a chamber's open squares join it. That takes in the ring of floor
  along a room's walls. A square beside two chambers goes to the first in a fixed order.
* The flood stops at the lines of a grid of 24 by 24 squares laid from the floor's corner. A room
  larger than a cell, and a cave, is several chambers.
* A chamber's id is its anchor, the first of its open squares in reading order.
* A chamber holds its squares, its exits, the chambers it touches across a grid line, the items
  remembered on it, and whether any square of it borders a square not yet seen.
* Every other crossable square is in a `Passage`. A passage holds its squares, the chambers it
  touches, its junctions and its dead ends.

### Decisions about chambers

* **Built from knowledge.** The cut reads `Knowledge` and never a `Floor`, so it answers what the
  character believes. A band's knowledge cuts the same way.
* **Cached on a revision.** `Knowledge#revision` counts changes to what is known of the ground. A
  square seen for the first time counts, and so do a changed terrain, a changed top item, an
  opening and a door found barred. A square looked at again and found the same counts nothing.
  Walking over known ground asks for the cut every step and gets the same object back. The cut is
  not in a save. The revision is, for `Explore::Circling`, and neither is in a fingerprint.
* **Flat arrays.** The cut copies the knowledge into arrays over the floor once and works on those
  rather than on string keys.
* **A seen chamber is fixed.** Every square beside a seen chamber is known. Nothing learned later
  can change which of its squares are open, so its squares and its anchor hold. A chamber still
  being found takes a new anchor when a square earlier in reading order turns out to be open. The
  grid keeps that inside one cell, and the anchor depends on that chamber's own squares alone.
* **Ids, not numbers.** Two chambers are never numbered in the order they were found. Learning one
  part of a floor leaves the ids of every other part as they were.

### Explore

`Explore.route` plans the way. The goal is the nearest frontier square, which is a crossable square
beside a square not yet seen. Nearest is in steps over known ground, flooded with `Descent` from the
character, with shut doors counted as crossable. The character's own square is never the goal.

A room partly seen keeps the character in it. `Explore.within` is the chamber the character stands
in, or the first one beside them where they stand in a doorway or the neck of a cave.
`Explore.room` adds every chamber joined to it across a grid line. While that room has a frontier
square in reach, the goal is chosen from those. The way there keeps to the room's squares.

A passage holds the character the same way. On a square no chamber holds, while the passage has a
frontier square, the goal is chosen from those, and the way there keeps to the passage.

### Piles

A square remembers its whole pile. `Memory#item` is the top item, which the map draws and which
every older caller reads. `Memory#under` is the rest, bottom first, and `nil` when the top item
lies alone. `Explore.wanted` asks `Memory#holds?` of every item, so arrows the quiver takes are a
goal when a dagger lies on them.

* **Old saves load.** `under` is written only when it holds something. A memory without it reads
  as one with nothing under the top item.
* **Fingerprints move only for piles.** A square with one item or none writes the bytes it wrote
  before. The golden replay still verifies without being recorded again.
* **One regard covers the pile.** The character is as far from every item on a square as from any
  of them. A closer look is kept while the top item is unchanged, as before.
* **Detection writes a pile.** Item detection and treasure detection write each square once with
  everything they found there. They used to write one item at a time, so the last one won.
* **Unchanged.** `Explore.unread`, the sightings `v` walks to, the pile announced underfoot and
  the panes still read the top item.

Cost, in a release build, on a dug floor of 14,450 squares with every square known. The pile was
three items on each of 40 or 400 squares. Medians of 200 runs, or 50 and 20 for the fingerprints.

| Measure | 40 before | 40 after | 400 before | 400 after |
| --- | --- | --- | --- | --- |
| `Knowledge#see` on every square | 7.0 ms | 7.1 ms | 7.2 ms | 7.1 ms |
| `Game#look` | 0.061 ms | 0.061 ms | 0.111 ms | 0.122 ms |
| Streamed fingerprint | 9.7 ms | 9.9 ms | 10.7 ms | 11.3 ms |
| Canonical fingerprint | 22.2 ms | 22.5 ms | 24.3 ms | 26.4 ms |
| Save | 1,067 KB | 1,080 KB | 1,282 KB | 1,404 KB |

### The small side first

Of the frontier squares a rule chooses from, explore takes the one with the least unseen space
behind it. A dead end or a pocket beside the character is seen while they stand by it. It is not
left to walk back to across the floor at the end. Distance breaks a tie, and reading order breaks a
tie of both.

* `Chambers#behind` estimates the unseen space behind a frontier square. It counts the unseen
  squares joined to the square, or to the squares beside it, across the four sides of a square.
  Joined means without crossing a square already seen.
* The count stops at `Chambers::BEHIND`, 16 squares. Every larger region counts the same.
* Only a square within `Explore::REACH`, 4 steps, is ranked by its estimate. A square farther off
  counts as large, so distance alone orders it.
* The rule orders the candidates of each rule that picks a frontier square. These are the room
  being swept, the passage being followed, and the whole floor. Piles worth taking still come
  first, and the item too far off to read still comes last.

### Decisions about the small side

* **Unseen rock counts.** Nobody knows yet which unseen squares are rock. A pocket is small only
  when seen squares close it in all the way round. Space with no seen edge between it and the rest
  of the floor reaches the cap.
* **One flood a cut.** One pass over the floor numbers the bodies of unseen squares and their sizes.
  Each frontier square adds up the bodies it is in or beside. The pass runs when the cut is made, so
  its cost does not grow with the length of the frontier. The cut is cached on the knowledge's
  revision, and the estimate is cached with it.
* **Four sides, not eight.** Two seen squares that touch only at a corner still close a pocket.
* **A small cap and a short reach.** The estimate tells a pocket beside the character from open
  ground, and does no more. With no reach and a cap of 64, explore crossed rooms to see one square
  and came back, and a full explore of a cave took up to 43 percent more steps. The measurements
  are below.
* **The sweep keeps to the room.** The way to a square of the room being swept floods over the
  room's squares alone. A way that left the room through a doorway put the character on a passage
  square. There the passage rule turned them back to the doorway, and the walk went round until
  the cycle guard stopped it. Release 0.4.2 stopped this way on one dug floor in eighteen with 103
  frontier squares left.
* **Stateless.** The estimate reads the knowledge alone, and the order reads the estimate and the
  distance. A replay plans each step again and gets the same goal.

### Measured, the small side

A release build. Six seeds, 4272 and 1 to 5, each dug as the three layouts, eighteen floors, all
explored to the end with every creature taken off.

| Build | Steps | Floors finished |
| --- | --- | --- |
| Release 0.4.2 | 53,794 | 17 |
| The sweep kept to the room | 55,114 | 18 |
| That and the small side first | 55,204 | 18 |

The floor 0.4.2 left unfinished took 2,131 steps once it could finish. Without that floor the three
builds take 53,116, 52,989 and 53,073 steps. The rule changes how long a whole floor takes by less
than one step in five hundred. A cave changes most, from 71 fewer steps to 52 more.

Larger settings cost more steps.

| Cap | Reach | Steps |
| --- | --- | --- |
| 16 | 3 | 55,141 |
| 16 | 4 | 55,204 |
| 16 | 6 | 55,620 |
| 16 | 12 | 55,937 |
| 64 | 12 | 56,253 |
| 64 | 24 | 57,989 |
| 64 | Unbounded | 62,198 |

On seed 4272's three floors one step took 5.3 to 5.9 ms before and 5.9 to 6.0 ms after, over
two runs each. The cut of the whole known floor took 3.9 to 5.1 ms before and 4.2 to 4.8 ms after.

Each step is an `Action::Explore`, written `{"t":"explore"}`. The rule plans the way again and
takes its first step. A shut door there is opened, a creature there stops the step, and with
nothing left to see the character is told so and no turn passes.

`Game#exploring` builds the walk, `Game#stride` takes one step of it, and `Game#explore` steps it
to the end. The character looks after every step of an explore or a travel, so each step is
planned over what the last one showed.

| Stop | What is written |
| --- | --- |
| A creature comes into view | `You stop. A goblin warrior comes into view.` |
| The character is hurt | `You stop. You have been hurt.` |
| A pile underfoot | `You stop on what is lying here.` |
| Nothing left to see | `There is nothing left to see on this floor.` |
| A square stood on twice with nothing learned | `You stop. You have been here already.` |
| A line in the log | The line itself |
| A creature in the way | The line `G` writes, such as `The goblin warrior is in the way.` |

### Travel

`Action::Travel` carries the square, written `{"t":"travel","target":[x,y]}`. Each step plans
`Route.chosen` from where the character stands and takes its first square, so what the walk sees on
the way can shorten it. A travel stops on what stops a route walk, and adds three lines of its own.

| Stop | What is written |
| --- | --- |
| On the square | `You arrive.` |
| No way at the first step | `You know no way there.` |
| No step nearer later on | `You can get no nearer.` |

`_` starts `Ui::Aiming::Travel`. The examine cursor goes on the character, the movement keys move
it, and the way to the square under it is lit as it moves. `Enter` walks there. `Escape` or a second
`_` puts the cursor away. `f`, `t` and `z` loose only their own shots, so pressing one while
picking a square starts aiming that instead.

A second click on a square walks it the same way. It used to walk the route worked out at the first
click, as moves.

### Decisions about the walks

* **A step is an action, and the walk is not.** A `G` run records the moves it expands into. An
  explore or a travel records one `explore` or `travel` per step, and a replay plans each one
  again. The plan reads the knowledge, the position and the field of view, all of which a replay
  rebuilds, so `replay verify` plays it the same way. A walk stopped by a key leaves the steps it
  took and no more.
* **Planned twice, worked out once.** The walk plans a step to know whether to take it, and
  `#perform` plans it again. `Game#planned_route` keeps the last answer, keyed on the floor, the
  turn, the position, the knowledge object and its revision.
* **The stop lines are written by the walk.** They come from `Game#stride`, outside `#perform`, so
  a replay does not write them. The log is not in the fingerprint, which is what lets a line be
  written outside `#perform` at all.
* **An explore stops on every pile.** A travel crosses a pile already on the map, the way a route
  does. An explore picked no square, so whatever it steps onto is news.
* **A cycle stops the walk.** The plan is a function of the run, so an explore that stands on a
  square it stood on before, with the knowledge at the same revision, would go round the same way
  forever. The walk keeps those pairs and stops with `Halt::Spent`. Cutting rooms by the grid made
  such cycles before `Explore.room` joined the pieces again. The guard is for the dark, where
  walking learns nothing.
* **Offered while there is something reachable to do.** `Game#legal` offers `Explore` when a
  frontier square, wanted pile or unread item is reachable over known crossable ground. A frontier
  must also pass explore's light rule. A travel takes any square, so it is not on the list, the way
  a shot is offered only at creatures in sight.
* **The format number stays.** `Replay::FORMAT` is still 3. A file holding neither verb reads as it
  did. A build from before this cannot parse a file holding either one, and says so.

### Going round with nothing learned

A bot on seed 5023 at d802fb6 sent `explore` from turn 5,330 to the end of its run. The character
walked between (108, 11) and (112, 10), eight turns a lap, and saw nothing new. The walk's
`Halt::Spent` guard does not reach this, because each `explore` from the protocol is a walk of its
own.

* **The cause.** A loaf at (118, 9) was read from (112, 10), six squares off. Walking west, the
  character saw it again from (108, 11), ten squares off and past `Regards::READING`. The loaf
  was a turn older. `Knowledge#see` keeps the better regard only for an item equal to the one
  remembered, and `Item#==` compares age. The memory took the older loaf for another item and
  fell back to `Regard::Kind`, so `Explore.unread` listed it again and explore turned back. Once
  the loaf was read, the goal was the next unread item, a pile at (91, 87), and explore turned
  west again. At turn 4,931 the unread goals were already three pieces of food re-listed this
  way: the loaf, a rat corpse and a pile under a goblin scout's corpse. `Knowledge#revision`
  stayed at 13,140 the whole time, because a regard is not a change to the map.
* **The fix.** `Item#alike?` is `#==` without the age. `Knowledge#see` and `Game#regard_of_item`
  compare by it. With it, the same replay on d802fb6 runs as before to turn 4,931, and then
  explore has nothing left and is no longer offered.
* **The guard.** `Explore::Circling` watches every explore step, from the protocol and from a walk
  alike. `Game#planned_route` asks it before it plans. Its key is the square and a sight number
  over what a plan reads beyond the map: the unread items, the fountains wanted, and whether the
  character carries a light. `Circling.sight` makes the number with FNV-1a over those values,
  because `Object#hash` is seeded per process and the number goes in a save. Its ground is the
  floor, the revision and the count of pickups and drops. A change of ground starts the watch
  again, and so does a step that lands anywhere but where the plan said.
* **Turning away.** The first square that comes round adds every goal headed for since the watch
  began to `Circling#avoid`. `Explore.route` takes `avoid` and leaves those squares out of the
  piles, the frontier and the unread items. Each later time adds the goals since the time before.
* **Giving up.** After `Circling::TRIES`, three turns away, the next square that comes round stops
  explore with `Halt::Circling`, the last member. So does a plan that finds every goal avoided.
  The line is "You stop. You keep coming back to the same places." `Game#explorable?` is false
  until the character stands somewhere else or the ground changes, so a bot is not offered
  `explore` again on that square.
* **Same as the other halts.** The halt reaches a bot as `Event::Stopped` with `halt` set to
  `circling` in the reply to its `explore`. The event stream holds no explore halt, because a
  stopped explore takes no turn and is not recorded. No stream version moved.
* **Checked on seed 5023.** The replay played on d802fb6 with the guard and without the fix.
  Explore stopped with `Halt::Circling` on (108, 11) at turn 5,102, and once more after each
  later `eat` or `quaff` changed the pack.
* **In the save, not in the fingerprint.** A save holds the whole watch as `circling`: the
  ground, the squares stood on with their sight numbers, the goals, the landing square, the last
  square and turn watched, the tries, the avoided goals and the square given up on. It also holds
  the two numbers the ground reads, `pack_moves` on the game and `revision` on each
  `Knowledge`, which saves did not hold before. A run loaded at any point then goes on as one that
  never stopped. A spec saves and loads a forced circle while it watches, after one turn away,
  after two and once given up, and the run after the load matches step for step, fingerprints
  included.
* **Old saves.** A save without `circling` loads with a fresh watch, and one without
  `pack_moves` or `revision` loads them as zero. A watch is started afresh on its first step
  either way, so the zeros never meet a watch that read other values.
* **Fingerprints unchanged.** `circling` and `pack_moves` join `Fingerprint::UNCOUNTED`.
  `Knowledge#revision` is nested, so `Fingerprint.counting?` is new. It is set while either
  scheme writes, and a field marked with it is left out at any depth. All three follow from the
  actions before them, which a replay plays again. Leaving them out keeps every recorded
  fingerprint, the golden fixtures included, as it was.

### Measured

A release build, on seed 4272's first floor, 170 by 85, with every creature taken off.

| | Time |
| --- | --- |
| The cut of the whole floor, known | 4.5 ms |
| One plan of an explore over it | 4.4 ms |
| One step of an explore, the whole floor through | 5.1 ms |

The whole floor took 2,672 steps for 5,651 walkable squares. Six seeds dug as each of the three
layouts, eighteen floors, all explored to the end with nothing else to stop them.

| Stop | Count |
| --- | --- |
| A pile underfoot | 1,172 |
| A line in the log | 292 |
| Nothing left to see | 18 |
| A cycle | 0 |

### Left undone

* An explore picks nothing up. It stops on a pile each time it steps onto one, including a pile it
  stopped on before.
* A creature in the way stops the walk. Neither walk plans round it.
* A travel to a square the character has not seen is refused from the keyboard, as a click on one
  is.
* Monster bands do not use chambers yet.

### Files

`src/roguelike/chambers.cr` holds `Chamber`, `Passage` and `Chambers`. `src/roguelike/explore.cr`
holds `Explore`. `Knowledge` gained `#revision` and `#chambers`. `Action` gained `Explore` and
`Travel`, `Halt` gained `Explored` and `Pile`, and `Event` gained `Stopped`. `Game` gained
`#exploring`, `#travelling`, `#explore` and `#travel`. `Observation` gained `chamber` and
`chamber_seen`. `Ui::Keys.exploring` is the new group on the help screen. The specs are
`spec/roguelike/chambers_spec.cr`, `spec/roguelike/explore_spec.cr` and
`spec/roguelike/ui/exploring_spec.cr`.

### Explore settings

`Explore::Settings` holds the parts of explore a player or a bot can change. The defaults are the
rules above.

| Key | Default | Range | What it does |
| --- | --- | --- | --- |
| `reach` | 4 | 0 to 24 | `REACH`. Zero ranks every frontier square by distance alone |
| `pocket` | 16 | 1 to 16 | The most of `Chambers#behind` that tells two squares apart |
| `gold` | on | | Walk to gold the character remembers |
| `pickup` | on | | Walk to what `Game#auto_takes` takes |
| `unread` | on | | Walk to an item too far off to read, once nothing is left to see |
| `rooms` | on | | The room rule. A partly seen room is swept before it is left |
| `passages` | on | | The passage rule. A passage is followed to its end |
| `stop_creature` | on | | A creature coming into view stops the walk |
| `stop_hurt` | on | | Losing hit points stops the walk |
| `stop_attacked` | off | | An attack, hit or miss, stops the walk. `Halt::Attacked` |
| `stop_item` | on | | An item not seen before coming into sight stops the walk |
| `stop_message` | on | | A line in the log stops the walk |
| `stop_stairs` | off | | The stairs down coming into knowledge stops the walk. `Halt::Stairs` |
| `drop_rot` | on | | A wait or an explore step drops rot while nothing threatens. See Food chores |

The first seven change which squares `Explore.route` and `Explore.going?` pick. The stops change
only where `Game#stride` ends a walk of `X`. A travel and a visit keep every stop.

`Game#explore_settings` holds them. `Action::Configure`, written
`{"t":"configure","explore":{...}}`, replaces them whole. A field the line leaves out takes its
default. It takes no turn, a number out of range refuses it, and `Game#legal` never offers it.

`Explore::Settings.parse` reads the text form, `key=value` pairs split by commas. `stop=` names
the stops to keep, joined by `+`, and turns the rest off. `--explore` takes this form.

### Decisions about the settings

* **Game state, not a preference.** The route settings change which squares a replayed `explore`
  line walks to, so the run holds them and a recorded action changes them. That is the reasoning
  of the pickup filter. The stops do not reach `#perform`, since a replay holds one line per step
  whatever stopped the walk. They are kept with the route settings anyway, so a save carries the
  whole of how its character explores and a bot changes everything in one action.
* **`options.json` holds the defaults.** `Options#explore` is what a new character starts with.
  `Ui::Play` sends it as a `configure` when the character enters the dungeon. A character carried
  on keeps its own, unless `--explore` was typed.
* **A page of its own.** The options screen has one "Explore" row that opens a second
  `OptionsScreen` with the thirteen rows. On one page the form grew taller than the box, and the
  shard's help line shrank to one row, which hid the note naming a flag.
* **Play edits the character.** During play the page shows and changes the character's settings,
  each change one `configure`. From the title screen it edits `options.json`. A change in play does
  not write the file.
* **Nothing moves for the defaults.** `Game#explore_settings` is `nil` while it holds the
  defaults, so a save and a fingerprint are as they were. The golden replay verifies unchanged.
* **The plan is forgotten.** A `configure` clears `Game#planned_route`'s cache, whose key holds
  nothing the settings change.
* **The cap stays 16.** `Chambers#behind` counts to `Chambers::BEHIND` and caches the count with
  the cut. A smaller `pocket` is a `min` in `Explore.smallest`. A larger one would need a count
  per setting.
* **The protocol is unchanged.** The bot's headless server reads any `Action` by its `t`, so it
  passes `configure` through. No observation field was added. A bot knows what it sent.

## Temporary effects in the character pane

A haste, a slow and a blindness each get a bar under the experience bar while they run. The bar
reads like the experience bar, with the effect's name and the turns left written over the fill.

* **One reading.** `Lasting.on` reads the timers where the game keeps them, `Pace#hasted`,
  `Pace#slowed` and `Player#blinded`, and answers one `Lasting` per running effect in
  `Lasting::ORDER`. `Player#lasting` is that reading. Nothing in the game reads it, so it changes
  no outcome.
* **Turns.** A haste and a slow count ticks and a blindness counts turns. `Game#tick` advances the
  turn and wears all three down, so a tick is a turn and the number on the bar is in turns.
* **The full mark.** The game keeps only the turns left. `CharacterPane` keeps the most each running
  effect has had left and draws the bar as a share of it. A longer reading sets a new mark, so a
  second potion of haste fills the bar again. The mark is dropped when the effect ends. A run loaded
  mid-effect starts its bars full.
* **Rows.** `CharacterPane#effects` has one `Meter` per status in `CharacterPane::BARS`, each
  hidden while its effect is not running, inside a panel that is hidden while none are. The label
  column is blank, so the bars line up with the ones above.
* **Colors.** `haste_bar`, `slow_bar` and `blind_bar` are theme colors in the Bars group. Each is
  light, so `Palette.readable_on` puts dark text on it, and each is far from `empty`.

### Pills

Only a haste, a slow and a blindness get a bar, listed in `CharacterPane::BARS`. The food buffs,
the stages of hunger and thirst, and being sick each get a short labeled pill with no bar, no count
and no time left.

* **Widget.** `TermBuf::Widgets::Pills`, in `termbuf_ext/pills.cr`, lays pills out side by side
  with one cell of the pill's ground on each side of its text and one cell between two pills. A
  pill that does not fit on the rest of a row starts the next row, and `#height_for_width` counts
  the rows. A pill wider than a whole row is cut with an ellipsis.
* **Place.** The pills sit in the `lasting` block under the bars, and the block is hidden while
  nothing runs. They are in `Lasting::ORDER`: hunger, thirst, the buffs, then sick. At the
  narrowest info panel, 24 columns, a row holds 22 columns, so "dying of thirst" fits on a row of
  its own.
* **Names.** `CharacterPane::PILL_NAMES`: hungry, famished, starving, thirsty, parched,
  dehydrated, dying of thirst, well fed, refreshed, steady aim, steady hand, sick.
* **Colors.** `buff_pill` and `debuff_pill` are theme colors in the Bars group, in place of the
  hunger and thirst bar colors. `Lasting::BUFFS` says which statuses take the buff color. The text
  is `Palette.readable_on` the pill. The theme's `readings` hold each pill against the ground,
  the focused ground and the focus flash, and a palette spec holds every pair at 4.5 to 1 or more
  in every built-in theme, the text on the pill included.

| Theme | Pill | Color | Text | Text on pill | On ground | On focused ground | On focus flash |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Default | buff | `#66CC88` | `#101216` | 9.43 | 9.71 | 7.62 | 6.81 |
| Default | debuff | `#FF8A80` | `#101216` | 8.21 | 8.46 | 6.64 | 5.93 |
| High contrast | buff | `#9CE070` | `#101216` | 11.88 | 13.31 | 11.02 | 8.76 |
| High contrast | debuff | `#FF9C9C` | `#101216` | 9.36 | 10.49 | 8.69 | 6.90 |
| Paper | buff | `#2E6B30` | `#FFFFFF` | 6.44 | 5.97 | 5.36 | 5.02 |
| Paper | debuff | `#A82828` | `#FFFFFF` | 7.00 | 6.50 | 5.83 | 5.46 |

## Thirteen more creatures

Rats, wolves, bears, boars, giant snakes, skeletons, zombies, imps, gelatinous cubes, two golems
and werewolves, built from what the game already does. Depths are on the one to ten scale the
deeper floors will use. On five floors a kind deeper than five is never placed.

### The kinds

| kind | glyph | color | size | hit dice | avg | AC | damage | speed | swing | depths | crowd | faction | xp |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| rat | `r` | `#C8A8A0` | small | 1d4+1 | 4 | 0 | 1d3 | 120 | 100 | 1-3 | 2-4 | beast | 2 |
| giant rat | `r` | `#F090C8` | small | 2d4+2 | 7 | 1 | 1d4 | 115 | 100 | 2-4 | 2-3 | beast | 4 |
| wolf | `d` | `#B4C4DC` | medium | 2d6 | 7 | 1 | 1d4 | 120 | 100 | 3-6 | 2-3 | beast | 8 |
| werewolf | `d` | `#FFC048` | medium | 4d8+4 | 22 | 4 | 2d4 | 125 | 100 | 6-9 | floor | beast | 40 |
| bear | `B` | `#CC8C5C` | large | 4d8+6 | 24 | 3 | 2d6 | 100 | 120 | 5-8 | alone | beast | 30 |
| boar | `q` | `#E89090` | large | 3d8 | 14 | 3 | 1d6 | 110 | 100 | 3-6 | 1-2 | beast | 14 |
| giant snake | `S` | `#40D8A8` | large | 4d6+2 | 16 | 3 | 1d8 | 90 | 100 | 4-7 | alone | beast | 20 |
| skeleton | `Z` | `#F4E0A8` | medium | 2d6+2 | 9 | 3 | 1d6 | 90 | 100 | 2-5 | floor | undead | 8 |
| zombie | `Z` | `#9CD8A0` | medium | 3d6+4 | 15 | 1 | 1d8 | 70 | 120 | 2-5 | floor | undead | 9 |
| imp | `i` | `#FF50A0` | small | 2d4+3 | 8 | 3 | 1d4 | 140 | 100 | 4-7 | alone | demon | 10 |
| gelatinous cube | `C` | `#E4FF94` | large | 6d8+6 | 33 | 0 | 2d6 | 50 | 100 | 5-8 | alone | jelly | 20 |
| stone golem | `G` | `#C0B4A0` | large | 8d8 | 36 | 6 | 2d8 | 70 | 120 | 6-9 | alone | construct | 45 |
| iron golem | `G` | `#78B4FF` | large | 8d10 | 44 | 8 | 2d8 | 65 | 130 | 8-10 | alone | construct | 80 |

* AC is the hide before the dexterity modifier. Damage is before the strength modifier. A bear's
  strength of 18 adds 4, so it mauls for 2d6+4.
* "Floor" in the crowd column reads the floor's `Density#crowd`.
* Spawn weights: rat 20 (10 on floor 1), giant rat 15, wolf 12, bear 8, boar 12, skeleton 12,
  zombie 12, imp 10, gelatinous cube 8, stone golem 10, iron golem 8, werewolf 8, giant snake 10.
* Every color reads at 6:1 or better against the map ground `#0C0E12`. The lowest is the imp at
  6.4. Kinds that share a floor sit apart in hue, and the two kinds of each new species sit far
  apart.
* `CREATURES.md` has no sheet for the giant snake. It is built as a large, slow, solitary
  ambusher with a stealth of 16, the conventional giant snake.

### Species and marks

Each new family is a new `Species`, because a species shares one letter. The default kind is what
a floor file's letter places.

| species | mark | kinds | default |
| --- | --- | --- | --- |
| rat | `r` | rat, giant rat | rat |
| wolf | `d` | wolf, werewolf | wolf |
| bear | `B` | bear | bear |
| boar | `q` | boar | boar |
| snake | `S` | giant snake | giant snake |
| undead | `Z` | skeleton, zombie | zombie |
| imp | `i` | imp | imp |
| cube | `C` | gelatinous cube | gelatinous cube |
| golem | `G` | stone golem, iron golem | stone golem |

* A werewolf is a kind of wolf so that the generator fills a werewolf's room with wolves and a
  deep wolf pack can hold a werewolf. Both kinds are beasts, so the band is one faction whichever
  is placed first.
* Skeletons and zombies share a species, so a crypt room holds both.
* `Size` has three members. Tiny creatures are small and huge ones are large.

### Factions

| | goblin, orc | slime, ant, jelly | beast | undead | demon | construct | character |
| --- | --- | --- | --- | --- | --- | --- | --- |
| goblin, orc | the other one | yes | yes | yes | yes | no | yes |
| slime, ant, jelly | yes | yes | yes | yes | yes | no | yes |
| beast | yes | yes | another band | yes | yes | no | yes |
| undead | yes | yes | yes | no | yes | no | yes |
| demon | yes | yes | yes | yes | another band | no | yes |
| construct | no | no | no | no | no | no | yes |

* `Beast`, `Undead`, `Demon` and `Construct` are appended to `Faction`.
* Beasts and demons are wild. The sheet has most beasts attack their own kind sometimes and imps
  always. A band never fights itself, so "sometimes" reads as "another band".
* The undead hold together as goblins and orcs do.
* Constructs are aloof, as `Dungeon` is. A golem fights the character and nothing else, and no
  other band fights it. A guardian that ignores the dungeon's wildlife reads as a guardian.
* The gelatinous cube joins the jellies' faction.

### Decisions

* **Intelligence none means no paths.** Skeletons, zombies, the cube and both golems walk straight
  at what they are after, as slimes do.
* **Who runs.** Rats, wolves and imps run when badly hurt. Werewolves, bears, boars, snakes, the
  undead, the cube and golems never do.
* **Who sees in the dark.** Wolves, werewolves, the undead, imps and golems have darkvision. Rats,
  bears, boars, snakes and the cube do not. Darkness is the strongest lever the character has, so
  it is given away sparingly.
* **Who opens doors.** Imps and werewolves. No beast, undead or construct does.
* **Packs.** Wolves and werewolves `surround`, the ant's flanking walk. Their bands are
  `Sharing::Called`, which labels a howling pack for when `Sharing` is read. Rats swarm without
  surrounding.
* **Gear.** A skeleton carries a weapon half the time and readies it, and picks up better ones.
  The undead draw armor at 20 and coins at 30. An imp draws coins. A gelatinous cube draws coins
  at 70 and from `Loot::SWALLOWED` at 50, which is the items floating inside it. A snake has
  swallowed something one time in ten. Rats, wolves, bears, boars and golems carry nothing.
* **Persistence.** The undead search for 50 and 60 turns and golems for 100, so a mindless thing
  that lost the character keeps walking to where it saw them.
* **Verbs.** Rats, wolves and snakes bite, a bear mauls, a boar gores, the undead and imps claw, a
  cube burns, a golem pounds.
* **Streams.** `generator` goes to 6, because the new rows change every floor. The golden replay
  was recorded again from scratch on its seed. Item ids moved, so the old actions no longer named
  the same items. The combat, loot and notice fixtures were written again, because each lists
  every kind.

### The matchup

`Matchup::BANDS` gains two rats, two giant rats and two wolves, the smallest bands of each.
Rows that were there before rolled the same numbers.

```text
win rate, out of a hundred
                       D1      D2      D3      D4      D5
  rat               100.0   100.0   100.0   100.0   100.0
  giant rat          93.7    99.9   100.0   100.0   100.0
  wolf               75.9    94.0    99.0    99.4   100.0
  werewolf            0.2     2.6     6.2    14.4    59.8
  bear                4.4    17.1    35.8    55.8    96.9
  boar               30.5    65.8    85.4    90.9    99.8
  giant snake        11.4    31.1    55.1    68.8    97.0
  skeleton           72.6    92.3    97.7    98.9    99.9
  zombie             65.8    88.9    97.8    99.2   100.0
  imp                48.4    84.1    94.5    97.6   100.0
  gelatinous cube    16.0    41.4    72.2    87.3    99.8
  stone golem         0.2     1.4     5.2    11.2    69.0
  iron golem          0.0     0.2     0.6     2.8    42.2
  2 rats             95.0    99.7   100.0   100.0   100.0
  2 giant rats       41.6    80.6    94.8    97.4   100.0
  2 wolves           15.2    44.0    68.4    80.4    98.3
```

Read each row at the kind's first floor. Two giant rats on floor 2 are three ants on floor 2. A
boar on floor 3 is an orc there, and two wolves on floor 3 are a little harder. A giant snake on
floor 4 is an orc archer. A bear on floor 5 is lost one time in thirty. The golems and the
werewolf have no kit of their depth to meet. Against the floor 5 kit they are the hardest rows in
the table, which is where a creature of floor 6 to 10 belongs until deeper kits exist.

The first tuning pass was harder. Two wolves at 2d6+3 and 1d6 won 12% on floor 3, a boar at 3d8+3
and 1d8 won 59%, and an iron golem at 10d10 and 3d6 won 16% on floor 5.

`Matchup.cell` "is won more often by a stronger kit" no longer asserts that a stronger kit loses
fewer hit points. A floor 1 character always dies to a werewolf and loses its twelve. A floor 5
character wins and loses nineteen. The spec now compares the share of hit points lost.

### Left undone

Every system the sheets ask for and the game lacks is in "Asked for, not yet built" below, with
the creatures that want it. Beyond those:

* The matchup kits stop at floor 5, so the golems and the werewolf are measured against the wrong
  kit.
* The proving ground floor file holds none of the new kinds.

## Armor and pace

The class of the body armor worn, `Bulk`, sets what a step costs and what is added to a melee
blow. The cost goes on the action, not on the actor's speed. Reading, drinking, shooting and
waiting stay at one turn. `Pace` is unchanged, so a haste or a slow reads the same through its
accessors.

| Class | Kinds | Step | Melee blow |
| --- | --- | --- | --- |
| None | no body armor | 90 | +0 |
| Light | padded jacket | 95 | +0 |
| Medium | leather armor | 100 | +0 |
| Heavy | chain mail | 105 | +10 |
| Very heavy | none yet, for plate | 110 | +20 |

* A shield adds 10 to a melee blow and nothing to a step.
* A cap, gloves and boots do not change the class.
* The blow cost goes on top of the weapon's swing. Chain mail and a shield with a mace cost 145
  a blow.
* Leather armor is the baseline for both costs, so a character in the starting kit steps and
  swings as before armor had a weight.
* The table is `Costs::PACES`, one row per class.

### Creatures

A creature pays the same costs through the same methods, `Monster#stride` and `Monster#swing`.
With no body armor on, it walks in its hide, `Kind#hide`, which counts for the step and adds
nothing to a blow. Body armor it puts on counts instead of the hide.

The hide is a `Bulk` with a default of `Medium`, so a kind that does not name one walks at a
normal pace. A new kind sets it with `hide: Bulk::None` and the like at the end of its row in
`Kinds::FACTS`.

| Kind | Hide | Body armor | Base AC | Step |
| --- | --- | --- | --- | --- |
| Slimes, ant, jelly | medium | none | unchanged | 100 |
| Goblin scout | medium | small leather armor, always | 0 to -2 | 100 |
| Goblin fighter | medium | small chain mail, always | -2 | 105 |
| Goblin warrior | medium | small leather, masterwork leather or a padded jacket, by roll | -2 | 95 or 100 |
| Goblin shaman | medium | what the armor draw gives | unchanged | 95 to 105 |
| Orc, orc archer | medium | what the armor draw gives | unchanged | 95 to 105 |

The scout's leather is its `Kind#garb`, cut small, so the character cannot wear it. It rolls
nothing, so the rest of the scout's loot is what it was. Its base AC went down by the leather's
2, so its armor class is what it was. A goblin or an orc that draws no body armor walks at 100.
One that draws a padded jacket walks at 95, and one in chain mail at 105.

### Damage per turn

`Combat.per_turn` is what the game shows as "dps": the chance to land, times the mean damage of a
landed blow, times `Costs::TURN` over the blow's cost with the armor in it. The mean counts every
total of the dice with `Combat::LEAST` for any below it. `Player#per_turn` reads the same to-hit,
damage and swing a blow rolls with.

* The target is the creature being fought while its bar shows. Otherwise it is
  `Combat::REFERENCE`, armor class 2, a goblin warrior or a goblin in leather.
* A melee weapon's detail box says "1.57 dps against AC 2", or names the creature.
* The Scores section has a row with the walking pace and the current rate, `Walk 100%     1.57 dps`.
* An armor's detail box gives its class and what it does to a step and a blow, as "heavy: steps
  a twentieth slower (+5%)" and "attacks a tenth slower (+10%)".
* Putting armor on or taking it off says what changed, as "You walk 15% slower and swing a tenth
  slower now."

### Measured

`--matchup`, 2000 fights a cell, seed 5000, a level 3 character with a +1 short sword and depth 3
loot. Win rate out of a hundred. The first column is the build before armor had a weight.

| Kit | Orc before | Orc after | Orc archer before | Orc archer after |
| --- | --- | --- | --- | --- |
| Nothing | 52.0 | 52.7 | 34.4 | 33.7 |
| Padded jacket | none | 58.2 | none | 38.3 |
| Leather armor | 63.4 | 63.7 | 45.6 | 45.6 |
| Chain mail | 75.0 | 68.1 | 59.2 | 52.1 |
| Chain mail and shield | 85.4 | 77.8 | 73.6 | 63.0 |

The heavy blow cost was chosen against this table. No value makes leather the better armor
against an archer while chain mail stays the better one against an orc. The step costs are too
close for an archer to gain much from a slow walker. At 10 chain mail wins against both, by less
than it did. At 20 the two tie against both. At 30 leather wins against both.

### Files

`Bulk` is in `src/roguelike/item_kind.cr`. The table and the blow costs are in
`src/roguelike/costs.cr`. The rate is in `src/roguelike/combat.cr`. `Kind#hide` and `Kind#garb`
are in `src/roguelike/species.cr`. The specs are `spec/roguelike/armor_pace_spec.cr` and
`spec/roguelike/damage_rate_spec.cr`.

## Sound and noise

Fighting, missiles, wand bolts and doors make sounds. A sound wakes the bands it reaches and tells
them where to look. Every creature hears the same way for now.

### What was built

* `Noise` in `src/roguelike/noise.cr` holds the rule and no state. `Noise.spread` floods out from a
  sound's square over the `Floor` as it is, not over anyone's belief. It answers a `Descent`, so a
  sound's reach reads like any other distance map.
* A step costs one square of travel, a diagonal one included. A wall stops the sound. A shut door
  lets it through and costs `Noise::MUFFLE`, three squares, on top of the step onto the door. The
  flood stops at the sound's loudness, so the work is bounded by a box twice the loudness across.
* `Noise::Sound` is one sound: where it came from, its source, where hearers then believe the
  character is, and the creature that made it. `Game#make_noise` in `src/roguelike/hearing.cr` makes
  one. It replaces the door-crash stand-in and `Game::NOISE_REACH`.
* A band hears a sound when one of its members stands on a square the spread reached. It writes a
  sighting of the character, and of the maker when it is hostile to the maker.
* A band asleep wakes in two steps. It becomes `Awareness::Stirring` and takes no step for the rest
  of that tick and the whole tick after. `Game#creatures_stir` then makes it `Alert`, and it
  searches toward the sound's square through its own `Knowledge`, as a hunting band does once it
  loses sight of its quarry. It hunts only if it sees the character. A stirring creature the
  character can see is said to stir, with `Event::Stirred`. Being hit, or noticing the character,
  takes a stirring band straight to `Hunting`.
* A sighting from this turn is kept over what was heard. A band that can see the character goes on
  believing its eyes.
* The character hears what creatures do out of sight. `Game#overheard` holds each such sound of the
  last action, with the square the map marks it on. "You hear fighting to the east." is one line
  for each kind of sound in `Noise::QUIET`, ten turns, so a fight round a corner is not a line a
  swing. `Event::Heard` carries what was heard and the direction. The line comes only when the
  character had no part in the sound and cannot see where it came from.

### The sources

| Source | Loudness | Made by | Where hearers look |
| --- | --- | --- | --- |
| `Blow` | 8 | A swing, hit or miss, by anyone | The character's square, or the fight |
| `Landing` | 5 | A missile the character throws or shoots, where it stops | Where it landed |
| `Landing` | 5 | A creature's shot at the character | The character's square |
| `Bolt` | 6 | A wand bolt, where it strikes | The character's square |
| `DoorStruck` | 10 | A swing at a stuck door | The character's square |
| `DoorBroken` | 14 | The door giving way | The character's square |
| `Shatter` | 7 | Nothing yet. A potion breaking | |
| `Shout` | 16 | Nothing yet. A shout or a call | |

The constants are `Noise::BLOW`, `LANDING`, `BOLT`, `DOOR_STRUCK`, `DOOR_BROKEN`, `SHATTER` and
`SHOUT`, all in squares of travel. `Noise::LOUDEST` is the largest of them. A thrown rock draws a
band to where it landed, which is a way to send a band somewhere else.

### The noise bar

The character pane has a bar labeled `♪` under the bar for the creature being fought. It reads
"noise 8" and shows how many squares the character's recent noise traveled, out of
`Noise::LOUDEST`. Each sound the character makes raises it to how far that sound got, when that is
higher than the bar. It falls `Noise::FADE`, one square, a turn. The row is hidden at zero.

`Noise::DECAY` picks how the bar comes down, at build time:

| `Noise::Decay` | What the bar shows |
| --- | --- |
| `Fall` | The loudest it reached, less one square for each turn since. The build ships with this. |
| `LastAction` | How far the loudest sound of the character's last action got. Zero after a quiet one. |

How far a sound got is the furthest square the spread reached, so a swing in a small closed room
reads lower than the same swing in a hall. The bar is one color, `noise_bar`, a violet that keeps
dark text at about 7 to 1 and stands about 4.5 to 1 off the empty part.

### The tint

For the action after the character makes a sound, the map tints every square it reached that the
character can see or remembers. A square nobody has seen stays blank, so the tint draws no ground
the character does not know. The next action takes the tint off.

* The tint has `Palette::NOISE_STEPS`, four, shades mixed from `noise_far` at the edge to
  `noise_near` at the source. Both are dark violets, so light glyphs keep their contrast on them.
* A glyph with less than `Palette::NOISE_CONTRAST`, 4.5 to 1, on its shade is lifted toward
  `noise_text` in quarters until it has that much. `Palette.contrast` is the WCAG ratio.
* With motion on, the tint spreads out as a ring along the distance map, one step of distance every
  `Play::RIPPLE`, 30 ms, which is two missile frames. The squares at the front draw on `noise_wave`,
  a brighter violet, and the squares behind it take their shade. The whole tint holds once the ring
  has reached as far as the sound did. With motion off, or with no clock, it is drawn whole at once.
* A missile is one glyph moving along a line. The ring is a background across many squares,
  following the distance contours, with no glyph of its own, so the two do not look alike.

### The mark for a sound heard

A sound the character hears and cannot see the source of is marked on the map with `♪`,
`Palette::HEARD`, in `heard_mark`, a bright cyan. The mark goes on the last square in sight along
the line from the character toward the sound, or on the square beside the character in that
direction when nothing further is in sight. The character never learns the source square, so the
mark gives a direction and no more. It stays until the next action. With motion on it blinks
`Play::HEARD_BLINKS`, four, times at `Play::BLINK` and then holds lit. With motion off it is drawn
once and holds still.

The mark was to be the ear, U+1F442. termbuf measures it as two columns, and a map square is one
column, so the grid drew nothing in its place. The note is one column and matches the bar label.

The six colors are in the theme editor: five under Map and `noise_bar` under Bars.

### Decisions

* **One noise wakes a band, slowly.** A sleeping band that hears anything stirs, then searches. It
  does not need a second sound.
* **The truth, not belief.** A sound travels through the floor as it is. Nobody has to have seen a
  corridor for a sound to come down it.
* **No state in a save.** The bar, the turn each band began to stir, and the turn of each
  overheard line are not written out. A run loaded from a save starts quiet, and a band that was
  stirring searches on the next tick. None of it is in the fingerprint.
* **Footsteps are silent.** Walking makes no sound, so stealth still works through sight alone.

### Left undone

* Hearing per species. `Noise.hears?` is the one place that compares, so a keen-eared species can
  be given a bonus there.
* Shouting and potions breaking. Both have a loudness and nothing makes them.
* Creatures calling out to each other through sound. Band sharing is still `Hive` at any range.

## Hides, and three goblins

The thirteen creatures added before body armor had a weight carry their hides now. The goblin
warrior became the goblin fighter, and a new goblin warrior was added.

### Hides

| Hide | Step | Kinds |
| --- | --- | --- |
| None | 90 | rat, giant rat, wolf, imp |
| Light | 95 | werewolf, giant snake, skeleton |
| Medium | 100 | boar |
| Heavy | 105 | bear, zombie |
| Very heavy | 110 | gelatinous cube, stone golem, iron golem |

* A walking pace is species speed over the step. The very heavy kinds lost about a tenth of their
  pace, and the cube fell to under half of the character's. The cube went from speed 50 to 55,
  the stone golem from 70 to 75 and the iron golem from 65 to 70. Their pace is close to what it
  was, at 0.50, 0.68 and 0.64 squares a turn. The zombie stays at 70, which is 0.67.
* The matchup charges no step cost, because closing range spends a flat turn. Only the three
  kinds whose speed moved changed there, by two to four points at their own depths. The
  stone golem went from 86.0 to 83.2 at floor 6, and the iron golem from 97.7 to 97.3 at floor 8.
* The werewolf and the stone golem now go down to floor 10, which held only orcs and iron golems.

### The goblin fighter

* The member stays `Kind::GoblinWarrior`, so a save and a replay still load. Only the label moved,
  to "goblin fighter". The theme key is still `goblin_warrior`, so a saved theme keeps its color.
* It wears small chain mail as its `Kind#garb` and carries a mace, 1d6+1 at a swing of 125. Chain
  mail adds 10 to the blow, so a blow costs 135.
* Base armor went from 2 to -2. Chain mail adds 4, so its armor class is what it was.
* Hit dice went from 2d4+4 to 2d4+6. At 2d4+4 it won 68.7 on floor 1 against the old warrior's
  62.3. At 2d4+7 it won 55.0. At 2d4+6 it is as dangerous as the old warrior, and a fight lasts a
  sixth longer.
* No existing weapon needed a new kind. The mace is small enough for a goblin, because weapons
  have no size.

### The goblin warrior

* `Kind::GoblinSkirmisher`, appended at the end of `Kind`. It is labeled "goblin warrior" and
  drawn in `#7C8CFF`, at 6.5:1 against the ground. The nearest color on its floors is the violet
  jelly's.
* It is the scout without the sling. It carries a dagger, swings at 75, moves at 110, has 2d4+1
  hit points, and goes about in company on floors 1 to 4.
* `Loot::GARBS` rolls its body armor when it is placed, first, on its own loot stream. It wears
  small leather 80 times in a hundred, masterwork small leather 15 times, and a padded jacket 5
  times. Masterwork is `Condition::Masterwork`, which already adds 1 to an armor's rating and puts
  "masterwork" in its name, so no +1 enchantment was needed.

### Side by side

`--matchup`, 2000 fights a cell, seed 5000. Two warriors stand on opposite sides from the first
swing, as the matchup's bands do.

| | scout | fighter | warrior | 2 warriors |
| --- | --- | --- | --- | --- |
| Win rate, floor 1 | 63.1 | 60.0 | 82.2 | 26.5 |
| Win rate, floor 2 | 88.1 | 85.1 | 95.9 | 60.0 |
| Win rate, floor 4 | 97.3 | 96.6 | 98.9 | 77.7 |
| Turns, floor 1 | 10.4 | 7.0 | 4.5 | 4.9 |
| Hit points lost, floor 1 | 8.6 | 8.1 | 5.1 | 10.5 |

One warrior is the easiest of the three. Two are the menace, as deadly as three ants.

### Floor 1

Its weight is 30, and 2 on floor 1. The scout's floor 1 weight went from 10 to 6, so the goblins
on floor 1 are rarer than before. `--trial 400`, release:

| | seed 5000 before | seed 5000 after | seed 6000 before | seed 6000 after |
| --- | --- | --- | --- | --- |
| Died | 81 | 92 | 82 | 81 |
| Survived floor 1 | 80.8% | 77.8% | 79.5% | 79.8% |
| Killed by a scout | 44 | 31 | 49 | 26 |
| Killed by a warrior | none | 16 | none | 12 |

With the warrior at 5 and the scout at 7, seed 5000 lost 103 runs and 74.8% survived floor 1.
Over both seeds deaths went from 163 to 173 in 800 runs. Rats killed 31 on seed 5000 against 16
before with no change to rats, which is how much one seed moves when the generator does.

### Streams and fixtures

* `generator` goes to 8, because the new row changes what each spawn roll places.
* `loot` stays at 7. The fighter makes the same draws in the same order. Its weapon draw names a
  mace in place of a short sword, and its garb rolls nothing. The warrior's armor roll is a new
  draw on the new kind's own stream, so no existing creature's draws moved.
* The golden replay was recorded again from its seed. The loot fixture was written again.
* "One seed plays the same fights twice" moved from seed 5057 to 5029, the first seed from 5000
  on where a creature kills another in 400 turns.

## Theme files and built-in themes

Color themes can be saved, shared and chosen by name. The theme editor gained three sections above
the colors, and the game ships two new themes beside its default.

### The files

* `theme.json` in the state directory stays the active theme. It is a full copy of the colors, so
  editing a color writes only this file and never a named theme. It now carries an optional
  `name` key, the theme the colors came from. A file without one still reads.
* `themes/` under the state directory holds one file per named theme, in the same form, with
  `name` first. `ThemeLibrary.file_name` makes the file name from the name: lower case, each run
  of other characters one hyphen. Two names that make the same file name share the file.
* A reference in `theme.json` to a named file was the other choice. It would make every color
  edit write the named file, built-in files included, which startup then overwrites.
* The clipboard carries a theme as an `rltheme:` link: the scheme, then the theme's JSON on one
  line in standard base64, padded, with no line breaks. `Theme#to_uri` writes it. Files in
  `themes/` stay plain JSON.
* `Theme.parse_shared` reads a paste. Text that starts with `rltheme:`, in any case, is decoded.
  Padding is optional on input, and spaces and line breaks inside the base64 are dropped, since a
  pasted link is often wrapped. Any other text is read as raw JSON, so the contents of a theme
  file can be pasted as well. Base64 that does not decode, or that does not decode to text, is
  refused with its own message.
* `Theme.parse` reads the JSON, from a file or a decoded paste. Unknown keys are ignored and a
  missing color takes its default. A color that is not `#rrggbb` refuses the whole theme and the
  message names every bad key, so a theme is applied whole or not at all. Text that is not a JSON
  object is refused the same way.

### The editor

| Section | Row | What it does |
| --- | --- | --- |
| Themes | one per theme | `Enter` draws with it and writes `theme.json` with its name |
| Share | Copy theme | puts the theme on the clipboard as an `rltheme:` link through `App#copy` |
| Share | Save as | the name to save under; `Enter` here saves |
| Share | Save theme | saves into `themes/` and lists the new theme at once |
| Share | Paste theme | a pasted `rltheme:` link or theme JSON is read and applied |

* The Themes list is `ThemeLibrary.all`: the built-in themes from the code, then every readable
  file in `themes/` by name. A file named like a built-in is left out, since the code owns it.
* The row whose colors equal `Theme.current` says "in use", and the editor opens on that row.
* A paste arrives as `Events::Paste`. The field takes it, flattening line breaks to spaces, which
  JSON allows, and leaves it unclaimed. The editor reads the paste's text and empties the field.
  `Enter` on typed text in the row does the same for a terminal without bracketed paste.
* A pasted theme with a name is saved under it. A name that is a built-in with the same colors
  just uses the built-in. One with other colors is saved as "Name copy".
* A status line under the preview says what the last action did, and what went wrong.
* `Session` sets `App#copy` only when the terminal's clipboard is available. termbuf drops a write
  to a terminal without `Osc52Clipboard`, so Copy theme would otherwise say "Copied" when nothing
  was. Such a terminal gets a message pointing at Save theme. `TERMBUF_CAPS=+osc52_clipboard`
  turns the clipboard on for a terminal termbuf does not recognize.
* `r` and `?` type into a text row instead of acting.

### Built-in themes

`ThemeLibrary::BUILT_INS` lists Default, High contrast and Paper. High contrast and Paper are
fixed tables in `built_in_themes.cr`, and `Theme.built` refuses a table that leaves out a color.

The game owns the built-in files. At startup `Session.display_preferences` calls
`ThemeLibrary.sync`, which writes each built-in file that is missing or whose text differs from the
code. A player's change to one is lost at the next start, so `ThemeLibrary.save` refuses a
built-in name. The editor's Save as row offers "Name copy", or "Name copy 2" and so on, when the
theme in use is a built-in. A failure to write the directory is kept in `ThemeLibrary.problem` and
shown once, on the status line the first time the editor opens. Headless runs and bots never call
`display_preferences`, so they never touch `themes/`.

Paper suits a terminal with a light background. Panels draw on the terminal's own background, and
the theme only sets the map's ground, the focused panel and the bars.

### Contrast

`Theme#readings` gives the WCAG contrast of each text color on its background: every glyph and
text color on `ground`, plus the panel, bar, spotlight and noise pairs in `Theme::ON_OTHERS`. A
spec holds every built-in but Default at 4.5 or more on all of them.

| Pair | Default | High contrast | Paper |
| --- | --- | --- | --- |
| Ground | #0c0e12 | #000000 | #faf6ee |
| plain on ground | 14.84 | 18.76 | 15.76 |
| faint on ground | 3.88 | 10.20 | 7.01 |
| vacant on ground | 2.32 | 7.71 | 5.17 |
| message_new on ground | 15.60 | 17.79 | 6.68 |
| faint on focus_ground | 3.05 | 8.44 | 6.29 |
| faint on selected_row | 2.22 | 6.14 | 5.34 |
| header_text on selected_header | 5.45 | 6.81 | 10.41 |
| empty_text on empty | 3.78 | 9.79 | 10.04 |
| ground on spotlight | 12.00 | 15.91 | 9.66 |
| Lowest color on ground | 2.32 | 7.52 | 5.17 |
| Lowest pair of all | 2.22 | 6.14 | 5.17 |
| Remembered floor | 1.59 | 4.86 | 3.90 |

A remembered square is its color mixed 66% toward `shadow`. It is shading rather than text, and the
spec does not hold it to 4.5. High contrast sets `shadow` to a gray, #545c6e, so remembered floors
stay near 4.9 to 1.

Default is unchanged and misses 4.5 on seven pairs. Raising `faint`, `vacant`, `uncursed_mark`,
`dirt` and `empty_text` would fix it, and would change every player's colors and the screen
fixtures. That is left open.

## Food, the food bag and corpses

Food is an item class of its own. It lives in a food bag on the character, apart from the pack, and
it ages. `Sustenance#eat` on the `hunger-thirst` branch is what eating feeds.

### Kinds

`Food::FACTS` holds one `FoodFacts` per kind: the family, the satiety, the turns it keeps, and a
value for the sort. Satiety is in the points `Sustenance#eat` takes. Food that keeps for *k* turns
is stale from *k*, rotten from 2*k* and putrid from 3*k*. A keep of zero never spoils.

| Kind | Family | Satiety | Weight | Keeps | Value |
|---|---|---|---|---|---|
| ration | grain | 1500 | 4 | never | 12 |
| loaf of bread | grain | 1200 | 3 | 1500 | 6 |
| oatcake | grain | 800 | 2 | 4000 | 5 |
| piece of fresh meat | meat | 175 | 4 | 300 | 8 |
| strip of dried meat | meat | 700 | 2 | 5000 | 10 |
| sausage | meat | 800 | 3 | 1500 | 8 |
| apple | fruit | 400 | 2 | 2000 | 3 |
| handful of dried fruit | fruit | 500 | 1 | 6000 | 6 |
| handful of berries | fruit | 250 | 1 | 600 | 2 |
| handful of nuts | nuts and cheese | 500 | 1 | 8000 | 5 |
| wedge of cheese | nuts and cheese | 700 | 2 | 3000 | 7 |
| turnip | roots and herbs | 500 | 3 | 4000 | 2 |
| bunch of herbs | roots and herbs | 150 | 1 | 800 | 4 |
| mushroom | roots and herbs | 300 | 1 | 1200 | 3 |
| corpse | meat | by size | by size | 600 | 0 |
| lump of rotten flesh | refuse | none | 4 | never | 0 |

Rotten flesh is left by nothing now. It stays a member so an old save loads.

A corpse feeds 400, 1000 or 1600 for a small, medium or large creature, and cuts into 1, 1 or 2
pieces of fresh meat. It weighs 50, 150 or 400, so it never fits in the bag.

### Meat supply

Corpse meat is held near 1.5 times a floor's need at the median human pace until richer food
systems exist. `plans/SUPPLY.md` measured the supply at d802fb6. The pace there is 3,564 turns a
floor, which costs 3,564 satiety. The player is taken to kill and cut a third of the beasts.

* **Levers.** `Food::CUTS` went from 1, 2 and 4 to 1, 1 and 2. Floors 1 and 2 hold only small
  beasts, and a small beast cannot give less than one piece, so the cuts alone left floor 2 at
  4.5 times need. A piece of fresh meat then went from 900 satiety to 175.
* **Why the piece.** Every piece is a `FreshMeat` item at the kind's satiety, whatever the corpse
  was. `Food::CORPSE_SATIETY` only feeds a starving character who eats a corpse where it lies, and
  scales the cut for one partly eaten. Lowering it would not change the meat a cut gives.
* **Beasts.** Beasts by size per floor, from 1,000 seeds of `Generator.floor`. They agree with the
  report's piece counts.

| Depth | Small | Medium | Large |
|---:|---:|---:|---:|
| 1 | 24.5 | 0 | 0 |
| 2 | 46.0 | 0 | 0 |
| 3 | 42.9 | 7.1 | 4.4 |
| 4 | 31.9 | 7.9 | 7.6 |
| 5 | 26.6 | 9.9 | 12.0 |
| 6 | 30.6 | 11.4 | 13.9 |
| 7 | 57.8 | 0 | 13.0 |
| 8 | 0 | 0 | 8.8 |

Meat is a third of the pieces times the piece's satiety. Ratios divide by 3,564.

| Depth | Floor food | Meat before | Total before | Ratio before | Meat after | Total after | Ratio after |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 2454 | 7337 | 9791 | 2.75 | 1427 | 3881 | 1.09 |
| 2 | 2345 | 13808 | 16153 | 4.53 | 2685 | 5030 | 1.41 |
| 3 | 2425 | 22362 | 24787 | 6.95 | 3424 | 5849 | 1.64 |
| 4 | 2353 | 23495 | 25848 | 7.25 | 3215 | 5568 | 1.56 |
| 5 | 2429 | 28339 | 30768 | 8.63 | 3530 | 5959 | 1.67 |
| 6 | 2603 | 32714 | 35317 | 9.91 | 4072 | 6675 | 1.87 |
| 7 | 2705 | 32915 | 35620 | 9.99 | 4887 | 7592 | 2.13 |
| 8 | 2899 | 10537 | 13436 | 3.77 | 1024 | 3923 | 1.10 |

* The mean ratio over floors 1 to 8 is 1.56. A piece at 150 gives 1.44 and one at 200 gives 1.68.
* Floors 9 and 10 have no beasts and keep 0.86 and 0.89. The pantry rate is the lever there.
* Delicacies cut from a beast and human corpses are left out, as in the report.

### Freshness and stacks

* **Age.** `Item` holds an age for food that spoils, and nothing for anything else. `Game#tick`
  ages the bag and the food lying on the floor the character is on. Other floors wait for the
  character, the way their creatures do.
* **Worth.** Fresh food feeds whole, stale food half, and rotten food a quarter. Eating rotten food
  makes the character sick.
* **Stacks.** Two foods stack only at the same age and the same bites. A stack shares one age, so
  food picked up at different times sits apart. A corpse never stacks.
* **Bites.** `Item#eaten` counts the satiety taken out of one, in fresh points. `Item#bite` takes
  the points eating offered and works back to fresh points, so a stale item that loses 100 points
  loses 200 fresh ones.
* **Names.** `Lore.food_words` puts the freshness word and "partly eaten" before a food's name.
  A name that holds "fresh" gets no freshness word in front. `Lore.freshened` changes "fresh" in
  it instead, so meat reads "a piece of fresh meat", "a piece of stale meat" and "a piece of
  rotten meat". Fresh meat is the one kind whose name holds the word.
* **Event.** `food_spoiled` fires once for a bag stack on the turn it goes stale and once on the
  turn it goes rotten. The line beside it does not stop a walk. The line and the event's `name`
  name the food as it was before it turned, through `Item#unripened`, so a piece of meat "has
  gone rotten" as a piece of stale meat.

### The food bag

`FoodBag` is a list of stacks with a weight limit of 40 and no letters. The pack's letters are left
alone, so an item id still names one thing in both. `Game#each_bearer` walks the bag after the pack,
so bag food has ids. A save writes the bag under the player, and an older save loads an empty one.

* **Pickup.** `Game#pick_up` sends food to the bag. A stack that does not fit stays on the floor
  with a `bag_full` refusal. A corpse goes to `Game#cut`, so picking one up cuts it with the same
  lines, events and refusals. A bag with room for none of the meat refuses with `bag_full`, and
  one with room for only some refuses with `bag_short`. `Action::Cut` cuts a corpse with room for
  some of its meat and leaves the rest on the floor. `Game#meat_room` says how many pieces fit of
  how many, so the interface asks before it sends `Action::Cut`. `too_big` is no longer sent.
  `Game#pick_up_all` passes over a corpse that would refuse and names it only when it took
  nothing else. A corpse with too little room is refused there too, and never asked about.
  Automatic pickup takes food that has not rotted, is not refuse, is not a corpse, was not put
  down, and fits. Explore walks to it under its pickup setting. `Game#legal` still offers no
  `pickup` for a corpse, so a bot keeps using `cut`, and lists `cut` only when some of the meat
  fits. The trial bot leaves a corpse alone. The food bag screen has no cut row.
* **Drop.** `Action::Drop` takes a bag id as well as a pack id.
* **Sorts.** `FoodBag#sorted` orders by weight, by family, by value, by name and by freshness.
  Weight and value put the most first. Freshness puts fresh first, and within a stage what turns
  soonest.

### Eating, buffs and cutting

* **Actions.** `Action::Eat` names a bag stack or a corpse underfoot. `Action::Cut` names a fresh
  corpse underfoot. Each takes one turn. `Game#legal` offers both, and a drop for each bag stack.
* **Full.** Eating offers the item's worth to `Sustenance#eat`. What it takes comes off one item.
  Anything left goes back in the bag as a partly eaten item, or stays on the corpse. Nothing taken
  says the character is full, and no turn passes.
* **Buffs.** `Player#buffs` holds `Buff` values, one per status, each with a power and turns left.
  A stronger offer replaces a weaker one, an equal one resets the timer, and a weaker one does
  nothing. Fresh food gives the full power for 300 turns and stale food half, rounded down, so stale
  nuts give no aim buff. Rotten food gives `Sick` instead.

| Status | Family | Effect |
|---|---|---|
| `WellFed` | meat | +5 speed through `Pace#boost` |
| `Refreshed` | fruit | thirst holds still every other turn, through `Sustenance#tick(thirst:)` |
| `SteadyAim` | nuts and cheese | +1 to a shot or a throw landing |
| `SteadyHand` | roots and herbs | +1 to a swing landing |
| `Sick` | rotten food | -1 to a swing, a shot or a throw landing |

* **Readout.** `Lasting.on` lists each buff, so it gets a pill in the character pane. A buff from
  food takes the `buff_pill` color and being sick takes `debuff_pill`.

### Corpses

`Species#remains` says what a creature leaves, and `KindFacts#remains` lets a kind say otherwise.
Beasts, goblins, orcs, ants and the warlord leave a corpse. Slimes, jellies, constructs and imps
leave nothing. The undead leave a putrid mass and bones, and the skeleton overrides that with bones
alone. `corpse_left` fires when the character saw the creature die. A corpse is stale at 600 turns
and rots to a putrid mass at 1,200, with `corpse_rotted` when the character can see the square. A
stale corpse can still be eaten, and only a fresh one can be cut up. `Food::CORPSE_KEEPS` is twice
`Food::MEAT_KEEPS`, so a corpse keeps twice as long as fresh meat. `Food.cut_age` gives meat cut
from a corpse the same share of its fresh time as the corpse had used.

* **Butchery.** `Species#butchery` says whether a corpse cuts into meat, and
  `KindFacts#butchery` lets a kind say otherwise. `Item#butchery` reads it from the corpse's
  creature, the way `Item#size` does. `Butchery::Beast` cuts as before: rats, wolves, bears,
  boars, snakes and ants. `Butchery::Humanoid` never cuts: goblins, orcs and the werewolf, which
  overrides its species. `Butchery::None` covers the species that leave no corpse, the undead
  among them. `Game#cut` refuses a humanoid corpse with `not_butchered` before it looks at
  freshness, and `Game#cuttable` leaves it out. A humanoid corpse can still be eaten in place.
  Each `eat` of one takes a point off the maximum through `Player#waste`, and current hit points
  down with it, with a `weakened` event. It costs a point per meal and not per point of satiety.
  `Player#wasted` is `nil` in the save until something is lost, so an older save and the
  fingerprint of a run that never ate one are unchanged. The maximum never goes below 1.
* **Bones.** A pile of bones is `ItemClass::Remains`, weight 3, and has no food facts. It goes in
  the pack under a letter of its own, because the class does not stack, and a full pack leaves it
  on the floor with `pack_full`. Automatic pickup takes only what stacks with something carried,
  so it never takes bones. Bones coming into sight do not stop a walk. The inventory lists them
  on the food page, which holds nothing else.
* **Eating in place.** A corpse is eaten where it lies only while `Game#starving?`, which is the
  Starving hunger stage, 60 hours of debt. `Game#edible` leaves corpses out below it, so the legal
  actions and the food bag screen offer no `eat` on one. An `eat` on a corpse below it reaches
  `Game#eat`, which refuses with `not_starving` and spends no turn. `Game#pick_up_rows` lists what
  the pick-up menu shows: a take row for anything that is not a corpse, a cut row for a fresh beast
  corpse, and an eat row for any other corpse, open only while starving. A starving character also
  gets an eat row after a fresh beast corpse's cut row. Both control schemes build their menus from
  it. The traditional menu skips the question only for a single take or cut row, so a lone humanoid
  corpse still shows its dimmed row. Dimmed menu rows draw in the `dimmed` theme color, which is
  `#8A909C` in Default, about 6 to 1 on the ground.
* **Cannibalism.** `Player#species` is the label of the character's species, `Player::HUMAN` for
  every character. No `Species` member stands for humans, because each member names a default
  kind and no human creature exists yet. The save leaves the field out, and a spec sets it to
  make a creature's corpse one of the character's own kind. `Game#cannibalism?` compares the
  corpse's `Species#label` with it. The pick-up row marks such a corpse, and the first meal of one
  sets `Player#cannibal?` with a `cannibal` event. The flag is `nil` in the save until it is set,
  so an older save and the fingerprint of a run that never set it are unchanged. It does nothing
  else yet.
* **Achievements.** `Achievement` is a record of a string name, the game turn and the wall clock
  time it was earned, so a web scoreboard or Steam can take it as it is. `Player#achievements`
  holds them oldest first, and `Player#earn` adds a name only once. `Game#earn` stamps the turn
  and `Time.utc` and says so with an `achieved` event, which carries the name and the turn. The
  list is `nil` in the save until something is earned, so an older save, the fingerprint and the
  golden replay are unchanged for a run that earned nothing. A replay earns an achievement again
  at another time, so the streamed fingerprint leaves the time out and keeps the name and the
  turn. The canonical scheme only checks values from earlier builds, which hold no achievements.
  The character pane lists them under the scores, and the end screen after what was carried.
  `cannibal` is the first, earned with the flag.
* **Old saves.** `Game#unbag` runs from `#after_initialize`. It takes anything the bag no longer
  holds out of it, splits a stack of bones into ones with new ids after the first, and puts each
  in the pack. What the pack has no letter for goes on the floor under the character.

### Parts of beasts

`Parts::TABLE` gives each beast species at most one edible part and one inedible part, each with
a chance of one in `one_in`. `Parts.of` answers nothing for a kind whose butchery is not `Beast`,
so the werewolf leaves none though it is a wolf. `Game#leave_remains` rolls the parts after the
remains on `parts:<creature id>`, derived from the world seed, so a death rolls the same whatever
came before it. The parts take the ids after the corpse and appear in `corpse_left`.

| Species | Edible part | Buff | Inedible part |
|---|---|---|---|
| wolf | wolf liver, 1 in 4 | `Mending` 2 | wolf fang, 1 in 4 |
| bear | bear heart, 1 in 4 | `Mighty` 2 | bear claw, 1 in 4 |
| boar | boar liver, 1 in 4 | `Mending` 2 | boar tusk, 1 in 4 |
| snake | pair of snake eyes, 1 in 4 | `NightEyes` 4 | snakeskin, 1 in 4 |
| ant | glob of ant jelly, 1 in 4 | `Quickened` 10 | ant mandible, 1 in 4 |
| rat | none | | rat tail, 1 in 10 |

* **Edible.** `ItemClass::Delicacy` counts as food for `Item#food?`, so the bag, spoilage,
  naming and eating need nothing new. Each has `Food::FACTS` in `FoodCategory::Delicacy`, with
  100 to 300 satiety and the fresh meat timer of 300 turns, except ant jelly at 600. `Food.buff`
  reads the part's own buff before the family's. A part's buff lasts `Parts::BUFF_TURNS`, 600,
  and stale halves the power as with other food. These stand in for the cook's recipes.
* **Effects.** `Mending` divides `Player#regeneration` by one more than its power. `Mighty` adds
  its power to melee damage. `NightEyes` sets `Vision#reach`, and a square that near with a line
  to it is seen without light. `Quickened` adds to `Pace#boost` on top of `WellFed`.
* **Inedible.** `ItemClass::Reagent` stacks, has no food facts and never ages. It is named
  without a blessing word, lists on the inventory's food page beside bones, and automatic pickup
  takes it only when it stacks with one carried.
* **Observation.** A food bag `Meal` carries `item_class` and `buff`. A reagent in the pack is a
  `Seen` with `item_class` `reagent`.

### Putrid masses

Putrid mass is the end of all spoiling food. `ItemKind::PutridMass` is the last member, in
`ItemClass::Refuse`, also the last member. The class stacks, is not food, has no food facts and
never ages. A mass on the floor fades away after a while. One in the pack keeps, for later use as
fertilizer and as a trade good.

| Field | Value |
|---|---|
| name | putrid mass, putrid masses |
| weight | 1 |
| value | 0, `Food::PUTRID_MASS_VALUE` |
| stack cap | none |
| glyph | `%` |
| inventory page | food, beside bones and reagents |

* **Timing.** One rule for every food that spoils: putrid at `Food::PUTRID` (3) times its keeps.
  `Freshness::Putrid` comes after `Rotten` and is worth 0. A corpse ends where it always ended,
  at 2 times its keeps, when it turns rotten. `Item#putrid?` answers both. A ration and other
  food that never spoils never reaches it.
* **Bag.** `Game#keep_food` ripens the bag, then `Game#putrefied` takes each putrid stack out. It
  becomes that many masses under the stack's id, which go in the pack and stack with any there.
  A full pack drops them under the character. `food_spoiled` fires with `freshness` `putrid`,
  `mass` the id of the pack stack or floor pile that holds them, and `fell` true when they fell.
  The line names the food as it was before it turned. It does not stop a walk.
* **Floor.** `Game#age_the_floor` replaces each putrid food on the current floor with that many
  masses on its square, under the food's id. A corpse leaves one mass, partly eaten or not. A
  mass already on the square takes it in, and its id stands. `corpse_rotted` now carries `mass`,
  the id of the mass on the square. No event fires for other food.
* **Undead.** `Remains::FleshAndBones` leaves a putrid mass and bones. The ids are as before.
* **Fading.** `Food::PUTRID_FADES` (1,000 turns, about 2h45m) is how long a mass lies on the
  floor before it vanishes. `@lain` on `Item` counts the turns. It is the one saved field this
  needs, set only on a mass, and left out of `==`, `#hash` and stacking, so a mass on the floor
  still stacks with one in the pack.
* **Fade start.** `Floor#drop` sets the count to 0 through `Item#lay`, on the mass and on any
  pile the mass joins. Food that rots where it lies, a corpse's mass, an undead's mass and a mass
  the character drops all start the full time. A pile fades as one, timed from the last mass
  added.
* **Fade count.** `Game#age_the_floor` adds a turn with `Item#fade` to each mass on the current
  floor and takes away each that reaches the limit. Nothing is said and no event fires. The pack
  is never walked, so a carried mass keeps.
* **Fade elsewhere.** Other floors wait for the character, as their food does. A mass there
  resumes its count when the character returns.
* **Fade memory.** `Knowledge` is not touched. A remembered mass on an unseen square stays on the
  map until the square is seen again, like any other item that is gone.
* **Fade in old saves.** A save from before the field loads with no count, so each mass on a
  floor starts the full time from the load.
* **Old saves.** `Game#unrot` runs from `#after_initialize`, after `#unbag`. Rotten flesh in the
  bag becomes masses in the pack, or on the floor under the character when the pack is full.
  Rotten flesh on every floor becomes masses on its square. Each keeps its id.
* **Pickup.** Picking up by hand puts it in the pack. Automatic pickup takes it only when it
  stacks with one carried, as for reagents. Masses coming into sight do not stop a walk.
* **Eating.** `Item#edible?` is false, so `Game#edible`, `Game#legal` and the explore meal never
  offer it, and an `eat` naming one is refused.
* **Observation.** A mass in the pack or on the floor is a `Seen` with `item_class` `refuse`,
  `kind` `putrid_mass` and its `count`.
* **Streams.** Nothing new is drawn. The masses reuse ids, so `#next_id` is not called and no
  stream version moves. Fading draws nothing either. The golden replay did not move.

### Floor food

`Game#stock` puts food about each floor on a stream of its own, `pantry:<floor id>`, after the
litter, the ammunition and the monsters' loot. The litter falls where it always fell, so the
`litter` stream keeps its version and `pantry` is a new part at version 1. The food is numbered
after everything else on the floor has its id, so no other id moves for it, and a replay that names
an item by id still names the same one. Each food comes out somewhere between new and just short of
stale. Fresh meat is not on the table, because it comes from corpses.

Remains do not stop a walk when they come into sight. Every fight leaves some, and the walk after
it would stop at once.

* **Rate.** `Food.stocked` reads `Sustenance::Tuning::PANTRY` by depth, in items per 100,000
  open squares, and gives one at least: 105 on floors 1 to 3, 10 on floors 4 to 7 and 40 on
  floors 8 to 10. That is 10.5, 1 and 4 per ten thousand. The count is whole-number arithmetic,
  rounded down, so every machine draws the same number of foods from the `pantry` stream. The
  count is a rule, not a draw order, so `pantry` stays at 1. Corpses add to the food, and are
  worth most to a character who is hungry when something dies.
* **Weights.** bread 12; ration, dried meat and apple 10; oatcake, nuts and turnip 8; sausage,
  dried fruit, berries, cheese, herbs and mushroom 6.

## Food chores

Keeping food used to take a menu for every meal. These rules take the chores off the player. Each
one goes through actions that already exist, so a bot does the same with `eat` and `drop`.

### The next meal

* **One picker.** `Game#meal` picks the bag food to eat next, and `Game.meal_rank` orders it. `e`
  and an explore's meal both use it.
* **Order.** The food that changes freshness soonest comes first, by `FoodBag.turning`. A tie goes
  to the food further along, stale before fresh, then by `FoodBag.ripeness`. Food that never
  spoils comes after all that does, and rotten food last.
* **Rotten food.** `#meal` leaves it out unless asked with `rotten: true` and nothing else is left.
  An explore asks only while starving.
* **Food bag page.** `FoodSort::Soonest` sorts by `.meal_rank`. `FoodSort.pages` shows it first,
  so the bag opens on it. Freshness groups by stage, which this order does not, so both are kept.
* **Explore order moved.** An explore used to eat stale food before fresh whatever the turns left.
  It now eats in the order above, so fresh berries a turn from stale go before a stale apple with
  days left.

### Keys

* **`e`** eats `#meal` with no menu, through `Action::Eat`. `Ctrl+E` does the same under modern
  controls, beside `Ctrl+D` for the waterskin.
* **Rotten only.** When only rotten food is left, `e` asks "Eat the rotten ...? Rotten food makes
  you sick." first. A full character is not asked, and gets the usual refusal.
* **Rotten by hand.** The food bag's eat row asks the same question for rotten food, by
  `#eat_asking`, and a no takes no turn and writes no line. `+` never eats rotten food.
* **Empty bag.** `e` puts the food bag screen up, which says the bag is empty or lists a corpse
  underfoot.
* **`E`** opens the food bag screen in the traditional scheme, as `e` did before.

### Dropping rot

* **What.** `Game.rot?` is a putrid mass, or rotten food that is not a corpse. `Game#rot` is the
  next one, the pack first and then the bag, each in order.
* **When.** `Game#drop_rot` drops one stack and takes the turn. A wait calls it, so `.`, a rest and
  a bot's `wait` all drop. An explore step calls it after drinking and eating, and the step is
  `Step::Dropped`. Nothing else drops.
* **Safety.** `Game#unthreatened?` joins two rules the game already had. No creature is in sight,
  the rule `#refusing_rest` uses. No blow either way for `FIGHT_LASTS`, 8 turns, by
  `#fought_turn`, the rule that keeps a fight on the sidebar. A creature out of sight that just
  struck still counts, and so does the character's own swing.
* **Lines.** The drop writes the usual "You drop ..." line and `dropped` event. A wait counts the
  line into `@forgiven`, so a rest goes on. An explore counts it into `@overlooked`.
* **Setting.** `Explore::Settings#drop_rot`, on by default, labeled "Drop rot when safe" on the
  explore page. It rides in `Action::Configure` like every explore setting, so a replay drops on
  the same turns. Its JSON field is written only when off, so a save, a fingerprint and an
  `options.json` written before it existed are unchanged.
* **Bots.** A bot's `wait` and `explore` drop rot like a person's. A bot that wants to keep rot
  sends `configure` with `drop_rot` false. Dropping by hand is still `drop`. No action or
  observation field was added.

### Batch keys in the food bag

* **Rows.** `+` and `-` end every page of the food bag screen as rows, so the traditional scheme
  presses them and the modern scheme picks them like any row. Each is dimmed when it has nothing
  to do. The letters are taken by food, so the keys are not letters. Putrid masses in the pack
  put the screen up with an empty bag, for `-`.
* **About to turn.** `Food::TURNING_SOON` is 360 turns, an hour. `Game#turning_soon` is the bag food
  that is not rotten and changes freshness within that, in `#meal` order. A hunger stage is 12
  hours or more, and nearly every food would count at that length.
* **`+`.** `Game#eat_turning` eats the first of `#turning_soon` each turn. It stops when none is
  left, or when a meal was only part eaten because the character filled up. Hunger ticks again in
  the turn a meal takes, so the debt alone never reads full after one. A character full from the
  start gets the usual refusal once.
* **`-`.** `Game#drop_all_rot` drops `#rot` each turn until none is left. The person asked, so it
  drops with the setting off and with a creature in sight.
* **Stops.** Both run through `Game#chores`, which performs one action a turn and stops the way a
  walk does. A wound stops it, and so does a creature coming into view that was not in view. The
  stop writes the walk's line. A creature already in view does not stop it, as it does not stop a
  walk.
* **Replay.** Each turn is its own `eat` or `drop` through `#perform`, so the log holds the actions
  and a bot does the same with them. No action was added.

## Hunger and thirst for bots and trials

### The switch

* `Game#sustenance?` says whether hunger and thirst run. It is true by default. When it is false,
  `Game#sustain` returns before `Sustenance#tick`, so the counters and the skin stand still.
* The save does not hold it. A loaded game has hunger and thirst on.
* `Trial::Bot` and `Trial::Cautious` set it false unless built with `sustenance: true`. The trial
  bot never eats or drinks, so a long trial would measure starvation rather than the fights.
* `--trial-sustenance` turns hunger and thirst on for `--trial` games.
* No flag turns them off for a game a person plays. A replay does not record the switch, so a run
  played with it off would not replay.

### What a bot sees

`Observation::Character` has seven keys for hunger and thirst. Each is `nil` when
`Game#sustenance?` is false, and the key is then left out of the JSON. An observation written
before they existed reads back with them `nil`, and a bot that does not read them sees no change.

| Key | What it holds |
| --- | --- |
| `hunger` | `Sustenance#hunger_stage`, as `satiated`, `fed`, `hungry`, `famished` or `starving` |
| `thirst` | `Sustenance#thirst_stage`, as `quenched`, `fine`, `thirsty`, `parched`, `dehydrated` or `dying` |
| `water` | Units in the waterskin |
| `water_max` | `Sustenance::Tuning::SKIN_UNITS`, 20 |
| `hunger_debt` | Turns of hunger debt, exact |
| `thirst_debt` | Turns of thirst debt, exact |
| `severity` | `Sustenance#severity`, hunger and thirst together from 0 to 1, to three places |

The pane shows rough times. The protocol keeps the exact debts, so a bot can plan a meal or a
drink to the turn. The thresholds a debt is read against are in `Sustenance::Tuning`.

The `drank` event carries `paid`, the turns of thirst debt the drink paid, beside `units` and
`source`. `units` is 1 for a drink from the skin, a fountain or a potion.

`Observation::Character#food` is an `Observation::Bag`. It is there whether hunger and thirst
are on or not, and `nil` only in an observation written before it existed.

| Key | What it holds |
| --- | --- |
| `count` | Items in the bag, every stack counted in full |
| `weight`, `weight_max` | `FoodBag#weight` and `FoodBag::LIMIT` |
| `items` | One `Observation::Meal` a stack, in the order the bag holds them |

| `Meal` key | What it holds |
| --- | --- |
| `id` | The stack's item id, which `eat` names |
| `name` | `Lore#name` of the stack |
| `count` | How many are in the stack |
| `category` | `FoodCategory`, as `meat`, `fruit`, `grain`, `nuts_and_cheese`, `roots_and_herbs` or `refuse` |
| `freshness` | `fresh`, `stale` or `rotten` |
| `spoils` | Whether the kind ever goes off. A ration reads `fresh` and never turns |
| `satiety` | `Item#nourishment`, what the first one feeds now, as fresh as it is |
| `weight` | What the stack weighs |

`satiety` is a number the food bag screen does not show. It is here so a bot can choose a meal.
It says how much an item feeds and nothing about how hungry the character is.

### Actions

The protocol verbs are `drink` for the waterskin, `quench` and `refill` at a fountain underfoot,
and `eat` with an item id. Each branch that wrote the rule added its own action. This section adds
none.

## Fountains

A fountain is a square of terrain that gives water. It is the main way to fill the waterskin.

### The terrain

* `Terrain::Fountain` is appended to the enum. It is walkable, blocks no sight and is safe.
* A floor file writes it as `{`. The map draws it as `{` in the new `fountain` theme color.
* It is not `floor?`, so the generator, the litter and the loot put nothing else on it.
* It is remembered like any other terrain once seen.
* The shipped proving ground has none. The fountain specs try it instead.

| Theme | Fountain color | On ground | Remembered |
| --- | --- | --- | --- |
| Default | #50bef8 | 9.26 | 2.25 |
| High contrast | #60d0ff | 11.96 | 5.16 |
| Paper | #00508c | 7.71 | 4.39 |

A spec holds the fountain at 4.5 to 1 or more on the ground in every built-in theme, Default
included.

### Placement

* Floor 1 always has one. Floors 2 to 10 may have one. The chamber under floor 10 never does.
* `Generator.fountain?` decides from the run seed and the floor id alone, with no saved state.
  Each of floors 2 to 10 draws once on a stream named after it, `fountain` under
  `worldgen:<floor id>`. The stream does not take the try number, so a floor dug again after an
  audit fault keeps its answer.
* Each floor draws a number below 100 and has a fountain when it is under its band's chance, or
  when the dry floors in a row directly above it have reached its band's certainty. Floor 1 counts
  as wet. The call walks from floor 2 down to the floor asked about and carries the dry count
  along, which is at most nine draws. Every floor draws its number whether or not it is certain,
  so no draw depends on another and the streams keep their order. `generator` stays at 9.
* The bands are `Sustenance::Tuning::FOUNTAINS`, read through `Generator.fountain_odds`.

| Floors | Chance out of 100 | Certain after |
| --- | ---: | --- |
| 1 | always | |
| 2 to 4 | 75 | 3 dry floors |
| 5 to 7 | 25 | 2 dry floors |
| 8 to 10 | 45 | 4 dry floors |

* Floor 1 is always wet, so floors 2 to 4 can never have three dry floors above them. Their
  certainty never comes into play.
* **Rate.** Worked from floor 1 through the dry count, each floor's chance is 75% on floors 2 to 4,
  about 30% on floor 5, 36% on floor 6, 56% on floor 7 and 45% on floor 8. Floors 9 and 10 rise a
  little above 45% from the certainty after four dry floors.
* **Floors 5 to 7.** They had no certainty at first, and a playtest save went from floor 5 to
  floor 8 without water. Over 100,000 seeds, 42% of runs had floors 5 to 7 all dry, 17% had 5 to 8
  all dry, and 37% had a dry run of four floors or more somewhere. With a certainty of two, no run
  has 5 to 7 all dry and 10% have a dry run of four, all of it on floors 8 to 10. A run has 4.85
  wet floors among floors 2 to 10, up from 4.53.

| Longest dry run | Without certainty | Certain after 2 |
| ---: | ---: | ---: |
| 1 or none | 9.5% | 9.5% |
| 2 | 26.8% | 62.7% |
| 3 | 27.1% | 18.2% |
| 4 | 33.7% | 9.6% |
| 5 | 2.2% | 0% |
| 6 | 0.7% | 0% |

* **Placement on floor 1.** The fountain goes on a bare square of the up staircase's own zone at
  most `Generator::NEAR` = 6 steps from the staircase, walking through doors. When that zone has
  no such square, it goes on the bare square of any zone fewest steps away. Over 2,000 seeds every
  floor 1 fountain was in the starting zone, 1 to 6 steps from the stairs.
* **Placement deeper.** A floor with one gets exactly one. It goes on a bare square of a room,
  picked on the try's own `fountain` stream. A floor with no rooms takes it in a cavern.
* It is placed after the stairs, the sconces and the creatures, so it moves none of them.

A spec measures each floor's share over 20,000 seeds and holds it within 1 point of the share the
bands work out to. Another checks that floors 8 to 10 always have one after four dry floors, and a
third that floors 5 to 7 can all be dry.

### Drawing water

| Action | `t` | Turns | What it does |
| --- | --- | --- | --- |
| `Action::Refill` | `refill` | 1 | `Sustenance#refill 1`, then an `Event::Refilled` with the units and the skin's water |
| `Action::Quench` | `quench` | 0 | `Sustenance#slake`, which pays all the thirst debt, then an `Event::Drank` from the fountain |

* `Game#legal` offers each one only on a fountain, and only while it would do something: a skin
  below full, or a character with thirst debt.
* Filling the skin is a `Game::Rest` with `filling?` set. `Game#linger` performs a `Refill` in
  place of a `Wait`, so a replay holds one `refill` line per unit. It stops when the skin is
  full, and for everything that stops a rest but a wound healed. A creature in sight refuses it.
* `Ui::Play` drives a fill on the rest timer, so a key press stops it. The batch size reads the
  units still missing in place of the hit points.
* The refill turns write no line until the skin is full. A line each turn would stop the fill.
* Drinking any potion also pays `POTION_QUENCH` = 100 turns of thirst debt and leaves the skin
  alone. When it pays any, `Game#quaff` records an `Event::Drank` with source `potion` and no line
  of its own.

### Keys

| Scheme | Key | What it does |
| --- | --- | --- |
| Traditional | `U` | drinks from the fountain when thirsty, then fills the skin |
| Modern | `f` | the available actions list "Fill the waterskin" and "Drink from the fountain" |

The two commands are `Ui::Command::FillSkin` and `Ui::Command::DrinkFountain`, in the
Environment group of the action catalog.

### Explore

* `Game#water_wanted?` is true when the skin is below full and is either empty or the thirsty
  stage has started.
* While it is, `Explore.route` and `Explore.going?` take the fountains the character knows on the
  floor as `wells`, and walk to the nearest the way they walk to gold.
* Standing on a fountain with the skin below full, an `Action::Explore` drinks from it when the
  character has any thirst debt, then fills one unit and takes the turn. This tops up any skin it
  crosses a fountain with, so a fill it walked there for goes on to full. No state is kept between
  steps.
* The lines this writes do not stop the explore, so it walks on once the skin is full. A creature
  coming into view stops it as it stops any explore step.

### Streams and fixtures

* `generator` goes to 9. The fountain draws are new draws, and a fountain square changes where
  litter and loot can land.
* The golden replay was recorded again from its seed.
* The floor 1 fountain takes a bare square, so litter and loot on floor 1 land differently and
  the starting kit's item ids move from 355 to 359 up to 358 to 362. The golden replay's actions
  name those ids, so they were moved by three before it was recorded again.
* `spec/fixtures/floors/dug.txt` is floor 1 and gains its fountain three steps from the up
  staircase. Nothing else on it moves.

## The context menu

A right click on a map square opens a menu of what the character can do with that square. `m` opens
the same menu for the square under the examine cursor, in both control schemes.

### The widget

* `TermBuf::Widgets::PointMenu` in `termbuf_ext/point_menu.cr` is a `DropdownMenu` that opens
  beside a screen point and keeps itself on the screen. It is modal, so the keyboard stays in it.
* A press outside takes it down and goes no further, so the click that closes it does not also
  walk anywhere.
* `DropdownMenu` was chosen over `Widgets::Menu` because it is a small popover with a key hint
  column and disabled rows. `Menu` is a centered box that dims the screen and answers by letter.
* `Play#modal?` counts it, so the pointer, the cursor and the keys treat it like every other box.

### Opening it

* A right press records a `Drag`. The view moves only after the pointer leaves the cells beside the
  press, so a click that wobbles a cell does not shift the map.
* The right button coming up within a cell of where it went down, with no move beyond that, opens
  the menu on the cell it went down on. A release counts whatever button it names, because some
  terminals do not say.
* Nothing opens while a box is up, while the run is over or is a replay, while a command waits for
  a key or a square, or while mouse reporting is off. A right click during a walk or a rest stops
  it, as a left click does.
* A square the character knows nothing of gets no menu.

### Rows

`Ui::ContextMenu.rows` builds them from `Knowledge`, never from the floor. Every row is a
`ContextVerb`, and members are only appended.

| Square | Rows |
| --- | --- |
| Any known square | Examine. Walk here unless it is the character's own or cannot be crossed. |
| Shut door | Open. Spike when a spike is carried, dimmed when the door is remembered spiked. |
| Open door | Close, dimmed while the character stands in it. |
| Stairs | Descend or Ascend. |
| Fountain | Drink, dimmed when not thirsty. Fill waterskin, dimmed when the skin is full. |
| Item remembered | Pick up. |

There are no creature rows. The hints come from `TRADITIONAL_KEYS` and `MODERN_KEYS`, and a spec
checks that each hint is a key the scheme binds. The modern scheme has no key for most of the
verbs, so those rows show none.

### Walk, then act

* `ContextVerb#reach` says where the character stands. Open, Close and Spike act on a square
  beside the target. Stairs, fountain and Pick up act on the target. Examine and Walk need no
  walk.
* `ContextMenu.stand_for` picks the nearest known square beside a door, preferring one whose route
  does not pass through the door and one that is not a door itself. The walk never steps onto a
  door about to be shut.
* The walk is an ordinary `Action::Travel`. `Play` keeps one `ContextErrand` with it. The errand
  runs when the walk ends with `Halt::Arrived` on the stand square. Stepping onto a staircase
  writes a line that stops a walk with `Halt::Told`, and that counts as arriving for the stairs
  verbs.
* Every other end drops the errand without a line. That includes a key, a click, a creature,
  being hurt, a blocked way, a spent walk and the run ending. The errand dies with the walk in
  `stop_walking`.
* Open and Close on a door that is no longer in that state say "There is nothing to open beside
  you." or the close line, as the keys do.
* The verbs are the existing actions. Descend, Ascend, Drink, Fill and Pick up call the methods the
  keys call. Open and Close go through `act`. Spike asks "Spike the door?" through the same
  `ask_to_spike` that `c` uses, beside the door and after a walk alike. A yes applies the carried
  spike. A no changes nothing and takes no turn.

### The route

The menu draws the route to the square when it opens, unless the square is beside the character.
The fade timer is not armed, so the route stays while the menu is up. Closing the menu with no
choice takes it off.

### Replay and streams

No new `Action`. A walk is `Action::Travel` and a verb is its own action, so replays, saves and
fingerprints do not change and no stream version moves.

## The explore route

While `X` walks, the map shows the way to the goal explore is heading for. It draws on its own
palette role, fainter than a way the person drew, because the game picked it.

### Where it comes from

* `Game#planned_route` keeps the last way it planned in `@plan`. `Game#explore_plan` hands that
  route back when it was an explore's and was planned on this floor. It plans nothing, so no
  random draw, no `Knowledge` revision, no `Explore::Circling` call and no `@pack_moves` change.
  `@plan` is not in a save or a fingerprint.
* After each stride of an explore walk, `Play#follow_trail` cuts that route at the character's
  square and keeps it as `Play::Trail` with the floor and the turn. The route was planned before
  the step, so it ends at the goal of the step just taken. A goal that changes shows on the next
  stride, in place of the old one.
* Only the next goal is drawn. Explore does not plan past it.
* A way with fewer than `Play::TRAIL_STEPS`, 3, steps left is not drawn.

### Drawing

* `MapPane#trail` is a set of squares drawn on `Palette.explore_route`. The character's own
  square is left out. `#highlights`, the aimed line, the spotlight and the examine cursor all draw
  after it, so each shows over it.
* `Theme#explore_route` is the new role, in the Map group of the theme editor as "Where explore is
  going". The theme file reads it by key, so a file without it takes the default.

| Theme | `explore_route` | On `ground` | `offered` on `ground` |
| --- | --- | --- | --- |
| Default | `#2a3e1e` | 1.66 to 1 | 2.12 to 1 |
| High contrast | `#143a0a` | 1.64 to 1 | 2.04 to 1 |
| Paper | `#ddedcf` | 1.14 to 1 | 1.28 to 1 |

Lit stone floor on the Default route reads 2.79 to 1, against 2.18 to 1 on `offered`.

### Coming off

* The person's way wins. `Play#aim_at` clears the trail, and `#show_trail` draws nothing while a
  `Pointing` is up, so the two never show together.
* The walk ending by a halt, a key, a click or the run ending leaves the last trail up and arms
  the `ROUTE_FADE` timer. An explore that ends with nothing left to see has no goal, so nothing is
  left up.
* A turn passing, a command waiting for a direction, a floor change, a new walk, a rest, a click on
  the map, the context menu, the travel cursor and `Escape` take it off at once.
* An application with no clock runs the whole walk inside one `stride` call. No timer is armed and
  the last trail stays readable on `Play#trail`.

### What does not change

* Travel and `v` are not explore. A new walk clears the trail and they set none.
* The replay viewer performs `Action::Explore` straight on the game, not through a `Walk`, so it
  shows no trail. Showing one there would need the viewer to say which action it just performed.
* Headless and the bot protocol do not change. No new `Action`, enum member or stream version.

## Items remembered one by one

A square used to hold one `Memory` with the top item, the items under it and one `Regard` for the
whole square. A distant look kept the earlier close look only while the top item was still
`Item.alike?`. Food rotting into a putrid mass changed the top item, the square fell to
`Regard::Kind`, and explore walked back to read it. A change under an unchanged top kept
`Regard::Everything` while the memory was overwritten, which named items the character had never
looked at closely. Nothing on a square hides anything else, so the pile order says nothing about
how well each item was seen.

### The model

* `Memory` holds the terrain, the fixture, the spike, the turn and `Memory#items`.
* `Memory::Item` holds a copy of the item, its own regard and the turn it was last seen.
* The regard belongs to the observer's memory, never to the item. A band's `Knowledge` and the
  character's are the same class and remember the same spear their own way.
* Identification of kinds stays in `Lore`, at the character level.

### A look

`Knowledge#see` matches what lies on the square against what was remembered, item by item, by id.
Pile order plays no part.

| Case | Result |
| --- | --- |
| Item still there | Takes the better of its old regard and this look's |
| New item | Enters at this look's regard |
| Remembered item gone | Dropped |
| Distant look | Every item at `Regard::Kind` |
| Touch | Shape and fixture only, items kept |

* An item seen from further off than it was remembered keeps what only a close look shows.
  `Item#seen_from_afar` takes the enchantment, condition, charges and blessing from the old copy
  and the rest from the item. An item now of another kind keeps none of the old copy.
* An item with no id is matched with a remembered one of the same kind. Only specs build these.
* `Knowledge#revision` moves when a look adds or drops an item, raises a regard or finds an item
  changed in kind. A look that refreshes copies and nothing else does not move it. Reading a pile
  up close now counts as learning, so `Explore::Circling` starts its watch again.

### Identity across rot

Every place that replaces an item in place keeps its id, so the memory still matches it.

| Place | Id |
| --- | --- |
| `Game#age_the_floor`, food or a corpse turning putrid | `Game.putrid_mass` enrolls the old id |
| `Game#putrefied`, the food bag | Same; a mass that joins a stack takes that stack's id |
| `Game#unrot`, rotten flesh in an old save | Same |
| `Game#unbag`, bones split out of the bag | The first keeps the id, the rest take new ones |
| Putrid fade | The mass is taken off the floor; the next look drops it |
| `Game#leave_remains` | New items with new ids; they enter as new |

A mass dropped on a square that already holds one stacks into it. The old id is gone, and the next
look drops it and sees the stack's count change.

### Readers

No reader keeps a summary. Each walks every remembered item through `Knowledge#each_item`, which is
the one place a cache would go.

* `Explore.unread` lists squares where `Memory#unread?` holds: an item below
  `Regard::Everything` that is not gold, a torch or refuse.
* `Explore.wanted`, `Game#next_sighting`, `Game#forget_emptied`, `Game#pile_in_mind?` and the
  context menu ask whether any item is remembered.
* `Game#regard_of_item` takes the item as well as the square.
* `ExaminePane` names each remembered item at its own regard, and each item in sight at what
  `Game#regard_of_item` answers for it. `NearbyPane` and the walk's "comes into sight" line do
  the same per item.
* The observation's `items` write each remembered item with its own `regard` and
  `last_seen_turn`. The shape of the observation did not change.
* `Game#recall_sighted` counts every remembered item, not only the drawn one.
* `Chamber::Lying` holds the drawn item.

### The glyph

`Memory.shown` picks the item a map draws, for a remembered square and a square in sight alike. The
item whose class comes first in `Memory::SHOWN` wins, and the lowest id breaks a tie. The order is
amulet, wand, scroll, potion, melee, ranged weapon, armor, thrown, ammunition, tool, light,
treasure, food, delicacy, reagent, remains, refuse. The floor pile keeps its order for drop and
pickup.

### Saves and fingerprints

* A memory writes `items`, a list of `{item, regard, turn}`, and only when it holds any.
* An old memory's `item`, `under` and `regard` are read and folded into `items` in
  `Memory#after_initialize`. Each item takes the square's regard and turn. An old memory with no
  regard loads as `Regard::Everything`, as before.
* The fingerprint digests the save, so every regard and every turn last seen is counted. Every
  remembered pile writes new bytes, so recorded fingerprints move and the golden replay was
  recorded again. No stream moved.
* The golden replay plays the same 80 actions to the same turn 91. Only its fingerprints moved.

### Circling

A read up close now moves the revision, and a remembered item keeps its regard while it keeps its
id, so no pile can send explore round with nothing learned. The specs that forced a circle by
using wands up out of sight now check that explore reads each wand once and finishes. The specs
for the halt, the offer once the character moves and the save give the game a watch that has
already got that far.

### Measured

A playtest save on floor 2, at turn 9,163: 163 piles, 293 items, 296 remembered items, 55 bands.
Release builds, 300 explore steps with a look after each, two runs each.

| | Before | After |
| --- | --- | --- |
| Explore step | 0.98 to 1.01 ms | 1.03 to 1.04 ms |
| `Explore.unread` | 14 to 15 us | 16 to 17 us |
| Steps until explore ends | 218 | 210 |

The difference per step is within the noise of other work on the machine.

## The hover box

Hovering a map square lists its items in the `Look` section, on the far side of the screen from
the map. Hover mode moves that list into a box beside the pointer. `` ` `` turns it on and off in
both control schemes, and the modern catalog has it as Hover box, under View. The debug console
moved to `~` to free the key.

### What it shows

* `Ui::HoverBox` is a `Tooltip` with its own placement. It is a second box, so the sidebar rows
  keep theirs.
* `ExaminePane#items` holds the names the `Look` list writes, each at the character's regard for
  that item. The box writes a `Here` heading and one item to a line.
* `ExaminePane#feature` names a fixture, a spiked door, a door, a staircase or a fountain on the
  square, with its article. It reads the floor for a seen square and the memory for a remembered
  one. Plain floor, rock, an unseen square and a backlit shape have none. The box writes it above
  the heading. The panel's own line for the square does not change.
* A square with a feature and no items gets a box with the feature line alone.
* The box has eight rows, the feature line among them. With no feature it names up to seven
  items, and past that six and how many more. With a feature it names one fewer.
* `ExaminePane#items_away` hides the list in the panel. `Examiner` sets it while hover mode is on
  and the readout follows the pointer. A square under the examine cursor keeps its list in the
  panel and gets no box.
* A square with no feature and no items gets no box. Sidebar rows keep their own boxes.

### When it shows

* `Play::HOVER_DWELL` is 330 ms. The pointer must rest on one cell that long. `#rest_on` arms the
  dwell with `App#after`, and `#dwelt` puts the box up.
* A report from the same cell changes nothing. A report from another cell takes the box down and
  starts a new dwell, so a pointer crossing the map draws nothing.
* An application with no clock puts the box up at once, as every other timer in `Play` does.
  Specs open a run with `clock: true` and fire the dwell with `tick`.
* `#drop_hover` takes the box down and cancels the dwell. It runs on any key (`Play#delivered`,
  which sees each event before the widgets), on a mouse button going down or a drag, on a turn
  passing, on the pointer leaving the map, on the mouse turning off and on the mode turning off.
* A modal box holds it off the screen through `HoverBox#held_back`. Whatever closes the modal box
  is a key or a click, so the box does not come back until a new dwell.
* Hover mode lasts for the session. It is not an option yet.

### Where it goes

`HoverBox.place` works the corner out from the cell, the box size and the screen.

* Right of the cell with one clear column, top on the pointer's row.
* Left of the cell, with one clear column, when the right side has no room.
* Below the cell, then above it, when neither side has room, slid across to stay on the screen.
* A box beside the cell that would run off the bottom moves up.

The box is pinned by its top left corner to the map pane with `Overflow::Clamp`, and its width is
fixed to what `HoverBox.size` worked out, so the layout leaves it where `.place` put it.

### Replay and streams

Nothing here touches the game. No action, save field or bot protocol changes, and the golden
fixtures do not move.

## The item search

`/` opens a panel listing every item the character remembers on the current floor. Both control
schemes bind it, and the modern catalog has it as Find an item, under View. `Command::ItemSearch`
is appended to the enum.

### What it lists

* `Ui::ItemSearch.entries` reads `Knowledge#each_item`, one entry per `Memory::Item`. Nothing reads
  the floor.
* Each name is `Game#name` at the memory's regard, the same call the `Look` list and the hover box
  make.
* One `Descent.toward` flood from the character, over known ground with doors, gives every
  distance. Entries sort by steps, then name, then square. An item with no known way sorts last.
* The age is `Game#turn` less the memory's turn, at `Sustenance::SECONDS_PER_TURN` a turn.
* The filter is a case-insensitive substring of the shown name. An empty query matches all.

### The panel

* `Ui::ItemSearchPane` is a modal overlay against one edge of the screen, 45% of the width between
  48 and 72 columns, nearly full height. No backdrop, so the map beside it stays readable.
* A `Field` subclass reports each change. The overlay's own keymap takes `Up`, `Down`, the page
  keys, `Tab` and `Escape` before the field sees them. Printable keys reach the field.
* A click on a row chooses it. A click on the Map button, `Tab` or `Enter` goes to the map.
* Choosing an item points the map at it with `aim_at` and `Game#route_to`, which is how the
  travel preview draws its way on `offered`. Nothing walks.
* The camera slides sideways until the item is two columns clear of the panel. When the edge of
  the floor stops it, the panel flips to the other edge.
* Closing puts the camera back where it was, unless a turn has passed.

### The map

* `Tab` closes the panel and puts `Ui::ItemSearchBar` along the top of the map pane. The bar is a
  non-modal overlay, so keys and the pointer still reach the game.
* `MapPane#found` holds every matching square, drawn in `Palette.spotlit`, the Seen list's amber.
  The glyph stays. Ground on spotlight is above 10:1 in the Default theme.
* Hover mode is turned on if it was off, and turned off again when the map mode ends.
* `Play#step`, `#modern_move`, `#modern_walk` and `#view_move` pan the camera through
  `#pan_search` while map mode is on, four columns or two rows a key. A waiting command, an aim or
  the examine cursor keeps the movement keys.
* `Play#tab`, `#tab_back` and `#escape` go back to the panel first. So do `/` and a click on the
  bar.
* Other keys work as usual. A turn passing works the entries out again. A new floor or the end of
  the run closes the search.

### Piles

`ExaminePane#searching` and `NearbyPane#searching` hold the query. While it is set, the `Look`
list, the hover box and the `Here` section list matching items first, each part in its own order.

### Replay and streams

Nothing here touches the game. No turn, message, RNG draw, action, save field or bot protocol
change, and the golden fixtures do not move. A spec checks the game's fingerprint across a
search.

## What explore is doing

While `X` walks, the rule under the map says what explore is doing beside the floor, as
"Floor 7 - Walking to fountain".

### The reason

* `Explore.plan` answers an `Explore::Plan`, the route and an `Explore::Reason`. `Explore.route`
  is `.plan` less the reason, so its callers do not change.
* `Explore::Reason` holds `Pile`, `Well`, `Room`, `Passage`, `Frontier` and `Unread`, one per
  branch of the goal chain. A square that is both a pile and a fountain is a `Pile`.
* `@plan` keeps the whole `Explore::Plan`. `Game#explore_reason` reads its reason beside
  `#explore_plan`, and plans nothing.
* `Game#explore_items` gives the items on the goal that make it one, as the character remembers
  them. A pile gives the gold and what automatic pickup takes, and an unread goal gives what is not
  read yet. The item `Memory.shown` picks comes first.

### The text

| Reason | Text |
| --- | --- |
| `Pile` | Picking up *item* |
| `Well` | Walking to fountain |
| `Room` | Searching this room |
| `Passage` | Following the passage |
| `Frontier` | Exploring unknown areas |
| `Unread` | Going to look at *item* |

* *item* is `Game#name` at that item's own regard, so arrows not read yet are "3 arrows" and read
  ones are "3 blessed +1 arrows". Several items name the first and add "and more".
* `Play#doing` holds the text. `#redraw` puts it on `Screen#rule` as its aside.

### Steps in place

* `Walk#taken` is the step the last stride took. A step that stayed in place and added a line to
  the log leaves the text alone, because the log says what it did. A drink from the skin, a meal,
  dropped rot, a door opened and a blow all add one.
* A step in place that added no line shows its own text and waits `Play::HOLD`, 250 ms, before the
  next step, against `Play::STRIDE`, 45 ms.
* A run of the same step back to back holds once, on its first such turn. `@held` in `Play`
  keeps the step that held until a different step comes between. The rest of the run goes at
  `STRIDE` with the text still up.
* A line said again only puts a count on the last line. `MessageLog#written` does not count it,
  so it counts as no line. A second door opened after a walk shows "Opening a door" and holds.
* A fill at a fountain drinks from it every turn the character is not quenched, which is nearly
  every turn, so its first turn adds "You drink from the fountain." and the turns after only
  count it again. The second turn shows "Filling your waterskin" and holds, the turns after go at
  `STRIDE` under the same text, and the last turn adds "Your waterskin is full."

### Narrow screens

* `Widgets::AsideRule` is a `Divider` with an aside after its label. It asks only for the label's
  width. The aside is cut with an ellipsis when the rule is short, and dropped when fewer than
  `AsideRule::SHORTEST`, 8, cells of it would fit. The label is never cut for it.
* The narrowest map is 35 columns, beside the info panel on a 60 column terminal.

### Coming off

* `Play#stop_walking` clears the text, so the rule shows the floor alone as soon as the walk ends.
  The faint route stays up on its own timer.
* Travel and `v` set no text.
* The replay viewer performs actions without a `Walk`, so it shows no text, as it shows no route.
* Nothing here reaches a save, a fingerprint, a replay or the bot protocol. A spec records a run
  with the screen drawn and one with no screen and finds the same acts and checks.

## The sort key

A key in a list of items puts up a menu of orders, and the list comes back in the order picked.
The modern scheme uses `r`. The traditional scheme uses `=`, because letters pick rows there.

### Which lists

| List | Orders | Kept under |
| --- | --- | --- |
| Inventory, drop and other carried lists | letter, name, weight, class | the menu title |
| Pick-up list | letter, name, class | `Play::PICK_UP` |
| Modern target lists of items | as the traditional list | the command label |
| Food bag | the six `FoodSort.pages` | `@food_sort` |

* `Ui::ItemSort` holds the orders. Members are only added at the end, so `Letter` is last in the
  enum and first in the picker.
* A modern target list shows no letters, so its picker calls letter order "as found".
* `Play#choose_by_class` covers every traditional carried list. `#choose_from` covers pick-up.
  `#show_inventory_values` and `#show_modern_targets` cover the modern ones.
* The food bag keeps its pages. The picker turns to the page picked.
* Letter order is the default, the order a list comes in. A list never sorted is in it.

### Order

* `Play#sort_order` sorts by `Naming.listed`, by stack weight with the heaviest first, or by the
  place of `Play.pack_class` in `PACK_CLASSES`. Name breaks ties in the last two, and the
  position the row came in breaks the rest.
* Each row keeps its letter. Only the order on the screen changes.
* `@sorts` keeps one order per list for the session. It is not saved and is not an option.

### Headings

* Sorted by class, the first page gets a heading before each class when it holds two or more.
  The class pages do not.
* `Menu::Entry#header` marks a heading. It has no key and no mark and draws in
  `Menu#header_style`, which is the default color in bold.
* It is disabled, so no key picks it. `Menu#move_to` steps the highlight over it in the
  direction it was moving, and back the other way at an end. `#select_index` steps forward.
* A list put up highlights the first row that is not a heading, scrolled to the top so the
  heading above it shows.

### The picker

* `Menu#extra_keys` adds bindings to the menu's own. `#show` and a choice clear them, so a key
  set on one list does not reach the next menu.
* `Play#pick_sort` replaces the list without closing it, so the list's own handlers for a choice
  or for `Escape` do not run. A choice or `Escape` in the picker puts the list back up, on the
  page that was showing.

### Replay and streams

Sorting is display only. No action, save field or bot protocol changes, and the golden fixtures
do not move.

## Item rules and automatic pickup

What the character picks up without being asked is an ordered list of rules. The list and its
editor know nothing about pickup, so a later list that hides or highlights items, or one for the
food bag, uses both as they are.

### The model

`src/roguelike/item_filter.cr`, no terminal in it.

| Type | Holds |
| --- | --- |
| `ItemFilter::List(O)` | The rules in order, and `otherwise`, the outcome when none matches |
| `ItemFilter::Rule(O)` | A `Group` or none, a list of `Test`, and an outcome |
| `ItemFilter::Test` | A `Trait` and whether the rule wants it to hold |
| `ItemFilter::Group` | The sort of item: gold, food, melee weapon, armor, potion and so on |
| `ItemFilter::Trait` | Dropped, KnownCursed, KnownBlessed, Identified, Stacks, Quiver, Spoiled, Better |
| `ItemFilter::Facts` | The answers to each trait for one character, from what they know |

* `O` is an enum the user of the list chooses. `Pickup::Outcome` is Take and Leave.
* `List#verdict` gives the outcome of the first rule that matches.
* `Facts#holds?` answers `true`, `false` or `nil`. `nil` means the character cannot tell, and a
  rule that asks then does not match, whichever way it asks.
* A rule reads an item only through `Facts`. A blessing shows only when `Item#blessing_known?`,
  and a kind only when `Lore#known?`.
* `Group` and `Trait` members are only added at the end. JSON holds the member name.
* A list is valid with at most `ItemFilter::LIMIT` rules and no rule that asks a trait twice.

A rule is written `{"class":"food","when":["!spoiled"],"then":"take"}`, and a list
`{"rules":[...],"else":"leave"}`. `class` and `when` are left out when they say nothing.

### Better

`Appraisal.better?` is the one place two items are compared. It answers for a melee weapon and
for armor, and `nil` for anything else.

* A melee weapon is better when its `Item#damage_per_turn` is more than that of the weapon in
  the hand, or more than bare hands.
* Armor is better when `Item#armor` for the character's size is more than that of the piece in
  its slot, or more than nothing. That counts `Item::MISFIT` for a shield of the wrong size.
* Armor that does not fit is not better. A thing known to be cursed is not better.
* A kind the character has not identified gives `nil`, for the item and for what it is compared
  with. Weapons and armor are never disguised today, so every one of them compares.
* A blessing is left out. It adds to a swing landing and to nothing the character is shown.

### Pickup

`Pickup.default` is the list a run has until it is configured.

| Rule | Outcome |
| --- | --- |
| Any gold | take |
| Anything you put down | leave |
| Any food that has spoiled | leave |
| Any food | take |
| Anything your quiver holds | take |
| Anything that stacks with what you carry | take |
| Anything else | leave |

`Game#auto_takes` asks the list and then what can be carried. Food goes in the food bag while
the bag has room, a corpse and refuse food are never taken, and anything else needs a letter in
the pack. `Game#take_coins` asks the list about gold. `Game#walking` turns off the explore
setting `gold` when the list leaves gold, so an explore does not walk to it.

### Decisions about pickup

* **Game state.** `Game#pickup_rules` holds the list. It is `nil` for the default, so a save and a
  fingerprint are as they were, an older save loads, and the golden replay verifies unchanged.
* **A field on `Action::Configure`.** `{"t":"configure","pickup":{...}}` replaces the list whole.
  A line without the field leaves the list alone. It takes no turn, a list that is not valid
  refuses it, and it clears the explore plan.
* **`options.json` holds the starting list.** `Options#pickup` is what a new character starts
  with, sent as a `configure` when it differs from the default. A list in the file that does not
  read is the default, and the other options are kept.
* **Play edits the character.** As on the explore page, the editor changes the character during
  play and `options.json` from the title screen. A change in play does not write the file.
* **Limits are not rules.** Room in the pack and the food bag, and never taking a corpse, are
  what can be carried and stay outside the list.
* **The protocol gains one optional field.** A bot that sends no `pickup` sees no change.

### The editor

* `TermBuf::Widgets::ListEditor(T)`, in `termbuf_ext/list_editor.cr`, is an ordered list of rows
  of any type. It adds, removes, moves and hands a row over to be edited, and reports the rows
  after each change. It has no game types in it.
* `Ui::FilterEditor(O)` is an overlay with a `ListEditor` of rules, and a form under it for the
  outcome when no rule matches, a row that adds a rule, and a row that resets the list.
* `Ui::RuleEditor(O)` is the overlay `Enter` on a rule opens. A menu chooses the sort of item, a
  three-way choice per trait says yes, no or either, and a choice sets the outcome.
* `O` answers `#label` with the word a row ends with. The traits offered are a parameter.
* The options screen has a "Pickup rules" row under Game that opens a `FilterEditor` of
  `Pickup::Outcome`.

| Key | Does |
| --- | --- |
| `Up` `Down`, and `k` `j` or `w` `s` | Move the highlight, and on to the rows under the rules |
| `Enter` `Space`, and `f` in the modern scheme | Edit the rule |
| `+` `Insert` | Add a rule after the highlight and open it |
| `-` `Delete` `Backspace` | Remove the rule |
| `[` `]` | Move the rule up or down |
| `Tab` `Shift+Tab` | Between the rules and the rows under them |
| `Escape` | Back |

### The next lists

* A list that hides or highlights items is `ItemFilter::List` of an enum such as Normal, Hide
  and Highlight. The map and the log ask `#verdict` with the same `Facts`, and
  `FilterEditor` of that enum edits it. A list that only changes drawing lives in `options.json`
  and needs no action. One that changes where explore walks goes on the `Game` as pickup does.
* A list for the food bag is `ItemFilter::List` of its own enum. Traits it needs, such as one
  for food that has been bitten, are added at the end of `Trait`, and the editor is given the
  traits that make sense for it.

## Golems guard their posts

A golem holds one square, sleeps on it, and chases only a short way from it. A slime, a jelly and
a gelatinous cube still walk straight at what they are after and wait when rock is in the way, so
the character can shoot one from round a corner.

### Placing

* `Kind#leash` above zero makes a kind a guard. Both golems have `Kinds::LEASH`, 8 steps.
* `Generator#post` puts a guard in a mouth of the room it was rolled for: a doorway or the first
  square of a corridor, from `Chambers` cut over the dug floor. When those are taken it tries the
  rest of the corridors out of the room, then the narrow parts of a cave, then the passage square
  nearest the room. Only a floor with no passage at all puts it in the room.
* A guard stays at least `POST_CLEAR` squares from the up staircase.
* `Monster#home` is the square it was placed on. Any other kind has none and writes no field. A
  golem from a save that predates the field takes the square it stands on as it loads.

### Waking

* An asleep guard hears nothing and notices nothing at a distance. It wakes when the character
  stands on one of the eight squares around it, whatever the light or their stealth.
* A melee blow wakes it the usual way, with "notices you".
* A shot, a thrown thing or a bolt that wakes it launches it. `Pace#launch` gives it a haste with
  a surge on top: speed plus `Pace::HASTE` plus `LAUNCH_SURGE` (140) for `LAUNCH_TICKS` (5). A
  stone golem moves at 250 and covers about ten squares. The surge ends with the haste.
  `Event::Launched` goes with the line.

### Chasing and going home

* Golems path, and `Kind#batters?` lets their band's map cross shut doors. A golem walking into a
  shut door swings at it for `DOOR_BLOW`, 1d6+2, against the door's 12, so two to four blows.
  `Event::DoorStruck` and `Event::DoorBroken` carry `by` or `unseen` for a creature's blow.
* Golem notice is 10, up from 5. It reads only while the golem is awake, so it decides how long an
  awake golem keeps the character in sight.
* Before each action `Game#keep_post` measures the walk home over the band's knowledge, doors
  crossed. Past the leash the band becomes `Awareness::Returning`, appended to the enum. A
  returning golem walks home, ignores every blow and every sight, and sleeps when it gets there,
  forgetting its sightings. A golem whose band gives up the search walks home the same way.
* A returning golem does not count toward flanking.
* `Kind#heals?` is false for golems, so damage stays between trips.

### Speed

Stone golems move at 60 and iron golems at 55, from 75 and 70. A golem's step costs 110, so they
cover 0.55 and 0.50 squares a tick. A character in chain mail covers 0.95. A character under a
scroll of slow covers 0.57, still a little faster than a stone golem. Only a character slowed by
severe hunger or thirst is slower than a golem.

### Weakness

`Kind#weakness` names an `Effect`. A wand whose effect matches adds `WEAK_AIM` (10) to the bolt's
aim and throws its dice `WEAK_HARM` (3) times over. The iron golem's weakness is `Effect::Strike`.
Against armor class 8 a bolt from a character with no dexterity bonus hits on 8 or more rather
than 18 or more, and does 6d4 rather than 2d4.

## Pluses by depth

The enchantment tables in `Items` were the same on every floor, so a plus stopped improving
after floor 5 and nothing could reach +4. A plus now climbs with depth.

* `Loot::RAISES` gives, for each floor, the chance out of 100 that a plus goes up by one. Floors
  1 to 10 read 0, 0, 2, 4, 6, 8, 10, 14, 15 and 15.
* `Items.deepen` rolls it again after each step until a roll fails or the plus reaches
  `Loot.ceiling`. Two steps are as rare as the chance squared.
* Only a roll of zero or better on an item that is not cursed is raised. A curse keeps its minus.
* `Loot::CEILINGS` reaches +5 on floor 10 and below. Floors 8 and 9 stay at +4.
* `Items.make` takes the depth rather than a ceiling. Floor litter, ammunition beside a ranged
  weapon and everything a monster carries pass it.
* A floor with no chance rolls nothing more, so floors 1 and 2 roll what they rolled before.
* The raise adds draws to the litter, loot and ammunition streams, so their replay stream versions
  go to 5, 8 and 3. The golden replay stays on floor 1, so only its header changed.

`script/loot-stats.cr` digs whole runs and counts the armor that fits a medium wearer, lying
about and carried. Over 500 runs, the spread of pluses on single pieces:

| Floor | Before | After |
| ---: | --- | --- |
| 1 | +1 21.5%, 0 72.1% | the same |
| 5 | +3 2.2%, +2 5.3%, +1 14.6% | +3 2.5%, +2 6.1%, +1 18.0% |
| 8 | +3 2.0%, +2 5.2%, +1 14.3% | +4 0.4%, +3 2.6%, +2 7.6%, +1 21.0% |
| 10 | +3 2.0%, +2 5.3%, +1 14.7% | +5 0.1%, +4 0.5%, +3 2.8%, +2 7.8%, +1 21.1% |

A character who picks up everything wears the best piece found for each of the five slots. The
share of slots at each plus after floors 1 to N:

| N | Before | After |
| ---: | --- | --- |
| 1 | +1 54.9%, 0 23.2%, empty 21.4% | the same |
| 5 | +3 15.8%, +2 60.2%, +1 23.4% | +3 18.6%, +2 59.8%, +1 21.0% |
| 8 | +3 57.0%, +2 40.0%, +1 3.1% | +4 6.5%, +3 60.1%, +2 31.6%, +1 1.8% |
| 10 | +3 81.2%, +2 18.4%, +1 0.4% | +5 2.4%, +4 26.3%, +3 61.3%, +2 9.6% |

At floor 10 the commonest sets of five are now one +4 and four +3 (18%), and two +4 and three
+3 (16%). About one run in nine that picks up everything finds a +5 piece of armor.

## Throwing under the modern controls

* `CommandMetadata#extra_listings` lists a command in a category other than its own.
  A `CommandListing` names the category and the command it follows there.
  `Commands.page` builds one menu page from it.
* Throw is listed under Combat after Fire at nearest enemy.
  `Command::ThrowNearest` ("Throw at nearest enemy") follows it.
* `t` opens the same item list as the menu's Throw, and the chosen item is aimed.
* `T` throws the last thrown item at the nearest enemy, with no cursor.
  The nearest enemy is the one `F` would pick, within the item's reach.
* Every throw sets `Play@last_thrown`, an `Equipment::Remembered`.
  It matches a stack as the quiver's memory does, so it outlasts a stack that runs out.
  With no match in the pack, `T` opens the item list, and the chosen item is thrown at once.
* The memory lives in `Play` and is cleared when the run changes.
  It is not saved. A replay records the `Action::Throw` as before.

## Asked for, not yet built

Each of these was asked for and written down rather than built at the time. They are in the order
they were raised, not in the order they should be done.

### The Seen list

The list should be sorted by how far each creature is from the character.

### More for a pickup rule to ask

The pickup rules are built. Two of the rules first asked for cannot be written yet: "never pick up
a worse weapon", and "always pick up anything worth more than 100 gold". The second needs items to
have a worth.

### A minimap

Braille characters give four by two squares per cell, which is enough to show a 216 by 84 floor in
a corner of the screen. Where the terminal speaks the kitty graphics protocol, draw it as an image
instead.

### Kitty graphics for the bars

Where the protocol is there, a bar could be three layers rather than a row of cells: a gray image
the width of the bar at the lowest z, the filled part sized over it, and the text over that. The
fill would then move by a pixel rather than by a cell.

### A bot that plays well enough to trust

`Trial::Bot` shuts doors behind it under `--trial-doors`, and the cautious bot backs away. Neither
spikes a door or decides whether a fight is worth having, so what they measure is still narrow.

### A note on where the game is drifting

Light, stealth, detection range and shutting doors are the levers that move survival most, which
pulls the game toward stealth. Whether that is wanted is open, and it should be looked at again once
creatures have more to do than walk at the character and swing.

### Systems the new creatures want

The creature sheets in `plans/CREATURES.md` ask for these, and the creatures were built without
them. Each names the creatures that want it.

#### Disease

Giant rats and zombies. A landed bite has a chance to infect. An infected character regenerates
nothing and loses a point of constitution every few hundred turns until the disease runs its
course or a potion cures it. You can win a fight against rats and still pay for it later, which
gives a cure a reason to be carried.

#### Poison

Giant snakes, and the giant spider of the sheet. A landed bite adds poison, which takes a hit
point every few turns and wears off. A second bite adds to it rather than resetting it. Damage
keeps coming after the fight ends, so a snake is worth killing from range.

#### Acid and corrosion

Gelatinous cubes, and the green slime of the sheet. A cube's hit lowers the condition of a piece
of worn armor, and a weapon that strikes a cube can lose condition too. `Item#condition` and the
scroll of repair already exist, so this is a new way to lose it. You fight a cube with a spare
weapon, or from range.

#### Engulfing and paralysis

Gelatinous cubes. A landed hit can engulf the character: they share the cube's square, cannot
move, take its damage each turn and can strike only the cube. The cube is slow enough to walk away
from, which is the point. It is dangerous only once it reaches you.

#### Damage types and resistances

Skeletons, zombies, both golems and imps. A blow carries a type: cut, pierce, crush, fire or holy.
Each kind halves or doubles some of them. A skeleton shrugs off blades and breaks under a mace, a
stone golem takes half from blades, the undead take double from holy, and an imp ignores fire. The
right weapon starts to matter more than the best one, and a mace is worth carrying.

#### Immunity to ordinary weapons

Werewolves, and the golems for weaker weapons. An unblessed weapon of ordinary metal does a
quarter of its damage to a werewolf. A blessed or silver weapon does full damage. Blessings exist
already, so this gives them a second use. The fight is decided by what you carry, not by your
level.

#### Regeneration

Werewolves and imps. No monster regains hit points today except by a shaman's mend. A
regenerating kind regains one hit point every few turns, in a fight or out of it. Running away and
coming back stops working against these, so the fight has to be finished.

#### Lycanthropy

Werewolves. A bite can pass it on. Some hundreds of turns later the character turns into a wolf
now and then: armor falls off, the weapon drops, no item can be used, and speed and a bite take
their place. Prayer, holy water or a sprig of wolfsbane cures it. It needs polymorph, a player
form with its own attacks, and that is most of the cost. It is a slow curse that changes how you
play for a long stretch.

#### Shapeshifting

Werewolves. A werewolf walks as a person, `@` in its own color, and becomes a wolf when it fights
or is hurt. A person you meet in the dungeon could be one. This is the creature side of polymorph
and much cheaper than lycanthropy.

#### Calling for help

Werewolves and wolves. A werewolf howls once a fight, and a few wolves come from off screen toward
it. `Sharing::Called` already labels wolf bands, and a noise system would carry the howl. Kill the
werewolf first or face its pack.

#### Spells

Imps, whose sheet says magic. `Game#cast_bolt` is the hook and answers false. An imp would throw a
small fire bolt from a few squares off and blink a few squares away when hit. Imps would harass
from range rather than trading blows.

#### Ambush

Giant snakes, gelatinous cubes and the sheet's mimic and lurker. A creature in ambush does not
move and is not drawn until the character is beside it or passes a perception check. A cube is
nearly invisible in any light. Careful steps and light start to matter for what you cannot see as
well as for what can see you.

#### Grabbing and constriction

Giant snakes. A landed bite grabs. A grabbed character cannot step away until a strength check
frees them, and takes the snake's damage each turn it holds on. A snake is then a fight you
cannot walk out of.

#### Charging

Boars. A boar that runs at the character in a straight line for three squares or more adds to its
damage on the first blow and can knock the character back a square. Meeting it round a corner
takes the charge away.

#### Scent

Rats, wolves and bears. A beast follows the character's trail by smell for some turns, with no
line of sight. Darkness and stealth then work less well against beasts than against goblins.

#### Guarding

Golems, and anything that stands watch. A guardian keeps to its room. It attacks what enters, and
when the character leaves it walks back to its post instead of hunting. You can see a golem and
decide to leave it alone.

#### Infighting within a band

Rats, wolves, bears, boars and imps, whose sheets say they attack their own kind sometimes or
always. Today a band never fights itself. A band of these could split now and then, or turn on a
badly hurt member. A hungry pack would then thin itself if you wait it out.
