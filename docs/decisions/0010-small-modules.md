<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0010: Small modules in a namespace of parts, read when asked for

2026-12-19. Decided by the owner.

## What was wrong

Three files held most of the program: the front door (`Do321::CLI`, 7,030
lines by the time it was split), Mission Control's screen (`Do321::Deck`,
3,013) and the run (`Do321::Run`, 2,894). The 72 modules of `lib/Do321`
sat side by side, so a name said nothing of where a thing belonged. The
numbers that pace the program and the sentences it says were inline, each
where it was used. A person looking for where to change a thing read a
great deal that was not it.

## What was decided

The owner's rulings, in his words: "naming and subdirectories names - to
have useful namespace"; "if else brackets should not be cuddled"; "make
sure all the code is cognitively comfortable for humans to read - and
really clear and OO where useful"; and, of the cost, "I'm ok with a bit
slower - as long as compiled is fast - nice code more important".

1. **A namespace of parts.** A module lives in the directory of the part
   of 321 it belongs to, and its name says so: `Harness/`, `Run/`,
   `Operations/`, `Trust/`, `Skill/`, `Controller/`, `Deck/`, `CLI/`,
   `Screen/`, `Protocol/`, `Learn/`, `Bench/`. An acronym keeps its
   capitals (`Harness::ACP`). `SOURCE-MAP.md` lists every module and the
   one idea it holds.
2. **One idea a module.** Each command of the front door is a module under
   `CLI/Command/`; each part of the screen is a module under `Deck/`; the
   run's session is a class with a role for each thing it does
   (`Run/Session/`); the host, learning, the operations' commands and the
   run's directives have a module for each part. `Do321::CLI` is the
   dispatch and `Do321::Deck` the loop. `Do321::Harness::Adapter` is the
   contract every adapter keeps; Claude Code, the procedure adapter and
   the registry of harnesses are a module each (0.25.1).
3. **No routine nests deeper than one level**, an `else` starts its own
   line, and a line fits 120 columns unless it is a row of data.
4. **Settings in one place.** Every number that paces the program or
   limits it is a named constant in `Do321::Settings`, with a line saying
   what it is for.
5. **Words beside the logic.** `X.rakumod` decides which sentence is said
   and when; `X/Words.rakumod` holds the sentences. A sentence that never
   changes is a constant; one with something in it is a sub named for the
   moment it is said. What a program reads (a `--json` field, a `--brief`
   record, a status word) stays in the code, as do the tables that were
   already words apart from logic (the help, the command list).
6. **A module is read when it is asked for.** The dispatch names a
   command's module by a `require` in `routine-for`, bin/321 hands Mission
   Control in as a loader, and the screen is read only for `321 tui`.

## What it costs, and what was measured

Raku++ 5.12.0 reads a module from source in time that grows with all it
depends on (ash/rakupp#336), so many small modules start slowly from
source: with every module read at the start, `321 version` took 5.2 s and
one test ran past the commit gate's 300 seconds. Reading a module only
when it is asked for (point 6) took that to about 1 s: on the same
machine 0.24.0 takes 1.9 s, since it read every command for any one.
The compiled 321, which is what a person runs, starts in 0.17 s before
and after, and carries every module.

Two faults in Raku++ shaped the code and are reported upstream:

- A `require` inside a pointy block is left out of a compiled binary
  (ash/rakupp#356), so every `require` is in a named routine.
- A constant exported under one name by two modules is seen by every
  importer as whichever loaded last (ash/rakupp#357), so every exported
  constant has one home. `t/99-one-name-one-constant` keeps it so, and
  `t/98-starts-light` keeps the front door reading one command.

An exported class answers to the last part of its name as well, so the
agent registry's exception and the harness registry both answer to
`Registry`, and the one loaded last is the one a bare `Registry` means
(Rakudo refuses the pair; Raku++ says nothing). A test that loads both
names the harness registry in full.

## What stays

Nothing a person or a program reads changed: no screen, record, document,
exit code, file or address. The names on the wire are the protocol's. The
released changelog and earlier decision records keep the module names of
their day. The exit codes, signals, protocol versions and the skill
format's limits stay beside the code that owns them, not in Settings.
