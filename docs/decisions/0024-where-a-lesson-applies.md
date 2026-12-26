<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0024: A lesson is for the work it was learnt on, until a person says more

2026-12-25. Built for the brief of that day.

## What was wrong

A person's correction of a run became a lesson for every later run of
that agent in the repository. "Make this button red" was then told to
work on every other button. And nothing said why a run had been told a
lesson, or had not.

## What was decided

1. **A lesson made of a correction is for where its run worked.** The
   receipt says where: the operation of the step the run acted on, or
   else the files it changed (the directories they are in, past twelve
   files). Later work is told the lesson when it is on that operation,
   or its request names one of those files. Where a receipt says
   neither, the lesson is for that agent's work in the repository, as
   before.
2. **Only a person makes it for more.** `321 lessons scope ID --path
   FILES`, `--operation NAME` or `--everywhere` says what it is for;
   what it was for is kept beside it, with who said so. A person giving
   the same correction again of other files makes the one lesson for
   those files too: their saying it twice is theirs. Nothing else
   widens a lesson.
3. **Only a person's words become a lesson.** An outcome an agent gave
   for a work system, or a check gave, is kept as said and proposes
   nothing, as the agent's word on its own run already did.
4. **One place decides what a run is told** (`LessonsForWork`), before
   the prompt is built, whatever the run is on. `321 lessons why` asks
   the same place: each lesson in reach, told or left out, and why.
5. **A reverted lesson stays away.** A run built after is not told it.
   A run built before, making another attempt, is not told it as known
   either: the prompt drops the line and says once that it was
   withdrawn, since a harness session may already have read it.
   `321 lessons restore ID` puts a reverted lesson back as it was; each
   change says who made it and why.
6. **Counted apart:** the runs a lesson was for, the runs told it, and
   those of the told that were judged and accepted. A run past the cap
   was eligible and not told. A run told a lesson is not a run that
   went by it. So the runs never demonstrate a benefit: the three-run
   rule still moves a lesson from trial to kept, and `lessons show`
   says the benefit is undemonstrated until a paired comparison shows
   one (`321 bench compare`, decision 0025).
7. **Old lessons read as they did.** A scope an earlier release wrote
   that is not one of agent, skill, operation and paths is still not
   asked. A person narrows an old lesson with `scope`.

## What is not built

- A lesson file is a file of the repository. An agent that may write
  there could write one; it shows in the run's changes like any other
  file, and nothing marks it as not a person's.
- A harness session resumed with `--continue` still holds what it read
  before; 321 tells it of the withdrawal and cannot unsay the rest.
- The files of a piece of work are those its request names. Work that
  names none is told no lesson that is for particular files.
