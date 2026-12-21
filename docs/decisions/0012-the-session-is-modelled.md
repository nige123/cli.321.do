<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0012: A run's session is modelled, not sliced

2026-12-21. Decided by the owner.

## What was wrong

Decision 0010 made the run's session "a class with a role for each thing
it does". That got one large module down to nine files, and it was
slicing, not modelling. The eight roles had no state of their own: each
reached into the one class for its package, receipt, grants, skills and
directives, so the class still had more than thirty attributes and every
role could write any of them. The receipt was a hash that many places
wrote by key. The runner settled a run by poking the session from outside. To
follow one idea a reader had to hold the whole class in mind.

## What was decided

1. **Each thing a run keeps is an object that owns its state.** Under
   `Run/Session/`: the `Door` a package comes in by, the `EarlierRun` it
   goes on from, its `Grants`, its `Budget`, its `Placement` on a harness
   or a procedure, its `Governance` (a `Governing` for each controller,
   and a `HookLog`), its `PinnedSkills`, its `GivenResources`, its
   `CompletionChecks`, its `DoneConditions`, its `Deliveries`, its
   `Telling` of events, its `InstructionHistory`, and its `Attempts`, each
   one an `Attempt`.
2. **The receipt is an object, written in the run's own words.**
   `Receipt` begins when the run does and is sealed once. A part says
   what it knows through a method that names the thing said
   (`authority-is`, `placed-on`, `add-attempt`, `block-on`,
   `ends-at-a-limit`), so each is said one way and in one place. What the
   document holds, and in what order, is still the protocol's.
3. **A part that will not have the package says so with a `Refusal`.**
   Settling a run reads as a list: the door, the earlier run, the agent's
   own IZ4, the grants, the checks, the resources, the skills, the
   placement. The first to refuse ends it, and nothing has run.
4. **`Session` tells the story and nothing else**: it begins the record,
   is refused or settled, drives its attempts, puts what the last one
   left on the receipt, checks the finished work and seals it. The
   `Runner` is the front door: it has the harnesses and makes the session.
5. **A part is handed what it needs, by name, when it is made.** None
   holds the session. The directives are given their boxes, the telling
   and the history; the attempts are given each part they work with.

## What it does not change

What a run does. Every receipt, event and history line is the one it was,
in the order it was, and the suite says so. `use Do321::Run` gives a
caller the names it gave before; each now comes from the module that owns
it (`Run/Options`, `Run/Prompt`, `Run/Cost`).

## What was given up

A little start-up time: the run is 28 modules where it was 10, and each
one loaded costs something. The compiled program, which is what people
run, starts in 0.12 seconds where it took 0.11.
