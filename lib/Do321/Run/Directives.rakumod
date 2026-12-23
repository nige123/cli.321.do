# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Directives;

#| What a run is told while it is under way: steers, pauses, stops and
#| work directives, taken in order, each applied once, at a boundary
#| between attempts or inside one.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Run::Tool;
use Do321::Words;

constant BOUNDARY-NONE  = '';

constant BOUNDARY-STEER is export = 'steer';

constant BOUNDARY-PAUSE is export = 'pause';

#| The ordered intake of directives for one run.
#|
#| Ordinary directives are applied strictly in sequence: a directive whose
#| predecessor has not arrived waits, and is rejected at the end of the
#| run if the gap never fills.  Stop bypasses the order: it is applied as
#| soon as it is authenticated, the gap is recorded, and nothing that is
#| waiting on stdout, a full buffer or a slow adapter can hold it up,
#| because stopping is a cancellation and not an event.
class DirectiveState is export {
    has @.boxes;                 # the boxes its directives and signals arrive in
    has $.package-id;            # the package they must be for
    has Str $.run-id = '';       # the run they may name
    has $.telling;               # where each directive is told as it is received, applied or rejected
    has $.history;               # the instruction history an applied directive joins
    has &.now is required;
    has Lock $!mu = Lock.new;
    has %!seen-id;
    has %!seen-seq;
    has %!all;
    has Int $!next-seq = 1;
    has %!waiting;
    has @!instr-queue;           # received, not yet applied (runner-level)
    has %!applied-set;
    has @!received;
    has @!applied-list;
    has @!rejected-list;
    has @!duplicates;
    has @!gaps;
    has $!stop;
    has Str $!stop-at = '';
    has Cancel $!cancel-run;
    has Bool $!run-done = False;
    # attempt-scoped
    has Cancel $!attempt-cancel;
    has %!live;
    has Mailbox $!live-ch;
    has Str $!boundary = '';
    has $!pause-pending;
    has Bool $!paused = False;
    has Promise $!resume-p;
    has Str $!resume-id = '';

    #| Begin reading the caller's directive mailbox for the life of the
    #| run.  The reader never blocks on the adapter: it records, orders
    #| and either cancels, queues or forwards.
    method start(Cancel $ctx, Cancel $cancel-run) {
        $!cancel-run = $cancel-run;
        for @!boxes -> $box {
            self!keep-reading($box, $ctx);
        }
    }

    #| Read one box on a thread of its own, until the box closes or the
    #| run's context ends.
    method !keep-reading($box, Cancel $ctx) {
        my $self = self;
        start {
            loop {
                my $d = $box.receive(:cancel($ctx));
                last without $d;
                $self.receive($d);
            }
        }
    }

    #| Take every directive the caller has already delivered, so
    #| instructions handed over with the package apply at the first
    #| attempt rather than interrupting it a moment later.
    method drain-now() {
        for @!boxes -> $box {
            self!take-what-waits-in($box);
        }
    }

    #| Take in every directive already waiting in one box, without waiting for more.
    method !take-what-waits-in($box) {
        loop {
            my $d = $box.poll;
            last without $d;
            self.receive($d);
        }
    }

    method receive(%dir) {
        $!mu.protect({
            return if $!run-done;
            with self!what-is-wrong-with-it(%dir) { self!reject-locked(%dir<directiveId>, $_); return }
            return if self!heard-already(%dir);
            self!take-it-in(%dir);
            if %dir<kind> eq DIRECTIVE-STOP { self!stop-on(%dir); return }
            self!dispatch-what-is-in-order(%dir);
        });
    }

    #| Why a directive is not for this run, or is no directive at all; nothing where it is good.
    method !what-is-wrong-with-it(%dir --> Str) {
        my $ps = validate-work-directive(%dir);
        return phrase('run.directives.it-is-no-directive', problems => $ps.Str) if $ps;
        if %dir<packageId> ne $!package-id {
            return phrase('run.directives.it-names-another-package',
                named => %dir<packageId>, this-package => $!package-id);
        }
        if %dir<runRef> ne '' and %dir<runRef> ne $!run-id {
            return phrase('run.directives.it-names-another-run',
                named => %dir<runRef>, this-run => $!run-id);
        }
        Str;
    }

    #| A directive heard already, by its id or by its place in the order: noted as a duplicate, and not acted on.
    method !heard-already(%dir --> Bool) {
        if %!seen-id{%dir<directiveId>} {
            @!duplicates.push(%dir<directiveId>);
            $!telling.tell(EVENT-DIRECTIVE-DUPLICATE, %( directiveId => %dir<directiveId>, seq => %dir<seq> ));
            return True;
        }
        if %!seen-seq{%dir<seq>}:exists {
            @!duplicates.push(%dir<directiveId>);
            $!telling.tell(EVENT-DIRECTIVE-DUPLICATE, %(
                directiveId => %dir<directiveId>,
                seq         => %dir<seq>,
                sameSeqAs   => %!seen-seq{%dir<seq>}
            ));
            return True;
        }
        False;
    }

    method !take-it-in(%dir) {
        %!seen-id{%dir<directiveId>} = True;
        %!seen-seq{%dir<seq>} = %dir<directiveId>;
        %!all{%dir<directiveId>} = %dir;
        @!received.push(%dir<directiveId>);
        $!telling.tell(EVENT-DIRECTIVE-RECEIVED, %(
            directiveId => %dir<directiveId>,
            seq         => %dir<seq>,
            kind        => %dir<kind>
        ));
    }

    #| A stop is acted on the moment it is heard, whatever its place in the order: the run is cancelled first.
    method !stop-on(%dir) {
        if %dir<seq> != $!next-seq {
            @!gaps.push(doc('SequenceGap',
                directiveId => %dir<directiveId>,
                expectedSeq => $!next-seq,
                receivedSeq => %dir<seq>
            ));
        }
        # with/else, not without/else: Raku++ 5.1 refuses an else on without.
        with $!stop {
            self!reject-locked(%dir<directiveId>,
                phrase('run.directives.already-stopping-on', directive-id => $!stop<directiveId>))
        }
        else {
            $!stop = %dir;
            $!stop-at = &!now();
            # Cancel first, then tell anyone listening: a full event
            # buffer must never delay the stop itself.
            $!cancel-run.cancel;
            if $!paused and $!resume-p.defined { $!resume-p.keep(True); $!resume-p = Promise }
            $!telling.tell(EVENT-STOPPING, %( directiveId => %dir<directiveId>, reason => %dir<payload><reason> ));
        }
    }

    #| Every other directive waits for the ones before it, and those in order are dispatched.
    method !dispatch-what-is-in-order(%dir) {
        %!waiting{%dir<seq>} = %dir;
        loop {
            last unless %!waiting{$!next-seq}:exists;
            my %next = %!waiting{$!next-seq};
            %!waiting{$!next-seq}:delete;
            $!next-seq++;
            self!dispatch-locked(%next);
        }
    }

    #| Route one in-order directive: live to the adapter when it can act
    #| on it, otherwise to the runner's own boundary handling.
    method !dispatch-locked(%dir) {
        given %dir<kind> {
            when DIRECTIVE-CLARIFY | DIRECTIVE-STEER { self!dispatch-an-instruction-locked(%dir) }
            when DIRECTIVE-PAUSE                     { self!dispatch-a-pause-locked(%dir) }
            when DIRECTIVE-RESUME                    { self!dispatch-a-resume-locked(%dir) }
        }
    }

    #| Does the adapter take an instruction while it works, on a run
    #| that is not paused?
    method !hears-an-instruction-live {
        return False if $!paused;
        return False unless $!live-ch.defined;
        enforces(%!live, FEAT-LIVE-STEER);
    }

    #| A clarify or a steer: live to an adapter that takes it while it
    #| works, otherwise queued, and an attempt that can end and be
    #| continued is ended now so the next one hears it.
    method !dispatch-an-instruction-locked(%dir) {
        if self!hears-an-instruction-live { self!forward-locked(%dir); return }
        @!instr-queue.push(%dir);
        return unless $!attempt-cancel.defined;
        return unless $!boundary eq BOUNDARY-NONE;
        return if $!paused;
        return unless enforces(%!live, FEAT-SESSION-CONTINUE);
        return unless enforces(%!live, FEAT-GRACEFUL-STOP);
        $!boundary = BOUNDARY-STEER;
        $!attempt-cancel.cancel;
    }

    #| A pause: live to an adapter that can pause, otherwise it ends the
    #| attempt and takes effect at the boundary.
    method !dispatch-a-pause-locked(%dir) {
        if enforces(%!live, FEAT-PAUSE) and $!live-ch.defined { self!forward-locked(%dir); return }
        if $!paused or $!pause-pending.defined {
            self!reject-locked(%dir<directiveId>, phrase('run.directives.it-is-already-paused')); return
        }
        $!pause-pending = %dir;
        if $!attempt-cancel.defined { $!boundary = BOUNDARY-PAUSE; $!attempt-cancel.cancel }
    }

    #| A resume: live to an adapter that can pause, otherwise it lets a
    #| paused run go on.
    method !dispatch-a-resume-locked(%dir) {
        if enforces(%!live, FEAT-PAUSE) and $!live-ch.defined { self!forward-locked(%dir); return }
        unless $!paused { self!reject-locked(%dir<directiveId>, phrase('run.directives.it-is-not-paused')); return }
        $!resume-id = %dir<directiveId>;
        $!paused = False;
        if $!resume-p.defined { $!resume-p.keep(True); $!resume-p = Promise }
    }

    method !forward-locked(%dir) {
        # The adapter is not draining: a directive is never dropped; it is
        # queued for the runner instead, which applies it at the next boundary.
        @!instr-queue.push(%dir) unless $!live-ch.try-send(%dir);
    }

    method !reject-locked(Str $id, Str $reason) {
        @!rejected-list.push(doc('RejectedDirective', directiveId => $id, reason => $reason));
        $!telling.tell(EVENT-DIRECTIVE-REJECTED, %( directiveId => $id, reason => $reason ));
    }

    #| Acknowledge a directive as actually in effect.
    method applied(Str $id) {
        $!mu.protect({
            return if %!applied-set{$id};
            %!applied-set{$id} = True;
            @!applied-list.push($id);
            $!telling.tell(EVENT-DIRECTIVE-APPLIED, %( directiveId => $id ));
            if %!all{$id}:exists {
                $!history.add(doc('HistoryLine',
                    kind        => 'directive',
                    directive   => %!all{$id},
                    disposition => 'applied'
                ));
            }
        });
    }

    #| Acknowledge a directive the adapter could not apply.
    method rejected(Str $id, Str $reason) { $!mu.protect({ self!reject-locked($id, $reason) }) }

    method stop-requested(--> Bool) { $!mu.protect({ $!stop.defined }) }

    #| The queued instructions for the next attempt and the ids to
    #| acknowledge once that attempt has started.
    method take-instructions(--> List) {
        $!mu.protect({
            my @texts = @!instr-queue.map({ $_<payload><text> });
            my @ids = @!instr-queue.map({ $_<directiveId> });
            @!instr-queue = ();
            ([ |@texts ], [ |@ids ]);
        });
    }

    method has-instructions(--> Bool) { $!mu.protect({ so @!instr-queue }) }

    method attempt-started(Cancel $cancel, %live) {
        $!mu.protect({
            $!attempt-cancel = $cancel;
            %!live = %live;
            $!boundary = BOUNDARY-NONE;
            if enforces(%live, FEAT-LIVE-STEER) or enforces(%live, FEAT-PAUSE) {
                self!open-the-live-channel-locked(%live);
                return;
            }
            $!live-ch = Mailbox;
            # A pause that arrived between attempts takes effect before work
            # resumes: end this attempt at once.
            if $!pause-pending.defined and not $!paused { $!boundary = BOUNDARY-PAUSE; $cancel.cancel }
        });
    }

    #| An attempt that hears directives while it works gets a channel of
    #| its own.  Directives that arrived before this attempt was listening
    #| are replayed to it in order, so nothing is lost between attempts.
    method !open-the-live-channel-locked(%live) {
        $!live-ch = Mailbox.new(:capacity(64));
        my @queued = @!instr-queue;
        @!instr-queue = ();
        self!forward-locked($_) for @queued;
        return unless $!pause-pending.defined;
        return if $!paused;
        return unless enforces(%live, FEAT-PAUSE);
        my %p = $!pause-pending;
        $!pause-pending = Any;
        self!forward-locked(%p);
    }

    method live-channel() { $!mu.protect({ $!live-ch }) }

    #| The boundary that ended the attempt, if the runner forced one;
    #| clears attempt state.
    method attempt-ended(--> Str) {
        $!mu.protect({
            my $b = $!boundary;
            $!boundary = BOUNDARY-NONE;
            $!attempt-cancel = Cancel;
            self!keep-what-the-adapter-did-not-drain-locked with $!live-ch;
            $b;
        });
    }

    #| Anything the adapter did not drain is not lost: an instruction
    #| waits for the next attempt, and anything else is rejected.
    method !keep-what-the-adapter-did-not-drain-locked() {
        loop {
            my $d = $!live-ch.poll;
            last without $d;
            next if %!applied-set{$d<directiveId>};
            if $d<kind> eq DIRECTIVE-CLARIFY or $d<kind> eq DIRECTIVE-STEER { @!instr-queue.push($d) }
            else { self!reject-locked($d<directiveId>, phrase('run.directives.the-attempt-ended-first')) }
        }
        $!live-ch = Mailbox;
    }

    #| Mark the pending pause as in effect: the attempt has ended.
    method pause-applied() {
        my $p = $!mu.protect({
            my $p = $!pause-pending;
            $!pause-pending = Any;
            $!paused = True;
            $!resume-p = Promise.new;
            $p;
        });
        self.applied($p<directiveId>) with $p;
    }

    #| Block while paused.  False when the run was stopped instead of
    #| resumed.
    method wait-resumed(Cancel $ctx --> Bool) {
        my $p = $!mu.protect({ $!resume-p });
        with $p { await Promise.anyof($p, $ctx.promise); return False if $ctx.done && !($p.status ~~ Kept) }
        my ($id, $stopped) = $!mu.protect({ my $i = $!resume-id; $!resume-id = ''; ($i, $!stop.defined) });
        return False if $stopped;
        self.applied($id) if $id ne '';
        True;
    }

    #| Settle everything still outstanding: waiting gaps, queued
    #| instructions, a pause that never took effect, directives already
    #| delivered but too late to act on, and the stop itself.
    method finish-run() {
        # Anything the caller has already handed over but the reader has not
        # yet taken is late: acknowledged as rejected rather than lost.
        for @!boxes -> $box {
            self!reject-what-came-too-late-in($box);
        }
        my $stop = $!mu.protect({
            $!run-done = True;
            my @leftovers = @!instr-queue;
            @!instr-queue = ();
            if $!pause-pending.defined { @leftovers.push($!pause-pending); $!pause-pending = Any }
            for %!waiting.keys.map(*.Int).sort -> $seq {
                self!reject-locked(%!waiting{$seq}<directiveId>,
                    phrase('run.directives.the-one-before-never-arrived', missing => $!next-seq, :$seq));
            }
            %!waiting = ();
            for @leftovers -> $l {
                next if %!applied-set{$l<directiveId>};
                self!reject-locked($l<directiveId>, phrase('run.directives.the-run-ended-first'));
            }
            $!stop;
        });
        self.applied($stop<directiveId>) with $stop;
    }

    #| Every directive still waiting in one box as the run ends, rejected
    #| as late, once.
    method !reject-what-came-too-late-in($box) {
        loop {
            my $d = $box.poll;
            last without $d;
            $!mu.protect({ self!reject-as-late-locked($d) });
        }
    }

    method !reject-as-late-locked($d) {
        return if $!run-done or %!seen-id{$d<directiveId>};
        %!seen-id{$d<directiveId>} = True;
        self!reject-locked($d<directiveId>, phrase('run.directives.it-arrived-after-the-run-ended'));
    }

    method stop-info(Str $now --> Hash) {
        $!mu.protect({
            without $!stop {
                return doc('StopInfo',
                    issuer => { kind => 'runtime', id => 'context' },
                    at     => $now,
                    reason => 'cancelled'
                );
            }
            my $reason = $!stop<payload><reason>;
            $reason = phrase('run.directives.a-stop-that-gave-no-reason') if $reason eq '';
            doc('StopInfo',
                issuer      => $!stop<issuer>,
                at          => $!stop-at,
                reason      => $reason,
                directiveId => $!stop<directiveId>
            );
        });
    }

    #| What the receipt says of the directives: each received, applied,
    #| rejected or sent twice, and each gap in their order.
    method summary(--> Hash) {
        $!mu.protect({
            doc('DirectiveSummary',
                received   => [ |@!received ],
                applied    => [ |@!applied-list ],
                rejected   => [ |@!rejected-list ],
                duplicates => [ |@!duplicates ],
                gaps       => [ |@!gaps ]
            );
        });
    }
}
