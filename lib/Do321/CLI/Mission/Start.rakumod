# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Start;

#| start and restart: a run that outlives the terminal is started, or an
#| ended run's request is run again, and what was started is said.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Run::Dir;
use Do321::Run::Host;
use Do321::Run::Host::HostOfARun;
use Do321::Harness::Names;
use Do321::Run::Words;
use Do321::CLI::Mission::Asked;
use Do321::CLI::Mission::Saying;
use Do321::CLI::Mission::Words;
use Do321::Words;

constant EXIT-OK       = 0;
constant EXIT-USAGE    = 64;
constant EXIT-INTERNAL = 70;
my constant $ME = '321';

sub cmd-start(AskedOfMissionControl $asked, @args --> Int) is export {
    my %w = parse-run-words('start', @args);
    with %w<error> { return usage($_) }
    $asked.json ||= so %w<json>;
    $asked.brief ||= so %w<brief>;
    return usage(phrase('mission.json-and-brief-are-two-forms')) if $asked.wants-two-forms;
    dress(False) if $asked.wants-a-record;
    my $ws = %w<workspace> ne '' ?? %w<workspace> !! $asked.workspace;
    my $harness = %w<harness> ne '' ?? %w<harness> !! $asked.harness;
    my ($r, $err) = launch-what-was-asked(%w, $asked, $ws, $harness);
    with $err { note "$ME: $err"; return $r.defined ?? EXIT-INTERNAL !! 5 }
    say-started($asked, $r, 'start');
}

#| A package something else issued is hosted as it stands; an agent and a
#| request are built into one here.  Gives the run and what went wrong.
my sub launch-what-was-asked(%w, AskedOfMissionControl $asked, $ws, $harness) {
    if %w<package> ne '' {
        return launch-package(%w<package>.IO,
            workspace => $ws,
            continue  => %w<continue>,
            follows   => %w<follows>,
            signature => (%w<signature> // ''),
            :$harness,
        );
    }
    launch-run(%w<agent>, %w<words>,
        workspace => $ws,
        via       => '321 start',
        :$harness,
        isolate   => (%w<isolate> || $asked.isolate),
        with      => @(%w<with> // []).List,
        grant     => @(%w<grant> // []).List,
        step      => (%w<step> || $asked.step // ''),
        recall    => @(%w<recall> // []).List,
        lease     => @(%w<lease> // []).List,
        schema    => (%w<schema> // ''),
    );
}

sub say-started(AskedOfMissionControl $asked, RunDir $r, Str $word --> Int) {
    if $asked.json {
        say encode-json(%(
            runId => $r.id,
            dir   => $r.dir.Str,
            phase => 'starting',
        ));
        return EXIT-OK;
    }
    if $asked.brief { say record-line($r.id, 'starting', $r.dir.Str); return EXIT-OK }
    my %run = $r.run;
    say title($word, "{%run<agent><displayName>} {$r.short}, {%run<agent><byline>}");
    say '';
    .say for row-lines('asked:', %run<request>);
    if %run<continues> ~~ Associative {
        .say for row-lines('again of:', phrase('mission.again-of-the-run', run-id => %run<continues><runId>));
    }
    .say for row-lines('run:', phrase('mission.keeps-going-when-you-leave', id => $r.id));
    my $asked = (%run<harness> // {})<requested> // '';
    my $harness = $asked ne '' ?? harness-name($asked) !! phrase('mission.the-first-harness-able');
    .say for row-lines('harness:', $harness);
    say-where-it-works(%run);
    # said from the same evidence its host waits on
    my @behind = ahead-of($r);
    if @behind {
        .say for row-lines('waits:', phrase('mission.it-waits-its-turn', reason => queue-reason($r, @behind)));
        .say for row-lines('', phrase('mission.resume-starts-it-now', short => $r.short));
    }
    say '';
    say next-text(phrase('mission.watch-it-steer-it-or-stop-it'), "$ME attach {$r.short}");
    EXIT-OK;
}

#| Where the run works: a worktree of its own, or the workspace as it stands.
my sub say-where-it-works(%run) {
    my %iso = (%run<isolation> // {}).Hash;
    unless %iso {
        .say for row-lines('workspace:', the-workspace-as-it-stands(%run<workspace>));
        return;
    }
    .say
        for row-lines('workspace:',
            phrase('mission.a-worktree-of-its-own',
                of => %iso<of>, base => %iso<base>.substr(0, 7),
                path => %iso<path>));
    .say for row-lines('', phrase('mission.uncommitted-changes-are-not-in-it'));
}


#| A new run of an ended run's request.  It asks first on a terminal; in a
#| pipe it never asks, and --yes is the answer.
sub cmd-restart(AskedOfMissionControl $asked, @args --> Int) is export {
    my %w = parse-run-words('restart', @args);
    with %w<error> { return usage($_) }
    $asked.harness = %w<harness> if %w<harness> ne '';
    $asked.yes ||= so %w<yes>;
    my ($old, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    with restart-refusal($old) {
        note "$ME: {who-of($old)}: $_";
        note next-text(phrase('mission.stop-it-first'), "$ME stop {$old.short}");
        return EXIT-USAGE;
    }
    my $h = '';
    if $asked.harness ne '' {
        my ($name, $why) = check-harness($asked.harness);
        with $why { note "$ME: $why"; return EXIT-USAGE }
        $h = $name;
    }
    my @grant = @(%w<grant> // []);
    my @skill = @(%w<skill> // []);
    my $q = restart-question($old, :harness($h), :@grant, :@skill);
    unless $asked.yes {
        my $at-a-terminal = $*IN.t && $*OUT.t;
        return usage(phrase('mission.add-yes-to-start-it', question => $q))
            if $asked.wants-a-record or not $at-a-terminal;
        print phrase('mission.asked-yes-or-no', question => $q);
        my $a = $*IN.get // '';
        unless $a.trim.lc eq 'y' | 'yes' { say phrase('mission.nothing-was-started'); return EXIT-OK }
    }
    my ($r, $why) = restart-run($old, :via('321 restart'), :harness($h), :@grant, :@skill);
    with $why { note "$ME: $why"; return $r.defined ?? EXIT-INTERNAL !! 5 }
    say-started($asked, $r, 'restart');
}
