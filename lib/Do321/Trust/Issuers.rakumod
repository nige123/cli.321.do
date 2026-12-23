# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::Trust::Issuers::Messages;
use Do321::Trust::Issuers::Kept;
use Do321::Trust::Issuers::Trusting;
use Do321::Trust::Issuers::KeyDocument;
use Do321::Trust::Issuers::Signed;

#| What `use Do321::Trust::Issuers` gives: every name of the issuers a
#| person trusts, each from the module that owns it.
sub EXPORT {
    %(
        # Messages
        'SIGNATURE-PROTOCOL' => SIGNATURE-PROTOCOL,     'REVOCATION-PROTOCOL' => REVOCATION-PROTOCOL,
        'ENDORSEMENT-PROTOCOL' => ENDORSEMENT-PROTOCOL, '&signed-message' => &signed-message,
        '&revocation-message' => &revocation-message,   '&endorsement-message' => &endorsement-message,
        # Kept
        'SCHEMA-ISSUERS' => SCHEMA-ISSUERS, 'ISSUER-STATES' => ISSUER-STATES,
        'IssuersKept' => IssuersKept,       '&issuers' => &issuers,
        '&issuer' => &issuer,               '&revoked-keys' => &revoked-keys,
        # Trusting
        '&trust-issuer' => &trust-issuer,   '&issuer-key' => &issuer-key,
        '&forget-issuer' => &forget-issuer, '&set-issuer-state' => &set-issuer-state,
        # KeyDocument and Signed
        'KeyDocumentReading' => KeyDocumentReading, '&refresh-issuer' => &refresh-issuer,
        '&signed-by' => &signed-by,                 '&requires-signature' => &requires-signature,
        '&may-join' => &may-join,
    );
}

unit module Do321::Trust::Issuers;

#| Issuers a person trusts to bring work into this machine's Terrain.
#|
#| A work system that issues packages (123.do, or any other) may sign
#| each one: an Ed25519 signature, detached, in the framed form
#| 321.do/package-signature/v1 (below), over the issuer's name and the
#| package's digest as issued (the packageDigest its receipt will carry).
#| A person trusts an issuer once, by its public key, and says
#| what that trust is for: which kind of the issuer's work references
#| marks continuity (KIND, compared whole, never read for meaning), and
#| the places it may bring work into.  From then on a package that issuer
#| signed, carrying a reference of that kind, joins an operation of its own in
#| that place: the one already linked to that reference for that issuer,
#| or a new one made for it.  It never joins an operation something else made
#| or linked, and a reference a person unlinked is never linked again of
#| itself.
#|
#| Trust here grants nothing to run: a package is run, or not, by what
#| this machine grants, exactly as an unsigned one.  An issuer trusted
#| only brings its work into the understanding kept here; what it is told
#| informs the work and never widens it.
#|
#| Kept in ~/.321/issuers.json (or DO_321_HOME), the owner's alone,
#| written whole and atomically.
#|
#| This is the front.  Each idea has a module under Issuers/: Messages
#| (what an issuer signs, byte for byte), Kept (the issuers as they are
#| kept, and the keys revoked here), Trusting (a person's word on an
#| issuer and its keys), KeyDocument (what the issuer says of its keys,
#| read against those held) and Signed (what a package's signature
#| shows, and where an issuer's work may join).
