<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0027: Work toward a target is brought into the workspace

2026-12-26. Found by running a package with a target from 123.do to 321
and back with the real programs.

## What was wrong

Decision 0023 tries work toward a target in a copy and left the best
candidate there: "bringing it into the workspace is the person's". The
receipt named the candidate by the tree git keeps it as, and nothing
else said where it was. A caller that expects what every other
completed run leaves, the work in the workspace it named, found the
workspace untouched: the 123.do worker had nothing to commit, and the
result of a run that met its target could not be taken.

## What was decided

1. **A run that meets its target leaves its work in the workspace.**
   When the run ends `completed`, the best candidate that passed every
   check is brought into the workspace the package named, as edits
   nobody has committed, and the copy is taken away. It is what the
   workspace would hold had the work been done there, and what any
   completed run leaves. 321 still commits nothing here: after one run
   a commit is the caller's act.
2. **It goes in whole or not at all.** Where the workspace has moved on
   in the files the work changed, nothing is written to it, the run
   ends `blocked` and not `completed`, and `blockedOn` names those
   files and the copy that still holds the work.
3. **A run that does not meet its target changes nothing.** Missed,
   stopped or failed, the workspace is as it was, the copy stays, and
   the receipt's `target` names the best candidate as before. Work
   that did not reach the line is not handed over as if it had.

## What is not built

- Taking the best of a run that missed its target into the workspace.
  It is in the copy, under `worktrees` in 321's home.
