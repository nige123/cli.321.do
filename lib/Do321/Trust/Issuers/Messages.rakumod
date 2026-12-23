# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Trust::Issuers::Messages;

#| What an issuer signs, framed byte for byte: a package, the revocation
#| of a key, and the endorsement of a new one.  Each is rebuilt here from
#| the thing itself, never from what a signature says of itself.

constant SIGNATURE-PROTOCOL is export = '321.do/package-signature/v1';
constant REVOCATION-PROTOCOL is export = '321.do/key-revocation/v1';
constant ENDORSEMENT-PROTOCOL is export = '321.do/key-endorsement/v1';

#| What a revocation signs: the key, by the issuer, from when.
sub revocation-message(Str $issuer, Str $key-id, Str $at --> Blob) is export {
    "{REVOCATION-PROTOCOL}\n$issuer\n$key-id\n$at".encode('utf-8');
}

#| What an endorsement signs: the new key, whole, and how long it is good for.
sub endorsement-message(Str $issuer, Str $key-id, Str $key, Str $at, Str $until = '' --> Blob) is export {
    ("{ENDORSEMENT-PROTOCOL}\n$issuer\n$key-id\n$key\n$at" ~ ($until ne '' ?? "\n$until" !! '')).encode('utf-8');
}

#| What is signed: the protocol, the issuer's name and the package's
#| digest, each on a line, no newline after.  Rebuilt here from the
#| package itself, never from what a signature says of itself, so a
#| signature cannot be carried to another issuer, package or protocol.
sub signed-message(Str $issuer, Str $digest --> Blob) is export {
    "{SIGNATURE-PROTOCOL}\n$issuer\n$digest".encode('utf-8');
}
