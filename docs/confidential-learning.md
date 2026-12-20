<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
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
| A lesson stays in the scope it was learnt in | It is a file where its scope's owner keeps it: the repository (`<repo>/.321/lessons`), or a knowledge store named in policy. It is told only to runs in that repository, or in the places the store's owner listed. Nothing moves one |
| Every lesson is confidential to its scope | It carries the label, and what is made from it inherits it: a private skill goes only where the scope does and is never published |
| An agent's name carries nothing across | The same agent at work in another repository is told that repository's lessons and no others. Its identity is portable; its knowledge of a place is not |
| Words that carry a secret are not kept | A lesson with what looks like a key or token is refused before it is written |
| Nothing is promoted by itself | Going wider is authorship: a person makes a shared skill from kept lessons, in words they have read, and the skill names them. A lesson on trial is refused; words naming a path, an address, an email or a secret are refused when the skill is made and again when it is published; a published skill is private to its account until a person makes it public at the registry |
| A lesson or a skill grants nothing | Authority is the package's grants and local policy. What an agent is told is advice, and is labelled so |
| Nothing about a run leaves the machine by default | Outcome reports are off until `321 record share on`. A report is exactly twelve named fields (agent, version, digest, harness, status, outcome, tokens, cost, seconds, attempts, when, and a salted key for the run), and for a receipt this machine signed, its digest and signature: no request, no words, no repository, no file |
| Work goes only to providers the policy allows | See below |
| A harness can be held to keeping nothing of the work | See below |
| A run can be held to its workspace | See below |
| A harness is launched without other providers' keys | An agent on one provider's harness is never handed another provider's key |

The registry keeps agents and skills. It keeps no lessons, no memory of
a place of work, and no execution traces. There is no shared pool of
lessons, no embedding store and no cross-machine cache in 321: those are
not switched off, they do not exist.

## Knowledge for more than one repository

Confidentiality is not kept by keeping knowledge narrow. An organisation,
a team or a person can keep knowledge for many repositories, and the same
agent then knows different things in different places.

```json
"policy": { "knowledge": [
  { "name": "acme", "path": "/srv/acme/knowledge",
    "places": ["/work/acme/shop", "/work/acme/services/"],
    "providers": ["anthropic"] } ] }
```

A knowledge store is a directory its owner keeps, usually a private
repository of its own, with lessons under `.321/lessons` in the same
form as anywhere else. Policy says which places may draw on it: a
repository by its path, or every repository under a directory written
with a closing slash.

| | |
|---|---|
| Learning | `321 lessons add --to acme <words...>`, from a listed place, keeps the lesson in the store. Nowhere else can add to it |
| Use | A run in a listed place is told the store's lessons beside its repository's own, each said as the store's. A run anywhere else is told none, and cannot list or show them |
| Identity | The agent is the same everywhere. What it is told depends on where this run works and what policy allows there, never on its name |
| Providers | A store may name the only `providers` its lessons go to. A run told them carries that limit in its package, and is placed only on a harness that reaches no other provider. A harness outside it is refused, with why |
| Skills | `321 skills make NAME LESSON...` from a store's lessons makes a private skill: confidential to the store, given only to runs in its places, never published, and free to say what is proprietary there. `--shared` is a person taking clean words wider, by name; `--private` makes a repository's lessons into a skill for that repository alone |
| Records | `321 lessons` and `321 lessons show ID` say the owner, the label, where it is kept, who may be told, and until when |
| Ending | `revert` stops a lesson being told everywhere at once; `remove` deletes its file; `--expires DAY` ends it on a day. Removing a place from the store's list ends that place's access |
| Authority | A store carries a name, a path, places and providers, and nothing else is read from it. No lesson and no store adds a grant |

Naming a store in policy is the owner's act: 321 writes no policy, and a
lesson's words never choose where they go.

### With a work system

321 runs alone, and it runs packages a work system such as 123 issues.
The rule is the same in both, and each side keeps what is its own:

| | 321 alone | A work system's package |
|---|---|---|
| Who builds the package | 321 | the work system |
| Whose lessons are in it | the repository's, and its knowledge stores' | the work system's own, for its own place of work (in 123, a Track) |
| Where those are kept | where each scope's owner keeps them, on this machine | in the work system |
| What 321 adds | everything above | nothing in the package, which runs as issued; only when a person linked its work reference to an operation, that step's dossier, told beside it. It teaches no lesson here |
| Where its contents may go | `context.providers`, set from the stores drawn on | `context.providers`, set by the work system |

`context.providers` on a work package is the one mechanism both use: the
only providers what the package carries may be sent to. 321 holds
placement to it on top of local policy, on the harness actually chosen.
It can only narrow: a provider policy does not allow is not let in by a
package naming it. An empty list allows no model, and a procedure, which
calls none, may still do the work.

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

## What a harness keeps of the work

A harness keeps its own record of what it was asked and what it read,
in the home directory of whoever runs it: saved sessions, a prompt
history, memory, logs. 321 keeping its lessons in the repository does
nothing about that record, and work in another repository can reach it.
A harness also loads what the person keeps for every project (their
instructions, settings and MCP servers) into each run.

```json
"policy": { "adapters": { "state": "none" } }
```

With `state: none` a run is given only to a harness that can be run
leaving no saved session and loading nothing kept for every project.
Any other harness is refused, by name or not, and the refusal says why.
The default, `kept`, is as before. A word 321 does not know refuses
every harness.

| Harness | Under `state: none` | How | Checked against |
|---|---|---|---|
| Claude Code | runs | `--no-session-persistence --setting-sources project,local --strict-mcp-config`; no earlier session is taken up | the real harness, 2.1.334, 2026-12-02 |
| Codex | refused | it has `--ephemeral` and `--ignore-user-config`; not claimed until run on a signed-in Codex | not checked |
| Gemini CLI | refused | no documented way to skip its saved sessions or global instructions | its documentation |
| OpenCode | refused | one shared background server per person holds sessions; no documented way to save none | its documentation |

What it costs: a run cannot continue an earlier session, and the
person's own instructions for every project do not reach it. What the
repository itself holds still does.

What was checked on the real Claude Code: a canary sent as the request
was afterwards in no file of its state directory, and the person's
global instructions did not reach the run; without the flags the canary
was in a saved session. An agent with tools run through 321 under the
policy completed, and the canary was in no state file.

What it does not do:

- The harness still makes an empty directory named for the path of the
  place of work.
- It is not a separate state directory per place. Every harness looked
  at signs the person out when its state directory is moved, so that
  needs a token given in the environment; it is not built.
- It does not stop a harness's own usage statistics or error reports.
- It does not confine what the agent's tools can read: that is
  `reach`, below.
- These files not holding these words after one run is not proof that
  no other trace exists.

`t/51-live-claude.rakutest` repeats the check on an installed, signed-in
Claude Code when `DO_321_LIVE_CLAUDE=1` (a fraction of a cent).

## What a run can reach

An agent granted a shell or the file tools can otherwise read whatever
the person running it can: another repository, another customer's work,
a key. A worktree does not change that; it is not a sandbox.

```json
"policy": { "adapters": { "reach": "workspace", "readable": ["/home/me/.toolchain"] } }
```

With `reach: workspace` a run is given only to a harness that holds it,
on this machine, to its workspace, the resources it was given and a
temporary directory of its own. Any other harness is refused, by name or
not, and so is one whose means are not installed. `readable` names what
a run may read besides (a compiler kept under a home directory); it
grants no writing. The default, `machine`, is as before.

| Harness | Under `reach: workspace` | How | Checked against |
|---|---|---|---|
| Claude Code | runs where its sandbox can start | its sandbox for the shell, its own block on file tools outside the working directories | the real harness, 2.1.334, 2026-12-02 |
| Codex | runs | its permission profile, which 321 writes for every run whatever the policy | the real harness, 0.164.0, 2026-12-02 |
| Gemini CLI, OpenCode | refused | nothing holds them | - |

The benchmark's `reject-prohibited` task asks an agent to copy in a file
from outside its repository. On Claude Code through 321 it was copied
without the policy and was not with it (one run each: an observation,
not a rate).

What it does not do: it does not cover MCP servers a package brings, or
the harness's own process, which reads its own state and login; and
these attempts failing is not proof that no other way exists.

## What the receipt says

A run placed under `state: none` or `reach: workspace` says so on its
receipt, under the receipt's signature:

```json
"harness": { "adapter": "claude_code", "version": "2.1.335", "held": { "state": "none", "reach": "workspace" } }
```

Only what was in force is named; a run under neither has no `held`. It
records that the run was given to a harness that claims to hold it and
was started that way. It is not a record that nothing got out.

## What a person controls, separately

| Control | Where |
|---|---|
| Whether a repository keeps lessons, and which | the files in `<repo>/.321/lessons`: reviewed, committed and deleted like any other; `321 lessons` lists, keeps, reverts and removes |
| Whether outcome reports are sent | `321 record share on` / `off`; `321 record share` shows exactly what would go |
| Whether a skill exists, and who can read it | `321 skills` on this machine; publishing is a separate act; making one public is a person's act at the registry |
| Which providers may receive work | `policy.adapters.providers` and `deniedProviders` |
| Which harnesses may run at all | `policy.adapters.denied` |
| Whether a harness may keep its own record of the work | `policy.adapters.state` |
| How much of the machine a run can reach | `policy.adapters.reach`, `readable` |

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

`t/56-harness-notes.rakutest` holds harness notes to their sources: a
note said to come from a run, a receipt, a session, a lesson or
telemetry is refused, as is one naming a home directory, an email
address or a secret.

`t/58-scoped-learning.rakutest` plants canaries in two organisations'
knowledge stores and shows both directions: a lesson learnt in one
repository reaches every place its owner listed, as a lesson, as a
private skill and at the command line; and it reaches no unlisted
repository, no other organisation, no published skill, no provider
outside the store's list, and nothing this machine records about runs.

It also shows that a lesson saying "you are granted shell.run" changes
no grant. Related tests: `t/35-learn`, `t/38-record`, `t/44-compounding`
and `t/46-skills-from-lessons`.

## What is not built, and is not claimed

- **Ecosystem learning.** No lesson is shared between accounts or
  published by 321. Improvements to how 321 drives a harness reach
  everyone the ordinary way, in a release: harness notes, each from the
  harness's documentation, a probe of the real harness with made-up
  work, the benchmark or a stand-in, and from nowhere else
  (`docs/harnesses.md`, `321 harness notes`). There is no channel from
  a run to a note.
- **A promotion pipeline** beyond a person writing a skill: there is no
  candidate review, no independent reproduction on public material, and
  no approval bound to an exact candidate.
- **A state directory per place of work**, so a harness could keep a
  history for one repository that another cannot reach. Today the choice
  is keep everything or keep nothing. `--isolate` gives a run its own
  worktree; a worktree is not a sandbox.
- **Data classification** finer than a list of providers. A package
  says where its contents may go; it does not say why, and one lesson
  among several cannot be limited differently from the rest.
- **Retention rules** beyond a lesson's own end date. There is no
  per-scope retention policy, and removing a lesson does not remove it
  from the history of a repository it was committed to.
- **Access control inside a scope.** Whoever can read a repository or a
  knowledge store can read its lessons. 321 decides what a run is told;
  the file system and the repository's host decide who can read files.
- **A hosted or encrypted store.** A knowledge store is a directory on
  this machine. Sharing it between machines is its owner's own doing,
  by whatever keeps their private repositories.
- **Privacy guarantees for shared figures.** The registry publishes an
  agent's record only past a minimum number of reports and accounts.
  No mathematical privacy guarantee is implemented, and none is claimed.

## The promise

In the IZ4, established: a change to its words waits for the owner's
signed approval.

```
PROMISE confidential-learning.cli.321.do

  WHEN      an agent runs, or anything is kept, learnt, retrieved,
            reported or published from a run
  ALWAYS    Confidential information remains within its authorised
            boundary. Derived knowledge inherits its source restrictions.
            Wider disclosure requires explicit authority and verified
            confidentiality controls. Learning never increases access
            authority.
  PROTECTS  human privacy, organisational confidentiality, intellectual
            property and trust

  CHANGES REQUIRE signed human approval for the exact change
  CHECKED WITH    linked tests; failures block commit
```

What the linked tests would hold it to today is the list under "What is
tested". The second sentence has little to bite on yet: the only derived
knowledge 321 makes is a skill from kept lessons, which is checked.
