# 0007: Tracks and Action Trails, kept in the place the work is done

Status: slices 1 and 2 built, 2026-12-13. The rest of the brief they come
from (Careometer, Action Compiler, N1ON planning, scheduling, Sweep) is
not built. What is open is listed at the end.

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

## What is open

1. **Careometer** (slice 3): CORE, DONE, NOW and NEXT for one action.
   Mandatory promises come first, then explicit addresses, links, step
   dependencies (`after`) and words, each measured in tokens.
2. **Action Compiler** (slice 4): a late-bound `action-handoff.v1`, its
   resolved text kept by digest on the trail, and a manifest of what went
   in. Runs started on a step then leave their trail themselves, and the
   handoff asks the agent for the headline, summary and digest.
3. **N1ON** (slice 5) on top of `0006-orchestration.md`, which already
   checks and runs a delegating agent's plan.
4. **Scheduling, worktrees and leases** (slice 6). `321 start --isolate`
   and the workspace queue exist. A wake mechanism does not.
5. **Sweep** (slice 7): as ordinary work on n1on's personal track, using
   `trails check` and adding links. It never writes a lesson.
6. Who may read `.321/tracks` is whoever may read the repository. Whether
   it is committed is the owner's choice, as for lessons.
