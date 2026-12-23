# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Trust::Issuers::Signed;

use Do321::Trust::Digest;
use Do321::Trust::Ed25519;
use Do321::Words;
use Do321::Trust::Issuers::Messages;
use Do321::Trust::Issuers::Kept;

#| What a package's signature shows: who issued it, if an issuer trusted
#| here did, and where that issuer's work may join.

#| A package that is told nothing: its issuer is not one to rely on here.
my sub told-nothing(Str $why --> Hash) { %( :$why ) }

#| A signature that was checked and failed: the package is refused,
#| never run as if unsigned.
my sub refused(Str $why --> Hash) { %( :$why, refuse => True ) }

#| Who signed a package, if an issuer trusted here did: the issuer's
#| record, or why not.  The message is rebuilt from the package's own
#| issuer and the digest 321 computed (packageDigest, its canonical form
#| as issued); the signature names only its protocol, key and value.
#| `refuse` marks a signature that was checked and failed: the package is
#| then refused, never run as if unsigned.  An issuer not trusted, or
#| suspended, only means the package is told nothing.
sub signed-by(IO::Path $home, Str $digest, %sig, %wp --> Hash) is export {
    my $kept = IssuersKept.new(:$home);
    my $said = ((%wp<issuer> // {})<id> // '').Str;
    my %issuer = $kept.one($said);
    return told-nothing(phrase('issuers.issued-by-one-not-trusted-here', :$said)) unless %issuer;
    return told-nothing(phrase('issuers.issuer-is-suspended-here', :$said)) unless %issuer<state> eq 'active';
    return refused(phrase('issuers.signature-is-not-in-the-form', protocol => SIGNATURE-PROTOCOL))
        unless (%sig<protocol> // '') eq SIGNATURE-PROTOCOL;
    return refused(phrase('issuers.its-signature-is-not-ed25519')) unless (%sig<algorithm> // '') eq 'ed25519';
    my %key = @(%issuer<keys> // []).first({ .<keyId> eq (%sig<keyId> // '') }) // return refused(
        phrase('issuers.signed-with-a-key-not-trusted-here', key-id => %sig<keyId> // '?', :$said)
    );
    my $key-is-revoked = %key<state> eq 'revoked' || $kept.has-revoked($said, %key<keyId>);
    return refused(phrase('issuers.signed-with-a-revoked-key', key-id => %key<keyId>)) if $key-is-revoked;
    my $life-has-ended = %key<validUntil> && DateTime.now > DateTime.new(%key<validUntil>);
    return refused(phrase('issuers.signed-with-a-key-whose-life-ended',
        key-id => %key<keyId>, valid-until => %key<validUntil>, :$said)) if $life-has-ended;
    my $value = try base64-decode((%sig<value> // '').Str);
    return refused(phrase('issuers.its-signature-value-is-not-base64')) without $value;
    my $holds = try verify(parse-public-key(%key<key>), signed-message($said, $digest), $value);
    return refused(phrase('issuers.its-signature-does-not-hold-for', :$said)) unless $holds;
    %( issuer => %issuer, keyId => %key<keyId> );
}

#| Whether an issuer trusted here wants every package naming it signed:
#| then one with no signature, or one that does not hold, is refused.
sub requires-signature(IO::Path $home, %wp --> Bool) is export {
    my %issuer = IssuersKept.new(:$home).one(((%wp<issuer> // {})<id> // '').Str);
    so %issuer && %issuer<requireSignature>;
}

#| Does a place an issuer was trusted for cover this one?  'any' covers
#| every place; a directory covers itself and what is under it.
my sub covers-the-place($trusted-for, Str $here --> Bool) {
    return True if $trusted-for eq 'any';
    return True if $here eq $trusted-for;
    $here.starts-with("$trusted-for/");
}

#| Whether a trusted issuer's work may join the Terrain of a place.
sub may-join(%issuer, Str $place --> Bool) is export {
    return False if (%issuer<terrain><refKind> // '') eq '';
    return False unless %issuer<state> eq 'active';
    my $here = $place.IO.absolute.Str;
    so @(%issuer<terrain><places> // []).first({ covers-the-place($_, $here) });
}
