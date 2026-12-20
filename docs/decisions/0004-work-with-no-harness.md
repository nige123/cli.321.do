<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0004: Work with no harness: a model called directly

Status: agreed in design, 2026-12-08. **Not built.** 321 has no adapter
that calls a model, no tool server and no grant for one. Each item says
whether the owner ruled it or accepted a recommendation.

## Context

321 does work in two ways: it starts a harness (Claude Code, Codex and
the others in [`harnesses.md`](../harnesses.md)) or it runs a
deterministic procedure that asks no model. Nothing in 321 calls a
model provider.

A work system's own orchestrating agent works differently from an agent
in a repository. Its turns are short and frequent, each is one model
call or a few, and it has no repository and no files. A harness process
for each turn is too slow. The first such agent is the orchestrator of
[123.do](https://123.do), which today calls its model from the work
system's own code.

## Decision

**Ruled**: every agent runs through 321, on a server and in a person's
repositories alike.

1. **Agreed: an adapter that calls a model directly.** 321 calls the
   provider itself and holds the loop, with no harness process. It has
   no tools of its own, so the only tools a run has are the ones its
   package lists.
2. **Agreed: an agent's acts are the result of a run.** The work system
   applies them. Tools only read, and a run never changes the work
   system part-way through.
3. **Agreed: the first step is one model call and no tools**, the
   orchestrator as it runs today. Tools come after.
4. **Agreed: 321 is the tool server for a run.** A work package lists
   tools by address ([0003](0003-one-address-form.md)). 321 serves them
   to the run and calls the issuer for each, with a short-lived token
   that is never in the package. The agent sees a short label. This
   needs a grant of its own.

Accepted with these, as how it is run:

- One process a run. The caller limits how many run at once.
- The model's key is in the environment of that one process, and in no
  package, event or receipt.
- The agent is a signed package, pinned in a trust file the work system
  can read and cannot write.
- Every turn has a receipt. `321 run` keeps nothing itself; the issuer
  keeps the receipt and prunes by its own rule.
- An event records a tool's result as its name and a digest, never its
  content.

321 also owes, for the same design:

- A way to take a skill from a work package. A work system's own skill
  is handed over with the work and never published; today a run finds a
  pinned release on its own machine and fetches nothing
  ([`skill-bundles.md`](../skill-bundles.md)).
- A field in a package that forbids kept harness state. Today only a
  machine's own policy can (`state: none`,
  [`confidential-learning.md`](../confidential-learning.md)).

## Measured, 0.12.4

A whole `321 run` with no workspace and no grants, on a stand-in
adapter that calls nothing: 0.14 to 0.15 seconds and about 60 MB, three
runs. Starting 321 alone is 0.09 to 0.10 seconds. One signature check
is about 0.03 seconds. So a turn costs roughly 0.15 to 0.2 seconds on
top of its model calls.

## Consequences

- Nothing in the adapter or the tool server may name a work system. A
  person at a terminal can run any agent that needs only a model on it,
  with their own key, and any issuer that lists tools and an address
  can be served.
- The adapter refuses a grant it has no means for (files, a shell, a
  browser), as every adapter does.
- A run it does keeps no session and loads nothing of a person's.

## The owner's alone

- This repository's [IZ4](https://iz4.you) says 321 "selects a capable
  installed harness adapter or a deterministic procedure". A model
  called directly is a third way, so the purpose is reworded.
- A receipt's cost carries its basis: none, harness or unreported. A
  direct call has tokens the provider reported and dollars 321 would
  work out from a price list. That needs a basis of its own, or the
  dollars are left unstated.
- The grant for a work system's tools is a new capability word.
- When any of it is built, and in what order.

## Not decided

- Whether a turn's result may carry more than one act.
- What bounds a turn: how many steps, and how a pause is checked before
  each.

## The whole record

Kept by 123.do, in its API's repository (api.123.do), as "Agents in a
Track: the design agreed on 2026-12-08". This note carries only what
321 owes.
