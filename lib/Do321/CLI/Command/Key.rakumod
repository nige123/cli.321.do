# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Key;

#| `321 key` and `321 version`.

use Do321::JSON;
use Do321::Trust::Keys;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::CLI::Env;

my sub say-a-new-key(Env $env, IO::Path $home, %pub --> Int) {
    my $w = $env.stdout;
    $w.say(header('key new', "{%pub<keyId>} made"));
    $w.say('');
    $w.say($_) for flat row-lines('key:', key-path($home).Str), row-lines('public key:', %pub<publicKey>.Str);
    $w.say('');
    $w.say('Receipts from this 321 are signed with it from now on. '
        ~ 'A signature says a receipt is as it was issued; it never says the work is right.');
    $w.say('');
    $w.say(next-text('pin the public key where receipts are checked; this shows it again', '321 key'));
    0;
}

my sub say-there-is-no-key(Env $env, Global $g, IO::Path $home --> Int) {
    my $w = $env.stdout;
    if $g.json-out { $w.say(encode-json(%())); return 0 }
    return 0 if $g.brief;
    $w.say(header('key', 'none yet'));
    $w.say('');
    $w.say($_) for flat row-lines('key:', "none at {key-path($home)}"),
                        row-lines('receipts:', 'unsigned until there is one');
    $w.say('');
    $w.say(next-text('make one', '321 key new'));
    0;
}

my sub say-the-key(Env $env, IO::Path $home, %pub --> Int) {
    my $w = $env.stdout;
    $w.say(header('key', %pub<keyId>.Str));
    $w.say('');
    $w.say($_) for flat row-lines('key:', key-path($home).Str),
                        row-lines('public key:', %pub<publicKey>.Str),
                        row-lines('receipts:', 'signed with it');
    $w.say('');
    $w.say('A signature says a receipt is as it was issued; it never says the work is right.');
    0;
}

my sub key-new(Env $env, Global $g, IO::Path $home --> Int) {
    my %pub = (try new-key($home)) // %();
    if $! { $env.stderr.say("321 key: {$!.message}"); return EXIT-FAILED }
    if $g.json-out { $env.stdout.say(encode-json(%pub)); return 0 }
    if $g.brief { $env.stdout.say(brief-line(%pub<keyId>, %pub<publicKey>, key-path($home))); return 0 }
    say-a-new-key($env, $home, %pub);
}

my sub key-show(Env $env, Global $g, IO::Path $home --> Int) {
    my $k = try load-key($home);
    if $! { $env.stderr.say("321 key: {$!.message}"); return EXIT-FAILED }
    return say-there-is-no-key($env, $g, $home) without $k;
    my $w = $env.stdout;
    my %pub = public-part(%$k);
    if $g.json-out { $w.say(encode-json(%pub)); return 0 }
    if $g.brief { $w.say(brief-line(%pub<keyId>, %pub<publicKey>, key-path($home))); return 0 }
    say-the-key($env, $home, %pub);
}

#| The runtime's signing key: show it, or make one.  With a key under the
#| home every receipt this 321 writes is signed over its digest; the
#| public half is what an issuer pins to check them.
sub cmd-key(Env $env, Global $g, @args --> Int) is export {
    my $home = home-of($env);
    my $sub = @args ?? @args[0] !! 'show';
    given $sub {
        when 'new'  { key-new($env, $g, $home) }
        when 'show' { key-show($env, $g, $home) }
        default { usage-error($env, 'key', "there is no 'key $sub'") }
    }
}

#| `321 version`: which 321 this is, as words or, with --json, a
#| document that also says what this runtime understands of a package
#| beyond its first form.  An issuer reads that before it sends such a
#| package: a runtime that does not know a part would leave it out.
sub cmd-version(Env $env, Global $g --> Int) is export {
    my %document =
        schema      => '321.version.v1',
        version     => VERSION,
        understands => [ |PACKAGE-PARTS-UNDERSTOOD ];
    $env.stdout.say($g.json-out ?? encode-json(%document) !! "321 {VERSION}");
    0;
}
