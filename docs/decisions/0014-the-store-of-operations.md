<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0014: The store of operations is its folders

2026-12-23. Decided by the owner.

## What was wrong

`lib/Do321/Operations.rakumod` held ten ideas in 722 lines: how things
are named, where they are kept, what is kept by digest, operations,
steps, reports, the actions not yet ended, what an address names,
reading the reports, and the check. Nearly every routine took the same
clump first, a place, then a name, then a number, and built the same
path from it again. Resolving an address passed five values from helper
to helper.

## What was decided

1. **A module for each idea**, under `Operations/`: `Address`, `Store`,
   `Folder`, `Objects`, `Resolve`, `Report`, `Report::OfARun`, `Reading`
   and `Check`. `Operations.rakumod` is the front: it says what the
   store is, and gives every name.
2. **What has a place of its own is an object.** `OperationStore` is
   what one place keeps. `OperationFolder` is where one operation is
   kept, and `StepFolder` one step: each knows its files, reads what was
   written, and publishes the next step or report once. `ObjectShelf`
   is what is kept by digest. Only these know the layout on disk; the
   sweep and the schedule ask them for their folders.
3. **An address being resolved is an object.** It is taken apart once,
   and each question about it has a name: is it the id of a report, does
   it name another place, does it name a digest, is it under what is in
   use.
4. **The routines everyone calls stay.** `operations($place)`,
   `new-step($place, $name, ...)`, `add-report(...)`, `resolve(...)` and
   the rest are one line each over the objects, so no caller and no test
   that protects a promise changed. A caller may ask the objects
   (`operations-kept-in($place).folder-of($name).step($n)`) where it
   reads better.

## What it does not change

What is kept, or what any routine gives. A walk of every exported
routine over a made-up place, with good and bad names, 51 forms of
address (the relative ones again with an operation in use, and with a
step), damaged files and a changed object, gave the same 227 lines
before and after, down to the files left on disk.

## What was given up

The documents are still hashes read by key (`%step<n>`,
`%report<headline>`): they are what is written, a test that protects a
promise reads them so, and a class for each would stand between a reader
and the file. Callers outside the store still pass a place, a name and a
number; they move to the objects when they are next changed.
