# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Attempts;

#| The attempts of one run, made in turn until it ends.  Before each, the
#| run may already be over: a person stopped it, or its budget is spent.
#| An attempt is handed the package, the prompt made of it and what is
#| left to spend, and runs on the harness the run is placed on.  After
#| it, another follows where the run was paused and resumed, steered,
#| told something that came too late, or climbs a step of its plan;
#| otherwise the run ends as the attempt did.
#|
#| It works with what its run keeps, and is given each by name: the
#| directives, the placement, the budget, the governance, the receipt and
#| the rest.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Run::Prompt;
use Do321::Run::Directives;
use Do321::Run::Session::Attempt;
use Do321::Settings;
use Do321::Words;

class Attempts is export {
    has %.wp;                   # the package, and the agent loaded for it
    has $.agent;
    has $.opts;                 # what the caller handed over beside the package
    has &.now is required;      # the run's clock
    has $.earlier;              # each of these is the run's own: see Do321::Run::Session
    has $.directives;
    has $.placement;
    has $.budget;
    has $.governance;
    has $.grants;
    has $.skills;
    has $.resources;
    has $.deliveries;
    has $.receipt;
    has $.telling;
    has $.history;
    has $.checks;               # the checks the package bound to its work
    has $.improvement;          # the target the run works toward, where the package sets one
    has @!carry;                # what the next attempt is told of the one before it
    has Int $!sent-back = 0;    # how many times a failed check has sent the work back

    #| Make attempts until the run ends: what the last one answered.
    method make-them-until-the-run-ends(Cancel $clock --> Outcome) {
        my $last = self!where-it-starts-from;
        @!carry.push($!improvement.what-the-agent-is-told) if $!improvement.defined;
        loop {
            last if self!ended-before-an-attempt;
            my $attempt = self!make-one($clock, $last);
            $last = $attempt.outcome;
            last unless self!goes-on-after($attempt, $clock);
        }
        $last;
    }

    #| Where the first attempt starts from: afresh, or in the session an
    #| earlier run left, where this harness can go on in it.  The session
    #| is the earlier run's harness's: another harness cannot resume it,
    #| and one that cannot continue sessions starts anew.
    method !where-it-starts-from(--> Outcome) {
        my $start = Outcome.new;
        my $session = $!earlier.session-to-resume;
        return $start if $session eq '';
        return $start unless $!earlier.harness eq $!placement.harness;
        return $start unless $!placement.can-continue-a-session;
        $start.session-ref = $session;
        $start;
    }

    #| True where the run ends before another attempt: it was stopped, or
    #| the budget is spent.
    method !ended-before-an-attempt(--> Bool) {
        if $!directives.stop-requested { $!receipt.status = STATUS-STOPPED; return True }
        my $spent = $!budget.exhausted;
        return False if $spent eq '';
        $!receipt.ends-at-a-limit('budget',
            summary => phrase('session.the-budget-is-exhausted', which => $spent),
            error   => $spent,
            |$!budget.limit-reached);
        True;
    }

    #| One attempt, from the instructions taken for it to its line in the
    #| history: what the harness answered, and the boundary it ended at.
    method !make-one(Cancel $clock, Outcome $last --> Attempt) {
        my $n = $!earlier.number-of-the-attempt-after($!receipt.attempts);
        my $its-clock = $clock.child;
        $!checks.forget;
        $!directives.attempt-started($its-clock, $!placement.enforcement);
        my ($told, $applying) = $!directives.take-instructions;
        my @instructions = |@!carry, |@$told;
        @!carry = ();
        $!governance.refresh($n);
        my $spec = self!what-it-is-handed($n, @instructions, $last.session-ref);
        my $harness = $!placement.harness;
        my $attempt = Attempt.new(:$n, :@instructions, :$spec);
        $!telling.tell(EVENT-ATTEMPT-STARTED, self!what-is-told-as-it-starts($attempt));
        $!directives.applied($_) for @$applying;
        $attempt.started = &!now();
        $!deliveries.begin($n);
        my ($outcome, $error) = self!run-on-the-harness($its-clock, $spec);
        $its-clock.cancel;
        $!governance.hear-the-hooks;
        $attempt.input = $!deliveries.end(:$harness, no-state => $spec.no-state);
        $attempt.boundary = $!directives.attempt-ended;
        $attempt.outcome = $outcome;
        $attempt.failed-in-the-adapter($_) with $error;
        $!budget.spend($outcome.cost);
        self!put-on-the-receipt($attempt, $clock);
        $!history.add($attempt.in-the-history);
        $!telling.tell(EVENT-ATTEMPT-ENDED, $attempt.as-it-ends);
        $attempt.keep-the-session-it-resumed;
        $attempt;
    }

    #| What whoever listens is told as an attempt starts: on what, how it
    #| was told, and on which model where the plan names one.
    method !what-is-told-as-it-starts(Attempt $attempt --> Hash) {
        %( |$attempt.as-it-starts($!placement.harness), |$!placement.model-and-effort );
    }

    #| What the harness is handed for one attempt: the package and the
    #| prompt made of it, what the run holds, and what is left to spend.
    method !what-it-is-handed(Int $n, @instructions, Str $session-ref --> Spec) {
        my %limits = $!budget.remaining;
        my $procedure = $!placement.procedure;
        my %plan = $!placement.plan;
        my $schema = self!the-schema-it-answers-in;
        my $overlay = try $!agent.overlay($!placement.harness);
        my $prompt = self!the-prompt-with(@instructions);
        Spec.new(
            package        => %!wp,
            agent          => $!agent,
            attempt        => $n,
            workspace      => %!wp<workspace><path>,
            prompt         => $prompt,
            instructions   => @instructions,
            grants         => $!grants.held,
            resources      => $!resources.found,
            skills         => $!skills.pinned,
            limits         => %limits,
            session-ref    => $session-ref,
            output-schema  => with-needs($schema // ''),
            procedure      => $procedure,
            captures       => $!placement.captures,
            overlay        => $overlay // Str,
            model          => (%plan<model> // '').Str,
            model-provider => (%plan<provider> // '').Str,
            effort         => (%plan<effort> // '').Str,
            no-state       => $!placement.keeps-no-state,
            confined       => $!placement.is-confined,
            readable       => @($!opts.policy<adapters><readable> // []),
            |$!governance.hook-spec
        );
    }

    #| The schema the agent's answer is to fit: one of those its agent
    #| lists where the package asks for one (outputSchema), else the
    #| agent's own for this procedure or for any work.
    method !the-schema-it-answers-in() {
        return (try $!agent.output-schema-file(~%!wp<outputSchema>)) if (%!wp<outputSchema> // '') ne '';
        my $procedure = $!placement.procedure;
        try $!agent.output-schema($procedure.defined ?? $procedure<name> !! '');
    }

    #| What the agent is told before this attempt: the one prompt every harness gets.
    method !the-prompt-with(@instructions --> Str) {
        render-prompt(%!wp, $!agent, $!grants.held, @instructions,
            policy    => $!governance.policy-text,
            resources => $!resources.found,
            harness   => $!placement.harness,
            skills    => $!skills.pinned,
            told      => $!opts.told);
    }

    #| Run the attempt on the harness, which reports back as it works:
    #| what it answered, and why not where the adapter itself failed.
    method !run-on-the-harness(Cancel $its-clock, Spec $spec --> List) {
        my ($telling, $skills, $directives, $grants, $deliveries) =
            $!telling, $!skills, $!directives, $!grants, $!deliveries;
        my $hears-directives = $!placement.can(FEAT-LIVE-STEER) || $!placement.can(FEAT-PAUSE);
        my $control = Control.new(
            emit       => -> $kind, %payload { $telling.tell($kind, %payload) },
            saw-tool   => -> $tool, $input { $skills.saw-tool($tool, $input) },
            applied    => -> $id { $directives.applied($id) },
            rejected   => -> $id, $reason { $directives.rejected($id, $reason) },
            approval   => -> $action, $target, $params { $grants.approval($action, $target, $params) },
            delivered  => -> $kind, $material { $deliveries.deliver($kind, $material) },
            directives => $hears-directives ?? $directives.live-channel !! Mailbox,
        );
        my $outcome = try $!placement.adapter.run($its-clock, $spec, $control);
        return (Outcome.new, phrase('runner.the-adapter-failed', why => $!.message)) if $!;
        return (Outcome.new, phrase('runner.the-adapter-returned-nothing')) without $outcome;
        ($outcome, Str);
    }

    #| The attempt on the receipt; and a limit the harness stopped at is
    #| said as the reason the run ended.
    method !put-on-the-receipt(Attempt $attempt, Cancel $clock) {
        my $harness = $!placement.harness;
        $!receipt.add-attempt(|$attempt.on-the-receipt($harness,
            profile    => ($!placement.plan<profile> // '').Str,
            ended      => &!now(),
            end-reason => $attempt.end-reason($clock)));
        $!receipt.harness-stopped-at($harness, $attempt.outcome.stop) if $attempt.outcome.stop;
    }

    #| After an attempt: True where another follows (a pause that was
    #| resumed, a steer, an instruction that came too late for this one, a
    #| step up the plan), False where the run has ended.
    method !goes-on-after(Attempt $attempt, Cancel $clock --> Bool) {
        my $outcome = $attempt.outcome;
        return False if self!stopped-or-out-of-time($clock);
        return self!waits-to-be-resumed($attempt, $clock) if $attempt.boundary eq BOUNDARY-PAUSE;
        return self!goes-on-in-the-session-if-it-can($outcome) if $attempt.boundary eq BOUNDARY-STEER;
        if $!directives.stop-requested { $!receipt.status = STATUS-STOPPED; return False }
        # A natural end.  Instructions that arrived too late for this
        # attempt are not dropped: they start a continuation, unless the
        # run failed, in which case they are rejected when the run ends.
        return self!goes-on-in-the-session-if-it-can($outcome)
            if $!directives.has-instructions and $outcome.status ne STATUS-FAILED;
        return True if self!climbs-a-step($attempt);
        return self!goes-on-toward-the-target($attempt) if $!improvement.defined;
        return True if self!goes-back-for-a-failed-check($attempt);
        $!receipt.status = $outcome.status;
        False;
    }

    #| True where the run ended with the attempt: it was stopped, or its time ran out.
    method !stopped-or-out-of-time(Cancel $clock --> Bool) {
        if $!directives.stop-requested { $!receipt.status = STATUS-STOPPED; return True }
        return False unless $clock.deadline-exceeded;
        my $seconds = $!budget.timeout-seconds;
        $!receipt.ends-at-a-limit('timeout',
            summary => phrase('session.no-result-within-the-time-allowed'),
            error   => phrase('session.the-timeout-that-ran-out', timeout => $!budget.timeout),
            reason  => FEAT-TIMEOUT,
            |($seconds ?? (limit => $seconds) !! ()));
        True;
    }

    #| The attempt was paused: the run waits to be resumed, and ends stopped where it is not.
    method !waits-to-be-resumed(Attempt $attempt, Cancel $clock --> Bool) {
        $!directives.pause-applied;
        $!telling.tell(EVENT-PAUSED, %( attempt => $attempt.n ));
        unless $!directives.wait-resumed($clock) { $!receipt.status = STATUS-STOPPED; return False }
        $!telling.tell(EVENT-RESUMED, %( attempt => $attempt.n ));
        self!goes-on-in-the-session-if-it-can($attempt.outcome);
    }

    #| Another attempt follows: in the same harness session where the
    #| harness keeps one, and afresh where it does not.
    method !goes-on-in-the-session-if-it-can(Outcome $outcome --> Bool) {
        $outcome.session-ref = '' unless $!placement.can-continue-a-session;
        True;
    }

    #| A check showed the work needs more than this configuration
    #| gave: climb one step of the plan's own ladder and go on, while
    #| the budget and the plan's bound allow.  Nothing done is redone:
    #| the harness session carries over where the harness keeps one.
    method !climbs-a-step(Attempt $attempt --> Bool) {
        my $gap = $!placement.gap-after($attempt.outcome);
        return False if $gap eq '';
        return False unless $!budget.exhausted eq '';
        my $climbed = $!placement.climb($attempt.n, $gap);
        return False if $climbed eq '';
        $!telling.progress(phrase('runner.going-on-with-more', :$gap, :$climbed));
        @!carry.push(phrase('prompt.go-on-from-where-it-stopped', :$gap));
        self!goes-on-in-the-session-if-it-can($attempt.outcome);
    }

    #| The run works toward a target: what this attempt left is checked
    #| and measured, and another attempt follows unless the target is met
    #| or a bound the package set says stop.  A budget that is spent ends
    #| the run before the next attempt, as it ends any run.
    method !goes-on-toward-the-target(Attempt $attempt --> Bool) {
        my $outcome = $attempt.outcome;
        $!improvement.take-in($attempt.n, $outcome, spend-is-unknown => self!cannot-say-what-is-left($outcome));
        $!receipt.status = $outcome.status;
        return False if $!improvement.has-stopped;
        @!carry.push($!improvement.what-the-agent-is-told);
        self!goes-on-in-the-session-if-it-can($outcome);
    }

    #| True where the package caps what may be spent and the harness did
    #| not say what this attempt cost: what is left cannot be known, and a
    #| cap nobody can count against holds nothing.
    method !cannot-say-what-is-left(Outcome $outcome --> Bool) {
        return False unless ($!budget.limits<maxUsd> // 0) > 0;
        is-in(($outcome.cost<basis> // '').Str, ['', COST-UNREPORTED]);
    }

    #| The agent says the work is done and a check 321 ran itself says it
    #| is not: the work goes back to the agent with what the check said,
    #| while the budget and the bound allow.  Only after that does the run
    #| end blocked, for a person to look at.
    method !goes-back-for-a-failed-check(Attempt $attempt --> Bool) {
        return False unless self!may-go-back-after($attempt.outcome);
        my @failed = $!checks.that-fail-now;
        return False unless @failed;
        $!sent-back++;
        $!telling.progress(phrase('runner.the-work-goes-back-for-a-check', names => @failed.map(*<name>).join(', ')));
        @!carry.push(self!what-it-is-told-of($_)) for @failed;
        self!goes-on-in-the-session-if-it-can($attempt.outcome);
    }

    #| True where a failed check may still send the work back: the agent
    #| said it was done, and there is budget and a turn left for mending it.
    method !may-go-back-after(Outcome $outcome --> Bool) {
        return False unless $!checks.bound;
        return False if $!placement.is-a-procedure;
        return False unless is-in($outcome.status, [STATUS-COMPLETED, STATUS-NO-CHANGE]);
        return False if $!sent-back >= MOST-TIMES-SENT-BACK;
        $!budget.exhausted eq '';
    }

    #| What the agent is told of one check that failed: its name, what 321
    #| saw, and the last of what it printed where it printed anything.
    method !what-it-is-told-of(%check --> Str) {
        my ($name, $reason) = %check<name>, %check<reason>;
        my $output = (%check<output> // '').Str;
        return phrase('prompt.a-check-of-the-work-failed.and-said-nothing', :$name, :$reason) if $output eq '';
        phrase('prompt.a-check-of-the-work-failed', :$name, :$reason, :$output);
    }
}
