# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Telling;

#| The events of one run, told in order to whoever listens.  Each is
#| numbered as it is told, so a listener can see that none is missing, and
#| stamped with the attempt under way.  Events come from more than one
#| thread (the attempt, the directives, a harness's own reader), so the
#| numbering is done under a lock.
#|
#| It also keeps what 321 itself saw fail: a tool result that says it
#| failed is something seen on the run, not something the agent claimed.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Run::Options;
use Do321::Words;

class Telling is export {
    has $.sink;                         # where the events go; nowhere when the caller listens to nothing
    has &.now is required;
    has $.package-id;
    has Str $.run-id is required;
    has &.attempt is required;          # which attempt is under way, asked as each event is told
    has Lock $!lock = Lock.new;
    has Int $!told = 0;
    has @!tool-failures;                # failing tool results seen in this run's events, in words
    has Int $!tool-failures-more = 0;   # those beyond the ones kept

    method tell(Str $kind, %payload) {
        my %event = $!lock.protect({
            $!told++;
            doc('RunEvent',
                schema    => SCHEMA-RUN-EVENT,
                eventId   => new-ulid(),
                packageId => $!package-id,
                runId     => $!run-id,
                attempt   => &!attempt(),
                seq       => $!told,
                at        => &!now(),
                kind      => $kind,
                payload   => %payload
            );
        });
        ($!sink // null-sink()).emit(%event);
        self!note-a-tool-that-failed(%payload) if $kind eq EVENT-TOOL-RESULT;
    }

    #| A line of progress, for a person watching.
    method progress(Str $text) { self.tell(EVENT-PROGRESS, %( :$text )) }

    #| How many events were told, and how many the listener let go where it counts them.
    method told(--> Int) { $!lock.protect({ $!told }) }
    method coalesced(--> Int) { $!sink ~~ CoalescingSink ?? $!sink.coalesced !! Int }

    #| A tool result that says it failed.  A few are kept, in words; the
    #| rest are counted.
    method !note-a-tool-that-failed(%p) {
        return unless (%p<ok>:exists);
        return if %p<ok>;
        my sub s($v) { $v ~~ Str ?? $v !! '' }
        my $what = (s(%p<tool>), s(%p<op>)).grep(* ne '').join(' ') || phrase('runner.a-tool-that-was-not-named');
        my $why = s(%p<unavailable>) || s(%p<error>)
            || ((%p<exitCode>:exists)
                ?? phrase('runner.it-exited-with-code', code => %p<exitCode>)
                !! phrase('runner.it-failed-and-did-not-say-why'));
        $!lock.protect({
            if @!tool-failures.elems < 10 { @!tool-failures.push("$what: $why") }
            else { $!tool-failures-more++ }
        });
    }

    #| The tools 321 saw fail, each in a line, and how many more there were.
    method tool-failures(--> List) {
        $!lock.protect({
            ( |@!tool-failures,
              |($!tool-failures-more
                  ?? (phrase('runner.more-failing-tool-results', more => $!tool-failures-more),)
                  !! ()) ).List
        });
    }
}
