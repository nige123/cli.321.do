# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Host::Stopping;

#| Stopping a run's host: asking it to stop, making it stop, and sweeping
#| up what a host that is gone left behind.

use Do321::Sys;
use Do321::Run::Dir;
use Do321::Settings;
use Do321::Run::Host::Words;
use Do321::Words;

#| Stop every process below $root: SIGTERM, a grace period, then SIGKILL
#| for what remains.  Returns what was found and what it took.
sub sweep(Int $root, Int :$grace = KILL-GRACE --> List) is export {
    my %found;
    for descendants($root) -> $pid {
        my %s = proc-stat($pid) // next;
        %found{$pid} = %(
            pid     => $pid,
            start   => %s<start>,
            command => proc-cmdline($pid).substr(0, 200),
            signal  => 'TERM'
        );
        send-signal($pid, SIGTERM);
    }
    my $deadline = now + $grace;
    while %found and now < $deadline {
        last unless %found.values.grep({ same-process(.<pid>, .<start>, '') });
        sleep 0.1;
    }
    for %found.values -> %p {
        if same-process(%p<pid>, %p<start>, '') { send-signal(%p<pid>, SIGKILL); %p<signal> = 'KILL' }
    }
    # whatever a TERM let fork in the meantime
    for descendants($root) -> $pid {
        my %s = proc-stat($pid) // next;
        send-signal($pid, SIGKILL);
        %found{$pid} //= %(
            pid     => $pid,
            start   => %s<start>,
            command => proc-cmdline($pid).substr(0, 200),
            signal  => 'KILL'
        );
    }
    %found.values.sort(*<pid>).map({ %(
        pid     => .<pid>,
        command => .<command>,
        signal  => .<signal>
    ) }).List;
}

#| Ask a run to stop through its inbox.  Returns (directive id, error).
sub request-stop(RunDir $r, Str :$reason = phrase('host.stopped-from-mission-control'),
                 Str :$client = 'mission-control' --> List) is export {
    my %l = liveness($r);
    return (Str, phrase('host.it-has-already-ended', outcome => %l<outcome>)) if %l<phase> eq 'ended';
    return (Str, "it is lost: {%l<why>}") if %l<phase> eq 'lost';
    my $id = try send-directive($r, 'stop', :$reason, :$client);
    return (Str, $!.message) if $!;
    ($id, Str);
}

#| Stop a run without its host's help: verify the host is the process
#| host.json names, then stop it and everything below it.  When the host
#| is already gone, stop only processes still in its session, each
#| checked against the kernel.  Never a pid whose start time differs,
#| never anything outside the run.  Records ended.json with the basis.
sub force-stop(RunDir $r --> Hash) is export {
    my %l = liveness($r);
    # Ended and swept by its host: nothing to do.  Ended but unswept (the
    # host died before it could look for leftovers) still gets the sweep.
    if %l<phase> eq 'ended' and not %l<unswept> {
        return %(done => False,
            why => phrase('host.it-has-already-ended', outcome => %l<outcome>));
    }
    my %h = $r.host;
    my @signalled;
    if %h and same-process(%h<pid>.Int, %h<startTicks>.Int, %h<bootId> // '') { @signalled = stop-its-host(%h) }
    elsif %h and (%h<bootId> // '') eq boot-id() { @signalled = stop-what-the-gone-host-left($r, %h) }
    sleep 0.3;
    my $recorded = $r.receipt-file.e ?? False !! record-ended($r, %(
        summary       => @signalled
                             ?? phrase('host.stopped-by-force-with-no-receipt')
                             !! phrase('host.the-host-was-gone-and-nothing-ran'),
        hostPid       => %h<pid> // Nil,
        lastHeartbeat => ($r.status<heartbeatAt> // ''),
        signalled     => @signalled,
        observedBy    => 'force-stop'
    ));
    try $r.live-file.unlink;
    %(
        done      => True,
        signalled => @signalled,
        recorded  => $recorded,
        receipt   => $r.receipt-file.e
    );
}

#| Its host is still the process host.json names: take everything below
#| it, then ask it to end, and end it if it has not within the grace.
sub stop-its-host(%h --> Array) {
    my $hp = %h<pid>.Int;
    my @signalled = sweep($hp);
    send-signal($hp, SIGTERM);
    my $deadline = now + KILL-GRACE;
    sleep 0.1 while now < $deadline && same-process($hp, %h<startTicks>.Int, '');
    my $sig = 'TERM';
    if same-process($hp, %h<startTicks>.Int, '') { send-signal($hp, SIGKILL); $sig = 'KILL' }
    @signalled.push(%(
        pid     => $hp,
        command => phrase('host.the-run-host'),
        signal  => $sig
    ));
    @signalled;
}

#| The host is gone.  What it ran may still be alive: every process
#| its last snapshot named that is still that same process, and
#| every process in the host's session or in a session one of those
#| led (a background task that set up its own).
sub stop-what-the-gone-host-left(RunDir $r, %h --> Array) {
    my @signalled;
    for what-the-gone-host-left($r, %h) -> $pid {
        my $cmd = proc-cmdline($pid).substr(0, 200);
        next unless send-signal($pid, SIGKILL);
        @signalled.push(%(
            pid     => $pid,
            command => $cmd,
            signal  => 'KILL'
        ));
    }
    @signalled;
}

#| Its processes still alive, by pid, lowest first: never this one.
sub what-the-gone-host-left(RunDir $r, %h --> List) {
    my %tree = (read-json-file($r.dir.add('tree.json')) // {}).Hash;
    my %sids;
    %sids{%h<sid>.Int} = True if (%h<sid> // 0) > 1;
    my %kill;
    for @(%tree<processes> // []) -> %p {
        next unless same-process(%p<pid>.Int, %p<start>.Int, '');
        %kill{%p<pid>.Int} = True;
        %sids{%p<sid>.Int} = True if %p<sid>.Int == %p<pid>.Int;    # it leads its own session
    }
    for '/proc'.IO.dir.grep({ .basename ~~ /^ \d+ $/ }) -> $d {
        my %s = proc-stat($d.basename.Int) // next;
        %kill{%s<pid>} = True if %sids{%s<sid>} and %s<pid> != my-pid();
    }
    %kill.keys.map(*.Int).sort.eager.List;
}
