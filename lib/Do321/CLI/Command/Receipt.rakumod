unit module Do321::CLI::Command::Receipt;

#| `321 receipt`: show one, verify one.

use Do321::JSON;
use Do321::Trust::Keys;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::Run::Dir;
use Do321::Run::Evidence;
use Do321::CLI::Env;

#| A run's receipt as a person reads it: what was asked, what happened,
#| what ran it, what changed, what was checked and what was not, the
#| authority, the time and cost, the lessons, what was said since, the
#| signature.  --json is the evidence document; --brief a line a row.
sub receipt-show(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    return usage-error($env, 'receipt', 'which run? its id or the last three characters') unless @a == 1;
    my $home = home-of($env);
    my ($rd, $err) = find-run(@a[0], $home);
    without $rd {
        $env.stderr.say("321 receipt show: $err");
        $env.stderr.say(next-text('see your runs and their ids', '321 status'));
        return EXIT-USAGE;
    }
    default-registry($env.stderr);      # the harnesses' own names, as each adapter gives them
    my %e = run-evidence($rd, $home);
    if $json { $env.stdout.say(encode-json(%e)); return 0 }
    my @s = evidence-sections(%e);
    return say-the-evidence-as-records($env, @s) if $g.brief;
    say-the-evidence-as-a-screen($env, $rd, %e, @s);
}

#| The receipt for a tool: a line a row, under its section's title.
my sub say-the-evidence-as-records(Env $env, @s --> Int) {
    for @s -> %s { $env.stdout.say(brief-line(%s<title>, .[0], .[1])) for %s<rows>.list }
    0;
}

#| The receipt for a person: each section under its title, a row a line
#| with its mark, then the next step.
my sub say-the-evidence-as-a-screen(Env $env, $rd, %e, @s --> Int) {
    my $w = $env.stdout;
    my %r = %e<receipt>;
    my $how-it-ended = %r ?? ", {last-word((%r<status> // '').Str)}" !! ', not ended';
    $w.say(header('receipt show', "{$rd.short}" ~ $how-it-ended));
    for @s -> %s {
        $w.say('');
        $w.say(%s<title>.lc);
        for %s<rows>.list -> ($k, $t, $tone) { say-an-evidence-row($w, $k, $t, $tone) }
    }
    $w.say('');
    $w.say(%e<outcome>
        ?? next-text('the receipt as a file', "321 receipt verify {$rd.receipt-file}")
        !! next-text('say what came of it', "321 outcome {$rd.short} accepted"));
    0;
}

#| One row of a receipt's section: its mark, then the row, wrapped under it.
my sub say-an-evidence-row($w, $k, $t, $tone) {
    my @l = row-lines($k, $t);
    $w.say("  {mark-of-a-tone($tone)} " ~ @l[0]);
    $w.say("    " ~ $_) for @l[1 .. *];
}

#| The mark a row's tone is shown with: held, failed, waiting, or none.
my sub mark-of-a-tone($tone) {
    return glyph('yes')     if $tone eq 'ok';
    return glyph('no')      if $tone eq 'bad';
    return glyph('unknown') if $tone eq 'wait';
    ' ';
}

#| The words of `321 receipt verify`: the file, and the key it is to be
#| checked against when one was given; and, for a word it does not take,
#| what to say of it, so an option is never read as the file.
my sub receipt-verify-words(@rest --> List) {
    my ($file, $key) = (Str, Str);
    my $i = 0;
    while $i < @rest {
        given @rest[$i] {
            when '--key' { $i++; $key = @rest[$i] // Str }
            when /^ '--key=' (.*) $/ { $key = ~$0 }
            when .starts-with('-') && $_ ne '-' { return (Str, Str, not-a-verify-word($_)) }
            default { $file = $_ }
        }
        $i++;
    }
    ($file, $key, Str);
}

#| What is said of an option `receipt verify` does not take.
my sub not-a-verify-word($word --> Str) { "verify takes a receipt file and --key B64, not '$word'" }

#| This home's own public key, for a receipt given no other; undefined
#| when the home has none.
my sub public-key-of-this-home(Env $env --> Str) {
    my $k = try load-key(home-of($env));
    $k.defined ?? $k<publicKey> !! Str;
}

my sub say-a-receipt-verified(Env $env, Str $file, $r, Str $id --> Int) {
    my $w = $env.stdout;
    $w.say(header('receipt verify', $file));
    $w.say('');
    $w.say("{glyph('yes')} verified: the digest matches the content and the signature holds under key $id");
    $w.say('');
    $w.say($_) for flat row-lines('receipt:', $r<receiptId>.Str),
                        row-lines('package:', $r<packageId>.Str),
                        row-lines('key:', $id.Str);
    $w.say('');
    $w.say('That says the receipt is as it was issued; it never says the work is right.');
    0;
}

#| Check a receipt file: its digest against its content, and its signature
#| against a public key (--key <base64>, else this home's own).
my sub receipt-verify(Env $env, Global $g, @rest --> Int) {
    my ($file, $key, $not-taken) = receipt-verify-words(@rest);
    with $not-taken { return usage-error($env, 'receipt', $_) }
    without $file { return usage-error($env, 'receipt', 'which file?') }
    my $r = try parse-json($file.IO.slurp);
    if $! || $r !~~ Associative {
        $env.stderr.say("321 receipt verify: {$file} is not a receipt: {$!.message // 'not a JSON object'}");
        $env.stderr.say(next-text('the last runs are listed, each with its receipt, under', '321 status'));
        return EXIT-FAILED;
    }
    $key //= public-key-of-this-home($env);
    without $key {
        $env.stderr.say("321 receipt verify: no key to check against: give --key <base64>, or make this 321's own");
        $env.stderr.say(next-text('make one', '321 key new'));
        return EXIT-USAGE;
    }
    my $id = try verify-receipt(%$r, $key);
    if $! {
        $env.stderr.say("321 receipt verify: {$file}: {$!.message}");
        $env.stderr.say(next-text('check it against the key it was signed with', "321 receipt verify $file --key B64"));
        return EXIT-FAILED;
    }
    if $g.brief { $env.stdout.say(brief-line('verified', $r<receiptId>, $r<packageId>, $id)); return 0 }
    say-a-receipt-verified($env, $file, $r, $id);
}

#| `321 receipt show RUN` and `321 receipt verify FILE`.
sub cmd-receipt(Env $env, Global $g, @args --> Int) is export {
    my $sub = @args ?? @args[0] !! '';
    return receipt-show($env, $g, @args[1 .. *]) if $sub eq 'show';
    return usage-error($env, 'receipt', 'say what to do') if $sub eq '';
    return usage-error($env, 'receipt', "there is no 'receipt $sub'") unless $sub eq 'verify';
    receipt-verify($env, $g, @args[1 .. *]);
}
