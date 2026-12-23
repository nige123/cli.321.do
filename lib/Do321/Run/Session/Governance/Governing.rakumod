# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Governance::Governing;

#| One controller's standing on one run: what it found governing the
#| workspace, its context as the prompt carries it, which of the harness's
#| controls operate for it, what its hooks reported, and what it said of
#| the finished work.  At the end it gives the receipt its evidence: how
#| far the run was governed (aware, checked, guarded, verified), each
#| check, and every gap, said rather than papered over.
#|
#| What a controller's words mean is the controller's business: nothing
#| here reads an IZ4.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Controller;
use Do321::Harness::Enforcement;
use Do321::Words;

class Governing is export {
    has $.controller;
    has %.found;                    # what it found: the subject, its digest, whether it can be driven
    has Str $.text is rw = '';      # its context, as it goes into the prompt
    has Bool $.aware = False;       # the agent was told
    has Bool $.checked = False;     # the change was put to it
    has Bool $.verified = False;    # the finished work passed
    has Str $.human = '';           # what was needed of a person
    has Int $.fired = 0;            # hooks that reported back with the controller's answer
    has Int $.unanswered = 0;       # hooks that fired and could not get one
    has @.checks;
    has @.promises;                 # how each promise stood when the finished work was checked
    has @.gaps;
    has %.controls;
    has @.registered;               # controls registered with the harness for this run
    has @.guards;                   # guard controls operating, installed or registered

    method name(--> Str) { $!controller.name }
    method label(--> Str) { $!controller.name.uc }
    method needs-hooks(--> Bool) { @!registered.elems > 0 || @!guards.elems > 0 }

    # ------------------------------------------------------- as it is taken up

    #| It governs the workspace and cannot be applied: the gap is said.
    method is-not-applied(Str $gap) { @!gaps.push($gap) }

    #| Its context goes into the prompt, before the work.
    method is-in-the-prompt(Str $text) {
        $!text = $text;
        $!aware = True;
        %!controls{CTRL-AUTHORITATIVE-CONTEXT} = phrase('session.in-the-prompt');
        @!checks.push(%(
            point  => POINT-CONTEXT,
            result => RESULT-PASS,
            reason => phrase('session.the-context-is-in-the-prompt')
        ));
    }

    #| What governs changed between attempts: its context was read again.
    method was-re-read(Str $text, Str $digest) {
        $!text = $text;
        %!found<digest> = $digest;
    }

    #| Which of the harness's controls will operate for it on this run:
    #| what the project already has installed, what can be registered for
    #| the run, and what the harness does not have.
    method plan-its-controls($adapter, Str $workspace, Str $hook-self) {
        my @wants = $!controller.wants;
        my %can = $adapter.headless-controls;
        my %installed = $adapter.verify-controller($workspace.IO, $!controller.name, @wants);
        for @wants -> $control {
            # the runtime puts the context in the prompt itself
            next if $control eq CTRL-AUTHORITATIVE-CONTEXT;
            self!plan-a-control($control, control-strength(%can, $control), $adapter,
                installed => (%installed{$control} // '') eq 'installed', :$hook-self);
        }
    }

    #| How one control will operate: installed in the project, or
    #| registered for this run; otherwise it is done without.
    method !plan-a-control($control, $strength, $adapter, Bool :$installed, Str :$hook-self) {
        return self!do-without($control, 'unavailable', phrase('session.the-control-is-not-available-in',
            control => control-label($control), harness => $adapter.name)) if $strength eq STRENGTH-NONE;
        my $can-register = $adapter.can-register-hooks && $hook-self ne '';
        if not $installed and not $can-register {
            my $why = $hook-self eq ''
                ?? phrase('session.the-runtime-could-not-name-its-command')
                !! phrase('session.the-harness-takes-no-hooks-for-one-run', harness => $adapter.name);
            return self!do-without($control, 'not registered',
                phrase('session.the-control-could-not-be-registered', control => control-label($control)) ~ $why);
        }
        %!controls{$control} = $installed
            ?? phrase('session.installed-in-the-project', :$strength)
            !! phrase('session.registered-for-this-run', :$strength);
        @!registered.push($control) unless $installed;
        my $is-a-guard = is-in($control, [CTRL-FILESYSTEM-GUARD, CTRL-SHELL-GUARD, CTRL-PRE-TOOL, CTRL-PRE-ACTION]);
        @!guards.push($control) if $is-a-guard and $strength eq STRENGTH-ENFORCES;
    }

    #| A control that will not operate on this run.  The check at the end
    #| of the run the runtime makes itself; any other is a gap, as said.
    method !do-without($control, Str $state, Str $gap) {
        if $control eq CTRL-POST-RUN {
            %!controls{$control} = phrase('session.by-the-runtime-at-the-end-of-the-run');
            return;
        }
        %!controls{$control} = $state;
        @!gaps.push($gap);
    }

    # ------------------------------------------------------ while the run works

    #| One line a hook of its wrote: what it said of the controller's answer.
    method heard-a-hook(%said) {
        # A hook that owed the controller no question (a turn that could
        # not have changed a file) answered nothing: it is not a hook
        # that fired, and never counts towards guarded.
        return if (%said<asked>:exists) and not %said<asked>;
        # A hook that could not get the controller's answer checked
        # nothing: it is counted apart and never as protection.
        return self!a-hook-could-not-ask(%said) if (%said<result> // '') eq RESULT-UNAVAILABLE;
        $!fired++;
        return if (%said<result> // '') eq RESULT-PASS;
        self!a-hook-brought-back(%said);
    }

    method !a-hook-could-not-ask(%said) {
        $!unanswered++;
        @!checks.push(%(
            point   => ((%said<point> // '') || POINT-ACTION).Str,
            result  => RESULT-UNAVAILABLE,
            control => (%said<control> // '').Str,
            reason  => (%said<reason> // '').Str
        ));
        @!gaps.push(phrase('session.a-hook-could-not-ask', controller => self.name, why => (%said<reason> // '').Str));
    }

    #| A refusal or a warning a hook brought back, recorded in full.
    method !a-hook-brought-back(%said) {
        my %check = point   => (%said<point> // 'action').Str,
                    result  => (%said<result> // '').Str,
                    control => (%said<control> // '').Str;
        %check<point> = POINT-ACTION if %check<point> eq '';
        %check<reason> = %said<reason>.Str if (%said<reason> // '') ne '';
        %check<invariants> = [ |@(%said<invariants> // []).map(*.Str) ] if @(%said<invariants> // []);
        @!checks.push(%check);
        $!human = phrase('session.a-person-was-required-during-the-work') if %check<result> eq RESULT-NEEDS-HUMAN;
    }

    # ------------------------------------------------- when the work is finished

    #| The finished work could not be put to it: a gap, and a check that says so.
    method could-not-check-the-work(Str $why) {
        @!gaps.push(phrase('session.the-finished-work-was-not-checked', :$why));
        @!checks.push(%( point => POINT-VERIFY, result => RESULT-UNAVAILABLE, reason => $why ));
    }

    #| What it checked, part by part, whether the work was verified, and
    #| which promises it stood by.
    method checked-the-work($verdict) {
        if $verdict.parts { self!checked-each-part($verdict) }
        elsif $verdict.point eq POINT-CHANGE { $!checked = True }
        @!checks.push($verdict.record);
        $!verified = $verdict.point eq POINT-VERIFY && $verdict.result eq RESULT-PASS;
        return unless $verdict.point eq POINT-VERIFY;
        with promise-standings($verdict.evidence) -> @standings { @!promises = @standings if @standings }
    }

    #| Each part of the work it checked; the work counts as checked once its change was.
    method !checked-each-part($verdict) {
        for @($verdict.parts) -> %part {
            @!checks.push(%(
                point  => "{$verdict.point}/{%part<part>}",
                result => %part<result>,
                reason => %part<detail>
            ));
            $!checked = True if %part<part> eq 'change' and %part<result> ne 'not_checked';
        }
    }

    #| The work waits for a person, and none has agreed.
    method waits-for-a-person() { $!human = phrase('session.a-person-must-agree-and-none-has') }

    #| What the receipt says of it, for a run placed on $harness.
    method evidence(Str $harness --> Hash) {
        my @levels;
        @levels.push(PROTECT-AWARE) if $!aware;
        @levels.push(PROTECT-CHECKED) if $!checked;
        @levels.push(PROTECT-GUARDED) if @!guards and self!counts-as-guarded;
        @levels.push(PROTECT-VERIFIED) if $!verified;
        doc('ControllerEvidence',
            name          => self.name,
            :$harness,
            subject       => (%!found<subject> // '').Str,
            digest        => (%!found<digest> // '').Str,
            levels        => [ |@levels ],
            controls      => %( %!controls ),
            checks        => [ @!checks.map(-> %check { doc('ControllerCheck', |%check) }) ],
            hooksFired    => $!fired,
            humanDecision => ($!human ne '' ?? $!human !! phrase('session.no-human-decision-was-needed')),
            gaps          => [ |@!gaps.unique ],
            |(@!promises ?? (promises => [ @!promises.map({ doc('PromiseStanding', |$_) }) ]) !! ())
        );
    }

    #| Interception that was wired counts as guarded only where hooks
    #| fired and every one got its answer; otherwise the gap is said.
    method !counts-as-guarded(--> Bool) {
        return True if $!fired > 0 and $!unanswered == 0;
        @!gaps.push($!unanswered > 0
            ?? phrase('session.some-hooks-could-not-ask-so-it-is-not-guarded',
                unanswered => $!unanswered, controller => self.name)
            !! phrase('session.no-hook-reported-so-it-is-not-guarded'));
        False;
    }
}
