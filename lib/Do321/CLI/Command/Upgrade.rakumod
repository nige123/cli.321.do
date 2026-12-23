# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Upgrade;

#| `321 upgrade` and `321 completion`.

use Data::Native;
use Do321::JSON;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::CLI::Complete;
use Do321::CLI::Upgrade;
use Do321::CLI::Env;
use Do321::CLI::Learnt;
use Do321::CLI::Commands;
use Do321::CLI::Command::Upgrade::Words;
use Do321::Words;

#| What `321 upgrade` says, in the form that was asked for: a screen,
#| a record or a document, and a failure on stderr.
my class UpgradeBeingAnswered {
    has Env $.env;
    has Global $.g;
    has Bool $.json;

    method failed(Str $m, Str $advice, Str $cmd --> Int) {
        $!env.stderr.say("321 upgrade: $m");
        $!env.stderr.say(next-text($advice, $cmd)) if not $!g.brief and not $!json;
        EXIT-FAILED;
    }

    #| Nothing to replace: where this 321 stands beside the latest, or the one asked for.
    method say-where-it-stands(Str $sub, Str $want, Bool $ahead, %inst --> Int) {
        my $w = $!env.stdout;
        if $!json {
            $w.say(encode-json(%(
                schema    => '321-upgrade/1',
                current   => VERSION,
                latest    => $want,
                available => $ahead,
                upgraded  => False,
            )));
            return 0;
        }
        if $!g.brief { $w.say(brief-line($ahead ?? 'available' !! 'latest', VERSION, $want)); return 0 }
        my @l = header('upgrade' ~ ($sub eq 'check' ?? ' check' !! ''),
            $ahead ?? phrase('upgrade.command.the-release-is-out', :$want) !! phrase('upgrade.command.nothing-to-do'));
        @l.push: '';
        @l.append: row-lines('this is:',
            phrase('upgrade.command.this-version-at', version => VERSION, path => %inst<command>));
        @l.append: row-lines('latest:', self!what-the-latest-is($sub, $want, $ahead));
        @l.push: '';
        @l.push: $ahead ?? next-text(phrase('upgrade.command.put-it-where-this-one-is'), '321 upgrade')
                        !! this-is-the-latest(VERSION);
        learn-say($!env, @l);
        return 0;
    }

    #| What the screen says of the latest: the one asked for, or the latest beside this one.
    method !what-the-latest-is(Str $sub, Str $want, Bool $ahead --> Str) {
        return phrase('upgrade.command.not-looked-up-you-asked-for', :$want) if $sub eq 'to';
        return phrase('upgrade.command.the-latest-is-newer', :$want) if $ahead;
        return phrase('upgrade.command.the-latest-is-behind-this', :$want) if newer(VERSION, $want);
        phrase('upgrade.command.the-latest-is-this', :$want);
    }

    #| Where a release cannot replace this 321, it says so and gives the exit code; nothing where it can.
    method cannot-replace-it(%inst --> Int) {
        return self.failed(
            phrase('upgrade.command.built-in-its-own-repository', file => %inst<file>),
            phrase('upgrade.command.bring-the-repository-up-to-date'),
            'git pull',
        ) if %inst<kind> eq 'checkout';
        return self.failed(
            phrase('upgrade.command.it-runs-from-source'),
            phrase('upgrade.command.bring-the-source-up-to-date'),
            'git pull',
        ) if %inst<kind> eq 'source';
        return self.failed(
            phrase('upgrade.command.windows-cannot-replace-itself'),
            phrase('upgrade.command.the-releases-have-it'),
            RELEASES ~ '/latest',
        ) if $*DISTRO.is-win;
        Int;
    }

    #| Fetch it, check it and put it in place, with a line while it fetches; then say what is where.
    method replace-it(Str $want, %inst --> Int) {
        my $says-it-is-fetching = $!env.interactive && !$!g.brief && !$!json;
        $!env.stderr.print(phrase('upgrade.command.fetching-the-release', :$want) ~ "\r") if $says-it-is-fetching;
        # held as an item: a refusal leaves the try with nothing, which no hash can be made of
        my $u = try upgrade-to($want, VERSION, %inst);
        my $problem = $! ?? $!.message !! '';
        $!env.stderr.print("\e[2K\r") if $says-it-is-fetching;
        return self.failed($problem, phrase('upgrade.command.this-one-is-as-it-was'), '321 version') if $problem ne '';
        self!say-it-was-replaced($want, %$u);
    }

    method !say-it-was-replaced(Str $want, %u --> Int) {
        my $w = $!env.stdout;
        if $!json {
            $w.say(encode-json(%(
                schema    => '321-upgrade/1',
                current   => VERSION,
                latest    => $want,
                available => False,
                upgraded  => True,
                path      => %u<path>,
                file      => %u<file>,
                kept      => %u<kept>,
                sha256    => %u<sha256>,
            )));
            return 0;
        }
        if $!g.brief { $w.say(brief-line('upgraded', VERSION, $want, %u<path>, %u<kept>)); return 0 }
        my @l = header('upgrade', phrase('upgrade.command.from-this-version-to', version => VERSION, :$want)), '';
        @l.append: row-lines('now:', phrase('upgrade.command.this-version-at', version => $want, path => %u<path>));
        @l.append: row-lines('kept:', phrase('upgrade.command.this-version-at', version => VERSION, path => %u<kept>));
        @l.append: row-lines('checked:', phrase('upgrade.command.the-file-is-the-one-published', :$want));
        @l.append: row-lines('not checked:', phrase('upgrade.command.who-built-it-is-not-checked'));
        @l.append: row-lines('runs:', phrase('upgrade.command.runs-in-flight-go-on'));
        @l.push: '';
        @l.push: you-are-on($want);
        @l.push: next-text(phrase('upgrade.command.to-go-back'), "321 upgrade to {VERSION}");
        learn-say($!env, @l);
        0;
    }
}

#| `321 upgrade`: the latest released 321, put where this one is.  Only
#| when a person types it; `check` only looks.  The file is compared
#| with the sha256 its release publishes and run once to say which 321
#| it is before anything here changes, and the one replaced is kept.
sub cmd-upgrade(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $sub = @a ?? @a[0] !! 'now';
    return usage-error($env, 'upgrade',
        phrase('upgrade.command.not-a-form-of-upgrade', word => $sub),
    ) unless $sub eq 'now' | 'check' | 'to';
    my $names-one-version = @a.elems == 2 && version-word(@a[1]);
    return usage-error($env, 'upgrade', phrase('upgrade.command.say-which-version'))
        if $sub eq 'to' and not $names-one-version;
    return usage-error($env, 'upgrade', phrase('upgrade.command.no-more-words-after', word => $sub))
        if $sub ne 'to' and @a > 1;
    my $up = UpgradeBeingAnswered.new(:$env, :$g, :$json);
    my $want = $sub eq 'to' ?? @a[1].subst(/^ 'v'/, '') !! (try latest-version());
    return $up.failed(
        $!.message,
        phrase('upgrade.command.try-again-when-the-releases-can-be-reached'),
        '321 upgrade check',
    ) without $want;
    my $ahead = newer($want, VERSION);
    my %inst = installed();
    my $nothing-to-replace = $sub eq 'check' || ($sub eq 'now' && !$ahead) || ($sub eq 'to' && $want eq VERSION);
    return $up.say-where-it-stands($sub, $want, $ahead, %inst) if $nothing-to-replace;
    with $up.cannot-replace-it(%inst) { return $_ }
    $up.replace-it($want, %inst);
}

#| `321 completion bash|zsh|fish` writes the script a shell sources;
#| `321 completion words -- <typed...>` is the seam that script calls on
#| every TAB.  Both read the one registry that dispatch and help read, so
#| no shell holds a list of its own and none can drift.  Completing
#| nothing runs, loads no package and asks for no authority
#| (loading-executes-nothing.cli.321.do): it reads trust.json and each
#| package's agent.json, and writes nothing anywhere.
sub cmd-completion(Env $env, Global $g, @args --> Int) is export {
    return usage-error($env, 'completion', phrase('upgrade.command.say-which-shell')) unless @args;
    my $what = @args[0];
    if $what eq 'words' {
        my @typed = @args[1 .. *];
        @typed.shift if @typed and @typed[0] eq '--';
        my $trust = $env.trust-path ne ''
            ?? $env.trust-path.IO
            !! home-of($env).add('trust.json');
        $env.stdout.say($_) for candidates(@typed, :$trust);
        return 0;
    }
    return usage-error($env, 'completion', phrase('upgrade.command.no-completion-for', shell => $what))
        unless so($what eq 'bash' | 'zsh' | 'fish');
    $env.stdout.print(script($what));
    0;
}
