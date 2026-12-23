# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Issuers;

#| `321 issuers`: the work systems whose packages this 321 takes, and their keys.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Run::Dir;
use Do321::Operations;
use Do321::Trust::Issuers;
use Do321::CLI::Command::Operations::Answer;
use Do321::CLI::Command::Issuers::Words;
use Do321::Words;

#| `321 issuers`: the work systems a person trusts, once, to bring their
#| signed work into this machine's Terrain.  Trust grants nothing to run.
sub issuers-command($env, @args, Bool :$json = False, Bool :$brief = False,
                    IO::Path :$home = home-dir() --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! 'list';
    unless $sub eq any(<list trust refresh key forget suspend resume>) {
        return $o.fail('issuers',
            phrase('issuers.command.not-an-issuers-command',
                word => $sub), phrase('operations.command.see-what-each-does'), '321 help issuers');
    }
    given $sub {
        when 'list'    { list-issuers($o, $home) }
        when 'trust'   { trust-an-issuer($o, $home, @a) }
        when 'key'     { change-issuer-key($o, $home, @a) }
        when 'refresh' { refresh-an-issuer($o, $home, @a) }
        default        { forget-suspend-or-resume($o, $home, $sub, @a) }
    }
}

#| The ids of the keys an issuer's work is verified with today.
my sub live-keys(%i --> Str) { @(%i<keys> // []).grep(*<state> eq 'active').map(*<keyId>).join(' ') }

my sub list-issuers(Out $o, IO::Path $home --> Int) {
    my @i = issuers($home);
    if $o.json { $o.doc(%( schema => SCHEMA-ISSUERS, issuers => @i.Array )); return 0 }
    if $o.brief { $o.say(issuer-record($_)) for @i; return 0 }
    $o.say(header('issuers', phrase('issuers.command.how-many-are-trusted', n => @i.elems)), '');
    return say-no-issuer-yet($o) unless @i;
    $o.say(|issuer-lines($_)) for @i;
    $o.say('', next-text(phrase('issuers.command.stop-one-and-keep-it'), '321 issuers suspend NAME'));
    0;
}

#| One issuer as a brief record: its name, state, live keys, and where its
#| work may join.
my sub issuer-record(%i) {
    brief-line(%i<name>, %i<state>, live-keys(%i), %i<terrain><refKind> // '', @(%i<terrain><places> // []).join(' '));
}

my sub say-no-issuer-yet(Out $o --> Int) {
    $o.say(|phrases('issuers.command.what-trusting-an-issuer-does'), '',
           next-text(phrase('issuers.command.trust-one'),
               '321 issuers trust NAME --key BASE64 --link-kind KIND --place DIR'));
    0;
}

#| One issuer on the list: its state and keys, then what is revoked, what
#| it offers, and where its work may join.
my sub issuer-lines(%i --> List) {
    my @places = @(%i<terrain><places> // []);
    my $where  = @places.map({ $_ eq 'any' ?? phrase('issuers.command.any-repository') !! $_ }).join(', ');
    my @k = @(%i<keys> // []);
    my $mark = %i<state> eq 'active' ?? glyph('yes') !! '◫';
    my $keys = phrase('issuers.command.its-live-keys',
        n => @k.grep(*<state> eq 'active').elems, key-ids => live-keys(%i));
    my $required = %i<requireSignature> ?? phrase('issuers.command.signatures-required') !! '';
    my @l = phrase('issuers.command.an-issuer-on-the-list',
        :$mark, name => %i<name>, keys => $keys ~ $required,
        state => %i<state>, since => %i<at>);
    @l.push(phrase('issuers.command.a-key-of-its-revoked', key-id => $_<keyId>, at => $_<at>))
        for @k.grep(*<state> eq 'revoked');
    for @(%i<offers> // []) {
        @l.push(phrase('issuers.command.a-key-it-offers',
            key-id => $_<keyId>, endorsed-by => $_<endorsedBy>,
            issuer => %i<name>));
    }
    @l.push((%i<terrain><refKind> // '') ne ''
        ?? phrase('issuers.command.where-its-work-joins', ref-kind => %i<terrain><refKind>, :$where)
        !! phrase('issuers.command.trusted-for-signatures-only'));
    @l.List;
}

my sub trust-an-issuer(Out $o, IO::Path $home, @a --> Int) {
    my $key = take-opt(@a, '--key') // '';
    my $kind = take-opt(@a, '--link-kind') // '';
    my $until = take-opt(@a, '--valid-until') // '';
    my $require = so @a.first('--require-signature');
    my @rest = @a.grep(* ne '--require-signature');
    my @places = take-every(@rest, '--place');
    my $name = @rest[0] // '';
    my $example = '321 issuers trust 123.do --key BASE64 --link-kind track --place .';
    if $name eq '' or $key eq '' {
        return $o.fail('issuers trust',
            phrase('issuers.command.say-the-issuer-and-its-key'), phrase('operations.command.for-example'),
            $example);
    }
    my %r = trust-issuer($home, $name, $key,
        ref-kind    => $kind,
        :@places,
        by          => %*ENV<USER> // '',
        :$require,
        valid-until => $until,
    );
    return $o.fail('issuers trust', %r<error>, phrase('operations.command.for-example'), $example) if %r<error>;
    my $kid = %r<issuer><keys>[0]<keyId>;
    if $o.brief or $o.json { $o.say(brief-line($name, 'active', $kid)); return 0 }
    my $refused = $require ?? phrase('issuers.command.unsigned-work-is-refused') !! '';
    my $joins = $kind ne ''
        ?? phrase('issuers.command.its-work-keeps-an-operation', :$name, :$kind)
        !! phrase('issuers.command.its-signatures-are-checked');
    my @after = $kind ne '' ?? (phrase('issuers.command.joined-after-that'),) !! ();
    $o.say(header('issuers trust', $name), '',
        trusted-by-key($kid, $refused) ~ $joins,
        |@after,
        |(%r<was> ?? ('', phrase('issuers.command.it-was-trusted-before')) !! ()), '',
        next-text(phrase('issuers.command.see-what-work-it-brought-in'), '321 operations links'));
    0;
}

my sub change-issuer-key(Out $o, IO::Path $home, @a --> Int) {
    my $add = take-opt(@a, '--add') // '';
    my $revoke = take-opt(@a, '--revoke') // '';
    my $accept = take-opt(@a, '--accept') // '';
    my $until = take-opt(@a, '--valid-until') // '';
    my $name = @a[0] // '';
    my $changes-no-key = $add eq '' && $revoke eq '' && $accept eq '';
    if $name eq '' or $changes-no-key {
        return $o.fail('issuers key',
            phrase('issuers.command.say-the-issuer-and-the-key-change'), phrase('operations.command.for-example'),
            '321 issuers key api.123.do --revoke 0123456789abcdef');
    }
    my %r = issuer-key($home, $name, :$add, :$revoke, :$accept, :valid-until($until));
    return $o.fail('issuers key', %r<error>, phrase('issuers.command.see-the-issuers-trusted-here'), '321 issuers')
        if %r<error>;
    my $what = $revoke ne '' ?? 'revoked' !! $accept ne '' ?? 'accepted' !! 'added';
    if $o.brief or $o.json { $o.say(brief-line($name, $what)); return 0 }
    my $done = $what eq 'revoked'
        ?? phrase('issuers.command.the-key-is-revoked', key-id => $revoke)
        !! phrase(($what eq 'accepted')
            ?? 'issuers.command.the-key-now-verifies.accepted'
            !! 'issuers.command.the-key-now-verifies.not-accepted');
    $o.say(header('issuers key', $name), '', glyph('yes') ~ ' ' ~ $done, '');
    0;
}

my sub refresh-an-issuer(Out $o, IO::Path $home, @a --> Int) {
    my $from = take-opt(@a, '--from') // '';
    my $name = @a[0] // '';
    if $name eq '' or $from eq '' {
        return $o.fail('issuers refresh',
            phrase('issuers.command.say-the-issuer-and-its-key-document'), phrase('operations.command.for-example'),
            '321 issuers refresh api.123.do --from keys.json');
    }
    my $text = $from eq '-' ?? $*IN.slurp !! ($from.IO.f ?? $from.IO.slurp !! '');
    my $doc = try parse-json($text);
    return $o.fail('issuers refresh', phrase('issuers.command.it-is-not-a-key-document', :$from))
        unless $doc ~~ Associative;
    my %r = refresh-issuer($home, $name, %$doc);
    return $o.fail('issuers refresh', %r<error>, phrase('issuers.command.see-the-issuers-trusted-here'), '321 issuers')
        if %r<error>;
    if $o.json {
        $o.doc(%(
            schema     => '321-issuers-refresh/1',
            issuer     => $name,
            revoked    => %r<revoked>,
            offered    => %r<offered>,
            appears    => %r<appears>,
            shortened  => %r<shortened>,
            unverified => %r<unverified>,
        ));
        return 0;
    }
    if $o.brief { $o.say(|refresh-records(%r)); return 0 }
    $o.say(|refresh-lines($name, %r));
    0;
}

my sub refresh-records(%r --> List) {
    ( |@(%r<revoked>).map({ brief-line('revoked', $_) }),
      |@(%r<offered>).map({ brief-line('offered', $_) }),
      |@(%r<appears>).map({ brief-line('appears', $_) }) );
}

#| What an issuer's key document changed here, a line a key, and the one
#| thing to do about it.
my sub refresh-lines(Str $name, %r --> List) {
    my @l = header('issuers refresh', $name), '';
    @l.push(phrase('issuers.command.a-key-revoked-by-its-issuer', key-id => $_)) for @(%r<revoked>);
    @l.push(phrase('issuers.command.a-key-offered-and-endorsed', key-id => $_)) for @(%r<offered>);
    @l.push(phrase('issuers.command.a-key-appears-unendorsed', key-id => $_, issuer => $name)) for @(%r<appears>);
    @l.push(phrase('issuers.command.a-key-now-ends-sooner', key-id => $_, issuer => $name)) for @(%r<shortened>);
    @l.push(phrase('issuers.command.its-signatures-did-not-hold', what => $_)) for @(%r<unverified>);
    my $has-news = %r<revoked> || %r<offered> || %r<appears> || %r<unverified>;
    @l.push(the-keys-are-up-to-date()) unless $has-news;
    @l.push('');
    @l.push(%r<offered> ?? next-text(phrase('issuers.command.trust-the-key-it-offers'),
        "321 issuers key $name --accept {%r<offered>[0]}")
                        !! next-text(phrase('issuers.command.see-the-issuers-trusted-here'), '321 issuers'));
    @l.List;
}

my sub forget-suspend-or-resume(Out $o, IO::Path $home, Str $sub, @a --> Int) {
    my $name = @a[0] // return $o.fail("issuers $sub",
        phrase('issuers.command.say-the-issuer'), phrase('operations.command.for-example'), "321 issuers $sub 123.do");
    my %r = $sub eq 'forget'
        ?? forget-issuer($home, $name)
        !! set-issuer-state($home, $name, $sub eq 'suspend' ?? 'suspended' !! 'active');
    return $o.fail("issuers $sub", %r<error>, phrase('issuers.command.see-the-issuers-trusted-here'), '321 issuers')
        if %r<error>;
    if $o.brief or $o.json { $o.say(brief-line($name, $sub)); return 0 }
    $o.say(header("issuers $sub", $name), '', glyph('yes') ~ ' ' ~ what-the-issuer-does-now($sub), '');
    0;
}

#| What an issuer forgotten, suspended or resumed does from now on.
my sub what-the-issuer-does-now(Str $sub --> Str) {
    given $sub {
        when 'forget'  { phrase('issuers.command.now-forgotten') }
        when 'suspend' { phrase('issuers.command.issuer-now-suspended') }
        default        { phrase('issuers.command.issuer-now-resumed') }
    }
}
