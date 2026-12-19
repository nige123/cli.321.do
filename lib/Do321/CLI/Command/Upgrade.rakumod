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

#| What `321 upgrade` says, in the form that was asked for: a screen,
#| a record or a document, and a failure on stderr.
my class UpgradeBeingAnswered {
    has Env $.env;
    has Global $.g;
    has Bool $.json;

    method failed(Str $m, Str $advice, Str $cmd --> Int) {
        $!env.stderr.say("321 upgrade: $m");
        $!env.stderr.say(next-text($advice, $cmd)) unless $!g.brief || $!json;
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
        my @l = header('upgrade' ~ ($sub eq 'check' ?? ' check' !! ''), $ahead ?? "$want is out" !! "nothing to do");
        @l.push: '';
        @l.append: row-lines('this is:', "321 {VERSION}, at {%inst<command>}");
        @l.append: row-lines('latest:', self!what-the-latest-is($sub, $want, $ahead));
        @l.push: '';
        @l.push: $ahead ?? next-text('put it where this one is; this one is kept beside it', '321 upgrade')
                        !! "{glyph('yes')} 321 {VERSION} is the latest: nothing to do.";
        learn-say($!env, @l);
        return 0;
    }

    #| What the screen says of the latest: the one asked for, or the latest beside this one.
    method !what-the-latest-is(Str $sub, Str $want, Bool $ahead --> Str) {
        return "not looked up: you asked for {$want}, which this is" if $sub eq 'to';
        return "321 $want" if $ahead;
        return "321 $want, which this is ahead of" if newer(VERSION, $want);
        "321 $want, which this is";
    }

    #| Where a release cannot replace this 321, it says so and gives the exit code; nothing where it can.
    method cannot-replace-it(%inst --> Int) {
        return self.failed(
            "this 321 is built in its own repository ({%inst<file>}), so a release does not replace it",
            'bring the repository up to date and build it there',
            'git pull',
        ) if %inst<kind> eq 'checkout';
        return self.failed(
            'this 321 runs from source, so there is no file for a release to replace',
            'bring the source up to date',
            'git pull',
        ) if %inst<kind> eq 'source';
        return self.failed(
            'on Windows a running program cannot be replaced by itself: '
                ~ 'download the new file and put it in place of this one',
            'the releases have it',
            RELEASES ~ '/latest',
        ) if $*DISTRO.is-win;
        Int;
    }

    #| Fetch it, check it and put it in place, with a line while it fetches; then say what is where.
    method replace-it(Str $want, %inst --> Int) {
        $!env.stderr.print("fetching 321 $want ...\r") if $!env.interactive && !$!g.brief && !$!json;
        # held as an item: a refusal leaves the try with nothing, which no hash can be made of
        my $u = try upgrade-to($want, VERSION, %inst);
        my $problem = $! ?? $!.message !! '';
        $!env.stderr.print("\e[2K\r") if $!env.interactive && !$!g.brief && !$!json;
        return self.failed($problem, 'this 321 is as it was', '321 version') if $problem ne '';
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
        my @l = header('upgrade', "{VERSION} to $want"), '';
        @l.append: row-lines('now:', "321 $want, at {%u<path>}");
        @l.append: row-lines('kept:', "321 {VERSION}, at {%u<kept>}");
        @l.append: row-lines('checked:',
            "the file is the one release $want published (sha256), and it answers as 321 $want");
        @l.append: row-lines('not checked:', 'who built it: the sha256 comes from the same place as the file');
        @l.append: row-lines('runs:', 'any in flight go on as they are; the next one starts on the new 321');
        @l.push: '';
        @l.push: "{glyph('yes')} You are on 321 $want.";
        @l.push: next-text('to go back', "321 upgrade to {VERSION}");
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
        "it is 321 upgrade, 321 upgrade check or 321 upgrade to VERSION, not '$sub'",
    ) unless $sub eq 'now' | 'check' | 'to';
    return usage-error($env, 'upgrade', 'say which version: 321 upgrade to 0.9.0')
        if $sub eq 'to' && !(@a.elems == 2 && version-word(@a[1]));
    return usage-error($env, 'upgrade', "it takes no more words after '$sub'") if $sub ne 'to' && @a > 1;
    my $up = UpgradeBeingAnswered.new(:$env, :$g, :$json);
    my $want = $sub eq 'to' ?? @a[1].subst(/^ 'v'/, '') !! (try latest-version());
    return $up.failed(
        $!.message,
        'this 321 goes on working; try again when the releases can be reached',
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
    return usage-error($env, 'completion', 'say which shell: bash, zsh or fish') unless @args;
    my $what = @args[0];
    if $what eq 'words' {
        my @typed = @args[1 .. *];
        @typed.shift if @typed && @typed[0] eq '--';
        my $trust = $env.trust-path ne ''
            ?? $env.trust-path.IO
            !! home-of($env).add('trust.json');
        $env.stdout.say($_) for candidates(@typed, :$trust);
        return 0;
    }
    return usage-error($env, 'completion', "there is no completion for '$what'; it is bash, zsh or fish")
        unless so($what eq 'bash' | 'zsh' | 'fish');
    $env.stdout.print(script($what));
    0;
}
