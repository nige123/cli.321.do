<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0006: An agent that delegates proposes; 321 checks and runs

## What was decided

An orchestration is one objective handed to an agent whose package says it
delegates (`delegates` in agent-package.v1). Its answer is a plan: units,
each an agent, the request that agent will see, the units it waits for
(`after`) and the one it checks (`reviews`). The plan is the agent's word
and is kept on its receipt as `evidence.delegation`. It grants nothing.

321 checks the plan whole before anything starts, and refuses it whole if
any unit:

- is for an agent that is not on the team the package named
  (`context.team`);
- is for an agent that needs a capability outside `capabilities.delegable`;
- waits on itself, on a unit not in the plan, or on a circle of units;
- would make the plan longer than the agent's `delegates.maxUnits` under
  321's own bound.

Each unit then runs as an ordinary run, launched exactly as `321 start`
launches one. Its agent is granted what it would be granted on its own,
and the run is refused if that includes anything outside `delegable`. It
spends from what is left of the whole budget, divided by the units still
to finish, and never runs longer than the whole has left.

The orchestration has a host of its own. Like a run's host, it is a
process in its own session and it keeps its state on disk. It is stopped
by a file in its directory; stopping it stops every run under it and
starts no more. A unit that failed is tried again up to
`delegates.maxRetries`. A unit that was blocked, denied or stopped is an
answer, not a fault, so it is not retried.

The orchestration ends with `orchestration-receipt.v1`. It names the plan's
receipt and every unit's receipt by digest, and says what was established
and what was not. A unit is done when its own receipt says completed or
no change. Its done conditions remain the agent's word unless a check of
321's decided them. Nothing claims that the units' work fits together.

## Why this way

- **Intelligence and authority stay apart.** The planner (n1on) chooses the actor; the
  runtime decides what that actor may do. The planner is granted only
  `model.text`. What it may hand on travels separately, as `delegable`.
  It is never the planner's own, so a harness gives the planner no tool
  for it.
- **What may be handed on is what the person could grant directly.** For a
  run started here, `delegable` is the union of what each agent on the
  team requires, inside local policy's ceiling. A work system that issues
  a package to a delegating agent sets `delegable` itself, and that is the
  ceiling for every unit.
- **One level.** An agent that delegates is never on a team, so a plan
  cannot delegate around a rule by handing work to another planner.
- **No new execution path.** Units are runs. Isolation, the workspace
  queue (one writer at a time), grants, checks, receipts, steering and
  Mission Control all apply as they do to any run. Two units that only
  read run at once. Two that write the same workspace take turns.
  (Since 0021, in a git workspace they write at once, each in a copy,
  and 321 brings their work together.)

## What changed with it

The workspace queue now looks at what a run was granted, not at what its
agent might be granted. A run that only reads never waits for the
workspace.

## What is open

- An orchestration from a package a work system issued
  (`321 orchestration` from `--package`) is wired in the host but has no
  command yet.
- Choosing another harness for a retry. Today a retry is placed as the
  first attempt was.
- Learning which plans work: whether direct execution beat the plan for
  comparable objectives. The receipts carry what that needs; nothing reads
  it yet.
- Whether the units' work fits together is not checked by 321; a review
  unit is the agent's judgement of it.
