# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Command;

#| The quick way to teach 321 a new harness: a command-line agent that
#| takes a prompt and prints its answer.
#|
#| A harness adapter has two halves.  One is the same for every such
#| command: find it, start it, hand it the prompt, read what it prints,
#| stop it when asked, and turn its last words into a result.  That half
#| is here.  The other is what only its author knows: its name, its
#| command line, what it really enforces, and what its output means.  A
#| new harness is a class that says those four things.
#|
#|     class Acme is CommandHarness {
#|         method name(--> Str)     { 'acme' }
#|         method label(--> Str)    { 'Acme Agent' }
#|         method command(--> Str)  { 'acme' }
#|         method args(Spec $s --> List) { ('run', '--quiet', |self.model-args($s, '--model')) }
#|         method enforcement(--> Hash) { self.claims(FEAT-TIMEOUT, FEAT-GRACEFUL-STOP) }
#|     }
#|
#| Claim only what the harness does.  A feature left out of `claims` is
#| not enforced, and a package that needs it is never placed here: that
#| is the safe direction, and the one a new adapter should start from.
#| docs/harness-authors.md walks through the rest.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Harness::Reading;
use Do321::Harness::Words;
use Do321::Words;

#| What a run has said so far.  `read` is handed one of these with each
#| line the harness prints, and tells it what the line meant.
class Reading is export {
    has Control $.ctl;
    has @.said;                    # the agent's messages, in order
    has Str $.session = '';        # the harness's own name for this conversation
    has Int $.tokens = 0;
    has Int $.turns = 0;
    has $.usd;                     # undefined until the harness reports money
    has Str $.failure = '';
    has Bool $.finished = False;

    method !emit(Str $kind, %p) { $!ctl.emit.($kind, %p) with $!ctl }

    #| The agent said this.  The last thing said is the run's result.
    method said-text(Str $text) {
        my $t = $text.trim;
        return if $t eq '';
        @!said.push($t);
        self!emit(EVENT-PROGRESS, %( text => cap-tail($t, 500) ));
    }
    #| The agent used a tool: what kind, and on what.
    method tool(Str $tool, Str $target = '') {
        self!emit(EVENT-TOOL-CALL, %( :$tool, target => first-line($target, 60) ));
    }
    #| Something worth showing a person that is not the agent speaking.
    method notice(Str $text) { self!emit(EVENT-PROGRESS, %( notice => first-line($text, 160) )) }
    #| The harness's own id for the conversation, so a later attempt can go on with it.
    method session-is(Str $id) { $!session = $id }
    #| Figures the harness reported.  Say only what it said: money never
    #| reported stays unreported, and is never shown as nothing.
    method add-tokens(Int $n) { $!tokens += $n }
    method add-turn() { $!turns++ }
    method cost-usd(Numeric $usd) { $!usd = ($!usd // 0) + $usd }
    #| The harness said it failed, in its own words.
    method failed(Str $why) { $!failure = $why ne '' ?? $why !! phrase('harness.the-harness-reported-a-failure') }
    #| The harness said its turn is over.  Only matters where `needs-finish` is True.
    method finish() { $!finished = True }
}

class CommandHarness does Adapter is export {
    has Str $.binary = '';           # '' means `command`; a test names a stand-in here
    has Numeric $.kill-wait = 15;
    has $.stderr;
    has %.env;                       # replaces the environment when given (tests)

    # ---- what an author says ------------------------------------------------

    my sub unsaid(Str $what) { die phrase('harness.an-adapter-must-say-its', :$what) }
    #| Its name in 321: a short lower-case word, as trust files and --harness spell it.
    method name(--> Str) { unsaid('name') }
    #| The command a person would type, as found on PATH.
    method command(--> Str) { unsaid('command') }
    #| Its arguments for one attempt, after the command itself.
    method args(Spec $spec --> List) { unsaid('args') }
    #| What it really enforces: `self.claims(FEAT-..., ...)`.  Nothing, until said.
    method enforcement(--> Hash) { self.claims() }
    #| How its version is asked for.
    method version-argv(--> List) { ('--version',) }
    #| '' when it can run now; else why not, in a few words ("not logged in").
    method ready(Str $path --> Str) { '' }
    #| Where the prompt goes: on standard input (the default, and the safe
    #| one: a prompt on a command line shows in every process list), or as
    #| the last argument.
    method prompt-on-stdin(--> Bool) { True }
    #| One line of what it printed.  By default every line is something the
    #| agent said; a harness that prints events overrides this.
    method read(Str $line, Reading $r) { $r.said-text($line) }
    #| True when a clean exit is not enough and the harness must say its
    #| turn finished (`$r.finish`): a stream that can end early and exit 0.
    method needs-finish(--> Bool) { False }
    #| True when 321 should hold the result document itself: where a
    #| package gives a schema and the last message is not that document,
    #| the agent is asked once more, in the same conversation.  Only for a
    #| harness with no schema of its own that can continue a session; it
    #| is what lets it claim structured_output, held `by 321`.
    method asks-again(--> Bool) { False }
    method enforced-by(--> Hash) { self.asks-again ?? %( FEAT-STRUCTURED-OUTPUT, '321' ) !! %() }
    #| Extra environment for the harness, by name.
    method extra-env(Spec $spec --> Hash) { %() }

    # ---- helpers for the author ---------------------------------------------

    #| An enforcement map: the named features True, every other False.
    method claims(*@features --> Hash) {
        my %yes = @features.map({ $_ => True });
        %( features().map({ $_ => so %yes{$_} }) );
    }
    #| The flag and the model for this attempt, or nothing when none is pinned.
    method model-args(Spec $spec, Str $flag --> List) { $spec.model ne '' ?? ($flag, $spec.model) !! () }
    #| The same for an effort setting.
    method effort-args(Spec $spec, Str $flag --> List) { $spec.effort ne '' ?? ($flag, $spec.effort) !! () }

    # ---- the shared half ----------------------------------------------------

    method !bin(--> Str) { $!binary ne '' ?? $!binary !! self.command }
    method executable(--> Str) {
        my $bin = self!bin;
        my $path = $bin.contains('/') ?? ($bin.IO.f ?? $bin.IO !! IO::Path) !! on-path($bin);
        $path.defined ?? $path.Str !! '';
    }
    method command-name(--> Str) { self.command }

    method detect(--> Detection) {
        my $path = self.executable;
        return Detection.new(:reason("{self!bin} is not on PATH")) if $path eq '';
        my $p = try run $path, |self.version-argv, :out, :err;
        return Detection.new(:available, :version<unknown>) if $! or not $p.defined;
        my $out = $p.out.slurp(:close); $p.err.slurp(:close);
        my $version = $p.exitcode == 0 && $out.trim ne '' ?? first-line($out.trim, 80) !! 'unknown';
        my $why = self.ready($path);
        return Detection.new(:$version, :reason($why)) if $why ne '';
        Detection.new(:available, :$version);
    }

    #| What it can be asked for.  The default asks for nothing: no model
    #| or effort is named, and no money is reported.
    method manifest(--> Hash) {
        %(
            providers  => [],
            access     => 'harness',
            sets-model => False,
            efforts    => [],
            reports    => %( usd => False, tokens => False ),
            spend-cap  => False,
        )
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my ($out, $last) = self.run-once($cancel, $spec, $ctl);
        my $answered = so $out.end-reason eq 'completed' | 'blocked' | 'no_change';
        return $out unless self.asks-again;
        return $out if $spec.output-schema eq '';
        return $out unless $answered;
        my $problem = result-problem($last, $spec.output-schema);
        if $problem ne '' and $out.session-ref ne '' and not $spec.no-state and not $cancel.done {
            my ($o2, $l2) = self.ask-once-more($cancel, $spec, $ctl, $out, $problem);
            return $o2 unless $o2.end-reason eq 'completed' | 'blocked' | 'no_change';
            ($out, $problem) = ($o2, result-problem($l2, $spec.output-schema));
        }
        if $problem ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'no_result';
            my $twice = $out.session-ref ne '' && !$spec.no-state;
            $out.errors.push(phrase($twice
                ?? 'harness.no-result-document.asked-twice'
                !! 'harness.no-result-document.not-asked-twice', harness => self.name, :$problem));
        }
        $out;
    }

    #| The result was not the document asked for: the same conversation is
    #| asked once more, and both turns' cost and words are the run's.
    method ask-once-more(Cancel $cancel, Spec $spec, Control $ctl, Outcome $out, Str $problem --> List) {
        $ctl.emit.(EVENT-PROGRESS, %( notice => phrase('harness.not-the-document-asking-once-more', :$problem) ));
        my $again = $spec.clone(:session-ref($out.session-ref),
            :prompt(phrase('harness.reply-with-the-document-alone', :$problem, schema => $spec.output-schema)));
        my ($o2, $l2) = self.run-once($cancel, $again, $ctl);
        $o2.cost = cost-of-both($out.cost, $o2.cost);
        $o2.final-words = cap-tail($out.final-words ~ "\n\n" ~ $o2.final-words, 32 * 1024);
        ($o2, $l2);
    }

    #| One start of the harness: what came of it, and the last thing said.
    method run-once(Cancel $cancel, Spec $spec, Control $ctl --> List) {
        my $start = now;
        my @argv = self.args($spec);
        @argv.push($spec.prompt) unless self.prompt-on-stdin;
        my %more = |$spec.hook-env, |self.extra-env($spec);
        my $proc = Proc::Async.new(:w, |launch-argv(self!bin, @argv, %!env, %more));
        my $reading = Reading.new(:$ctl);
        my $err = '';
        my $lock = Lock.new;
        my $me = self;
        $proc.stdout.lines.tap(-> $l { $lock.protect({ try $me.read($l, $reading) }) });
        $proc.stderr.tap(-> $s { $err ~= $s; with $!stderr { .print($s) } });
        my $started = try $proc.start(|($spec.workspace ne '' ?? (:cwd($spec.workspace)) !! ()));
        return (self.did-not-start($!), '') if $!;
        $ctl.delivered.(self.prompt-on-stdin ?? 'stdin' !! 'argv', $spec.prompt);
        try { await $proc.write($spec.prompt.encode) if self.prompt-on-stdin; $proc.close-stdin };
        my $exit = self.exit-of($proc, $started, $cancel);
        my ($session, $said, $failure, $finished, $tokens, $turns, $usd) = $lock.protect({
            ($reading.session, $reading.said.List, $reading.failure, $reading.finished, $reading.tokens,
             $reading.turns, $reading.usd)
        });
        my $out = Outcome.new(:session-ref($session));
        $out.final-words = cap-tail($said.join("\n\n"), 32 * 1024);
        $out.cost = cost-as-reported($usd, $turns, $tokens);
        my $doc = $said.elems ?? (try parse-json($said.tail)) !! Any;
        take-result-into($out, $doc, $said);
        my $ended = $exit == 0 && (!self.needs-finish || $finished);
        self.give-verdict($out, $doc, stopped => $cancel.done, :$failure, :$ended, :$exit, :$err);
        self!say-what-it-cost($ctl, $turns, $tokens, $usd, $start);
        ($out, ($said.tail // '').Str);
    }

    #| The turn's cost as the harness reported it, and how long it took.
    method !say-what-it-cost(Control $ctl, $turns, $tokens, $usd, $start) {
        $ctl.emit.(EVENT-COST, %(
            turns      => $turns,
            tokens     => $tokens,
            durationMs => ((now - $start) * 1000).Int,
            |($usd.defined ?? (usd => $usd) !! ()),
        ));
    }

    method did-not-start($why --> Outcome) {
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push(phrase('harness.process-did-not-start', harness => self.name, why => $why.message));
        $out;
    }

    #| Wait for the process to end, or for the run to be stopped: then it
    #| is asked to end, given a moment, and killed.  -1 where it has no exit.
    method exit-of($proc, $started, Cancel $cancel --> Int) {
        my $done = Promise.new;
        start { my $r = try await $started; $done.keep($r // Any) }
        await Promise.anyof($done, $cancel.promise);
        unless $done.status ~~ Kept {
            try $proc.kill(SIGTERM);
            await Promise.anyof($done, Promise.in($!kill-wait));
            try $proc.kill(SIGKILL) unless $done.status ~~ Kept;
        }
        my $result = await $done;
        $result.defined ?? $result.exitcode !! -1;
    }

    #| What the run came to.  Being stopped is said first, then a failure
    #| the harness reported, then a process that did not finish its turn;
    #| after those, the result document's own status.
    method give-verdict(Outcome $out, $doc, :$stopped, :$failure, :$ended, :$exit, :$err) {
        if $stopped {
            $out.status = STATUS-STOPPED; $out.end-reason = 'cancelled';
            $out.summary = phrase('harness.stopped-before-the-harness-finished') if $out.summary eq '';
            return;
        }
        if $failure ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push("{self.name}: $failure");
            return;
        }
        unless $ended {
            $out.status = STATUS-FAILED; $out.end-reason = $exit != 0 ?? 'process_failed' !! 'no_result';
            $out.errors.push($exit != 0 ?? phrase('harness.exited-with', :$exit, its-last-words => cap-tail($err, 2048))
                                        !! phrase('harness.exited-without-finishing-its-turn'));
            return;
        }
        given $doc ~~ Associative ?? str-of($doc<status>) !! '' {
            when 'blocked'   { $out.status = STATUS-BLOCKED;   $out.end-reason = 'blocked' }
            when 'no_change' { $out.status = STATUS-NO-CHANGE; $out.end-reason = 'no_change' }
            default          { $out.status = STATUS-COMPLETED; $out.end-reason = 'completed' }
        }
    }
}

#| Two turns' cost as one.  The money is counted only where the harness
#| reported it for both; otherwise it is unreported, never a guess.
my sub cost-of-both($first, $second) {
    my %a = $first;
    my %b = $second;
    my $both = (%a<basis> // '') eq COST-HARNESS && (%b<basis> // '') eq COST-HARNESS;
    doc('Cost',
        usd    => ($both ?? (%a<usd> // 0) + (%b<usd> // 0) !! 0),
        turns  => (%a<turns> // 0) + (%b<turns> // 0),
        tokens => (%a<tokens> // 0) + (%b<tokens> // 0),
        basis  => ($both ?? COST-HARNESS !! COST-UNREPORTED),
    );
}

#| Money is the harness's own figure or it is unreported: never a guess.
my sub cost-as-reported($usd, $turns, $tokens) {
    my $reported = $usd.defined;
    doc('Cost',
        usd    => $reported ?? $usd !! 0,
        turns  => $turns,
        tokens => $tokens,
        basis  => $reported ?? COST-HARNESS !! COST-UNREPORTED,
    );
}

#| Where the last message is a result document, it is read as one;
#| otherwise its first line is the summary.
my sub take-result-into(Outcome $out, $doc, $said) {
    unless $doc ~~ Associative {
        $out.summary = first-line(($said.tail // ''), 300);
        return;
    }
    $out.summary = str-of($doc<summary>);
    $out.blocked-on = str-of($doc<blocked_on>);
    $out.needs = needs-of($doc);
    my @conditions = @($doc<conditions> // []).grep(Associative);
    $out.conditions = [ @conditions.map({ %( met => so .<met>, proof => str-of(.<proof>) ) }) ];
}
