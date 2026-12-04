# Skills as whole folders

A skill is a folder in the open Agent Skills format
(agentskills.io/specification): `SKILL.md`, and beside it whatever the
skill needs, `scripts/`, `references/`, `assets/`, `evals/`. 321 and the
registry keep, send and check the whole folder, byte for byte, and a run
is handed it a part at a time.

Nothing here is a 321-only format. `SKILL.md` is the standard file with
the standard fields; everything 321 and the registry know about a
release is kept beside the folder, in a manifest, and a folder written
out again is the folder that was published.

## The contract: `skill-bundle.v1`

One release of a skill is described by a manifest
(`schemas/skill-bundle.v1.json`):

    {
      "schema": "skill-bundle.v1",
      "id": "acme/check-the-page",
      "version": "3",
      "bundleDigest": "sha256:...",
      "skillMdDigest": "sha256:...",
      "legacyDigest": "sha256:...",
      "files": [
        { "path": "SKILL.md", "role": "instructions", "digest": "sha256:...",
          "size": 122, "mediaType": "text/markdown", "executable": false },
        { "path": "references/steps.md", "role": "reference", ... },
        { "path": "scripts/count.sh", "role": "script", ..., "executable": true }
      ],
      "provenance": { "publisher": "acme", "sourceUrl": "...", "sourceCommit": "...",
                      "sourcePath": "...", "license": "MIT", "modifiedFromSource": false },
      "needs": { "requires": ["browser.read", "repo.read"], "prefers": ["net.fetch"] },
      "invocation": { "default": "model", "explicitOnly": false }
    }

- A release never changes. What does change about one (whether its
  publisher withdrew it) is a separate record, `skill-release-state.v1`.
- `needs` are capabilities, the words grants are made of
  (`skill-driven-harnesses.md`). They are never the name of a harness and
  they grant nothing.
- `invocation` is `explicit` (only when a person or a package names it),
  `model` (the agent may take it up when the work matches) or `both`.
- `legacyDigest` is the digest a skill had before folders were kept: the
  sha256 of its instructions alone. It keeps its meaning and its name.
- `role` and `mediaType` are read off the path. They are not in the
  digest, since the path is.

### The digest

`bundleDigest` is sha256 over this text, UTF-8, each line ending in one
newline, in this order:

    skill-bundle.v1
    id <publisher/name>
    version <version>
    file <sha256:hex> <size> <x|-> <path>      one a file, sorted by the bytes of path
    requires <names, sorted, joined by commas>
    prefers <names, sorted, joined by commas>
    invocation <explicit|model|both>
    provenance <key>=<value>                   one a key that has a value, sorted by key

In a provenance value a backslash is written `\\` and a newline `\n`;
true and false are those words.

The registry computes the manifest and digest from the files it is
sent, and believes no digest a client sends. 321 computes them again
from the files it receives. Both test the same release
(`t/fixtures/skill-bundle/vector.json`), whose digest is
`sha256:f5ebe903a0295441a1c681e329cb940b7437fffbe3cb615019cdd4be2180f7fa`.

A digest shows a copy is the release, file for file. It is not a
signature and says nothing about whether to trust what the release
holds. No release is signed today.

### What a bundle may not hold

Refused, never skipped: a link, a device, an absolute path, a path that
climbs (`..`), a backslash or control character, a name outside letters,
digits, dot, underscore and hyphen, two paths that differ only by case,
more than 256 files, a file over 1 MiB, a bundle over 8 MiB, a folder
more than 8 deep, and a folder with no `SKILL.md`.

## What is built

| step | what happens | where |
|---|---|---|
| make | `321 skills make NAME --from FOLDER` keeps a folder a person wrote as `mine/NAME`; `--from FILE` and a skill made of lessons are one-file folders | `Do321::Promote` |
| check | `321 skills check` keeps three findings apart: `format` (the open format's rules), `bundle` (paths, links, sizes, or whether a kept copy is still the release) and `warnings` (a script, a fetch piped to a shell, something that reads like a secret). A warning is a thing to read and no proof | `Do321::Promote` |
| publish | a one-file skill is sent as its words, as it always was; one with files beside `SKILL.md` is sent whole to `POST /api/skills/bundle` | `Do321::Promote` |
| install | the manifest first, then what is said of the release (a withdrawn one is refused), then every file, each checked against the manifest before anything is written; the copy is built beside its place and moved in whole | `Do321::Registry`, `Do321::SkillBundle` |
| keep | `~/.321/skills/<publisher>/<name>/bundles/<version>/` holds `manifest.json` and a folder named for the skill. Every version installed stays, so going back fetches nothing | `Do321::SkillBundle` |
| export | `321 skills export` writes the folder as published, script marks included, with nothing of 321's added | `Do321::SkillBundle` |
| pin | a run's work package lists its skills: id, version, bundle digest, and why (`named` or `always`) | `work-package.v1` |
| run | see below | `Do321::Run` |

Nothing in a skill is run by any of these. A copy kept here is not
marked to run.

## A run and its skills

A package pins exact releases. The runtime finds each among those kept
on its own machine and refuses the run when one is not there, is kept
under another digest, or has been altered since it was installed.
Nothing is fetched while a run starts.

How a run is given a skill depends on what its harness can do, and the
receipt says which:

| mode | what the run is told | what is known afterwards |
|---|---|---|
| `managed` | the skill's id, release and description, and where its `SKILL.md` is. None of its words | each read of the folder seen in the harness's own event stream: `SKILL.md` (activation), other files (by path and digest), a command naming one of its scripts |
| `eager-legacy` | the skill's words, whole, from the start | that it was given whole. Nothing about whether it was used |
| `native-unobserved` | whatever the harness's own loading tells it | that it was available. Nothing about activation |
| `native-observed` | as above | activation, from the harness's own event |

Today Claude Code is `managed` for a run granted `repo.read` or
`files.read` (it has a tool that reads files and reports each call),
and `eager-legacy` otherwise. Every other harness is `eager-legacy`. No
adapter uses a harness's own skill loading yet, so the two native modes
exist in the receipt's vocabulary and in tests with a stand-in, and
nowhere else.

The receipt's `skills` list has, for each: id, version, bundle digest,
publisher, why it was there, the adapter, the mode, `available`,
`activation`, the files read and scripts named (path and digest, never
content), how many characters it took of the brief, and what could not
be seen.

`activation` is:

- `observed`: a read of its `SKILL.md` was seen.
- `not_observed`: one could have been seen and was not. This does not
  show the skill went unused: a run can read a file with a shell command
  or a search tool, and those are not counted.
- `given_whole`: its words were in the brief.
- `not_observable`: the harness shows nothing either way.

Nothing is inferred from what the agent said.

A script is listed when a command naming it was seen. That is not its
exit status or its output, and the receipt says so. A script runs only
through the harness's own shell tool, under the run's grants and its
sandbox; a skill's `allowed-tools` and `needs` add nothing to either.

### Seen on the real harness, 2026-12-04

Claude Code 2.1.336, one run through 321 granted `repo.read`, with a
two-file skill pinned whose answer was only in its reference file:

- The brief carried the skill's name and description and no word of
  either file (355 characters).
- The run read `SKILL.md` and then `references/times.md` with its Read
  tool, and answered from the reference.
- 321 recorded `skill_activated` and `skill_resource_read` as the calls
  happened, and the receipt says `managed`, `observed`, and the
  reference by path and digest.
- The run cost $0.14 as the harness reported it.

Not seen on a real harness: a script named in a command, a run that
does not take a skill up, a skill beside a sandboxed shell, and any
harness but Claude Code.

## Older skills

- A skill installed before folders were kept has no bundle. It is given
  to a run as before, its words in the package's `instructions`.
- The registry serves every older, instructions-only version as a
  one-file bundle, generated the same way every time, with its old
  digest as `legacyDigest`. Installing one again fetches that folder.
- `skill-description.v1` answers are unchanged but for one added field,
  `bundle`, with where the manifest, the files and the release's state
  are.
- A receipt with no `skills` is a run that had none pinned.

`321 skills always` marks a skill for every run a person starts. Where
the skill has a bundle and the harness is `managed`, that now puts its
name and description in the brief, not its whole text.

## Not built

- **Running a skill's script through 321.** There is no 321 tool that
  runs one; a run does it with the shell its harness gives it. The
  script's digest is checked when the run starts and again when it
  ends, not at the moment it is run, and its arguments, exit status
  and output are not on the receipt.
- **`activate-skill` and `read-skill-resource` as operations of 321's
  own.** A managed run reads the folder with the harness's file tool.
  What limits it to the release is that the folder holds only the
  release.
- **Native skill loading** in any adapter.
- **Signing a release**, and trust policy for a publisher seen for the
  first time.
- **Evaluation**: comparing runs with and without a skill, activation
  tests for a description, attestations sent to the registry.
- **Version ranges, project pins of a bundle digest, and a diff between
  two releases.**
- **A check for withdrawal after install.** A release withdrawn after
  it was installed is still used here until it is installed again.
- **A bounded catalogue chosen by description.** A run gets the skills
  named for it and those marked for every run, and no others.
- **Drafting a skill folder from lessons with a privacy review and
  starting evaluation cases.** A skill made of lessons is one file.

## Decisions that are a person's

- Whether the schema for `skill-bundle.v1` is owned by the registry.
  It is kept here, in `schemas/`, because the registry's own IZ4 says
  it consumes schemas pinned from this repository and edits none.
- Whether a release withdrawn after install should stop a run, and
  what a person does to go on regardless.
- Which publishers are trusted, and what a first install from a new
  one asks.
