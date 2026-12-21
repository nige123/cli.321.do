# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::HoldsTheWorkToItsConditions;

#| The work is done when the package's done conditions say so, not when the
#| agent does.  Once the agent has stopped and the package's checks have
#| run, a run that would end completed with a condition unmet, or a check
#| that did not pass, ends blocked instead, naming them; and the receipt
#| says which answers are the agent's own, unchecked by 321.
#|
#| A part of Session (Do321::Run): it reads the session's package and the
#| checks' results on the receipt, and writes the receipt's status,
#| blockedOn and uncertain list.

use Do321::Protocol;
use Do321::Run::Session::Words;
use Do321::Words;

#| Why the run is not done, in one line: the conditions not met, then the
#| checks that did not pass.
my sub why-it-is-not-done(Int $wanted, Int $unmet, @named, @loose --> Str) {
    my @why;
    @why.push(phrase('session.done-conditions-not-met', :$unmet, :$wanted, named => @named.join('; '))) if $unmet;
    @why.push(phrase('session.checks-did-not-pass', checks => @loose.map({ "{.<name>} {.<result>}" }).join('; ')))
        if @loose;
    @why.join('; ');
}

role HoldsTheWorkToItsConditions is export {
    #| The package's done conditions decide whether the work is done, not
    #| the agent's word that it is.  A run that would end completed or
    #| no_change with any condition unmet, or unanswered, ends blocked
    #| instead, naming them, so it can be continued to finish them.  The
    #| answers themselves are the agent's, and the receipt says which 321
    #| did not check.  A condition the package bound a check to is decided
    #| by that check, whatever the agent answered: it is met only when
    #| every check on it passed.  A check bound to no condition that did
    #| not pass blocks the run too.  The agent's answers are kept as given.
    #| A check the package marked observe is recorded and decides nothing,
    #| the condition it names included: the run ends as it would without it.
    method check-conditions() {
        my @want = @(self.wp<completion><conditions> // []);
        my %r := self.receipt;
        my @checks = @(%r<checks> // []).grep({ !.<observe> });
        return unless @want || @checks;
        my %on;     # condition index -> its checks' results
        my sub decides-a-condition(%c) { 1 <= (%c<condition> // 0) <= @want }
        for @checks -> %c { %on{%c<condition> - 1}.push(%c<result>) if decides-a-condition(%c) }
        my sub ran(Int $i) { so (%on{$i} // []).grep(* ne CHECK-NOT-RUN) }
        my sub met(Int $i) {
            return so (%r<conditions>[$i] // {})<met> unless ran($i);
            so (%on{$i}.grep(* ne CHECK-NOT-RUN).all eq CHECK-PASSED);
        }
        my @unchecked = @want.keys.grep({ !ran($_) });
        if @unchecked == @want {
            self!uncertain(phrase('session.the-conditions-answers-are-the-agents-own'))
                if @want;
        }
        elsif @unchecked {
            my $which = @unchecked.map({ "#{$_ + 1}" }).join(', ');
            self!uncertain(phrase('session.the-answers-for-these-are-the-agents-own', conditions => $which));
        }
        self!uncertain(phrase('session.the-check-was-not-run', name => .<name>, why => .<reason>))
            for @checks.grep({ .<result> eq CHECK-NOT-RUN });
        return unless is-in(%r<status>, [STATUS-COMPLETED, STATUS-NO-CHANGE]);
        my sub short(Str $s) { my $l = $s.lines.head // ''; $l.chars > 80 ?? $l.substr(0, 80) ~ '…' !! $l }
        my @unmet = @want.keys.grep({ !met($_) });
        my @loose = @checks.grep({ !decides-a-condition($_) && .<result> eq CHECK-FAILED | CHECK-TAMPERED });
        return unless @unmet || @loose;
        my @named = @unmet.head(3).map({
            "#{$_ + 1} {short(@want[$_].Str)}" ~ (ran($_) ?? phrase('session.where-its-check-did-not-pass') !! '')
        });
        @named.push('…') if @unmet > 3;
        %r<status> = STATUS-BLOCKED;
        %r<blockedOn> = why-it-is-not-done(+@want, +@unmet, @named, @loose);
        my $so-it-is-blocked = phrase('session.so-the-run-is-blocked-not-completed', why => %r<blockedOn>);
        self.emit(EVENT-PROGRESS, %( text => $so-it-is-blocked ));
    }
}
