<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0023: A run can work toward a target, and 321 says what it measured

2026-12-25. Built for the brief of that day: a person decides once
("page render under 1,500 ms, tests green, stop at £3"), goes back to
work, and later reads what happened.

## What was wrong

A package could say what done looks like only as pass or fail. Work
whose point is a number (faster, smaller, fewer) had to be driven by a
person: run it, measure, say "again", and keep track of which try was
best. The agent's own word was the only record of the number.

## What was decided

1. **A target is part of a package's completion**, beside its checks:
   `completion.target` names a measure, the line it must cross, the
   commit to start from, which check measures it, and when to stop
   trying. Nothing else was added: the checks that must pass are
   `completion.checks`, the money and time are `capabilities.limits`,
   and the condition the target decides is one of the package's own.
2. **The loop is inside one run.** Each try is an attempt of the run,
   so the budget spans them (budgets-span-attempts), the package is
   never changed (work-package-immutable), and stop, pause and steer
   work as they do for any run. There is no new host and no new kind of
   receipt.
3. **The work is tried in a copy.** 321 makes a copy of the workspace at
   the commit the package names and the agent works there. The person's
   files are not touched while it works; a candidate that fails is taken
   back out of the copy, and what the copy holds at the end is the best
   that passed.
4. **321 measures, never the agent.** The measuring check is a
   completion check like any other: issuer-bound, pinned, run confined.
   The last line it prints that is a number alone is the figure. 321
   runs it for the baseline and after every attempt (warm-ups dropped,
   the samples made one figure by the statistic named).
5. **A candidate is kept only if every other check passes and it beats
   what stands.** A faster page that breaks checkout is put aside, and
   the receipt says which check it failed. A check whose pinned file
   the candidate changed is `tampered`: put aside, and the file put back.
6. **Stopping is 321's.** Target met; nothing more to try
   (`maxAttempts`); attempts that gain less than `minimumImprovement`
   (`attemptsWithoutProgress`); the budget; a spend the harness did not
   report where a spending limit is set (`spend_unknown`, since what is
   left cannot be said). Running out is never a success: the run ends
   `blocked` with the best that passed, and says so.
7. **Refused before anything runs:** a commit that is not there, a
   baseline that cannot be measured, or one that is not what the
   package expected (within `tolerance`, a tenth where it does not
   say). A baseline that already meets the target and passes the checks
   ends `no_change` with no attempt made and nothing spent.
8. **An issuer can ask first.** `321 --json version` lists what this
   runtime understands (`"understands": ["completion.target"]`). A
   runtime that does not list it drops the part it does not know, so an
   issuer checks before it dispatches.

## What the receipt says

`target`: who measured (321), the line, the baseline, each attempt with
its figure, its checks and whether it was kept or put aside and why,
the best, what was gained, the outcome (`achieved`, `improved`,
`no_improvement`, `inconclusive`) and why the attempts stopped.

## What is not built

- Money is `maxUsd`, as everywhere in the contract. A package that
  wants another currency converts before it issues.
- A run stopped part-way is continued as any run is (`--continue`); the
  new run measures its own baseline and does not take up the earlier
  run's best candidate.
- The candidate of a run that missed its target is left in the copy,
  and the receipt names it. (One that met it is brought into the
  workspace: decision 0027.)
