unit module Do321::CLI::Command::Operations::Steps;

#| `321 operations step`: a new step, and the run it asks for.

use Do321::Screen::Look;
use Do321::Operations;
use Do321::Operations::Schedule;
use Do321::Operations::Sweep;
use Do321::CLI::Command::Operations::Answer;

sub new-step-cmd(Out $o, Str $place, @a, IO::Path $home --> Int) is export {
    my $after = take-opt(@a, '--after');
    my $agent = take-opt(@a, '--agent');
    my $request = take-opt(@a, '--request');
    my %sched = shape-schedule(
        at    => take-opt(@a, '--at') // '',
        every => take-opt(@a, '--every') // '',
        time  => take-opt(@a, '--time') // '',
        tz    => take-opt(@a, '--tz') // 'UTC',
    );
    my @grants = take-every(@a, '--grant');
    my @leases = take-every(@a, '--lease');
    my $isolate = so @a.first('--isolate');
    @a = @a.grep(* ne '--isolate');
    my $sweep = take-opt(@a, '--sweep');
    my $schema = take-opt(@a, '--schema');
    return $o.fail('operations step', '--sweep runs no agent: give one or the other')
        if $sweep.defined && $agent.defined;
    return $o.fail('operations step', %sched<error>) if %sched<error>;
    return $o.fail('operations step', 'a time to run needs someone to run it: give --agent, or --sweep',
        'for example', '321 operations step n1on "sweep" --sweep all --every day --time 02:00')
        if %sched && !$agent.defined && !$sweep.defined;
    my $where = @a.shift // return $o.fail('operations step', 'say which operation, and what the step is for',
        'for example', '321 operations step paydance "find why duplicates get through"');
    my $objective = @a.join(' ');
    my %r = resolve($place, $where);
    return $o.fail('operations step', %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return $o.fail('operations step', "%r<address> is a %r<kind>; a step is added to an operation")
        unless %r<kind> eq 'operation';
    my %run = the-run-asked-for(
        :$sweep, :$agent, request => ($request // $objective), :@grants, :@leases, :$schema, :$isolate,
    );
    my %s = (try new-step($place, %r<operation><name>, $objective,
                          |($after ?? (after => $after.split(',')) !! ()), :%run, schedule => %sched))
        // return $o.fail('operations step', ~$!.message);
    note-place($home, $place) if %run;
    say-the-new-step($o, %s, %r, %run, %sched);
}

#| What runs a step, if anything does: the runtime's sweep, or an agent
#| with what it is asked and granted.  Empty when nothing is to run it.
my sub the-run-asked-for(:$sweep, :$agent, :$request, :@grants, :@leases, :$schema, :$isolate --> Hash) {
    return %( agent => '321 sweep', sweep => $sweep ) if $sweep.defined;
    return %() unless $agent.defined;
    %(
        agent   => $agent,
        request => $request,
        |(@grants ?? (grants => @grants) !! ()),
        |(@leases ?? (leases => @leases) !! ()),
        |($schema.defined ?? (schema => $schema) !! ()),
        |($isolate ?? (isolate => True) !! ()),
    );
}

#| When a step runs, in words; '' when nothing is set to run it.
my sub when-it-runs(%run, %sched --> Str) {
    return '' unless %run;
    return "%run<agent> runs it at %sched<once>" if %sched<once>;
    return "%run<agent> runs it every day at %sched<time> %sched<tz>" if %sched<every>;
    "%run<agent> runs it at the next wake";
}

#| The step just added, when it runs, and what to do next: let this
#| machine wake it, see what is due, or run it by hand when nothing is
#| set to run it.
my sub say-the-new-step(Out $o, %s, %r, %run, %sched --> Int) {
    if $o.json { $o.doc(%s); return 0 }
    if $o.brief { $o.say(%s<address>); return 0 }
    my $when = when-it-runs(%run, %sched);
    my $then = $when ne '' ?? ". $when, once what it waits on is done." !! '';
    $o.say(header('operations step', %s<address>), '', "{glyph('yes')} %s<objective>" ~ $then, '');
    unless %run {
        $o.say(next-text('run it, told its dossier', "321 --step {%r<operation><name>}/%s<n> <agent> <request...>"));
        return 0;
    }
    if wake-installed() { $o.say(next-text('see what is due', '321 operations due')); return 0 }
    my $nothing-wakes = 'nothing on this machine wakes 321 yet: it starts when 321 operations wake is run';
    $o.say(row-lines('wakes', $nothing-wakes).join("\n"), '');
    $o.say(next-text('let this machine wake it every five minutes', '321 operations wake install'));
    0;
}
