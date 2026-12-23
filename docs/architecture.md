<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Architecture: what 321 keeps apart

An agent is who. A harness is how. 321 matches what an agent's work
needs to a harness that can be held to it, controls what the run is
allowed, and returns evidence. A work system may hand 321 a package;
321 is the same runtime with none.

The rule the rest follows from: **an agent may adapt how it works, and
it cannot change the mechanisms or the human rules that hold it.**
Everything an agent writes or carries (its prompt, its skills, its
lessons, its own IZ4, its answer) is read by the runtime and is never
the runtime.

This page says what is built, by the five things 321 keeps apart, and
what is not. The decision behind the boundaries is
`decisions/0001-agents-adapt-rules-do-not.md`.

## Five things, kept apart

| | the question | where it lives | who can change it |
|---|---|---|---|
| capability | can this harness, or 321, do the thing and hold it? | the adapter's report: `321 harness can` | whoever ships the adapter |
| authority | is this run allowed to? | the work package's grants, cut down by local policy and the agent package's own limits | the person who issues the work, and the person whose machine it is |
| policy | how should the agent use what it is allowed? | the agent package: prompt, skills, curation; lessons of the place | the agent's publisher; a person, through a lesson |
| intention | what must stay true? | the project's IZ4, and the agent's own | the owner, a person, by approval |
| evidence | what can be shown to have happened? | run events and the receipt, under a digest and a signature | nobody, afterwards |

A harness being able to do a thing grants nothing. `321 harness can`
never says "authorised"; a receipt says what was granted.

## What is built

**Agent.** A package under one digest: identity and personality,
prompts, skills, its own IZ4, what it requires, may be given and is
denied, and how it curates model and effort. A run is pinned to that
digest and the receipt carries it.

**Skill.** Words: knowledge and procedure. A skill may name the
capabilities it requires and prefers (`skill-driven-harnesses.md`). It
adds no tool and no permission: one named for a run that lacks what it
requires is refused.

**Harness report.** Each adapter says which features it enforces and
whether the harness or 321 does it, how far each claim has been seen on
the real harness (version and day), what the harness has of its own
(advertised, discovered, available, verified), the controls it lets a
rule be put at, and now the three policy points below. `321 harness
can --json` is the document.

**Selection.** Deterministic: policy first (where work may go, what may
be kept and reached, preferred and denied harnesses), then whether the
harness is here, then whether it enforces every requirement and can
hold exactly these grants, then order. No record of earlier runs
routes work. If none is left the run is denied; it is never given to
one that can do less.

**Authority.** Grants are the intersection of what the package asks,
what local policy allows and what the agent package permits. Holding a
run to them is itself a requirement a harness must enforce.

**Intention.** The project's IZ4 is read by the `iz4` controller, told
to the agent, asked before actions where the harness has a hook, and
checked against the finished work by the runtime. The receipt records
the IZ4's digest and how far it was taken: aware, checked, guarded,
verified, with every gap. It also says how each promise stood when the
finished work was checked, as `iz4 verify` reported it: `checked` by
the tests that name it, passed or failed, or left for a person's
`review` because no test names it. A promise the agent was only told
of is never said to be checked. If the IZ4 changes during a run the change
is recorded and it is re-read.

**Learning.** A lesson has an owner (the repository or a named
knowledge store), a scope, provenance and a state, and is confidential
to its scope. It is told only to work in that scope. Going wider is a
person making a skill of it. Harness notes are a separate thing and
come only from documentation, probes and benchmarks.

**Operations and reports.** What agent work in a repository set out to do,
step by step, and what each action left: `local/operation/NAME/STEP/REPORT`,
kept under `.321/operations` in that repository, written once and recalled
by address, by typed link or by words. A report is its writer's word and
grants nothing; a run's receipt is referred to by digest, not copied. A
work system's references ride on it verbatim. See
`decisions/0007-tracks-and-trails.md`.

**Evidence.** The receipt binds the package digest, the agent digest,
the plan, each attempt, tool calls, files changed, external actions,
approvals, controllers and cost. It now also carries `authority`:

- `requested`, `granted`, `withheld`: what was asked, what the run
  held, and the difference
- `policyDigest`: the local policy it was held under
- `guarantees`: each thing that had to be held, `enforced` (by the
  harness or by 321), `advisory` or `unavailable`, with how far the
  claim goes: `declared`, `seen_on_harness` or `observed`
- `selection`: the harness, what put it first, and each one passed
  over with its reason

## The three policy points

Where a rule can be put before something happens. Each harness answers
for the same three, in one of four words:

| point | means | today |
|---|---|---|
| `before_external_effect` | before a tool call or action leaves the run | native where the harness has a hook 321 is asked at (Claude Code); otherwise unavailable, and the tool list and sandbox are what hold |
| `before_compact` | before the harness shortens what the agent has in mind | unavailable everywhere: nothing wires a rule to it |
| `before_finish` | before the run is counted finished | native where the harness has a hook for it (Claude Code); mediated elsewhere: 321 checks the finished work itself, after the harness ends |

`native`: the harness's own hook. `mediated`: 321 does it outside the
harness. `advisory`: the agent is told and nothing is stopped.
`unavailable`: there is no such point.

## Gaps

- **Effects are held by tool lists and the harness's sandbox**, not at
  each effect boundary. A granted shell can do what a named tool was
  refused, within the sandbox. The typed grants are the canonical
  actions so far (`repo.write`, `shell.run`, `net.fetch`,
  `browser.act`, `deploy.invoke`); there is no `git.push` or
  `message.send`, and no boundary of 321's own for the network or
  credentials.
- **No agent-authored policy runs.** An agent's adaptive policy is its
  curation (model, effort, ladder) and its words. There is no typed
  policy language, no verifier and no loader.
- **`before_compact` is nowhere.** What must survive compaction is
  protected by no rule.
- **No IZ4 promise is bound to a runtime rule of 321's.** The receipt
  says which promises tests checked and which are left to a person; it
  cannot yet say a promise was enforced as the run went, because no
  promise names the rule that would enforce it.
- **Memory** beyond lessons, reports and a continued session is not a
  thing an agent carries. A step's reports are chosen by need to know and
  compiled into the dossier its run is told; a run on no step is told
  none.
- **Lessons made from a run are not on that run's receipt.** The
  receipt is sealed first; the lesson's provenance names the run.
- **Cross-harness learning** stops at the scoreboard a person reads.

## Next

Let a promise name the runtime rule that enforces it (a grant that
must not be held, a network limit, an approval that must be exact), so
the receipt can say `enforced` for that promise and by which rule.
That is a change to what an IZ4 card may say, and so the owner's to
decide.
