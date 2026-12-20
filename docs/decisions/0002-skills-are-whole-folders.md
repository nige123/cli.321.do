<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0002: A skill is a whole folder, and that is its only form

Status: accepted, 2026-12-04. Built for one harness (Claude Code); see
"Not decided".

## Context

A skill in 321 was its words: one text, sent and kept as `instructions`.
The open Agent Skills format (agentskills.io) is a folder: `SKILL.md`
and beside it scripts, references and assets, loaded a part at a time.
Skills other people publish are folders. Keeping only the words lost
the files and made every skill cost its whole text in every brief.

## Decision

1. **One contract, `skill-bundle.v1`**: an immutable release with every
   file's digest, where it says it came from, what it needs and how it
   may be started. The digest is over a canonical text that 321 and the
   registry both compute and test against one shared vector
   (`t/fixtures/skill-bundle/vector.json`).

2. **No second form.** The words-only path is removed, not kept beside
   the new one. Nobody was using it, and two forms meant two install
   paths, two publish routes and two ways for a run to be given a
   skill. A one-file skill is a folder with one file.

3. **The schema lives in this repository.** The registry's own
   [IZ4](https://iz4.you) says it consumes schemas pinned from 321 and
   edits none, so `schemas/skill-bundle.v1.json` is here and the
   registry implements it.

4. **A package pins, a run never fetches.** A work package names each
   skill by id, version and bundle digest. The runtime finds exactly
   that release on its own machine or refuses the run.

5. **How a skill is given is a property of the harness, and the receipt
   says which**: `managed`, `eager-legacy`, `native-observed`,
   `native-unobserved`. Activation is recorded only when a read of
   `SKILL.md` was seen in the harness's own event stream. Nothing is
   inferred from what an agent said.

6. **A skill grants nothing and nothing in it is run** by making,
   checking, installing, publishing or exporting it. A script is
   content. A run may run one only with the shell its harness gives it,
   under the run's grants.

7. **Needs are capabilities** (`requires`, `prefers`), the words grants
   are made of, never the name of a harness.

## Consequences

- A registry that does not serve folders cannot be installed from.
- A skill's text is kept twice on a machine: as `SKILL.md` beside
  `skill.json`, and in the release's folder. Both are checked before a
  run is given the skill. One copy would be simpler; it is not done.
- The mode name `eager-legacy` is the brief's word for "given whole";
  it describes a harness, not an old skill form.

## Not decided

- Whether a release withdrawn after install should stop a run.
- Which publishers are trusted, and what a first install from a new one
  asks. No release is signed.
- How a skill's value is measured (with and without it, on the same
  work).
