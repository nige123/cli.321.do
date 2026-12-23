<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0017: The issuers a person trusts are kept by an object

2026-12-23. Decided by the owner.

## What was wrong

`lib/Do321/Trust/Issuers.rakumod` held five ideas in 443 lines, and its
routines each took this 321's home first to reach one file. Changing an
issuer's keys was one routine of fifty lines with three branches, each
able to stop it. The conditions that decide trust were the hardest lines
to read: three and four tests joined on one line, some negated twice
(`return unless !held-end || new < held-end`).

## What was decided

1. **The file is an object.** `IssuersKept`, made from the home, reads
   the issuers and the keys revoked here, answers whether a key was
   revoked, and saves. Revoked keys are kept apart from the issuers, so
   forgetting an issuer never brings one back: that rule is in one
   place.
2. **A module for each idea**, under `Issuers/`: `Messages` (what is
   signed, byte for byte), `Kept`, `Trusting` (a person's word on an
   issuer and its keys), `KeyDocument` (one reading of what the issuer
   says of its keys) and `Signed` (what a package's signature shows).
3. **Changing keys is an object with a method for each change.**
   `KeysBeingChanged` holds the keys and offers of one issuer while a
   person adds, accepts or revokes; each method says why it cannot, or
   nothing when it did.
4. **A condition of trust reads as a sentence.** Each test a key or a
   signature must pass is a line of its own that leaves early, or a
   small routine named for the question: `is-known-already`,
   `is-new-here`, `ends-sooner`, `counts`, `covers-the-place`. A
   signature that fails is `refused(...)`; an issuer not relied on
   leaves the package `told-nothing(...)`.
5. **The routines everyone calls stay**, given by `use
   Do321::Trust::Issuers` as before, so no caller and no test that
   protects a promise changed.

## What it does not change

Who is trusted, which signature holds, or what is written. A walk of
every exported routine with keys made from fixed seeds and real
signatures (trusting and trusting again, every refusal, adding,
accepting and revoking keys, a key document's revocations signed by the
key itself, by a trusted key, by a revoked key and by a stranger, its
key list and its endorsements, a key whose life ended, suspending,
forgetting, and a file that does not read) gave the same 121 lines
before and after, down to the file left on disk.

## What was given up

Callers still pass the home. The order in which a signature's failings
are tested is unchanged, so two failings at once are still said as the
first.
