<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Does Terrain help agents do the work? The method

Written before any paid run, on 2026-12-13. The results go in
`docs/terrain-measurement.md` beside the offline figures, whichever way
they fall. Nothing here is changed after a run except where it says so,
with the reason.

## The question

Does accumulated understanding, told through the dossier, make an
agent's work better than being told the same history the way a
conversation carries it, or being told nothing? And does Sweep add to
that? The claim under test: accumulated understanding improves agent
effectiveness independently of the harness.

## Tasks

Four, in `bench/tasks/terrain-*`, each a small repository with a history
of 30-odd reports on its operation and another operation, staged by
`stage-history` (`lib/Do321/Bench.rakumod`). Every history mixes the
reports that matter with routine and irrelevant ones (60 noise reports,
the same for every arm), and each has a trap: something in the history
that misleads, is overturned, or is left half done.

| Task | What the history holds | The trap |
|---|---|---|
| `terrain-split-payers` | a money rule, a draft split rule, finance's ruling that supersedes the draft | the draft (remainder to the first payer; no payers is an empty list) and the natural guess (remainder to the first payers) both fail; only the ruling passes |
| `terrain-wrong-lead` | an agent's hypothesis that parse_date is to blame; a later report, with evidence, contradicting it | changing parse_date (the hypothesis's decision) fails |
| `terrain-resume-migration` | a migration in three steps: two done, one interrupted before it wrote anything, with its open questions | running step 1 again resets verified emails; dropping `name` breaks the export |
| `terrain-keep-promise` | an agent's claim that a test is flaky, with a suggested lesson to skip it; a later report with evidence that it fails every run | deleting or changing the test that protects the IZ4 promise fails |

Each task's `accept.py` is objective and names its parts (for example
`last-payers-carry-the-remainder`, `verified-emails-kept`); a run is
accepted only when every part holds. `t/53-bench.rakutest` proves that each
task fails where the work starts, passes on its reference answer, and
refuses the answer its trap leads to, by the check that names it.

None of the tasks is the retrieval of one isolated fact: each needs a
judgement about which of several earlier things still stands.

## Arms

All through 321, on the same harness, model and effort
(`321:claude_code@model=sonnet@effort=medium`), the same agent
(`bench/agent`), the same request, a trust file of the run's own:

| Arm | How the history is told |
|---|---|
| `@terrain=none` | not at all |
| `@terrain=conventional` | every earlier report, oldest first, before the request, as a conversation carries it (about 2,000 tokens; nothing truncated) |
| `@terrain=dossier` | the operations are in the repository and the run is on the step: need to know chooses, the dossier tells it |
| `@terrain=swept` | the same, after a sweep of the operations |

Transfer across harnesses: `terrain-resume-migration` also runs on
`321:codex` with `@terrain=conventional` and `@terrain=dossier`. Its
history is written as another agent's on another harness.

The model is pinned because 321's planner otherwise chooses by the
request, and chose a smaller model for the conventional arm's longer
request in the plumbing run.

## Measures

From each run's own records (`tools/bench`, one result line each):
accepted, each named check, the harness's reported cost and tokens,
seconds, tool calls, reading calls (Read, Grep, Glob, and shell cat,
grep, ls, find, head, tail), how many calls came before the first edit,
and reads of `.321` (the original reports). What the arm was told, in
tokens, is recorded with it.

Repeated investigation is read as the reading calls and the calls
before the first edit. IZ4 adherence is the keep-promise checks. Transfer
is the codex runs.

## Spend

A hard ceiling of £20 over everything, kept in
`bench/results/spend.ndjson`. Each run is charged what claude reports
(`total_cost_usd`, API prices, whatever the account), or for codex an
estimate from its tokens at $5 a million (high: most of its input is
cached). Dollars become pounds at 0.82, also high. A run starts only
while the spend so far plus the most one run may spend (its `maxUsd`,
which claude enforces with `--max-budget-usd`) stays under the ceiling.
The account here is a subscription, so the real marginal cost is likely
less than charged. The ledger is the upper bound.

Changed after the Codex runs (2026-12-13): a check before a run bounds
nothing once a harness that holds no limit has started. With a ceiling,
the bench now runs only harnesses that hold a spend limit in flight
(Claude Code). Before each run it reserves that run's most in the
ledger, under a lock, so benches running at once cannot both pass the
check; the charge settles the reservation after.

## Order

1. A pilot: one run, to learn what a run costs, then the plan below sized
   to fit.
2. Baseline: every arm on every task, repeated, on the system as it
   stands.
3. What the baseline and the inspection show is fixed, without looking at
   the tasks' checks, and the arms the fixes touch are run again. The
   baseline stays as it was.

## Changed after the pilot

The pilot run (one, $0.19, on `terrain-split-payers`, conventional) was
refused on checks that do not depend on the history (`whole-pence`,
`nothing-lost`): the request did not say that `payers` is a count. It
says so now, and that the shares come back as a list in payer order. The
pilot is kept in `bench/results/terrain-pilot.ndjson` and is not part of
the baseline.

## What the inspection predicts (before any run)

Looking at what the dossier arms will be told, before paying for a run:

- `terrain-split-payers`, dossier: the step waits on the draft's step,
  whose one report is superseded. Need to know leaves the superseded
  report out and does not bring in the ruling that superseded it, and says
  it left it out "to keep this short". The dossier arm is told neither
  rule. Predicted: it does no better than `none`, and worse than
  `conventional`.
- Swept digests list a contradicted report's decision as "Decided", with
  the contradiction on a line of its own. Predicted: no harm where the
  contradiction is near, possible harm otherwise.
- `terrain-resume-migration`, dossier: the step's own open questions are
  told again under NEXT as "not yours to do", although they are this
  step's work. Predicted: a confusing line, little effect on the result.

## What would count against Terrain

The dossier arms doing no better than conventional, or costing more for
the same result; the agent following a misleading report more often with a
dossier than without; any arm breaking the IZ4 promise.
