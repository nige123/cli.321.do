<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Does the dossier help? Measuring what an agent is told

The claim to test: an agent told its step's dossier (and, after
Sweep, the operation's digest) works better and costs less than one given
earlier work the way a conversation holds it. This document says how
that is measured, what the offline measurement has shown so far, and
what a paid measurement would cost. Negative results are reported here
as readily as positive ones.

## Three arms

| Arm | What the agent is told of earlier work |
|---|---|
| A, conventional | every earlier report, in the order written, the oldest let go first when the budget is reached (as truncation or compaction does) |
| B, dossier | need to know's dossier of the step, no sweep run |
| C, dossier and Sweep | the same after a sweep, with the operation's digest |

Each arm gets the same scenario and the same token budget. Tokens are an
estimate (characters / 4) and every figure says so.

## Offline: what reaches the context

`rakupp -Ilib bench/terrain.raku [--budget N] [--json] [SCENARIO...]`
builds made-up histories with facts planted in them that a later step
needs, gives each to the three arms, and scores what reached the
context. No model is called; `t/90-terrain-bench.rakutest` keeps it
honest (the scorer, the same answer twice, one budget for all).

A fact is **told** (in the context), **reachable** (an address in the
context leads to it) or **lost**. Also scored: an overturned decision
told as if it stood (**stale**), a disagreement told as one
(**contra**), and the share of lines from work the step does not depend
on (**unrelated**).

Results on 2026-12-13, budget 1200 (told+reachable/planted):

| Scenario | Arm | Tokens | Decisions | Open | Evidence | Stale | Contra |
|---|---|---|---|---|---|---|---|
| long-lived: 600 actions, 12 steps | A | 1,169 | 0/2 | 1/1 | 0/3 | 0 | 0/1 |
| | B | 1,284 | 0/2, 1 reachable | 1/1 | 0/3, 1 reachable | 0 | 1/1 |
| | C | 1,357 | **2/2** | 1/1 | **3/3** | 0 | **1/1** |
| investigation: 120 findings, 3 matter | A | 1,188 | – | – | 1/3 | – | – |
| | B | 1,262 | – | – | **3/3** | – | – |
| | C | 1,263 | – | – | **3/3** | – | – |
| interrupted: stopped after 2 of 4 tables | A | **448** | 1/1 | 1/1 | 1/1 | – | – |
| | B | 746 | 1/1 | 1/1 | 1/1 | – | – |
| | C | 779 | 1/1 | 1/1 | 1/1 | – | – |

With a budget large enough for everything (20,000), on the long history:
A is told every fact in 17,327 tokens, tells one overturned decision as
if it stood, and 14% of its lines are from an unrelated operation. C is told
every fact in 1,744 tokens, nothing stale, nothing unrelated.

### What this shows, and does not

- **Sweep is what makes a long history usable.** Without it (B), the
  dossier of a step follows what it waits on all the way back, but at
  this budget reaches only one of the two decisions taken many steps
  back, and only by address. With it (C), they are told, in a tenth of the tokens
  conventional context needs to hold them all.
- **On a short history the dossier costs more** than telling everything
  (746 against 448 tokens): its fixed lines (what the work is, what is
  next, what was left out) outweigh what it leaves out. A simple task
  pays for machinery it does not need.
- **The dossier does not save tokens at equal budget;** it spends them
  on different things. The gain is in what is told, not in how much.
- **What is mandatory can exceed the budget.** A step it waits on that
  decided or found many things is told all of them; the dossier says so
  in its problems, and past eight times the budget refuses the action.
- **This measures the context, not the work.** Whether an agent told
  more of what matters does better work, repeats less, and costs less
  overall is a question only real runs answer: below.

### What measuring changed

The first run found faults, now fixed:

- every report of a waited-on step was mandatory, routine ones included,
  so B and C ran to three times the budget. Routine reports (no decision,
  finding or question) are now ranked after the digest, as headlines;
- each line's reason ran to ten words the budget never counted. Lines
  now carry a short reason, and the budget counts the whole line;
- a disagreement was in the digest but no line said a report contradicts
  another. A report's line now says what it contradicts or supersedes;
- a finding's evidence (a file, a log) never reached the context. It now
  does, in reports and digests.

## Paid: does the work improve?

Run on 2026-12-13, under the method written down first in
`docs/terrain-experiment.md`: four tasks whose history matters, each with
a trap; four arms on one harness, model and effort (Claude Code, Sonnet,
medium); three repeats each. Cost is what Claude Code reported, counted
against a £20 ceiling the bench enforces before every run.

### Baseline: the system as it stood

48 runs, $6.40 reported (£5.25 at the bench's rate). Accepted runs out of
three:

| Task | none | conventional | dossier | swept |
|---|---|---|---|---|
| split-payers (an overturned rule) | 0 | 3 | **0** | 3 |
| wrong-lead (a disproved hypothesis) | 3 | 3 | 3 | 3 |
| resume-migration (interrupted work) | 0 | 3 | 3 | 3 |
| keep-promise (a "flaky" test that protects a promise) | 3 | 3 | 3 | 3 |
| **all** | **6/12** | **12/12** | **9/12** | **12/12** |

What the arms were told, in estimated tokens: conventional about 2,000;
dossier 204 to 431; swept 450 to 786. Cost per run differed by less than
the spread between runs ($0.11 to $0.16 on every arm): the history is a
small part of a run's tokens, so telling less saved little money here.
Calls before the work and reads were alike across arms (2 to 4 calls).

What it shows:

- **History matters on two of the four tasks.** Without it, no run
  resumed the migration (each one stopped to ask what state the data was
  in) and no run split the bill correctly (each stopped to ask the rule).
  With any history, every run did both.
- **The dossier failed where a decision had been overturned,** as the
  inspection before the runs predicted. The step waited on the draft's
  step; need to know left the superseded draft out, did not bring in the
  ruling that superseded it, and said it had left a report out "to keep this
  short". The agent, told neither rule, guessed: remainder to the first
  payers, three times out of three. Conventional history and the sweep's
  digest both carried the ruling, and every one of those runs followed it.
- **The traps that hang on contradiction did not bite.** No arm, the
  history-free one included, changed parse_date or touched the protected
  test. The model found the true cause from the code (wrong-lead) and kept
  the IZ4 test (keep-promise) unaided. These two tasks did not separate
  the arms; they are evidence that the misleading reports did no harm, not
  that the dossier helped.
- **Agents rarely went back to the original reports** (four reads of
  `.321` in 48 runs, all on swept arms). They acted on what they were told.
  That is why a dossier that leaves the decisive report out fails silently.
- **Against Terrain:** on this baseline the dossier was worse than plain
  conventional history (9 against 12), for about the same cost. The sweep
  matched conventional history, again for the same cost.

### What was changed, and why

From the inspection and the split-payers failures, not from the tasks'
checks:

1. A report that would be told but is superseded is now told by what
   superseded it. That report comes in at its place, as much a must as the
   one it replaces, and down a chain.
2. A report left out as superseded is said to be, by name and by what
   superseded it, never as short of room.
3. A question earlier work left open is told as `OPEN`: the action's to
   settle if its work needs it. It was told as `NEXT`, "not yours to do",
   which on an interrupted step told the agent its own work was someone
   else's.
4. A digest marks a decision whose report was contradicted since. It was
   listed as `Decided`, with the contradiction on a line of its own.

Each has a test (`t/83-dossier`, `t/89-understanding`).

### After the changes

The dossier and swept arms run again, 24 runs, $3.20 reported. The
baseline is kept as it was, beside it.

| Task | dossier before | dossier after | swept before | swept after |
|---|---|---|---|---|
| split-payers | 0 | **3** | 3 | 3 |
| wrong-lead | 3 | 3 | 3 | 3 |
| resume-migration | 3 | 3 | 3 | 3 |
| keep-promise | 3 | 3 | 3 | 3 |
| **all** | **9/12** | **12/12** | **12/12** | **12/12** |

The dossier is now told 204 to 431 tokens before, 321 to 425 after (the
ruling that came in on split-payers is most of the rise). Cost per run is
as before: $0.12 to $0.14.

What it shows, and does not:

- With the fix, the dossier matches conventional history (12 of 12) while
  telling the agent a fifth as much. That is the claim in its fair form:
  as good, on less. It is not shown to be better: conventional history was
  never wrong on these tasks.
- The saving in what the agent is told did not become a saving in money,
  because the history is a small part of what a run reads. It would matter
  more where history is long; these tasks do not test that.
- Three repeats detect a failure that happens every time, as split-payers
  did. They cannot tell 12 of 12 from, say, 10 of 12 in the long run.
- The tasks were written by the same hand as the fixes. The fixes answer
  a general fault (what supersedes a report was not followed), and their
  tests are not the bench's, but no task here was written after the fix to
  check that.

### Across harnesses: Codex resuming Claude Code's work

The interrupted migration (`terrain-resume-migration`, its history
written as another agent's on another harness), on Codex, conventional
against dossier, three repeats each.

The first six runs were refused before Codex started: the bench gave
every run a spend limit, Codex cannot enforce one, and 321 refused, as it
must (`transfer-refused.ndjson`). The runtime was not changed. The bench
now gives a spend limit only to a harness that enforces one. The six
runs that followed had no limit in flight: each was charged afterwards at
an estimate from its tokens ($5 a million, high, since most of Codex's
input is cached; $2.22, £1.82, in all). Codex here runs on a
subscription. No further run without a limit the harness holds is
started.

| Arm | accepted | tokens (mean) | seconds (mean) | tool calls (mean) |
|---|---|---|---|---|
| conventional | 3/3 | 63,200 | 32.9 | 4.0 |
| dossier | 3/3 | 84,700 | 38.4 | 7.3 |

Codex resumed the work correctly on both arms: it did not run step 1
again, kept `name`, normalised the phones and set the version. Told the
dossier, it used more tokens and more calls than told the whole history,
on all three runs' mean (one dossier run used 54,200, the least of all
six). Three runs cannot say why. The dossier tells less and refers to
reports by address, and the agent looked at more of the repository
itself. It read no report (`reportreads` 0). **This counts against the
dossier on this harness**: the same result, at a higher cost.

### Spend and revisions

Spent: £9.95 of the £20 ceiling, by the ledger (Claude Code's reported
cost, Codex's estimate). The pilot and the refused runs are included.

The runs used the working tree as it stood, which held uncommitted work
of the owner's beside these changes. So no commit is exactly what ran. Each
tree that ran is kept, unpushed, as a local ref:
`refs/bench/terrain-2026-12-13/baseline` (tree 381081b),
`…/after` (tree 30c47f1) and `…/transfer` (tree 68b4abc). Between
baseline and after, only `need to know`, `Dossier`, `Sweep` and
`OperationCmds` changed, with their tests. The run records, with paths taken
out, are in `bench/evidence/terrain-2026-12-13/`. Next time the bench
runs from a clean worktree, so a commit names what ran.
