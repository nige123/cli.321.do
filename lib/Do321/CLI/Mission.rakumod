# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission;

#| The words of Mission Control: open the screen, start a run that
#| outlives the terminal, stop one, attach to one.  Each prints in the
#| family's shape (title first, a handful of rows, one next step) and
#| degrades to plain records in a pipe (--brief, --json).  None of them
#| ever prompts: a question with no terminal to answer it is a usage
#| error that names the flag.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Run::Host;
use Do321::Run::Host::Stopping;
use Do321::Run::Host::HostOfARun;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Run::Words;
use Do321::Orchestrate;
use Do321::CLI::Mission::Words;
use Do321::Words;

constant EXIT-OK      = 0;
constant EXIT-STOPPED = 3;
constant EXIT-USAGE   = 64;
constant EXIT-INTERNAL = 70;

my $ME = '321';

# The pipe forms, kept here so this entry stands on the 321 it ships with.
#| DO_321_BRIEF=1: records, as --brief asks for them.
sub records-asked(--> Bool) { (%*ENV<DO_321_BRIEF> // '') eq '1' }
#| One record: fields joined by tabs, none carrying a tab or a newline.
sub record-line(*@fields --> Str) { @fields.map({ .Str.subst(/<[\t\n]>/, ' ', :g) }).join("\t") }
#| One live line, rewritten in place, and its wiping.
sub say-live($w, Str $text) { $w.print("\r\e[2K" ~ $text); $w.flush }
sub wipe-line($w) { $w.print("\r\e[2K"); $w.flush }

sub title(Str $what, Str $summary = '' --> Str) {
    $summary eq '' ?? "{icon()} $ME $what" !! "{icon()} $ME $what: $summary";
}

sub usage(Str $line --> Int) {
    note "$ME: $line";
    note next-text(phrase('mission.see-what-mission-control-can-do'), "$ME help tui");
    EXIT-USAGE;
}

#| Whether the full screen may open: a person at a terminal on both ends,
#| who did not ask for a record (--json, --brief, DO_321_BRIEF=1) and
#| whose terminal can draw one (not TERM=dumb).  NO_COLOR is about colour
#| and does not stop it.
sub screen-allowed(@args --> Bool) is export {
    return False unless screen-supported();
    return False if @args.first('--json' | '--brief' | '--plain').defined;
    return False if records-asked();
    return False if (%*ENV<TERM> // '') eq 'dumb' || (%*ENV<TERM> // '') eq '';
    $*IN.t && $*OUT.t;
}

sub help-text(--> Str) {
    my @l = title('help', phrase('mission.runs-that-outlive-the-terminal')), '',
        |phrases('mission.the-help-lines'),
        '',
        next-text(phrase('mission.start-one-and-watch-it'), phrase('mission.a-run-to-try'));
    @l.join("\n") ~ "\n";
}

#| The options that take the next argument as their value, and what is
#| said when there is none.
my %needs-a-value =
    '--trust'     => phrase('mission.trust-needs-a-file'),
    '--workspace' => phrase('mission.workspace-needs-a-directory'),
    '--harness'   => phrase('mission.harness-needs-a-name'),
    '--step'      => phrase('mission.step-needs-a-step');

#| The options before the word, into %o; the word and what follows it, onto @rest.  Gives what is wrong
#| with an option, or nothing.
sub read-the-options(%o, @args, @rest --> Str) {
    my $i = 0;
    while $i < @args {
        my $a = @args[$i];
        return %needs-a-value{$a} if %needs-a-value{$a}:exists && $i + 1 >= @args;
        given $a {
            when '--brief'     { %o<brief> = True }
            when '--json'      { %o<json> = True }
            when '--plain'     { }
            when '--force'     { %o<force> = True }
            when '--yes'       { %o<yes> = True }
            when '--trust'     { %o<trust> = @args[++$i] }
            when '--workspace' { %o<workspace> = @args[++$i] }
            when '--harness'   { %o<harness> = @args[++$i] }
            when '--isolate'   { %o<isolate> = True }
            when '--step'      { %o<step> = @args[++$i] }
            default            { @rest.append(@args[$i .. *]); last }
        }
        $i++;
    }
    Str;
}

#| The forms a pipe asks for may also follow the command word; a run
#| word's own options are its own (Do321::Run::Words), and a request or a
#| steer is never searched for options at all
sub take-the-pipe-forms-after-the-word(%o, @rest) {
    return unless @rest && @rest[0] ne 'start' | 'steer';
    my @r = @rest[0];
    for @rest[1 .. *] -> $a {
        given $a {
            when '--brief' { %o<brief> = True }
            when '--json'  { %o<json> = True }
            when '--plain' { }
            default        { @r.push($a) }
        }
    }
    @rest = @r;
}

#| The screen itself, read now that a person has asked for it: every other
#| word of Mission Control answers without it.
sub open-the-screen(Str :$focus = '', Bool :$welcome = False, Bool :$demo = False, Str :$story = '', Str :$hal = '' --> Int) {
    require Do321::Deck <&run-deck>;
    run-deck(:$focus, :$welcome, :$demo, :$story, :$hal);
}

#| Whether the demo has a story of that word.  The demo is read only
#| when one is asked for by name.
sub the-demo-tells(Str $story --> Bool) {
    require Do321::Deck::Demo <&story-named>;
    story-named($story).defined;
}

#| Whether the words after 'tui' are a whole form of it: none, 'welcome',
#| or 'demo' with at most the word of a story after it, or 'demo hal'
#| and the words Hal goes out on.
sub is-a-form-of-tui(@rest --> Bool) {
    given @rest[1] // '' {
        when ''        { True }
        when 'welcome' { @rest == 2 }
        when 'demo'    { @rest <= 3 || @rest[2] eq 'hal' }
        default        { False }
    }
}

#| The words Hal goes out on in 'tui demo hal <request...>', or none.
sub words-for-hal(@rest --> Str) {
    return '' unless @rest > 3 && @rest[1] eq 'demo' && @rest[2] eq 'hal';
    @rest[3 .. *].join(' ');
}

#| No word: the screen on a terminal, the runs for a program that asks for records, else the help.
sub mc-with-no-word(%o, @argv --> Int) {
    return open-the-screen() if screen-allowed(@argv);
    # a program asking for records gets the runs, not a screen of help
    return cmd-runs(%o) if %o<json> || %o<brief>;
    print help-text();
    return EXIT-USAGE;
}

#| The screen, or in a pipe the screen's rows as records; '321 tui
#| welcome' plays the welcome first, and '321 tui demo' plays a made-up
#| day's work: the story for today, or the one named after it.  '321 tui
#| demo hal <request...>' sends Hal out on those words as it opens.
sub cmd-tui(%o, @rest, @argv --> Int) {
    return usage(phrase('mission.not-a-form-of-tui', word => @rest[1 .. *].join(' '))) unless is-a-form-of-tui(@rest);
    my $welcome = (@rest[1] // '') eq 'welcome';
    my $demo = (@rest[1] // '') eq 'demo';
    my $hal = words-for-hal(@rest);
    my $story = $demo && !$hal ?? (@rest[2] // '') !! '';
    return usage(phrase('mission.not-a-story-of-the-demo', word => $story)) if $story && !the-demo-tells($story);
    return cmd-runs(%o) if %o<json> || %o<brief>;
    return usage(phrase('mission.the-screen-runs-on-linux-for-now')) unless screen-supported();
    return open-the-screen(:$welcome, :$demo, :$story, :$hal) if screen-allowed(@argv);
    usage(phrase('mission.the-screen-needs-a-terminal'));
}

#| Run Mission Control's command line; returns the exit code.
sub mc-main(@argv --> Int) is export {
    my %o =
        brief     => records-asked(),
        json      => False,
        trust     => '',
        workspace => '',
        force     => False,
        yes       => False,
        harness   => '',
        isolate   => False;
    my @rest;
    with read-the-options(%o, @argv, @rest) { return usage($_) }
    take-the-pipe-forms-after-the-word(%o, @rest);
    return usage(phrase('mission.json-and-brief-are-two-forms')) if %o<json> && %o<brief>;
    dress(False) if %o<json> || %o<brief>;
    %*ENV<DO_321_TRUST> = %o<trust>.IO.absolute if %o<trust> ne '';

    return mc-with-no-word(%o, @argv) unless @rest;
    return usage(phrase('mission.hosted-runs-are-on-linux-for-now'))
        if @rest[0] eq 'start' | 'restart' | 'host' && !screen-supported();
    given @rest[0] {
        when 'help' | '-h' | '--help' { print help-text(); return EXIT-OK }
        when 'tui'    { return cmd-tui(%o, @rest, @argv) }
        when 'host'   {
            return @rest == 2 ?? host-main(@rest[1]) !! usage(phrase('mission.host-takes-one-run-directory'))
        }
        when 'start'  { return cmd-start(%o, @rest[1 .. *]) }
        when 'stop'   { return cmd-stop(%o, @rest[1 .. *]) }
        when 'attach' { return cmd-attach(%o, @rest[1 .. *]) }
        when 'runs'   { return cmd-runs(%o) }
        when 'restart' { return cmd-restart(%o, @rest[1 .. *]) }
        when 'hold'   { return cmd-control(%o, 'hold', @rest[1 .. *]) }
        when 'resume' { return cmd-control(%o, 'resume', @rest[1 .. *]) }
        when 'steer'  { return cmd-control(%o, 'steer', @rest[1 .. *]) }
        when 'harnesses' { return cmd-harnesses(%o) }
        when 'orchestrate'   { return cmd-orchestrate(%o, @rest[1], @rest[2 .. *]) }
        when 'orchestration' { return cmd-orchestration(%o, @rest[1 .. *]) }
    }
    usage(phrase('mission.not-a-mission-control-word', word => @rest[0]));
}

# ---------------------------------------------------------------- start

sub cmd-start(%o, @args --> Int) {
    my %w = parse-run-words('start', @args);
    with %w<error> { return usage($_) }
    %o<json> ||= %w<json>;
    %o<brief> ||= %w<brief>;
    return usage(phrase('mission.json-and-brief-are-two-forms')) if %o<json> && %o<brief>;
    dress(False) if %o<json> || %o<brief>;
    my $ws = %w<workspace> ne '' ?? %w<workspace> !! %o<workspace>;
    my $harness = %w<harness> ne '' ?? %w<harness> !! %o<harness>;
    my ($r, $err) = launch-what-was-asked(%w, %o, $ws, $harness);
    with $err { note "$ME: $err"; return $r.defined ?? EXIT-INTERNAL !! 5 }
    say-started(%o, $r, 'start');
}

#| A package something else issued is hosted as it stands; an agent and a
#| request are built into one here.  Gives the run and what went wrong.
my sub launch-what-was-asked(%w, %o, $ws, $harness) {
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
        isolate   => (%w<isolate> || %o<isolate>),
        with      => @(%w<with> // []).List,
        grant     => @(%w<grant> // []).List,
        step      => (%w<step> || %o<step> // ''),
        recall    => @(%w<recall> // []).List,
        lease     => @(%w<lease> // []).List,
        schema    => (%w<schema> // ''),
    );
}

sub say-started(%o, RunDir $r, Str $word --> Int) {
    if %o<json> {
        say encode-json(%(
            runId => $r.id,
            dir   => $r.dir.Str,
            phase => 'starting',
        ));
        return EXIT-OK;
    }
    if %o<brief> { say record-line($r.id, 'starting', $r.dir.Str); return EXIT-OK }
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

# ---------------------------------------------------------------- restart

#| A new run of an ended run's request.  It asks first on a terminal; in a
#| pipe it never asks, and --yes is the answer.
sub cmd-restart(%o, @args --> Int) {
    my %w = parse-run-words('restart', @args);
    with %w<error> { return usage($_) }
    %o<harness> = %w<harness> if %w<harness> ne '';
    %o<yes> ||= %w<yes>;
    my ($old, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    with restart-refusal($old) {
        note "$ME: {who-of($old)}: $_";
        note next-text(phrase('mission.stop-it-first'), "$ME stop {$old.short}");
        return EXIT-USAGE;
    }
    my $h = '';
    if %o<harness> ne '' {
        my ($name, $why) = check-harness(%o<harness>);
        with $why { note "$ME: $why"; return EXIT-USAGE }
        $h = $name;
    }
    my @grant = @(%w<grant> // []);
    my @skill = @(%w<skill> // []);
    my $q = restart-question($old, :harness($h), :@grant, :@skill);
    unless %o<yes> {
        return usage(phrase('mission.add-yes-to-start-it', question => $q))
            unless $*IN.t && $*OUT.t && !%o<json> && !%o<brief>;
        print phrase('mission.asked-yes-or-no', question => $q);
        my $a = $*IN.get // '';
        unless $a.trim.lc eq 'y' | 'yes' { say phrase('mission.nothing-was-started'); return EXIT-OK }
    }
    my ($r, $why) = restart-run($old, :via('321 restart'), :harness($h), :@grant, :@skill);
    with $why { note "$ME: $why"; return $r.defined ?? EXIT-INTERNAL !! 5 }
    say-started(%o, $r, 'restart');
}

# ---------------------------------------------------------------- stop

sub cmd-stop(%o, @args --> Int) {
    my %w = parse-run-words('stop', @args);
    with %w<error> { return usage($_) }
    %o<force> ||= %w<force>;
    my ($r, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    my $who = who-of($r);
    return stop-by-force(%o, $r) if %o<force>;
    my ($id, $why) = request-stop($r, :reason(phrase('mission.stopped-with-the-stop-word')), :client($ME));
    with $why {
        say-result(%o, $r, 'unchanged', $why);
        return $why.starts-with('it is lost') ?? EXIT-LOST !! EXIT-OK;
    }
    wait-for-it-to-stop(%o, $r, $id);
}

#| Stop it without its host: signal what is still running of it, and say what came of that.
sub stop-by-force(%o, RunDir $r --> Int) {
    my %f = force-stop($r);
    unless %f<done> { say-result(%o, $r, 'unchanged', %f<why>); return EXIT-OK }
    my $n = @(%f<signalled> // []).elems;
    my $what = %f<receipt>
        ?? phrase('mission.it-had-written-its-receipt')
        !! phrase('mission.recorded-as-lost');
    my $signalled = phrase('mission.processes-signalled', :$n);
    say-result(%o, $r, 'stopped by force', "$signalled; $what", :signalled(%f<signalled>));
    return EXIT-STOPPED;
}

#| What came of it, from the run's own log: acknowledged within five
#| seconds, ended within forty.  A screen never says stopped before
#| the run does.
sub wait-for-it-to-stop(%o, RunDir $r, Str $id --> Int) {
    my $tail = EventTail.new(:path($r.events-file));
    my $state = RunState.new;
    my $acked = False;
    my $t0 = now;
    my $live = pretty-on() && !%o<brief> && !%o<json>;
    loop {
        $acked = True if fold-the-new-events($tail, $state, $id);
        # confirmed only when the host has swept what was below it and gone
        last if ($r.receipt-file.e || $r.ended-file.e) && !$r.live-file.e;
        with a-stop-that-is-taking-too-long(%o, $r, $acked, now - $t0, $live) { return $_ }
        my $stop = $acked ?? phrase('mission.stop-acknowledged') !! phrase('mission.stop-requested');
        say-live($*OUT, the-stop-so-far($stop)) if $live;
        sleep 0.2;
    }
    wipe-line($*OUT) if $live;
    my %l = liveness($r);
    say-result(%o, $r, %l<outcome> // 'ended', ($r.receipt<summary> // %l<why> // ''), :swept($state.swept));
    %l<outcome> eq 'stopped' ?? EXIT-STOPPED !! EXIT-OK;
}

#| Fold what the run has logged since the last look into its state.  True
#| when the run says in it that the stop directive $id was delivered.
my sub fold-the-new-events($tail, $state, Str $id --> Bool) {
    my $delivered = False;
    for $tail.poll -> %e {
        fold-event($state, %e);
        $delivered = True if %e<kind> eq 'directive_delivered' && (%e<payload><directiveId> // '') eq $id;
    }
    $delivered;
}

#| A stop nobody has answered in five seconds, or not finished in forty-five: says so, and gives the exit code.
#| Nothing, while it is still in time.
sub a-stop-that-is-taking-too-long(%o, RunDir $r, Bool $acked, $waited, Bool $live --> Int) {
    if !$acked && $waited > 5 {
        wipe-line($*OUT) if $live;
        say-result(%o, $r, 'unconfirmed', phrase('mission.no-answer-in-five-seconds'),
            :next("$ME stop {$r.short} --force"));
        return EXIT-LOST;
    }
    if $waited > 45 {
        wipe-line($*OUT) if $live;
        say-result(%o, $r, 'stop in progress', phrase('mission.not-finished-after-forty-five-seconds'),
            :next("$ME stop {$r.short} --force"));
        return EXIT-LOST;
    }
    Int;
}

sub who-of(RunDir $r --> Str) {
    my %run = $r.run;
    "{(%run<agent><displayName> // %run<agent><name> // 'run')} {$r.short}";
}

sub say-result(%o, RunDir $r, Str $word, Str $detail, :@signalled, :@swept, Str :$next, Str :$verb = 'stop') {
    if %o<json> {
        say encode-json(%(
            runId     => $r.id,
            result    => $word,
            detail    => $detail,
            signalled => @signalled,
            swept     => @swept,
        ));
        return;
    }
    if %o<brief> { say record-line($r.id, $word, $detail); return }
    say title($verb, who-of($r));
    say '';
    .say for row-lines('result:', $word);
    if $detail ne '' { .say for row-lines('detail:', $detail) }
    for @swept -> %p { .say for row-lines('swept:', "{%p<pid>} {%p<command>} ({%p<signal>})") }
    for @signalled -> %p { .say for row-lines('signalled:', "{%p<pid>} {%p<command>} ({%p<signal>})") }
    with $next { say ''; say next-text(phrase('mission.stop-it-without-its-host'), $next) }
}

# ---------------------------------------------------------------- attach

# ---------------------------------------------------------------- hold, resume, steer

#| Hold, resume or steer one run, and say whether it took it: the host
#| records each directive it hands the runtime, so 'delivered' is the
#| run's own word, never ours.
sub cmd-control(%o, Str $kind, @args --> Int) {
    my %w = parse-run-words($kind, @args);
    with %w<error> { return usage($_) }
    my ($r, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    my %l = liveness($r);
    unless %l<phase> eq 'running' | 'held' | 'starting' | 'queued' {
        say-result(%o, $r, 'unchanged', phrase((%l<phase> eq 'lost')
            ?? 'mission.it-is-gone-so-nothing-was-sent.lost'
            !! 'mission.it-is-gone-so-nothing-was-sent.not-lost'), :verb($kind));
        return %l<phase> eq 'lost' ?? EXIT-LOST !! EXIT-OK;
    }
    my $id = try send-directive($r,
        $kind, :text(%w<words>), :reason(phrase('mission.sent-with-the-word', :$kind)), :client($ME));
    if $! { note "$ME: {phrase('mission.it-was-not-sent', why => $!.message)}"; return EXIT-INTERNAL }
    # a run waiting its turn keeps what is said to it until it starts
    if %l<phase> eq 'queued' && $kind ne 'resume' {
        say-result(%o, $r, 'kept', phrase('mission.it-gets-this-when-it-starts'), :verb($kind));
        return EXIT-OK;
    }
    my $tail = EventTail.new(:path($r.events-file));
    my $t0 = now;
    my $word = '';
    until $word ne '' || now - $t0 > 5 {
        $word = its-word-on($id, $tail.poll);
        sleep 0.2 if $word eq '';
    }
    my $detail = $word eq '' ?? phrase('mission.not-taken-in-five-seconds')
              !! $word ne 'delivered' ?? ''
              !! $kind eq 'steer' ?? steer-note((%($r.run<harness> // {}))<requested> // '')
              !! $kind eq 'hold' ?? phrase('mission.its-step-ends-and-it-waits')
              !! %l<phase> eq 'queued' ?? phrase('mission.it-starts-ahead-of-its-turn')
              !! phrase('mission.it-carries-on-where-it-was-held');
    say-result(%o, $r, $word ne '' ?? $word !! 'sent', $detail, :verb($kind));
    $word.starts-with('refused') ?? EXIT-USAGE !! EXIT-OK;
}

#| What the run last said of directive $id among these events: 'delivered',
#| 'refused: why', or '' when they say nothing of it.
my sub its-word-on($id, @events --> Str) {
    my $word = '';
    for @events -> %e {
        next unless (%e<payload><directiveId> // '') eq $id;
        $word = 'delivered' if %e<kind> eq 'directive_delivered';
        $word = 'refused: ' ~ (%e<payload><reason> // '') if %e<kind> eq 'directive_refused';
    }
    $word;
}

sub cmd-attach(%o, @args --> Int) {
    my %w = parse-run-words('attach', @args);
    with %w<error> { return usage($_) }
    my ($r, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    my %l = liveness($r);
    # a lost run answers lost, with its basis, before anything else
    return say-where-it-stands(%o, $r, %l) if !screen-allowed(@*ARGS) || %o<brief> || %o<json>;
    open-the-screen(:focus($r.id));
}

#| In a pipe, the run's phase as one record; a lost run exits as lost.
my sub say-where-it-stands(%o, RunDir $r, %l --> Int) {
    if %o<json> {
        say encode-json(%(
            runId   => $r.id,
            phase   => %l<phase>,
            outcome => %l<outcome> // '',
            why     => %l<why>,
        ));
    }
    else {
        say record-line($r.id, %l<phase>, %l<outcome> // '', %l<why>);
    }
    %l<phase> eq 'lost' || (%l<outcome> // '') eq 'lost' ?? EXIT-LOST !! EXIT-OK;
}

# ---------------------------------------------------------------- runs

#| Every run here with its phase, one record per line.  A stand-in for
#| the live section of `321 log` until that lands.
sub cmd-runs(%o --> Int) {
    my @rows;
    for all-runs() -> $r {
        my %l = liveness($r);
        my %run = $r.run;
        # a run started elsewhere has no run.json: its package and receipt say who and what
        my %wp = %run ?? %() !! ((read-json-file($r.package-file, :group-ok) // {}).Hash);
        my %rc = %run ?? %() !! $r.receipt;
        @rows.push(%(
            runId   => $r.id,
            phase   => %l<phase>,
            outcome => %l<outcome> // '',
            agent   => %run<agent><id> // (%rc<agent> // {})<id> // '',
            harness => ((%run<harness> // {})<requested> || (%rc<harness> // {})<adapter> // ''),
            request => %run<request> // %wp<objective> // '',
            why     => %l<why> // '',
        ));
    }
    if %o<json> { say encode-json(%( runs => @rows )); return EXIT-OK }
    say record-line(.<runId>, .<phase>, .<outcome>, .<agent>, .<harness>, .<request>) for @rows;
    EXIT-OK;
}

# ---------------------------------------------------------------- harnesses

#| The engines this machine has, whether 321 drives each, and what each
#| can do for a person watching a run.
sub cmd-harnesses(%o --> Int) {
    my @h = harness-records();
    if %o<json> { say encode-json(%( schema => SCHEMA-HARNESS-CAPABILITIES, harnesses => @h )); return EXIT-OK }
    if %o<brief> {
        say record-line(.<name>, (.<ready> ?? 'ready' !! .<available> ?? 'not driven' !! 'not installed'), .<version>,
            .<enforces>.join(','), .<cannot>.join(',')) for @h;
        return EXIT-OK;
    }
    my $ready = @h.grep(*<ready>).elems;
    say title('harness can', phrase('mission.harnesses-ready', :$ready, all => +@h));
    say '';
    say-a-harness($_) for @h;
    say '';
    my $first = (@h.first(*<ready>) // @h[0] // {})<name> // 'NAME';
    say next-text(phrase('mission.run-an-agent-on-one'), phrase('mission.start-on-the-harness', name => $first));
    EXIT-OK;
}

#| One harness: whether it is here and driven, and what it enforces.
my sub say-a-harness(%h) {
    my $state = %h<ready>     ?? phrase('mission.ready-at-version', version => %h<version>)
             !! %h<available> ?? phrase('mission.installed-but-not-driven', version => %h<version>)
             !!                  phrase('mission.not-here-because', reason => %h<reason>);
    my $standing = %h<standing> eq 'supported' ?? '' !! "{%h<standing>}; ";
    .say for row-lines(%h<display> ~ ':', $standing ~ $state);
    return unless %h<available>;
    .say for row-lines('  enforces:', %h<enforces>.join(', '));
    .say for row-lines('  cannot:', %h<cannot>.join(', ') || phrase('mission.nothing-it-is-asked-for'));
    for (%h<native> // {}).sort(*.key) -> $n { .say for row-lines('  its own:', native-words($n.key, $n.value)) }
}

# ---------------------------------------------------------------- orchestration

#| `321 <agent that delegates> <objective>`: the objective goes to that
#| agent, and what it proposes is checked and run by a host of its own.
#| On a terminal the screen follows it; Ctrl-C leaves it running.
sub cmd-orchestrate(%o, Str $agent, @words --> Int) {
    my $objective = @words.join(' ').trim;
    return usage(phrase('mission.what-should-it-see-done', :$agent)) if $objective eq '';
    my $ws = %o<workspace> ne '' ?? %o<workspace> !! $*CWD.Str;
    my ($o, $err) = start-orchestration($agent, $objective,
        workspace  => $ws,
        trust-path => (%*ENV<DO_321_TRUST> // ''),
        via        => '321',
        step       => (%o<step> // ''),
    );
    with $err { note "$ME: $err"; return EXIT-INTERNAL }
    if %o<json> {
        say encode-json(%(
            orchestrationId => $o.id,
            dir             => $o.dir.Str,
            phase           => 'planning',
        ));
        return EXIT-OK;
    }
    if %o<brief> { say record-line($o.id, 'planning', $o.dir.Str); return EXIT-OK }
    say title($agent, $objective);
    say '';
    .say for row-lines('orchestration:', phrase('mission.keeps-going-when-you-leave', id => $o.id));
    .say for row-lines('stop it:', phrase('mission.stop-stops-every-agent-under-it', short => $o.short));
    say '';
    follow($o);
}

#| Print each step as the host records it, then the end.
sub follow(Orch $o --> Int) {
    my $seen = 0;
    my $planned = False;
    loop {
        my %st = $o.state;
        if !$planned && %st<plan> { $planned = True; say-the-plan(@(%st<plan>)) }
        my @n = @(%st<notes> // []);
        say "  {.<text>}" for @n[$seen .. *];
        $seen = @n.elems;
        last if $o.receipt-file.e;
        return say-its-host-is-gone($o) if orchestration-phase($o) eq 'lost';
        sleep 0.5;
    }
    my %r = $o.receipt;
    say '';
    .say for show-receipt($o, %r);
    %r<status> eq 'completed' ?? EXIT-OK !! %r<status> eq 'stopped' ?? EXIT-STOPPED !! 5;
}

#| The plan, once the agent has made it: each unit, its agent, and what it waits for.
my sub say-the-plan(@plan) {
    say phrase('mission.the-plan-has', n => @plan.elems);
    for @plan -> %u {
        my @w = waits-for-words(%u);
        say sprintf('    %-12s %-8s%s', %u<id>, %u<agent>, @w
            ?? phrase('mission.after-the-units', waits-for => @w.join(', '))
            !! '');
    }
}

my sub say-its-host-is-gone(Orch $o --> Int) {
    note "$ME: {phrase('mission.its-host-is-gone-resume-starts-it', short => $o.short)}";
    EXIT-INTERNAL;
}

sub waits-for-words(%u --> List) {
    (|@(%u<after> // []), |(%u<reviews> ?? (phrase('mission.it-reviews', unit => %u<reviews>),) !! ())).List
}

#| The mark a unit's status is drawn with.
sub mark(Str $status --> Str) {
    my %mark =
        done          => '✓',
        failed        => '✗',
        skipped       => '-',
        'not started' => '○',
        running       => '◒',
        waiting       => '○';
    %mark{$status} // '?';
}

sub show-receipt(Orch $o, %r --> List) {
    my @l;
    @l.push: |row-lines('result:', "{%r<status>}, {%r<summary>}");
    @l.push: unit-line($_) for @(%r<units> // []);
    my %c = %r<cost> // {};
    @l.push: '';
    @l.push: |row-lines('cost:', what-it-cost(%c));
    @l.push: |row-lines('established:', $_) for @(%r<established> // []).head(4);
    @l.push: |row-lines('not established:', $_) for @(%r<notEstablished> // []).head(4);
    @l.push: |row-lines('receipt:', $o.receipt-file.Str);
    @l.List;
}

#| One unit of the receipt: its mark, its agent, its status, and its last run.
my sub unit-line(%u --> Str) {
    my $a = (%u<attempts> // []).elems;
    my $run = $a ?? %u<attempts>[*-1]<runId>.substr(*-3) !! '';
    my $its-run = $run ne '' ?? its-last-run($run, $a) !! '';
    my $why = (%u<why> // '') ne '' ?? phrase('mission.why-in-brackets', why => %u<why>) !! '';
    sprintf('  %s %-12s %-8s %s%s', mark(%u<status>), %u<id>, %u<agent>, %u<status>, $its-run ~ $why);
}

#| What the runs cost, as far as their harnesses reported it.
my sub what-it-cost(%c --> Str) {
    return phrase('mission.not-reported-by-any-harness') if (%c<unreported> // 0) == (%c<runs> // 0);
    my $unreported = (%c<unreported> // 0)
        ?? phrase('mission.some-runs-not-reported', unreported => %c<unreported>)
        !! '';
    cost-across-the-runs(%c<usd> // 0, %c<runs> // 0) ~ $unreported;
}

sub cmd-orchestration(%o, @args --> Int) {
    my @w = @args.grep({ $_ ne '--json' && $_ ne '--brief' });
    %o<json> ||= so @args.first('--json');
    %o<brief> ||= so @args.first('--brief');
    given @w[0] // 'list' {
        when 'list' { return list-orchestrations(%o) }
        when 'host' {
            return @w == 2
                ?? orchestration-host(@w[1])
                !! usage(phrase('mission.orchestration-host-takes-one-directory'))
        }
        when 'show' | 'stop' | 'resume' | 'follow' { return an-orchestration-word(%o, $_, @w) }
        default { return usage(phrase('mission.not-an-orchestration-word', word => @w[0])) }
    }
}

#| The orchestrations here, newest first: as records, as JSON, or the newest twenty on a screen.
sub list-orchestrations(%o --> Int) {
    my @all = all-orchestrations();
    if %o<json> {
        my @records = @all.map({ orchestration-record($_) });
        say encode-json(%( schema => '321.orchestrations.v1', orchestrations => [ @records ] ));
        return EXIT-OK;
    }
    if %o<brief> {
        say record-line(.id, orchestration-phase($_), (.receipt<status> // ''), (.record<agent> // ''),
            (.record<objective> // '')) for @all;
        return EXIT-OK;
    }
    say title('orchestration', phrase('mission.orchestrations-here', n => @all.elems));
    say '';
    for @all.head(20) -> $o {
        my $p = orchestration-phase($o);
        my $status = $p eq 'ended' ?? ($o.receipt<status> // 'ended') !! $p;
        say sprintf('  %s  %-10s %-6s %s', $o.short, $status, ($o.record<agent> // ''),
            ($o.record<objective> // '').substr(0, 60));
    }
    say '' if @all;
    say @all
        ?? next-text(phrase('mission.read-one'), "$ME orchestration show {@all[0].short}")
        !! next-text(phrase('mission.start-one-with-an-agent-that-delegates'),
            phrase('mission.an-orchestration-to-try'));
    return EXIT-OK;
}

#| One orchestration as a record of the JSON list.
my sub orchestration-record($o --> Hash) {
    %(
        id        => $o.id,
        phase     => orchestration-phase($o),
        status    => ($o.receipt<status> // Nil),
        agent     => ($o.record<agent> // ''),
        objective => ($o.record<objective> // ''),
    );
}

#| A word that names one orchestration: show it, follow it, stop it or carry it on.
sub an-orchestration-word(%o, Str $verb, @w --> Int) {
    return usage(phrase('mission.takes-one-orchestration', :$verb)) unless @w == 2;
    my ($o, $err) = find-orchestration(@w[1]);
    with $err { return usage($_) }
    given $verb {
        when 'stop'   { return stop-an-orchestration(%o, $o) }
        when 'resume' { return resume-an-orchestration($o) }
        when 'follow' { return follow($o) }
    }
    show-an-orchestration(%o, $o);
}

#| Stop it, and every agent under it; on a screen, follow it to its end.
sub stop-an-orchestration(%o, $o --> Int) {
    with request-orchestration-stop($o) { note "$ME: $_"; return EXIT-OK }
    say title('orchestration stop', phrase('mission.it-stops-and-every-agent-under-it', short => $o.short));
    return %o<json> || %o<brief> ?? EXIT-OK !! follow($o);
}

sub resume-an-orchestration($o --> Int) {
    with resume-orchestration($o) { note "$ME: $_"; return EXIT-USAGE }
    say title('orchestration resume', phrase('mission.it-carries-on-where-it-was', short => $o.short));
    return EXIT-OK;
}

#| Its receipt, where it has ended; else where it is now, and each unit of its plan.
sub show-an-orchestration(%o, $o --> Int) {
    if %o<json> {
        say encode-json($o.receipt-file.e ?? $o.receipt !! %( state => $o.state, record => $o.record ));
        return EXIT-OK;
    }
    say title('orchestration', "{$o.short}, {$o.record<objective> // ''}");
    say '';
    if $o.receipt-file.e { .say for show-receipt($o, $o.receipt); return EXIT-OK }
    my %st = $o.state;
    my $now = orchestration-phase($o) eq 'lost'
        ?? phrase('mission.its-host-is-gone-resume-it', short => $o.short)
        !! (%st<phase> // 'planning');
    .say for row-lines('now:', $now);
    for @(%st<plan> // []) -> %u {
        my %s = (%st<units> // {}){%u<id>} // {};
        say sprintf('  %s %-12s %-8s %s', mark(%s<status> // 'waiting'), %u<id>, %u<agent>, %s<status> // 'waiting');
    }
    return EXIT-OK;
}
