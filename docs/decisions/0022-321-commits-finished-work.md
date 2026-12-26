<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0022: 321 commits finished work, and never pushes

2026-12-24. Decided by the owner: a commit can always be undone, so 321
may land finished work and commit it. A person should not have to sort
out a pile of changes: that stops their flow.

## What was wrong

321 never committed. After an orchestration of several units, the
workspace held all of their changes together as edits nobody had
committed, mixed with whatever the person had in progress. Turning that
into a history that could be read, reviewed or undone a piece at a time
was the person's job, by hand.

## The promise that changed

`never-commits-or-lands.cli.321.do` is replaced by
`never-pushes.cli.321.do`. The agent in a run still never commits. The
runtime may land the finished work of its runs in the caller's workspace
and commit it there. What is still never done is what a caller cannot
undo on their own machine: pushing. The name changed because a promise's
name is what it says.

## What was decided

1. **One commit for each unit that finished.** When a unit of an
   orchestration has done its work and that work is in the workspace,
   321 commits it: the files that unit changed, under the first line of
   what the unit was asked, on the branch that is checked out. A unit
   that failed, was blocked or was stopped is not committed: what it left
   stays in the files.
2. **Only that work.** A file that already held work nobody had
   committed when the unit started is never committed, since the commit
   would take a person's own work with it. The unit's change stays in the
   file, the other units are committed as usual, and the receipt says
   why this one was not. What a person had staged stays staged.
3. **An ordinary commit, the caller's to undo.** It is made with
   `git commit`, in the name git is set up with in that repository. It
   moves no other branch and changes no commit that was there.
4. **The repository's own checks decide.** Its hooks run, and are never
   skipped. Where they refuse the commit, or it cannot be made, the work
   stays in the files, the index is put back, and the receipt gives the
   check's own last word. A commit that takes longer than fifteen minutes
   is given up the same way.
5. **Named on the receipt.** Each attempt on the orchestration's receipt
   carries `commit`, or `notCommitted` with the reason. The commit's
   message names the unit and the digest of its run's receipt, so each
   can be found from the other.
6. **321's own records are left out.** Files under `.321/` (reports on a
   step, lessons) are not put into a unit's commit. They are the
   repository owner's to commit, as before.
7. **One run stays as it was.** `321 <agent> <request>` still leaves its
   changes for the person to read and commit. Nothing was asked for
   there, and one run leaves nothing to untangle.

## What it leaves

- Nothing is pushed, by design. A work system that wants the commits
  elsewhere fetches or pushes them itself.
- A person who wants an orchestration's commits gone resets the branch
  to where it was. The orchestration's receipt lists every commit.
- There is no switch to turn committing off for an orchestration. If one
  is wanted, it belongs in local policy.
