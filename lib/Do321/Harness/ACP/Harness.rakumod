# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP::Harness;

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Harness::Reading;
use Do321::Harness::Words;
use Do321::Words;
use Do321::Harness::ACP::Talk;
use Do321::Harness::ACP::OpenCode;

#| One harness driven through the Agent Client Protocol: its name, the
#| command that starts it as an ACP agent, and how it is held to grants.
#| One class serves every such harness.

#| Why a harness with these tools cannot hold a set of grants, or ''.
my sub table-cannot-hold(@grants, %table --> Str) {
    my @known = |%table.keys, CAP-MODEL-TEXT;
    if @grants.sort.first({ $_ !(elem) @known }) -> $c { return phrase('harness.it-has-no-tool-for', capability => $c) }
    '';
}

class ACP does Adapter is export {
    has Str $.id is required;        # its name in 321: how --harness and trust files spell it
    has Str $.title = '';            # how a person reads it
    has Str $.about = '';            # a few words on what it is
    has @.argv is required;          # the command that starts it as an ACP agent, then its arguments
    has Str $.model-flag = '';       # the argument that names a model for one run, '' when it has none
    has Bool $.model-held = False;   # its model for one run is named in what holds it, not by an argument
    # features seen to hold on the harness itself: feature => %( version, on )
    has %.seen;
    method seen-on-harness(--> Hash) { %!seen }
    has @.providers;                 # whose models it reaches, when that is one provider
    has Str $.binary = '';           # replaces the command (tests, or a pinned path)
    has @.prefix;                    # arguments before the agent's own (tests)
    has Numeric $.kill-wait = 15;
    has $.stderr;
    has %.env;                       # replaces the environment when given (tests)
    # how its own configuration holds it to a set of grants:
    # (@grants, IO::Path $dir, :@providers, :$model) --> %( argv, env )
    has &.hold;
    has %.tools;                     # the grants it has a tool for, when it can be held
    has &.ready;                     # why it is installed and still cannot run, or '': ($path) --> Str
    has @.hold-flags;                # the arguments that means adds, for the check against its --help
    has &.lacking;                   # why that means would not hold on this machine now, or ''
    has &.reaches;                   # whose models it reaches when that follows its sign-in: ($path) --> List
    has $!reached;

    #| Whose models it reaches: the one provider it is made for, or those
    #| it is signed in to on this machine, asked once.
    method reached(--> List) {
        return @!providers.List if @!providers or !&!reaches.defined;
        $!reached //= do { my $path = self.executable; $path ne '' ?? &!reaches($path).List !! () };
    }

    method name(--> Str) { $!id }
    method label(--> Str) { $!title ne '' ?? $!title !! $!id }
    method note(--> Str) {
        return $!about if $!about ne '';
        phrase((&!hold.defined)
            ?? 'harness.through-the-agent-client-protocol.held'
            !! 'harness.through-the-agent-client-protocol.not-held');
    }

    method !bin(--> Str) { $!binary ne '' ?? $!binary !! @!argv[0] }
    method executable(--> Str) {
        my $bin = self!bin;
        my $path = $bin.contains('/') ?? ($bin.IO.f ?? $bin.IO !! IO::Path) !! on-path($bin);
        $path.defined ?? $path.Str !! '';
    }
    method command-name(--> Str) { @!argv[0] }
    method help-argv(--> List) { ('--help',) }
    method flags-used(--> List) {
        (|@!argv[1 .. *].grep(*.starts-with('-')), |($!model-flag ne '' ?? ($!model-flag,) !! ()), |@!hold-flags).List
    }

    method detect(--> Detection) {
        my $path = self.executable;
        return Detection.new(:reason("{self!bin} is not on PATH")) if $path eq '';
        return Detection.new(:available, :version<unknown>) if @!prefix;
        my $p = try run $path, '--version', :out, :err;
        return Detection.new(:available, :version<unknown>) if $! or not $p.defined;
        my $out = $p.out.slurp(:close); $p.err.slurp(:close);
        my $version = $p.exitcode == 0 && $out.trim ne '' ?? first-line($out.trim, 80) !! 'unknown';
        my $why = &!ready.defined ?? &!ready($path) !! '';
        return Detection.new(:$version, :reason($why)) if $why ne '';
        Detection.new(:available, :$version);
    }

    method enforcement(--> Hash) {
        my @held = FEAT-STRUCTURED-OUTPUT, FEAT-TIMEOUT, FEAT-EVENT-STREAM, FEAT-GRACEFUL-STOP;
        @held.push(FEAT-TOOL-ALLOWLIST) if &!hold.defined;
        my %yes = @held.map({ $_ => True });
        %( features().map({ $_ => so %yes{$_} }) );
    }
    method cannot-hold(@grants --> Str) { &!hold.defined ?? table-cannot-hold(@grants, %!tools) !! '' }
    method lacks(Str $feature --> Str) { $feature eq FEAT-TOOL-ALLOWLIST && &!lacking.defined ?? &!lacking() !! '' }

    method via(--> Str) { 'acp' }
    # the result document is read and checked by 321 after it is written
    method enforced-by(--> Hash) { %( FEAT-STRUCTURED-OUTPUT, '321' ) }

    method manifest(--> Hash) {
        # The protocol carries a session's cost when the agent chooses to
        # say it, and no count of tokens spent: neither is promised.
        %(
            providers  => [ |self.reached ],
            access     => 'harness',
            sets-model => ($!model-flag ne '' || $!model-held),
            efforts    => [],
            reports    => %( usd => False, tokens => False ),
            spend-cap  => False,
        )
    }

    #| The harness's own configuration for this run, in a directory of the
    #| run's own: the directory and what holds the harness there, or, where
    #| it could not be written, the outcome of a run never started.
    method !hold-it-for-this-run(Spec $spec --> List) {
        return (IO::Path, %()) unless &!hold.defined;
        my $dir = $*TMPDIR.add("321-{$!id}-{$*PID}-{now.Num.Int}-{(^1e6).pick}");
        my %held = (try {
            $dir.mkdir(0o700);
            &!hold($spec.grants, $dir, :providers(self.reached), :model(held-model($spec)))
        }) // %();
        return ($dir, %held) if %held;
        # never run unheld what was placed here because it would be held
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push($!
            ?? phrase('harness.its-configuration-could-not-be-written.why', harness => self.name, why => $!.message)
            !! phrase('harness.its-configuration-could-not-be-written', harness => self.name));
        with $dir { my $rm = try run 'rm', '-rf', '--', .Str, :err; try $rm.err.slurp(:close) with $rm }
        ($dir, $out);
    }

    #| A harness that did not start.
    method !did-not-start($e --> Outcome) {
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push(phrase('harness.process-did-not-start', harness => self.name, why => $e.message));
        $out;
    }

    #| Wait for the conversation to be over and the harness to leave; ask
    #| it to stop, then end it, where the run is stopped first.  Gives its
    #| exit code.
    method !wait-for-its-end($proc, $started, Promise $over, Cancel $cancel, &ask-it-to-stop --> Int) {
        my $done = Promise.new;
        start { my $r = try await $started; $done.keep($r // Any) }
        await Promise.anyof($over, $done, $cancel.promise);
        # a stop is asked for in the protocol's own words first, so the agent ends its turn
        if $cancel.done and $done.status !~~ Kept {
            ask-it-to-stop();
            await Promise.anyof($over, $done, Promise.in($!kill-wait));
        }
        unless $done.status ~~ Kept {
            # the conversation is over: closing its input is how an agent is told to leave
            try $proc.close-stdin;
            await Promise.anyof($done, Promise.in(2));
            try $proc.kill(SIGTERM) unless $done.status ~~ Kept;
            await Promise.anyof($done, Promise.in($!kill-wait));
            try $proc.kill(SIGKILL) unless $done.status ~~ Kept;
        }
        my $result = await $done;
        my $exit = $result.defined ?? $result.exitcode !! -1;
        $exit;
    }

    #| What the agent said, the tools it was refused, and what it cost, on a fresh outcome.
    method !take-what-it-said($said, $denials, $turns, $usd --> Outcome) {
        # no session is handed on: whether one can be taken up again is the
        # agent's to say, and is not claimed
        my $out = Outcome.new;
        $out.final-words = cap-tail($said.join("\n\n"), 32 * 1024);
        $out.denials = [ |$denials ];
        # Money is the agent's own figure or it is unreported: never a guess.
        my $reported = $usd.defined;
        $out.cost = doc('Cost',
            usd    => $reported ?? $usd !! 0,
            turns  => $turns,
            tokens => 0,
            basis  => $reported ?? COST-HARNESS !! COST-UNREPORTED,
        );
        $out;
    }

    #| Its last message, as the answer in the shape asked for where it is
    #| one; else that message's first line is the summary.  Gives the
    #| answer and what is wrong with it.
    method !take-its-answer(Outcome $out, $said, Spec $spec --> List) {
        my $last = $said.tail // '';
        my $problem = $spec.output-schema ne '' ?? result-problem($last, $spec.output-schema) !! '';
        my $doc = try parse-json($last.trim);
        if $doc ~~ Associative and $problem eq '' {
            $out.summary = str-of($doc<summary>);
            $out.blocked-on = str-of($doc<blocked_on>);
            my @conditions = @($doc<conditions> // []).grep(Associative);
            $out.conditions = [ @conditions.map({ %( met => so .<met>, proof => str-of(.<proof>) ) }) ];
        }
        else { $out.summary = first-line($last, 300) }
        ($doc, $problem);
    }

    #| How the attempt ended, by the first of these that is so: it used a
    #| tool no grant covers; it was stopped; the harness said it failed; it
    #| left before its turn finished; the turn ended other than as
    #| finished; it gave no answer in the shape asked for; it stopped to
    #| ask; nothing to change; done.
    method !say-how-it-ended(Outcome $out, $doc, Str $problem, Str $outside, Cancel $cancel, Str $failure, $finished,
                             Str $stop, Int $exit, Str $err) {
        if $outside ne '' {
            # before a stop of 321's own making is read as the person's
            $out.status = STATUS-FAILED; $out.end-reason = 'outside_grants';
            $out.errors.push(phrase('harness.used-a-tool-no-grant-covers', harness => self.name, tool => $outside));
        }
        elsif $cancel.done {
            $out.status = STATUS-STOPPED; $out.end-reason = 'cancelled';
            $out.summary = phrase('harness.stopped-before-the-harness-finished') if $out.summary eq '';
        }
        elsif $failure ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push("{self.name}: $failure");
        }
        elsif not $finished {
            $out.status = STATUS-FAILED; $out.end-reason = $exit != 0 ?? 'process_failed' !! 'no_result';
            $out.errors.push($exit != 0 ?? phrase('harness.exited-with', :$exit, its-last-words => cap-tail($err, 2048))
                                        !! phrase('harness.left-before-finishing-its-turn'));
        }
        elsif $stop ne 'end_turn' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push(the-turn-ended-otherwise(self.name, $stop));
        }
        elsif $problem ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'no_result';
            $out.errors.push(phrase('harness.no-result-document.asked-twice', harness => self.name, :$problem));
        }
        elsif $doc ~~ Associative and str-of($doc<status>) eq 'blocked' {
            $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked';
        }
        elsif $doc ~~ Associative and str-of($doc<status>) eq 'no_change' {
            $out.status = STATUS-NO-CHANGE; $out.end-reason = 'no_change';
        }
        else { $out.status = STATUS-COMPLETED; $out.end-reason = 'completed' }
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $start = now;
        my $talk = self!conversation-for($spec, $ctl);
        my ($dir, $held) = self!hold-it-for-this-run($spec);
        return $held if $held ~~ Outcome;
        LEAVE { with $dir { my $rm = try run 'rm', '-rf', '--', .Str, :err; try $rm.err.slurp(:close) with $rm } }
        my %more = |$spec.hook-env, |%($held<env> // {});
        my $proc = Proc::Async.new(:w, |launch-argv(self!bin, self!argv-for($spec, $held), %!env, %more,
            # one that does not say whose models it reaches is left the keys it may need
            unset => (self.reached ?? foreign-keys(self.reached) !! ())));
        my $err = '';
        my $lock = Lock.new;
        my $over = Promise.new;
        my sub send(@lines) { for @lines -> $l { $ctl.delivered.('acp', $l ~ "\n"); try $proc.print($l ~ "\n") } }
        $proc.stdout.lines.tap(-> $l {
            $lock.protect({
                send($talk.line($l));
                $over.keep(True) if $talk.finished and $over.status ~~ Planned;
            });
        });
        # An ACP agent's standard output is the protocol, so its standard
        # error is its log: kept for the run's errors when it fails, never
        # printed under the screen while it works.
        $proc.stderr.tap(-> $s { $err ~= $s });
        my $started = try $proc.start(|($spec.workspace ne '' ?? (:cwd($spec.workspace)) !! ()));
        return self!did-not-start($!) if $!;
        $lock.protect({ send($talk.open) });
        my $exit = self!wait-for-its-end($proc, $started, $over, $cancel, -> { $lock.protect({ send($talk.cancel) }) });
        my ($session, $said, $failure, $finished, $stop, $outside, $denials, $turns, $usd) = $lock.protect({
            ($talk.session, $talk.said.List, $talk.failure, $talk.finished, $talk.stop-reason, $talk.outside,
             $talk.denials.List, $talk.turns, $talk.usd)
        });
        my $out = self!take-what-it-said($said, $denials, $turns, $usd);
        my ($doc, $problem) = self!take-its-answer($out, $said, $spec);
        self!say-how-it-ended($out, $doc, $problem, $outside, $cancel, $failure, $finished, $stop, $exit, $err);
        self!say-what-it-cost($ctl, $turns, $usd, $start);
        $out;
    }

    #| The run's cost as the agent gave it, and how long it took.  The
    #| protocol counts no tokens, and the money is there only where the
    #| agent said it.
    method !say-what-it-cost(Control $ctl, $turns, $usd, $start) {
        $ctl.emit.(EVENT-COST, %(
            turns      => $turns,
            tokens     => 0,
            durationMs => ((now - $start) * 1000).Int,
            |($usd.defined ?? (:$usd) !! ()),
        ));
    }

    #| The conversation this run will have with the agent.
    method !conversation-for(Spec $spec, Control $ctl --> ACPTalk) {
        ACPTalk.new(
            :$ctl,
            :cwd($spec.workspace ne '' ?? $spec.workspace !! $*CWD.Str),
            :prompt($spec.prompt),
            :schema($spec.output-schema),
            :grants($spec.grants),
            :label(self.label),
        );
    }

    #| Its arguments for this run: its own, what holds it to the grants,
    #| and the model asked for where it takes one by argument.
    method !argv-for(Spec $spec, $held) {
        my @model = $!model-flag ne '' && $spec.model ne '' ?? ($!model-flag, $spec.model) !! ();
        [ |@!prefix, |@!argv[1 .. *], |@($held<argv> // []), |@model ];
    }
}
