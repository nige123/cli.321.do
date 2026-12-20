<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0003: One address form, place/kind/name

Status: agreed in design, 2026-12-08. **Not built.** 321 still reads
and writes `publisher/name`; nothing below is in a schema, a parser or
a test yet. Each item says whether the owner ruled it, accepted a
recommendation, or has not yet answered.

## Context

321 names an agent `321.do/b1ll` (a domain or `local`, a slash, a name)
and a skill `publisher/name`, each with its own pattern and its own
parser. A work system that hands 321 packages, [123.do](https://123.do),
also has lessons, tools and notes to name, and the registry has accounts
that own no domain. The same thing was being written differently in
each product.

## Decision

An address is `place/kind/name`, and it is the only form recorded.

| Part | Rule |
|---|---|
| Place | `321.do` for what is officially 321's. `@handle` for an account on a registry. `local` for this computer. A work system may have places of its own, written with dots. At most 64 characters. |
| Kind | A closed list, singular, added to deliberately. 321 knows `agent` and `skill`. |
| Name | One label of lower-case letters, digits and hyphens, 2 to 48 characters. A kind may narrow it: an agent's name stays letters and digits, 2 to 32. |

So `321.do/agent/b1ll`, `@open/skill/frontend-design`,
`local/agent/prompt`.

- A bare name (`b1ll`) is a label and never an address. An alias in the
  trust file resolves it, as now.
- An address is for life: never renamed, never given to anything else.
- A name grants nothing and is never looked up on the network as a
  host.

How each part stands:

- **Ruled**: `321.do` is the one fixed place for official agents and
  official skills.
- **Agreed**: the rule above, for 321, the registry and 123.do alike.
- **Agreed**: one change across the repositories, led by this
  repository's formats: one parser for every address, new versions of
  the schemas that carry an id, and a shared file of valid and invalid
  addresses that every repository's tests run. `mine` folds into
  `local`.
- **Agreed**: a two-part id is not accepted after the change, and the
  refusal names the three-part form. 321 never picks a kind for an id
  that does not say one.
- **Agreed**: records already made stay as made. A receipt written
  before the change keeps its old id, nothing maps one form to the
  other, and evidence of earlier runs starts again.
- **Proposed**, not yet answered: everything an account publishes is
  recorded at its handle (`@sam/agent/reviewer`), and a domain an
  account has claimed is a badge on the account, never part of an
  address.

## Consequences, when it is built

- A skill's bundle digest is taken over its id
  ([`skill-bundles.md`](../skill-bundles.md)), so every release's digest
  changes, the shared test vector with it.
- An agent package's digest covers `agent.json`, so every package's
  digest changes: signatures are made again and pins written again.
- `publishers` in the trust file is keyed by place. 321 never looked a
  domain up, so the shape does not change: an administrator pins an
  account's key under `@sam` as under a domain today.
- The spelling `321.do` makes nothing official inside the runtime.
  Official or verified status still comes only from an administrator's
  pin and, where present, a verifying signature.
- A lesson's scope records the agent's whole address, where today it
  records the bare name.
- Kinds a work system keeps (a lesson, a tool, a note in 123.do) are
  that system's. 321 carries their addresses in a package and looks
  none of them up.

## The owner's alone

This repository's [IZ4](https://iz4.you) says agent identity is
"publisher domain plus agent name". If an agent may be recorded at an
account's handle, those words change, and only the owner can change
them. The tests of the promises that name the two-part form are held
for the owner's approval, the official agents are signed and pinned
again by the owner, and the owner says when the change is made.

## The whole record

The design this belongs to is kept by 123.do, in its API's repository
(api.123.do), as "Agents in a Track: the design agreed on 2026-12-08".
This note carries only what 321 owes.
