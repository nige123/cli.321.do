# Does the horizon help? Measuring what an agent is told

The claim to test: an agent told its step's Horizon of Care (and, after
Sweep, the track's digest) works better and costs less than one given
earlier work the way a conversation holds it. This document says how
that is measured, what the offline measurement has shown so far, and
what a paid measurement would cost. Negative results are reported here
as readily as positive ones.

## Three arms

| Arm | What the agent is told of earlier work |
|---|---|
| A, conventional | every earlier trail, in the order written, the oldest let go first when the budget is reached (as truncation or compaction does) |
| B, horizon | the Careometer's horizon of the step, no sweep run |
| C, horizon and Sweep | the same after a sweep, with the track's digest |

Each arm gets the same scenario and the same token budget. Tokens are an
estimate (characters / 4) and every figure says so.

## Offline: what reaches the context

`rakupp -Ilib bench/mindspace.raku [--budget N] [--json] [SCENARIO...]`
builds made-up histories with facts planted in them that a later step
needs, gives each to the three arms, and scores what reached the
context. No model is called; `t/90-mind-bench.rakutest` keeps it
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
if it stood, and 14% of its lines are from an unrelated track. C is told
every fact in 1,744 tokens, nothing stale, nothing unrelated.

### What this shows, and does not

- **Sweep is what makes a long history usable.** Without it (B), the
  horizon of a step follows what it waits on all the way back, but at
  this budget reaches only one of the two decisions taken many steps
  back, and only by address. With it (C), they are told, in a tenth of the tokens
  conventional context needs to hold them all.
- **On a short history the horizon costs more** than telling everything
  (746 against 448 tokens): its fixed lines (what the work is, what is
  next, what was left out) outweigh what it leaves out. A simple task
  pays for machinery it does not need.
- **The horizon does not save tokens at equal budget;** it spends them
  on different things. The gain is in what is told, not in how much.
- **What is mandatory can exceed the budget.** A step it waits on that
  decided or found many things is told all of them; the horizon says so
  in its problems, and past eight times the budget refuses the action.
- **This measures the context, not the work.** Whether an agent told
  more of what matters does better work, repeats less, and costs less
  overall is a question only real runs answer: below.

### What measuring changed

The first run found faults, now fixed:

- every trail of a waited-on step was mandatory, routine ones included,
  so B and C ran to three times the budget. Routine trails (no decision,
  finding or question) are now ranked after the digest, as headlines;
- each line's reason ran to ten words the budget never counted. Lines
  now carry a short reason, and the budget counts the whole line;
- a disagreement was in the digest but no line said a trail contradicts
  another. A trail's line now says what it contradicts or supersedes;
- a finding's evidence (a file, a log) never reached the context. It now
  does, in trails and digests.

## Paid: does the work improve? (not run; needs authorisation)

Nothing below has been run. No model spend is made without an explicit
yes, and the bench never runs more than `--max-runs`.

**Tasks.** Each scenario above becomes a task in a repository, with a
check the agent never sees (as `bench/tasks/` does):

1. *long-lived:* "add partial refunds". Accepted only if amounts stay
   integer pence, chargebacks go to disputes, and the settlement retry
   is not assumed idempotent.
2. *interrupted:* "finish the migration". Accepted only if lines and
   payments are migrated and customers and invoices are not done again.
3. *investigation:* "make the monthly report fast". Accepted only if the
   per-customer queries are batched and the cache is left as it is.
4. *handoff:* task 1 begun on one harness and finished on another.

**Arms.** A, B and C as above, on one model and effort
(`claude_code`, Sonnet 5.5, medium), so the model is not what differs.

**Measured per run:** accepted or not; input and output tokens and cost
from the receipt (the harness's report, not an estimate); seconds;
whether finished work was repeated (task 2); whether an overturned
decision was followed (task 1).

**Runs and cost.** Prices from the Claude pricing page on 2026-12-13:
Sonnet 5.5 $2 per million input tokens, $10 per million output. Real
review runs through 321 on a step cost $0.12 to $0.18.

| Experiment | Runs | Estimate a run | Estimate |
|---|---|---|---|
| tasks 1 to 3, three arms, three repeats | 27 | $0.20 to $0.35 | $5.40 to $9.45 |
| task 4: two harnesses, arms B and C, three repeats | 12 | $0.25 to $0.40 | $3.00 to $4.80 |
| **total** | **39** | | **$8.40 to $14.25**, about £7 to £12 |

At the top of the estimate there is still room under £20 for one rerun
of a task whose result is unclear. Three repeats is the least the bench
counts as evidence; it detects a large difference, not a small one.

**What would count against the claim:** C accepted no more often than A,
or at a higher total cost; or B and C no better than A on the
interrupted task. Either would be reported as found.

**To run, once authorised:**

```
tools/bench run --max-runs 39 --arm 321:claude_code@model=sonnet@effort=medium ...
```

(The Mindspace arms on the live bench, A as a `--recall`-free run
given the conventional context, are to be wired before the first run.)
