<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0009: 321 speaks the agents' vernacular

2026-12-14. Decided by the owner.

## What was wrong

Careometer, Horizon of Care and Action Handoff each had to be explained
before anyone could use them, and Track meant one thing here and another in
123.do.

## What was decided

321 uses the words people already have for agents sent to do work:
orders, operation, step, mission, objectives, rules of engagement, need to
know, dossier, clearance, gadgets, new orders, standing orders, report,
handler. Terrain and Sweep stay. The one definition is `docs/terrain.md`.

The data model changed with the words, not only the screens:

| Was | Is |
|---|---|
| `.321/tracks/NAME/track.json`, `track.v1` | `.321/operations/NAME/operation.json`, `operation.v1` |
| `steps/N/trails/000042.json`, `trail.v1` | `steps/N/reports/000042.json`, `report.v1` |
| `local/track/NAME/N/M` | `local/operation/NAME/N/M` |
| `321 tracks`, `321 trails`, `321 tracks horizon` | `321 operations`, `321 reports`, `321 operations dossier` |
| `Do321::Tracks`, `TrackCmds`, `Careometer`, `Handoff` | `Do321::Operations`, `OperationCmds`, `NeedToKnow`, `Dossier` |
| a trail's `#handoff` part, `handoff-manifest.v1` | `#dossier`, `dossier-manifest.v1` |
| `<rundir>/told.json`, `told.v1` | `<rundir>/dossier.json`, `dossier.v1` |
| receipt `told {step, handoffDigest}` | receipt `dossier {step, digest}` |

## What stays

Anything that is a work system's keeps its own words: 123.do's Track and
Step, a reference such as `track:123/abc`, and `--link-kind track`. Step
keeps its name on both sides. Mission Control's tracklines (a row an agent)
are a drawing, not an operation, and keep their name.

Decision records 0003, 0007 and 0008, released changelog entries and kept
bench evidence are left as they were written.

## What it costs

A store an earlier 321 kept under `.321/tracks` is carried over the first
time anything looks at it (`lib/Do321/Operations/Earlier.rakumod`, the only
code that reads the earlier form): the directory and file names, the keys,
the schema names and the addresses take today's words, and the links in
`work-links.json` with them, so work an issuer sends next joins the same
operation. What a report says, a work system's own reference and anything
kept by digest are left as they were. Ids do not change. Where both
`.321/tracks` and `.321/operations` are in a place, neither is touched and
`321 reports check` says so. One such store was in use: a repository that
had taken signed work that morning.

api.123.do accepts `receipt.dossier` (and still the earlier `told` from an
older 321).

"Report" was already used for what a machine sends to an agent's record
(`321 record`). The two are told apart by their commands; one of them may
want another word.
