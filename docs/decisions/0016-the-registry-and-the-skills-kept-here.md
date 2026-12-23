<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0016: The registry and the skills kept here are objects

2026-12-23. Decided by the owner.

## What was wrong

`lib/Do321/Registry.rakumod` held two things in 527 lines: talking to
the agent registry, and the skills kept on this machine. Thirty routines
each took this 321's home as their first argument and built the same
paths from it. Asking the registry, reading its answer and saying what
went wrong were one routine; so were installing a skill's description,
keeping the version it replaced and checking it was not already there.

## What was decided

1. **The registry as it is asked is an object.** `RegistryClient`, made
   from the home, knows which registry it reads and as whom, and asks it
   one question at a time through curl. What curl is told, whether the
   registry refused, and why, are each a small routine beside it.
2. **The copy kept here is an object.** `RegistryCopy` syncs it, and
   reads the agents and skills it lists. A failed sync keeps the copy
   there was: that is one method, named for what it does.
3. **A skill kept on this machine is an object.** `InstalledSkill`, made
   from the home and the skill's id, knows where it is kept, what is said
   of it and its text. It takes a release, sets the replaced version
   aside, rolls back, is removed, is marked for every run, says why it
   cannot be given to a run, and gives its text as a run is given it.
   `SkillShelf` is all of them.
4. **Fetching is its own module**, `Skill::FromRegistry`: it needs both
   the registry and the shelf. What a skill says it needs is
   `Skill::Needs`, which needs neither.
5. **The routines everyone calls stay.** `registry-url($home)`,
   `installed-skill($home, $id)`, `install-skill($home, $id)` and the
   rest are one line each over the objects, given by `use
   Do321::Registry` as before, so no caller and no test that protects a
   promise changed.

## Not one object for the home

A `Home` that knew every part (`.registry`, `.skills`, `.issuers`,
`.runs`) was considered. It would make every command load every part,
which is the start-up cost that loading a command's modules only when it
is asked for was introduced to avoid. Each part is made from the home's
path instead, and a command loads the parts it uses.

## What it does not change

What is asked of the registry, what is kept, or what any routine gives
or refuses. A walk of every exported routine over a home and a registry
that is a directory of documents (settings and the token, a sync and a
failed one, installs, updates, a rollback and its undoing, the mark for
every run, nine releases that must not be installed, a copy tampered
with, removal, and what a skill says it needs) gave the same 118 lines
before and after, down to the files left on disk and their modes.

## What was given up

The refusal is declared in `Registry::Refusal` now, so its full name is
longer; it is still caught and made as `X::Do321::Registry`. Callers
still pass the home and an id. Other parts of the home (issuers, an
agent's record, the learning record) keep their routines for now.
