<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0007: Tracks and Action Trails, kept in the place the work is done

Status: slices 1 to 7 built, 2026-12-13: tracks, trails, the Careometer,
the Action Compiler, orchestration on a step, scheduled steps, leases,
recovery and Sweep. Measurement and 123.do are open, at the end.

## Context

The owner's brief, "Agent Tracks, Horizon of Care, Action Compilation and
Continuous Improvement", asks 321 to keep agent work as tracks of steps.
Each action would leave an Action Trail that later work recalls by address
or by relation, and a late-bound handoff would be compiled from it. Three
parts of the brief met rules already in force here. The owner ruled on
each before anything was built:

| The brief said | Already in force | Ruled |
|---|---|---|
| agents and Sweep write candidate lessons; shared lessons in agents.321.do, harness lessons in 321 | only a person's words become a lesson; no registry keeps one; none kept under `~/.321` (`compounding-value.md`) | **the current rule stands.** A trail may carry `suggestedLessons`, shown as the agent's suggestion; a person makes a lesson |
| dotted addresses read right to left, `42.7.paydance.tracks.321.do` | one address form, `place/kind/name` (0003, agreed, unbuilt) | **extend place/kind/name**: `local/track/paydance/7/42#summary` |
| tracks, steps and actions kept in `~/.321` | `work-references-stay-opaque.cli.321.do`; lessons and what is made from them stay in their place (`confidential-learning.cli.321.do`) | **321's own records, scoped.** Kept in the repository; a work system's refs ride verbatim; recall never crosses places |

## What was decided

- **A track is this runtime's own record**, in the repository the work is
  done in, under `.321/tracks`. It is a `work` track or an agent's
  `personal` track; the two share one store and one shape. Outside a
  repository there are no tracks, just as there are no lessons.
- **Addresses.** `local/track/NAME`, `/STEP`, `/TRAIL`, `#PART`. A name is
  for life: it is never renamed or given again, and a track's `title` is
  what changes. A trail is also found by its ULID. Relative forms
  (`NAME/7/42`, `7/42`, `42`) resolve against the track and step in use
  (`321 tracks use`). A name starts with a letter, so a number is never a
  name, and a form that names nothing is refused with the reason. Nothing
  is looked up on a network.
- **Identity, order, integrity.** Each track, step and trail has a ULID for
  identity, a number on its parent for people, and a link to an earlier
  trail kept by id. A handoff is kept by its sha256 under `.321/objects`,
  and the same bytes are kept once.
- **Files are the one source of truth.** Every record is JSON written once;
  nothing is rewritten. There is no index and no SQLite: each read is a
  scan, measured below. A trail is published by hard-linking a complete
  temporary file to its number. The link fails if the number is taken, so
  concurrent writers never share a number and no reader sees half a trail.
  A crash leaves a `.tmp-` file that no reader takes for a trail, and
  `321 trails check` names it.
- **Trails.** `trail.v1`: `headline`, `summary`, `findings` (each with a
  basis: `evidence`, `claim` or `hypothesis`), `decisions`, `unresolved`,
  `affects`, `next`, `suggestedLessons`, `links` (typed: `follows`,
  `depends_on`, `informed_by`, `confirms`, `contradicts`, `supersedes`,
  `derived_from`, `affects`), `by` (agent, person, runtime or unstated, as
  written), `run` (run id, receipt id and digest), `intention` (what was
  asked), `correlation` (verbatim) and `handoff` (a digest). A link is
  written on the newer trail and points back, so a contradiction never
  changes what it contradicts.
- **What a trail says is its writer's word.** Terminal escapes and control
  characters are stripped. It is shown as data and grants nothing.
- **A run leaves a trail** with `321 trails record RUN --step ADDRESS`. Its
  headline and summary are the receipt's summary, so they are the
  runtime's word. The receipt stays in `~/.321/runs` and is referred to by
  digest, never copied into the repository.

## Evidence

- `t/81-tracks.rakutest`: addresses, immutability, typed links and
  recall, six concurrent writers producing sixty trails with no shared
  numbers, a crash leftover, handoff integrity, opaque refs, and two
  repositories that never see each other's trails.
- `t/82-tracks-cli.rakutest`: the commands, the pinned `--brief` records,
  and a trail recorded from a run's receipt.
- `bench/tracks.raku`, 2000 trails over 40 steps, Raku++ 5.12.0, this
  laptop, 2026-12-13: publish 2.2 ms a trail; resolve by address 0.1 ms;
  by id 4.6 ms; find by words 44 ms; related 28 ms; check 61 ms. At this
  size a scan is fast enough. An index waits until a real place shows
  otherwise.

## The Careometer and the Action Compiler (slices 3 and 4)

- **No second prompt.** The runtime already composes what a run is told
  (`render-prompt`): the agent, its skills, its own IZ4 and the project's,
  the work, the done conditions, the authority, and what is already known.
  The compiler adds a step's horizon as more of what is already known
  (`context.lines`) and one closing instruction. It changes no schema. The
  mandatory parts stay where they were, told whole, and are never in the
  compiler's hands to shorten.
- **The horizon** (`Do321::Careometer`). CORE is the step, its track and
  the IZ4, which is named and never ranked. DONE is taken in this order:
  trails named with `--recall`; trails on the steps this one waits on
  (`after`); earlier trails on this step; one hop of typed links from
  those; then trails that use the step's words. The first two are
  mandatory and are kept at least as a headline whatever the budget. The
  rest are kept at summary level, then as headlines, while they fit. A
  superseded trail is left out unless it was named, and a contradicted one
  is marked. NOW is other actions compiled here and not yet ended. NEXT is
  the steps that wait on this one and what DONE left open, told "for
  awareness, not yours to do". Every omission has a reason and an address.
  Tokens are an estimate, characters over four, and are labelled as one.
- **Late bound.** The horizon is compiled when the package is built, just
  before the run, with `321 --step TRACK/STEP` or `321 start --step`.
  `321 tracks horizon STEP` shows the same choice without running.
- **Kept.** The handoff's text and its `handoff-manifest.v1` go to
  `.321/objects` by digest. The manifest records what was taken, at what
  level and why, what was left out, the IZ4's digest, the size, the time
  and the package id. The package carries the lines, so the receipt's
  package digest binds them.
- **The trail leaves itself.** Where a run on a step ends, whether in the
  foreground or hosted, its trail is published on that step with the
  handoff and the manifest. If the agent ended its summary with a
  ```` ```trail ```` block, as the handoff asks, the trail is the agent's
  word: headline, findings with their basis, decisions, open questions,
  next steps and suggested lessons. Otherwise it is the runtime's,
  written from the receipt. A block that does not parse is dropped and
  the runtime's word stands.

Evidence: `t/83-handoff.rakutest`, through the real CLI and the fake
Claude Code harness. On a run in the demo repository, compiling a
two-trail horizon took 3 ms.

## Orchestration on a step (slice 5)

An agent that delegates (n1on, by its package's `delegates`, never by its
name) given `--step` works through 0006's orchestration, unchanged in what
it checks and grants:

- The plan is asked for knowing the step's horizon. It leaves its trail
  on the step like any run. A planner touches no files, so it has no
  workspace. The step's place is the repository it was asked in, and a
  pointer in the home (`~/.321/steps/PACKAGE`, a path and nothing else)
  lets the run's end find it. The pointer is removed when the run ends.
- Once the plan is accepted, each unit becomes a step of its own on the
  same track. It waits on the step and on the units it follows, so its
  horizon carries what they left. Its request then points there instead
  of repeating their summaries.
- Each unit runs as an ordinary run on its step and leaves its trail.
- The orchestration's end is a trail on the step in the runtime's words.
  It names the orchestration receipt by digest and links (`derived_from`)
  each unit's trail. What the units found stays on their own trails.
- A step that is not there refuses the orchestration before anything
  runs.

Evidence: `t/84-orchestrate-steps.rakutest`.

## Scheduled steps (slice 6)

Future work is NEXT work with a time on it, through the same pipeline as
any run (`Do321::Schedule`):

- **What a step can carry.** Who runs it (`run`: agent, request,
  optional grants, `--isolate`) and when (`schedule`: once `--at` a time
  given with its zone, or `--every day --time HH:MM --tz ZONE`). Both are
  written with the step, once. A step with someone to run it and no time
  is due at the next wake.
- **Where it stands**, decided without a model, in this order: held,
  waiting (its time has not come), claimed (this occurrence already
  was), blocked (a step it waits on has no completed trail), running (an
  action on it is in flight), due.
- **Duplicates.** A waker claims an occurrence by hard-linking a claim
  file, which fails if one is there, so many wakers start it once. The
  claim comes before the start: a waker that dies between them leaves a
  claim with no run, and `tracks due` says so. That is at most once,
  never twice. Nothing claims exactly once.
- **Missed windows.** Only the latest occurrence runs, and it records
  how many went by. Nothing falls due before the step was made.
- **Time zones** come from the system's zone files, through GNU `date`.
  A zone those files do not have is refused, because `date` would read
  it as UTC without a word.
- **Authority is decided at the wake.** A run is started as
  `321 start --step` starts one, under the trust and policy of that
  moment. An agent no longer trusted fails to start, and the step says
  why. Nothing granted when the step was made carries over.
- **A real wake.** A time in a file wakes no process. `321 tracks wake`
  starts what is due here and in every place that has something
  scheduled; those places are kept in the home as paths. Something must
  call it. `321 tracks wake install` shows the crontab line (every five
  minutes) and adds it only with `--yes`. `tracks due`, `tracks step`
  and `tracks wake status` say plainly whether this machine wakes at
  all. There is no daemon.
- **Holding.** `tracks hold STEP` starts nothing on a step until
  `tracks release`. It does not stop a run already going; `321 stop`
  does that.

Evidence: `t/85-schedule.rakutest`: zones, missed days, six wakers with
one claim, a wake through the real CLI and host that leaves the step's
trail, a revoked agent, and a fake crontab whose other lines stay.

Not built: resource leases beyond the workspace queue, and more than
`every day`.

## Reliability before unattended work

- **Restart keeps the step.** A run records its `step` and `recall` in
  run.json. `321 restart` starts on the same step, compiled afresh.
- **Leases.** `321 start --lease NAME` (port:3000, db:dev,
  deploy:web/live), and `--lease` on a scheduled step. A run waits while
  a live run holds the same name, through the host's existing queue:
  the same evidence, the same order (oldest first), and the same
  stop/resume while it waits. There is no lock file to go stale. A
  holder that dies is no longer live, so its lease is free; t/86 kills
  one outright and the waiting run goes.
- **Recovery.** An action compiled for a step whose run died, or never
  started, is found at every `tracks wake` (`reconcile-pending`):
  - one whose run left a receipt gets its trail from the receipt;
  - one whose host is gone gets a runtime trail, status `interrupted`,
    saying that nothing it did is known from a receipt;
  - one that never started gets `abandoned` after ten minutes;
  - a foreground run keeps no host to ask, so it is settled only by its
    receipt, or by a day without one.

  A step is never left looking busy for ever, and no action goes
  untraced.

Evidence: `t/86-reliability.rakutest`.

## Sweep (slice 7)

`321 trails sweep [TRACK]` consolidates a track into a digest beside its
trails (`.321/tracks/NAME/digests/N.json`, `local/track/NAME/digest/N`,
with parts `#decisions #findings #open #contradictions #superseded
#suggested #steps #covers`). It runs without a model.

- **Every item names the trails it came from.** A decision or finding
  said twice, in any case or punctuation, is one item naming both.
- **Findings keep their basis:** evidence, then claim, then hypothesis.
- **Superseded trails are kept apart**, with what superseded them.
  Contradictions name both sides. Every open question of a trail not
  superseded is kept: a question is not dropped because a later trail
  did not repeat it.
- **Suggested lessons stay suggestions.** Sweep writes no lesson.
- **Nothing is rewritten.** A digest covers trails by id. When the
  latest digest covers them all, nothing is made, so a sweep is
  idempotent. A new digest names the one it replaces, which stays.
  `trails check` checks digests too.
- **The Careometer** takes a track's latest digest in place of the
  trails it covers that would come in only as linked or by words. What
  is named, waited on or on this step is still taken itself, and trails
  newer than the digest are taken one by one. At the summary level each
  list is cut to a few, newest first, with "N more at ADDRESS#part".
- **On a schedule:** `321 tracks step n1on sweep --sweep all --every
  day --time 02:00` on n1on's personal track. The wake runs it as the
  runtime's own work and leaves a trail on the step.
- **Judgement is N1ON's**, as a later step on its track: which items are
  the same thing worded differently, which contradict without a link.
  It is its word on its own trail. The skill is asked of agents.321.do.

Evidence: `t/87-sweep.rakutest`.
- 1,000 trails sweep in about 0.4 s.
- A step's horizon then takes one digest covering all 1,000, in 264
  estimated tokens. Without it, the horizon took 12 of them one by one,
  in 307.
- A decision from the 7th trail of 1,000 is in the digest with its
  source address.
- Fifty observations said a thousand times are fifty items.

This shows retrieval cost, not better work: measurement (below) is
where that is tested.

## Mission Control: the tracks view

A fourth view in Mission Control (`/view mind`, `t`) shows the tracks
in sight, their steps and where each stands, and the Horizon of Care of
the step under the lens with the IZ4 diamond at its centre. `Enter`
explains the horizon and `o` opens the step's last trail. See
`docs/mission-control.md`; tested in `t/88-terrain.rakutest`, drawn
without a terminal.

## A review is told the digests it reviews

n1on's review on a real step was told only the sweep trail's headline,
and rightly answered blocked: it has no tool to open a digest. Fixed:

- A trail may name digests (`digests`, checked to be there). A sweep
  run from a step names the digests it made.
- The Careometer takes a digest named by a trail it takes, and
  `--recall` takes a digest as it takes a trail.
- A digest the action must have (named, or named by a trail on a step
  it waits on) is told whole (`full`: every item with its trails) when
  it fits the budget, shorter when it does not, and is never left out.
- A track's own digest is left out when every trail it covers is
  already taken itself.

## Reliability, checked again

- **Trail before receipt.** A hosted run wrote its receipt and then its
  trail. An orchestration that saw a unit's receipt could read the
  step before its trail was there: t/84 failed under load, not alone.
  The trail is now written first, and t/84 checks the order for every
  unit (it fails on the old order).
- **A failed start takes its action back.** The action compiled for a
  step was staged before the run started; when the start failed (a
  policy, a grant, the host) it stayed "in flight" and the next
  horizon named it as work in hand.
- **Mandatory understanding has a ceiling.** Everything from a step it
  waits on, and everything named, is kept whatever the budget, at its
  shortest. Past the budget the horizon says so; past eight times the
  budget nothing is compiled and the action is refused with the
  remedy. Making only a waited step's latest trail mandatory was tried
  and rejected: it drops the findings of its earlier trails.

## Measured, and changed by measuring

`bench/terrain.raku` gives the same made-up histories to three arms
(conventional context, horizon, horizon after a sweep) and scores what
reaches the context. See `docs/terrain-measurement.md`. It found:

- Sweep is what makes a long history usable: without it a step's
  horizon loses decisions many steps back. With it, all planted facts
  are told in a tenth of the tokens conventional context needs.
- On a short history the horizon costs more than telling everything.
- Every trail of a waited-on step was mandatory, routine ones included,
  and line reasons went uncounted: horizons ran to three times the
  budget. A waited-on step's trails that decided, found or asked
  something, or did not complete, and its latest, stay mandatory; the
  rest are ranked after the digest as headlines. The budget counts the
  whole line.

The end-to-end test (`t/92-end-to-end.rakutest`) found two more:

- A step was told only the steps it waits on directly, so a question
  the first step left open never reached the third, which had to answer
  it. A horizon now follows what it waits on all the way back: what was
  decided, found or left open there is taken, optional, nearest first,
  and the digest stands in for what it covers.
- A trail that did not complete was told by its headline alone, so a
  retry did not know it was one. Its text now begins with how it ended,
  `(interrupted)` and the like.
- And a foreground run made the runs directory with the person's umask:
  under 002 it was group-writable, and a later `321 start` refused it.
  It is made private now, as a hosted start makes it.

## Work issued elsewhere joins by a link (slice 8)

Ruled 2026-12-13: a work system supplies the work and its authority, 321
the working understanding, and IZ4 governs both. The old line, "a
package a work system issued is run as issued and teaches nothing here",
became: issued packages join the local Terrain only through an
authorised relationship; retrieved understanding may inform execution
but never expand authority.

- **The link.** `<place>/.321/work-links.json`: a work reference
  (`KIND:ID`, opaque, compared whole, of no work system more than
  another) tied to a track, active or suspended, with who made it.
  `321 tracks link | links | unlink | suspend | resume`. An integration
  acting for the person (123's worker on their machine) makes one the
  same way.
- **The join.** At `321 start --package`, a package whose references
  match one active link gets a new step on that track (after its
  latest), the step's horizon compiled then, and staged as in flight.
  References linked to two tracks join neither, and the run says why.
- **Beside, never in.** The horizon goes to the runtime as a file of
  its own (`told.json`, `321 run --told`), and the prompt tells it after
  everything the package says, as not part of the task and changing
  none of its objective, authority or done conditions. The package file
  is the package as issued; its digest is unchanged.
- **The receipt.** `told`: the step and the handoff's digest. The trail
  on that step names the package. What was told, and what the trail
  says, stay in the place.

Tested in `t/91-work-links.rakutest` with issued packages, through
the host and the fake harness: unlinked, linked, a second package of
the same work told what the first decided, suspended, unlinked again,
ambiguous, and references compared whole.

## Terrain: the word (2026-12-13)

Accumulated understanding was first called Mindspace. It is Terrain
now (Nigel's decision: the old word risked a trademark conflict, and did
not fit the physical words around it: tracks, steps, trails, horizon).
The one definition is in `docs/terrain.md`.

It changed a word, not the design: nothing stored was named after it,
so no track, step, trail, digest, link, package or receipt changes.
The Mission Control view is `/view terrain`; `/view mind` and
`DO_321_VIEW=mind`, its first name, still open it. The offline bench is
`bench/terrain.raku`, its results `321.terrain-bench.v1` (they were never
kept, so no earlier figures change name), and its report
`docs/terrain-measurement.md`.

## What is open

1. **N1ON's own judgement** stays in its package (agents.321.do): when to
   divide work, and which units. 321 knows no planner by name.
2. **N1ON's sweep review** runs as `--schema sweep` on a step of its
   own track (`321 tracks step n1on review --agent n1on --schema sweep
   --after 1`). The runtime side is built: `--schema NAME` takes an output
   schema the package lists under `outputSchemas.byProcedure`, never
   another file. The work package carries it as `outputSchema`, and a run
   so asked is one run, never a plan. Its trail comes from the
   ```` ```trail ```` block in its summary, as for any run on a step: the
   receipt keeps no other structured fields, so its schema is unchanged.
   n1on 0.2.0 with `skills/sweep` and `schemas/sweep.json` waits in
   agents.321.do for its owner's commit.
3. **Measurement** (slice 9): with and without a horizon on the same
   tasks in `bench/`. Nothing yet shows that a horizon makes runs succeed
   more often or cost less, and nothing here claims it.
4. Who may read `.321/tracks` is whoever may read the repository. Whether
   it is committed is the owner's choice, as for lessons.
