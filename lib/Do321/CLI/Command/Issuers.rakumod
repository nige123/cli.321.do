unit module Do321::CLI::Command::Issuers;

#| `321 issuers`: the work systems whose packages this 321 takes, and their keys.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Run::Dir;
use Do321::Operations;
use Do321::Trust::Issuers;
use Do321::CLI::Command::Operations::Answer;

#| `321 issuers`: the work systems a person trusts, once, to bring their
#| signed work into this machine's Terrain.  Trust grants nothing to run.
sub issuers-command($env, @args, Bool :$json = False, Bool :$brief = False,
                    IO::Path :$home = home-dir() --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! 'list';
    return $o.fail('issuers', "it is list, trust, refresh, key, forget, suspend or resume, not '$sub'",
        'see what each does', '321 help issuers')
        unless $sub eq any(<list trust refresh key forget suspend resume>);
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
    $o.say(header('issuers', @i ?? many-of(@i.elems, 'issuer') !! 'none trusted'), '');
    return say-no-issuer-yet($o) unless @i;
    $o.say(|issuer-lines($_)) for @i;
    $o.say('', next-text('stop one bringing work in, keeping it', '321 issuers suspend NAME'));
    0;
}

#| One issuer as a brief record: its name, state, live keys, and where its
#| work may join.
my sub issuer-record(%i) {
    brief-line(%i<name>, %i<state>, live-keys(%i), %i<terrain><refKind> // '', @(%i<terrain><places> // []).join(' '));
}

my sub say-no-issuer-yet(Out $o --> Int) {
    $o.say('Work a system issues runs as issued, and joins no Terrain here unless a person links it. '
               ~ 'Trust an issuer once',
           'and its signed work keeps its own operations here, each reference to one, without asking again. '
               ~ 'It grants nothing.', '',
           next-text('trust one', '321 issuers trust NAME --key BASE64 --link-kind KIND --place DIR'));
    0;
}

#| One issuer on the list: its state and keys, then what is revoked, what
#| it offers, and where its work may join.
my sub issuer-lines(%i --> List) {
    my $where = @(%i<terrain><places> // []).map({ $_ eq 'any' ?? 'any repository' !! $_ }).join(', ');
    my @k = @(%i<keys> // []);
    my $mark = %i<state> eq 'active' ?? glyph('yes') !! '◫';
    my $keys = "{many-of(@k.grep(*<state> eq 'active').elems, 'key')} ({live-keys(%i)})";
    my $required = %i<requireSignature> ?? ', signatures required' !! '';
    my @l = "  $mark %i<name>  $keys$required  %i<state>, since %i<at>";
    @l.push("      key $_<keyId> revoked, $_<at>") for @k.grep(*<state> eq 'revoked');
    @l.push("      key $_<keyId> offered, endorsed by $_<endorsedBy>: 321 issuers key %i<name> --accept $_<keyId>")
        for @(%i<offers> // []);
    @l.push((%i<terrain><refKind> // '') ne ''
        ?? "      its %i<terrain><refKind> references join operations of their own in: $where"
        !! '      trusted for signatures only: its work joins no operation of itself');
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
    return $o.fail('issuers trust', 'say the issuer and its public key', 'for example', $example)
        if $name eq '' || $key eq '';
    my %r = trust-issuer($home, $name, $key,
        ref-kind    => $kind,
        :@places,
        by          => %*ENV<USER> // '',
        :$require,
        valid-until => $until,
    );
    return $o.fail('issuers trust', %r<error>, 'for example', $example) if %r<error>;
    my $kid = %r<issuer><keys>[0]<keyId>;
    if $o.brief || $o.json { $o.say(brief-line($name, 'active', $kid)); return 0 }
    my $refused = $require ?? '; work naming it that comes unsigned, or whose signature fails, is refused' !! '';
    my $joins = $kind ne ''
        ?? " Work $name signs, with a $kind reference, now keeps an operation of its own here, made the first time and"
        !! " Its signatures are checked; its work joins no operation of itself.";
    my @after = $kind ne ''
        ?? ('joined after that, told what earlier work on it found. Nothing else is joined, and it grants nothing.',)
        !! ();
    $o.say(header('issuers trust', $name), '',
        "{glyph('yes')} Trusted, by key {$kid}$refused." ~ $joins,
        |@after,
        |(%r<was> ?? ('', "It was trusted before; that trust, and its keys, are replaced.") !! ()), '',
        next-text('see what work it has brought in', '321 operations links'));
    0;
}

my sub change-issuer-key(Out $o, IO::Path $home, @a --> Int) {
    my $add = take-opt(@a, '--add') // '';
    my $revoke = take-opt(@a, '--revoke') // '';
    my $accept = take-opt(@a, '--accept') // '';
    my $until = take-opt(@a, '--valid-until') // '';
    my $name = @a[0] // '';
    return $o.fail('issuers key', 'say the issuer, and --add a key, --accept a key it offers, or --revoke a key id',
        'for example', '321 issuers key api.123.do --revoke 0123456789abcdef')
        if $name eq '' || ($add eq '' && $revoke eq '' && $accept eq '');
    my %r = issuer-key($home, $name, :$add, :$revoke, :$accept, :valid-until($until));
    return $o.fail('issuers key', %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
    my $what = $revoke ne '' ?? 'revoked' !! $accept ne '' ?? 'accepted' !! 'added';
    if $o.brief || $o.json { $o.say(brief-line($name, $what)); return 0 }
    my $done = $what eq 'revoked'
        ?? "Revoked. Work signed with key $revoke is refused from now on, and the key is never trusted again."
        !! ($what eq 'accepted' ?? 'Accepted. ' !! 'Added. ')
            ~ 'Work signed with it now joins as work signed with the others does; '
            ~ 'the others keep verifying until revoked.';
    $o.say(header('issuers key', $name), '', glyph('yes') ~ ' ' ~ $done, '');
    0;
}

my sub refresh-an-issuer(Out $o, IO::Path $home, @a --> Int) {
    my $from = take-opt(@a, '--from') // '';
    my $name = @a[0] // '';
    return $o.fail('issuers refresh', "say the issuer, and --from the file of its key document (or - to read it)",
        'for example', '321 issuers refresh api.123.do --from keys.json')
        if $name eq '' || $from eq '';
    my $text = $from eq '-' ?? $*IN.slurp !! ($from.IO.f ?? $from.IO.slurp !! '');
    my $doc = try parse-json($text);
    return $o.fail('issuers refresh', "$from is not a key document") unless $doc ~~ Associative;
    my %r = refresh-issuer($home, $name, %$doc);
    return $o.fail('issuers refresh', %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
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
    @l.push("  ✕ key $_ revoked: work signed with it is refused from now on") for @(%r<revoked>);
    @l.push("  ? key $_ is offered, endorsed by a key you trust: nothing signed with it joins until you accept it")
        for @(%r<offered>);
    @l.push("  ? key $_ appears, not endorsed: compare its fingerprint with what $name shows you before adding it")
        for @(%r<appears>);
    @l.push("  · key $_ now ends sooner, as $name says") for @(%r<shortened>);
    @l.push("  ? {$_}: its signatures did not hold, and nothing came of it") for @(%r<unverified>);
    @l.push("{glyph('yes')} Up to date: no key revoked, offered or new.")
        unless %r<revoked> || %r<offered> || %r<appears> || %r<unverified>;
    @l.push('');
    @l.push(%r<offered> ?? next-text('trust the key it offers', "321 issuers key $name --accept {%r<offered>[0]}")
                        !! next-text('see the issuers trusted here', '321 issuers'));
    @l.List;
}

my sub forget-suspend-or-resume(Out $o, IO::Path $home, Str $sub, @a --> Int) {
    my $name = @a[0] // return $o.fail("issuers $sub", 'say the issuer', 'for example', "321 issuers $sub 123.do");
    my %r = $sub eq 'forget'
        ?? forget-issuer($home, $name)
        !! set-issuer-state($home, $name, $sub eq 'suspend' ?? 'suspended' !! 'active');
    return $o.fail("issuers $sub", %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
    if $o.brief || $o.json { $o.say(brief-line($name, $sub)); return 0 }
    $o.say(header("issuers $sub", $name), '', glyph('yes') ~ ' ' ~ what-the-issuer-does-now($sub), '');
    0;
}

#| What an issuer forgotten, suspended or resumed does from now on.
my sub what-the-issuer-does-now(Str $sub --> Str) {
    given $sub {
        when 'forget'  {
            'Forgotten. Its work runs as issued and joins nothing here of itself. '
                ~ 'The operations it made, and their reports, stay.'
        }
        when 'suspend' { 'Suspended. Its work joins nothing here until you resume it; the trust is kept.' }
        default        { 'Resumed. Its signed work joins its operations here again.' }
    }
}
