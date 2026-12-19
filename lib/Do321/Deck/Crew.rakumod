unit module Do321::Deck::Crew;

#| A run as Mission Control holds it: its directory, the events read so
#| far and folded into a state, what the kernel last said of its host, and
#| where the person has scrolled its conversation to.  A Crew reads; the
#| only thing it writes is its own memory of what was seen and sent.

use Do321::JSON;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Harness::Names;

#| A control with no acknowledgement in this long is called unconfirmed.
constant ACK-TIMEOUT is export = 5;

#| The open control on a run, in its lifecycle words.
sub control-note($c --> Str) is export {
    for $c.sent.kv -> $id, @v {
        my ($kind, $at) = @v;
        next if $kind eq 'steer';
        my %ctl = $c.state.controls{$id} // {};
        my $st = %ctl<state> // 'requested';
        next if $st eq 'confirmed' | 'applied' | 'duplicate';
        return "$kind not delivered" if $st eq 'refused' | 'rejected';
        return "$kind unconfirmed" if $st eq 'requested' && now.Num - $at > ACK-TIMEOUT;
        return "$kind {$st eq 'acknowledged' | 'received' ?? 'acknowledged' !! $st}";
    }
    '';
}

#| Whether a run needs a person: lost, left unswept, waiting on an answer,
#| failed, or a control nobody acknowledged.
sub needs-you($c --> Bool) is export {
    so ($c.phase eq 'lost' || $c.live<unswept> || ($c.phase eq 'ended' && $c.outcome eq 'blocked' | 'failed' | 'lost')
        || control-note($c).contains('unconfirmed'));
}

class Crew is export {
    has RunDir $.rd;
    has EventTail $.tail;
    has RunState $.state = RunState.new;
    has %.run;
    has %.live is rw;
    has Num $.checked is rw = 0e0;
    has Int $.scroll-max is rw = 0;   # how far up the conversation goes, as last drawn
    has Int $.scroll is rw = 0;       # comms lines scrolled up from the bottom; 0 follows live
    has Int $.seen is rw = 0;         # comms lines when the person last looked
    has %.sent;                       # directive id -> [kind, time sent, text] for what this screen sent
    has %.status is rw;               # the host's status.json: a cache, never proof
    has Int $.procs is rw = 0;        # processes the host last noted below it
    has Int $.find-at is rw;          # a conversation line to bring into view, once
    has Int $.hit is rw;              # the found line, counted from the log's first line
    has $!asks;                       # what its receipt says a person may grant or give it, read once
    #| What the agent said it needs and a person may grant or give a run
    #| of it again: (grant => [...], skill => [...]), from its receipt.
    method asks(--> Hash) {
        return %() unless $!rd.receipt-file.e;
        $!asks //= do {
            my $r = try parse-json($!rd.receipt-file.slurp);
            my $n = $r ~~ Associative ?? (($r<evidence> // {})<needs> // {}) !! {};
            %( grant => @($n<capabilities> // []).grep({ (.<path> // '') eq 'ask' }).map(*.<name>).List,
               skill => @($n<skills> // []).grep({ (.<path> // '') eq 'ask' }).map(*.<name>).List );
        };
    }

    method id { $!rd.id }
    method short { $!rd.short }
    method name(--> Str) { (%!run<agent><displayName> // %!run<agent><name> // '?').uc.substr(0, 6) }
    method display(--> Str) { %!run<agent><displayName> // %!run<agent><name> // '?' }
    method byline(--> Str) { %!run<agent><byline> // '' }
    #| The style the agent's name wears: its own accent, as 123 shows the
    #| same agent, else the amber 123 falls back to.
    method accent(--> Str) { my $c = (%!run<agent><color> // '').Str; $c ~~ / ^ '#' <xdigit> ** 6 $ / ?? $c !! 'wait' }
    #| The harness the run is on: the one the runtime chose, else the one asked for.
    method harness(--> Str) { $!state.harness || ((%!run<harness> // {})<requested> // '') }
    #| The harness by its name, so 'Claude Code' is never read as the model.
    method tag(--> Str) { self.harness ne '' ?? harness-name(self.harness) !! '' }
    method request(--> Str) { (%!run<request> // '').subst(/\s+/, ' ', :g) }
    #| Where the work came from, when something other than this machine
    #| issued it: the issuer and the references it gave, in its own words
    #| ('api.123.do: track nige.123.do, step 200').  '' for a run started
    #| here; nothing is said that the package did not carry.
    method origin(--> Str) {
        with self.orchestration -> %o {
            return "orchestration {%o<id>.substr(*-3)}, " ~ (%o<unit> eq 'plan' ?? 'its plan' !! "unit {%o<unit>}");
        }
        my %i = %!run<issuer> ~~ Associative ?? %!run<issuer>.Hash !! {};
        return '' if (%i<kind> // 'local') eq 'local' || (%i<id> // '') eq '';
        my @refs = @(%!run<refs> // []).grep(Associative).grep({ (.<kind> // '') ne '' && (.<id> // '') ne '' })
            .map({ "{.<kind>} {.<id>}" });
        %i<id> ~ (@refs ?? ': ' ~ @refs.join(', ') !! '');
    }
    #| The orchestration this run is part of, and its part: Nil for a run
    #| started on its own.
    method orchestration {
        return Nil unless %!run<orchestration> ~~ Associative;
        return Nil if (%!run<orchestration><id> // '') eq '';
        %!run<orchestration>;
    }
    #| What it is grouped under in a list: its orchestration, or itself.
    method group(--> Str) {
        with self.orchestration { .<id> }
        else { self.id }
    }
    method phase(--> Str) { $!state.phase eq 'ended' ?? 'ended' !! %!live<phase> // $!state.phase }
    method outcome(--> Str) { $!state.outcome ne '' ?? $!state.outcome !! (%!live<outcome> // '') }
    method active(--> Bool) { so self.phase eq 'starting' | 'queued' | 'running' | 'held' | 'stopping' }
    #| Conversation lines so far, those dropped from memory included.
    method total(--> Int) { $!state.lines.elems + $!state.dropped }
    method unread(--> Int) { (self.total - $!seen) max 0 }
    #| Seconds since the host last wrote its status, or -1 when it never has.
    method heartbeat-age(--> Int) {
        my $at = %!status<heartbeatAt> // '';
        return -1 if $at eq '';
        my $t = try DateTime.new($at);
        $t.defined ?? (now - $t.Instant).Int max 0 !! -1;
    }

    #| Read what is new; check the kernel every two seconds.
    method refresh(--> Bool) {
        my @e = $!tail.poll;
        fold-event($!state, $_) for @e;
        my $changed = @e.elems > 0;
        if now.Num - $!checked > 2 || @e.first({ .<kind> eq 'receipt' | 'host_ended' }) {
            my %l = liveness($!rd);
            $changed ||= (%l<phase> // '') ne (%!live<phase> // '');
            %!live = %l;
            %!status = $!rd.status;
            $!procs = @((read-json-file($!rd.dir.add('tree.json')) // {})<processes> // []).elems;
            $!checked = now.Num;
        }
        $changed;
    }
}

#| A run's zone on its agent's trackline.  Now is everything in hand:
#| at work, held, starting, stopping, and a run that ended waiting on a
#| person, which is the person's move until it is answered.
sub track-zone($c, Bool :$answered = False --> Str) is export {
    given $c.phase {
        when 'queued' { 'next' }
        when 'starting' | 'running' | 'held' | 'stopping' { 'now' }
        when 'ended' { $c.outcome eq 'blocked' && !$answered ?? 'now' !! 'done' }
        default { 'done' }
    }
}

#| How long a run has been going, or went on for: 4:07, or 1:02:33.
sub met(Crew $c --> Str) is export {
    return '' if ($c.run<launchedAt> // '') eq '';
    my $from = try DateTime.new($c.run<launchedAt>);
    return '' without $from;
    my $to = $c.state.ended-at ne '' ?? (try DateTime.new($c.state.ended-at).Instant) // now !! now;
    my $s = ($to - $from.Instant).Int max 0;
    return sprintf('%d:%02d:%02d', $s div 3600, ($s div 60) % 60, $s % 60) if $s >= 3600;
    sprintf('%d:%02d', $s div 60, $s % 60);
}
