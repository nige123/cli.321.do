# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Governance;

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
#| Each controller that applies has a Governing, which keeps how it
#| stands on this run.  Procedures (no model) are outside all of this.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Controller;
use Do321::Harness::Procedure;
use Do321::Run::Session::Receipt;
use Do321::Run::Session::Telling;
use Do321::Run::Session::InstructionHistory;
use Do321::Run::Session::Deliveries;
use Do321::Run::Session::Placement;
use Do321::Run::Session::Governance::Governing;
use Do321::Run::Session::Governance::HookLog;
use Do321::Words;

class Governance is export {
    has @.controllers;                      # those that drive this run
    has Str $.workspace = '';               # what they may govern
    has Placement $.placement;
    has Receipt $.receipt;
    has Telling $.telling;
    has InstructionHistory $.history;
    has Deliveries $.deliveries;
    has @!governing;                        # a Governing for each controller that applies
    has Str $.policy-text = '';             # the controllers' context, as it goes into the prompt
    has HookLog $!hooks = HookLog.new;      # where this run's hooks report back

    # --------------------------------------------------------- before the work

    #| Find what governs the workspace, take its context for the prompt,
    #| and plan the harness's interception points.
    method apply() {
        return if $!placement.is-a-procedure;
        return if $!placement.adapter ~~ ProcedureAdapter and not $!placement.adapter.controls;
        return if $!workspace eq '';
        self!take-up($_) for @!controllers;
        self!gather-the-policy-text;
    }

    #| One controller, where it governs the workspace: its context for the
    #| prompt and the hooks it can have, or why it is not applied.
    method !take-up($controller) {
        my %found = $controller.discover($!workspace);
        return unless %found;
        my $g = Governing.new(:$controller, :%found);
        @!governing.push($g);
        return self!leave-unapplied($g, %found<reason>, phrase('session.it-is-not-driven', why => %found<reason>))
            unless %found<available>;
        my ($text, $error) = $controller.context($!workspace);
        return self!leave-unapplied($g, $error, phrase('session.its-context-could-not-be-read', why => $error))
            with $error;
        $g.is-in-the-prompt($text);
        $g.plan-its-controls($!placement.adapter, $!workspace, run-hook-self());
        $!history.add(doc('HistoryLine',
            kind         => 'controller-context',
            instructions => [ "{$g.label} {%found<subject>} {%found<digest>}" ]
        ));
        # nothing is said to the person: a policy that is in place and
        # holds is silent.  The check kept on the Governing is the record.
    }

    #| A controller that governs the workspace and is not applied: the receipt cannot vouch for it.
    method !leave-unapplied(Governing $g, $why, Str $gap) {
        $!receipt.uncertain(phrase('session.the-controller-is-present-but-not-applied',
            label => $g.label, subject => $g.found<subject>, :$why));
        $g.is-not-applied($gap);
    }

    method !gather-the-policy-text() {
        my @parts = @!governing.grep({ .text ne '' }).map({ "### {.name}\n\n{.text.trim-trailing}" });
        $!policy-text = @parts.join("\n\n");
    }

    #| Take the context again when what governs changed between attempts.
    method refresh(Int $attempt) {
        my @re-read = @!governing.grep(*.aware).grep({ self!read-again-if-changed($_, $attempt) });
        self!gather-the-policy-text if @re-read;
    }

    #| True where what this controller governs changed and its context was read again.
    method !read-again-if-changed(Governing $g, Int $attempt --> Bool) {
        my %now = $g.controller.discover($!workspace);
        return False unless %now;
        return False unless %now<available>;
        return False if (%now<digest> // '') eq ($g.found<digest> // '');
        my ($text, $error) = $g.controller.context($!workspace);
        return False with $error;
        $g.was-re-read($text, %now<digest>);
        $!history.add(doc('HistoryLine',
            kind         => 'controller-context',
            :$attempt,
            instructions => [
                phrase('session.what-governs-changed-and-was-re-read',
                    label => $g.label, subject => %now<subject>, digest => %now<digest>)
            ]
        ));
        $!telling.progress(phrase('session.the-policy-changed-during-the-run', label => $g.label));
        True;
    }

    # ------------------------------------------------------- while the run works

    #| What the adapter needs to carry this run's hooks: the controls to
    #| register, the command to call back, and where the hooks report.
    method hook-spec(--> Hash) {
        return %() unless @!governing.first(*.needs-hooks);
        $!hooks.begin($!receipt.run-id);
        %(
            hook-controls => %( @!governing.grep(*.registered).map(-> $g { $g.name => [ |$g.registered ] }) ),
            hook-self     => run-hook-self(),
            hook-env      => $!hooks.env
        );
    }

    #| Hear what the hooks reported since the last look.  A refusal or a
    #| warning is recorded in full; a pass is only counted.
    method hear-the-hooks() {
        self!hear-a-hook($_) for $!hooks.new-records;
    }

    #| One line a hook wrote: what it delivered, and what it said of its controller's answer.
    method !hear-a-hook($said) {
        # a hook line that cannot be read may have carried a reply the record lacks
        return $!deliveries.a-hook-went-unrecorded unless $said ~~ Associative;
        # what 321's own hook answered the harness is a delivery like any other
        $!deliveries.deliver-hash('hook', ~$said<reply><sha256>, +($said<reply><bytes> // 0))
            if $said<reply> ~~ Associative and ($said<reply><sha256> // '') ne '';
        my $g = @!governing.first({ .name eq ($said<controller> // '') });
        .heard-a-hook($said) with $g;
    }

    # -------------------------------------------------- when the work is finished

    #| Put the finished work to each controller, and record on the receipt
    #| what governed the run and how strongly.  $final-words is what the
    #| agent said at the end, beyond its summary.
    method check-the-finished-work(Str $final-words) {
        return unless @!governing;
        self.hear-the-hooks;
        if $!receipt.ended-well {
            self!put-the-work-to($_, $final-words) for @!governing.grep(*.aware);
        }
        $!receipt.controllers-are(@!governing.map({ .evidence($!placement.harness) }).List);
        $!hooks.remove;
    }

    #| Put the finished work to one controller: its verdict, or that it
    #| could not be checked, goes on the record, and a verdict that stops
    #| the work blocks the run.
    method !put-the-work-to(Governing $g, Str $final-words) {
        my $words = $!receipt.summary ~ ($final-words ne '' ?? "\n\n$final-words" !! '');
        my $verdict = $g.controller.verify($!workspace, %( summary => $words ));
        $verdict = $g.controller.check-change($!workspace) unless $verdict.ran;
        return self!say-it-was-not-checked($g, $verdict.reason) unless $verdict.ran;
        $g.checked-the-work($verdict);
        $!receipt.uncertain($_) for @($verdict.uncertain);
        return unless $verdict.stops;
        return if $!receipt.ended(STATUS-BLOCKED);
        self!block-on-what-it-said($g, $verdict);
    }

    #| The end-of-work check is one the runtime enforces.  When it cannot
    #| be performed the work is not passed off as completed: the run ends
    #| blocked, saying enforcement could not be performed, for a person to
    #| look at.
    method !say-it-was-not-checked(Governing $g, Str $why) {
        $!receipt.uncertain(phrase('session.the-finished-work-was-not-checked-by', label => $g.label, :$why));
        $g.could-not-check-the-work($why);
        return if $!receipt.ended(STATUS-BLOCKED);
        $!receipt.block-on(phrase('session.enforcement-could-not-be-performed', label => $g.label, :$why));
        $!telling.progress(phrase('session.the-policy-could-not-check-the-work', label => $g.label));
    }

    #| The controller's verdict stops the work: the run ends blocked, on
    #| the proposal a person must decide or on the reason it did not pass.
    method !block-on-what-it-said(Governing $g, $verdict) {
        my $its-reason = "{$g.label}: {$verdict.reason}";
        unless $verdict.result eq RESULT-NEEDS-HUMAN {
            $!receipt.block-on($its-reason);
            $!telling.progress(phrase('session.the-policy-did-not-pass-the-work', label => $g.label));
            return;
        }
        $!receipt.block-on($verdict.proposal ne '' ?? $verdict.proposal !! $its-reason);
        $g.waits-for-a-person;
        $!telling.progress(phrase('session.the-policy-waits-for-a-person', label => $g.label));
    }
}
