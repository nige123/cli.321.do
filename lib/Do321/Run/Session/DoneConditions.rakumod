# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::DoneConditions;

#| The work is done when the package's done conditions say so, not when the
#| agent does.  Here are the conditions of one run once the agent has
#| stopped and the package's checks have run: the agent's answer to each,
#| and what the checks bound to each came to.
#|
#| A condition the package bound a check to is decided by that check,
#| whatever the agent answered: it is met only when every check on it
#| passed.  Any other is met on the agent's word, and the receipt says
#| which those are.  A check bound to no condition that did not pass
#| leaves the work not done too.  A check the package marked observe is
#| recorded and decides nothing, so it is not among the checks given here.

use Do321::Protocol;
use Do321::Run::Session::Words;
use Do321::Words;

class DoneConditions is export {
    has @.wanted;       # the package's done conditions, in the contract's own order
    has @.answers;      # the agent's answer to each, as the receipt keeps them
    has @.checks;       # what each check that decides came to

    #| Whether a check is bound to one of the conditions (they are numbered from 1).
    method !decides-a-condition(%check --> Bool) { 1 <= (%check<condition> // 0) <= @!wanted.elems }

    #| What the checks on one condition came to, leaving out any that did not run.
    method !what-its-checks-found(Int $i --> List) {
        @!checks.grep({ self!decides-a-condition($_) && .<condition> - 1 == $i })
            .map(*<result>).grep(* ne CHECK-NOT-RUN).List;
    }

    method was-checked(Int $i --> Bool) { so self!what-its-checks-found($i) }

    method is-met(Int $i --> Bool) {
        return so (@!answers[$i] // {})<met> unless self.was-checked($i);
        so self!what-its-checks-found($i).all eq CHECK-PASSED;
    }

    #| What the receipt cannot vouch for: the answers 321 did not check,
    #| and each check that was not run.
    method what-is-only-the-agents-word(--> List) {
        my @unchecked = @!wanted.keys.grep({ !self.was-checked($_) });
        my @lines;
        if @unchecked == @!wanted {
            @lines.push(phrase('session.the-conditions-answers-are-the-agents-own')) if @!wanted;
        }
        elsif @unchecked {
            my $which = @unchecked.map({ "#{$_ + 1}" }).join(', ');
            @lines.push(phrase('session.the-answers-for-these-are-the-agents-own', conditions => $which));
        }
        @lines.push(phrase('session.the-check-was-not-run', name => .<name>, why => .<reason>))
            for @!checks.grep({ .<result> eq CHECK-NOT-RUN });
        @lines.List;
    }

    #| Why the work is not done, in one line: the conditions not met, then
    #| the checks that did not pass.  '' where it is done.
    method why-the-work-is-not-done(--> Str) {
        my @unmet = @!wanted.keys.grep({ !self.is-met($_) });
        my @loose = @!checks.grep({ !self!decides-a-condition($_) && .<result> eq CHECK-FAILED | CHECK-TAMPERED });
        my @why;
        @why.push(phrase('session.done-conditions-not-met',
            unmet => +@unmet, wanted => +@!wanted, named => self!the-first-few(@unmet).join('; '))) if @unmet;
        @why.push(phrase('session.checks-did-not-pass', checks => @loose.map({ "{.<name>} {.<result>}" }).join('; ')))
            if @loose;
        @why.join('; ');
    }

    #| The first three conditions not met, each by number and its opening
    #| words, and a mark that there are more.
    method !the-first-few(@unmet --> List) {
        my sub short(Str $s) { my $l = $s.lines.head // ''; $l.chars > 80 ?? $l.substr(0, 80) ~ '…' !! $l }
        my @named = @unmet.head(3).map({
            "#{$_ + 1} {short(@!wanted[$_].Str)}"
                ~ (self.was-checked($_) ?? phrase('session.where-its-check-did-not-pass') !! '')
        });
        @named.push('…') if @unmet > 3;
        @named.List;
    }
}
