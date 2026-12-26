# Copyright Nige Ltd. Author: Nigel Hamilton.
#| An orchestration: one objective, handed to an agent that delegates, and
#| the work it proposes done by other agents, each in a run of its own.
#|
#| The agent that delegates decides; 321 holds it.  Its answer is a plan
#| of units, each an agent, a request, the units it waits for and the one
#| it reviews.  Before anything starts, 321 checks the plan against what
#| that run was given to hand on: an agent outside its team, an agent
#| that needs more than it may hand on, a unit waiting on itself, more
#| units than it may propose, and the plan is refused whole.  Each unit is
#| then an ordinary run launched as `321 start` launches one, granted what
#| that agent would be on its own and nothing outside what may be handed
#| on, spending from what is left of the whole.
#|
#| The orchestration has a host of its own, as a run does: a process in a
#| session of its own that outlives the terminal, keeps its state on disk,
#| and can be stopped, which stops every unit under it.  It ends with a
#| receipt that names each unit's own receipt by its digest and says what
#| it established and what it did not: a unit that says it is done is the
#| agent's word unless a check of 321's decided it.
unit module Do321::Orchestrate;

use Do321::JSON;
use Do321::Protocol;
use Do321::Trust;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Host;
use Do321::Run::Host::Stopping;
use Do321::Run::WorkspaceCopy;
use Do321::Run::CommitOfWork;
use Do321::Run::Resources;
use Do321::Learn;
use Do321::Operations;
use Do321::Clock;
use Do321::Settings;
use Do321::Words;

constant SCHEMA-ORCHESTRATION is export = '321.orchestration.v1';
constant SCHEMA-ORCHESTRATION-RECEIPT is export = 'orchestration-receipt.v1';

# 321's own bounds on a plan (MAX-UNITS, MAX-CONCURRENT, MAX-RETRIES) are
# in Do321::Settings.  One level only: an agent that delegates is never
# on a team.

# what each unit is doing; a unit's run says the rest
constant U-WAITING  is export = 'waiting';
constant U-RUNNING  is export = 'running';
constant U-DONE     is export = 'done';
constant U-FAILED   is export = 'failed';
constant U-SKIPPED  is export = 'skipped';     # what it waited for did not get done
constant U-UNSTARTED is export = 'not started'; # stopped, out of budget or out of time first

class Orch is export {
    has IO::Path $.dir;
    method id(--> Str)    { $!dir.basename }
    method short(--> Str) { $!dir.basename.substr(*-3) }
    method record-file    { $!dir.add('orchestration.json') }
    method state-file     { $!dir.add('state.json') }
    method receipt-file   { $!dir.add('receipt.json') }
    method stop-file      { $!dir.add('stop') }
    method host-file      { $!dir.add('host.json') }
    method log-file       { $!dir.add('host.log') }
    method record(--> Hash)  { (read-json-file(self.record-file) // {}).Hash }
    method state(--> Hash)   { (read-json-file(self.state-file) // {}).Hash }
    method receipt(--> Hash) { (read-json-file(self.receipt-file) // {}).Hash }
}

sub orchestrations-root(IO::Path $home = home-dir() --> IO::Path) is export { $home.add('orchestrations') }

#| Every orchestration under the home, newest first.
sub all-orchestrations(IO::Path $home = home-dir() --> List) is export {
    my $root = orchestrations-root($home);
    return () unless $root.d;
    $root.dir
        .grep({ valid-run-id(.basename) && .d })
        .sort({ $^b.basename cmp $^a.basename })
        .map({ Orch.new(:dir($_)) })
        .List;
}

#| One named by a person: the whole id or an unambiguous ending of it.
sub find-orchestration(Str $name, IO::Path $home = home-dir() --> List) is export {
    my $n = $name.uc;
    my @hit = all-orchestrations($home).grep({ .id eq $n || .id.ends-with($n) });
    return (Orch, phrase('orchestrate.no-orchestration-is-called', :$name)) unless @hit;
    return (Orch, phrase('orchestrate.names-several-orchestrations', :$name, how-many => @hit.elems)) if @hit > 1;
    (@hit[0], Str);
}

# ---------------------------------------------------------------- the plan

#| What bounds a plan: the agent's own ask under 321's.
sub plan-limits(%delegates --> Hash) is export {
    %( maxUnits      => min(MAX-UNITS, (%delegates<maxUnits> // MAX-UNITS).Int),
       maxConcurrent => min(MAX-CONCURRENT, (%delegates<maxConcurrent> // MAX-CONCURRENT).Int),
       maxRetries    => min(MAX-RETRIES, (%delegates<maxRetries> // 1).Int) );
}

#| Every reason a plan cannot be run as proposed, in plain words; empty
#| when it can.  @team is what the package said (agent, needs); nothing
#| outside it is anyone's to hand work to.
sub plan-problems(@units, :@team, :@delegable, :%limits --> List) is export {
    my @why;
    return (phrase('orchestrate.the-plan-has-no-units'),) unless @units;
    if @units > %limits<maxUnits> {
        @why.push(phrase('orchestrate.the-plan-has-too-many-units',
            units => @units.elems, it-may-have => %limits<maxUnits>));
    }
    my %seen;
    for @units -> %u {
        my $id = (%u<id> // '').Str;
        my $is-a-short-name = so $id ~~ /^ <[a..z A..Z 0..9 _ -]> ** 1..40 $/;
        unless $is-a-short-name { @why.push(phrase('orchestrate.a-units-id-is-no-short-name', :$id)); next }
        @why.push(phrase('orchestrate.two-units-are-called', :$id)) if %seen{$id}++;
    }
    for @units -> %u {
        @why.append(problems-of-unit(%u, :@team, :@delegable, :%seen));
    }
    @why.push(phrase('orchestrate.the-units-wait-in-a-circle')) if not @why and cyclic(@units);
    @why.List;
}

#| What is wrong with one unit of a plan: the agent it is for, what it
#| asks, and the units it waits for or reviews.  %seen holds every unit's id.
my sub problems-of-unit(%u, :@team, :@delegable, :%seen --> List) {
    my @why;
    my $id = (%u<id> // '').Str;
    @why.append(problems-of-its-agent($id, (%u<agent> // '').Str, @team, @delegable));
    @why.push(phrase('orchestrate.the-unit-says-nothing-to-do', :$id)) if (%u<request> // '').trim eq '';
    for @(%u<after> // []) -> $a {
        @why.push(phrase('orchestrate.waits-for-one-not-in-the-plan', :$id, other => $a)) unless %seen{$a};
        @why.push(phrase('orchestrate.the-unit-waits-for-itself', :$id)) if $a eq $id;
    }
    with %u<reviews> -> $r {
        @why.push(phrase('orchestrate.reviews-one-not-in-the-plan', :$id, other => $r)) unless %seen{$r};
        @why.push(phrase('orchestrate.the-unit-reviews-itself', :$id)) if $r eq $id;
    }
    @why.List;
}

#| A unit's agent must be on the team, and need nothing that may not be
#| handed on.
my sub problems-of-its-agent(Str $id, Str $agent, @team, @delegable --> List) {
    my $m = @team.first({ (.<agent> // '') eq $agent });
    return (phrase('orchestrate.is-for-one-not-on-the-team', :$id, :$agent),) without $m;
    my @over = @($m<needs> // []).grep({ !is-in($_, @delegable) });
    return () unless @over;
    (phrase('orchestrate.its-agent-needs-what-may-not-be-handed-on', :$id, :$agent, needs => @over.join(', ')),);
}

sub waits-for(%u --> List) { (|@(%u<after> // []), |(%u<reviews>.defined ?? (%u<reviews>,) !! ())).unique.List }

sub cyclic(@units --> Bool) {
    my %deps = @units.map({ .<id> => waits-for($_) });
    my %state;   # 1 visiting, 2 done
    my sub visit($n --> Bool) {
        return False if (%state{$n} // 0) == 2;
        return True if (%state{$n} // 0) == 1;
        %state{$n} = 1;
        for @(%deps{$n} // []) { return True if visit($_) }
        %state{$n} = 2;
        False;
    }
    so %deps.keys.first({ visit($_) }).defined;
}

# ---------------------------------------------------------------- starting

#| Start an orchestration: the objective goes to the agent that delegates,
#| and what it proposes is checked and run, all by a host of its own.
#| Returns (Orch, error).
sub start-orchestration(Str $agent, Str $objective, Str :$workspace = '', Str :$trust-path = '',
                        IO::Path :$home = home-dir(), Str :$via = '321', Str :$package = '',
                        Str :$step = '' --> List) is export {
    return (Orch, phrase('orchestrate.say-what-should-be-done')) if $objective.trim eq '' and $package eq '';
    # On a step, the plan is made knowing the step's dossier, each unit is
    # a step of its own on the same operation, and the end is a report on it.
    my ($on-step, $step-error) = step-to-work-on($step, $workspace);
    return (Orch, $step-error) with $step-error;
    private-umask();
    my $o = try new-orchestration-dir($home);
    return (Orch, $!.message) if $!;
    my %record =
        schema          => SCHEMA-ORCHESTRATION,
        orchestrationId => $o.id,
        agent           => $agent,
        objective       => $objective,
        workspace       => ($workspace ne '' ?? $workspace.IO.absolute.Str !! ''),
        trust           => ($trust-path ne '' ?? $trust-path.IO.absolute.Str !! ''),
        package         => ($package ne '' ?? $package.IO.absolute.Str !! ''),
        |($on-step ne '' ?? (step => $on-step) !! ()),
        launchedBy      => { uid => my-uid(), via => $via },
        launchedAt      => now-to-the-second();
    write-atomic($o.record-file, encode-json-pretty(%record) ~ "\n", :durable);
    write-atomic($o.state-file, encode-json-pretty(%( phase => 'planning', units => {} )) ~ "\n", :durable);
    my $why = spawn($o);
    return ($o, phrase('orchestrate.the-orchestrations-host-did-not-start', :$why)) with $why;
    ($o, Str);
}

#| The address of the step an orchestration is to work on, or why it
#| cannot: ('', Str) when it is on no step.
my sub step-to-work-on(Str $step, Str $workspace --> List) {
    return ('', Str) if $step eq '';
    my $place = place-of($workspace ne '' ?? $workspace.IO.absolute.Str !! '');
    my %r = resolve($place, $step);
    return ('', phrase('orchestrate.the-step-cannot-be-worked-on', :$step, why => %r<error>)) if %r<error>;
    return ('', phrase('orchestrate.it-is-not-a-step', :$step, address => %r<address>, kind => %r<kind>))
        unless %r<kind> eq 'step';
    (%r<address>, Str);
}

#| A private directory of its own for a new orchestration, on a local
#| filesystem; dies saying why when there can be none.
my sub new-orchestration-dir(IO::Path $home --> Orch) {
    private-dir($home);
    my $root = orchestrations-root($home);
    private-dir($root);
    my $weak = weak-filesystem($root.Str) // '';
    die phrase('orchestrate.orchestrations-need-a-local-filesystem', :$root, filesystem => $weak) if $weak ne '';
    my $d = $root.add(new-ulid());
    private-dir($d);
    Orch.new(:dir($d));
}

sub spawn(Orch $o --> Str) {
    my $setsid = </usr/bin/setsid /bin/setsid>.first(*.IO.x) // return phrase('orchestrate.there-is-no-setsid');
    $o.log-file.spurt('') unless $o.log-file.e;
    $o.log-file.chmod(0o600);
    my $p = Proc::Async.new('sh', '-c', 'exec "$1" -f "$@" </dev/null >>"$0" 2>&1', $o.log-file.Str, $setsid,
                            |mission-argv(), 'orchestration', 'host', $o.dir.Str);
    my $res = try await $p.start;
    return phrase('orchestrate.setsid-could-not-be-run', why => $!.message) if $!;
    return phrase('orchestrate.setsid-did-not-start-the-host', code => $res.exitcode) if $res.exitcode != 0;
    Str;
}

#| Ask an orchestration to stop: its host stops every unit still going
#| and starts no more.  Returns an error or Str.
sub request-orchestration-stop(Orch $o,
    Str :$reason = phrase('orchestrate.an-orchestration-stopped-by-a-person') --> Str) is export {
    return phrase('orchestrate.the-orchestration-has-already-ended', status => $o.receipt<status> // '')
        if $o.receipt-file.e;
    write-atomic($o.stop-file, encode-json(%( reason => $reason, at => now-to-the-second() )) ~ "\n", :durable);
    Str;
}

#| Whether the host is alive: its pid and start time still the process.
sub orchestration-phase(Orch $o --> Str) is export {
    return 'ended' if $o.receipt-file.e;
    my %h = (read-json-file($o.host-file) // {}).Hash;
    return 'starting' unless %h;
    same-process(%h<pid>.Int, %h<startTicks>.Int, %h<bootId> // '') ?? 'running' !! 'lost';
}

#| A host that died is started again on the same directory: what ended is
#| kept, what was running is looked at again, nothing done is redone.
sub resume-orchestration(Orch $o --> Str) is export {
    my $p = orchestration-phase($o);
    return phrase('orchestrate.the-orchestration-has-ended') if $p eq 'ended';
    return phrase('orchestrate.the-orchestrations-host-is-running') if $p eq 'running';
    spawn($o);
}

# ---------------------------------------------------------------- the host
#| What a block makes, or the words of why it could not.
my sub made-or-why(&make --> List) {
    my $made = try make();
    $made.defined ?? ($made, '') !! (Nil, $!.message);
}

#| One orchestration being hosted: what was asked, where it has got to,
#| and the stages it goes through.  Every stage that ends the orchestration
#| returns its exit code; one that does not returns nothing.
my class Hosting {
    has Orch $.o;
    has %.rec;                  # the record: what was asked
    has %.st;                   # the state: kept on disk at every change
    has IO::Path $.home;
    has $!planner;              # the run that makes the plan
    has %!wl;                   # the limits of the plan's own package
    has $!deadline = Inf;

    method save { write-atomic($!o.state-file, encode-json-pretty(%!st) ~ "\n", :durable) }
    method make-note(Str $text) { %!st<notes>.push(%( at => now-to-the-second(), :$text )); self.save }
    method end-with(Str $status, Str $why --> Int) { finish($!o, %!st, $status, $why) }

    method host(--> Int) {
        %!st<notes> //= [];
        # 1. the plan: from the agent that delegates, as a run of its own
        with self.ask-for-the-plan  { return $_ }
        with self.wait-for-the-plan { return $_ }
        with self.take-the-plan     { return $_ }
        self.make-each-unit-a-step;
        # 2. the work: each unit when what it waits for is done
        self.work-the-units;
        self.end-with(self.how-it-ended, '');
    }

    method ask-for-the-plan {
        return Nil if (%!st<planner> // '') ne '';
        my ($rd, $err) = (%!rec<package> // '') ne '' ?? self!launch-the-package !! self!launch-the-planner;
        with $err { return self.end-with('denied', phrase('orchestrate.the-plan-could-not-be-asked-for', why => $err)) }
        %!st<planner> = $rd.id;
        %!st<startedAt> = now-to-the-second();
        self.save;
        Nil;
    }

    #| The plan asked for under the package a person gave.
    method !launch-the-package {
        launch-package(
            %!rec<package>.IO,
            workspace => (%!rec<workspace> // ''),
            home      => $!home,
            via       => 'orchestration',
        );
    }

    #| The plan asked of the agent that delegates, given the objective.
    method !launch-the-planner {
        launch-run(
            %!rec<agent>,
            %!rec<objective>,
            workspace     => (%!rec<workspace> // ''),
            home          => $!home,
            via           => 'orchestration',
            orchestration => %( id => $!o.id, unit => 'plan' ),
            step          => (%!rec<step> // ''),
        );
    }

    method wait-for-the-plan {
        $!planner = run-dir(%!st<planner>, $!home);
        my $asked = False;
        until $!planner.receipt-file.e {
            $asked = self!ask-the-planner-to-stop if $!o.stop-file.e and not $asked;
            return self.end-with('failed', phrase('orchestrate.the-plan-was-never-made'))
                if liveness($!planner)<phase> eq 'lost';
            sleep ORCHESTRATE-POLL;
        }
        Nil;
    }

    #| A person stopped the orchestration while its plan was being made, so
    #| the run making it is asked to stop too.  True once asked.
    method !ask-the-planner-to-stop(--> True) {
        try request-stop($!planner,
            reason => phrase('orchestrate.the-orchestration-was-stopped'), client => 'orchestration');
    }

    #| Read the plan from its run's receipt, with the authority it may be
    #| carried out under; a plan that asks for more is refused before
    #| anything starts.
    method take-the-plan {
        my %pr = $!planner.receipt;
        my %wp = (read-json-file($!planner.package-file) // {}).Hash;
        %!st<planReceipt> = %(
            runId         => $!planner.id,
            receiptId     => (%pr<receiptId> // ''),
            receiptDigest => (%pr<receiptDigest> // ''),
            agent         => ((%pr<agent> // {})<id> // ''),
            status        => (%pr<status> // ''),
        );
        return self.end-as-the-plan-did(%pr) if (%pr<status> // '') ne 'completed';
        my @units = @(((%pr<evidence> // {})<delegation> // {})<units> // []).grep(Associative).map(*.Hash);
        my @delegable = @((%wp<capabilities> // {})<delegable> // []);
        my @team = @((%wp<context> // {})<team> // []).grep(Associative);
        my %limits = plan-limits(%( |((load-resolved-manifest(%pr<agent><id> // '') // {})<delegates> // {}) ));
        %!wl = (%wp<capabilities> // {})<limits> // {};
        %!st<authority> = %(
            delegable => [ |@delegable ],
            team      => [ @team.map(*<agent>) ],
            |%limits,
            |((%!wl<maxUsd> // '') ne '' ?? (maxUsd => %!wl<maxUsd>) !! ()),
            |((%!wl<timeout> // '') ne '' ?? (timeout => %!wl<timeout>) !! ()),
        );
        with plan-problems(@units, :@team, :@delegable, :%limits) -> @why {
            return self.refuse-the-plan(@units, @why) if @why;
        }
        self.begin-the-work-on(@units) if not %!st<units> or not %!st<units>.elems;
        Nil;
    }

    #| A plan that was not made ends the orchestration as its run ended.
    method end-as-the-plan-did(%pr --> Int) {
        my $why = (%pr<blockedOn> // '') ne ''
            ?? %pr<blockedOn>
            !! (%pr<summary> // phrase('orchestrate.the-plan-was-not-made'));
        self.end-with((%pr<status> // 'failed') eq 'blocked' ?? 'blocked' !! (%pr<status> // 'failed'), $why);
    }

    method refuse-the-plan(@units, @why --> Int) {
        %!st<plan> = [ |@units ];
        self.end-with('denied', phrase('orchestrate.the-plan-was-refused', why => @why.join('; ')));
    }

    method begin-the-work-on(@units) {
        %!st<plan> = [ |@units ];
        %!st<units> = %( @units.map({ .<id> => %( status => U-WAITING, attempts => [] ) }) );
        %!st<phase> = 'working';
        self.save;
    }

    #| On a step: each unit a step of its own, after the step and after the
    #| units it waits for, made once, in an order that lets each name the
    #| steps before it.
    method make-each-unit-a-step {
        return if (%!rec<step> // '') eq '';
        return if %!st<unitSteps>;
        my $place = place-of(%!rec<workspace> // '');
        my %parent = resolve($place, %!rec<step>, current => %());
        my %made;
        my @todo = @(%!st<plan>);
        while @todo {
            my $i = @todo.first({ waits-for($_).all ∈ %made.keys }, :k) // last;
            my %u = @todo.splice($i, 1)[0];
            my $req = %u<request>.Str.lines.first(*.trim ne '') // %u<request>.Str;
            $req = $req.substr(0, 199) ~ '…' if $req.chars > 200;
            my ($step, $why) = made-or-why({
                new-step($place, %parent<operation><name>, phrase('orchestrate.a-unit-as-a-step',
                    id => %u<id>, agent => %u<agent>,
                    request => $req),
                    after => (%parent<step><n>.Int, |waits-for(%u).map({ %made{$_}<n> })))
            });
            self.make-note(phrase('orchestrate.the-units-could-not-be-made-steps',
                step => %!rec<step>, :$why)) without $step;
            last without $step;
            %made{%u<id>} = $step;
        }
        %!st<unitSteps> = %( %made.map({ .key => .value<address> }) );
        my $unit-steps = %!st<unitSteps>.values.sort.join(', ');
        self.make-note(phrase('orchestrate.each-unit-is-a-step', step => %!rec<step>, :$unit-steps)) if %made;
        self.save;
    }

    method work-the-units {
        $!deadline = (%!wl<timeout> // '') ne ''
            ?? DateTime.new(%!st<startedAt>).Instant + parse-duration(%!wl<timeout>)
            !! Inf;
        loop {
            self.take-in-what-ended;
            self.skip-what-can-no-longer-start;
            my $spent = spent(%!st, $!home, $!planner);
            my $stop = self.why-stop-now($spent);
            self.wind-down($stop) if $stop ne '';
            self.start-what-can($spent) if $stop eq '';
            self.save;
            last unless %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-WAITING | U-RUNNING });
            sleep ORCHESTRATE-POLL;
        }
    }

    method take-in-what-ended {
        my @running = %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-RUNNING });
        self.take-in-the-end-of($_) for @running;
    }

    #| A unit whose run has ended is done, tried again, or failed.  What
    #| it changed in a copy of the workspace comes into the workspace
    #| first, however it ended, as it would have had it worked there.
    method take-in-the-end-of(%u) {
        my %s := %!st<units>{%u<id>};
        my $rd = run-dir(%s<attempts>[*-1]<runId>, $!home);
        my %l = liveness($rd);
        return unless %l<phase> eq 'ended' | 'lost';
        return if self!its-work-must-wait-to-come-in(%s);
        my %rc = $rd.receipt;
        self!keep-how-its-run-ended(%s, %rc, %l<phase>);
        my $why-it-is-not-in = self!bring-in-the-work-of(%u);
        my $it-did-the-work = (%rc<status> // '') eq 'completed' | 'no_change';
        return self!try-it-again-alone(%u, $why-it-is-not-in) if $it-did-the-work and $why-it-is-not-in ne '';
        return self!is-done(%u) if $it-did-the-work;
        return self!try-it-again(%u) if self!may-be-tried-again(%s, %rc);
        self!has-failed(%u);
    }

    #| What the unit's last run left on its receipt, kept with the attempt.
    method !keep-how-its-run-ended(%s, %rc, Str $phase) {
        my %attempt := %s<attempts>[*-1];
        %attempt<status> = $phase eq 'lost' ?? 'lost' !! (%rc<status> // 'unknown');
        %attempt<receiptDigest> = %rc<receiptDigest> if %rc<receiptDigest>;
        %attempt<cost> = %rc<cost> if %rc<cost>;
        %attempt<harness> = (%rc<harness> // {})<name> if %rc<harness>;
        %s<summary> = (%rc<summary> // '').Str;
    }

    #| A run that found nothing to change has done what it was asked, a
    #| review most of all.  What it did change is committed.
    method !is-done(%u) {
        my %s := %!st<units>{%u<id>};
        self!commit-what-it-finished(%u);
        %s<status> = U-DONE;
        self.make-note(phrase('orchestrate.the-unit-is-done',
            id => %u<id>, agent => %u<agent>,
            it-said => first-line(%s<summary>)));
    }

    #| Recovery: a run that failed is tried again, up to the limit.  A run
    #| that was blocked, denied or stopped is an answer, not a fault.
    method !may-be-tried-again(%s, %rc --> Bool) {
        return False unless (%rc<status> // 'failed') eq 'failed';
        return False if %s<attempts>.elems > %!st<authority><maxRetries>;
        not $!o.stop-file.e;
    }

    #| What a failed run left in a copy and could not be brought in goes
    #| with the copy: the next try starts from the workspace as it stands.
    method !try-it-again(%u) {
        my %s := %!st<units>{%u<id>};
        .drop with self!copy-of(%s);
        self.make-note(phrase('orchestrate.the-unit-is-tried-again',
            id => %u<id>, it-said => first-line(%s<summary>)));
        %s<status> = U-WAITING;
    }

    #| What it changed in a copy and could not be brought in is kept
    #| there, and the unit says where.
    method !has-failed(%u) {
        my %s := %!st<units>{%u<id>};
        %s<status> = U-FAILED;
        my $not-in = (%s<attempts>[*-1]<notBroughtIn> // '').Str;
        %s<why> = phrase('orchestrate.what-it-changed-is-kept-in',
            copy => self!copy-of(%s).path, why => $not-in) if $not-in ne '';
        self.make-note(phrase('orchestrate.the-unit-ended',
            id => %u<id>, how => %s<attempts>[*-1]<status>,
            it-said => first-line(%s<summary>)));
    }

    # ---- units that write at once, each in a copy of the workspace

    #| Units that write work at once where more than one unit may run:
    #| each in a copy of the workspace as it stands when it starts.
    method !units-write-at-once(--> Bool) { %!st<authority><maxConcurrent> > 1 }

    #| The copy the unit's last run worked in, or none.
    method !copy-of(%s --> WorkspaceCopy) {
        WorkspaceCopy.named-in((%s<attempts>[*-1]<copy> // {}).Hash);
    }

    #| Work in a copy waits to come in while a run nobody here started is
    #| writing in the workspace itself: two never write there at once.
    method !its-work-must-wait-to-come-in(%s --> Bool) {
        my $copy = self!copy-of(%s);
        return False without $copy;
        so all-runs($!home).first({ is-writing-in($_, $copy.of) });
    }

    #| Bring what the unit changed in its copy into the workspace.
    #| Returns '' once it is in (or it had no copy), or why it no longer
    #| fits.  A copy whose work is in is removed.
    method !bring-in-the-work-of(%u --> Str) {
        my %s := %!st<units>{%u<id>};
        my $copy = self!copy-of(%s);
        return '' without $copy;
        my @held-work = changed-in($copy.of);
        my $why-not = $copy.bring-in;
        if $why-not eq '' {
            %s<attempts>[*-1]<toCommit> = work-to-commit($copy.of, $copy.files-brought-in, @held-work);
            $copy.drop;
            return '';
        }
        %s<attempts>[*-1]<notBroughtIn> = $why-not;
        self.make-note(phrase('orchestrate.the-work-of-a-unit-does-not-fit', id => %u<id>, why => $why-not));
        $why-not;
    }

    # ---- the finished work of a unit is one commit

    #| The finished work of a unit becomes one commit in the workspace:
    #| the files it changed, in the caller's name, for the caller to undo
    #| if they wish.  Where no commit is made, the work stays in the files
    #| and the attempt says why.
    method !commit-what-it-finished(%u) {
        my %attempt := %!st<units>{%u<id>}<attempts>[*-1];
        my %work = (%attempt<toCommit>:delete) // self!what-it-changed-in-the-workspace-itself(%attempt);
        return unless %work<files>;
        return self!leave-it-uncommitted(%u, phrase('orchestrate.it-changed-files-that-held-work',
            files => %work<heldWork>.head(8).join(', '))) if %work<heldWork>;
        my ($commit, $why-not) = CommitOfWork.new(
            workspace => %work<workspace>,
            files     => %work<files>,
            subject   => subject-of(%u),
            body      => self!where-its-commit-came-from(%u, %attempt),
        ).make;
        return self!leave-it-uncommitted(%u, $why-not) with $why-not;
        %attempt<commit> = $commit;
        self.make-note(phrase('orchestrate.the-work-of-a-unit-is-committed',
            id     => %u<id>,
            commit => $commit.substr(0, 12)));
    }

    #| The body of a unit's commit: which unit it was, and the receipt of its run.
    method !where-its-commit-came-from(%u, %attempt --> Str) {
        phrase('orchestrate.where-a-commit-came-from',
            id      => %u<id>,
            agent   => %u<agent>,
            receipt => (%attempt<receiptDigest> // ''));
    }

    #| What a unit that worked in the workspace itself changed there: the
    #| files that differ now and held no work nobody had committed when it
    #| started.  A file that did is left out: it is never committed.
    method !what-it-changed-in-the-workspace-itself(%attempt --> Hash) {
        my $workspace = (run-dir(%attempt<runId>, $!home).run<workspace> // '').Str;
        return {} if $workspace eq '' or not $workspace.IO.add('.git').e;
        my %held-work = @(%attempt<heldWork> // []).map({ $_ => True });
        work-to-commit($workspace, changed-in($workspace).grep({ not %held-work{$_} }), ());
    }

    #| The files of the workspace that hold work nobody has committed, as
    #| a unit is about to start.
    method !work-held-in-the-workspace(--> List) {
        my $workspace = (%!rec<workspace> // '').Str;
        $workspace eq '' ?? () !! changed-in($workspace);
    }

    method !leave-it-uncommitted(%u, Str $why) {
        %!st<units>{%u<id>}<attempts>[*-1]<notCommitted> = $why;
        self.make-note(phrase('orchestrate.the-work-of-a-unit-is-left-uncommitted', id => %u<id>, :$why));
    }

    #| Work that was done beside other work and no longer fits is done
    #| again, alone, in the workspace itself, on what is there now: no
    #| person is left two versions to untangle.  The copy goes.
    method !try-it-again-alone(%u, Str $why) {
        my %s := %!st<units>{%u<id>};
        .drop with self!copy-of(%s);
        %s<alone> = True;
        %s<status> = U-WAITING;
        self.make-note(phrase('orchestrate.the-unit-is-done-again-alone', id => %u<id>));
    }

    #| A unit being done again alone has the workspace to itself: it starts
    #| once no unit is at work in a copy, and nothing starts until it ends.
    method !may-start-beside-what-runs(%u --> Bool) {
        my @at-work-or-waiting = %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-WAITING | U-RUNNING });
        return True unless @at-work-or-waiting.first({ %!st<units>{.<id>}<alone> });
        return False unless %!st<units>{%u<id>}<alone>;
        my @at-work = @at-work-or-waiting.grep({ %!st<units>{.<id>}<status> eq U-RUNNING });
        not @at-work.first({ self!copy-of(%!st<units>{.<id>}).defined });
    }

    #| A unit that waits for one that did not get done will never start.
    method skip-what-can-no-longer-start {
        for %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-WAITING }) -> %u {
            my $d = waits-for(%u).first({ %!st<units>{$_}<status> eq U-FAILED | U-SKIPPED | U-UNSTARTED });
            next unless $d;
            %!st<units>{%u<id>}<status> = U-SKIPPED;
            %!st<units>{%u<id>}<why> = phrase('orchestrate.what-it-waited-for-did-not-get-done', unit => $d);
        }
    }

    #| Why the work should stop now, or '': a person stopped it, the time
    #| allowed ran out, or the budget is spent.
    method why-stop-now($spent) {
        my $stop = $!o.stop-file.e ?? ((read-json-file($!o.stop-file) // {})<reason> // 'stopped') !! '';
        %!st<stoppedBy> = $stop if $stop ne '' and not %!st<stoppedBy>;
        $stop = phrase('orchestrate.the-time-allowed-ran-out') if $stop eq '' and now > $!deadline;
        my $budget-is-spent = %!st<authority><maxUsd>.defined && $spent >= %!st<authority><maxUsd>;
        $stop = phrase('orchestrate.the-budget-is-spent', max-usd => %!st<authority><maxUsd>)
            if $stop eq '' and $budget-is-spent;
        $stop;
    }

    #| Stopping: what waits will not start, and what runs is asked to stop, once.
    method wind-down($stop) {
        for %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-WAITING }) -> %u {
            %!st<units>{%u<id>}<status> = U-UNSTARTED;
            %!st<units>{%u<id>}<why> = $stop;
        }
        %!st<stopping> = $stop;
        for %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-RUNNING }) -> %u {
            my %s := %!st<units>{%u<id>};
            next if %s<attempts>[*-1]<stopAsked>;
            try request-stop(run-dir(%s<attempts>[*-1]<runId>, $!home),
                reason => phrase('orchestrate.the-orchestration-is-stopping', why => $stop),
                client => 'orchestration');
            %s<attempts>[*-1]<stopAsked> = True;
        }
    }

    #| Start each unit whose waiting is over, while there is room to run one more.
    method start-what-can($spent) {
        my $free = %!st<authority><maxConcurrent> - %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-RUNNING }).elems;
        for %!st<plan>.grep({ self!is-ready-to-start($_) }) -> %u {
            last if $free <= 0;
            next unless self!may-start-beside-what-runs(%u);
            $free-- if self.start-the-unit(%u, $spent);
        }
    }

    #| A unit may start once it is waiting and all it waits for is done.
    method !is-ready-to-start(%u --> Bool) {
        return False unless %!st<units>{%u<id>}<status> eq U-WAITING;
        !waits-for(%u).first({ %!st<units>{$_}<status> ne U-DONE }).defined;
    }

    #| Start one unit, with its share of the budget and the time that is
    #| left.  True when it started.
    method start-the-unit(%u, $spent --> Bool) {
        my $left = %!st<plan>.grep({ %!st<units>{.<id>}<status> eq U-WAITING | U-RUNNING }).elems || 1;
        my $share = %!st<authority><maxUsd>.defined ?? max(0, (%!st<authority><maxUsd> - $spent) / $left) !! Nil;
        my $tl = $!deadline == Inf ?? '' !! max(1, ($!deadline - now).Int) ~ 's';
        my $unit-step = ((%!st<unitSteps> // {}){%u<id>} // '');
        my @held-work = self!work-held-in-the-workspace;
        my ($rd, $err) = launch-run(
            %u<agent>,
            request-for(%u, %!st, $!home, :on-steps($unit-step ne '')),
            workspace     => (%!rec<workspace> // ''),
            home          => $!home,
            via           => 'orchestration',
            orchestration => %( id => $!o.id, unit => %u<id> ),
            ceiling       => [ |@(%!st<authority><delegable>) ],
            max-usd       => $share,
            timeout       => $tl,
            step          => $unit-step,
            beside-others => (self!units-write-at-once and not %!st<units>{%u<id>}<alone>),
        );
        my %s := %!st<units>{%u<id>};
        with $err {
            %s<status> = U-FAILED;
            %s<why> = $err;
            self.make-note(phrase('orchestrate.the-unit-could-not-start', id => %u<id>, why => $err));
            return False;
        }
        my %copy = ($rd.run<isolation> // {}).Hash;
        my %where-it-works = %copy ?? (:%copy) !! (heldWork => [ |@held-work ]);
        %s<attempts>.push(%( runId => $rd.id, startedAt => now-to-the-second(), |%where-it-works ));
        %s<status> = U-RUNNING;
        self.make-note(phrase('orchestrate.the-unit-started', id => %u<id>, agent => %u<agent>));
        True;
    }

    method how-it-ended(--> Str) {
        my @st = %!st<plan>.map({ %!st<units>{.<id>}<status> });
        %!st<stoppedBy> ?? 'stopped' !! @st.first({ $_ ne U-DONE }).defined ?? 'failed' !! 'completed';
    }
}

#| `321 orchestration host DIR`: be the host of one orchestration.
sub orchestration-host(Str $dir --> Int) is export {
    my $o = Orch.new(:dir($dir.IO));
    return 2 unless $o.record-file.e;
    return 0 if $o.receipt-file.e;
    my %me = proc-stat(my-pid()) // {};
    my %host =
        pid        => my-pid(),
        startTicks => (%me<start> // 0),
        bootId     => boot-id(),
        startedAt  => now-to-the-second();
    write-atomic($o.host-file, encode-json(%host) ~ "\n", :durable);
    my %rec = $o.record;
    %*ENV<DO_321_TRUST> = %rec<trust> if (%rec<trust> // '') ne '';
    Hosting.new(:$o, :%rec, st => $o.state, home => $o.dir.parent.parent).host;
}

#| A summary's first line, short enough for a line of the screen.
sub first-line(Str $s --> Str) {
    my $l = ($s // '').lines.first(*.trim ne '') // '';
    $l.chars > 140 ?? $l.substr(0, 139) ~ '…' !! $l;
}

sub load-resolved-manifest(Str $id --> Hash) {
    my $cfg = try load-trust(default-trust-path());
    return {} without $cfg;
    my $a = try load-resolved($cfg.resolve($id));
    $a.defined ?? $a.manifest !! {};
}

#| The work of a unit that may be committed: the files it changed, but
#| for 321's own records under .321, and which of them held work nobody
#| had committed before it (such a file is never committed for anyone).
my sub work-to-commit(Str $workspace, @changed, @held-work --> Hash) {
    my @files = @changed.grep({ not .starts-with('.321/') });
    %(
        workspace => $workspace,
        files     => [ |@files ],
        heldWork  => [ |@files.grep({ $_ eq any(@held-work) }) ],
    );
}

#| The first line of what a unit was asked, as the subject of its commit.
my sub subject-of(%u --> Str) {
    my $asked = (%u<request> // '').Str.lines.first(*.trim ne '') // %u<id>.Str;
    $asked.trim.chars > 72 ?? $asked.trim.substr(0, 71) ~ '…' !! $asked.trim;
}

#| Whether a run is at work now, writing in this workspace itself.
my sub is-writing-in(RunDir $run, Str $workspace --> Bool) {
    return False unless $run.hosted;
    my %record = $run.run;
    return False unless (%record<workspace> // '') eq $workspace;
    return False unless @(%record<grants> // []).first({ $_ eq 'repo.write' | 'files.write' | 'shell.run' });
    liveness($run)<phase> eq 'starting' | 'running' | 'held' | 'stopping';
}

#| The request a unit's agent is given: its own, then what the units it
#| waits for reported, as their words (it sees nothing else of them).
sub request-for(%u, %st, IO::Path $home, Bool :$on-steps = False --> Str) {
    my $t = %u<request>.Str;
    my @before = waits-for(%u);
    return $t unless @before;
    # on steps, what the units before it left is in its dossier, as reports
    if $on-steps {
        $t ~= phrase('orchestrate.it-follows-work-it-already-knows', units => @before.join(', '));
        $t ~= as-the-review-of($_) with %u<reviews>;
        return $t;
    }
    $t ~= phrase('orchestrate.it-follows-work-reported-here');
    for @before -> $id {
        my %p = %st<plan>.first({ .<id> eq $id }) // {};
        my %s = %st<units>{$id} // {};
        my %rc = %s<attempts> ?? run-dir(%s<attempts>[*-1]<runId>, $home).receipt !! {};
        my @files = @(((%rc<evidence> // {})<filesChanged>) // []);
        $t ~= phrase('orchestrate.what-a-unit-before-it-reported',
            :$id, agent => %p<agent> // '?',
            it-said => (%s<summary> // phrase('orchestrate.it-left-no-summary')).trim);
        $t ~= phrase('orchestrate.the-files-it-changed', files => @files.head(20).join(', ')) if @files;
    }
    $t ~= as-the-review-of($_) with %u<reviews>;
    $t;
}

#| What a unit that reviews another is told of its part.
my sub as-the-review-of($r --> Str) {
    phrase('orchestrate.you-are-the-review-of', unit => $r);
}

#| What the orchestration has spent, as far as any run reported: the plan
#| and every attempt.  A run that reported no cost adds nothing here, and
#| the receipt says so.
sub spent(%st, IO::Path $home, RunDir $planner --> Numeric) {
    my $usd = ($planner.receipt<cost> // {})<usd> // 0;
    my @attempts = (%st<units> // {}).values.map({ |@(.<attempts> // []) });
    for @attempts -> %a {
        my %c = %a<cost> // (%a<runId> ?? (run-dir(%a<runId>, $home).receipt<cost> // {}) !! {});
        $usd += (%c<usd> // 0);
    }
    $usd;
}

# ---------------------------------------------------------------- the receipt

#| What an orchestration's receipt says of its units and what their runs
#| cost, gathered unit by unit as the receipt is made.
my class ReceiptBeingMade {
    has IO::Path $.home;
    has @.established;
    has @.not;
    has $.usd = 0;
    has $.unreported = 0;
    has $.runs = 0;

    method count-cost(%c) {
        $!runs++;
        if (%c<basis> // 'unreported') eq 'unreported' { $!unreported++ }
        else { $!usd += (%c<usd> // 0) }
    }

    #| One unit as the receipt shows it: what it was asked, how it ended, and each of its attempts.
    method unit(%p, %s --> Hash) {
        my @att = self!attempts-of(%s);
        my $last = @att ?? run-dir(@att.tail<runId>, $!home).receipt !! {};
        self!say-what-it-established(%p, %s, @($last<checks> // []));
        %(
            id       => %p<id>,
            agent    => %p<agent>,
            request  => %p<request>,
            status   => (%s<status> // U-WAITING),
            |(%p<after> ?? (after => [ |@(%p<after>) ]) !! ()),
            |(%p<reviews> ?? (reviews => %p<reviews>) !! ()),
            |((%s<why> // '') ne '' ?? (why => %s<why>) !! ()),
            |((%s<summary> // '') ne '' ?? (summary => %s<summary>) !! ()),
            attempts => [ |@att ],
        );
    }

    method !attempts-of(%s) {
        my @att = @(%s<attempts> // []).map(-> %a {
            my %rc = run-dir(%a<runId>, $!home).receipt;
            self.count-cost(%rc<cost> // {}) if %rc;
            %(
                runId  => %a<runId>,
                status => (%rc<status> // %a<status> // 'unknown'),
                |((%rc<receiptDigest> // '') ne '' ?? (receiptDigest => %rc<receiptDigest>) !! ()),
                |((%rc<harness> // {})<name> ?? (harness => %rc<harness><name>) !! ()),
                |(%rc<cost> ?? (cost => %rc<cost>) !! ()),
                |(%rc<checks> ?? (checks => self!checks-as-shown(@(%rc<checks>))) !! ()),
                |(%a<notBroughtIn> ?? (notBroughtIn => %a<notBroughtIn>) !! ()),
                |(%a<commit> ?? (commit => %a<commit>) !! ()),
                |(%a<notCommitted> ?? (notCommitted => %a<notCommitted>) !! ()),
            );
        });
        @att;
    }

    #| A run's checks as the receipt shows them: each one's name and result.
    method !checks-as-shown(@checks --> Array) {
        [ @checks.map({ %( name => .<name>, result => .<result> ) }) ];
    }

    #| A unit done is established by its receipt; that it did what it was
    #| asked, only where every check 321 ran on it passed.
    method !say-what-it-established(%p, %s, @checks) {
        my $checked = @checks.elems && !@checks.first({ (.<result> // '') ne 'passed' }).defined;
        return unless (%s<status> // '') eq U-DONE;
        my $and-checked = $checked ?? phrase('orchestrate.and-every-check-on-it-passed') !! '';
        @!established.push(phrase('orchestrate.completed-by-its-own-receipt',
            id => %p<id>, agent => %p<agent>) ~ $and-checked);
        return if $checked;
        @!not.push(phrase('orchestrate.whether-it-did-what-it-was-asked', id => %p<id>));
    }

    #| What the whole leaves open: costs nobody reported, and whether the
    #| units' work fits together.
    method say-what-the-whole-leaves-open(Str $status, Int $units) {
        if $!unreported {
            @!not.push(phrase('orchestrate.what-some-runs-cost', unreported => $!unreported, runs => $!runs));
        }
        @!not.push(phrase('orchestrate.whether-the-units-work-fits-together'))
            if $units > 1 and $status eq 'completed';
    }
}

sub finish(Orch $o, %st, Str $status, Str $why --> Int) {
    my $home = $o.dir.parent.parent;
    my %rec = $o.record;
    my $made = ReceiptBeingMade.new(:$home);
    with %st<planReceipt> { $made.count-cost(run-dir(.<runId>, $home).receipt<cost> // {}) }
    my @units;
    for @(%st<plan> // []) -> %p { @units.push($made.unit(%p, (%st<units> // {}){%p<id>} // {})) }
    $made.say-what-the-whole-leaves-open($status, @units.elems);
    my %r = the-orchestration-receipt($o, %rec, %st, $status, $why, @units, $made);
    # the report first: whatever waits on the receipt then finds it there
    try leave-orchestration-report(%rec, %st, %r);
    write-atomic($o.receipt-file, encode-json-pretty(%r) ~ "\n", :durable);
    %st<phase> = 'ended';
    write-atomic($o.state-file, encode-json-pretty(%st) ~ "\n", :durable);
    0;
}

#| The receipt itself: how it ended, each unit, what it all cost, and what it established and did not.
sub the-orchestration-receipt(Orch $o, %rec, %st, Str $status, Str $why, @units, $made --> Hash) {
    my $done = @units.grep(*<status> eq U-DONE).elems;
    my $stopping = (%st<stopping> // '') ne '' ?? "; {%st<stopping>}" !! '';
    my $summary = $why ne '' ?? $why
        !! phrase('orchestrate.how-many-units-are-done', :$done, n => @units.elems) ~ $stopping;
    my %r =
        schema          => SCHEMA-ORCHESTRATION-RECEIPT,
        orchestrationId => $o.id,
        objective       => (%rec<objective> // ''),
        agent           => (%rec<agent> // ''),
        startedAt       => (%st<startedAt> // %rec<launchedAt> // now-to-the-second()),
        endedAt         => now-to-the-second(),
        :$status,
        :$summary,
        |(%st<planReceipt> ?? (plan => %st<planReceipt>) !! ()),
        |(%st<authority> ?? (authority => %st<authority>) !! ()),
        units           => @units,
        cost            => %(
            usd        => $made.usd,
            runs       => $made.runs,
            unreported => $made.unreported,
            basis      => ($made.unreported == $made.runs ?? 'unreported' !! 'harness'),
        ),
        established     => $made.established,
        notEstablished  => $made.not;
    %r<receiptDigest> = digest-of(%r);
    %r;
}

#| On a step, the orchestration's end is a report there: what it came to,
#| in the runtime's words from its receipt, linked to the report each unit
#| left, so the step's dossier reaches the whole of it in one hop.  What
#| the units found stays on their own reports; nothing is copied up.
sub leave-orchestration-report(%rec, %st, %r) {
    return if (%rec<step> // '') eq '';
    my $place = place-of(%rec<workspace> // '');
    my %at = resolve($place, %rec<step>, current => %());
    return if %at<error> or %at<kind> ne 'step';
    my @links;
    my @lines;
    for @(%r<units>) -> %u {
        my $addr = (%st<unitSteps> // {}){%u<id>} // '';
        my %s = $addr ne '' ?? resolve($place, $addr, current => %()) !! %();
        my @t = (%s<kind> // '') eq 'step' ?? reports($place, %s<operation><name>, %s<step><n>.Int) !! ();
        @links.push(%( rel => 'derived_from', to => @t[*-1]<id> )) if @t;
        my $where = $addr ne '' ?? ", {$addr.subst('local/operation/', '')}" !! '';
        @lines.push("%u<id> (%u<agent>): %u<status>" ~ $where);
    }
    add-report($place, %at<operation><name>, %at<step><n>.Int, %(
        headline   => phrase('orchestrate.the-orchestration-came-to',
            status => %r<status>, summary => %r<summary>),
        summary    => @lines.join("\n"),
        status     => %r<status>,
        by         => %( kind => 'runtime', name => '321' ),
        agent      => %rec<agent> // '',
        run        => %( orchestrationId => %r<orchestrationId>, receiptDigest => %r<receiptDigest> ),
        intention  => %( objective => (%rec<objective> // '').substr(0, 400) ),
        unresolved => [ @(%r<notEstablished> // []) ],
        links      => @links,
    ));
}
