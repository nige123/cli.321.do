<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0025: Scaffolding earns its keep a pair at a time

2026-12-25. Built for the brief of that day.

## What was wrong

A lesson is promoted by the runs that happened to be told it. Those
runs differ in everything else too, so they cannot show that the lesson
helped, or that a dossier a third the size keeps what the work needs.
The benchmark compared arms; nothing took one optional thing away and
looked at the same work both ways.

## What was decided

1. **A comparison is pairs.** One task done with the thing and without
   it, from the same start, in directories of their own. The side whose
   work the task's own check accepts, where the other's is not, wins the
   pair; both or neither is a tie; a pair with a side missing, or a side
   that could not be held to the same rules, is invalid and counts for
   nothing. Work a check refused never wins, whatever it cost.
2. **It says one of six things:** helpful, harmful, redundant,
   inconclusive, not supplied (the thing was for none of this work, so
   nothing was compared) or invalid. It says them with the pairs counted
   and with how likely a split that lopsided is by chance (the sign
   test). Inconclusive is a result.
3. **The lines are heuristics, in settings and on every document:**
   which way it went is said only where chance is under 5%
   (`COMPARE-MOST-CHANCE`), and no difference is said only over six
   pairs (`COMPARE-FEWEST-PAIRS`), with the words that it is not proof
   there is none.
4. **Cost is said as far as it is known.** A run that reported no cost
   is counted apart and is never nothing; cost for each accepted piece
   of work is given only where every run said its cost.
5. **`tools/bench compare` makes no run of a model.** It reads results
   of runs already made (`bench run`, which spends only what it was told
   it may, under the ledger's ceiling), or has a stand-in do made-up
   tasks by rule: `--stand-in`, at no cost, saying the same every time.
   Around the stand-in everything is real: the staged repository, the
   lesson kept there, what a run would be told (decided where every
   run's is) and the task's check.
6. **Two comparisons are built:** a lesson on and off (five sets: one
   that helps, one that harms, one not needed, one that cuts both ways,
   and a control whose lesson is for other files), and a step's dossier
   against every earlier report in order under the same budget, which
   says what reached the context and what each side was told.
7. **Nothing else moves.** A comparison writes results only where it is
   told to (`--out`). It adds no outcome, moves no lesson, ranks no
   agent and starts nothing by itself. A person reads it and decides.

## What is not built

- Shorter prompting, a planning phase and one agent against another are
  compared today as arms of `bench run` and read with `compare --with
  --without`; there is no stand-in for them.
- A comparison is not written onto the lesson it was about. `321
  lessons show` says the benefit is undemonstrated and names this
  command.
