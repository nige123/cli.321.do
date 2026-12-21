# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::AnswersToItsControllers;

#| Controllers on a run.  When something governs the workspace (an IZ4,
#| found and driven through its controller) and the run is model-driven,
#| the runtime does four things and records each on the receipt:
#|
#|   - the controller's context goes into the prompt before the work;
#|   - the harness's own interception points are used where it has them:
#|     wiring already installed in the project is counted, and what is
#|     missing is registered for this run alone, without writing to the
#|     caller's workspace;
#|   - the hooks report back through a log, so the receipt says how many
#|     really fired instead of assuming they did;
#|   - the finished work is put to the controller.  needs_human and block
#|     end the run blocked with the reason, or the proposal a person must
#|     decide on, in blockedOn; a warning and a check that could not run
#|     go on the uncertain list.  The runtime never records agreement.
#|
#| What a controller's words mean is the controller's business: nothing
#| here reads an IZ4.  Procedures (no model) are outside all of this.
#|
#| A part of Session (Do321::Run): it keeps a Governing for each controller
#| that applies, the controllers' context as the prompt carries it, and
#| where this run's hooks report back.  It reads the session's package,
#| adapter and receipt, and tells the part that keeps what the run was
#| given of each reply a hook delivered.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Harness::Procedure;
use Do321::Controller;
use Do321::Harness::Enforcement;
use Do321::Run::Session::Words;
use Do321::Words;

#| The 321 command a harness should call back from this run's hooks: this
#| very program.  DO_321_HOOK_SELF overrides it (the suite runs from
#| source).  '' when the runtime cannot name itself, which is reported as
#| a gap, never papered over.
sub run-hook-self(--> Str) is export {
    with %*ENV<DO_321_HOOK_SELF> { return $_ if $_ ne '' }
    my $exe = $*EXECUTABLE.Str;
    $exe.IO.basename ~~ m:P5/^(rakupp|raku|rakudo|perl6)/ ?? '' !! $exe;
}

#| One controller's state on one run.
class Governing {
    has $.controller;
    has %.found;
    has Str $.text is rw = '';
    has Bool $.aware is rw = False;
    has Bool $.checked is rw = False;
    has Bool $.verified is rw = False;
    has Str $.human is rw = '';
    has Int $.fired is rw = 0;         # hooks that reported back with the controller's answer
    has Int $.unanswered is rw = 0;    # hooks that fired and could not get one
    has @.checks;
    has @.promises;              # how each promise stood when the finished work was checked
    has @.gaps;
    has %.controls;
    has @.registered;            # controls registered with the harness for this run
    has @.guards;                # guard controls operating, installed or registered
}

role AnswersToItsControllers is export {
    has @!governing;                     # a Governing per controller that applies
    has Str $.policy-text = '';          # the controllers' context, as it goes into the prompt
    has Str $!hook-log = '';             # where this run's hooks report back
    has Int $!hook-lines = 0;

    method controllers(--> List) {
        self.opts.controllers.defined ?? @(self.opts.controllers).List !! default-controllers()
    }

    method !rebuild-policy-text() {
        my @parts = @!governing.grep({ .text ne '' }).map({ "### {.controller.name}\n\n{.text.trim-trailing}" });
        $!policy-text = @parts.join("\n\n");
    }

    #| Find what governs the workspace, take its context for the prompt,
    #| and plan the harness's interception points.
    method apply-controllers() {
        return if self.procedure.defined;
        return if self.adapter ~~ ProcedureAdapter && !self.adapter.controls;
        my $ws = (self.wp<workspace><path> // '').Str;
        return if $ws eq '';
        for self.controllers -> $c {
            self!take-up-the-controller($c, $ws);
        }
        self!rebuild-policy-text;
    }

    #| One controller, where it governs the workspace: its context for the
    #| prompt and the hooks it can have, or why it is not applied.
    method !take-up-the-controller($c, Str $ws) {
        my %found = $c.discover($ws);
        return unless %found;
        my $label = $c.name.uc;
        my $g = Governing.new(:controller($c), :%found);
        @!governing.push($g);
        unless %found<available> {
            self!uncertain(phrase('session.the-controller-is-present-but-not-applied',
                :$label, subject => %found<subject>, why => %found<reason>));
            $g.gaps.push(phrase('session.it-is-not-driven', why => %found<reason>));
            return;
        }
        my ($text, $err) = $c.context($ws);
        with $err {
            self!uncertain(phrase('session.the-controller-is-present-but-not-applied',
                :$label, subject => %found<subject>, why => $err));
            $g.gaps.push(phrase('session.its-context-could-not-be-read', why => $err));
            return;
        }
        $g.text = $text;
        $g.aware = True;
        $g.controls{CTRL-AUTHORITATIVE-CONTEXT} = phrase('session.in-the-prompt');
        $g.checks.push(%(
            point  => POINT-CONTEXT,
            result => RESULT-PASS,
            reason => phrase('session.the-context-is-in-the-prompt')
        ));
        self!plan-hooks($g, $ws);
        self.append-history(doc('HistoryLine',
            kind         => 'controller-context',
            instructions => [ "$label {%found<subject>} {%found<digest>}" ]
        ));
        # nothing is said to the person: a policy that is in place and
        # holds is silent.  The check above keeps the fact for the record.
    }

    #| Which of the harness's controls will operate for a controller on
    #| this run: what the project already has installed, what can be
    #| registered for the run, and what the harness does not have.
    method !plan-hooks(Governing $g, Str $ws) {
        my @wants = $g.controller.wants;
        my %caps = self.adapter.headless-controls;
        my %installed = self.adapter.verify-controller($ws.IO, $g.controller.name, @wants);
        my $hook-self = run-hook-self();
        for @wants -> $ctl {
            # the runtime puts the context in the prompt itself
            next if $ctl eq CTRL-AUTHORITATIVE-CONTEXT;
            self!plan-a-control($g, $ctl, control-strength(%caps, $ctl), %installed, $hook-self);
        }
    }

    #| How one control will operate: installed in the project, or
    #| registered for this run; otherwise it is done without.
    method !plan-a-control(Governing $g, $ctl, $strength, %installed, Str $hook-self) {
        my $guard = is-in($ctl, [CTRL-FILESYSTEM-GUARD, CTRL-SHELL-GUARD, CTRL-PRE-TOOL, CTRL-PRE-ACTION]);
        if $strength eq STRENGTH-NONE {
            return self!do-without-the-control($g, $ctl, 'unavailable',
                phrase('session.the-control-is-not-available-in',
                    control => control-label($ctl), harness => self.adapter.name));
        }
        if (%installed{$ctl} // '') eq 'installed' {
            $g.controls{$ctl} = phrase('session.installed-in-the-project', :$strength)
        }
        elsif self.adapter.can-register-hooks && $hook-self ne '' {
            $g.controls{$ctl} = phrase('session.registered-for-this-run', :$strength);
            $g.registered.push($ctl);
        }
        else {
            my $why = $hook-self eq ''
                ?? phrase('session.the-runtime-could-not-name-its-command')
                !! phrase('session.the-harness-takes-no-hooks-for-one-run', harness => self.adapter.name);
            return self!do-without-the-control($g, $ctl, 'not registered',
                phrase('session.the-control-could-not-be-registered', control => control-label($ctl)) ~ $why);
        }
        $g.guards.push($ctl) if $guard && $strength eq STRENGTH-ENFORCES;
    }

    #| A control that will not operate on this run.  The check at the end
    #| of the run the runtime makes itself; any other is a gap, as said.
    method !do-without-the-control(Governing $g, $ctl, Str $state, Str $gap) {
        if $ctl eq CTRL-POST-RUN { $g.controls{$ctl} = phrase('session.by-the-runtime-at-the-end-of-the-run'); return }
        $g.controls{$ctl} = $state;
        $g.gaps.push($gap);
    }

    #| What the adapter needs to carry this run's hooks: the controls to
    #| register, the command to call back, and where the hooks report.
    method hook-spec(--> Hash) {
        my %by;
        for @!governing -> $g { %by{$g.controller.name} = [ |$g.registered ] if $g.registered.elems > 0 }
        my $any = so @!governing.grep({ .registered.elems > 0 || .guards.elems > 0 });
        return %() unless $any;
        if $!hook-log eq '' {
            $!hook-log = $*TMPDIR.add("321-hooks-{self.receipt<runId>}-{(^1_000_000).pick}.ndjson").Str;
            try $!hook-log.IO.spurt('');
        }
        %(
            hook-controls => %by,
            hook-self     => run-hook-self(),
            hook-env      => %( DO_321_HEADLESS => '1', DO_321_HOOK_LOG => $!hook-log )
        );
    }

    #| Read what the hooks reported since the last look.  A refusal or a
    #| warning is recorded in full; a pass is only counted.
    method read-hook-log() {
        return if $!hook-log eq '' || !$!hook-log.IO.f;
        my @lines = $!hook-log.IO.lines;
        my $i = $!hook-lines;
        while $i < @lines.elems {
            my $rec = try parse-json(@lines[$i]);
            $i++;
            self!hear-a-hook($rec);
        }
        $!hook-lines = @lines.elems;
    }

    #| One line a hook wrote: what it delivered, and what it said of its
    #| controller's answer.
    method !hear-a-hook($rec) {
        # a hook line that cannot be read may have carried a reply the record lacks
        unless $rec ~~ Associative {
            self!note-a-hook-went-unrecorded;
            return;
        }
        # what 321's own hook answered the harness is a delivery like any other
        self.deliver-hash('hook', ~$rec<reply><sha256>, +($rec<reply><bytes> // 0))
            if $rec<reply> ~~ Associative && ($rec<reply><sha256> // '') ne '';
        my $g = @!governing.first({ .controller.name eq ($rec<controller> // '') });
        return without $g;
        # A hook that owed the controller no question (a turn that could
        # not have changed a file) answered nothing: it is not a hook
        # that fired, and never counts towards guarded.
        return if ($rec<asked>:exists) && !$rec<asked>;
        # A hook that could not get the controller's answer checked
        # nothing: it is counted apart and never as protection.
        return self!count-a-hook-left-unanswered($g, $rec) if ($rec<result> // '') eq RESULT-UNAVAILABLE;
        $g.fired = $g.fired + 1;
        return if ($rec<result> // '') eq RESULT-PASS;
        self!record-what-the-hook-refused($g, $rec);
    }

    method !count-a-hook-left-unanswered($g, $rec) {
        $g.unanswered = $g.unanswered + 1;
        $g.checks.push(%(
            point   => (($rec<point> // '') || POINT-ACTION).Str,
            result  => RESULT-UNAVAILABLE,
            control => ($rec<control> // '').Str,
            reason  => ($rec<reason> // '').Str
        ));
        $g.gaps.push(phrase('session.a-hook-could-not-ask',
            controller => $g.controller.name, why => ($rec<reason> // '').Str));
    }

    #| A refusal or a warning a hook brought back, recorded in full.
    method !record-what-the-hook-refused($g, $rec) {
        my %c = point   => ($rec<point> // 'action').Str,
                result  => ($rec<result> // '').Str,
                control => ($rec<control> // '').Str;
        %c<point> = POINT-ACTION if %c<point> eq '';
        %c<reason> = $rec<reason>.Str if ($rec<reason> // '') ne '';
        %c<invariants> = [ |@($rec<invariants> // []).map(*.Str) ] if @($rec<invariants> // []);
        $g.checks.push(%c);
        $g.human = phrase('session.a-person-was-required-during-the-work')
            if %c<result> eq RESULT-NEEDS-HUMAN;
    }

    #| Take the context again when what governs changed between attempts.
    method refresh-controllers(Int $n) {
        my $ws = (self.wp<workspace><path> // '').Str;
        my $changed = False;
        for @!governing.grep(*.aware) -> $g {
            my %now = $g.controller.discover($ws);
            next unless %now && %now<available> && (%now<digest> // '') ne ($g.found<digest> // '');
            my ($text, $err) = $g.controller.context($ws);
            next with $err;
            $g.text = $text;
            $g.found<digest> = %now<digest>;
            $changed = True;
            self.append-history(doc('HistoryLine',
                kind         => 'controller-context',
                attempt      => $n,
                instructions => [
                    phrase('session.what-governs-changed-and-was-re-read',
                        label => $g.controller.name.uc, subject => %now<subject>,
                        digest => %now<digest>)
                ]
            ));
            self.emit(EVENT-PROGRESS,
                %( text => phrase('session.the-policy-changed-during-the-run', label => $g.controller.name.uc) ));
        }
        self!rebuild-policy-text if $changed;
    }

    #| Put the finished work to each controller, and record on the receipt
    #| what governed the run and how strongly.
    method check-controllers() {
        return unless @!governing;
        my %r := self.receipt;
        my $ws = (self.wp<workspace><path> // '').Str;
        self.read-hook-log;
        if is-in(%r<status>, [STATUS-COMPLETED, STATUS-NO-CHANGE]) {
            self!put-the-work-to($_, $ws) for @!governing.grep(*.aware);
        }
        %r<evidence><controllers> = [ |@!governing.map({ self!controller-evidence($_) }) ];
        try $!hook-log.IO.unlink if $!hook-log ne '';
    }

    # !put-the-work-to is Session's own: it reads the agent's last words,
    # which Session keeps.  The steps it takes follow here.

    method !say-it-was-not-checked($g, Str $label, $v) {
        my %r := self.receipt;
        # The end-of-work check is one the runtime enforces.  When
        # it cannot be performed the work is not passed off as
        # completed: the run ends blocked, saying enforcement could
        # not be performed, for a person to look at.
        self!uncertain(phrase('session.the-finished-work-was-not-checked-by', :$label, why => $v.reason));
        $g.gaps.push(phrase('session.the-finished-work-was-not-checked', why => $v.reason));
        $g.checks.push(%( point => POINT-VERIFY, result => RESULT-UNAVAILABLE, reason => $v.reason ));
        return if %r<status> eq STATUS-BLOCKED;
        %r<status> = STATUS-BLOCKED;
        %r<blockedOn> = phrase('session.enforcement-could-not-be-performed', :$label, why => $v.reason);
        self.emit(EVENT-PROGRESS, %( text => phrase('session.the-policy-could-not-check-the-work', :$label) ));
    }

    #| What the controller checked, part by part, and whether the work was verified and which promises it stood by.
    method !record-what-was-checked($g, $v) {
        if $v.parts { self!record-each-part-checked($g, $v) }
        elsif $v.point eq POINT-CHANGE { $g.checked = True }
        $g.checks.push($v.record);
        $g.verified = $v.point eq POINT-VERIFY && $v.result eq RESULT-PASS;
        if $v.point eq POINT-VERIFY { with promise-standings($v.evidence) -> @p { $g.promises = @p if @p } }
    }

    #| Each part of the work the controller checked; the work counts as
    #| checked once its change was.
    method !record-each-part-checked($g, $v) {
        for @($v.parts) -> %p {
            $g.checks.push(%( point => "{$v.point}/{%p<part>}", result => %p<result>, reason => %p<detail> ));
            $g.checked = True if %p<part> eq 'change' && %p<result> ne 'not_checked';
        }
    }

    method !block-on-what-it-said($g, Str $label, $v) {
        my %r := self.receipt;
        %r<status> = STATUS-BLOCKED;
        if $v.result eq RESULT-NEEDS-HUMAN {
            %r<blockedOn> = $v.proposal ne '' ?? $v.proposal !! "$label: {$v.reason}";
            $g.human = phrase('session.a-person-must-agree-and-none-has');
            self.emit(EVENT-PROGRESS, %( text => phrase('session.the-policy-waits-for-a-person', :$label) ));
        }
        else {
            %r<blockedOn> = "$label: {$v.reason}";
            self.emit(EVENT-PROGRESS, %( text => phrase('session.the-policy-did-not-pass-the-work', :$label) ));
        }
    }

    method !controller-evidence(Governing $g --> Hash) {
        my @levels;
        @levels.push(PROTECT-AWARE) if $g.aware;
        @levels.push(PROTECT-CHECKED) if $g.checked;
        @levels.push(PROTECT-GUARDED) if $g.guards && self!counts-as-guarded($g);
        @levels.push(PROTECT-VERIFIED) if $g.verified;
        my @checks;
        for @($g.checks) -> %c { @checks.push(doc('ControllerCheck', |%c)) }
        doc('ControllerEvidence',
            name          => $g.controller.name,
            harness       => self.adapter.name,
            subject       => ($g.found<subject> // '').Str,
            digest        => ($g.found<digest> // '').Str,
            levels        => [ |@levels ],
            controls      => %( $g.controls ),
            checks        => @checks,
            hooksFired    => $g.fired,
            humanDecision => ($g.human ne '' ?? $g.human !! phrase('session.no-human-decision-was-needed')),
            gaps          => [ |$g.gaps.unique ],
            |($g.promises ?? (promises => [ $g.promises.map({ doc('PromiseStanding', |$_) }) ]) !! ())
        );
    }

    #| Interception that was wired counts as guarded only where hooks
    #| fired and every one got its answer; otherwise the gap is said.
    method !counts-as-guarded(Governing $g --> Bool) {
        return True if $g.fired > 0 && $g.unanswered == 0;
        if $g.unanswered > 0 {
            $g.gaps.push(phrase('session.some-hooks-could-not-ask-so-it-is-not-guarded',
                unanswered => $g.unanswered, controller => $g.controller.name));
            return False;
        }
        $g.gaps.push(phrase('session.no-hook-reported-so-it-is-not-guarded'));
        False;
    }
}
