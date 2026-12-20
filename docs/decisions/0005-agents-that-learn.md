<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0005: Mission Control for agents that learn

Status: built in 0.17.0 to 0.21.0, 2026-12-10, except where an item
says it is open. Each item says whether the owner ruled it or accepted
a recommendation.

## Context

The brief "Mission Control for agents that learn" asked that driving
agents through 321 become measurably better than driving a harness
directly, and that Mission Control show it: what the agents are doing,
whether they work well, whether they are getting better, and what that
is worth. Most of the machinery already existed (lessons on trial, kept
or reverted on evidence; outcomes beside receipts; `321 value`; harness
advice). What was missing was mostly in what a person could see, and in
two places where the record could say more than it knew.

## Decision

1. **Ruled: the strapline is "Ready. Set. Do."**, with "Drive agents
   that learn while they work." under it. "Set" is also what agents
   learn, which sets in over time. Ruled again on 2026-12-15: under it
   in the welcome is "Launch Agent Missions"; the first help screen
   still says "Drive agents that learn while they work.".
2. **Built: the flow is the lens's map.** Incoming work by source, the
   agents, every harness here (busy or not), and what is done; the
   arrows within a part, Tab between parts, and the window below says in
   full what the lens is on: a run, an agent or a harness.
3. **Built: an agent's view shows only what is recorded.** Runs, time,
   reported cost, outcomes said, how often a person stepped in, lessons
   by state, the harnesses it ran on, and how it compares with its own
   30 days before. Nothing is shown that no receipt or outcome records.
4. **Built: a receipt is read back, never rewritten.** `321 receipt
   show` and `e` in Mission Control: what was asked and happened, what
   checked the work and what nothing established, the authority, the
   time and cost with their basis, the lessons, what was said since, and
   the signature, which says who recorded the claims and never that they
   are true. Files are said to have changed in the workspace while the
   run was on, because the runtime sees the workspace, not the hand.
5. **Built: a judgement carries its judge and its cause.** `321 outcome`
   takes `--judge`, `--cause`, `--met`, `--unmet` and `--rework`. A name
   alone is never taken for a person: an outcome typed here is a
   person's, one said for someone else is from the judge the caller
   names, or from a judge not said. 123.do's TUI now says which (a
   person, or d1on, an agent).
6. **Built: a failure that is not the agent's teaches it nothing.** A
   run that went wrong because of its request, harness, model or
   authority makes no lesson for the agent and is no evidence for or
   against what it was taught; one that went wrong for its request,
   context or authority is not held against its harness.
7. **Built: value compares like with like.** `321 value` sets this
   period against the one before only for the same agent, harness and
   kind of work, three finished runs a side at least, with both figures
   and the runs each rests on. Time and cost are up or down, never
   better: only acceptance and stepping in are.
8. **Recommended, built: the screen's log keeps no words a person
   typed**, only a `/word` or a length; a pft note says where it was
   written only once it was.

## Open

- **Open for the owner: should evidence choose the harness?** Today the
  recommendation is advice (`321 harness recommend`), and 321 takes
  harnesses in the order policy gives. Letting the record pick would
  move a choice from the person and policy to the evidence.
- **Not built: context scope for lessons.** A package's correlation
  references pass through untouched, and a run a work system issued
  teaches nothing here, so a lesson kept for a body of work is the work
  system's to keep.
- **Not built: harness scope for lessons**, improvements to how 321
  drives a harness.
