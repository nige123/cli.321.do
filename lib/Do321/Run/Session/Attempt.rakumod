# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Attempt;

#| One attempt of a run: what the harness was handed, what it answered,
#| and the boundary it ended at.  A run makes another attempt when it is
#| paused and resumed, steered, told something that came too late for
#| this one, or climbs a step of its plan; each is numbered on from the
#| last, across the run it continues.
#|
#| An attempt says of itself what the receipt, the history and whoever
#| listens are told.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Run::Cost;
use Do321::Run::Directives;

class Attempt is export {
    has Int $.n is required;
    has @.instructions;             # what it was told since the package, in order
    has Spec $.spec;                # what the harness was handed
    has Str $.started is rw = '';   # when
    has Outcome $.outcome is rw;    # what the harness answered
    has Str $.boundary is rw = '';  # where the runtime ended it, if it did: a pause, a steer
    has %.input is rw;              # the receipt's account of what 321 put before the harness

    #| The adapter itself failed, or answered nothing: the attempt failed, and says why.
    method failed-in-the-adapter(Str $why) {
        $!outcome.status = STATUS-FAILED;
        $!outcome.end-reason = 'adapter_error';
        $!outcome.errors.push($why);
    }

    #| The next attempt goes on in the session this one resumed, where the harness named no other.
    method keep-the-session-it-resumed() {
        $!outcome.session-ref = $!spec.session-ref if $!outcome.session-ref eq '' and $!spec.session-ref ne '';
    }

    #| Why it ended: the runtime ended it, its time ran out, or the harness's own reason.
    method end-reason(Cancel $clock --> Str) {
        return 'paused' if $!boundary eq BOUNDARY-PAUSE;
        return 'ended_for_instructions' if $!boundary eq BOUNDARY-STEER;
        return 'timeout' if $clock.deadline-exceeded;
        $!outcome.end-reason eq '' ?? $!outcome.status !! $!outcome.end-reason;
    }

    #| What whoever listens is told as it starts.
    method as-it-starts(Str $harness --> Hash) {
        %(
            attempt      => $!n,
            adapter      => $harness,
            instructions => @!instructions.elems,
            resumed      => $!spec.session-ref ne ''
        );
    }

    #| What whoever listens is told as it ends.
    method as-it-ends(--> Hash) {
        %(
            attempt   => $!n,
            status    => $!outcome.status,
            endReason => $!outcome.end-reason,
            boundary  => $!boundary
        );
    }

    #| Its line in the instruction history.
    method in-the-history(--> Hash) {
        doc('HistoryLine',
            kind         => 'attempt',
            attempt      => $!n,
            instructions => [ |@!instructions ],
            sessionRef   => $!outcome.session-ref,
            endReason    => $!outcome.end-reason
        );
    }

    #| Its entry on the receipt: when it ran, how it ended, what it cost and what it was given.
    method on-the-receipt(Str $harness, Str :$profile = '', Str :$ended!, Str :$end-reason! --> Hash) {
        %(
            n          => $!n,
            adapter    => $harness,
            startedAt  => $!started,
            endedAt    => $ended,
            endReason  => $end-reason,
            sessionRef => $!outcome.session-ref,
            cost       => priced($!outcome.cost),
            model      => ($!outcome.model ne '' ?? $!outcome.model !! $!spec.model),
            effort     => $!spec.effort,
            :$profile,
            input      => %!input
        );
    }
}
