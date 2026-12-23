# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Procedure;

#| The procedure adapter: a package's deterministic steps, run by 321
#| itself with no model in the loop.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Run::Tool;
use Do321::Controller;
use Do321::Harness::Adapter :DEFAULT, :parts;

sub all-met(@conds --> Bool) { so @conds.map({ $_<met> }).all }

#| The deterministic executor for package procedures, and (with a script)
#| the fake adapter tests and dry runs use.  It enforces everything it
#| claims by construction: the only operations it performs are the ones
#| its steps name, each checked against the grants, the workspace
#| boundary and the approval gate before it happens.
class ProcedureAdapter does Adapter is export {
    has Str $.adapter-name = 'procedure';
    has $.script;               # a list of ProcedureStep documents: fake mode
    has %.tools;                # name => Tool
    has %.fake-controls;        # fake mode: the controls a stand-in harness claims
    has Bool $.fake-install-fails = False;
    has %.fake-manifest;        # fake mode: what a stand-in harness says it can be asked for
    has %.fake-skill-mode;      # fake mode: how a stand-in harness says it is given skills
    method skill-mode(@grants --> Hash) {
        %!fake-skill-mode ?? %!fake-skill-mode !! %( mode => SKILL-MODE-EAGER, why => WHY-A-SKILL-IS-GIVEN-WHOLE );
    }

    method name(--> Str) { $!adapter-name }
    method label(--> Str) {
        given $!adapter-name {
            when 'fake'      { 'a stand-in harness' }
            when 'procedure' { 'a procedure' }
            default          { $!adapter-name }
        }
    }
    method note(--> Str) {
        given $!adapter-name {
            when 'fake'      { 'a stand-in for tests' }
            when 'procedure' { 'runs a package procedure; no model' }
            default          { '' }
        }
    }
    method manifest(--> Hash) {
        return %!fake-manifest if %!fake-manifest;
        %(
            providers  => [],
            access     => 'none',
            sets-model => False,
            efforts    => [],
            reports    => %( usd => False, tokens => False ),
            spend-cap  => False,
        )
    }
    # a procedure's steps are run here, and no model is called
    method sends-nowhere(--> Bool) { !%!fake-manifest }
    method detect(--> Detection) { Detection.new(:available, :version<built-in>) }
    method enforcement(--> Hash) { %( features().map({ $_ => True }) ) }
    #| Deterministic steps have no model, so there is no tool call, write or
    #| turn end of a model's to intercept: every control is none unless a
    #| fake stands in for a harness and says otherwise.
    method controls(--> Hash) { %!fake-controls }

    # A fake stands in for a harness in tests: it keeps its wiring in a
    # file of its own and supports exactly the controls it was given.
    method wiring-path(--> Str) { %!fake-controls ?? '.fake-harness.json' !! '' }
    method can-register-hooks(--> Bool) { False }
    method install-controller(IO::Path $workspace, Str $self, Str $controller, @controls --> Str) {
        die "{self.name} has no hook mechanism 321 can install into\n" unless %!fake-controls;
        die "the fake harness refused the wiring\n" if $!fake-install-fails;
        my $f = $workspace.add('.fake-harness.json');
        my %w = $f.e ?? %(parse-json($f.slurp)) !! %();
        my @have = @(%w{$controller} // []);
        my @want = @controls.grep({ control-strength(%!fake-controls, $_) ne STRENGTH-NONE }).sort;
        return 'unchanged' if @have.sort.join(',') eq @want.join(',') and $f.e;
        %w{$controller} = [ |@want ];
        $f.spurt(encode-json(%w));
        @have ?? 'updated' !! 'installed';
    }
    method remove-controller(IO::Path $workspace, Str $controller --> Str) {
        my $f = $workspace.add('.fake-harness.json');
        return 'unchanged' unless $f.e;
        my %w = %(parse-json($f.slurp));
        return 'unchanged' unless %w{$controller}:exists;
        %w{$controller}:delete;
        $f.spurt(encode-json(%w));
        'removed';
    }
    method verify-controller(IO::Path $workspace, Str $controller, @controls --> Hash) {
        my $f = $workspace.add('.fake-harness.json');
        my %w = $f.e ?? %(parse-json($f.slurp)) !! %();
        my @have = @(%w{$controller} // []);
        %( @controls.map({ $_ => (is-in($_, @have) ?? 'installed' !! 'missing') }) );
    }

    #| The bound tools, for `321 doctor`.
    method bindings(--> List) {
        my @out;
        for registry-names(%!tools) -> $name {
            my $t = %!tools{$name};
            my $state = $t ~~ DP ?? self!how-the-engine-is-bound($t) !! 'bound';
            my @ops = $t.ops.map({ "{.name} ({.capability})" });
            @out.push("$name: $state; operations: {@ops.join(', ')}");
        }
        @out.List;
    }

    #| The deployment engine: where it is, and whether it may execute.
    method !how-the-engine-is-bound($t) {
        my $state = $t.bound ?? $t.bin !! 'not configured (set DP_BIN to the engine\'s explicit entry point)';
        if $t.exec ~~ EngineExecutor {
            return $state ~ "; execute ENABLED on {$t.exec.allowed-targets.join(', ')} (DP_EXECUTE)";
        }
        return $state ~ '; execute unavailable' unless $t.exec.defined;
        $state;
    }

    #| The steps to take (the package's procedure, the script a test gave,
    #| or the stand-in's own), and a clean slate to take them on.
    method !steps-in-hand(Cancel $cancel, Spec $spec, Control $ctl --> StepsInHand) {
        my (@steps, $name);
        if $spec.procedure.defined { @steps = @($spec.procedure<steps>); $name = $spec.procedure<name> }
        elsif $!script.defined { @steps = @$!script }
        else { @steps = default-script($spec.package) }
        # .Str: a constant bound into an rw attribute is read-only under Raku++
        my $out = Outcome.new(:status(STATUS-COMPLETED.Str), :end-reason<completed>, :summary('procedure completed'));
        $out.summary = "procedure $name completed" if $name;
        my $declared = @($spec.package<completion><conditions> // []).elems;
        my @conds = (^$declared).map({ %( met => False, proof => '' ) });
        my %grants = $spec.grants.map({ $_ => True });
        StepsInHand.new(:$cancel, :$spec, :$ctl, :@steps, :$out, :@conds, :%grants);
    }

    #| Before each step: a stop, what a person has said meanwhile, and the turn limit.
    #| Gives the outcome where the run ends here.
    method !before-a-step($hand --> Outcome) {
        return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) if $hand.cancel.done;
        my ($n, $ok) = self!drain-directives($hand.cancel, $hand.ctl, False);
        return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) unless $ok;
        $hand.arrived += $n;
        $hand.turns++;
        if ($hand.spec.limits<maxTurns> // 0) > 0 and $hand.turns > $hand.spec.limits<maxTurns> {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'turn_limit';
            $hand.out.stop = %(
                reason  => FEAT-TURN-LIMIT,
                limit   => $hand.spec.limits<maxTurns>,
                reached => $hand.turns - 1,
            );
            $hand.out.errors.push("turn limit {$hand.spec.limits<maxTurns>} reached");
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        Outcome;
    }

    #| One step, by its kind.  Gives the outcome where the step ended the run.
    method !take-a-step($hand, %step --> Outcome) {
        given %step<kind> {
            when 'emit'               { return self!say-a-thing($hand, %step) }
            when 'read' | 'shell'     { return self!report-a-tool-call($hand, %step) }
            when 'sleep'              { return self!sleep-a-while($hand, %step) }
            when 'await_directive'    { return self!await-a-directive($hand, %step) }
            when 'write'              { return self!write-a-file($hand, %step) }
            when 'assert'             { return self!assert-a-condition($hand, %step) }
            when 'blocked'            { return self!stop-to-ask($hand, %step) }
            when 'no_change'          { return self!find-nothing-to-change($hand, %step) }
            when 'fail'               { return self!fail-here($hand, %step) }
            when 'tool'               { return self!use-a-tool($hand, %step) }
            when 'external_action'    { return self!act-outside($hand, %step) }
            default { return failed($hand.out, $hand.conds, "unknown step kind \"{%step<kind>}\"") }
        }
    }

    #| A word of progress.
    method !say-a-thing($hand, %step --> Outcome) {
        $hand.ctl.emit.(EVENT-PROGRESS, %( text => %step<text> ));
        Outcome;
    }

    #| A stand-in's tool call, reported as a harness reports
    #| one: a file of a skill it was given (`skill`, `path`),
    #| or any path or command as it stands
    method !report-a-tool-call($hand, %step --> Outcome) {
        my $sk = $hand.spec.skills.first({ (.<id> // '') eq (%step<skill> // '') });
        my $at = $sk ?? $sk<dir>.IO.add(%step<path> // 'SKILL.md').Str !! (%step<path> // '').Str;
        my $reads = %step<kind> eq 'read';
        my %input = $reads ?? %( file_path => $at ) !! %( command => (%step<command> // "sh $at").Str );
        # what it is on: the file where there is one, else the command's first line
        my $target = $at ne '' ?? $at.IO.basename !! (%input<command> // '').lines.head // '';
        my $tool = (%step<tool> // ($reads ?? 'Read' !! 'Bash')).Str;
        $hand.ctl.emit.(EVENT-TOOL-CALL, %( :$tool, :$target ));
        $hand.ctl.saw-tool.($tool, %input);
        Outcome;
    }

    #| Wait, unless the run is stopped first.
    method !sleep-a-while($hand, %step --> Outcome) {
        my $d = (try parse-duration(%step<duration>)) // 0;
        return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) unless $hand.cancel.sleep($d);
        Outcome;
    }

    #| Wait for a word from a person: one that came already, or the next.
    method !await-a-directive($hand, %step --> Outcome) {
        if $hand.arrived > 0 { $hand.arrived-- }
        else {
            my ($, $ok2) = self!drain-directives($hand.cancel, $hand.ctl, True);
            return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) unless $ok2;
        }
        Outcome;
    }

    #| Write a file in the workspace, where the run is granted that and the path stays inside it.
    method !write-a-file($hand, %step --> Outcome) {
        if not $hand.grants{CAP-REPO-WRITE} and not $hand.grants{CAP-FILES-WRITE} {
            $hand.out.denials.push('write ' ~ %step<path>);
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'denied';
            $hand.out.errors.push("write to {%step<path>} is not granted");
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        if $hand.spec.workspace eq '' {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'no_workspace';
            $hand.out.errors.push('write requires a workspace');
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        my $full = try inside-workspace($hand.spec.workspace, %step<path>);
        if $! {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'denied';
            $hand.out.errors.push($!.message);
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        try { mkdir-p($full.parent); $full.spurt(%step<content>) };
        return failed($hand.out, $hand.conds, $!.message) if $!;
        $hand.touched = True;
        $hand.ctl.emit.(EVENT-TOOL-RESULT, %( tool => 'write', path => %step<path> ));
        Outcome;
    }

    #| Say whether one done condition is met, and the proof.
    method !assert-a-condition($hand, %step --> Outcome) {
        my $i = %step<condition>;
        $hand.conds[$i - 1] = %( met => so %step<met>, proof => %step<proof> ) if 1 <= $i <= $hand.conds;
        Outcome;
    }

    #| Stop here with a question.
    method !stop-to-ask($hand, %step --> Outcome) {
        $hand.out.status = STATUS-BLOCKED; $hand.out.end-reason = 'blocked';
        $hand.out.blocked-on = %step<question>;
        $hand.out.summary = 'stopped to ask: ' ~ %step<question>;
        return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| End having found nothing to change.
    method !find-nothing-to-change($hand, %step --> Outcome) {
        $hand.out.status = STATUS-NO-CHANGE; $hand.out.end-reason = 'no_change';
        $hand.out.summary = %step<text> if %step<text> ne '';
        return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| End as failed, with the reason.
    method !fail-here($hand, %step --> Outcome) {
        $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'failed';
        $hand.out.errors.push(%step<text>);
        return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| Reach a bound program; it may end the run.
    method !use-a-tool($hand, %step --> Outcome) {
        my ($done, $stopped) = self!run-tool($hand.cancel, $hand.spec, $hand.ctl, %step, $hand.out);
        if $done {
            return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) if $stopped;
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        Outcome;
    }

    #| An action outside the run: only through the approval gate, and only as approved.
    method !act-outside($hand, %step --> Outcome) {
        without $hand.ctl.approval {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'denied';
            $hand.out.errors.push('external action with no approval gate');
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        my ($check, $err) = $hand.ctl.approval.(%step<action>, %step<target>, %step<params>);
        $hand.out.approval-check = $check;
        with $err {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'approval_mismatch';
            $hand.out.denials.push('external_action ' ~ %step<action>);
            $hand.out.errors.push($err);
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        $hand.out.external-action = doc('ExternalAction',
            proposalRef => $hand.spec.package<approval><proposalRef>,
            approvalRef => $hand.spec.package<approval><approvalRef>,
            action      => %step<action>,
            target      => %step<target>,
            params      => %step<params>,
            performedAt => now-stamp(),
            result      => 'recorded by the procedure executor',
        );
        $hand.ctl.emit.(EVENT-TOOL-RESULT, %(
            tool   => 'external_action',
            action => %step<action>,
            target => %step<target>,
        ));
        Outcome;
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $hand = self!steps-in-hand($cancel, $spec, $ctl);
        for $hand.steps -> %step {
            with self!before-a-step($hand) { return $_ }
            with self!take-a-step($hand, %step) { return $_ }
        }
        finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| Apply live directives and report how many were handled.  With
    #| block set it waits for exactly one.  A pause holds here until
    #| resume or cancellation; instructions received while paused are
    #| applied as they arrive but do not count as arrivals for await.
    #| Returns (count, ok); ok False means cancelled.
    method !drain-directives(Cancel $cancel, Control $ctl, Bool $block --> List) {
        my $box = $ctl.directives;
        without $box {
            return (0, True) unless $block;
            $cancel.wait-for($cancel.promise);      # nothing can arrive: it waits here until it is cancelled
            return (0, False);
        }
        if $block {
            my $d = $box.receive(:$cancel);
            return (0, False) without $d;
            return (1, self!handle-a-directive($d, $box, $cancel, $ctl));
        }
        my $n = 0;
        loop {
            return ($n, False) if $cancel.done;
            my $d = $box.poll;
            return ($n, True) without $d;
            $n++;
            return ($n, False) unless self!handle-a-directive($d, $box, $cancel, $ctl);
        }
    }

    #| One directive, as it comes.  False only where a pause ended with the
    #| run stopped, or the mailbox closed, instead of a resume.
    method !handle-a-directive(%d, $box, Cancel $cancel, Control $ctl --> Bool) {
        given %d<kind> {
            when DIRECTIVE-PAUSE                     { return self!hold-while-paused(%d, $box, $cancel, $ctl) }
            when DIRECTIVE-RESUME                    { $ctl.rejected.(%d<directiveId>, 'not paused') }
            when DIRECTIVE-CLARIFY | DIRECTIVE-STEER { self!pass-on-an-instruction(%d, $ctl) }
            default { $ctl.rejected.(%d<directiveId>, 'unsupported live directive ' ~ %d<kind>) }
        }
        True;
    }

    #| Paused: hold here, taking each word as it comes, until a resume
    #| (True), or until the run is stopped or the mailbox closed (False).
    method !hold-while-paused(%d, $box, Cancel $cancel, Control $ctl --> Bool) {
        $ctl.emit.(EVENT-PAUSED, %( directiveId => %d<directiveId> ));
        $ctl.applied.(%d<directiveId>);
        loop {
            my $r = $box.receive(:$cancel);
            # cancelled or closed
            return False without $r;
            return True if self!resumed-by($r, $ctl);
        }
    }

    #| One word while paused: a resume ends the pause; a second pause is
    #| refused; anything else is passed on as an instruction, and counts
    #| as no arrival.
    method !resumed-by($r, Control $ctl --> Bool) {
        given $r<kind> {
            when DIRECTIVE-RESUME {
                $ctl.applied.($r<directiveId>);
                $ctl.emit.(EVENT-RESUMED, %( directiveId => $r<directiveId> ));
                return True;
            }
            when DIRECTIVE-PAUSE { $ctl.rejected.($r<directiveId>, 'already paused') }
            default              { self!pass-on-an-instruction($r, $ctl) }
        }
        False;
    }

    #| A word from a person, passed on to the run as an instruction.
    method !pass-on-an-instruction($d, Control $ctl) {
        $ctl.emit.(EVENT-PROGRESS, %( instruction => $d<payload><text>, directiveId => $d<directiveId> ));
        $ctl.applied.($d<directiveId>);
    }

    method !stopped(Outcome $out, @conds, Bool $touched, Int $turns --> Outcome) {
        $out.cost<basis> = COST-NONE;
        $out.status = STATUS-STOPPED;
        $out.end-reason = 'cancelled';
        $out.summary = 'stopped before the procedure finished';
        finish($out, @conds, $touched, $turns);
    }

    # A `tool` step reaches an externally bound program through the
    # bounded tool interface.  The runtime checks the grant the OPERATION
    # needs (never the tool as a whole), substitutes the procedure's
    # captures into the declared parameters, and lets the tool validate
    # them and build its own argument vector.  Returns (done, stopped).
    method !run-tool(Cancel $cancel, Spec $spec, Control $ctl, %step, Outcome $out --> List) {
        my $t = %!tools{%step<tool>};
        return self!tool-failed($out, 'tool_unavailable', "tool \"{%step<tool>}\" is not bound in this runtime")
            without $t;
        my $op = $t.op-of(%step<op>);
        without $op {
            return self!tool-failed($out, 'unsupported_operation',
                "tool \"{%step<tool>}\" has no operation \"{%step<op>}\"");
        }

        my $granted = is-in($op.capability, $spec.grants);
        # An operation this build never performs ends the procedure here,
        # whatever the grants: nothing runs, the call is recorded as not
        # performed, and the answer says both facts.
        return self!never-performed($ctl, %step, $op, $granted, $out) if $op.unavailable ne '';
        unless $granted {
            $out.denials.push(%step<tool> ~ '.' ~ %step<op>);
            return self!tool-failed($out, 'denied',
                "{%step<tool>} {%step<op>} needs {$op.capability}, which is not granted");
        }

        # THE EXECUTION BOUNDARY.  A mutating operation with an executor
        # bound is performed only under an approval that names exactly
        # this plan, checked against a fresh observation taken by the
        # preceding plan step.
        if $op.mutates and $t.can('executor') and $t.executor.defined {
            return self!run-boundary($spec, $ctl, %step, $op, $t.executor, $out);
        }
        self!call-the-tool($cancel, $spec, $ctl, %step, $t, $op, $out);
    }

    #| A tool step that failed, for the reason given: the run ends there.
    method !tool-failed(Outcome $out, Str $reason, Str $msg --> List) {
        $out.status = STATUS-FAILED; $out.end-reason = $reason; $out.summary = $msg;
        $out.errors.push($msg);
        (True, False);
    }

    #| An operation this build never performs: the call is recorded as not
    #| performed, and the run stops there, saying why and whether it was
    #| granted either.
    method !never-performed(Control $ctl, %step, Op $op, $granted, Outcome $out --> List) {
        $out.tool-calls.push(doc('ToolCall',
            tool        => %step<tool>,
            op          => %step<op>,
            capability  => $op.capability,
            ok          => False,
            exitCode    => -1,
            unavailable => $op.unavailable,
        ));
        $ctl.emit.(EVENT-TOOL-RESULT, %(
            tool        => %step<tool>,
            op          => %step<op>,
            ok          => False,
            exitCode    => -1,
            unavailable => $op.unavailable,
        ));
        $out.status = STATUS-BLOCKED; $out.end-reason = 'execution_unavailable';
        $out.blocked-on = $op.unavailable;
        $out.blocked-on ~= "; {$op.capability} is not granted either" unless $granted;
        $out.blocked-on ~= " ({self!which-proposal($out.proposal)})" with $out.proposal;
        $out.summary = 'prepared, not executed: ' ~ $op.unavailable;
        (True, False);
    }

    #| A proposal as a person can find it again: its id and its digest.
    method !which-proposal($proposal --> Str) {
        "proposal {$proposal<proposalId>}, digest {$proposal<proposalDigest>}";
    }

    #| The call itself: the procedure's captures put into its parameters,
    #| the tool run, and what it did recorded and read.
    method !call-the-tool(Cancel $cancel, Spec $spec, Control $ctl, %step, $t, $op, Outcome $out --> List) {
        my %params = self!params-with-captures(%step<params> // {}, $spec.captures);
        $ctl.emit.(EVENT-TOOL-CALL, %(
            tool       => %step<tool>,
            op         => %step<op>,
            params     => %params,
            capability => $op.capability,
        ));

        my $res = try $t.run($cancel, %step<op>, %params);
        my %call = doc('ToolCall',
            tool       => %step<tool>,
            op         => %step<op>,
            capability => $op.capability,
            params     => %params,
        );
        return self!refused-call($cancel, %call, $!, $out) if $!;
        self!record-the-call($ctl, %step, %call, $res, $out);

        return (True, True) if $cancel.done;
        return self!not-executed($out, $res.unavailable) if $res.unavailable ne '';
        my $problem = self!what-is-wrong-with-the-answer(%step<op>, $res);
        return self!tool-failed($out, 'engine_error', $problem) if $problem ne '';
        return (True, False) if %step<op> eq 'plan' and not self!take-the-plan(%call, $res, $spec, $ctl, $out);
        $out.summary = %call<summary>;
        (False, False);
    }

    #| A tool step's parameters with the procedure's captures put in; one
    #| that comes out empty is left out.
    method !params-with-captures($given, %captures --> Hash) {
        my %params;
        for $given.kv -> $k, $v {
            my $val = substitute($v ~~ Str ?? $v !! '', %captures);
            %params{$k} = $val if $val ne '';
        }
        %params;
    }

    #| A refused call: nothing ran.  The refusal is the whole answer,
    #| unless the run was stopped meanwhile.
    method !refused-call(Cancel $cancel, %call, $refusal, Outcome $out --> List) {
        my $msg = $refusal.message;
        %call<ok> = False; %call<exitCode> = -1;
        $out.tool-calls.push(%call);
        return (True, True) if $cancel.done and not $cancel.deadline-exceeded;
        my $not-bound = $msg.contains('not configured') || $msg.contains('not bound');
        return self!tool-failed($out, 'tool_unavailable', $msg) if $not-bound;
        self!tool-failed($out, 'invalid_parameters', $msg);
    }

    #| What the call did, on its record and to whoever is watching.
    method !record-the-call(Control $ctl, %step, %call, $res, Outcome $out) {
        %call<argv> = [ |$res.argv ];
        %call<ok> = $res.ok; %call<exitCode> = $res.exit-code;
        %call<durationMs> = ($res.duration * 1000).Int;
        %call<unavailable> = $res.unavailable;
        %call<outputSha256> = $res.output-digest;
        %call<summary> = summarise(%step<op>, $res.data);
        $out.tool-calls.push(%call);
        $ctl.emit.(EVENT-TOOL-RESULT, %(
            tool      => %step<tool>,
            op        => %step<op>,
            ok        => $res.ok,
            exitCode  => $res.exit-code,
            argv      => [ |$res.argv ],
            output    => cap-tail($res.output, 4000),
            truncated => $res.truncated,
        ));
    }

    #| The engine prepared the work and did not execute it, and says why.
    method !not-executed(Outcome $out, $why --> List) {
        $out.status = STATUS-BLOCKED; $out.end-reason = 'execution_unavailable';
        $out.blocked-on = $why;
        $out.blocked-on ~= " ({self!which-proposal($out.proposal)})" with $out.proposal;
        $out.summary = 'prepared, not executed: ' ~ $why;
        (True, False);
    }

    #| Why the engine's answer to this operation will not do, or '' when it
    #| will: a plan needs its document; a status must succeed and give
    #| one; anything else must succeed.
    method !what-is-wrong-with-the-answer($op, $res --> Str) {
        my $said = cap-tail($res.output, 1000);
        given $op {
            when 'plan' {
                return 'the engine returned no plan document: ' ~ $said without $res.data;
            }
            when 'status' {
                return 'status failed: ' ~ $said unless $res.ok;
                return 'the engine returned no status document: ' ~ $said without $res.data;
            }
            default {
                return $op ~ ' failed: ' ~ $said unless $res.ok;
            }
        }
        '';
    }

    #| The engine's plan, kept as the proposal and said.  False where the
    #| engine could not plan: the run stops there with its question.
    method !take-the-plan(%call, $res, Spec $spec, Control $ctl, Outcome $out --> Bool) {
        my %prop = build-proposal($spec, $res.data);
        $out.proposal = %prop;
        $ctl.emit.(EVENT-PROGRESS, %(
            text           => "proposal {%prop<proposalId>} ({%prop<status>}): {%call<summary>}",
            proposalId     => %prop<proposalId>,
            proposalDigest => %prop<proposalDigest>,
        ));
        return True if %prop<status> eq 'planned';
        $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked';
        $out.blocked-on = %prop<question>;
        $out.summary = 'no plan: ' ~ %prop<question>;
        False;
    }

    method !run-boundary(Spec $spec, Control $ctl, %step, Op $op, $ex, Outcome $out --> List) {
        my %call = doc('ToolCall',
            tool       => %step<tool>,
            op         => %step<op>,
            capability => $op.capability,
            ok         => False,
            exitCode   => -1,
        );
        my $approval = $spec.package<approval>;
        return self!no-approval(%call, $out) if not $approval.defined or not $approval<proposal>.defined;
        my $approved = $approval<proposal>;
        my $fresh = $out.proposal;
        return self!no-fresh-plan(%call, $out) without $fresh;
        my %check = doc('ApprovalCheck', paramsHashMatched => params-hash($approval<params>) eq $approval<paramsHash>);
        my $err = self!plan-mismatch($fresh, $approved);
        # the target already carries the approved revision: there is
        # nothing to deploy.  Said as what it is, a no-op, not as a
        # refusal to retry; nothing executes, and the approval stands
        my $want = self!approved-revision($approved);
        if not $err.defined and $want ne '' and self!deployed-revision($fresh) eq $want {
            return self!already-there(%check, $approved, $want, $out);
        }
        my ($result, $failed) = '', Any;
        ($result, $failed, $err) = self!deploy-under-approval($ctl, $approved, $approval, $fresh, $ex) without $err;
        return self!refused-at-the-boundary(%check, %call, $approved, $err, $out) with $err;
        %check<operationMatched> = True;
        %check<detail> = "the fresh plan matches the approved proposal {$approved<proposalId>} "
            ~ "and the approval {$approval<approvalRef>}";
        $out.approval-check = %check;
        my $deployment = Deployment.new(:%step, :%call, :$approval, :$approved, :executor($ex), :$ctl, :$out);
        return $deployment.failed($failed) with $failed;
        $deployment.performed($result);
    }

    #| No approval bound to a proposal: nothing executes, and the run
    #| waits for a person's.
    method !no-approval(%call, Outcome $out --> List) {
        %call<unavailable> = 'no approval bound to a proposal is attached to this package';
        $out.tool-calls.push(%call);
        $out.status = STATUS-BLOCKED; $out.end-reason = 'approval_required';
        $out.blocked-on = "executing needs a person's approval bound to a deployment proposal; "
            ~ "none is attached to this package";
        $out.blocked-on ~= " (a fresh plan was prepared: {self!which-proposal($out.proposal)})" with $out.proposal;
        $out.summary = 'prepared, not executed: no approval';
        (True, False);
    }

    #| No plan of the same target was taken just before: nothing executes.
    method !no-fresh-plan(%call, Outcome $out --> List) {
        %call<unavailable> = 'no fresh plan preceded the execution';
        $out.tool-calls.push(%call);
        $out.status = STATUS-FAILED; $out.end-reason = 'no_fresh_plan';
        $out.errors.push('execution needs a fresh plan of the same target immediately before it');
        (True, False);
    }

    #| Why the fresh plan is not of what was approved, or Str:U when it is.
    method !plan-mismatch($fresh, $approved) {
        return Str if $fresh<service> eq $approved<service> and $fresh<target> eq $approved<target>;
        "the fresh plan is for {$fresh<service> ~ '@' ~ $fresh<target>}, "
            ~ "the approval for {$approved<service> ~ '@' ~ $approved<target>}";
    }

    #| The revision the approval names, or '' when it names none.
    method !approved-revision($approved --> Str) {
        my $want = ($approved<revision> // {})<sha>;
        $want ~~ Str ?? $want !! '';
    }

    #| The revision the fresh plan saw on the target, or '' when it saw none.
    method !deployed-revision($fresh --> Str) {
        my $at = ($fresh<observed> // {})<deployedRevision>;
        $at ~~ Str ?? $at !! '';
    }

    #| The target already carries the approved revision: nothing to do.
    method !already-there(%check, $approved, Str $want, Outcome $out --> List) {
        my $where = $approved<service> ~ '@' ~ $approved<target>;
        %check<operationMatched> = False;
        %check<detail> = "$where is already at {$want.substr(0, 7)}; nothing to deploy";
        $out.approval-check = %check;
        $out.status = STATUS-NO-CHANGE; $out.end-reason = 'already_deployed';
        $out.summary = "$where is already at {$want.substr(0, 7)}; nothing to do";
        (True, False);
    }

    #| The deployment itself, through the engine's gate: (what it said,
    #| how it failed where it ran and did not succeed, why it was refused).
    method !deploy-under-approval(Control $ctl, $approved, $approval, $fresh, $ex --> List) {
        # the long step, and a silent one: say it has begun
        $ctl.emit.(EVENT-PROGRESS, %(
            notice => "checking the approval, then deploying {$approved<service>} to {$approved<target>}",
        ));
        my $result = try gate($approved, $approval, state-from($fresh, $approved), $ex);
        # the engine ran and did not succeed: attempted, not refused
        return ($result, $!, Str) if $! ~~ X::Do321::EngineFailed;
        return ($result, Any, $!.message) if $!;
        ($result, Any, Str);
    }

    #| The approval does not hold for this plan: refused, and nothing executed.
    method !refused-at-the-boundary(%check, %call, $approved, $err, Outcome $out --> List) {
        %check<operationMatched> = False; %check<detail> = $err;
        $out.approval-check = %check;
        $out.denials.push('execute ' ~ $approved<service> ~ '@' ~ $approved<target>);
        %call<unavailable> = 'refused: ' ~ $err;
        $out.tool-calls.push(%call);
        $out.status = STATUS-FAILED; $out.end-reason = 'approval_mismatch';
        $out.errors.push('approval: ' ~ $err);
        $out.summary = 'not executed: ' ~ $err;
        (True, False);
    }
}

#| What the fake adapter does with no script: it asserts every condition
#| met with a labelled proof and completes.
sub default-script(%wp --> List) {
    my @steps = %( kind => 'emit', text => 'fake adapter: starting' ),;
    for @(%wp<completion><conditions> // []).kv -> $i, $ {
        @steps.push(%(
            kind      => 'assert',
            condition => $i + 1,
            met       => True,
            proof     => 'fake adapter: asserted without evidence',
        ));
    }
    @steps.List;
}

#| Did the steps complete with no condition to meet and nothing touched?
sub had-nothing-to-prove(Outcome $out, @conds, Bool $touched --> Bool) {
    return False if $touched;
    return False unless $out.status eq STATUS-COMPLETED;
    return False if $out.external-action.defined;
    return False unless all-met(@conds);
    @conds == 0;
}

sub finish(Outcome $out, @conds, Bool $touched, Int $turns --> Outcome) {
    $out.conditions = @conds;
    $out.cost<turns> = $turns;
    $out.cost<basis> = COST-NONE;      # deterministic: no model was used
    $out.summary = ($out.summary ~ ' (no conditions were declared)').trim
        if had-nothing-to-prove($out, @conds, $touched);
    $out;
}

sub failed(Outcome $out, @conds, Str $err --> Outcome) {
    $out.status = STATUS-FAILED; $out.end-reason = 'failed';
    $out.errors.push($err);
    $out.conditions = @conds;
    $out;
}

#| The engine's plan document wrapped as a deployment-proposal.v1, the
#| engine-owned sections carried verbatim.
sub build-proposal(Spec $spec, %data --> Hash) is export {
    my sub str($m, Str $k) { my $v = $m ~~ Associative ?? $m{$k} !! Any; $v ~~ Str ?? $v !! '' }
    my sub obj(Str $k) { my $v = %data{$k}; $v ~~ Associative ?? %($v) !! Any }
    my sub arr(Str $k) { my $v = %data{$k}; $v ~~ Positional ?? [ |@$v ] !! Any }
    my sub strs(Str $k) { [ |(@(%data{$k} ~~ Positional ?? %data{$k} !! []).grep(Str)) ] }
    my $svc = obj('service');
    my %p = doc('DeploymentProposal',
        schema              => SCHEMA-DEPLOYMENT-PROPOSAL,
        proposalId          => new-ulid(),
        packageId           => $spec.package<packageId>,
        supersedesPackageId => $spec.package<supersedesPackageId>,
        operation           => 'deploy',
        status              => str(%data, 'status'),
        question            => str(%data, 'question'),
        service             => str($svc, 'name'),
        target              => str($svc, 'target'),
        targetHost          => obj('targetHost'),
        repository          => obj('repository'),
        revision            => obj('revision'),
        manifest            => obj('manifest'),
        engine              => obj('engine'),
        observed            => obj('observed'),
        operations          => arr('operations'),
        checks              => arr('checks'),
        unperformed         => strs('unperformed'),
        blockers            => strs('blockers'),
        health              => obj('health'),
        rollback            => obj('rollback'),
        engineCommands      => arr('commands'),
        observedAt          => str(%data, 'observedAt'),
    );
    %p<agent> = agent-ref($spec.agent) with $spec.agent;
    %p<status> = 'blocked' if %p<status> eq '';
    %p<question> = 'the engine could not plan and gave no reason' if %p<status> eq 'blocked' and %p<question> eq '';
    %p<observedAt> = now-stamp() if %p<observedAt> eq '';
    %p<proposalDigest> = proposal-digest(%p);
    %p;
}

#| The agent a proposal was made for: its id, version and digest.
my sub agent-ref($agent --> Hash) {
    doc('AgentRef',
        id      => $agent.id,
        version => $agent.manifest<version>,
        digest  => $agent.digest,
    );
}

#| The steps of a procedure in hand: what the run was given, and how
#| far it has come.
my class StepsInHand {
    has Cancel $.cancel;
    has Spec $.spec;
    has Control $.ctl;
    has @.steps;
    has Outcome $.out;
    has @.conds;                    #= what has been said of each done condition so far
    has %.grants;
    has Bool $.touched is rw = False;   #= true once a file has been written
    has Int $.turns is rw = 0;
    has Int $.arrived is rw = 0;    #= words from a person that came and have not been waited for
}

#| A deployment through the execution boundary, its approval checked
#| against the fresh plan: how it ended, said on the receipt and to
#| whoever is watching.
my class Deployment {
    has %.step;
    has %.call;
    has $.approval;
    has $.approved;
    has $.executor;
    has Control $.ctl;
    has Outcome $.out;

    #| Executed, and it failed: the approval held, nothing was denied,
    #| and the attempt is on the receipt as an attempt.
    method failed($f --> List) {
        %!call<summary> = $f.message;
        $!out.tool-calls.push(%!call);
        $!out.external-action = self!as-an-action("{$f.message} (executor: {$!executor.name})",
            outcome    => 'failed',
            rolledBack => $f.rolled-back,
        );
        self!say-it-ended(False, $f.message);
        $!out.status = STATUS-FAILED; $!out.end-reason = 'deploy_failed';
        $!out.errors.push($f.message);
        $!out.summary = "executed under approval {$!approval<approvalRef>}, and it failed"
            ~ ($f.rolled-back ?? '; the engine rolled back to the earlier release' !! '; the engine said why, below');
        (True, False);
    }

    #| Executed under the approval, and done.
    method performed($result --> List) {
        %!call<ok> = True; %!call<exitCode> = 0; %!call<summary> = $result;
        $!out.tool-calls.push(%!call);
        $!out.external-action = self!as-an-action("$result (executor: {$!executor.name})", outcome => 'performed');
        self!say-it-ended(True, $result);
        $!out.summary = "executed under approval {$!approval<approvalRef>}: $result";
        (False, False);
    }

    #| The deployment as an action outside the run, for the receipt.
    method !as-an-action(Str $result, *%how --> Hash) {
        doc('ExternalAction',
            proposalRef => $!approval<proposalRef>,
            approvalRef => $!approval<approvalRef>,
            action      => 'deploy',
            target      => $!approved<service> ~ '@' ~ $!approved<target>,
            params      => $!approval<params>,
            performedAt => now-stamp(),
            result      => $result,
            |%how,
        );
    }

    #| The tool step's result, for whoever is watching.
    method !say-it-ended(Bool $ok, $result) {
        $!ctl.emit.(EVENT-TOOL-RESULT, %(
            tool     => %!step<tool>,
            op       => %!step<op>,
            ok       => $ok,
            executor => $!executor.name,
            result   => $result,
        ));
    }
}

#| The built-in procedure executor.
sub new-procedure(:%tools --> ProcedureAdapter) is export { ProcedureAdapter.new(:adapter-name<procedure>, :%tools) }
