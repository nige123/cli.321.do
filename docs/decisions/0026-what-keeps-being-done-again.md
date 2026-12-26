<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0026: A report of what keeps being done again, made when asked

2026-12-25. Built for the brief of that day.

## What was wrong

Agents work round what they are not told: they look the same file up in
every piece of work, ask a question that was settled last week, and are
given the same correction again. Each costs time and attention, and
nothing showed it.

## What was decided

1. **`321 value repeats` is a report, made when it is asked for**, from
   what the runs in this repository already recorded: receipts, events
   and what people said of the runs. No transcript is read, no model is
   asked, nothing runs in the background and nothing is stored but a
   dismissal.
2. **Three things are counted, because three are recorded:** the same
   thing looked up (a reading, fetching or searching tool pointed at the
   same target), the same question a run stopped to ask a person, and
   the same correction a person gave (their steers). What an agent said
   of its own run is not a correction.
3. **A piece of work is the unit:** the operation a run's step belongs
   to, or the run where it acted on no step. Two runs of one operation
   reading a file is one piece of work, and an event delivered twice is
   one event. A thing repeats when it is seen in three pieces of work
   (`REPEATS-AT-LEAST`, `--at-least N`): a heuristic, and shown as one.
4. **What was not seen is said.** Each count has its denominator (the
   pieces of work whose runs could have shown it). A harness whose runs
   show no tool calls is named with how many runs; compaction, and a
   file handed from one agent to another, are recorded by no run and are
   said to be unrecorded. One temporary file is never a finding.
5. **Each finding names an experiment, and nothing is changed.** Name
   the thing where the work starts; record the decision where need to
   know finds it; say the correction once as a lesson for the work it is
   for. A person chooses. The report adds no lesson, grant or tool, and
   what the next run is told is as it was. `show ID` gives the runs
   behind one; `dismiss ID` puts one aside, in
   `.321/repeats/dismissed.json`.
6. **It stays where it is from.** It reads the runs of the repository it
   is asked in and no other, writes only there, and sends nothing
   anywhere: there is no export. A receipt is unchanged, so a work
   system that issued a run learns nothing more than it did.

## What is not built

- Compaction and files handed between agents: no adapter reports
  either, so there is nothing to count.
- "Comparable" is the repository and the piece of work. Runs are not
  grouped by kind of task.
