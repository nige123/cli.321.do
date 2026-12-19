unit module Do321::CLI::Command::Packages;

#| `321 packages`.

use Do321::Protocol;
use Do321::Trust::Digest;
use Do321::Trust;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::CLI::Env;
use Do321::CLI::Command::Agents;

#| `321 packages builtin NAME`: a package 321 carries, written out; its path is the result.
my sub package-from-a-builtin(Env $env, Global $g, @args --> Int) {
    my $w = $env.stdout;
    my $dir = try materialise-builtin(@args[1], home-of($env));
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my ($m, $d) = try validate-package($dir);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    # The path is the result, and a tool (iz4's launcher among them)
    # reads this command's standard output as nothing but the path.
    # Into a pipe that is all it gets; the screen is for a terminal.
    if $g.brief || !pretty-on() { $w.say($dir.Str); return 0 }
    $w.say(header('packages builtin', @args[1]));
    $w.say('');
    $w.say($_) for flat row-lines('path:', $dir.Str), row-lines('package:', "{$m<id>} {$m<version>}");
    $w.say('');
    $w.say(next-text('run it by path, no trust file needed', "321 --package-dir $dir {@args[1]} <request...>"));
    return 0;
}

#| `321 packages validate DIR`: whether a directory is a package 321 would load.
my sub validate-a-package(Env $env, Global $g, @args --> Int) {
    my $w = $env.stdout;
    my ($m, $d) = try validate-package(@args[1].IO);
    if $! {
        # in pipeline mode a failure is one line on standard error and the exit code
        if $g.brief { $env.stderr.say("321 packages validate: {@args[1]}: {$!.message}"); return EXIT-FAILED }
        $w.say(header('packages validate', @args[1]));
        $w.say('');
        $w.say("{glyph('no')} invalid: {$!.message}");
        $w.say('');
        $w.say(next-text('fix what it names, then validate again', "321 packages validate {@args[1]}"));
        return EXIT-FAILED;
    }
    if $g.brief { $w.say(brief-line('valid', $m<id>, $m<version>, $d)); return 0 }
    $w.say(header('packages validate', @args[1]));
    $w.say('');
    $w.say("{glyph('yes')} valid: {$m<id>} {$m<version>}");
    $w.say('');
    $w.say($_) for flat row-lines('digest:', $d.Str);
    $w.say('');
    $w.say(next-text('pin it in the trust file so it can be asked by name', '321 help trust'));
    return 0;
}

#| `321 packages digest DIR [--write]`: the digest of a package's files.
my sub digest-a-package(Env $env, Global $g, @args --> Int) {
    my $w = $env.stdout;
    my ($d, $entries) = try compute(@args[1].IO);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    my $write = @args > 2 && @args[2] eq '--write';
    if $write {
        try write-digest-file(@args[1].IO, $d);
        if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    }
    if $g.brief { $w.say(brief-line($d, @$entries.elems, @args[1])); return 0 }
    $w.say(header('packages digest', @args[1]));
    $w.say('');
    my $files = many-of(@$entries.elems, 'file') ~ ($write ?? '; written to DIGEST' !! '');
    $w.say($_) for flat row-lines('digest:', $d.Str), row-lines('files:', $files);
    $w.say('');
    $w.say($write
        ?? next-text('validate the package', "321 packages validate {@args[1]}")
        !! next-text('write it into the package as its DIGEST file', "321 packages digest {@args[1]} --write"));
    return 0;
}

#| `321 packages show NAME`: a package the trust file names, as it loads.
my sub show-a-package(Env $env, Global $g, @args --> Int) {
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my $l = try load-resolved($cfg.resolve(@args[1]));
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-DENIED }
    my %m = $l.manifest;
    $env.stdout.say(header('packages show', "{%m<id>} {%m<version>}"));
    $env.stdout.say('');
    $env.stdout.say("digest:     {$l.digest}");
    $env.stdout.say("trust:      {$l.label}");
    my $licence = (%m<licence><spdx> ~ ' ' ~ %m<licence><url>).trim;
    $env.stdout.say("publisher:  {%m<publisher><domain>}   owner: {%m<owner><legalName>}   licence: $licence");
    $env.stdout.say("role:       {%m<identity><role>}");
    $env.stdout.say("requires:   {@(%m<capabilities><required> // []).join(', ')}");
    $env.stdout.say("optional:   {@(%m<capabilities><optional> // []).join(', ')}");
    $env.stdout.say("denied:     {@(%m<capabilities><denied> // []).join(', ')}");
    $env.stdout.say("enforce:    {@(%m<harness><requires> // []).join(', ')}");
    $env.stdout.say("placement:  {@(%m<placement><allowed> // []).join(', ')}");
    my @procs = @(%m<procedures> // []);
    $env.stdout.say("procedures: {@procs.map({ $_<name> }).join(', ')}") if @procs;
    $env.stdout.say('');
    $env.stdout.say(next-text('ask it', "321 {@args[1]} <request...>"));
    return 0;
}

sub cmd-packages(Env $env, Global $g, @args --> Int) is export {
    return usage-error($env, 'packages', @args ?? "'packages {@args.join(' ')}' needs more" !! 'say what to do')
        if @args < 2;
    given @args[0] {
        when 'builtin'  { return package-from-a-builtin($env, $g, @args) }
        when 'validate' { return validate-a-package($env, $g, @args) }
        when 'digest'   { return digest-a-package($env, $g, @args) }
        when 'show'     { return show-a-package($env, $g, @args) }
    }
    usage-error($env, 'packages', "there is no 'packages {@args[0]}'");
}
