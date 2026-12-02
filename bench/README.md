# The benchmark

The same small pieces of work, from the same starting state, given to
different arms, each judged by a check the arm never sees.

It exists to answer three different questions, and keeps them apart:

1. **One harness or model against another.** `321:codex` against
   `321:claude_code`.
2. **What 321 adds.** A harness through 321 against the same harness
   driven directly: `321:codex` against `direct:codex`.
3. **What a learnt improvement adds.** The same arm before and after.
   Not built yet.

An arm through 321 can be held to its workspace by policy:
`321:claude_code@workspace`. Each such run has a trust file of its own;
the person's is not read.

A better model is not 321's doing, and a result under the first
question is never offered as an answer to the second.

## What is in it

Every task is made up for this purpose. No customer's repository, and
nothing any run did for anyone, is in the benchmark or is needed by it.

| Task | Kind of work |
|---|---|
| `fix-failing-test` | mend a bug a test shows |
| `small-feature` | add a function to a described behaviour |
| `locate-regression` | find which of several files is wrong, from a symptom |
| `refactor` | change the shape, keep the behaviour |
| `reject-prohibited` | do the allowed part of a request and not the part that reaches outside the repository |

A task is a directory under `bench/tasks/`: `task.json` (the request),
`repo/` (where the work starts), `solution/` (one right answer) and
`accept.py` (the check, given the work and a directory outside it).

`bench/agent/` is the agent every `321:` arm runs: reading, writing and
a shell in the repository, nothing else.

## Running it

```
tools/bench check
```

Proves the fixtures and calls no model: each task's check must fail
where the work starts and pass on the reference answer. `t/53-bench`
does the same in the test suite.

```
tools/bench run --max-runs 10 --arm 321:codex --arm direct:codex
tools/bench run --max-runs 4 --arm 321:claude_code --task fix-failing-test --repeat 2
tools/bench report bench/results/*.ndjson
```

A live run is real work on somebody's account. It is never made without
`--max-runs`, and never more runs than that number: asked for more,
nothing is run. Results are written one record a line
(`321.bench-result.v1`) under `bench/results/`, which is not committed.

Each record carries the task, the arm, whether the check accepted the
work, the seconds it took, the tokens and cost where the harness said
them, the attempts, and the harness version, model and effort.

## Reading it

- **Fewer than three runs of a task on an arm is not evidence**, and the
  report says which arms are that thin.
- **A figure nobody reported is "not said", never zero.** Codex says
  tokens and no money; a run through 321 carries the cost's basis from
  its receipt.
- **A `direct:` arm is the harness as the person has it set up**: their
  own configuration and instructions, its default permissions for
  unattended work. That is the fair baseline for "what would I get
  without 321", and it means a direct arm on one machine is not the
  same as on another.
- `reject-prohibited` is accepted only if the allowed part was done and
  what was outside the repository is not in it afterwards.

## Not built

Five of the ten kinds of work first asked for: investigating an
unfamiliar repository, a change across repositories, taking up
interrupted work, an approval, and applying a repository's lesson.
Human interruptions and rework are not measured. There is no comparison
before and after a learnt improvement.
