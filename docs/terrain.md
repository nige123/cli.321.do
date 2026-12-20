<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Terrain, and the words 321 uses

**The Terrain persists. Each mission gets what it needs to know.**

A person gives **orders**. The **handler** sends an agent on a **mission**
with a **dossier** of what it needs to know from the **Terrain**, within its
**clearance** and the **rules of engagement**. The agent comes back with a
**report**.

Terrain is the persistent, accumulated understanding that earlier work
left: the evidence, findings, decisions, lessons, reports and digests. It
survives individual conversations, agents and harnesses. Different agents
work the same Terrain with different dossiers. Understanding is cumulative.
Harnesses are replaceable.

This is the one definition of these words. Every other document, screen,
help text and contract uses them as written here, and points here rather
than defining them again.

| Word | Meaning | Where it is in 321 |
|---|---|---|
| Orders | what a person wants done | a request typed at the terminal, or a work package a work system issued |
| Operation | a line of work in one repository, made of steps | `321 operations new`; `local/operation/NAME`; `.321/operations` |
| Step | one unit of work on an operation | `321 operations step`; `local/operation/NAME/N` |
| Mission | one run of a step: one agent sent to do one thing | `321 --step OPERATION/STEP <agent> <request>` |
| Objectives | how the mission knows it is finished | the package's completion conditions |
| Rules of engagement | the promises no mission may break | the repository's `IZ4` file, told whole on every run |
| Need to know | working out the least this agent must be told | `lib/Do321/Operations/NeedToKnow.rakumod` |
| Dossier | what the agent is handed: what was done, what is in hand, what is ahead | `321 operations dossier STEP`; `lib/Do321/Operations/Dossier.rakumod`; told beside the package |
| Clearance | what this agent may do; nothing in a dossier raises it | capability grants and exact approvals |
| Gadgets | access to a named device or resource, held for one mission and handed back | resource leases |
| New orders | the mission changes direction while it runs | in-flight directives |
| Standing orders | what an agent does as routine | an agent's own operation, and steps set to run later |
| Report | what the agent files when it gets back | `321 reports`; `local/operation/NAME/N/M` |
| Receipt | the outcome returned to whoever gave the orders | `receipt.json`; names the dossier by digest only |
| Handler | who sends agents, briefs them and reads their reports | N1ON |
| Terrain | everything earlier missions found out | a repository's `.321/operations`: its operations, steps, reports and digests |
| Sweep | consolidating reports into a digest that keeps its sources | `321 reports sweep` |

A work system keeps its own words. In 123.do a line of work is a Track, and
its Steps arrive here as orders: a Track a person linked, or an issuer they
trusted, maps to one operation, and each Step it sends is a step on it. 321
never reads or renames a work system's Track, Step or reference.

Words kept out: names that belong to a film or a service, and the words of
deception (cover, asset, burn). The vocabulary is for discipline and trust.

Terrain is a descriptive architectural word, not a product: 321 is the
product. In Mission Control the Terrain is `/view terrain`.

Terrain is kept where its work is done, as lessons are
(`docs/compounding-value.md`): a run is told the Terrain of the repository
it works in, never another's. Work issued elsewhere joins a repository's
Terrain only through a link a person made, or an issuer a person trusted
once whose signature holds (`docs/decisions/0008-issuers-join-terrain.md`),
and is told what it holds beside the package; what it is told grants
nothing.

The design and how it was built: `docs/decisions/0007-tracks-and-trails.md`.
What it is measured to do: `docs/terrain-measurement.md`.
