# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Harness;

#| `321 harness`.

use Do321::JSON;
use Do321::Protocol;
use Do321::Controller;
use Do321::Screen::Look;
use Do321::CLI::Env;
use Do321::CLI::Command::Mission;
use Do321::CLI::HarnessOptions;
use Do321::CLI::Command::Models;

#| A harness as `321 harness detect` shows it: whether it is here, whether
#| this project is wired into it, and what it can do at each control.
my sub harness-as-detected($a, Str $workspace --> Hash) {
    my $det = $a.detect;
    my %c = $a.controls;
    my $path = $a.wiring-path;
    %(
        harness    => $a.name,
        detected   => $det.available,
        version    => $det.version,
        reason     => $det.reason,
        wiring     => $path,
        configured => ($path ne '' && $workspace.IO.add($path).e),
        controls   => %( controls().map({ $_ => control-strength(%c, $_) }) ),
        headless   => %( controls().map({ $_ => control-strength($a.headless-controls, $_) }) ),
    );
}

#| One row for a harness; the controls it offers a controller are --verbose.
my sub say-a-detected-harness($w, $wide, %r, $verbose) {
    my $wiring = %r<wiring> eq '' ?? '' !! %r<configured> ?? "wired at {%r<wiring>}" !! "{%r<wiring>} (none yet)";
    my $detected = %r<detected> ?? "detected {%r<version>}" !! 'not detected';
    $w.say(sprintf('  %-*s  %-22s %s', $wide, %r<harness>, $detected, $wiring).trim-trailing);
    $w.say(sprintf('  %-*s  %s', $wide, '', %r<reason>)) if not %r<detected> and %r<reason> ne '';
    return unless $verbose;
    my @yes = controls().grep({ %r<controls>{$_} eq STRENGTH-ENFORCES });
    my @adv = controls().grep({ %r<controls>{$_} eq STRENGTH-ADVISES });
    my @no  = controls().grep({ %r<controls>{$_} eq STRENGTH-NONE });
    $w.say(sprintf('  %-*s    %-10s %s', $wide, '', 'enforces:', @yes.join(', ') || 'nothing'));
    $w.say(sprintf('  %-*s    %-10s %s', $wide, '', 'advises:', @adv.join(', '))) if @adv;
    $w.say(sprintf('  %-*s    %-10s %s', $wide, '', 'cannot:', @no.join(', '))) if @no;
}

my sub say-harness-detect(Env $env, Str $workspace, @records, $verbose --> Int) {
    my $w = $env.stdout;
    $w.say(header('harness detect', $workspace.IO.absolute.Str));
    $w.say('');
    # one row per harness: whether it is here, and whether this project
    # is wired into it; the controls it offers are --verbose
    my $wide = @records.map({ .<harness>.chars }).max // 10;
    say-a-detected-harness($w, $wide, $_, $verbose) for @records;
    $w.say('  no harness with controls is known to this 321') unless @records;
    $w.say('');
    my @here = @records.grep(*<detected>);
    $w.say(@here
        ?? next-text('see what the IZ4 here is held by, harness by harness', '321 iz4 status')
        !! next-text('install a harness 321 knows, then look again', '321 harness detect'));
    my $then-verbose = next-text('the controls each harness offers a controller', '321 harness detect --verbose');
    $w.say($then-verbose.subst(/^ 'next:'/, 'then:')) unless $verbose;
    0;
}

sub cmd-harness(Env $env, Global $g, @args --> Int) is export {
    return cmd-mission($env, $g, ['harnesses', |@args[1 .. *]]) if @args and @args[0] eq 'can';
    return cmd-harness-versions($env, $g, @args) if @args and @args[0] eq 'check' | 'pin' | 'rollback';
    return cmd-harness-recommend($env, $g, @args[1 .. *]) if @args and @args[0] eq 'recommend';
    return cmd-harness-notes($env, $g, @args[1 .. *]) if @args and @args[0] eq 'notes';
    return usage-error($env, 'harness detect', @args
        ?? "there is no 'harness {@args[0]}'"
        !! 'say what to do: detect, can, notes, recommend, check, pin or rollback'
    ) if !@args || @args[0] ne 'detect';
    my ($workspace, $, $json, $, $verbose) = try parse-harness-options($env, $g, @args[1 .. *], 'harness detect');
    if $! { return usage-error($env, 'harness detect', $!.message) }
    my @records = harness-adapters($env).map({ harness-as-detected($_, $workspace) });
    if $json {
        $env.stdout.say(encode-json-pretty(%(
            schema    => 'harness-detect.v1',
            workspace => $workspace.IO.absolute,
            harnesses => @records,
        )));
        return 0;
    }
    my $w = $env.stdout;
    if $g.brief {
        $w.say(brief-line(
            .<harness>,
            (.<detected> ?? 'detected' !! 'not detected'),
            .<version>,
            .<wiring>,
            (.<configured> ?? 'wired' !! 'not wired'),
        )) for @records;
        return 0;
    }
    say-harness-detect($env, $workspace, @records, $verbose);
}
