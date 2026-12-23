# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Orchestration;

#| An agent that delegates: its objective is planned, and the plan is
#| checked and run by a host of its own.  Starting one, following it,
#| listing them, and showing, stopping or carrying on one.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Orchestrate;
use Do321::CLI::Mission::Asked;
use Do321::CLI::Mission::Saying;
use Do321::CLI::Mission::Words;
use Do321::Words;

constant EXIT-OK       = 0;
constant EXIT-STOPPED  = 3;
constant EXIT-USAGE    = 64;
constant EXIT-INTERNAL = 70;
my constant $ME = '321';

#| `321 <agent that delegates> <objective>`: the objective goes to that
#| agent, and what it proposes is checked and run by a host of its own.
#| On a terminal the screen follows it; Ctrl-C leaves it running.
sub cmd-orchestrate(AskedOfMissionControl $asked, Str $agent, @words --> Int) is export {
    my $objective = @words.join(' ').trim;
    return usage(phrase('mission.what-should-it-see-done', :$agent)) if $objective eq '';
    my $ws = $asked.workspace ne '' ?? $asked.workspace !! $*CWD.Str;
    my ($o, $err) = start-orchestration($agent, $objective,
        workspace  => $ws,
        trust-path => (%*ENV<DO_321_TRUST> // ''),
        via        => '321',
        step       => ($asked.step // ''),
    );
    with $err { note "$ME: $err"; return EXIT-INTERNAL }
    if $asked.json {
        say encode-json(%(
            orchestrationId => $o.id,
            dir             => $o.dir.Str,
            phase           => 'planning',
        ));
        return EXIT-OK;
    }
    if $asked.brief { say record-line($o.id, 'planning', $o.dir.Str); return EXIT-OK }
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
        if not $planned and %st<plan> { $planned = True; say-the-plan(@(%st<plan>)) }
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

sub cmd-orchestration(AskedOfMissionControl $asked, @args --> Int) is export {
    my @w = @args.grep({ $_ ne '--json' && $_ ne '--brief' });
    $asked.json ||= so so @args.first('--json');
    $asked.brief ||= so so @args.first('--brief');
    given @w[0] // 'list' {
        when 'list' { return list-orchestrations($asked) }
        when 'host' {
            return @w == 2
                ?? orchestration-host(@w[1])
                !! usage(phrase('mission.orchestration-host-takes-one-directory'))
        }
        when 'show' | 'stop' | 'resume' | 'follow' { return an-orchestration-word($asked, $_, @w) }
        default { return usage(phrase('mission.not-an-orchestration-word', word => @w[0])) }
    }
}

#| The orchestrations here, newest first: as records, as JSON, or the newest twenty on a screen.
sub list-orchestrations(AskedOfMissionControl $asked --> Int) {
    my @all = all-orchestrations();
    if $asked.json {
        my @records = @all.map({ orchestration-record($_) });
        say encode-json(%( schema => '321.orchestrations.v1', orchestrations => [ @records ] ));
        return EXIT-OK;
    }
    if $asked.brief {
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
sub an-orchestration-word(AskedOfMissionControl $asked, Str $verb, @w --> Int) {
    return usage(phrase('mission.takes-one-orchestration', :$verb)) unless @w == 2;
    my ($o, $err) = find-orchestration(@w[1]);
    with $err { return usage($_) }
    given $verb {
        when 'stop'   { return stop-an-orchestration($asked, $o) }
        when 'resume' { return resume-an-orchestration($o) }
        when 'follow' { return follow($o) }
    }
    show-an-orchestration($asked, $o);
}

#| Stop it, and every agent under it; on a screen, follow it to its end.
sub stop-an-orchestration(AskedOfMissionControl $asked, $o --> Int) {
    with request-orchestration-stop($o) { note "$ME: $_"; return EXIT-OK }
    say title('orchestration stop', phrase('mission.it-stops-and-every-agent-under-it', short => $o.short));
    return $asked.wants-a-record ?? EXIT-OK !! follow($o);
}

sub resume-an-orchestration($o --> Int) {
    with resume-orchestration($o) { note "$ME: $_"; return EXIT-USAGE }
    say title('orchestration resume', phrase('mission.it-carries-on-where-it-was', short => $o.short));
    return EXIT-OK;
}

#| Its receipt, where it has ended; else where it is now, and each unit of its plan.
sub show-an-orchestration(AskedOfMissionControl $asked, $o --> Int) {
    if $asked.json {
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
