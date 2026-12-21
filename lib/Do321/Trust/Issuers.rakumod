# Copyright Nige Ltd. Author: Nigel Hamilton.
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
unit module Do321::Trust::Issuers;

use Do321::JSON;
use Do321::Trust::Digest;
use Do321::Trust::Ed25519;
use Do321::Run::Dir;
use Do321::Clock;
use Do321::Words;

constant SCHEMA-ISSUERS is export = 'issuers.v1';
constant ISSUER-STATES  is export = <active suspended>;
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

my sub file-of(IO::Path $home --> IO::Path) { $home.add('issuers.json') }

my sub load-doc(IO::Path $home --> Hash) {
    my $f = file-of($home);
    return %() unless $f.e;
    my $d = try parse-json($f.slurp);
    return %() unless $d ~~ Associative && ($d<schema> // '') eq SCHEMA-ISSUERS;
    %$d;
}
sub issuers(IO::Path $home --> List) is export { @(load-doc($home)<issuers> // []).List }

#| Every key revoked here, for every issuer, kept apart from the issuers
#| themselves: trusting an issuer again, or forgetting it, never brings
#| a revoked key back.
sub revoked-keys(IO::Path $home, Str $name --> List) is export {
    @(load-doc($home)<revoked> // []).grep(*<issuer> eq $name).List;
}
my sub is-revoked(IO::Path $home, Str $name, Str $id --> Bool) { so revoked-keys($home, $name).first(*<keyId> eq $id) }

my sub save(IO::Path $home, @i, :@add-revoked) {
    $home.mkdir unless $home.d;
    my @r = |@(load-doc($home)<revoked> // []), |@add-revoked;
    my %doc =
        schema  => SCHEMA-ISSUERS,
        issuers => @i.Array,
        revoked => @r.Array;
    write-atomic(file-of($home), encode-json-pretty(%doc) ~ "\n");
    try file-of($home).chmod(0o600);
}
my sub valid-time(Str $t --> Bool) { so try DateTime.new($t) }

sub issuer(IO::Path $home, Str $name --> Hash) is export { issuers($home).first(*<name> eq $name) // %() }

#| Trust an issuer, once, for its work to join this place's Terrain (or
#| every place's, with places 'any').  Trusting it again replaces what it
#| was trusted for, and says so.
sub trust-issuer(IO::Path $home, Str $name, Str $key,
                 Str :$ref-kind = '', :@places = (), Str :$by = '', Bool :$require = False,
                 Str :$valid-until = '' --> Hash) is export {
    return %( error => phrase('issuers.not-an-issuers-name', :$name) )
        unless $name ~~ /^ <[\w.-]>+ $/;
    my $pub = try parse-public-key($key);
    return %( error => phrase('issuers.issuers-key-is-not-a-public-key', :$name, why => $!.message) ) without $pub;
    return %( error => phrase('issuers.not-a-reference-kind', :$ref-kind) )
        unless $ref-kind eq '' || $ref-kind ~~ /^ <[\w.-]>+ $/;
    return %( error => phrase('issuers.a-revoked-key-is-not-trusted-again', key-id => key-id($pub)) )
        if is-revoked($home, $name, key-id($pub));
    return %( error => phrase('issuers.not-a-time', :$valid-until) )
        unless $valid-until eq '' || valid-time($valid-until);
    my @p = @places.map({ $_ eq 'any' ?? 'any' !! .IO.absolute.Str }).unique;
    return %( error => phrase('issuers.say-where-its-work-may-join') )
        if $ref-kind ne '' && !@p;
    my @i = issuers($home);
    my %was = @i.first(*<name> eq $name) // %();
    my %rec =
        name             => $name,
        keys             => [ active-key($key, key-id($pub), $valid-until), ],
        state            => 'active',
        by               => $by,
        at               => now-to-the-second(),
        requireSignature => $require,
        terrain          => %(
            refKind => $ref-kind,
            places  => @p.Array,
        );
    save($home, (|@i.grep(*<name> ne $name), %rec));
    %( issuer => %rec, |(%was ?? (was => %was) !! ()) );
}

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

#| A key added (a rotation: the old one keeps verifying until revoked) or
#| revoked (it verifies nothing again).  Each is a person's word, or an
#| integration acting on it; a key an issuer merely publishes is trusted
#| for nothing.
sub issuer-key(IO::Path $home, Str $name,
               Str :$add = '', Str :$revoke = '', Str :$accept = '', Str :$valid-until = '' --> Hash) is export {
    my @i = issuers($home);
    my $k = @i.first(*<name> eq $name, :k) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    my @keys = @(@i[$k]<keys> // []).map(*.Hash);
    my @offers = @(@i[$k]<offers> // []).map(*.Hash);
    my @newly-revoked;
    return %( error => phrase('issuers.not-a-time', :$valid-until) )
        unless $valid-until eq '' || valid-time($valid-until);
    my $add-key = $add;
    my $until = $valid-until;
    if $accept ne '' {
        # a key the issuer's own trusted key endorsed: the person's yes trusts it
        my %o = @offers.first(*<keyId> eq $accept) // return %(
            error => phrase('issuers.issuer-offers-no-such-key', :$name, :$accept)
        );
        $add-key = %o<key>;
        $until = %o<validUntil> // '' if $until eq '';
    }
    if $add-key ne '' {
        my $pub = try parse-public-key($add-key);
        return %( error => phrase('issuers.that-is-not-a-public-key', why => $!.message) ) without $pub;
        my $id = key-id($pub);
        return %( error => phrase('issuers.a-revoked-key-is-not-trusted-again', key-id => $id) )
            if is-revoked($home, $name, $id);
        @keys.push(active-key($add-key, $id, $until)) unless @keys.first(*<keyId> eq $id);
        @offers = @offers.grep(*<keyId> ne $id);
    }
    if $revoke ne '' {
        my $j = @keys.first(*<keyId> eq $revoke, :k) // return %( error => phrase('issuers.issuer-has-no-such-key',
            :$name, :$revoke) );
        @keys[$j] = %( |@keys[$j], state => 'revoked', at => now-to-the-second() );
        @newly-revoked.push(%(
            issuer => $name,
            keyId  => $revoke,
            at     => now-to-the-second(),
            by     => phrase('issuers.revoked-by-a-person'),
        )) unless is-revoked($home, $name, $revoke);
    }
    @i[$k] = %(
        |@i[$k],
        keys   => @keys.Array,
        offers => @offers.Array,
        at     => now-to-the-second(),
    );
    save($home, @i, :add-revoked(@newly-revoked));
    %( issuer => @i[$k] );
}

#| One reading of an issuer's key document against the keys held here.
#| A document can take trust away on its own word; it can only offer to
#| add it, and only under a key that is trusted now.
my class KeyReading {
    has IO::Path $.home;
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
        my %h = @!keys.first(*<keyId> eq $id) // return Nil;
        try parse-public-key(%h<key>);
    }
    method !is-trusted-now(Str $id) {
        my %h = @!keys.first(*<keyId> eq $id) // return False;
        %h<state> ne 'revoked' && !is-revoked($!home, $!name, $id);
    }

    #| Whether one of the signatures is by a key that may sign this, and holds.
    method !is-signed-by-any(@sigs, Blob $msg, &may) {
        so @sigs.first(-> %g {
            (%g<algorithm> // 'ed25519') eq 'ed25519' && may(%g<keyId> // '') && self!holds(%g, $msg)
        });
    }
    method !holds(%g, Blob $msg) {
        my $pub = self!held-key(%g<keyId>);
        my $v = try base64-decode((%g<value> // '').Str);
        $pub.defined && $v.defined && so try verify($pub, $msg, $v);
    }

    method !revoke(Str $id, %evidence) {
        my $j = @!keys.first(*<keyId> eq $id, :k);
        @!keys[$j] = %( |@!keys[$j], state => 'revoked', at => now-to-the-second() ) with $j;
        return if is-revoked($!home, $!name, $id) || @!newly.first(*<keyId> eq $id);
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
        for @statements -> %r {
            self!take-revocation(%r);
        }
    }
    method !take-revocation(%r) {
        return unless (%r<protocol> // '') eq REVOCATION-PROTOCOL && (%r<issuer> // '') eq $!name;
        my $id = (%r<keyId> // '').Str;
        return unless @!keys.first(*<keyId> eq $id);
        my $msg = revocation-message($!name, $id, (%r<revokedAt> // '').Str);
        # the key revokes itself, or a key trusted now revokes it
        my &may-revoke = -> $by { $by eq $id || self!is-trusted-now($by) };
        unless self!is-signed-by-any(@(%r<signatures> // []), $msg, &may-revoke) {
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
        for @listed -> %d {
            self!take-listed-key(%d);
        }
    }
    method !take-listed-key(%d) {
        my $id = (%d<keyId> // '').Str;
        my $j = @!keys.first(*<keyId> eq $id, :k);
        unless $j.defined {
            @!appears.push($id) unless is-revoked($!home, $!name, $id)
                || @!offers.first(*<keyId> eq $id)
                || (%d<state> // '') eq 'revoked';
            return;
        }
        if (%d<state> // '') eq 'revoked' {
            self!revoke($id, %( by => phrase('issuers.revoked-by-the-issuers-key-list') ));
            return;
        }
        self!end-sooner($j, $id, (%d<validUntil> // '').Str);
    }
    method !end-sooner(Int $j, Str $id, Str $u) {
        return unless $u ne '' && valid-time($u);
        return unless !@!keys[$j]<validUntil> || DateTime.new($u) < DateTime.new(@!keys[$j]<validUntil>);
        @!keys[$j] = %( |@!keys[$j], validUntil => $u );
        @!shortened.push($id);
    }

    #| A new key endorsed by one trusted now is offered to the person; it
    #| verifies nothing until they accept it.
    method take-endorsements(@endorsements) {
        for @endorsements -> %e {
            self!take-endorsement(%e);
        }
    }
    method !take-endorsement(%e) {
        return unless (%e<protocol> // '') eq ENDORSEMENT-PROTOCOL && (%e<issuer> // '') eq $!name;
        my $pub = try parse-public-key((%e<newPublicKey> // '').Str);
        return without $pub;
        my $id = key-id($pub);
        return unless $id eq (%e<newKeyId> // '');
        return if @!keys.first(*<keyId> eq $id)
            || is-revoked($!home, $!name, $id)
            || @!offers.first(*<keyId> eq $id);
        my %by = self!endorser(%e, $id);
        unless %by { @!unverified.push(phrase('issuers.endorsement-that-did-not-verify', :$id)); return }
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
    #| The signature on an endorsement that is by a key trusted now and holds.
    method !endorser(%e, Str $id --> Hash) {
        my $msg = endorsement-message($!name, $id, %e<newPublicKey>,
            (%e<endorsedAt> // '').Str, (%e<validUntil> // '').Str);
        my &trusted = -> $by { self!is-trusted-now($by) };
        @(%e<signatures> // []).first(-> %g {
            self!is-trusted-now(%g<keyId> // '') && self!is-signed-by-any([%g,], $msg, &trusted)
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
    my @i = issuers($home);
    my $k = @i.first(*<name> eq $name, :k) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    my $whose = %doc<issuer> // phrase('issuers.not-that-issuers-key-document.nobody');
    return %( error => phrase('issuers.not-that-issuers-key-document', :$whose, :$name) )
        unless (%doc<issuer> // '') eq $name;
    my $reading = KeyReading.new(
        :$home,
        :$name,
        keys   => @(@i[$k]<keys> // []).map(*.Hash),
        offers => @(@i[$k]<offers> // []).map(*.Hash),
    );
    $reading.take-revocations(@(%doc<revocations> // []));
    $reading.take-the-key-list(@(%doc<keys> // []));
    $reading.take-endorsements(@(%doc<endorsements> // []));
    @i[$k] = %(
        |@i[$k],
        keys      => $reading.keys.Array,
        offers    => $reading.offers.Array,
        refreshed => now-to-the-second(),
    );
    save($home, @i, :add-revoked($reading.newly));
    %(
        issuer     => @i[$k],
        revoked    => $reading.revoked,
        offered    => $reading.offered,
        appears    => $reading.appears,
        shortened  => $reading.shortened,
        unverified => $reading.unverified,
    );
}

sub forget-issuer(IO::Path $home, Str $name --> Hash) is export {
    my @i = issuers($home);
    my %was = @i.first(*<name> eq $name) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    save($home, @i.grep(*<name> ne $name));
    %( forgotten => %was );
}

sub set-issuer-state(IO::Path $home, Str $name, Str $state --> Hash) is export {
    return %( error => phrase('issuers.an-issuer-is-one-of', states => ISSUER-STATES.join(' or ')) )
        unless $state eq any(ISSUER-STATES);
    my @i = issuers($home);
    my $k = @i.first(*<name> eq $name, :k) // return %( error => phrase('issuers.no-issuer-called', :$name) );
    @i[$k] = %( |@i[$k], :$state, at => now-to-the-second() );
    save($home, @i);
    %( issuer => @i[$k] );
}

#| Who signed a package, if an issuer trusted here did: the issuer's
#| record, or why not.  The message is rebuilt from the package's own
#| issuer and the digest 321 computed (packageDigest, its canonical form
#| as issued); the signature names only its protocol, key and value.
#| `refuse` marks a signature that was checked and failed: the package is
#| then refused, never run as if unsigned.  An issuer not trusted, or
#| suspended, only means the package is told nothing.
sub signed-by(IO::Path $home, Str $digest, %sig, %wp --> Hash) is export {
    my $said = ((%wp<issuer> // {})<id> // '').Str;
    my %i = issuer($home, $said);
    return %( why => phrase('issuers.issued-by-one-not-trusted-here', :$said) )
        unless %i;
    return %( why => phrase('issuers.issuer-is-suspended-here', :$said) ) unless %i<state> eq 'active';
    unless (%sig<protocol> // '') eq SIGNATURE-PROTOCOL {
        return %(why => phrase('issuers.signature-is-not-in-the-form', protocol => SIGNATURE-PROTOCOL),
            refuse => True);
    }
    return %( why => phrase('issuers.its-signature-is-not-ed25519'), refuse => True )
        unless (%sig<algorithm> // '') eq 'ed25519';
    my %k = @(%i<keys> // []).first({ .<keyId> eq (%sig<keyId> // '') }) // return %(
        why    => phrase('issuers.signed-with-a-key-not-trusted-here', key-id => %sig<keyId> // '?', :$said),
        refuse => True,
    );
    if %k<state> eq 'revoked' || is-revoked($home, $said, %k<keyId>) {
        return %(why => phrase('issuers.signed-with-a-revoked-key', key-id => %k<keyId>),
            refuse => True);
    }
    return %(
        why    => phrase('issuers.signed-with-a-key-whose-life-ended',
            key-id => %k<keyId>, valid-until => %k<validUntil>, :$said),
        refuse => True,
    ) if %k<validUntil> && DateTime.now > DateTime.new(%k<validUntil>);
    my $value = try base64-decode((%sig<value> // '').Str);
    return %( why => phrase('issuers.its-signature-value-is-not-base64'), refuse => True ) without $value;
    my $ok = try verify(parse-public-key(%k<key>), signed-message($said, $digest), $value);
    return %( why => phrase('issuers.its-signature-does-not-hold-for', :$said), refuse => True ) unless $ok;
    %( issuer => %i, keyId => %k<keyId> );
}

#| Whether an issuer trusted here wants every package naming it signed:
#| then one with no signature, or one that does not hold, is refused.
sub requires-signature(IO::Path $home, %wp --> Bool) is export {
    my %i = issuer($home, ((%wp<issuer> // {})<id> // '').Str);
    so %i && %i<requireSignature>;
}

#| Whether a trusted issuer's work may join the Terrain of a place.
sub may-join(%issuer, Str $place --> Bool) is export {
    return False unless (%issuer<terrain><refKind> // '') ne '' && %issuer<state> eq 'active';
    my @p = @(%issuer<terrain><places> // []);
    so @p.first({ $_ eq 'any' || $place.IO.absolute.Str eq $_ || $place.IO.absolute.Str.starts-with("$_/") });
}
