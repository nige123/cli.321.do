# Terrain

**The Terrain persists. The Horizon moves.**

Terrain is the persistent, accumulated understanding through which agents
navigate: the evidence, findings, decisions, lessons, Action Trails and
consolidated understanding that earlier work left. It survives individual
conversations, agents and harnesses. Different agents navigate the same
Terrain with different Horizons of Care.

Agents navigate Terrain, follow Tracks, take Steps and leave Action Trails.
Understanding is cumulative. Harnesses are replaceable.

This is the one definition of the word. Every other document, screen, help
text and contract uses it as written here, and points here rather than
defining it again.

| Word | Meaning | Where it is in 321 |
|---|---|---|
| Terrain | accumulated understanding | a repository's `.321/tracks`: its tracks, steps, trails and digests |
| Track | a direction of work | `321 tracks new`; `local/track/NAME` |
| Step | a unit of work | `321 tracks step`; `local/track/NAME/N` |
| Action Trail | what an action leaves behind | `321 trails`; `local/track/NAME/N/M` |
| Horizon of Care | what matters to the current action | `321 tracks horizon STEP` |
| Careometer | decides what belongs within the Horizon | `lib/Do321/Careometer.rakumod` |
| Action Handoff | relevant understanding compiled for execution | `lib/Do321/Handoff.rakumod`; told beside the package |
| Sweep | consolidates accumulated understanding | `321 trails sweep`; digests that keep their sources |
| IZ4 | human intention and the promises that govern the work | the repository's `IZ4` file |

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
