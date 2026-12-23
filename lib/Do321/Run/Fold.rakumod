# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Fold;

#| A run's state, folded from its events.  The same fold serves the host's
#| status file and every screen, so two readers of one log never disagree.
#| It reads what the runtime and the host recorded; it never infers more
#| than an event says: a steer is "taken" when the
#| runtime applied it, never "obeyed", and a plan bar exists only when an
#| event gives a denominator.

use Do321::Run::Dir;
use Do321::Settings;
use Do321::Run::Fold::Words;
use Do321::Words;

#| One line of a run's conversation.
class Line is export {
    has Str $.at = '';
    has Str $.who = 'note';      # you | agent | tool | note | end
    has Str $.text = '';
    has Str $.mark is rw = '';      # a short state shown at the right: "✓ taken 09:38"
    has Str $.tone is rw = '';      # ok | wait | bad | dim
    has Str $.directive = '';    # the directive id a "you" line belongs to
}

class RunState is export {
    has Str $.phase is rw = 'starting';
    has Str $.outcome is rw = '';
    has Str $.activity is rw = 'starting';
    has Str $.summary is rw = '';
    has @.why is rw;
    has Int $.tools is rw = 0;
    has Int $.attempts is rw = 0;
    has Str $.harness is rw = '';
    #| The model and effort the attempt now running was started on, as the
    #| runtime said; '' where it named none (the harness's own model).
    has Str $.model is rw = '';
    has Str $.effort is rw = '';
    has Str $.profile is rw = '';
    has Rat $.usd is rw = 0.0;
    has Bool $.cost-reported is rw = False;
    #| Tokens as the harness counted them: by kind where it said, else 'total'.
    has %.usage is rw;
    has Str $.last-at is rw = '';
    has Str $.started-at is rw = '';
    has Str $.ended-at is rw = '';
    has Int $.seq is rw = 0;
    has @.lines;
    #| Lines dropped from the front to keep memory bounded; they are still
    #| in the run's events.jsonl.
    has Int $.dropped is rw = 0;
    #| directive id -> { kind, text, state, at, reason }
    has %.controls;
    has @.swept;

    has Str $!at = '';           # when the event now being folded happened

    #| Fold one event into the state.
    method fold(%e) {
        my %p = (%e<payload> // {}).Hash;
        my $kind = %e<kind> // '';
        $!at = %e<at> // '';
        $!seq = %e<seq> if (%e<seq> // 0) > $!seq;
        $!started-at = $!at if $!started-at eq '';
        $!last-at = $!at unless $kind eq 'heartbeat';
        self!fold-by-kind($kind, %p);
        # a steer the runtime applied is taken: the agent has the words
        return unless $kind eq 'directive_delivered' | 'directive_received' | 'directive_applied' | 'directive_rejected'
            | 'directive_refused' | 'directive_duplicate' | 'progress';
        self!mark-what-you-sent;
    }

    method !fold-by-kind(Str $kind, %p) {
        given $kind {
            # --- what the host records
            when 'host_started'        { self!on-host-started(%p) }
            when 'queued'              { self!on-queued(%p) }
            when 'dequeued'            { self!on-dequeued(%p) }
            when 'directive_delivered' { self!on-directive-delivered(%p) }
            when 'directive_refused'   { self!on-directive-refused(%p) }
            when 'swept'               { self!on-swept(%p) }
            when 'log_truncated'       { self!on-log-truncated(%p) }
            when 'runtime_exited'      { self!on-runtime-exited(%p) }
            when 'receipt'             { self!on-receipt(%p) }
            # --- what the runtime records
            when 'started'             { $!activity = 'starting' }
            when 'adapter_selected'    { self!on-adapter-selected(%p) }
            when 'attempt_started'     { self!on-attempt-started(%p) }
            when 'attempt_ended'       { $!activity = 'between steps' }
            when 'tool_call'           { self!on-tool-call(%p) }
            when 'tool_result'         { self!on-tool-result(%p) }
            when 'progress'            { self!on-progress(%p) }
            when 'cost'                { self!on-cost(%p) }
            when 'directive_received'  { self!control(%p<directiveId> // '', :kind(%p<kind> // ''), :state<received>) }
            when 'directive_applied'   { self!control(%p<directiveId> // '', :state<applied>) }
            when 'directive_rejected'  { self!on-directive-rejected(%p) }
            when 'directive_duplicate' { self!control(%p<directiveId> // '', :state<duplicate>) }
            when 'paused'              { self!on-paused }
            when 'resumed'             { self!on-resumed }
            when 'stopping'            { self!on-stopping(%p) }
            # why, kept for the receipt: the verdict is said once, then why, then the fix
            when 'denied'              { @!why = (%p<details> // []).map(*.Str).List }
        }
    }

    #| Add a line to the conversation, at the moment of the event.
    method !add-line(*%line) {
        @!lines.push(Line.new(:at($!at), |%line));
        if @!lines.elems > KEEP-LINES { @!lines.shift; $!dropped++ }
    }

    #| Note what is now known of a control, by its directive id.
    method !control(Str $id, *%known) {
        return if $id eq '';
        my %c = (%!controls{$id} // { kind => %known<kind> // '', text => '', state => 'requested', at => $!at }).Hash;
        %c{.key} = .value for %known.pairs;
        %c<at> = $!at;
        %!controls{$id} = %c;
    }

    #| Every control of one kind that is not yet confirmed is, now: the run
    #| itself has shown it took effect.
    method !confirm-controls(Str $kind) {
        for %!controls.kv -> $id, %c {
            self!control($id, :state<confirmed>) if %c<kind> eq $kind and %c<state> ne 'confirmed';
        }
    }

    method !on-host-started(%p) {
        $!phase = 'running';
        $!activity = 'starting';
        if (%p<continues> // '') ne '' {
            self!add-line(:who<note>,
                :tone<dim>, :text(phrase('run.fold.a-new-run-of-the-request', earlier-run => %p<continues>)));
        }
        if (%p<follows> // '') ne '' {
            self!add-line(:who<note>,
                :tone<dim>,
                :text(phrase('run.fold.goes-on-from-its-conversation', earlier-run => %p<follows>.substr(*-3))));
        }
        self!add-line(:who<you>, :text(%p<request> // '')) if (%p<request> // '') ne '';
    }

    method !on-queued(%p) {
        $!phase = 'queued';
        my @b = @(%p<behind> // []).map({ .Str.substr(*-3) });
        $!activity = 'queued' ~ (@b ?? " behind {@b.join(', ')}" !! '');
        self!add-line(:who<note>, :text(phrase('run.fold.it-waits-its-turn', why => %p<why> // '')), :tone<dim>);
    }

    method !on-dequeued(%p) {
        $!phase = 'running';
        $!activity = 'starting';
        my $why = %p<why> // phrase('run.fold.it-starts-now.its-turn');
        self!add-line(:who<note>, :text(phrase('run.fold.it-starts-now', :$why)), :tone<dim>);
    }

    method !on-directive-delivered(%p) {
        self!control(%p<directiveId> // '', :kind(%p<kind> // ''), :text(%p<text> // ''), :state<acknowledged>);
        return unless %p<kind> eq 'steer' | 'clarify';
        self!add-line(:who<you>, :text(%p<text> // ''), :mark(phrase('run.fold.delivered-so-far')), :tone<dim>,
            :directive(%p<directiveId> // ''));
    }

    method !on-directive-refused(%p) {
        self!control(%p<directiveId> // '', :state<refused>, :reason(%p<reason> // ''));
        self!add-line(:who<note>,
            :text(phrase('run.fold.not-delivered-because', reason => %p<reason> // '')), :tone<bad>);
    }

    method !on-directive-rejected(%p) {
        self!control(%p<directiveId> // '', :state<rejected>, :reason(%p<reason> // ''));
        self!add-line(:who<note>,
            :text(phrase('run.fold.could-not-apply-because', reason => %p<reason> // '')), :tone<bad>);
    }

    method !on-swept(%p) {
        @!swept.append(@(%p<processes> // []));
        my $n = @(%p<processes> // []).elems;
        return unless $n;
        self!add-line(:who<note>, :tone<wait>,
            :text(phrase('run.fold.stopped-what-it-left-running', :$n)));
    }

    method !on-log-truncated(%p) {
        self!add-line(:who<note>, :tone<wait>,
            :text(phrase('run.fold.the-log-reached-its-limit', megabytes => (%p<bytes> // 0) div 1_048_576)));
    }

    method !on-runtime-exited(%p) {
        return if %p<receipt>;
        self!add-line(:who<note>,
            :text(phrase('run.fold.the-runtime-left-no-receipt', exit-code => %p<exitCode> // '?')), :tone<bad>);
    }

    method !on-receipt(%p) {
        $!phase = 'ended';
        $!outcome = outcome-word(%p<status> // '');
        $!summary = %p<summary> // '';
        $!ended-at = $!at;
        $!activity = $!outcome;
        my $tone = $!outcome eq 'done' | 'no_change' ?? 'ok' !! $!outcome eq 'blocked' ?? 'wait' !! 'bad';
        # a summary that begins with the outcome's own word is not said twice
        my $said = $!summary.starts-with($!outcome ~ ':') ?? $!summary.substr($!outcome.chars + 1).trim !! $!summary;
        self!add-line(:who<end>, :text("{$!outcome}: $said"), :$tone);
        # a refusal says why, a harness a line, and last the step that
        # puts it right, in the colour of a thing to do
        for @!why.grep({ !.starts-with(phrase('run.fold.to-run-it-here')) }) {
            self!add-line(:who<note>, :text($_), :tone<dim>)
        }
        for @!why.grep(*.starts-with(phrase('run.fold.to-run-it-here'))) {
            self!add-line(:who<note>, :text($_), :tone<now>)
        }
        @!why = ();
        for %!controls.kv -> $id, %c { self!control($id, :state<confirmed>) if %c<kind> eq 'stop' }
    }

    method !on-adapter-selected(%p) {
        $!harness = %p<adapter> // '';
        $!model = (%p<model> // '').Str;
        $!effort = (%p<effort> // '').Str;
        $!profile = (%p<profile> // '').Str;
        self!add-line(:who<note>, :text(it-runs-in(%p<adapter> // '?', self.ran-on)), :tone<dim>);
    }

    method !on-attempt-started(%p) {
        $!attempts = (%p<attempt> // ($!attempts + 1)).Int;
        # a later attempt may be on a larger model: the event says which
        $!model = %p<model>.Str if (%p<model> // '') ne '';
        $!effort = %p<effort>.Str if (%p<effort> // '') ne '';
        $!activity = 'thinking';
        self!add-line(:who<note>, :text(phrase('run.fold.this-is-attempt', attempt => $!attempts)), :tone<dim>)
            if $!attempts > 1;
    }

    method !on-tool-call(%p) {
        $!tools++;
        my $t = %p<target> // (%p<op> // '');
        $!activity = "running a tool · {(%p<tool> // '').lc}";
        self!add-line(:who<tool>, :text("{(%p<tool> // '?').lc}  $t".trim), :tone<dim>);
    }

    method !on-tool-result(%p) {
        return unless %p<ok>.defined;
        return if %p<ok>;
        self!add-line(:who<tool>, :text("{(%p<tool> // '?').lc} {%p<op> // ''}".trim),
            :mark(phrase('run.fold.failed-with-exit', code => %p<exitCode> // '?')), :tone<bad>);
    }

    method !on-progress(%p) {
        if (%p<text> // '') ne '' { $!activity = 'writing'; self!add-line(:who<agent>, :text(%p<text>)) }
        elsif (%p<notice> // '') ne '' { self!add-line(:who<note>, :text(%p<notice>), :tone<wait>) }
        elsif (%p<instruction> // '') ne '' { self!control(%p<directiveId> // '', :state<applied>) }
    }

    method !on-cost(%p) {
        if %p<usd>.defined { $!usd += %p<usd>.Rat; $!cost-reported = True }
        if %p<tokens> ~~ Associative {
            %!usage{.key} = (%!usage{.key} // 0) + .value.Int for %p<tokens>.pairs.grep({ .value ~~ Numeric });
        }
        elsif %p<tokens> ~~ Numeric and %p<tokens> > 0 { %!usage<total> = (%!usage<total> // 0) + %p<tokens>.Int }
    }

    method !on-paused() {
        $!phase = 'held';
        $!activity = 'held';
        self!confirm-controls('hold');
        self!add-line(:who<note>, :text(phrase('run.fold.held-until-you-resume')), :tone<wait>);
    }

    method !on-resumed() {
        $!phase = 'running';
        self!confirm-controls('resume');
        self!add-line(:who<note>, :text(phrase('run.fold.resumed-and-continuing')), :tone<dim>);
    }

    method !on-stopping(%p) {
        $!phase = 'stopping';
        $!activity = 'stopping';
        self!control(%p<directiveId> // '', :state('in progress'));
        self!add-line(:who<note>, :text(it-is-stopping(%p<reason> // '')), :tone<wait>);
    }

    #| What a person sent is marked with what became of it.
    method !mark-what-you-sent() {
        for @!lines.grep({ .who eq 'you' && .directive ne '' }) -> $l {
            my %c = %!controls{$l.directive} // next;
            given %c<state> {
                when 'applied'   { $l.mark = phrase('run.fold.it-was-taken-at', hhmm => hhmm(%c<at>)); $l.tone = 'ok' }
                when 'received'  { $l.mark = phrase('run.fold.received-so-far'); $l.tone = 'dim' }
                when 'rejected' | 'refused' { $l.mark = phrase('run.fold.it-was-not-delivered'); $l.tone = 'bad' }
                when 'duplicate' { $l.mark = phrase('run.fold.it-was-already-sent'); $l.tone = 'dim' }
            }
        }
    }

    #| The tokens in words, or '' when the harness reported none: never a zero.
    method tokens-text(--> Str) {
        return '' unless %!usage;
        my sub n(Int $v) {
            return sprintf('%.1fM', $v / 1_000_000) if $v >= 1_000_000;
            return sprintf('%.0fk', $v / 1000) if $v >= 10_000;
            $v.Str;
        }
        return phrase('run.fold.tokens-in-all', count => n(%!usage<total>)) if %!usage<total>:exists;
        my @p;
        @p.push(phrase('run.fold.tokens-sent-in', count => n(%!usage<input>))) if %!usage<input>:exists;
        @p.push(phrase('run.fold.tokens-written-out', count => n(%!usage<output>))) if %!usage<output>:exists;
        @p.push(phrase('run.fold.tokens-read-from-cache', count => n(%!usage<cacheRead>)))
            if (%!usage<cacheRead> // 0) > 0;
        @p.push(phrase('run.fold.tokens-written-to-cache', count => n(%!usage<cacheWrite>)))
            if (%!usage<cacheWrite> // 0) > 0;
        @p.join(', ');
    }

    #| What it is running on, in words; '' when the runtime named no model.
    method ran-on(--> Str) {
        return '' if $!model eq '' and $!effort eq '';
        what-it-runs-on($!model, $!effort);
    }

    method cost-text(--> Str) {
        return phrase('run.fold.no-cost-yet') unless $!cost-reported;
        sprintf('$%.2f', $!usd);
    }

    #| A control's lifecycle in words for the deck: the newest one that is
    #| not settled, else ''.
    method open-control(--> Str) {
        for %!controls.values.sort({ $^b<at> cmp $^a<at> }) -> %c {
            next if %c<state> eq 'applied' | 'refused' | 'rejected' | 'duplicate' | 'confirmed';
            next if %c<kind> eq 'steer' | 'clarify';
            return "{%c<kind>} {%c<state>}";
        }
        '';
    }
}

sub hhmm(Str $iso --> Str) is export {
    return '' if $iso.chars < 16;
    my $t = try DateTime.new($iso).local;
    return $iso.substr(11, 5) without $t;
    sprintf('%02d:%02d', $t.hour, $t.minute);
}

#| Fold one event into the state.
sub fold-event(RunState $s, %e) is export { $s.fold(%e) }

#| The whole fold of a list of events.
sub fold(@events, RunState $s = RunState.new --> RunState) is export {
    fold-event($s, $_) for @events;
    $s;
}

#| What a status file says: the fold, small, for readers that want the
#| state without the log.  A cache: the log and the kernel win.
sub status-doc(RunState $s, Str $run-id --> Hash) is export {
    %( schema => SCHEMA-STATUS, runId => $run-id, seq => $s.seq, phase => $s.phase, outcome => $s.outcome,
       activity => $s.activity, tools => $s.tools, attempts => $s.attempts,
       cost => ($s.cost-reported ?? { usd => $s.usd, basis => 'harness' } !! { basis => 'unreported so far' }),
       lastEventAt => $s.last-at, heartbeatAt => now-iso(),
       controls => %( $s.controls.map({ .key => .value<state> }) ) );
}

sub now-iso(--> Str) is export { DateTime.now.utc.Str.subst(/\.\d+/, '') }
