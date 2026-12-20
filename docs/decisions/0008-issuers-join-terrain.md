<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0008: An issuer trusted once brings its signed work into Terrain

Status: built in cli.321.do, 2026-12-13. api.123.do signs every package
it issues (live, required, in development and production). The one
question tui.123.do's worker puts to a person is briefed there; it is
not built yet.

## Context

Since 0007, a package a work system issued joins this place's Terrain
only through a link a person made (`321 tracks link TRACK KIND:ID`), one
for each piece of work. The owner asked (2026-12-13) that agents working
through 123.do benefit from Terrain without people keeping links by
hand. The authority is established once, and the association stays
durable, inspectable and revocable. Some things have to hold
whatever is built:
- 123.do owns the work and its orchestration (D1ON); 321 owns Terrain
  and execution (N1ON).
- The package is immutable, and what Terrain tells it informs the work
  and grants nothing.
- Private understanding stays local, and unrelated Terrain is never
  merged of itself.
- External references are bound to an authenticated issuer.
- 321 stays usable without 123.do.

A package's `issuer` is its own word: nothing proved who issued it.

## Decision

1. **An issuer signs its packages,** in the form
   `321.do/package-signature/v1`, agreed with api.123.do. The signed
   message is the protocol, the issuer's name and the package's digest
   as issued (the `packageDigest` its receipt will carry), each on a
   line, with no newline after. The signature is `{protocol, keyId,
   algorithm: "ed25519", value}`. 321 rebuilds the message from the
   package's own `issuer.id` and the digest it computes, never from what
   the signature says of itself. So a signature cannot be carried to
   another package, another issuer or another protocol. The package
   itself is untouched. The worker hands the signature to 321 beside it:
   `321 start --package FILE --signature FILE.sig`. Both sides pin the
   same vectors (`testdata/package-signature/v1.json`, a copy of
   api.123.do's).
2. **A person trusts the issuer once:** `321 issuers trust NAME --key
   BASE64 --link-kind KIND --place DIR` (`--place any` for every
   repository). That names its public key, the kind of its references
   that marks one piece of work (compared whole, never read: for 123.do,
   its Track reference, kind `track`), and where its work may join.
   123.do's packages say `issuer.id` `api.123.do`, so that is the name it
   is trusted by. It is kept in
   `~/.321/issuers.json`, the owner's alone. `321 issuers` lists it;
   `suspend`, `resume` and `forget` revoke it.
3. **Keys: rotation, revocation and new trust are three different
   things.** An issuer holds several keys. Old and new verify side by
   side during a rotation.
   - *New trust* is a person's act: `321 issuers trust`, or `321 issuers
     key NAME --add BASE64` after comparing the key's fingerprint with
     what the issuer shows them.
   - *Authenticated rotation*: the issuer's key document carries an
     endorsement (`321.do/key-endorsement/v1`) of its new key, signed by
     a key trusted here. `321 issuers refresh NAME --from FILE` records it
     as an offer. It is trusted only when a person says yes (`321 issuers
     key NAME --accept KEYID`), in one step and without comparing
     fingerprints by hand. A key that merely appears in the document is
     reported and kept nowhere.
   - *Revocation*: a statement (`321.do/key-revocation/v1`) signed by
     the key it revokes, or by any key trusted here for that issuer,
     revokes that key for good. It is applied at refresh, without asking
     anyone, because it only narrows trust. A key the document merely
     marks revoked is revoked too, for the same reason, and the record
     says it came unsigned. A forged or altered statement does nothing. A
     person revokes by hand with `--revoke KEYID`. Revocations are kept
     apart from the issuer's record: trusting the issuer again, or
     forgetting it, never brings a revoked key back.
   - *Expiry*: a key may carry `validUntil`. Past it, the key verifies
     nothing, and the refusal names the refresh to run. The document is
     unsigned, so a refresh may shorten a key's life but never lengthen
     it. Only a new endorsement, accepted by a person, does that. This
     bounds how long a stolen key keeps working where revocations cannot
     reach this machine.
   321 never fetches the document itself. Whoever runs 321 for the
   issuer hands it over (for 123.do, `GET /v1/me/get-package-issuer`).
4. **A package that issuer signed** joins the track linked to its
   reference for that issuer. Failing that, it gets a new track made for
   it, `w-<hash of issuer and reference>`, linked for that issuer. The
   link is shown by `321 tracks links`, with who signed it.
5. **Never merged of itself.** An issuer's link never joins a track
   already here, nor one a person made. An unsigned package joins only
   links bound to no issuer. A signed one joins only its issuer's. A
   package with two references of the trusted kind joins none rather
   than guess. A link a person unlinks is kept as unlinked, so the next
   package does not make it again; only a person links it again.
6. **It grants nothing.** A package runs, or is refused, exactly as an
   unsigned one would. An issuer not trusted, suspended or forgotten, or
   a place it was not trusted for: the package runs as issued, told
   nothing, and its run says why (`notTold`). Its receipt names the step
   and the handoff's digest, never what was told.
7. **A signature that fails is refused, never downgraded.** A package
   that comes with a signature is what that signature says, or nothing.
   If the signature does not hold, names a key not trusted for its issuer,
   one revoked or one past its life, or is in another form, the package is refused before
   anything is made, and the reason is given. It is never run as if it
   had come unsigned. An issuer trusted with `--require-signature`
   refuses, in the same way, any package naming it that comes unsigned.

## Consequences

- api.123.do signs each package with a key made on its host that never
  leaves it. It serves the signature beside the package as
  `context.packageSignature`, and its keys, each with its state (active,
  retiring, revoked), at `GET /v1/me/get-package-issuer`. Its worker
  passes the signature to `321 start`, and never retries a refused
  package unsigned. The one-time trust is the person's own act in 321
  (`321 issuers trust api.123.do --key … --link-kind track --place any
  --require-signature`); 123.do asks nothing and verifies nothing. A
  refresh of its key document brings revocations and offers here; it is
  run at the worker's start and whenever a package names a key 321 does
  not hold. After that nobody administers links. 123.do never sees
  Terrain or how it works.
- What is not covered: a key stolen while revocations cannot reach this
  machine keeps verifying until its `validUntil`. A key with no
  `validUntil` keeps verifying until a revocation arrives.
- Links made by a person before this keep working for unsigned
  packages. A person who wants one bound to an issuer links it with
  `--issuer`.
- The trust is per machine, like the rest of `~/.321`, and a place's
  tracks stay in that place.

Tests:
- `t/94-issuers.rakutest`:
  - trusted once;
  - the first package makes its track, and the next joins it;
  - refused: a signature that does not hold, one over a changed package,
    one over another issuer's name, a key revoked, and unsigned work
    where signatures are required;
  - told nothing: an unsigned package, an unlinked reference, a
    suspended or forgotten issuer;
  - a key added on rotation joins the same track;
  - a key that merely appears is not trusted, and one endorsed is
    offered, then trusted once a person accepts it;
  - revoked by its own signature for good, and not by a forgery; not
    brought back by trusting the issuer again or forgetting it;
  - past `validUntil` refused, and an unsigned list never lengthens it;
  - a receipt carries none of the lines a run was told.
- `t/95-package-signature-vectors.rakutest`: api.123.do's vectors, byte
  for byte, for packages, endorsements and revocations, with their
  negative cases.
