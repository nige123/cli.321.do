# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Host::HostOfARun;

#| The host of one run, the process that outlives the terminal: it waits
#| its turn, runs the session, and keeps the log and the heartbeat.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Trust::Issuers;
use Do321::Run::Host::Stopping;
use Do321::Settings;
use Do321::Run::Host::Words;
use Do321::Words;

constant HOST-VERSION is export = '0.26.3';

#| The runs this one waits behind, oldest first, from evidence alone:
#| a run at work in the same workspace, a run at work for the same
#| agent when the agent's places are all taken, and any run waiting for
#| the same thing that was launched before this one.  Empty: its turn.
sub ahead-of(RunDir $r, IO::Path $home = home-dir() --> List) is export {
    my %me = $r.run;
    my %q = (%me<queue> // {}).Hash;
    my @mine = @(%q<leases> // []).map(*.Str);
    my $could-be-kept-waiting = %q<workspace> || (%q<limit> // 0) > 0 || @mine;
    return () unless $could-be-kept-waiting;
    my $ws = (%me<workspace> // '').Str;
    my $agent = (%me<agent><id> // %me<agent><name> // '').Str;
    my (@ws, @agent, @leased);
    for all-runs($home) -> $o {
        next if $o.id eq $r.id or not $o.hosted;
        my $phase = liveness($o)<phase>;
        next unless $phase eq 'starting' | 'running' | 'held' | 'stopping' | 'blocked' | 'queued';
        # a run still waiting counts only when it was launched first
        next if $phase eq 'queued' and $o.id gt $r.id;
        my %o = $o.run;
        @ws.push($o) if %q<workspace> and $ws ne '' and (%o<workspace> // '') eq $ws;
        @agent.push($o) if (%o<agent><id> // %o<agent><name> // '') eq $agent;
        @leased.push($o) if @mine and @(%o<queue><leases> // []).first({ $_ eq any(@mine) });
    }
    my @behind = (|@ws, |@leased);
    @behind.append(@agent) if (%q<limit> // 0) > 0 and @agent >= %q<limit>;
    @behind.unique(:as(*.id)).sort(*.id).List;
}

#| Why a run waits, in words, from the runs it is behind.
sub queue-reason(RunDir $r, @behind --> Str) is export {
    my %me = $r.run;
    my $ws = (%me<workspace> // '').Str;
    my @in-ws = @behind.grep({ $ws ne '' && (.run<workspace> // '') eq $ws });
    my @mine = @(%me<queue><leases> // []).map(*.Str);
    my @held = @behind.map({ |@(.run<queue><leases> // []) }).grep({ $_ eq any(@mine) }).unique;
    my $names = @behind.map({
        "{.run<agent><displayName> // .run<agent><name> // phrase('host.a-run-with-no-name')} {.short}"
    }).join(', ');
    return they-hold-what-it-needs($names, +@behind, @held.join(', ')) if @held and not @in-ws;
    return they-are-ahead-of-it-in($names, +@behind, $ws) if @in-ws;
    the-agent-works-on-so-many-at-once(%me<agent><displayName> // phrase('host.the-agent-with-no-name'),
        (%me<queue> // {})<limit>, $names, +@behind);
}

#| The host of one run: the process that starts the runtime as its own
#| child, hands it what is said to the run, keeps the run's log and
#| status while it goes, and stops whatever it left behind.
class HostOfARun is export {
    has RunDir $.r;
    has %!run;                  #= what the run was started with
    has %!host;                 #= who hosts it, as written in the run's directory
    has $!reaper;
    has $!log;
    has $!state;
    has $!mu;
    has $!cap;
    has $!capped = 0;
    has @!early;                #= what was said while it waited its turn
    has $!stop-first = False;
    has $!proc;
    has $!receipt-seen = False;
    has $!done;
    has $!child;
    has $!package-id;
    has $!seq = 0;
    has %!seen;
    has $!stop-at;
    has $!escalated = False;
    has $!ended = False;
    has $!send-mu = Lock.new;

    method host(--> Int) {
        with self!cannot-host-it -> $code { return $code }
        self!say-who-hosts-it;
        self!wait-its-turn;
        self!start-the-runtime(self!the-runtime-command);
        # what was said while it waited its turn, in the order it was said
        self.deliver($_) for @!early;
        self!hear-a-signal-as-a-stop;
        my $inbox-loop = self!watch-the-inbox;
        my $beat = self!keep-the-heartbeat;
        self!say-how-it-ended(self!wait-for-the-runtime($inbox-loop, $beat));
        0;
    }

    #| Why this directory cannot be hosted, as the exit code; nothing where it can.
    method !cannot-host-it(--> Int) {
        with unsafe-dir($!r.dir.Str) {
            note phrase('host.the-host-cannot-use-its-directory',
                directory => $!r.dir, why => $_,
                remedy => remedy($!r.dir, $_));
            return 70;
        }
        return 64 unless valid-run-id($!r.id);
        return 64 unless $!r.run-file.e;
        return 64 unless $!r.package-file.e;
        # one host per run: the live marker is taken exclusively
        unless create-exclusive($!r.live-file.Str, '') {
            note phrase('host.the-run-already-has-a-host', run-id => $!r.id);
            return 70;
        }
        Int;
    }

    #| Say who hosts the run: this process, by identity, in the run's own
    #| directory, and as the first line of its log.
    method !say-who-hosts-it() {
        private-umask();
        $!reaper = become-subreaper();
        %!run = $!r.run;
        my %self = proc-stat(my-pid()) // {};
        %!host =
            schema     => SCHEMA-HOST,
            runId      => $!r.id,
            pid        => my-pid(),
            startTicks => %self<start> // 0,
            bootId     => boot-id(),
            pgid       => %self<pgid> // 0,
            sid        => %self<sid> // 0,
            subreaper  => $!reaper,
            version    => HOST-VERSION,
            startedAt  => now-iso();
        write-atomic($!r.host-file, encode-json-pretty(%!host) ~ "\n", :durable);
        $!log = EventLog.new(:path($!r.events-file));
        $!state = RunState.new;
        $!mu = Lock.new;
        # Past the cap the agent's own words are dropped, once said; every
        # other event (tools, controls, the end) is still recorded.
        $!cap = (%*ENV<DO_321_MC_LOG_CAP> // RUN-LOG-CAP).Int;
        $!capped = 0;
        self.record('host', 'host_started', %(
            pid       => my-pid(),
            request   => %!run<request> // '',
            agent     => %!run<agent><id> // '',
            subreaper => $!reaper,
            continues => (%!run<continues> ~~ Associative ?? %!run<continues><runId> // '' !! ''),
            follows   => (%!run<follows> ~~ Associative ?? %!run<follows><runId> // '' !! '')
        ));
    }

    #| One line of the run's log, folded into what is known of the run.
    method record(Str $src, Str $kind, %payload, Str :$at = now-iso()) {
        $!mu.protect({
            if $kind eq 'progress' and (%payload<text> // '') ne '' and $!r.events-file.s > $!cap {
                fold-event($!state, $!log.append('host', 'log_truncated',
                    %( bytes => $!cap, dropping => 'progress text' ))) unless $!capped++;
            }
            else { fold-event($!state, $!log.append($src, $kind, %payload, :$at)) }
        });
    }

    #| Where the run stands, written for whoever looks, with what its processes use.
    method write-status() {
        my %d = $!mu.protect({ status-doc($!state, $!r.id) });
        my @below = descendants(my-pid());
        my ($ticks, $rss) = usage-of(@below);
        %d<usage> = %(
            cpuSeconds => ($ticks / 100).round(0.1),
            rssBytes   => $rss,
            processes  => +@below,
            basis      => phrase('host.usage-is-read-from-proc')
        );
        try write-atomic($!r.status-file, encode-json-pretty(%d) ~ "\n");
    }

    #| Its turn: a run that must wait does so here, before anything runs.
    #| The marker is made before the first look, so two runs launched at
    #| once each see the other waiting and the older goes first.  While it
    #| waits, a stop ends it having done nothing, a resume lets it go now,
    #| and anything else said to it is kept, in order, for when it starts.
    method !wait-its-turn() {
        my $queue = %!run<queue> // {};
        my $could-be-kept-waiting = $queue<workspace> || ($queue<limit> // 0) > 0 || $queue<leases>;
        return unless $could-be-kept-waiting;
        try $!r.queued-file.spurt('');
        my %pkg = (read-json-file($!r.package-file) // {}).Hash;
        my $expires = (%pkg<expiresAt> // '') ne '' ?? (try DateTime.new(%pkg<expiresAt>.Str).Instant) !! Nil;
        my $said = '';
        my $why = phrase('host.its-turn-came');
        loop {
            my @behind = ahead-of($!r, $!r.dir.parent.parent);
            last unless @behind;
            $said = self!say-what-it-waits-behind(@behind, $said);
            self.write-status();
            my $go = self!take-what-was-said-while-it-waits;
            # a package that expires while it waits is put to the runtime, which says so on the receipt
            $go = phrase('host.its-package-expired-while-it-waited') if $expires.defined and now > $expires;
            if $go.defined { $why = $go; last }
            sleep 0.5;
        }
        self.record('host', 'dequeued', %( :$why )) if $said ne '';
        try $!r.queued-file.unlink;
    }

    #| Say what it waits behind, when that has changed; what was said, for next time.
    method !say-what-it-waits-behind(@behind, Str $said --> Str) {
        my $key = @behind.map(*.id).join(',');
        return $said if $key eq $said;
        self.record('host', 'queued', %( behind => @behind.map(*.id).Array, why => queue-reason($!r, @behind) ));
        $key;
    }

    #| What was said to it while it waits, in order.  A stop or a resume
    #| lets it go, and the last of them says why; nothing where it waits on.
    method !take-what-was-said-while-it-waits(--> Str) {
        my $go = Str;
        for take-inbox($!r) -> %t {
            with %t<refused> { self!refuse-what-was-not-read(%t); next }
            my %d = %t<directive>;
            $go = self!hear-while-it-waits(%d) // $go;
        }
        $go;
    }

    #| One thing said while it waits: a stop ends it having done nothing, a
    #| resume lets it go now, and anything else is kept for when it starts.
    method !hear-while-it-waits(%d --> Str) {
        given %d<kind> {
            when 'stop' {
                $!stop-first = True;
                @!early.push(%d);
                return phrase('host.stopped-while-it-waited');
            }
            when 'resume' {
                self.record('host', 'directive_delivered', %(
                    directiveId => %d<directiveId>,
                    kind        => 'resume',
                    text        => '',
                    seq         => 0
                ));
                self.record('host', 'directive_applied', %( directiveId => %d<directiveId> ));
                return phrase('host.asked-to-go-now');
            }
            default {
                @!early.push(%d);
                return Str;
            }
        }
    }

    #| A request in the inbox that could not be read is refused, saying why.
    method !refuse-what-was-not-read(%t) {
        self.record('host', 'directive_refused', %(
            directiveId => %t<directiveId>,
            reason      => phrase('host.the-request-was-not-read', why => %t<refused>)
        ));
    }

    #| The runtime, as its own child, told to go when the host goes.
    method !the-runtime-command(--> List) {
        my $setpriv = </usr/bin/setpriv /bin/setpriv>.first(*.IO.x);
        my @pre = $setpriv ?? ($setpriv, '--pdeathsig', 'TERM', '--') !! ();
        # the receipt names the run as this directory does, so the two agree
        my @argv = |@pre, |runtime-argv(), 'run', '--package', $!r.package-file.Str,
                   '--receipt', $!r.receipt-file.Str, '--history-dir', $!r.dir.Str, '--run-id', $!r.id;
        my $asked = (%!run<harness> // {})<requested> // '';
        @argv.append('--adapter', $asked) if $asked ne '';
        @argv.append('--dossier', dossier-file($!r).Str) if dossier-file($!r).e;
        # a hosted package: the caller's workspace where it is not the
        # package's own, and the receipt a continuation goes on from
        my %wp = (read-json-file($!r.package-file) // {}).Hash;
        my $ws = (%!run<workspace> // '').Str;
        @argv.append('--workspace', $ws) if $ws ne '' and $ws ne ((%wp<workspace> // {})<path> // '').Str;
        @argv.append('--continue', continued-file($!r).Str) if continued-file($!r).e;
        @argv.append('--follows', follows-file($!r).Str) if follows-file($!r).e;
        @argv.append('--stop-first') if $!stop-first;
        @argv.List;
    }

    #| One line the runtime said: an event, the receipt, or an error of the protocol.
    method !hear-the-runtime(Str $line) {
        my $f = try parse-json($line);
        return unless $f ~~ Associative;
        given $f<schema> // '' {
            when SCHEMA-RUN-EVENT {
                self.record('run', $f<kind> // '', ($f<payload> // {}).Hash, :at($f<at> // now-iso()));
            }
            when SCHEMA-RUN-RECEIPT {
                $!receipt-seen = True;
                self.record('host', 'receipt', %(
                    status  => $f<status> // '',
                    summary => $f<summary> // '',
                    file    => $!r.receipt-file.Str
                ));
            }
            when SCHEMA-PROTOCOL-ERROR {
                self.record('host', 'protocol_error', %( code => $f<code> // '', message => $f<message> // '' ));
            }
        }
    }

    #| Start the runtime as this host's own child, and note which process it is.
    method !start-the-runtime(@argv) {
        $!proc = Proc::Async.new(:w, |@argv);
        $!receipt-seen = False;
        $!proc.stdout.lines.tap(-> $line { self!hear-the-runtime($line) });
        $!proc.stderr.tap(-> $s { $*ERR.print($s) });
        $!done = $!proc.start;
        $!child = try await $!proc.ready;
        with $!child {
            %!host<runtimePid> = $!child;
            %!host<runtimeStartTicks> = (proc-stat($!child) // {})<start> // 0;
            write-atomic($!r.host-file, encode-json-pretty(%!host) ~ "\n", :durable);
        }
        my $pkg = (try parse-json($!r.package-file.slurp)) // {};
        $!package-id = $pkg<packageId> // $!r.id;
    }

    #| Hand one directive to the runtime, once, in order; or say why it was not.
    method deliver(%d) {
        $!send-mu.protect({
            my $id = %d<directiveId>;
            if %!seen{$id}++ { self.record('host', 'directive_duplicate', %( directiveId => $id )); return }
            if $!ended {
                self.record('host',
                    'directive_refused', %( directiveId => $id, reason => phrase('host.the-run-has-ended') ));
                return;
            }
            my %w = self!as-a-work-directive(%d, $id);
            my $ok = try { await $!proc.say(to-wire('WorkDirective', %w)); True };
            if $ok {
                self.record('host', 'directive_delivered', %(
                    directiveId => $id,
                    kind        => %d<kind>,
                    text        => %d<text> // '',
                    seq         => $!seq
                ));
                $!stop-at //= now if %d<kind> eq 'stop';
            }
            else {
                $!seq--;
                self.record('host', 'directive_refused',
                    %( directiveId => $id, reason => phrase('host.the-runtime-is-no-longer-listening') ));
            }
        });
    }

    #| The directive as the runtime reads it: numbered in the order it is
    #| handed on, and sealed with its digest.  Called under the send lock.
    method !as-a-work-directive(%d, $id --> Hash) {
        my $kind = %d<kind> eq 'hold' ?? DIRECTIVE-PAUSE !! %d<kind>;
        my %w = doc('WorkDirective',
            schema      => SCHEMA-WORK-DIRECTIVE,
            directiveId => $id,
            packageId   => $!package-id,
            seq         => ++$!seq,
            issuer      => { kind => 'local', id => "{%*ENV<USER> // ''}/{%d<from><client> // 'client'}" },
            issuedAt    => %d<sentAt> // now-stamp(),
            kind        => $kind,
            payload     => { text => %d<text> // '', reason => %d<reason> // '' }
        );
        %w<digest> = directive-digest(%w);
        %w;
    }

    #| A signal to the host is a stop, from the one who sent it
    method !hear-a-signal-as-a-stop() {
        signal(SIGHUP).tap({ });
        signal(SIGTERM, SIGINT).tap(-> $s {
            self.deliver(%(
                directiveId => new-ulid(),
                kind        => 'stop',
                reason      => phrase('host.a-signal-to-the-host', signal => $s.Str),
                from        => { client => 'signal' }
            ));
        });
    }

    #| A stop that the runtime has not honoured in time: signal it, and then harder.
    method !press-a-stop-not-honoured() {
        return unless $!stop-at.defined;
        return if $!escalated;
        return if $!ended;
        return unless now - $!stop-at > STOP-GRACE;
        $!escalated = True;
        with $!child {
            self.record('host', 'escalated', %(
                signal => 'TERM',
                pid    => $_,
                after  => STOP-GRACE
            ));
            send-signal($_, SIGTERM);
            my $c = $_;
            start { sleep KILL-GRACE * 3; send-signal($c, SIGKILL) unless $!ended }
        }
    }

    #| Take what is said to the run while it goes, until it ends.
    method !watch-the-inbox(--> Promise) {
        start {
            # inotify wakes the loop when a request lands; without it, a poll
            my $watch = Watch.new;
            $watch.add($!r.inbox.Str);
            until $!ended {
                self!hand-on($_) for take-inbox($!r);
                self!press-a-stop-not-honoured;
                $watch.wait(200);
            }
            $watch.close;
        }
    }

    #| One request from the inbox, handed to the runtime; or refused, where
    #| it could not be read.
    method !hand-on(%t) {
        return self!refuse-what-was-not-read(%t) with %t<refused>;
        self.deliver(%t<directive>);
    }

    #| The heartbeat also notes every process below the host, so that if
    #| the host itself is killed, what it was running can still be found
    #| and stopped by identity (pid and start time), not by guesswork.
    method !keep-the-heartbeat(--> Promise) {
        start {
            until $!ended {
                # A beat that fails is missed, and the next one is tried:
                # /proc changes under the reader, and one bad read must
                # not end the noting of what a force stop will need.
                try self.write-status();
                try snapshot-tree($!r);
                for ^10 { last if $!ended; sleep 0.2 }
            }
        }
    }

    #| Wait for the runtime to end, then for the two threads beside it; its exit code.
    method !wait-for-the-runtime(Promise $inbox-loop, Promise $beat --> Int) {
        my $res = try await $!done;
        my $exit = $res.defined ?? $res.exitcode !! -1;
        $!send-mu.protect({ $!ended = True });
        try $!proc.close-stdin;
        # The heartbeat and the inbox stop before the sweep: from here on one
        # thread works, so nothing below races the end of the run.
        try await $inbox-loop;
        try await $beat;
        $exit;
    }

    #| Whatever the agent left running below the host is stopped now, and
    #| each process is named: the model's word that it was killed is not
    #| evidence, the kernel's is.
    method !say-how-it-ended(Int $exit) {
        my @swept = sweep(my-pid());
        self.record('host', 'swept', %( processes => @swept ));
        if not $!r.receipt-file.e {
            self.record('host', 'runtime_exited', %( exitCode => $exit, receipt => False ));
            record-ended($!r, %(
                summary    => phrase('host.the-runtime-exited-without-a-receipt', exit-code => $exit),
                exitCode   => $exit,
                lastSeq    => $!log.seq,
                observedBy => 'host'
            ));
        }
        elsif not $!receipt-seen {
            my %rc = $!r.receipt;
            self.record('host', 'receipt', %(
                status  => %rc<status> // '',
                summary => %rc<summary> // '',
                file    => $!r.receipt-file.Str
            ));
        }
        self.record('host', 'host_ended', %( runtimeExit => $exit ));
        self.write-status();
        # Anything still in the inbox now cannot be delivered: say so.
        for take-inbox($!r) -> %t {
            self.record('host', 'directive_refused', %(
                directiveId => %t<directiveId> // %t<directive><directiveId>,
                reason      => phrase('host.the-run-has-ended')
            ));
        }
        $!log.close;
        try $!r.live-file.unlink;
    }
}

#| Note the processes below this host, by identity, for a force stop
#| that has to work without the host.
sub snapshot-tree(RunDir $r) is export {
    my @t = descendants(my-pid()).map(-> $pid {
        my %s = proc-stat($pid) // Nil;
        %s ?? %(
            pid     => $pid,
            start   => %s<start>,
            sid     => %s<sid>,
            pgid    => %s<pgid>,
            command => proc-cmdline($pid).substr(0, 120)
        ) !! Empty
    });
    # A process noted before and still alive is still this run's, though it
    # is no longer found below the host: it was handed to another parent
    # (a task that escaped), or its entry could not be read just now.
    # Dropping it would leave a force stop nothing to stop it by.
    my %now = @t.map({ .<pid> => True });
    my $before = (read-json-file($r.dir.add('tree.json')) // {})<processes>;
    for @($before // []).grep(Associative) -> %p {
        next if %now{%p<pid>} or not same-process((%p<pid> // 0).Int, (%p<start> // 0).Int, '');
        @t.push(%p);
    }
    my %tree =
        at        => now-iso(),
        bootId    => boot-id(),
        processes => @t;
    try write-atomic($r.dir.add('tree.json'), encode-json(%tree) ~ "\n");
}
