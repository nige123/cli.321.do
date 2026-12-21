# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::FillsItsReceipt;

#| What the last attempt left, copied onto the receipt: the conditions in
#| the contract's own order, the evidence, what is known of each skill and
#| each resource, who stopped a run that was stopped, and whether a blocker
#| was seen by 321 or is only the agent's word.  Session's fill names
#| these steps in order.
#|
#| A part of Session (Do321::Run): it reads the session's package,
#| options, skills, resources and directives, and writes the receipt.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Run::Resources;
use Do321::Skill::Bundle;
use Do321::Run::Session::Words;
use Do321::Words;

role FillsItsReceipt is export {
    #| The conditions, aligned to the contract by index and never reordered.
    method !fill-the-conditions(Outcome $out) {
        my %r := self.receipt;
        my $n = @(self.wp<completion><conditions> // []).elems;
        my @conds;
        for ^$n -> $i {
            my $c = $i < $out.conditions.elems ?? $out.conditions[$i] !! Any;
            @conds.push($c.defined && ($c<met> || ($c<proof> // '') ne '')
                ?? doc('ConditionProof', met => so $c<met>, proof => $c<proof>)
                !! doc('ConditionProof',
                    met => False, proof => phrase('session.no-answer-was-reported-for-this-condition')));
        }
        %r<conditions> = @conds;
    }

    #| What the last attempt left as evidence: denials, errors, tool calls,
    #| a proposal, a plan to delegate, and what the agent said it needs.
    method !fill-the-evidence(Outcome $out) {
        my %r := self.receipt;
        %r<evidence><denials> = [ |$out.denials ] if $out.denials;
        %r<evidence><errors> = [ |@(%r<evidence><errors> // []), |$out.errors ]
            if $out.errors || %r<evidence><errors>.defined;
        %r<evidence><noChange> = $out.status eq STATUS-NO-CHANGE;
        %r<evidence><externalAction> = $out.external-action if $out.external-action.defined;
        %r<evidence><approvalCheck> = $out.approval-check if $out.approval-check.defined;
        %r<evidence><toolCalls> = [ |@(%r<evidence><toolCalls> // []), |$out.tool-calls ] if $out.tool-calls;
        with self.tool-failures { %r<evidence><toolFailures> = [ |$_ ] if .elems }
        %r<evidence><proposal> = $out.proposal if $out.proposal.defined;
        # A plan of work is kept only from a run that was given something
        # to delegate: anything else's is words, and no plan.
        %r<evidence><delegation> = %( units => [ |$out.delegation ] )
            if $out.delegation && ((self.wp<capabilities> // {})<delegable>:exists);
        # What the agent said it needs and was not given.  Nothing is
        # granted here: the receipt says, for each, what a person may do.
        %r<evidence><needs> = self.needs-paths($out.needs) if $out.needs;
    }

    #| what is known of each skill pinned for the run; and a folder
    #| that changed while it ran is said, since what was read of it can
    #| no longer be shown to be the release
    method !fill-the-skills() {
        return unless self.skills;
        my %r := self.receipt;
        %r<skills> = [ |self.skill-evidence ];
        for self.skills.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED }) -> %sk {
            my @p = try installed-bundle-problems(self.opts.skills-home, %sk<id>, %sk<version>);
            next unless @p;
            %r<evidence><errors> = [
                |@(%r<evidence><errors> // []),
                phrase('session.the-skills-folder-changed-during-the-run', skill => %sk<id>, problems => @p.join('; '))
            ];
        }
    }

    #| where the work was done, for every run that was given more than
    #| its own directory
    method !fill-the-resources() {
        return unless self.resources;
        my %r := self.receipt;
        my @ev = self.resources.map({ resource-evidence($_, (self.resources-before{.<name>} // {}).Hash) });
        %r<evidence><resources> = [ |@ev ];
        for @ev.grep({ .<changedThoughReadOnly> }) -> %e {
            %r<evidence><errors> = [
                |@(%r<evidence><errors> // []),
                phrase('session.a-resource-given-to-read-was-changed', name => %e<name>)
            ];
        }
    }

    #| A run that was stopped says who stopped it, and what cannot be undone.
    method !fill-the-stop(Outcome $out) {
        my %r := self.receipt;
        return unless %r<status> eq STATUS-STOPPED;
        %r<stop> = self.dir.stop-info(self.now.());
        %r<summary> = phrase('session.stopped-and-why', reason => %r<stop><reason>)
            if %r<summary> eq '' || %r<summary> eq $out.summary;
        return unless $out.external-action.defined;
        %r<uncertain> = [
            |@(%r<uncertain> // []),
            phrase('session.an-external-action-is-not-undone')
        ];
    }

    #| Whether a blocked run's blocker was seen by 321 or is only the
    #| agent's word.  Blocked by 321 itself (unmet conditions, a
    #| controller, a procedure's own step): observed.  Blocked on the
    #| agent's say-so: observed only when the run recorded a failing tool,
    #| a denial or an error; otherwise reported.  The status stands either
    #| way: this records, it does not judge.
    method blocked-evidence(Outcome $last) {
        my %r := self.receipt;
        return unless %r<status> eq STATUS-BLOCKED;
        my %e = %r<evidence> // {};
        my $seen = so (@(%e<toolFailures> // []) || @(%e<denials> // []) || @(%e<errors> // []));
        my $agents-word = $last.status eq STATUS-BLOCKED && !self.procedure.defined;
        %r<blockedEvidence> = !$agents-word || $seen ?? 'observed' !! 'reported';
    }
}
