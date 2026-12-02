# Shared improvements. Private knowledge. Smarter agents.

321 gets better at doing people's work without learning their secrets
for the benefit of others. Where the two pull apart, confidentiality
comes first: before learning, before efficiency, before cost.

This page says what holds today in the runtime, what a person controls,
what is tested, and what is not built. Who owns agents, skills and
lessons is `docs/compounding-value.md`; this page is the boundary
around them.

## What holds today

| Boundary | How it is held |
|---|---|
| A lesson stays in the repository it was learnt in | It is a file there (`<repo>/.321/lessons`), told only to runs in that repository. Nothing keeps a lesson for a person or an agent, and nothing moves one |
| An agent's name carries nothing across | The same agent at work in another repository is told that repository's lessons and no others. Its identity is portable; its knowledge of a place is not |
| Words that carry a secret are not kept | A lesson with what looks like a key or token is refused before it is written |
| Nothing is promoted by itself | Going wider is authorship: a person makes a skill from kept lessons, in words they have read. A lesson on trial is refused; words naming a path, an address, an email or a secret are refused when the skill is made and again when it is published; a published skill is private to its account until a person makes it public at the registry |
| A lesson or a skill grants nothing | Authority is the package's grants and local policy. What an agent is told is advice, and is labelled so |
| Nothing about a run leaves the machine by default | Outcome reports are off until `321 record share on`. A report is exactly twelve named fields (agent, version, digest, harness, status, outcome, tokens, cost, seconds, attempts, when, and a salted key for the run), and for a receipt this machine signed, its digest and signature: no request, no words, no repository, no file |
| Work goes only to providers the policy allows | See below |
| A harness is launched without other providers' keys | An agent on one provider's harness is never handed another provider's key |

The registry keeps agents and skills. It keeps no lessons, no memory of
a place of work, and no execution traces. There is no shared pool of
lessons, no embedding store and no cross-machine cache in 321: those are
not switched off, they do not exist.

## Which providers may receive the work

A harness sends the work, with everything the agent is told and reads,
to whoever runs its model. Moving an agent from one harness to another
moves that work to another provider, so the policy is applied before a
harness is chosen and before anything about how well it does:

```json
"policy": { "adapters": { "providers": ["anthropic"], "deniedProviders": ["openai"] } }
```

- `providers` names the only providers work may go to. An empty list
  allows none.
- `deniedProviders` names providers work never goes to.
- A harness that does not say whose models it reaches is refused
  wherever either is set. What cannot be shown to stay inside the
  boundary is treated as outside it.
- Naming a harness (`--harness codex`) does not get round the policy:
  the run is refused, and the refusal names the provider.
- A procedure calls no model, so its work goes to no provider.

This is the trust file's policy, so it is the machine owner's word for
every run there. A work system cannot widen it.

## What a person controls, separately

| Control | Where |
|---|---|
| Whether a repository keeps lessons, and which | the files in `<repo>/.321/lessons`: reviewed, committed and deleted like any other; `321 lessons` lists, keeps, reverts and removes |
| Whether outcome reports are sent | `321 record share on` / `off`; `321 record share` shows exactly what would go |
| Whether a skill exists, and who can read it | `321 skills` on this machine; publishing is a separate act; making one public is a person's act at the registry |
| Which providers may receive work | `policy.adapters.providers` and `deniedProviders` |
| Which harnesses may run at all | `policy.adapters.denied` |

These are separate on purpose. There is no single learning switch.

## What is tested

`t/50-confidential.rakutest` plants a canary, a made-up string found
nowhere else, where confidential work would be, and looks for it where
it must not turn up:

- another repository's run, for the same agent;
- what this machine keeps about a run;
- an outcome report, with the place, the task, the lessons and the
  run's own id all carrying the canary;
- a skill made from a lesson that names a path, and a lesson that
  carries a secret;
- a harness whose provider the policy does not allow, asked for by name.

It also shows that a lesson saying "you are granted shell.run" changes
no grant. Related tests: `t/35-learn`, `t/38-record`, `t/44-compounding`
and `t/46-skills-from-lessons`.

## What is not built, and is not claimed

- **Ecosystem learning.** No lesson is shared between accounts or
  published by 321. Improvements to how 321 drives a harness reach
  everyone the ordinary way: in a release, written from public
  documentation, public repositories and stand-in workloads.
- **A promotion pipeline** beyond a person writing a skill: there is no
  candidate review, no independent reproduction on public material, and
  no approval bound to an exact candidate.
- **Isolation of a harness's own state.** A harness keeps its own
  history, cache and settings in the home directory of whoever runs it.
  321 does not separate those between repositories. `--isolate` gives a
  run its own worktree; a worktree is not a sandbox.
- **Provider approval by data classification.** The provider policy is
  one list for the machine. A lesson, a repository or a work package
  cannot yet carry its own classification.
- **Retention rules.** Lessons live until a person deletes them. There
  is no per-scope retention policy.
- **Privacy guarantees for shared figures.** The registry publishes an
  agent's record only past a minimum number of reports and accounts.
  No mathematical privacy guarantee is implemented, and none is claimed.

## The promise this proposes

Not yet in the IZ4: adding a promise is the owner's act
(`iz4 add`, then `iz4 establish`).

```
PROMISE learning-stays-inside-its-boundary.cli.321.do

  WHEN      a run is told what is known, something is learnt from a run,
            a report is sent, or a harness is chosen
  ALWAYS    What work teaches stays in the place it was learnt in, and is
            told only to work there. Nothing about a run leaves the
            machine unless a person turned that on, and then only named
            fields that carry none of the work. Work is never sent to a
            model provider the policy does not allow. Nothing an agent is
            told grants authority.
  PROTECTS  people's privacy, an organisation's confidential work and
            what it owns, and the trust that lets them use agents at all

  CHANGES REQUIRE signed human approval for the exact change
  CHECKED WITH    linked tests; failures block commit
```
