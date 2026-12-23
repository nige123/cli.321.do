# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Trust::Issuers::Trusting;

use Do321::Trust::Digest;
use Do321::Clock;
use Do321::Words;
use Do321::Trust::Issuers::Kept;

#| A person's word on an issuer: trusting it, adding and revoking its
#| keys, suspending it and forgetting it.  Each is a person's word, or an
#| integration acting on it; a key an issuer merely publishes is trusted
#| for nothing.

#| An issuer's name and the kind of its references are one word each:
#| letters, digits, dots and dashes.
my sub is-one-word(Str $written --> Bool) { so $written ~~ /^ <[\w.-]>+ $/ }

#| A key trusted from now, with the end of its life where one was given.
my sub active-key(Str $key, Str $id, Str $until --> Hash) {
    %(
        key   => $key,
        keyId => $id,
        state => 'active',
        at    => now-to-the-second(),
        |($until ne '' ?? (validUntil => $until) !! ()),
    );
}

#| Trust an issuer, once, for its work to join this place's Terrain (or
#| every place's, with places 'any').  Trusting it again replaces what it
#| was trusted for, and says so.
sub trust-issuer(IO::Path $home, Str $name, Str $key,
                 Str :$ref-kind = '', :@places = (), Str :$by = '', Bool :$require = False,
                 Str :$valid-until = '' --> Hash) is export {
    my $kept = IssuersKept.new(:$home);
    return %( error => phrase('issuers.not-an-issuers-name', :$name) ) unless is-one-word($name);
    my $pub = try parse-public-key($key);
    return %( error => phrase('issuers.issuers-key-is-not-a-public-key', :$name, why => $!.message) ) without $pub;
    return %( error => phrase('issuers.not-a-reference-kind', :$ref-kind) )
        if $ref-kind ne '' and not is-one-word($ref-kind);
    return %( error => phrase('issuers.a-revoked-key-is-not-trusted-again', key-id => key-id($pub)) )
        if $kept.has-revoked($name, key-id($pub));
    return %( error => phrase('issuers.not-a-time', :$valid-until) )
        if $valid-until ne '' and not is-a-time($valid-until);
    my @where = @places.map({ $_ eq 'any' ?? 'any' !! .IO.absolute.Str }).unique;
    return %( error => phrase('issuers.say-where-its-work-may-join') ) if $ref-kind ne '' and not @where;
    my @issuers = $kept.all;
    my %was = @issuers.first(*<name> eq $name) // %();
    my %issuer =
        name             => $name,
        keys             => [ active-key($key, key-id($pub), $valid-until), ],
        state            => 'active',
        by               => $by,
        at               => now-to-the-second(),
        requireSignature => $require,
        terrain          => %(
            refKind => $ref-kind,
            places  => @where.Array,
        );
    $kept.save((|@issuers.grep(*<name> ne $name), %issuer));
    %( issuer => %issuer, |(%was ?? (was => %was) !! ()) );
}

#| The keys held for one issuer, while a person changes them.
my class KeysBeingChanged {
    has IssuersKept $.kept;
    has Str $.name;
    has @.keys;
    has @.offers;            # keys the issuer has offered that a person has not accepted
    has @.newly-revoked;

    #| A key the issuer's own trusted key endorsed, as it was offered.
    method offer(Str $key-id) { @!offers.first(*<keyId> eq $key-id) }

    #| Trust one more key (a rotation: the old one keeps verifying until
    #| revoked).  Gives why it cannot be, or '' when it is trusted.
    method add(Str $key, Str $until --> Str) {
        my $pub = try parse-public-key($key);
        return phrase('issuers.that-is-not-a-public-key', why => $!.message) without $pub;
        my $id = key-id($pub);
        return phrase('issuers.a-revoked-key-is-not-trusted-again', key-id => $id)
            if $!kept.has-revoked($!name, $id);
        @!keys.push(active-key($key, $id, $until)) unless @!keys.first(*<keyId> eq $id);
        @!offers = @!offers.grep(*<keyId> ne $id);
        '';
    }

    #| Revoke a key: it verifies nothing again.  Gives why it cannot be,
    #| or '' when it is revoked.
    method revoke(Str $key-id --> Str) {
        my $j = @!keys.first(*<keyId> eq $key-id, :k);
        return phrase('issuers.issuer-has-no-such-key', name => $!name, revoke => $key-id) without $j;
        @!keys[$j] = %( |@!keys[$j], state => 'revoked', at => now-to-the-second() );
        return '' if $!kept.has-revoked($!name, $key-id);
        @!newly-revoked.push(%(
            issuer => $!name,
            keyId  => $key-id,
            at     => now-to-the-second(),
            by     => phrase('issuers.revoked-by-a-person'),
        ));
        '';
    }
}

#| A key added, an offered key accepted, or a key revoked.
sub issuer-key(IO::Path $home, Str $name,
               Str :$add = '', Str :$revoke = '', Str :$accept = '', Str :$valid-until = '' --> Hash) is export {
    my $kept = IssuersKept.new(:$home);
    my @issuers = $kept.all;
    my $k = @issuers.first(*<name> eq $name, :k) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    my $keys = KeysBeingChanged.new(
        :$kept,
        :$name,
        keys   => @(@issuers[$k]<keys> // []).map(*.Hash),
        offers => @(@issuers[$k]<offers> // []).map(*.Hash),
    );
    return %( error => phrase('issuers.not-a-time', :$valid-until) )
        if $valid-until ne '' and not is-a-time($valid-until);
    my ($key-to-add, $until) = $add, $valid-until;
    if $accept ne '' {
        # a key the issuer's own trusted key endorsed: the person's yes trusts it
        my %offer = $keys.offer($accept) // return %(
            error => phrase('issuers.issuer-offers-no-such-key', :$name, :$accept)
        );
        $key-to-add = %offer<key>;
        $until = %offer<validUntil> // '' if $until eq '';
    }
    my $why-not = $key-to-add ne '' ?? $keys.add($key-to-add, $until) !! '';
    return %( error => $why-not ) if $why-not;
    $why-not = $revoke ne '' ?? $keys.revoke($revoke) !! '';
    return %( error => $why-not ) if $why-not;
    @issuers[$k] = %(
        |@issuers[$k],
        keys   => $keys.keys.Array,
        offers => $keys.offers.Array,
        at     => now-to-the-second(),
    );
    $kept.save(@issuers, add-revoked => $keys.newly-revoked);
    %( issuer => @issuers[$k] );
}

sub forget-issuer(IO::Path $home, Str $name --> Hash) is export {
    my $kept = IssuersKept.new(:$home);
    my @issuers = $kept.all;
    my %was = @issuers.first(*<name> eq $name) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    $kept.save(@issuers.grep(*<name> ne $name));
    %( forgotten => %was );
}

sub set-issuer-state(IO::Path $home, Str $name, Str $state --> Hash) is export {
    return %( error => phrase('issuers.an-issuer-is-one-of', states => ISSUER-STATES.join(' or ')) )
        unless $state eq any(ISSUER-STATES);
    my $kept = IssuersKept.new(:$home);
    my @issuers = $kept.all;
    my $k = @issuers.first(*<name> eq $name, :k) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    @issuers[$k] = %( |@issuers[$k], :$state, at => now-to-the-second() );
    $kept.save(@issuers);
    %( issuer => @issuers[$k] );
}
