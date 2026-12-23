# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Stop;

#| stop: a run is asked to stop, or stopped by force, and what came of it
#| is said from the run's own log.  A screen never says stopped before
#| the run does.

use Do321::Screen::Look;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Run::Host;
use Do321::Run::Host::Stopping;
use Do321::Run::Words;
use Do321::CLI::Mission::Asked;
use Do321::CLI::Mission::Saying;
use Do321::CLI::Mission::Words;
use Do321::Words;

constant EXIT-OK       = 0;
constant EXIT-STOPPED  = 3;
my constant $ME = '321';

sub cmd-stop(AskedOfMissionControl $asked, @args --> Int) is export {
    my %w = parse-run-words('stop', @args);
    with %w<error> { return usage($_) }
    $asked.force ||= so %w<force>;
    my ($r, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    my $who = who-of($r);
    return stop-by-force($asked, $r) if $asked.force;
    my ($id, $why) = request-stop($r, :reason(phrase('mission.stopped-with-the-stop-word')), :client($ME));
    with $why {
        say-result($asked, $r, 'unchanged', $why);
        return $why.starts-with('it is lost') ?? EXIT-LOST !! EXIT-OK;
    }
    wait-for-it-to-stop($asked, $r, $id);
}

#| Stop it without its host: signal what is still running of it, and say what came of that.
sub stop-by-force(AskedOfMissionControl $asked, RunDir $r --> Int) {
    my %f = force-stop($r);
    unless %f<done> { say-result($asked, $r, 'unchanged', %f<why>); return EXIT-OK }
    my $n = @(%f<signalled> // []).elems;
    my $what = %f<receipt>
        ?? phrase('mission.it-had-written-its-receipt')
        !! phrase('mission.recorded-as-lost');
    my $signalled = phrase('mission.processes-signalled', :$n);
    say-result($asked, $r, 'stopped by force', "$signalled; $what", :signalled(%f<signalled>));
    return EXIT-STOPPED;
}

#| What came of it, from the run's own log: acknowledged within five
#| seconds, ended within forty.  A screen never says stopped before
#| the run does.
sub wait-for-it-to-stop(AskedOfMissionControl $asked, RunDir $r, Str $id --> Int) {
    my $tail = EventTail.new(:path($r.events-file));
    my $state = RunState.new;
    my $acked = False;
    my $t0 = now;
    my $live = pretty-on() && not $asked.wants-a-record;
    loop {
        $acked = True if fold-the-new-events($tail, $state, $id);
        # confirmed only when the host has swept what was below it and gone
        my $has-ended = $r.receipt-file.e || $r.ended-file.e;
        last if $has-ended and not $r.live-file.e;
        with a-stop-that-is-taking-too-long($asked, $r, $acked, now - $t0, $live) { return $_ }
        my $stop = $acked ?? phrase('mission.stop-acknowledged') !! phrase('mission.stop-requested');
        say-live($*OUT, the-stop-so-far($stop)) if $live;
        sleep 0.2;
    }
    wipe-line($*OUT) if $live;
    my %l = liveness($r);
    say-result($asked, $r, %l<outcome> // 'ended', ($r.receipt<summary> // %l<why> // ''), :swept($state.swept));
    %l<outcome> eq 'stopped' ?? EXIT-STOPPED !! EXIT-OK;
}

#| Fold what the run has logged since the last look into its state.  True
#| when the run says in it that the stop directive $id was delivered.
my sub fold-the-new-events($tail, $state, Str $id --> Bool) {
    my $delivered = False;
    for $tail.poll -> %e {
        fold-event($state, %e);
        $delivered = True if %e<kind> eq 'directive_delivered' and (%e<payload><directiveId> // '') eq $id;
    }
    $delivered;
}

#| A stop nobody has answered in five seconds, or not finished in forty-five: says so, and gives the exit code.
#| Nothing, while it is still in time.
sub a-stop-that-is-taking-too-long(AskedOfMissionControl $asked, RunDir $r, Bool $acked, $waited, Bool $live --> Int) {
    if not $acked and $waited > 5 {
        wipe-line($*OUT) if $live;
        say-result($asked, $r, 'unconfirmed', phrase('mission.no-answer-in-five-seconds'),
            :next("$ME stop {$r.short} --force"));
        return EXIT-LOST;
    }
    if $waited > 45 {
        wipe-line($*OUT) if $live;
        say-result($asked, $r, 'stop in progress', phrase('mission.not-finished-after-forty-five-seconds'),
            :next("$ME stop {$r.short} --force"));
        return EXIT-LOST;
    }
    Int;
}
