# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Trust::Issuers::KeyDocument;

use Do321::Trust::Digest;
use Do321::Trust::Ed25519;
use Do321::Clock;
use Do321::Words;
use Do321::Trust::Issuers::Messages;
use Do321::Trust::Issuers::Kept;

#| What an issuer says of its keys now, read against the keys held here.
#| A document can take trust away on its own word; it can only offer to
#| add it, and only under a key that is trusted now.

#| Would this end a key's life sooner than the end held for it?  A key
#| held with no end ends sooner with any.
my sub ends-sooner(Str $until, $held-end --> Bool) {
    return True unless $held-end;
    DateTime.new($until) < DateTime.new($held-end);
}

#| One reading of an issuer's key document against the keys held here.
class KeyDocumentReading is export {
    has IssuersKept $.kept;
    has Str $.name;
    has @.keys;          # the keys held for the issuer, as they will be saved
    has @.offers;        # keys it has offered that a person has not accepted
    has @.newly;         # revocations to record, with what they rest on
    has @.revoked;       # what this reading did, by key id, for the person:
    has @.offered;
    has @.appears;
    has @.shortened;
    has @.unverified;

    method !held-key(Str $id) {
        my %held = @!keys.first(*<keyId> eq $id) // return Nil;
        try parse-public-key(%held<key>);
    }

    method !is-trusted-now(Str $id --> Bool) {
        my %held = @!keys.first(*<keyId> eq $id) // return False;
        return False if %held<state> eq 'revoked';
        not $!kept.has-revoked($!name, $id);
    }

    #| Whether one of the signatures is by a key that may sign this, and holds.
    method !is-signed-by-any(@signatures, Blob $message, &may) {
        so @signatures.first(-> %signature { self!counts(%signature, $message, &may) });
    }

    #| A signature counts when it is Ed25519, by a key that may sign this,
    #| and holds.
    method !counts(%signature, Blob $message, &may --> Bool) {
        return False unless (%signature<algorithm> // 'ed25519') eq 'ed25519';
        return False unless may(%signature<keyId> // '');
        self!holds(%signature, $message);
    }

    method !holds(%signature, Blob $message --> Bool) {
        my $pub = self!held-key(%signature<keyId>);
        my $value = try base64-decode((%signature<value> // '').Str);
        return False without $pub;
        return False without $value;
        so try verify($pub, $message, $value);
    }

    method !revoke(Str $id, %evidence) {
        my $j = @!keys.first(*<keyId> eq $id, :k);
        @!keys[$j] = %( |@!keys[$j], state => 'revoked', at => now-to-the-second() ) with $j;
        return if $!kept.has-revoked($!name, $id);
        return if @!newly.first(*<keyId> eq $id);
        @!newly.push(%(
            issuer => $!name,
            keyId  => $id,
            at     => now-to-the-second(),
            |%evidence,
        ));
        @!revoked.push($id);
    }

    #| A signed statement that a key is revoked: by the key itself, or by
    #| one trusted now.  One whose signatures do not hold changes nothing.
    method take-revocations(@statements) {
        for @statements -> %statement {
            self!take-revocation(%statement);
        }
    }

    method !take-revocation(%r) {
        return unless (%r<protocol> // '') eq REVOCATION-PROTOCOL;
        return unless (%r<issuer> // '') eq $!name;
        my $id = (%r<keyId> // '').Str;
        return unless @!keys.first(*<keyId> eq $id);
        my $message = revocation-message($!name, $id, (%r<revokedAt> // '').Str);
        # the key revokes itself, or a key trusted now revokes it
        my &may-revoke = -> $by { $by eq $id || self!is-trusted-now($by) };
        unless self!is-signed-by-any(@(%r<signatures> // []), $message, &may-revoke) {
            @!unverified.push(phrase('issuers.revocation-that-did-not-verify', :$id));
            return;
        }
        self!revoke($id, %(
            by        => phrase('issuers.revoked-by-the-issuer-signed'),
            revokedAt => %r<revokedAt>,
            |(%r<reason> ?? (reason => %r<reason>) !! ()),
            statement => %r,
        ));
    }

    #| The issuer's list of its keys: one not held only appears; one held
    #| may be marked revoked, or be given a sooner end, never a later one.
    method take-the-key-list(@listed) {
        for @listed -> %key {
            self!take-listed-key(%key);
        }
    }

    method !take-listed-key(%listed) {
        my $id = (%listed<keyId> // '').Str;
        my $j = @!keys.first(*<keyId> eq $id, :k);
        without $j {
            @!appears.push($id) if self!is-new-here($id, %listed);
            return;
        }
        if (%listed<state> // '') eq 'revoked' {
            self!revoke($id, %( by => phrase('issuers.revoked-by-the-issuers-key-list') ));
            return;
        }
        self!end-sooner($j, $id, (%listed<validUntil> // '').Str);
    }

    #| A listed key that is not held is new here, and reported, unless it
    #| was revoked here, is on offer already, or is listed as revoked.
    method !is-new-here(Str $id, %listed --> Bool) {
        return False if $!kept.has-revoked($!name, $id);
        return False if @!offers.first(*<keyId> eq $id);
        (%listed<state> // '') ne 'revoked';
    }

    method !end-sooner(Int $j, Str $id, Str $until) {
        return if $until eq '';
        return unless is-a-time($until);
        return unless ends-sooner($until, @!keys[$j]<validUntil>);
        @!keys[$j] = %( |@!keys[$j], validUntil => $until );
        @!shortened.push($id);
    }

    #| A new key endorsed by one trusted now is offered to the person; it
    #| verifies nothing until they accept it.
    method take-endorsements(@endorsements) {
        for @endorsements -> %endorsement {
            self!take-endorsement(%endorsement);
        }
    }

    method !take-endorsement(%e) {
        return unless (%e<protocol> // '') eq ENDORSEMENT-PROTOCOL;
        return unless (%e<issuer> // '') eq $!name;
        my $pub = try parse-public-key((%e<newPublicKey> // '').Str);
        return without $pub;
        my $id = key-id($pub);
        return unless $id eq (%e<newKeyId> // '');
        return if self!is-known-already($id);
        my %by = self!endorser(%e, $id);
        unless %by {
            @!unverified.push(phrase('issuers.endorsement-that-did-not-verify', :$id));
            return;
        }
        @!offers.push(%(
            keyId      => $id,
            key        => %e<newPublicKey>,
            endorsedBy => %by<keyId>,
            endorsedAt => %e<endorsedAt>,
            |(%e<validUntil> ?? (validUntil => %e<validUntil>) !! ()),
        ));
        @!offered.push($id);
        @!appears = @!appears.grep(* ne $id);
    }

    #| A key is known already when it is held, was revoked here, or is on offer.
    method !is-known-already(Str $id --> Bool) {
        return True if @!keys.first(*<keyId> eq $id);
        return True if $!kept.has-revoked($!name, $id);
        so @!offers.first(*<keyId> eq $id);
    }

    #| The signature on an endorsement that is by a key trusted now and holds.
    method !endorser(%e, Str $id --> Hash) {
        my $message = endorsement-message($!name, $id, %e<newPublicKey>,
            (%e<endorsedAt> // '').Str, (%e<validUntil> // '').Str);
        my &trusted = -> $by { self!is-trusted-now($by) };
        @(%e<signatures> // []).first(-> %signature {
            self!is-trusted-now(%signature<keyId> // '') && self!is-signed-by-any([%signature,], $message, &trusted)
        }) // %();
    }
}

#| What the issuer says of its keys now, as its key document (for
#| 123.do, GET /v1/me/get-package-issuer): read, never fetched.
#| - A revocation signed by the key it revokes, or by a key trusted here
#|   for that issuer, revokes that key for good.  It only narrows trust.
#|   A key the document merely marks revoked is revoked as well: that too
#|   only narrows, and the record says it came unsigned.
#| - An endorsement of a new key signed by a key trusted here becomes an
#|   offer: trusted only when a person accepts it.
#| - A key that merely appears is reported, never kept.
#| - A validUntil may shorten a key's life here, never lengthen it.
sub refresh-issuer(IO::Path $home, Str $name, %doc --> Hash) is export {
    my $kept = IssuersKept.new(:$home);
    my @issuers = $kept.all;
    my $k = @issuers.first(*<name> eq $name, :k) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    my $whose = %doc<issuer> // phrase('issuers.not-that-issuers-key-document.nobody');
    return %( error => phrase('issuers.not-that-issuers-key-document', :$whose, :$name) )
        unless (%doc<issuer> // '') eq $name;
    my $reading = KeyDocumentReading.new(
        :$kept,
        :$name,
        keys   => @(@issuers[$k]<keys> // []).map(*.Hash),
        offers => @(@issuers[$k]<offers> // []).map(*.Hash),
    );
    $reading.take-revocations(@(%doc<revocations> // []));
    $reading.take-the-key-list(@(%doc<keys> // []));
    $reading.take-endorsements(@(%doc<endorsements> // []));
    @issuers[$k] = %(
        |@issuers[$k],
        keys      => $reading.keys.Array,
        offers    => $reading.offers.Array,
        refreshed => now-to-the-second(),
    );
    $kept.save(@issuers, add-revoked => $reading.newly);
    %(
        issuer     => @issuers[$k],
        revoked    => $reading.revoked,
        offered    => $reading.offered,
        appears    => $reading.appears,
        shortened  => $reading.shortened,
        unverified => $reading.unverified,
    );
}
