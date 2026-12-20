# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Operations::Wake;

#| `321 operations due`, `hold`, `release` and `wake`: what is due, and
#| starting it.

use Do321::Screen::Look;
use Do321::Operations;
use Do321::Operations::Dossier;
use Do321::Operations::Schedule;
use Do321::Operations::Sweep;
use Do321::Sys;
use Do321::CLI::Command::Operations::Answer;
use Do321::CLI::Command::Operations::Wake::Words;
use Do321::CLI::Command::Operations::Words :alike;

my sub when-text(%b --> Str) {
    my $schedule = %b<step><schedule>;
    return RUNS-AT-THE-NEXT-WAKE unless $schedule;
    return runs-once-at($schedule<once>) if $schedule<once>;
    runs-daily-at($schedule<time>, $schedule<tz>);
}

sub due-cmd(Out $o, Str $place --> Int) is export {
    my @b = schedule-board($place);
    if $o.json {
        $o.doc(%(
            schema => '321-operations-due/1',
            wakes  => wake-installed(),
            steps  => @b.map({ due-record($_) }),
        ));
        return 0;
    }
    if $o.brief { $o.say(brief-line(.<state>, .<step><address>, .<step><run><agent>, .<why>)) for @b; return 0 }
    my $how-many = how-many-are-due-now(@b.grep(*<state> eq 'due').elems, @b.elems);
    $o.say(header('operations due', $how-many), '');
    for @b -> %b {
        $o.say(sprintf("  %-9s %s  %s, %s",
            %b<state>, as-typed(%b<step><address>), %b<step><run><agent>, when-text(%b)));
        $o.say("            {%b<why>}") unless %b<state> eq 'due';
    }
    $o.say('') if @b;
    my $wakes = wake-installed()
        ?? WOKEN-EVERY-FIVE-MINUTES
        !! NOTHING-WAKES-WHAT-IS-DUE;
    $o.say(row-lines('wakes', $wakes).join("\n"), '');
    $o.say(@b.first(*<state> eq 'due') ?? next-text(START-WHAT-IS-DUE, '321 operations wake')
        !! wake-installed()            ?? next-text(SEE-A-STEP, '321 operations show OPERATION/STEP')
        !!                                next-text(LET-THIS-MACHINE-WAKE-IT, '321 operations wake install'));
    0;
}

#| One scheduled step as a record of the JSON list.
my sub due-record(%b --> Hash) {
    %(
        address => %b<step><address>,
        state   => %b<state>,
        why     => %b<why>,
        agent   => %b<step><run><agent>,
        when    => when-text(%b),
    );
}

sub hold-cmd(Out $o, Str $place, Str $how, @a --> Int) is export {
    my $where = @a.shift // return $o.fail("operations $how", SAY-WHICH-STEP-TO-HOLD,
        FOR-EXAMPLE, "321 operations $how n1on/1");
    my %r = resolve($place, $where);
    return $o.fail("operations $how", %r<error>) if %r<error>;
    return $o.fail("operations $how", only-a-step-is-held(%r<address>, %r<kind>)) unless %r<kind> eq 'step';
    my ($name, $n) = %r<operation><name>, %r<step><n>.Int;
    my $freed = $how eq 'hold'
        ?? hold-step($place, $name, $n, %*ENV<USER> // '') && 0
        !! release-step($place, $name, $n);
    if $o.brief || $o.json { $o.say(%r<address>); return 0 }
    my $let-go = $freed ?? THE-FAILED-START-IS-LET-GO !! '';
    my $done = $how eq 'hold'
        ?? NOW-HELD
        !! now-released($let-go);
    $o.say(header("operations $how", %r<address>), '', "{glyph('yes')} $done", '');
    0;
}

#| Start what is due, here and in every place with something scheduled.
#| Each occurrence is claimed first, and only by one waker.  A run is
#| started as `321 start --step` starts one: under today's trust.
sub wake-cmd(Out $o, Str $place, IO::Path $home, @a --> Int) is export {
    my $how = @a.shift // '';
    my $words = not-a-wake-command($how);
    given $how {
        when 'status'             { return say-wake-status($o, $home) }
        when 'install' | 'remove' { return install-or-remove-wake($o, $how, @a) }
        when ''                   { }
        default                   { return $o.fail('operations wake', $words) }
    }
    my @places = ($place ne '' ?? ($place,) !! ()).Slip, |scheduled-places($home);
    my @started;
    my @recovered;
    for @places.unique -> $p {
        # what died on a step is recorded first, so the step is not left looking busy
        @recovered.append(reconcile-pending($p, :$home).map({ %( place => $p, text => $_ ) }));
        @started.append(start-what-is-due($p));
    }
    say-what-woke($o, @started, @recovered);
}

my sub say-wake-status(Out $o, IO::Path $home --> Int) {
    my $on = wake-installed();
    if $o.json {
        $o.doc(%(
            schema    => '321-wake/1',
            installed => $on,
            line      => wake-line(),
            places    => scheduled-places($home),
        ));
        return 0;
    }
    if $o.brief { $o.say($on ?? 'installed' !! 'not-installed'); return 0 }
    my $what-wakes = $on ?? THIS-MACHINE-WAKES !! NOTHING-WAKES-HERE;
    $o.say(header('operations wake', $what-wakes), '');
    $o.say(row-lines('places', scheduled-places($home).join(', ') || NO-PLACE-HAS-ANYTHING-SCHEDULED).join("\n"), '');
    $o.say($on ?? next-text(STOP-THE-WAKE, '321 operations wake remove')
               !! next-text(LET-IT-WAKE, '321 operations wake install'));
    0;
}

#| The line in the crontab is a person's to add or take out: without
#| --yes this only shows what would change.
my sub install-or-remove-wake(Out $o, Str $how, @a --> Int) {
    unless so @a.first('--yes') {
        my $what = $how eq 'install'
            ?? THIS-ADDS-A-LINE
            !! THIS-TAKES-THE-LINE-OUT;
        $o.say(header("operations wake $how", YOUR-CRONTAB), '', $what,
            '', "  {wake-line()}", '', next-text(DO-IT, "321 operations wake $how --yes"));
        return 0;
    }
    my $why = $how eq 'install' ?? install-wake() !! remove-wake();
    return $o.fail("operations wake $how", $why) if $why ne '';
    my $done = $how eq 'install'
        ?? THIS-MACHINE-NOW-WAKES
        !! NOTHING-WAKES-NOW;
    $o.say("{glyph('yes')} $done");
    0;
}

#| Every step due in one place, claimed and started: what came of each.
my sub start-what-is-due($p --> List) {
    my @started;
    for schedule-board($p).grep(*<state> eq 'due') -> %b {
        next unless claim($p, %b<operation><name>, %b<step><n>.Int, %b);
        @started.push(%b<step><run><sweep>.defined ?? sweep-as-a-step($p, %b) !! start-the-run-of($p, %b));
    }
    @started.List;
}

#| Sweep is the runtime's own work: no agent, no model, a report all the same.
my sub sweep-as-a-step($p, %b --> Hash) {
    my ($name, $n) = %b<operation><name>, %b<step><n>.Int;
    my %run = %b<step><run>;
    my @r = sweep($p, operation => (%run<sweep> eq 'all' | '' ?? '' !! %run<sweep>));
    my @made = @r.grep(*<address>);
    my %t = (try add-report($p, $name, $n, report-of-the-sweep(@r, @made))) // %();
    my %what = %t
        ?? %(
            swept   => @made.map(*<address>).Array,
            report  => %t<address>,
            started => DateTime.now.utc.Str.subst(/\.\d+/, ''),
        )
        !! %( error => THE-SWEEP-LEFT-NO-REPORT );
    record-start($p, $name, $n, %b<slot>, %what);
    %(
        address => %b<step><address>,
        slot    => %b<slot>,
        missed  => %b<missed> // 0,
        runId   => (%t<address> // ''),
        |%what,
    );
}

#| The report a sweep leaves on its step: the digests it made, the
#| operations it could not sweep, and how many had nothing new.
my sub report-of-the-sweep(@r, @made --> Hash) {
    my @same = @r.grep(*<unchanged>);
    my @summary = |@made.map({ "{.<address>}: {.<headline>}" }),
                  |@r.grep(*<error>).map({ "{.<operation>}: {.<error>}" }),
                  |(@same ?? (had-nothing-new-to-consolidate(@same.elems),) !! ());
    %(
        headline => what-the-sweep-made(@made.elems),
        summary  => @summary.join("\n"),
        digests  => @made.map(*<address>).Array,
        status   => (@r.first(*<error>) ?? 'failed' !! @made ?? 'completed' !! 'no_change'),
        by       => %( kind => 'runtime', name => '321 sweep' ),
    );
}

#| A step's run, started as `321 start --step` starts one, and noted on
#| the step: its run id, or why it could not start.
my sub start-the-run-of($p, %b --> Hash) {
    my %run = %b<step><run>;
    my @argv = |runtime-argv(), '--workspace', $p, '--brief', 'start', '--step', %b<step><address>,
               |(%run<grants> // []).map({ ('--grant', $_) }).flat,
               |(%run<isolate> ?? ('--isolate',) !! ()),
               |(%run<leases> // []).map({ ('--lease', $_) }).flat,
               |(%run<schema> ?? ('--schema', %run<schema>) !! ()),
               %run<agent>, %run<request>;
    my $proc = run |@argv, :out, :err;
    my $out = $proc.out.slurp(:close);
    my $err = $proc.err.slurp(:close).trim;
    my %what = $proc.exitcode == 0
        ?? %( runId => $out.split("\t")[0].trim, started => DateTime.now.utc.Str.subst(/\.\d+/, '') )
        !! %( error => ($err.lines.first(*.trim ne '') // it-exited-with($proc.exitcode)) );
    record-start($p, %b<operation><name>, %b<step><n>.Int, %b<slot>, %what);
    %(
        address => %b<step><address>,
        slot    => %b<slot>,
        missed  => %b<missed> // 0,
        |%what,
    );
}

my sub say-what-woke(Out $o, @started, @recovered --> Int) {
    my $rc = @started.first(*<error>) ?? EXIT-FOUND !! 0;
    if $o.json {
        $o.doc(%(
            schema    => '321-wake-result/1',
            started   => @started,
            recovered => @recovered.map(*<text>).Array,
        ));
        return $rc;
    }
    if $o.brief {
        $o.say(brief-line(.<error> ?? 'failed' !! 'started', .<address>, .<slot>, .<runId> // .<error>)) for @started;
        $o.say(brief-line('recovered', .<text>)) for @recovered;
        return $rc;
    }
    my $how-many = how-many-steps-started(@started.elems);
    $o.say(header('operations wake', $how-many), '');
    $o.say(started-line($_)) for @started;
    $o.say('') if @started;
    if @recovered {
        $o.say("  {glyph('no')} {.<text>}") for @recovered;
        $o.say('');
    }
    $o.say(next-text(WATCH-THEM, '321 status'));
    $rc;
}

#| One step the wake started, or could not start.
my sub started-line(%s --> Str) {
    return it-could-not-start(%s<address>, %s<error>) if %s<error>;
    my $missed = %s<missed> ?? earlier-ones-went-by(%s<missed>) !! '';
    started-its-occurrence(%s<address>, %s<slot>, %s<runId>) ~ $missed;
}
