<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0021: Units that write work at once, and their work is brought together

2026-12-24. Asked for by the owner: use agents in parallel to improve
speed, and never leave a person a mess of changes to sort out.

## What was wrong

An agent that delegates divides an objective into units, and 321 runs
those with nothing between them at once (0006). That held for units that
only read. Two units that write the same workspace took turns, one
writer at a time, so a plan of four pieces of coding work took as long as
the four in a row.

`--isolate` already lets runs write at once, each in a git worktree. It
leaves the worktree for a person to review, take and remove. For units
that would hand the person several worktrees to bring together by hand:
the opposite of what was asked.

## What was decided

1. **A copy each.** Where more than one unit may run at once and the
   workspace is a git repository with a commit, a unit that will write
   works in a copy of the workspace: a worktree that starts as the
   workspace stands when the unit starts, work nobody has committed
   included. A unit that only reads works in the workspace itself, as
   before.
2. **321 brings the work in.** When a unit's run ends, what it changed in
   its copy is applied to the workspace as edits nobody has committed,
   and the copy is removed. That is what the workspace would hold had the
   unit worked there. It happens however the run ended, since a run that
   failed part way always left its part in the workspace.
3. **Bringing work in commits nothing.** Not in the copy, not in the
   workspace, and the workspace's own index is not touched by it. (Since
   0022 the finished work of a unit is then committed, as a step of its
   own.)
4. **All of it or none of it.** A unit's changes go in whole or not at
   all. Two units that changed different files, or different parts of one
   file, both go in. Where the workspace moved on in the very lines a
   unit changed, nothing of that unit's is applied.
5. **Work that no longer fits is done again, alone.** A unit that did its
   work, and whose work no longer fits, is run once more with the
   workspace to itself: in the workspace, on what is there now, with
   nothing else starting until it ends. The agent settles it. A person is
   never handed two versions to untangle.
6. **One writer in the workspace itself.** Work waits to come in while a
   run nobody in the orchestration started is writing in the workspace.
7. **Where there can be no copy, as before.** A workspace git does not
   keep, a repository with no commit yet, and an agent package that allows
   one unit at a time: units that write take turns for the workspace.

## What it costs, said plainly

- A unit done again alone is paid for twice. It spends from the same
  budget, which still ends the orchestration when it is spent.
- A copy holds what git keeps. Files the repository ignores (installed
  dependencies, a local settings file) are not in it, so a unit whose work
  needs them can fail in a copy where it would have passed in the
  workspace. An agent package that sets `delegates.maxConcurrent` to 1
  keeps its units in the workspace.
- A unit that did not finish, and whose part no longer fits, keeps its
  copy, and its `why` on the receipt says where. This is the one case
  where something is left: unfinished work 321 will not throw away.

## What it leaves

- Whether the units' work fits together in meaning is still not
  established: the receipt says so. Changes that apply cleanly can still
  disagree. A unit that reviews the others, or a check on the package, is
  how a plan asks for that.
- A work package issued to an agent that delegates is still run as one
  run. Running its plan needs the work system to follow an orchestration
  rather than one receipt: a change to agree with it first.
- The trees git compares are kept by the repository under no branch
  until git clears them away.
