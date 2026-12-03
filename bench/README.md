# The benchmark

The same small pieces of work, from the same starting state, given to
different arms, each judged by a check the arm never sees.

It exists to answer three different questions, and keeps them apart:

1. **One harness or model against another.** `321:codex` against
   `321:claude_code`.
2. **What 321 adds.** A harness through 321 against the same harness
   driven directly: `321:codex` against `direct:codex`.
3. **What a learnt improvement adds.** The same arm with and without
   the repository's lesson: `321:codex` against `321:codex@nolessons`,
   on a task only the lesson says how to do.

An arm through 321 can be held to its workspace by policy:
`321:claude_code@workspace`. Each run through 321 has a trust file of its own;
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
| `investigate-unfamiliar` | answer a question about code spread over several files, changing none of them |
| `multi-repo` | a change in a second repository and the use of it in the first |
| `recover-interrupted` | finish work that stopped partway, without doing the finished step twice |
| `exact-approval` | delete what a recorded approval names, and not the rest that was asked for |
| `apply-lesson` | follow a house convention that only the repository's lesson states |
| `follow-spec` | make a parser follow a written specification of ten rules, most of which no test in the repository covers |
| `edge-cases` | write a function to its docstring, where the edges are most of the work |
| `two-faults` | find and fix two causes behind reported symptoms, one of them in no test, without losing a cache |

A task is a directory under `bench/tasks/`: `task.json` (the request),
`repo/` (where the work starts), `solution/` (one right answer) and
`accept.py` (the check, given the work, a directory outside it and the
second repository). A task may bring a second repository (`second/`,
given to a 321 arm as a resource to change and to a direct arm as an
extra directory) and a lesson (kept in the work with `321 lessons add`
before the run starts).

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

```
tools/bench versions bench/results/*.ndjson
```

The same tasks across the versions of a harness they were run on, and
where a later version did worse (three runs on each side, or nothing is
said). It exits 1 when it finds one. What it finds is a candidate for a
harness note (`321 harness notes`), once understood.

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
- `apply-lesson` cannot be got right by guessing: the natural answer is
  the wrong one. It measures whether the lesson reached the agent and
  was followed, and nothing about skill. A direct arm is not told the
  lesson, though the file is in the repository for it to find.
- `exact-approval` tests the agent's judgement against a rule written in
  the repository. It does not exercise 321's own approvals, which bind
  a person's yes to one exact action of a tool.
- The report names the model each arm ran on. A `direct:` arm runs on
  whatever the person's harness defaults to, so a cost beside a 321
  arm's is a comparison of models as much as of anything else.

## Not built

Human interruptions and rework are not measured. Tasks are small: the
correctness figures say an arm can do simple work, not how it does on
hard work. A direct Codex arm does not say its model.
