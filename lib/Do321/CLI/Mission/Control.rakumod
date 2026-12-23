# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Control;

#| hold, resume, steer and attach: a word said to one run, and whether the
#| run took it.  'delivered' is the run's own word, never ours.

use Do321::JSON;
use Do321::Run::Dir;
use Do321::Run::Host;
use Do321::Harness::Names;
use Do321::Run::Words;
use Do321::CLI::Mission::Asked;
use Do321::CLI::Mission::Saying;
use Do321::CLI::Mission::Screen;
use Do321::Words;

constant EXIT-OK       = 0;
constant EXIT-USAGE    = 64;
constant EXIT-INTERNAL = 70;
my constant $ME = '321';

#| Hold, resume or steer one run, and say whether it took it: the host
#| records each directive it hands the runtime, so 'delivered' is the
#| run's own word, never ours.
sub cmd-control(AskedOfMissionControl $asked, Str $kind, @args --> Int) is export {
    my %w = parse-run-words($kind, @args);
    with %w<error> { return usage($_) }
    my ($r, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    my %l = liveness($r);
    unless %l<phase> eq 'running' | 'held' | 'starting' | 'queued' {
        say-result($asked, $r, 'unchanged', phrase((%l<phase> eq 'lost')
            ?? 'mission.it-is-gone-so-nothing-was-sent.lost'
            !! 'mission.it-is-gone-so-nothing-was-sent.not-lost'), :verb($kind));
        return %l<phase> eq 'lost' ?? EXIT-LOST !! EXIT-OK;
    }
    my $id = try send-directive($r,
        $kind, :text(%w<words>), :reason(phrase('mission.sent-with-the-word', :$kind)), :client($ME));
    if $! { note "$ME: {phrase('mission.it-was-not-sent', why => $!.message)}"; return EXIT-INTERNAL }
    # a run waiting its turn keeps what is said to it until it starts
    if %l<phase> eq 'queued' and $kind ne 'resume' {
        say-result($asked, $r, 'kept', phrase('mission.it-gets-this-when-it-starts'), :verb($kind));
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
    say-result($asked, $r, $word ne '' ?? $word !! 'sent', $detail, :verb($kind));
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

sub cmd-attach(AskedOfMissionControl $asked, @args --> Int) is export {
    my %w = parse-run-words('attach', @args);
    with %w<error> { return usage($_) }
    my ($r, $err) = find-run(%w<run>);
    with $err { return usage($_) }
    my %l = liveness($r);
    # a lost run answers lost, with its basis, before anything else
    return say-where-it-stands($asked, $r, %l) if not screen-allowed(@*ARGS) or $asked.brief or $asked.json;
    open-the-screen(:focus($r.id));
}

#| In a pipe, the run's phase as one record; a lost run exits as lost.
my sub say-where-it-stands(AskedOfMissionControl $asked, RunDir $r, %l --> Int) {
    if $asked.json {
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
