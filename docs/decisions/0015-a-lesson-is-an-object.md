<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0015: A lesson, its folder and a knowledge store are objects

2026-12-23. Decided by the owner.

## What was wrong

`lib/Do321/Learn.rakumod` held ten ideas in 457 lines. A lesson was a
hash, and its rules were free routines that each took it first: does it
apply, has it expired, whose is it, how is it told. A knowledge store
was a hash too, read by key wherever it was used, and two routines
walked the stores of a place in the same six lines. Whether a lesson
came from a store was asked as `(%l<owner> // '') ne ''` each time.

## What was decided

1. **A module for each idea**, under `Learn/`: `Terms`, `Place`,
   `Lesson`, `Lessons`, `KnowledgeStore`, `Told`, `Guard`, `Applied`,
   `Work` and `Files`. `Learn.rakumod` is the front: it says what is
   kept and where, and gives every name.
2. **A lesson is an object with its rules.** `Lesson` holds the lesson
   as it was read and answers for it: `applies-to`, `has-expired`,
   `is-of-a-store`, `owner`, `scope-in-words`, `as-a-run-is-told`; and
   it makes its own changes: `move-to` a state, `went-into` a skill,
   `forget`.
3. **Where lessons are kept is an object.** `LessonFolder` is a place's
   lessons, or a store's: it reads them and adds one on trial.
4. **A knowledge store is an object.** `KnowledgeStore` knows the places
   it serves, its lessons, where its knowledge may go, and who may be
   told. Policy is read into stores once, checked; the two walks of a
   place's stores ask each store for the lessons not yet had.
5. **The routines everyone calls stay.** `lessons($place)`,
   `lesson-applies(%l, ...)`, `store-serves(%store, $place)`,
   `known-lines(...)` and the rest are one line each over the objects,
   and still take and give a lesson or a store as it is written, so no
   caller and no test that protects a promise changed.

## What it does not change

What is kept, who is told what, or what any routine gives. A walk of
every exported routine over a made-up repository with a worktree, three
knowledge stores and a policy with good and bad entries, lessons in
every state, and the adding, moving and removing of a lesson, gave the
same 160 lines before and after, down to the files left on disk.

## What was given up

Callers still hold a lesson as a hash, since that is what the commands
print and what the tests that protect promises read. They ask the object
when they are next changed. The file helpers were given under a tag
(`use Do321::Learn :parts`); they are a module of their own now, and the
four modules that asked for the tag use it.
