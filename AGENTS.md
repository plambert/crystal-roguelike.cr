# A terminal roguelike written in Crystal

The game is built on `github:plambert/termbuf-widgets.cr`. Anything general purpose written for it
lives under `src/roguelike/termbuf_ext/` so that extracting it to that shard is a file move.

`IMPLEMENTATION.md` is the design record: the phases as built, the decisions behind them, and the
list of what has been asked for and not yet built. `TODO.md` is the working list, in four sections:
Planned, Unplanned, Considered and Completed. Read it for what an item means, but do not edit it;
it has its own keeper. When a Planned item is finished, say so in your report and leave the move
to Completed to them.

## Words

`GLOSSARY.md` lists the phrase this project uses for each concept, and the words it does not use.
Follow it in documents, reports, commit messages, comments and messages to other agents. Use the
ordinary English word for a thing. An enemy is an "enemy", and a range of target values is a
"target range". Do not coin a term. If a concept has no entry, use the plain phrase and say so in
your report, so that the glossary can gain the entry.

## Finishing a piece of work

A change is finished when `crystal tool format --check`, `ameba`, `script/spec-parallel` and
`shards build` are all clean, and `rumdl check` passes on any Markdown that changed. The changelog
needs `rumdl check --no-exclude CHANGELOG.md`. Run them; do not reason about whether they would
pass.

`script/spec-parallel` compiles the suite once and runs it as one process per CPU. It prints the
combined failures and counts, and exits nonzero when anything failed. `-j N` sets the number of
processes. Arguments go to `crystal build`, and arguments after `--` go to the spec runner.
`crystal spec` still works and runs the same examples in one process. Without a POSIX shell, run
`crystal run script/spec-parallel.cr -- ARGS`.

Each process runs on one thread. The processes are balanced by the seconds each part of a spec
file took, where a part is the examples under one of the file's outer groups. The seconds are in
`script/spec-times.tsv`. A new file counts as the median file until the table is refreshed.
Refresh it with `script/spec-parallel -j 1 --save-times` on an idle machine, and commit the
table when a new spec file or group is slow. A slow part whose examples share nothing can be
listed in `SPLIT` in the script, and parts that share something built once in `TOGETHER`.

On Linux, the specs need `--link-flags=-Wl,--no-export-dynamic` (32,767 version limit), for
`script/spec-parallel` and `crystal spec` alike.

Commit with explicit paths, never `git add -A`. A new file needs its own `git add` first.

Never add `Co-Authored-By`, `Claude-Session`, or any other mention of an AI assistant to a commit
message, a pull request, a comment, or any file in the repository.

## Commit messages

A plain statement of what the commit does. Imperative, one clause, under about 72 characters. Where
a commit did several things, list them as bullets in the body with a little more detail each.

Simple English. State the facts. No wordplay, no clever constructions, and no sentence whose
subject is the writing itself. Keep measurements and tables in the body: those are data.

## Code comments

Short, present tense, about what the code does now. No history of earlier approaches, no colon
hinged sentences, no "not X but Y". A comment that only restates the line under it is left out.

## Keeping the changelog

Every change a player or a packager would notice goes in `CHANGELOG.md` under `## [Unreleased]`, in
the same commit as the change itself. The headings are the Keep a Changelog set: Added, Changed,
Deprecated, Removed, Fixed, Security. Write what the change does, not how it was built. Internal
refactoring, comment sweeps and spec work are not listed. Lines wrap under 100 characters.

## Keeping the news

`NEWS.md` is what playtesters read. The release page and the Discord announcement show the
version's section from it, so it is written for someone deciding whether to download the release,
not for someone building it.

It is written once, when a release is cut, from the Unreleased section of the changelog. Ordinary
commits do not touch it, and it has no Unreleased section.

The voice is second person and present tense, saying what you will notice when you play. One lead
sentence with the gist, then at most five or six bullets, each one line. Group bullets under
`### New`, `### Changed` and `### Fixed` only when there are enough to need grouping. Leave out
anything a player cannot see: dependency versions, build and packaging mechanics, CI, specs,
refactors. Name a key only when the key is the news. No file names or code identifiers. A release
with nothing visible gets one sentence saying it is a maintenance release.

The news does not spoil what a player is meant to discover, and a new player has discovered
nothing. Name no enemy and no item type, new or old. Say that there are new enemies, or that an
early fight is easier, and leave what they are to the game. The same holds for what waits on the
deeper floors. `CHANGELOG.md` is the full record and may name everything.

Good: "The first floor has fewer enemies that attack from a distance, and they hurt less, so the
first fight is one you can win."

Bad: "Goblin scout spawn weight on floor 1 is reduced from 30 to 10 via a per-floor spawn weight
in Species, and stone damage is 1d4+1."

## Cutting a release

Releases are cut with the `/release` skill, which carries the whole procedure. The release
workflow refuses a tag whose version has no entry in both `CHANGELOG.md` and `NEWS.md`.
