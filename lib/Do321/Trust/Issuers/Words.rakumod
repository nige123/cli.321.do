# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said about issuers, in 321's own words: why an issuer, a key or
# a key document is not taken, who revoked a key, and why a signed package
# is told nothing or refused.  The sentences live here, apart from the
# logic that chooses them, so they can be read and rewritten as writing:
# lib/Do321/Trust/Issuers.rakumod decides which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.
#
# Tests that protect promises pin many of these word for word
# (t/94-issuers.rakutest and t/95-package-signature-vectors.rakutest).
unit module Do321::Trust::Issuers::Words;

# ------------------------------------------------------------ trusting an issuer

#| The name given for an issuer holds something a name may not.
sub not-an-issuers-name($name --> Str) is export {
    "'$name' is not an issuer's name: letters, digits, dots and dashes";
}

#| The key given with an issuer cannot be read as a key.
sub issuers-key-is-not-a-public-key($name, $why --> Str) is export {
    "the key for $name is not an Ed25519 public key in base64: $why";
}

#| The kind of work reference given holds something a kind may not.
sub not-a-reference-kind($ref-kind --> Str) is export {
    "'$ref-kind' is not a reference kind";
}

#| A key revoked here is offered again: revoked is for good.
sub a-revoked-key-is-not-trusted-again($key-id --> Str) is export {
    "key $key-id was revoked here; a revoked key is not trusted again";
}

#| The end of a key's life was given as something that is not a time.
sub not-a-time($valid-until --> Str) is export {
    "'$valid-until' is not a time";
}

#| A reference kind was given and no place for the work to join.
constant SAY-WHERE-ITS-WORK-MAY-JOIN is export =
    'say where its work may join: --place DIR (again for more), or --place any';

# ------------------------------------------------------------ an issuer that is not here

#| Something was asked of an issuer nobody trusted on this machine.
sub no-issuer-called($name --> Str) is export {
    "no issuer called '$name' is trusted here";
}

#| An issuer can be made active or suspended, and nothing else.
sub an-issuer-is-one-of(@states --> Str) is export {
    "an issuer is {@states.join(' or ')}";
}

# ------------------------------------------------------------ an issuer's keys

#| A person accepts a key the issuer never offered here.
sub issuer-offers-no-such-key($name, $accept --> Str) is export {
    "$name offers no key $accept here: 321 issuers refresh $name --from FILE shows what it offers";
}

#| The key to add cannot be read as a key.
sub that-is-not-a-public-key($why --> Str) is export {
    "that is not an Ed25519 public key in base64: $why";
}

#| The key to revoke is not one held for the issuer.
sub issuer-has-no-such-key($name, $revoke --> Str) is export {
    "$name has no key $revoke here";
}

# ------------------------------------------------------------ who revoked a key, as its record says

#| A person revoked it at this machine.
constant REVOKED-BY-A-PERSON is export = 'a person';

#| The issuer's key document carried a signed revocation that held.
constant REVOKED-BY-THE-ISSUER-SIGNED is export = 'the issuer, signed';

#| The issuer's key list only marks it revoked: taken, since it narrows
#| trust, and recorded as having come unsigned.
constant REVOKED-BY-THE-ISSUERS-KEY-LIST is export = 'the issuer, unsigned: its key list marks it revoked';

# ------------------------------------------------------------ reading an issuer's key document

#| The document handed over is some other issuer's.
sub not-that-issuers-key-document($whose, $name --> Str) is export {
    "this is {$whose // 'nobody'}'s key document, not that of {$name}";
}

#| A revocation in the document whose signatures do not hold: it changed nothing.
sub revocation-that-did-not-verify($id --> Str) is export {
    "revocation of $id";
}

#| An endorsement of a new key that no key trusted now signed: nothing is offered.
sub endorsement-that-did-not-verify($id --> Str) is export {
    "endorsement of $id";
}

# ------------------------------------------------------------ who signed a package, or why not

#| The package names an issuer nobody trusted here: it is told nothing.
sub issued-by-one-not-trusted-here($said --> Str) is export {
    "the package says it was issued by '$said', which is not trusted here (321 issuers)";
}

#| The issuer is trusted and suspended: the package is told nothing.
sub issuer-is-suspended-here($said --> Str) is export {
    "issuer $said is suspended here";
}

#| The signature is framed some way other than 321's own.
sub signature-is-not-in-the-form($protocol --> Str) is export {
    "its signature is not in the form $protocol";
}

#| The signature was made some way other than ed25519.
constant ITS-SIGNATURE-IS-NOT-ED25519 is export = "its signature is not ed25519";

#| The signature is by a key not held for the issuer it names.
sub signed-with-a-key-not-trusted-here($key-id, $said --> Str) is export {
    "it is signed with key {$key-id // '?'}, which is not trusted here for $said";
}

#| The signature is by a key that was revoked.
sub signed-with-a-revoked-key($key-id --> Str) is export {
    "it is signed with key $key-id, which was revoked here";
}

#| The signature is by a key past the end of its life: how to bring the keys up to date.
sub signed-with-a-key-whose-life-ended($key-id, $valid-until, $said --> Str) is export {
    "it is signed with key $key-id, whose life ended at $valid-until: "
        ~ "321 issuers refresh $said --from FILE brings its keys up to date";
}

#| The signature's value cannot be decoded.
constant ITS-SIGNATURE-VALUE-IS-NOT-BASE64 is export = 'its signature value is not base64';

#| The signature was checked against the issuer's key and does not hold.
sub its-signature-does-not-hold-for($said --> Str) is export {
    "its signature does not hold for $said";
}
