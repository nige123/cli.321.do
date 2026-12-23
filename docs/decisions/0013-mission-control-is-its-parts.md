<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0013: Mission Control's model is its parts

2026-12-23. Decided by the owner.

## What was wrong

The screen is drawn from one `Model`, and the model was a bag: some forty
attributes, nearly all of them writable, that ten modules set one by one.
The same few moves were spelt out wherever they were made. Putting words
on the input line was two assignments, the text and then the cursor.
Asking a question was a two-element list and a mode. Keeping the lens on
its run while the view changed was three lines, copied four times. One
class of 340 lines held what every key does in every mode.

## What was decided

1. **The model holds parts, and each part owns its state.** `Field` is
   the line a person types on, with each edit of it. `Lens` is where
   they are looking: a run, or in the flow an agent or a harness, and
   whether one run or one agent is shown alone. `Palette` is the slash
   commands and the one the lens is on. `Overlay` is what stands over
   the work until a key is pressed. `Question` is what a person is
   asked, and what a yes does.
2. **A move made in many places is one method, named for the move.**
   `$m.field.put(...)`, `$m.ask(..., then => ...)`,
   `$m.keep-the-lens-on-its-run({ ... })`, `$m.show-the-new-run($id)`,
   `$m.lens.take-in-everything`.
3. **A question carries what its yes needs.** A run again is asked about
   with the harness and the grants it would be given; they travel on the
   `Question` to the yes, where they were left on the model.
4. **Each mode's keys are a class.** `Keys.rakumod` keeps the few keys
   that mean the same anywhere, then hands the key to the class for the
   mode: `InTheField`, `OnTheRuns`, `OnTheChoices`, `WhileFinding`,
   `AnsweringAQuestion`. What more than one mode does is in `Pressed`,
   which they extend, and `MovesTheLens`, a role.

## What it does not change

What a key does. A walk of 25,920 keys over a fixed home left the model
in the same state after every key as before the change, and sent the
same directives; the screen's own loop, driven in a terminal, wrote the
same log. `Model` still has `mode` and `layout`, which the mode classes
and a test that protects a promise set by name.

## What was given up

The mode is still a word on the model, not an object: the screen, the
prompt and the tests all ask for it by name, and a class for each mode's
keys gave the gain without changing that.
