unit module Do321::Deck;

#| Mission Control's screen.  The crew's deck over the selected run's
#| conversation, an input line, and one footer that teaches the keys.
#| Below 80 columns or 22 rows the deck folds into a one-line strip.
#|
#| The screen is a reader of run directories and a writer of inbox files,
#| nothing else: closing it, or its crashing, stops no run.  Every word
#| on it comes from a run's events, its receipt or the kernel.  A run is
#| "running" only while its host is that very process; a control is
#| "confirmed" only on the run's own evidence; "quiet for 6m" is said,
#| never "stuck".
#|
#| model -> render(model, rows, cols) -> Canvas is pure, so the screens
#| are tested at every size without a terminal.

use Do321::JSON;
use Do321::Look;
use Do321::Sys;
use Do321::RunDir;
use Do321::Fold;
use Do321::Host;
use Do321::Term;
use Do321::Harnesses;
use Do321::RunWords;
use Do321::TuiLog;
use Do321::Controller;
use Do321::Learn;
use Do321::Evidence;
use Do321::Welcome;
use Do321::Palette;
use Do321::Slash;
use Do321::Terrain;

#| A control with no acknowledgement in this long is called unconfirmed.
constant ACK-TIMEOUT = 5;
#| An activity beat stops this long after the last event.
constant BEAT-QUIET = 20;
#| A living run with no event for this long is called quiet.
constant QUIET-WARN = 300;

#| The open control on a run, in its lifecycle words.
sub control-note($c --> Str) {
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

sub filter-word(Str $f --> Str) {
    given $f { when 'active' { 'active runs' }; when 'needs' { 'runs that need you' }; default { 'every run' } }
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
    method orchestration { %!run<orchestration> ~~ Associative && (%!run<orchestration><id> // '') ne '' ?? %!run<orchestration> !! Nil }
    #| What it is grouped under in a list: its orchestration, or itself.
    method group(--> Str) { with self.orchestration { .<id> } else { self.id } }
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

class Model is export {
    has IO::Path $.home = home-dir();
    has @.crew;
    has Int $.sel is rw = 0;
    has Str $.mode is rw = 'input';      # input | nav | choice | confirm | find
    has Int $.lit is rw = 0;              # in choice mode: which of the 3 2 1 the arrows are on
    has Str $.input is rw = '';
    has Int $.cursor is rw = 0;
    has Str $.flash is rw = '';
    has Num $.flash-at is rw = 0e0;
    has Int $.tick is rw = 0;
    #| The moment the screen is drawn for, in seconds; 0 means now.  The
    #| lens's light is read from it, so a test asks for any moment.
    has Num $.now is rw = 0e0;
    method clock(--> Num) { $!now || now.Num }
    has $.confirm is rw;                  # [question, action]
    has Str $.pick-harness is rw = '';
    has %.pick-more is rw;                # a restart's added grants and skills, while it is asked about
    has $.log is rw;                      # a TuiLog, when there is a terminal
    has Bool $.quit is rw = False;
    has Num $.scanned is rw = 0e0;
    has Str $.filter is rw = 'all';       # all | active | needs
    has Str $.draft is rw = '';           # the input line, kept while finding
    has Bool $.want-editor is rw = False; # Ctrl-G asked for the draft in $EDITOR
    has Bool $.evidence is rw = False;    # on tracklines: the run's evidence beside its conversation, when asked for
    has Bool $.help is rw = False;        # the words and keys of this screen, over the work, until a key is pressed
    has Bool $.zoom is rw = False;        # on tracklines: the cursor's job alone, its conversation the rest
    has Str $.layout is rw = 'table';     # table | lines | flow | mind: a row a run, a trackline an agent, the flow, or the operations and their dossiers
    has $.terrain is rw;                     # the operations view, when it has been opened (Do321::Terrain)
    has Str $.on-agent is rw = '';        # in the flow: the lens on an agent, not a run
    has Str $.on-harness is rw = '';      # in the flow: the lens on a harness
    has @.commands is rw;                 # the slash commands, read again each time '/' begins a line
    has Int $.pick is rw = 0;             # in the palette: the command the lens is on, 0 nearest the prompt
    has $.sheet is rw;                    # a native command's answer, over the work until a key is pressed
    has $.sheet-job is rw;                # [title, Promise] while it is read
    has @.harnesses is rw;                # the harnesses here: %( adapter, display, version, available ), found once, off the screen's thread
    has @!work;                           # the runs of the last 30 days, as their receipts say
    has Num $!work-at = 0e0;
    #| The record of the last 30 days, read again at most every half
    #| minute; :before the 30 days ahead of those, to compare against.
    method work(Bool :$before = False --> List) {
        if now.Num - $!work-at > 30 { @!work = read-work($!home, :days(60)); $!work-at = now.Num }
        my $split = DateTime.now.earlier(:days(30));
        $before ?? @!work.grep({ .started < $split }).List !! @!work.grep({ .started >= $split }).List;
    }
    has Str $.only is rw = '';            # in the flow: one agent's runs alone
    has Int $.board-w is rw = 70;         # how wide the flow was last drawn, for the arrows
    has %.was;                            # how each run stood at the last look, for notice
    has @.pft;                            # please-fix-this notes said and not yet written down

    #| Where a draft waits while an editor has it: the person's alone.
    method draft-file(--> IO::Path) { private-dir($!home.add('tmp')).add("draft-{$*PID}.md") }

    #| The runs the deck shows, under the filter.
    method visible(--> List) {
        my @crew = $!only ne '' && $!layout eq 'flow' ?? @!crew.grep({ .name eq $!only }) !! @!crew;
        given $!filter {
            when 'active' { self.ordered(@crew.grep(*.active)) }
            when 'needs'  { self.ordered(@crew.grep({ needs-you($_) })) }
            default       { self.ordered(@crew) }
        }
    }
    #| The runs in the order the screen walks them: as the table lists
    #| them, or, on tracklines, agent by agent and oldest first along
    #| each line, so the arrows move through time and the lines hold still.
    method ordered(@runs --> List) {
        if $!layout eq 'flow' {
            # the flow is walked as it reads: top to bottom, left to right
            my %at = flow-layout(self, @runs, $!board-w)<at>;
            return @runs.sort({ (%at{$^a.id} // (9999, 0))[0] <=> (%at{$^b.id} // (9999, 0))[0] || (%at{$^a.id} // (0, 0))[1] <=> (%at{$^b.id} // (0, 0))[1] }).List;
        }
        # the runs of one orchestration together, its plan first, so they
        # read as a tree; everything else as it came
        unless $!layout eq 'lines' {
            my (@order, %in);
            for @runs { my $g = .group; @order.push($g) unless %in{$g}:exists; %in{$g}.push($_) }
            return @order.map({ |%in{$_}.sort(*.id) }).List;
        }
        my %z = self.zones;
        my %rank = done => 0, now => 1, next => 2;
        @runs.sort({ $^a.name cmp $^b.name || %rank{%z{$^a.id}} <=> %rank{%z{$^b.id}} || $^a.id cmp $^b.id }).List;
    }
    #| Where each run sits on its agent's trackline: done, now or next.  A
    #| run that waits on a person is still now, until another run goes on
    #| from it: then it has been answered, and is done.
    method zones(--> Hash) {
        my %answered = @!crew.map({ |(((.run<continues> // {})<runId> // '') => True, ((.run<follows> // {})<runId> // '') => True) });
        %( @!crew.map({ .id => track-zone($_, :answered(%answered{.id}.so)) }) );
    }
    method selected(--> Crew) { self.visible[$!sel] // Crew }

    #| Find runs: every hosted run that is active, or ended in the last day.
    method scan() {
        my $keep = self.selected;
        my %have = @!crew.map({ .id => True });
        for all-runs($!home) -> $rd {
            next if %have{$rd.id} || !$rd.hosted;
            my $c = Crew.new(:$rd, :tail(EventTail.new(:path($rd.events-file))), :run($rd.run));
            $c.refresh;
            $c.seen = $c.total;      # what was said before this screen opened is not news
            next if !$c.active && run-older-than($c.run<launchedAt> // '', 86400);
            @!crew.push($c);
        }
        @!crew = @!crew.sort({ ($^a.active ?? 0 !! 1) <=> ($^b.active ?? 0 !! 1) || $^b.id cmp $^a.id });
        $!sel = (self.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0);
        $!scanned = now.Num;
    }

    #| Say once what has just changed for a person: a run that finished,
    #| one that now waits on them, one that did not finish.  The first
    #| look only remembers how things stand: what ended before the screen
    #| opened is not news.  Returns whether anything was said.
    method notice(--> Bool) {
        my $said = False;
        for @!crew -> $c {
            my $now = $c.phase eq 'ended' ?? "ended {$c.outcome}" !! $c.phase;
            my $was = %!was{$c.id};
            %!was{$c.id} = $now;
            next if !$was.defined || $was eq $now || !$now.starts-with('ended') && $now ne 'lost';
            my $who = "{$c.display} {$c.short}";
            self.tell(do given $c.outcome {
                when $c.phase eq 'lost'   { "✗ $who was lost   [tab] goes to it" }
                when 'done' | 'no_change' { "✓ $who is done: {$c.request}" }
                when 'blocked'            { "? $who waits on you   [tab] goes to it" }
                when 'stopped'            { "· $who stopped, as asked" }
                default                   { "✗ $who did not finish   [tab] goes to it" }
            });
            $said = True;
        }
        $said;
    }

    method tell(Str $s) {
        # the home directory is said the short way, so the advice fits the line
        my $home = $*HOME.Str;
        $!flash = $home.chars > 1 ?? $s.subst($home, '~', :g) !! $s;
        $!flash-at = now.Num;
        .note("said: $s") with $!log;
    }
}

sub run-older-than(Str $iso, Int $secs --> Bool) {
    return False if $iso eq '';
    my $t = try DateTime.new($iso);
    return False without $t;
    now - $t.Instant > $secs;
}

sub ago(Str $iso --> Str) is export {
    return '' if $iso eq '';
    my $t = try DateTime.new($iso);
    return '' without $t;
    my $s = (now - $t.Instant).Int max 0;
    $s < 60 ?? "{$s}s" !! $s < 3600 ?? "{$s div 60}m" !! $s < 86400 ?? "{$s div 3600}h" !! "{$s div 86400}d";
}

sub met(Crew $c --> Str) {
    return '' if ($c.run<launchedAt> // '') eq '';
    my $from = try DateTime.new($c.run<launchedAt>);
    return '' without $from;
    my $to = $c.state.ended-at ne '' ?? (try DateTime.new($c.state.ended-at).Instant) // now !! now;
    my $s = ($to - $from.Instant).Int max 0;
    $s >= 3600 ?? sprintf('%d:%02d:%02d', $s div 3600, ($s div 60) % 60, $s % 60) !! sprintf('%d:%02d', $s div 60, $s % 60);
}

#| Whether marks may move.  DO_321_MOTION=0 keeps every mark still: the
#| words carry the state alone, as they must for a reader who cannot or
#| would rather not follow a blink.
sub motion(--> Bool) is export { (%*ENV<DO_321_MOTION> // '1') ne '0' }

#| A run's state as a mark, a word and a tone: the deck's STATE column.
#| The marks are the family's: ◉ is a run at work, as 123 marks what is
#| being done now.  A tick is done, a question waits on a person, a cross
#| did not happen.  The marks hold still: only the one the lens is on
#| moves, and only in its light (lens-light).
sub crew-line(Crew $c, Int $tick, Bool :$narrow = False --> List) is export {
    my $s = $c.state;
    my $quiet = $s.last-at ne '' ?? (now - ((try DateTime.new($s.last-at).Instant) // now)) !! 0;
    my $ctl = control-note($c);
    given $c.phase {
        when 'starting' { return ('·', 'starting', 'dim') }
        # waiting its turn: nothing has run, and the word says behind whom
        when 'queued'   { return ('▫', ($s.activity.starts-with('queued') ?? $s.activity !! 'queued') ~ ($ctl ne '' ?? " · $ctl" !! ''), 'dim') }
        when 'running' {
            # a host whose heartbeat stopped is said so; liveness still decides lost
            my $hb = $c.heartbeat-age;
            return ('◌', "no heartbeat for {$hb}s", 'wait') if $hb > HEARTBEAT-STALE && ($c.live<phase> // '') eq 'running';
            my $word = $quiet > QUIET-WARN ?? "quiet for {ago($s.last-at)}" !! $s.activity;
            $word ~= " · $ctl" if $ctl ne '';
            return ('◉', $word, $ctl.contains('unconfirmed') || $quiet > QUIET-WARN ?? 'wait' !! 'now');
        }
        when 'held'     { return ('‖', 'held' ~ ($ctl ne '' ?? " · $ctl" !! ''), 'wait') }
        when 'stopping' { return ('◉', 'stopping' ~ (motion() ?? '·' x (1 + $tick % 3) !! ''), 'wait') }
        when 'lost'     { return ('✗', 'lost: ' ~ ($c.live<why> // 'host gone'), 'bad') }
        when 'ended' {
            my $o = $c.outcome;
            my $when = $s.ended-at ne '' ?? " {ago($s.ended-at)} ago" !! '';
            given $o {
                when 'done'      { return ('✓', "done$when", 'ok') }
                when 'no_change' { return ('✓', "no change$when", 'ok') }
                when 'blocked'   { return ('?', 'waits on you' ~ ($narrow ?? '' !! ": {$s.summary}"), 'wait') }
                when 'stopped'   { return ('■', "stopped$when", 'dim') }
                when 'lost'      { return ('✗', 'lost: ' ~ ($c.live<why> // ''), 'bad') }
                default          { return ('✗', "$o$when", 'bad') }
            }
        }
    }
    ('?', $c.phase, 'dim');
}

# ------------------------------------------------------------ the lens's light

#| The light of the mark the lens is on, read from the run's own state
#| and nothing else: a slow blue heartbeat while it is worked on, as its
#| host's heartbeat and its events say it is (never on a guess); a
#| gentle amber one while it waits on a person; one green pulse as it
#| finishes, then steady.  '' when the mark is to be drawn steady in its
#| tone: for any other state, with motion turned down, or where the
#| terminal has not the colours to change its light smoothly.  Only the
#| run the lens is on is lit, so one thing moves on the screen at most.
my constant BLUE-HEX  = (0x5a, 0xb8, 0xff);
my constant AMBER-HEX = (0xe0, 0xa0, 0x40);
my constant GREEN-HEX = (0x5a, 0xa8, 0x78);
my sub shade(@rgb, Num $gain, Num $white = 0e0 --> Str) {
    '#' ~ @rgb.map({ ((($_ + (255 - $_) * $white) * $gain) min 255).round.Int.fmt('%02x') }).join;
}
sub lens-light(Crew $c, Num $now --> Str) is export {
    return '' unless motion() && colour-depth() >= 8;
    my $s = $c.state;
    my $beat = heartbeat((($now * 1000).Int) % BEAT);
    if $c.phase eq 'running' {
        # instants, read as instants: now is not counted as posix time is
        my $quiet = $s.last-at ne '' ?? ($now - ((try DateTime.new($s.last-at).Instant.Num) // $now)) !! BEAT-QUIET;
        return '' if $c.heartbeat-age > HEARTBEAT-STALE || $quiet >= BEAT-QUIET;
        return shade(BLUE-HEX, 0.62e0 + 0.38e0 * $beat);
    }
    return '' unless $c.phase eq 'ended';
    return shade(AMBER-HEX, 0.72e0 + 0.28e0 * $beat) if $c.outcome eq 'blocked';
    if $c.outcome eq 'done' | 'no_change' && $s.ended-at ne '' {
        my $ended = (try DateTime.new($s.ended-at).Instant.Num) // 0e0;
        my $p = ($now - $ended) * 1000 / BEAT;
        return shade(GREEN-HEX, 1e0, 0.45e0 * sin(pi * $p)) if 0 <= $p < 1;
    }
    '';
}

# ------------------------------------------------------------ render

#| Draw the whole screen into a canvas.  Pure but for a find, which moves
#| the scroll once: the model and the size in, the canvas out.
#|
#| Three layouts: the strip below 80 columns or 22 rows; the deck over
#| the conversation; and from 150 columns the crew in a rail at the left,
#| the conversation in the middle and the run's evidence at the right.
sub render(Model $m, Int $rows, Int $cols --> Canvas) is export {
    my $cv = Canvas.new(:$rows, :$cols);
    return $cv if $rows < 6 || $cols < 30;
    my $strip = $cols < 80 || $rows < 22;
    my $lines = !$strip && $m.layout eq 'lines';
    my $flow = !$strip && $m.layout eq 'flow';
    my $terrainv = !$strip && $m.layout eq 'terrain';
    my $rail = !$strip && !$lines && !$flow && $cols >= 150;
    my @all = $m.crew;
    my @crew = $m.visible;
    my $active = @all.grep(*.active).elems;
    my $waiting = @all.grep({ .phase eq 'ended' && .outcome eq 'blocked' }).elems;
    my $bad = @all.grep({ .phase eq 'lost' || (.phase eq 'ended' && .outcome eq 'failed' | 'lost') }).elems;
    my $done = @all.grep({ .phase eq 'ended' && .outcome eq 'done' | 'no_change' }).elems;
    my $usd = [+] @all.map({ .state.cost-reported ?? .state.usd !! 0 });
    my $reported = @all.first(*.state.cost-reported).defined;
    my $empty = @all ?? "No {filter-word($m.filter)} right now.  /view all shows every run."
                     !! 'No runs yet.  /start <agent> <request...> begins one; it keeps going when you close this screen.';
    my $row = 0;
    # a large screen has a panel at the right: the key to the shapes, and
    # the keys that act on the job under the cursor.  The work keeps the
    # rest, and is drawn as if the screen ended where the panel begins.
    my $pw = $lines && $cols >= PANEL-FROM && $rows >= 30 ?? PANEL-WIDTH !! 0;
    my $w = $cols - ($pw ?? $pw + 1 !! 0);

    if $strip {
        # one line for the crew; the selected run's conversation takes the rest
        my $c = $cv.put(0, 0, "{icon()} 321 ", 'brand');
        for @crew.kv -> $i, $cr {
            my ($mark, $, $tone) = crew-line($cr, $m.tick, :narrow);
            my $label = "{$cr.short} {$cr.name}{$i != $m.sel && $cr.unread ?? '+' ~ $cr.unread !! ''} ";
            if $c + text-width($label) + 4 > $cols - 4 { $cv.put(0, $c, "+{@crew - $i}", 'dim'); last }
            my $on = $i == $m.sel;
            $c = $cv.put(0, $c, $label, ($on ?? 'bold+' !! '') ~ $cr.accent);
            # the lens about the run's own mark, its cells kept either way
            my $br = $m.mode eq 'nav' ?? 'bold+now' !! 'dim';
            $c = $cv.put(0, $c, $on ?? '❮' !! ' ', $br);
            $c = $cv.put(0, $c, $mark, $on ?? 'bold+' ~ (lens-light($cr, $m.clock) || $tone) !! $tone);
            $c = $cv.put(0, $c, $on ?? '❯' !! ' ', $br);
            $c = $cv.put(0, $c, ' ');
        }
        $cv.put(1, 0, '─' x $cols, 'rule');
        $row = 2;
        my $sc = $m.selected;
        if $sc.defined {
            my $right = "{met($sc)} · {ago($sc.state.last-at)}";
            my $nc = $cv.put($row, 1, $sc.name, 'bold+' ~ $sc.accent);
            $cv.put($row, $nc, " {$sc.short}{$sc.tag ne '' ?? ' · ' ~ $sc.tag !! ''}{$sc.origin ne '' ?? ' · from ' ~ $sc.origin !! ''} · {$sc.request}", 'bold', :max($cols - $nc - text-width($right) - 2));
            $cv.put($row, $cols - text-width($right) - 1, $right, 'dim');
            $row++;
        }
    }
    else {
        my $sum = "{$active} active";
        $sum ~= " · $waiting wait{$waiting == 1 ?? 's' !! ''} on you" if $waiting;
        $sum ~= " · $bad need{$bad == 1 ?? 's' !! ''} a look" if $bad;
        $sum ~= " · $done done" if $done && $cols >= 100;
        $sum ~= ' · ' ~ ($reported ?? sprintf('$%.2f reported', $usd) !! 'no cost reported') if $cols >= 100;
        $sum ~= " · showing {filter-word($m.filter)}" if $m.filter ne 'all';
        $sum ~= ' · nothing waits on you' if @all && !$waiting && !$bad && $m.filter eq 'all';
        # the family's header: the mark and the name, as 123 has them, and
        # what this is at the right where there is room
        my $c = $cv.put(0, 0, "{icon()} 321·do", 'brand');
        my $e = $cv.put(0, $c + 3, $sum, 'dim', :max($cols - $c - 4));
        $cv.put(0, $cols - text-width(STRAPLINE), STRAPLINE, 'dim') if $cols - text-width(STRAPLINE) >= $e + 3;
        # the line under the header is blue while the arrows are on the runs
        $cv.put(1, 0, '─' x $cols, $m.mode eq 'nav' ?? 'now' !! 'rule');
        $row = 2;
        if $flow || $terrainv { }   # drawn below, once the field's room is known
        elsif $lines { $row = draw-tracks($cv, $m, @crew, $row, $rows, $w, $empty, :panel(?$pw), :screen($cols)) }
        elsif !$rail { $row = draw-deck($cv, $m, @crew, $row, $rows, $cols, $empty) }
    }

    # --- the conversation, above the input line and the footer
    # the rule, the input area (it grows with what is typed), the footer
    # From the bottom up: the footer, the status row, the input area (it
    # grows with what is typed), the 3 2 1, and the rule over them.  The
    # strip has no room for a status row or the choices.
    my %area = input-area($m, $rows, $cols);
    my $ih = %area<height>;
    my $status = $strip ?? 0 !! 1;
    my $ch = choice-rows($m, $rows, $cols);
    my $foot = $rows - 2 - $status - $ih - $ch;
    my $sc = $m.selected;
    if $terrainv {
        $m.terrain //= TerrainView.new(home => $m.home);
        $m.terrain.refresh($m.crew.map(*.run).List);
        draw-terrain($cv, $m.terrain, $row, $foot, $cols, :nav($m.mode eq 'nav'));
    }
    elsif $flow && !@all {
        $cv.put($row + 1, 2, $_, 'dim', :max($cols - 3)) for wrap($empty, $cols - 3)[0];
    }
    elsif $flow && $cols >= 120 {
        # a wide screen: the hourglass a pane at the left, what the lens
        # is on and its conversation beside it, neither taking the other's rows
        my $bw = (($cols * 0.5).Int min 72) max 56;
        for $row ..^ $foot -> $r { $cv.put($r, $bw, '│', $m.mode eq 'nav' ?? 'now' !! 'rule') }
        draw-flow($cv, $m, @crew, $row, $foot, 0, $bw - 1);
        my $r = draw-detail($cv, $m, $row, $cols, :left($bw + 1), :bar);
        if $sc.defined && $m.on-agent eq '' && $m.on-harness eq '' && $foot - $r > 2 {
            if $m.evidence { draw-receipt($cv, $m, $sc, $r + 1, $foot, $bw + 2, $cols - $bw - 3) }
            else { draw-comms($cv, $sc, $r + 1, $foot, $bw + 2, $cols - $bw - 3) }
        }
    }
    elsif $flow {
        # the hourglass over what the lens is on, then its conversation
        # the board takes what it needs, up to nine twentieths: room it does not use is the window's
        my $need = flow-layout($m, @crew, $cols - 1)<rows> + 1;
        my $board = ((((($foot - $row) * 9) div 20) max 6) min ($need max 6)) min ($foot - $row - 3);
        draw-flow($cv, $m, @crew, $row, $row + $board, 0, $cols - 1);
        $row += $board;
        $row = draw-detail($cv, $m, $row, $cols, :bar);
        if $sc.defined && $m.on-agent eq '' && $m.on-harness eq '' && $foot - $row > 0 {
            if $m.evidence { draw-receipt($cv, $m, $sc, $row, $foot, 1, $cols - 2) }
            else { draw-comms($cv, $sc, $row, $foot, 0, $cols - 1, :narrow($cols < 100)) }
        }
    }
    elsif $rail {
        my $rw = 30;
        my $ew = 40;
        my $mid = $rw + 2;
        my $mw = $cols - $ew - 1 - $mid - 1;
        for $row ..^ $foot -> $r { $cv.put($r, $rw, '│', 'rule'); $cv.put($r, $cols - $ew - 1, '│', 'rule') }
        draw-rail($cv, $m, @crew, $row, $foot, $rw, $empty);
        if $sc.defined {
            my $c = $cv.put($row, $mid, $sc.display, 'bold+' ~ $sc.accent, :max($mw));
            $c = $cv.put($row, $c, ", {$sc.byline}", '', :max($mid + $mw - $c)) if $sc.byline ne '';
            $cv.put($row, $c, "  on {harness-name($sc.harness)}", 'dim', :max($mid + $mw - $c)) if $sc.harness ne '';
            draw-comms($cv, $sc, $row + 1, $foot, $mid, $mw);
            draw-evidence($cv, $sc, $row, $foot, $cols - $ew + 1, $ew - 1);
        }
        else { $cv.put($row + 1, $mid, $empty, 'dim', :max($mw)) }
    }
    elsif $m.evidence && $sc.defined && $foot - $row > 0 {
        # the evidence, when a person asks to look: beside what the run
        # says where there is room, and in its place where there is not
        my $ew = 40;
        if $w >= 100 {
            for $row ..^ $foot -> $r { $cv.put($r, $w - $ew - 1, '│', 'rule') }
            draw-comms($cv, $sc, $row, $foot, 0, $w - $ew - 2);
            draw-evidence($cv, $sc, $row, $foot, $w - $ew + 1, $ew - 1);
        }
        else { draw-evidence($cv, $sc, $row, $foot, 1, $w - 2) }
    }
    elsif $sc.defined && $foot - $row > 0 {
        draw-comms($cv, $sc, $row, $foot, 0, $w - 1, :narrow($cols < 80));
    }
    elsif !$sc.defined && $foot - $row > 2 && $strip {
        $cv.put($row + 1, 1, @all ?? $empty !! 'No runs yet.  /start begins one.', 'dim');
    }
    draw-panel($cv, $m, 2, $foot, $w, $pw) if $pw;
    draw-help($cv, 2, $foot, $cols) if $m.help;
    draw-sheet($cv, $m, 2, $foot, $cols) if $m.sheet;

    # --- the 3 2 1, the input line, the status row and the footer
    # the rule over them is blue while a choice or the prompt has the keys
    $cv.put($foot, 0, '─' x $cols, 'rule');
    if $ch { palette-open($m) ?? draw-palette($cv, $m, $foot + 1, $ch, $cols) !! draw-choices($cv, $m, $foot + 1, $ch, $cols) }
    my $in = $foot + $ch;                      # the row over the input area
    my $base = prompt-col($rows, $cols);
    my ($prompt, $hint) = prompt-and-hint($m, $cols);
    my $asks = '';
    if $m.mode eq 'confirm' && text-width($prompt) > $cols - 2 {
        # a long question begins in the lens's heading and ends on the
        # row under it, so the end, which asks, is never cut
        ($asks, $prompt) = split-at-width($prompt, $cols - 8);
    }
    # the arrow before the cursor is where the person is: blue while the
    # prompt has the keys, quiet while they are elsewhere
    my $here = $m.mode eq 'input' | 'find' | 'confirm';
    if $prompt eq FIELD {
        # the lens round DO: lit blue while the field has the keys, dim
        # while they are elsewhere, and always drawn, so nothing moves
        my $fc = field-col($rows, $cols);
        $cv.put($in + 1, $fc, '❮', $here ?? 'bold+now' !! 'dim');
        $cv.put($in + 1, $fc + 1, 'DO', $here ?? 'bold' !! 'dim');
        $cv.put($in + 1, $fc + 3, '❯', $here ?? 'bold+now' !! 'dim');
    }
    elsif $prompt.ends-with('❯') {
        $cv.put($in + 1, $cv.put($in + 1, $base, $prompt.chop, $here ?? 'bold' !! 'dim'), '❯', $here ?? 'now' !! 'dim');
    }
    else { $cv.put($in + 1, $base, $prompt, 'bold') }
    for %area<lines>.kv -> $i, $line { $cv.put($in + 1 + $i, %area<left>, $line) }
    # an empty prompt says what it is for
    if $sc.defined && $m.input eq '' && $m.mode eq 'input' | 'nav' | 'choice' && !$strip {
        $cv.put($in + 1, %area<left>, "what {$sc.display} {$sc.short} should do, or / for a word", 'dim', :max($cols - %area<left> - 1));
    }
    # rows scrolled out of the area are counted, never silently hidden
    $cv.put($in, $cols - 14, " +{%area<above>} above ", 'dim') if %area<above> && $cols > 30;
    # What was just said back has a row of its own over the footer, so it
    # never hides the keys and nothing moves when it comes or goes.  One
    # too long for the row runs on into the footer: its end, which says
    # what to do, is never cut.  The strip has one row for both.
    my $flash = (now.Num - $m.flash-at < 6 && $m.mode eq 'input' | 'nav' | 'choice' | 'find') ?? $m.flash !! '';
    my $last = $rows - 1;
    # The lens about what can be done, as 123 frames its NOW: heavy lines
    # about the 3 2 1 and the field, headed by the run they act on and
    # the ways the arrows can go.  Faint while the keys are on the lines,
    # bold once they have gone in.  What is said back is in its foot.
    unless $strip {
        my $ls = $m.mode eq 'nav' ?? 'now' !! 'bold+now';
        my $ways = %( nav => '↓', choice => '↑ ↓', input => '↑' ){$m.mode} // '';
        lens-edge($cv, $foot, $cols, $ls, :title($asks || ($sc.defined ?? "{$sc.display} {$sc.short}" !! '')), :$ways);
        $cv.put($foot, 3, $asks, 'bold') if $asks ne '';
        for $foot ^..^ $last - 1 { $cv.put($_, 0, '┃', $ls); $cv.put($_, $cols - 1, '┃', $ls) }
        lens-edge($cv, $last - 1, $cols, $ls, :foot);
    }
    if $strip {
        if $flash ne '' && text-width($flash) > $cols - 2 {
            my ($first, $rest) = split-at-width($flash, $cols - 2);
            $cv.put($in, 0, ' ' x $cols);
            $cv.put($in, 1, $first, 'wait');
            $flash = $rest;
        }
        $cv.put($last, 1, $flash ne '' ?? $flash !! $hint, $flash ne '' ?? 'wait' !! 'dim');
    }
    else {
        # An agent being named: who it could be, under the @ where they
        # fit there, the first in bold, as 123 shows them.  It takes the
        # row for what is said back while the name is being typed.
        my @who = ();
        if $m.mode eq 'input' && %area<lines>.elems == 1 && mention($m.input) -> ($typed, @names, $at) {
            if @names && !(@names == 1 && @names[0] eq $typed) {
                @who = @names;
                my $p = $at ?? '@' !! '';
                my $under = %area<left> + text-width($m.input) - text-width($typed) - $p.chars;
                my $nc = $under + @who.map({ .chars + $p.chars + 2 }).sum < $cols - 2 ?? $under !! 2;
                # they stand in the lens's foot, on a clear stretch of it
                $cv.put($last - 1, $nc - 1, ' ' x ((@who.map({ .chars + $p.chars + 2 }).sum + 1) min ($cols - $nc)));
                for @who.kv -> $i, $n {
                    if $nc + $n.chars + $p.chars > $cols - 2 { $cv.put($last - 1, $nc, '…', 'dim'); last }
                    $nc = $cv.put($last - 1, $nc, $p ~ $n, $i == 0 ?? 'bold' !! 'dim') + 2;
                }
                $flash = '';
                $hint = '[tab] completes the name   [enter] send';
            }
        }
        my $rest = '';
        ($flash, $rest) = split-at-width($flash, $cols - 6) if text-width($flash) > $cols - 6;
        $cv.put($last - 1, 2, " $flash ", 'wait') if $flash ne '';
        if $rest ne '' { $cv.put($last, 1, $rest, 'wait', :max($cols - 2)) }
        else {
            # the keys, in the middle of the last row, as 123 has them
            my $hw = text-width($hint) min ($cols - 2);
            $cv.put($last, (($cols - $hw) div 2) max 1, $hint, 'dim', :max($cols - 2));
        }
    }
    $cv;
}

#| An edge of the lens, top or foot: heavy lines, the top headed by what
#| it is on and ending in the ways the arrows can take the keys.
sub lens-edge(Canvas $cv, Int $row, Int $cols, Str $style, Str :$title = '', Str :$ways = '', Bool :$foot) {
    my $len = ($cols - 2) max 0;
    my ($l, $r) = $foot ?? ('┗', '┛') !! ('┏', '┓');
    my $head = $title ne '' && text-width($title) + 6 <= $len ?? "━ $title " !! '';
    my $end = $ways ne '' && text-width($head) + text-width($ways) + 6 <= $len ?? " $ways ━" !! '';
    $cv.put($row, 0, $l ~ $head ~ '━' x ($len - text-width($head) - text-width($end)) ~ $end ~ $r, $style);
}

#| Whether the screen is the strip: too small for the deck.
sub is-strip(Int $rows, Int $cols --> Bool) is export { $cols < 80 || $rows < 22 }

#| The column the prompt begins in: under the numbers of the 3 2 1.
sub prompt-col(Int $rows, Int $cols --> Int) is export { is-strip($rows, $cols) ?? 1 !! 4 }

#| The rows kept for the 3 2 1: three, always, so nothing moves as the
#| cursor goes from run to run, and on a tall screen an empty row under
#| them, as 123 has.  None on the strip, nor while a question or a find
#| has the keys.
sub choice-rows(Model $m, Int $rows, Int $cols --> Int) is export {
    is-strip($rows, $cols) || $m.mode eq 'confirm' | 'find' ?? 0 !! $rows >= 30 ?? 4 !! 3;
}

#| The 3 2 1: what can be done about the run under the cursor, counted
#| down to the prompt.  1 is the first thing offered and stands nearest
#| the prompt: Enter does it from the lines, and it is the first the
#| arrows reach from the prompt.  Beside each, quietly, the word that
#| does the same at the prompt.  The one the arrows are on has the blue
#| arrow before it and its words blue too.
#| The words and keys of this screen, as its lines.  The words come from
#| the table the screen itself reads, so none is listed that it does not
#| take, and none it takes is left out.
sub help-lines(--> List) is export {
    my @w = run-words();
    my $wide = @w.map({ .name.chars }).max + 1;
    (
        ('head', 'Mission Control: what you can say and press'),
        ('', ''),
        ('dim', 'Type to talk to the run you are on. A line that starts with / is a word:'),
        |@w.map({ ('word', '/' ~ .name ~ ' ' x ($wide - .name.chars), .what) }),
        ('', ''),
        ('dim', 'Keys, with nothing typed:'),
        ('word', '↑     ', 'up to the 3 2 1 choices, then to the runs'),
        ('word', '3 2 1 ', 'do the choice with that number'),
        ('word', '← →   ', 'the run before or after; in the flow the arrows walk every run'),
        ('word', 'Tab   ', 'the next run that waits on you; it also completes a word or a name'),
        ('word', '/     ', 'the palette: every command here as you type, from 321, this repository, you and your skills; ↑↓ choose, Tab completes, Enter does it, Esc closes'),
        ('word', 'Enter ', 'send what is typed, or do the first choice'),
        ('word', 'Esc   ', 'back out a level'),
        ('word', 'PgUp  ', 'and PgDn: read back through the conversation'),
        ('word', 'Ctrl-G', 'write a long thought in your own editor'),
        ('dim', 'On the runs:'),
        ('word', 'n v t ', 'a new run, which runs show, the flow, lines, a table or the operations'),
        ('word', '↵ o   ', 'on the operations: why each report was taken for a step, and the report it left'),
        ('word', 'e q   ', 'a run\'s evidence, leave'),
        ('', ''),
        ('dim', 'Any key closes this.   more: 321 help tui'),
    ).List;
}

#| The help, over the work: from $top to the row above $bottom.  Where
#| it does not all fit, the words come first and the last row says so.
sub draw-help(Canvas $cv, Int $top, Int $bottom, Int $cols) {
    for $top ..^ $bottom -> $r { $cv.put($r, 0, ' ' x $cols) }
    # a line too long for the screen carries on below, under its own words
    my @l = help-lines().map(-> @line {
        if @line[0] eq 'word' {
            my $lead = 3 + text-width(@line[1]) + 2;
            my @parts = wrap(@line[2], ($cols - $lead - 1) max 10);
            |(('word', @line[1], @parts[0] // ''), |@parts.skip(1).map({ ('more', $lead, $_) }))
        }
        else { @line.item }
    });
    my $room = $bottom - $top;
    return if $room < 1;
    my $cut = @l.elems > $room;
    @l = @l.head($room - 1) if $cut && $room > 1;
    for @l.kv -> $i, @line {
        last if $i >= $room;
        given @line[0] {
            when 'head' { $cv.put($top + $i, 1, @line[1], 'bold', :max($cols - 2)) }
            when 'word' {
                my $c = $cv.put($top + $i, 3, @line[1], 'bold+now', :max($cols - 4));
                $cv.put($top + $i, $c + 2, @line[2], '', :max(($cols - $c - 3) max 0));
            }
            when 'more' { $cv.put($top + $i, @line[1], @line[2], '', :max(($cols - @line[1] - 1) max 0)) }
            default { $cv.put($top + $i, 1, @line[1], 'dim', :max($cols - 2)) }
        }
    }
    $cv.put($bottom - 1, 1, 'Any key closes this.   all of it: 321 help tui', 'dim', :max($cols - 2)) if $cut;
}

#| The palette: while a line is '/' and a word, the commands it could be
#| stand where the 3 2 1 do, the best nearest the prompt, the lens on one.
sub palette-open(Model $m --> Bool) is export {
    so $m.mode eq 'input' && $m.input.starts-with('/') && !$m.input.starts-with('//') && !$m.input.contains(' ') && !$m.input.contains("\n");
}

sub palette(Model $m --> List) is export {
    $m.commands = all-commands(home => $m.home, run-words => run-words())[0].List unless $m.commands;
    find-commands($m.commands, $m.input.substr(1)).List;
}

sub draw-palette(Canvas $cv, Model $m, Int $top, Int $rows, Int $cols) {
    my @p = palette($m);
    unless @p {
        $cv.put($top + $rows - 1, 4, "no command here is like '{$m.input}'; /help lists them", 'dim', :max($cols - 6));
        return;
    }
    $m.pick = @p.end if $m.pick > @p.end;
    my $first = ($m.pick - $rows + 1) max 0;
    my $nw = (@p.map({ .name.chars }).max + 1) min 16;
    for ^$rows -> $i {
        my $c = @p[$first + $i] // last;
        my $row = $top + $rows - 1 - $i;
        my $on = $first + $i == $m.pick;
        $cv.put($row, 4, '/' ~ $c.name, $on ?? 'bold+now' !! 'now');
        if $on { $cv.put($row, 3, '❮', 'bold+now'); $cv.put($row, 5 + $c.name.chars, '❯', 'bold+now') }
        my $what = $c.description ~ ($c.kind eq 'agent' && $c.scope ne 'builtin' ?? "  ({$c.scope})" !! '');
        $cv.put($row, 7 + $nw, $what, $on ?? '' !! 'dim', :max(($cols - 8 - $nw) max 0));
    }
}

#| A native command's answer, over the work, until a key is pressed.
sub draw-sheet(Canvas $cv, Model $m, Int $top, Int $bottom, Int $cols) {
    for $top ..^ $bottom -> $r { $cv.put($r, 0, ' ' x $cols) }
    my @l = @($m.sheet<lines>).grep({ $_ !~~ /^ \s* $/ || True });
    my $room = $bottom - $top - 1;
    return if $room < 2;
    my $cut = @l.elems > $room;
    @l = @l.head($room - 1) if $cut;
    $cv.put($top + $_, 1, @l[$_], '', :max($cols - 2)) for ^@l;
    $cv.put($bottom - 1, 1, 'Any key closes this.' ~ ($cut ?? "   all of it: 321 {$m.sheet<words>}" !! ''), 'dim', :max($cols - 2));
}

#| In the operations view, the step under the lens explained in full: why
#| each report was taken or left out (321 operations dossier), or the report it
#| last left (321 reports show).  Read as any native command is, with no
#| model, and shown over the work.
sub terrain-sheet(Model $m, Str $what) is export {
    my $v = $m.terrain // return;
    my @words = $what eq 'report' ?? terrain-report-words($v) !! terrain-why-words($v);
    unless @words { $m.tell($what eq 'report' ?? 'this step has left no report yet' !! 'the lens is on no step'); return }
    my @argv = |mission-argv(), '--plain', |@words;
    my $title = $what eq 'report' ?? 'its report' !! 'why';
    $m.sheet-job = [ $title, @words.join(' '), start { my $p = run(|@argv, :out, :err); my $o = $p.out.slurp(:close); my $e = $p.err.slurp(:close); $o ~ $e } ];
    $m.tell("reading {$title}…");
}

#| A native command's answer has come: it goes over the work.
sub sheet-ready(Model $m --> Bool) is export {
    my $j = $m.sheet-job // return False;
    my $st = $j[2].status.Str;
    return False if $st eq 'Planned';
    my $text = $st eq 'Kept' ?? $j[2].result !! "it did not finish: {$j[2].cause.message}";
    $m.sheet = %( title => $j[0], words => $j[1], lines => $text.lines.List );
    $m.sheet-job = Nil;
    .note("sheet {$j[0]}") with $m.log;
    True;
}

#| A slash command that is not a word of this screen: a native one is
#| 321 run for its answer, with no model; an agent one starts a run of
#| the agent, given the command's skills and asking for what it requires,
#| which the trust file grants or refuses as for anyone.
sub slash-run(Model $m, SlashCommand $c, Str $rest) is export {
    my $clear = { $m.input = ''; $m.cursor = 0; $m.pick = 0 };
    if $c.kind eq 'native' {
        my @words = native-argv($c, $rest);
        $clear();
        my @argv = |mission-argv(), '--plain', |@words;
        $m.sheet-job = [ "/{$c.name}", @words.join(' '), start { my $p = run(|@argv, :out, :err); my $o = $p.out.slurp(:close); my $e = $p.err.slurp(:close); $o ~ $e } ];
        $m.tell("reading /{$c.name}…");
        return;
    }
    my %i = split-invocation($rest);
    my $here = $m.on-agent ne '' ?? $m.on-agent !! ($m.selected.defined ?? $m.selected.name.lc !! '');
    my ($agent, $why) = agent-for($c, %i<agent>, $here, agents-here());
    with $why { $m.tell($why); return }
    my $harness = '';
    if %i<harness> ne '' {
        my ($name, $no) = check-harness(%i<harness>);
        with $no { $m.tell($no); return }
        $harness = $name;
    }
    $clear();
    $m.tell("starting $agent on /{$c.name}…");
    my ($rd, $err) = launch-run($agent, render-command($c, %i<args>), :via('mission-control'), :$harness,
        :want($c.requires.List), :skill($c.skills.List), :isolate($c.context eq 'isolated'));
    with $err { $m.tell("not started: $_"); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
    $m.tell("started $agent {$rd.short} on /{$c.name}" ~ ($c.requires ?? ", asking for {$c.requires.join(', ')}" !! '') ~ '; it keeps going when you leave');
}

sub draw-choices(Canvas $cv, Model $m, Int $top, Int $rows, Int $cols) {
    my @c = choices-for($m);
    # the words begin in one column, a little past the longest choice
    my $at = 4 + 4 + (@c.map({ text-width(.<label>) }).max // 0) + 3;
    for @c.kv -> $i, %c {
        my $n = $i + 1;
        my $row = $top + 3 - $n;
        my $on = $m.mode eq 'choice' && $m.lit == $n;
        # the lens about the choice's number, as 123 draws it: 1. is ❮1❯
        # while the arrows are on it, its bracket where the point was
        $cv.put($row, 4, "$n.  {%c<label>}", $on ?? 'now' !! '', :max($cols - 6));
        if $on { $cv.put($row, 3, '❮', 'bold+now'); $cv.put($row, 5, '❯', 'bold+now') }
        my $word = (%c<word> // %c<type> // '').trim;
        $cv.put($row, $at, $word, 'dim') if $word ne '' && $at + text-width($word) < $cols - 1;
    }
}

#| A run as a square on its agent's trackline.  Squares, because these
#| are bots: 123 draws a person's steps as dots.  Each state has a mark
#| of its own, so the line reads without colour: ■ done, ▪ no change,
#| ⊟ stopped, ◧ waits on you, ⊠ did not happen, ▣ at work now, ◫ held,
#| □ next.  Each holds still; the one the lens is on is lit by its state
#| (lens-light), never reshaped.  Returns the mark,
#| its tone and its zone: done, now or next.
sub track-mark(Crew $c, Int $tick, Bool :$answered = False --> List) is export {
    my $zone = track-zone($c, :$answered);
    # the shape says the state; the colour says where on the trackline it
    # is: green for done, blue for now, orange for next.  One exception:
    # what did not happen is red, so it is never read as done.
    my $tone = %( done => 'ok', now => 'now', next => 'wait' ){$zone};
    my $mark = do given $c.phase {
        when 'queued'   { '□' }
        when 'starting' { '▣' }
        when 'held'     { '◫' }
        when 'stopping' { '▣' }
        when 'running'  { '▣' }
        when 'lost'     { $tone = 'bad'; '⊠' }
        default {
            given $c.outcome {
                when 'done'      { '■' }
                when 'no_change' { '▪' }
                when 'stopped'   { '⊟' }
                when 'blocked'   { '◧' }
                default          { $tone = 'bad'; '⊠' }
            }
        }
    };
    ($mark, $tone, $zone);
}

constant TRACK-LEGEND is export = '■ done  ▪ no change  ⊟ stopped  ⊠ did not happen  ◧ waits on you  ▣ working  ◫ held  □ next';

#| The tracklines: a row an agent, time running left to right.  What
#| it has done leads up to NOW; everything it has in hand stands side
#| by side between two blue bars, which line up down the screen as one
#| band, so what is happening now is a column the eye runs down; what
#| waits its turn follows.  Marks only: what a job is, is said for the
#| one under the cursor, in the detail beneath.  The cursor is 321's
#| own mark closed on a job.  Never more than two fifths of the screen;
#| rows past that are counted, above and below.  Returns the next free row.
sub draw-tracks(Canvas $cv, Model $m, @crew, Int $top, Int $rows, Int $cols, Str $empty, Bool :$panel = False, Int :$screen = $cols --> Int) {
    my $row = $top;
    my $sc = $m.selected;
    my %zone = $m.zones;
    my @names = @crew.map(*.name).unique;
    my %of = @names.map(-> $n { $n => %( done => [], now => [], next => [] ) });
    %of{.name}{%zone{.id}}.push($_) for @crew;
    my $nw = (@names.map(*.chars).max // 4) max 4;
    my $left = 2 + $nw + 2;
    # room between the marks, so each reads as a thing of its own
    my $step = $cols >= 100 ?? 4 !! 3;
    # the band is as wide as the busiest agent needs, the same on every row
    my $most = (@names.map({ %of{$_}<now>.elems }).max // 0) max 1;
    my $cap = ((($cols - $left) div (2 * $step)) max 2) min 12;
    my $slots = $most min $cap;
    my $band-w = $step * $slots + ($step - 2) + ($most > $cap ?? 3 !! 0);
    # NOW is the middle of the screen: the band sits centred, what was
    # done runs up to it from the left and what waits runs on to the
    # right.  A narrow screen keeps room for a short memory of the done.
    # The middle is the whole screen's, a panel at the side or not, as
    # long as the band and a little of what is next still fit beside it.
    my $done-w = (((($screen - $band-w - 2) div 2) - $left) min ($cols - $left - $band-w - 2 - 2 * $step - 4)) max (3 * $step + 5);
    my $bar = $left + $done-w;                 # the left bar
    my $bar2 = $bar + $band-w + 1;             # the right bar
    $cv.put($row, 2, 'CREW', 'dim');
    $cv.put($row, $bar - 5, 'DONE', 'ok');
    # NOW sits over the middle of the band
    $cv.put($row, $bar + 1 + (($band-w - 3) div 2 max 0), fit('NOW', $band-w), 'now');
    $cv.put($row, $bar2 + $step - 1, 'NEXT', 'wait');
    # the key to the shapes: beside the headings where there is room past
    # NEXT, else on a row of its own where the screen is tall or wide
    my $key-at = $cols - 1 - text-width(TRACK-LEGEND);
    my $key-beside = !$panel && $key-at > $bar2 + 6 * $step + 8;
    $cv.put($row, $key-at, TRACK-LEGEND, 'dim') if $key-beside;
    $row++;
    my $at = $sc.defined ?? (@names.first({ $_ eq $sc.name }, :k) // 0) !! 0;
    my $max = ((($rows * 2) div 5) - 4) max 3;
    my $fits = @names <= $max ?? @names.elems !! $max - 1;
    my $first = @names <= $max ?? 0 !! ((($at - $fits + 1) max 0) min (@names - $fits));
    # zoomed in: the cursor's row alone; the conversation has the rest
    my $zoom = $m.zoom && $sc.defined && @names.elems > 0;
    if $zoom { $first = $at; $fits = 1 }
    # the cursor is 321's own mark closing on a job: ❮▣❯.  The square
    # keeps its state's colour; the brackets wear the focus blue.
    my sub square(Int $col, Crew $c) {
        my ($mark, $tone) = track-mark($c, $m.tick, :answered(%zone{$c.id} eq 'done'));
        my $on = $sc.defined && $c.id eq $sc.id;
        $cv.put($row, $col, $mark, $on ?? 'bold+' ~ (lens-light($c, $m.clock) || $tone) !! $tone);
        # lit while the arrows are on the lines; dim while the keys have
        # gone into the field, where it still says who the words go to
        # (one lens lit at a time, as 123 has it)
        my $br = $m.mode eq 'nav' ?? 'bold+now' !! 'dim';
        if $on { $cv.put($row, $col - 1, '❮', $br); $cv.put($row, $col + 1, '❯', $br) }
    }
    # as many as fit, around the cursor's own, which is always on the line
    my sub window(@all, Int $fit, Bool :$newest --> List) {
        return @all.List if @all <= $fit;
        my $k = $sc.defined ?? @all.first({ .id eq $sc.id }, :k) !! Int;
        my $from = $newest ?? @all - $fit !! 0;
        with $k { $from = $k if $k < $from; $from = $k - $fit + 1 if $k >= $from + $fit }
        @all[$from ..^ ($from + $fit)].List;
    }
    for @names[$first ..^ ($first + $fits)] -> $name {
        my %z = %of{$name};
        $cv.put($row, 2, pad($name, $nw), ($sc.defined && $sc.name eq $name ?? 'bold+' !! '') ~ (@crew.first({ .name eq $name }).accent));
        # done: the newest nearest now, the rest counted
        my @shown = window(%z<done>, ($done-w - 5) div $step, :newest);
        my $col = $bar - $step * @shown.elems;
        $cv.put($row, $col - $step - "+{%z<done> - @shown}".chars, "+{%z<done> - @shown}", 'dim') if %z<done> > @shown;
        for @shown -> $d { square($col, $d); $col += $step }
        # now: side by side between the bars; a still point when there is none
        $cv.put($row, $bar, '│', 'now');
        $cv.put($row, $bar2, '│', 'now');
        my @now = window(%z<now>, $slots);
        $col = $bar + $step - 1;
        for @now -> $n { square($col, $n); $col += $step }
        $cv.put($row, $bar + $step - 1, '·', 'dim') unless @now;
        $cv.put($row, $col, "+{%z<now> - @now}", 'dim') if %z<now> > @now;
        # next: what waits its turn, oldest first, the rest counted
        my @q = window(%z<next>, ((($cols - $bar2 - 7) div $step) max 1));
        $col = $bar2 + $step - 1;
        for @q -> $n { square($col, $n); $col += $step }
        $cv.put($row, $col, "+{%z<next> - @q}", 'dim') if %z<next> > @q;
        $row++;
    }
    if @names > $fits && !$zoom {
        my ($above, $below) = $first, @names - $first - $fits;
        $cv.put($row++, 2, ($above ?? "↑ $above above" !! '') ~ ($above && $below ?? '   ' !! '') ~ ($below ?? "↓ $below below" !! ''), 'dim');
    }
    unless @crew { $cv.put($row, 2, $_, 'dim', :max($cols - 3)) for wrap($empty, $cols - 3)[0]; $row++ }
    if !$panel && !$key-beside && !$zoom && ($rows >= 30 || $key-at > $cols div 2) && $key-at >= 2 { $cv.put($row++, 2, TRACK-LEGEND, 'dim') }
    $cv.put($row, 0, '─' x $cols, $m.mode eq 'nav' ?? 'now' !! 'rule');
    $row++;
    draw-detail($cv, $m, $row, $cols);
}

#| The lower window is the focus lens: it says in full what the lens is
#| on, run, agent or harness, under a title bar in reverse, so it reads as
#| the window onto that one thing.  Returns the next free row.
sub draw-detail(Canvas $cv, Model $m, Int $top, Int $cols, Int :$left = 0, Bool :$bar = False --> Int) {
    my $row = $top;
    my $sc = $m.selected;
    my %zone = $m.zones;
    # the title bar: the whole width, in reverse, while the flow has it
    my sub title(**@parts) {
        if $bar {
            $cv.put($row, $left, ' ' x ($cols - $left), 'rev');
            my $c = $left + 1;
            for @parts -> ($t, $s) { $c = $cv.put($row, $c, fit($t, ($cols - $c - 1) max 0), ($s ?? "$s+" !! '') ~ 'rev') }
        }
        else {
            my $c = $left + 1;
            for @parts -> ($t, $s) { $c = $cv.put($row, $c, fit($t, ($cols - $c - 1) max 0), $s) }
        }
        $row++;
    }
    my sub line(Str $label, Str $text, Str $style = '') {
        return if $text eq '';
        $cv.put($row, $left + 3, $label, 'dim') if $label ne '';
        $cv.put($row, $left + 3 + ($label ne '' ?? 13 !! 0), fit($text, ($cols - $left - 17) max 8), $style);
        $row++;
    }
    if $m.on-harness ne '' {
        # the lens on a harness: what it is here, what it can hold to, what is on it
        my %h = $m.harnesses.first({ .<display> eq $m.on-harness }) // %( display => $m.on-harness );
        title((%h<display>, 'bold'), (%h<version> ?? "  {%h<version>}" !! '', ''), (%h<available> ?? '  · here' !! %h<adapter> ?? '  · not here' !! '', ''));
        my @on = $m.crew.grep({ .harness ne '' && harness-name(.harness) eq %h<display> });
        my $at = @on.grep({ %zone{.id} eq 'now' }).elems;
        line('now', "$at run{$at == 1 ?? '' !! 's'} at work" ~ (@on ?? " · {@on.elems} today" !! ''));
        with %h<adapter> -> $a {
            with known-registry().get($a) -> $ad {
                my %ab = abilities($ad);
                line('holds to', %ab<enforces>.join(', '));
                line('cannot', %ab<cannot>.join(', '), 'wait');
            }
        }
        my @w = $m.work.grep({ .harness ne '' && harness-name(.harness) eq %h<display> });
        line('30 days', work-words(@w));
        line('', "more: 321 harness can {%h<adapter> // ''}".trim, 'dim');
        return $row;
    }
    if $m.on-agent ne '' {
        # the lens on an agent: who it is, and what the record says of it,
        # every figure from receipts and outcomes on this machine
        my @its = $m.crew.grep({ .name eq $m.on-agent });
        my $who = @its.head;
        return $row without $who;
        my $hue = $who.accent eq 'wait' ?? 'now' !! $who.accent;
        my $id = ($who.run<agent> // {})<id> // '';
        my $role = agent-role($m.home, $id);
        title(('■ ', $bar ?? '' !! $hue), ($who.display, 'bold'), ($who.byline ne '' ?? ", {$who.byline}" !! '', ''), ($role ne '' ?? "  · $role" !! '', ''));
        my $at = @its.grep({ %zone{.id} eq 'now' }).elems;
        my $next = @its.grep({ %zone{.id} eq 'next' }).elems;
        my $waits = @its.grep({ needs-you($_) }).elems;
        line('now', ($at ?? "$at at work" !! 'nothing at work') ~ ($next ?? " · $next next" !! '') ~ ($waits ?? " · $waits wait{$waits == 1 ?? 's' !! ''} on you" !! ''));
        my $lc = $who.run<agent><name> // $m.on-agent.lc;
        my @w = $m.work.grep({ .who eq $lc });
        line('30 days', work-words(@w));
        line('outcomes', outcome-words(@w));
        my %s = sums(@w);
        line('stepped in', %s<driven-runs> ?? "on {%s<stepped-in-runs>} of the {%s<driven-runs>} runs an outcome counted" !! '');
        line('lessons', lesson-words($m, $id, @w));
        # against its 30 days before, like with like, where both have enough
        for compare-periods(@w, $m.work(:before).grep({ .who eq $lc })).grep({ .<rate> || .<measure> eq 'median time' }).head(3) -> %c {
            my sub fig($v) { %c<rate> ?? (($v * 100).round ~ '%') !! duration($v.Int) }
            my $arrow = %c<before> == %c<now> ?? '=' !! %c<now> < %c<before> ?? '↓' !! '↑';
            line('since before', "{%c<measure>} $arrow {fig(%c<before>)} to {fig(%c<now>)} ({%c<runsBefore>} and {%c<runsNow>} runs), {%c<group>.subst(/^ \S+ ' on '/, '')}", 'dim');
        }
        my %by;
        %by{harness-name(.harness)}.push($_) for @w.grep(*.harness ne '');
        line('harnesses', %by.keys.sort({ -%by{$_}.elems }).map({ "$_ {%by{$_}.elems}, {%by{$_}.grep(*.finished).elems} finished" }).join(' · '));
        return $row;
    }
    if $sc.defined {
        # the job under the cursor: what it is, then how it stands
        my ($mark, $tone) = track-mark($sc, $m.tick, :answered(%zone{$sc.id} eq 'done'));
        # its mark, without the cursor: the cursor is in one place only
        title(("$mark ", $bar ?? '' !! $tone), ($sc.display, 'bold' ~ ($bar ?? '' !! '+' ~ $sc.accent)), (" {$sc.short}  ", 'bold'), ($sc.request, 'bold'));
        # what a person wants at a glance: how it stands, the time it has
        # taken, what it has cost, and the harness it is on.  These are
        # kept whole; the status takes the room that is left.
        my ($, $word, $wt) = crew-line($sc, $m.tick, :narrow($cols - $left < 110));
        my $time = met($sc);
        my $rest = ($time ne '' ?? " · $time" !! '')
            ~ ($sc.state.cost-reported ?? " · {$sc.state.cost-text}" !! '')
            ~ ($sc.harness ne '' ?? " · on {harness-name($sc.harness)}" !! '')
            ~ ($sc.state.model ne '' && $cols - $left >= 110 ?? ", {$sc.state.model}" !! '');
        my $from = $sc.origin ne '' ?? " · from {$sc.origin}" !! '';
        my $c = $cv.put($row, $left + 3, fit($word, ($cols - $left - 4 - text-width($rest)) max 12), $wt eq 'ok' | 'now' ?? '' !! $wt);
        $c = $cv.put($row, $c, fit($rest, $cols - $c - 1));
        $cv.put($row, $c, fit($from, $cols - $c - 1), 'dim') if $cols - $c > 12;
        $row++;
        $row = draw-ending($cv, $sc, $row, $cols, :$left);
    }
    $row;
}

#| A set of runs in a line: how many, how many finished, the middle time,
#| and what cost was reported, on how many of them.  '' for none.
sub work-words(@w --> Str) is export {
    return '' unless @w;
    my %s = sums(@w);
    my @p = "{%s<runs>} run{%s<runs> == 1 ?? '' !! 's'}", "{%s<finished>} finished";
    @p.push("median {duration(%s<median-seconds>)}") if %s<median-seconds>.defined && %s<median-seconds> > 0;
    @p.push(%s<priced-runs> ?? "{money(%s<usd>)} reported on {%s<priced-runs>}" !! 'no cost reported');
    @p.join(' · ');
}

#| What was said of a set of runs: by whom it was judged, and how many
#| nobody has said anything of.  '' for none.
sub outcome-words(@w --> Str) is export {
    return '' unless @w;
    my %s = sums(@w);
    my @p;
    @p.push("{%s<accepted>} accepted") if %s<accepted>;
    @p.push("{%s<corrected>} corrected") if %s<corrected>;
    @p.push("{%s<rejected>} rejected") if %s<rejected>;
    @p.push("{%s<unknown>} not said");
    @p.join(' · ');
}

#| The lessons for an agent in the places it has worked, by where each
#| stands: kept, on trial, reverted.  Read in each place's own folder;
#| nothing leaves it.  '' where there are none.
sub lesson-words(Model $m, Str $id, @w --> Str) is export {
    my @places = @w.map(*.place).grep(* ne '').unique;
    my @l = @places.map({ |lessons($_) }).grep({ lesson-applies($_, agent => $id) || (.<state> // '') eq 'reverted' });
    return @places ?? 'none yet, in the places it worked' !! '' unless @l;
    my %n = @l.classify({ .<state> // 'trial' }).map({ .key => .value.elems });
    (("{%n<kept>} kept" if %n<kept>), ("{%n<trial>} on trial" if %n<trial>), ("{%n<reverted>} reverted" if %n<reverted>)).join(' · ')
        ~ " · in {@places.elems} place{@places == 1 ?? '' !! 's'}";
}

#| The receipt view, in the lens's window: a run that has ended, read
#| back from its receipt and what was kept beside it, section by section;
#| a run still going, its live evidence.  What does not fit is one key
#| away at the shell, and the last row says which.
sub draw-receipt(Canvas $cv, Model $m, Crew $sc, Int $top, Int $bottom, Int $left, Int $w) is export {
    unless $sc.rd.receipt-file.e {
        draw-evidence($cv, $sc, $top, $bottom, $left, $w);
        return;
    }
    my $row = $top;
    my @s = evidence-sections(run-evidence($sc.rd, $m.home));
    my $kw = 16;
    for @s -> %s {
        last if $row >= $bottom - 1;
        $cv.put($row++, $left, %s<title>, %s<title> eq 'NOT ESTABLISHED' ?? 'wait' !! 'dim');
        for %s<rows>.list -> ($k, $t, $tone) {
            last if $row >= $bottom - 1;
            my $mark = $tone eq 'ok' ?? '✓' !! $tone eq 'bad' ?? '✗' !! $tone eq 'wait' ?? '?' !! ' ';
            $cv.put($row, $left, $mark, $tone eq 'dim' ?? '' !! $tone);
            $cv.put($row, $left + 2, fit($k, $kw - 1), 'dim');
            $cv.put($row++, $left + 2 + $kw, fit($t, ($w - $kw - 2) max 8), $tone eq 'dim' ?? 'dim' !! '');
        }
    }
    $cv.put($bottom - 1, $left, fit("all of it: 321 receipt show {$sc.short}  ·  e puts it away", $w), 'dim') if $row >= $bottom - 1;
}

#| How a run that has ended stands, in its own words and the runtime's:
#| a run that waits on the person says so first and asks its question; a
#| finished one says what its receipt is, signed or not, and what the
#| agent said of its work, as the agent's word, never as proof.
sub draw-ending(Canvas $cv, Crew $sc, Int $top, Int $cols, Int :$left = 0 --> Int) {
    my $row = $top;
    return $row unless $sc.phase eq 'ended';
    my %r = $sc.rd.receipt;
    if $sc.outcome eq 'blocked' {
        my $c = $cv.put($row, $left + 3, '◧ NEEDS YOU', 'bold+wait');
        my $ask = ($sc.state.summary || %r<summary> // '').subst(/\s+/, ' ', :g);
        $cv.put($row, $c + 2, fit($ask, $cols - $c - 3), 'bold') if $ask ne '';
        $row++;
        $cv.put($row++, $left + 5, fit('nothing goes on until you answer; [1] answers it', $cols - $left - 6), 'dim');
        return $row;
    }
    return $row unless %r;
    my $signed = (%r<signature> // '') ne '';
    my $said = (%r<summary> // '').subst(/\s+/, ' ', :g);
    my $c = $cv.put($row, $left + 3, $signed ?? '✓ receipt, signed' !! '· receipt, unsigned', $signed ?? 'ok' !! 'dim');
    $cv.put($row, $c, fit("  {$sc.display} said: $said", $cols - $c - 1), 'dim') if $said ne '';
    $row + 1;
}

# ------------------------------------------------------------ the flow

#| The flow is an hourglass, as the welcome draws it: what is coming in,
#| by where it came from; the agents across the top, many; the harnesses
#| in the neck, every one that is here, with what is at work on each; and
#| what is done piling up at the bottom, by the field where the person
#| is.  Every mark is a run, and every agent and harness a place, and the
#| lens walks them all: the arrows within a part, Tab from part to part.
#| Places are worked out once, for both the drawing and the arrows, so
#| the two never disagree: rows from the top of the board, columns from
#| its left; the pile has as many rows as it needs, and the drawing shows
#| a window of it.
my constant LABEL-W = 10;    # INCOMING, AGENTS, AT WORK, DONE: the margin they are said in
my constant STEP = 3;        # a mark and two spaces: the lens fits about one and touches no other

sub flow-layout(Model $m, @runs, Int $w --> Hash) is export {
    my %zone = $m.zones;
    my %at;                  # place name -> (row, col): a run's id, 'agent:NAME' or 'harness:NAME'
    my %part;                # place name -> the part it is in
    my @items;               # what is drawn: %( r, c, kind, ... )
    my $x0 = LABEL-W;
    my $right = ($w - 1) max ($x0 + 12);
    my sub place(Str $name, Int $r, Int $c, Str $part) { %at{$name} = ($r, $c); %part{$name} = $part }
    my $r = 0;
    # what is coming in: work waiting its turn, by where it came from
    @items.push(%( r => 0, c => 0, kind => 'label', text => 'INCOMING', style => 'wait' ));
    my @next = @runs.grep({ %zone{.id} eq 'next' }).sort(*.id);
    if @next {
        my %from;
        %from{.origin || 'here'}.push($_) for @next;
        my $c = $x0 + 1;
        for %from.keys.sort -> $src {
            my $sw = $src.chars + 1 + STEP * %from{$src}.elems + 2;
            if $c + $sw > $right && $c > $x0 + 1 { $r++; $c = $x0 + 1 }
            @items.push(%( :$r, :$c, kind => 'text', text => $src, style => 'dim' ));
            my $k = $c + $src.chars + 2;
            for %from{$src}.list -> $q { place($q.id, $r, $k, 'incoming'); @items.push(%( :$r, c => $k, kind => 'run', run => $q )); $k += STEP }
            $c += $sw + 2;
        }
    }
    else { @items.push(%( :$r, c => $x0 + 1, kind => 'text', text => 'nothing waiting', style => 'dim' )) }
    $r += 2;
    # the agents: every one the person has runs of, whatever is shown,
    # so another is always a step away; each with its count at work
    my @names = $m.crew.map(*.name).unique.sort;
    my $c = $x0 + 1;
    @items.push(%( :$r, c => 0, kind => 'label', text => 'AGENTS', style => 'dim' ));
    for @names -> $n {
        my $held = @runs.grep({ .name eq $n && %zone{.id} eq 'now' }).elems;
        my $count = $held > 1 ?? "×$held" !! '';
        my $wide = 2 + $n.chars + ($count ?? $count.chars + 2 !! 0) + 4;
        if $c + $wide > $right && $c > $x0 + 1 { $r++; $c = $x0 + 1 }
        place("agent:$n", $r, $c, 'agents');
        @items.push(%( :$r, :$c, kind => 'agent', name => $n, :$count, :$held ));
        $c += $wide;
    }
    $r += 2;
    # the neck: every harness that is here, and any a run is on, each
    # with its runs at work; one quiet with nothing on it
    @items.push(%( :$r, c => 0, kind => 'label', text => 'AT WORK', style => 'now' ));
    my %on;
    %on{$_} = [] for $m.harnesses.grep(*.<available>).map(*.<display>);
    for @runs.grep({ %zone{.id} eq 'now' }) -> $cr { %on{$cr.harness ne '' ?? harness-name($cr.harness) !! 'starting'}.push($cr) }
    my @groups = %on.keys.sort({ -%on{$_}.elems, $_ }).map({ %( name => $_, runs => %on{$_}.sort(*.id).List ) });
    if @groups {
        $c = $x0 + 1;
        for @groups -> %g {
            my $gw = %g<name>.chars + 2 + STEP * %g<runs>.elems + 1;
            if $c + $gw > $right && $c > $x0 + 1 { $r++; $c = $x0 + 1 }
            place("harness:{%g<name>}", $r, $c, 'harnesses');
            @items.push(%( :$r, :$c, kind => 'harness', name => %g<name>, runs => %g<runs> ));
            my $k = $c + %g<name>.chars + 3;
            for %g<runs>.list -> $cr { place($cr.id, $r, $k, 'harnesses'); @items.push(%( :$r, c => $k, kind => 'run', run => $cr )); $k += STEP }
            $c += $gw + 3;
        }
    }
    else { @items.push(%( :$r, c => $x0 + 1, kind => 'text', text => 'nothing at work', style => 'dim' )) }
    $r += 2;
    # the pile: what is done, newest first, row after row
    my $pile = $r;
    @items.push(%( :$r, c => 0, kind => 'label', text => 'DONE', style => 'ok' ));
    my $per = (($right - $x0 - 1) div STEP) max 4;
    my @done = @runs.grep({ %zone{.id} eq 'done' }).sort({ $^b.id cmp $^a.id });
    for @done.kv -> $i, $cr {
        my ($pr, $pc) = $pile + $i div $per, $x0 + 1 + STEP * ($i % $per);
        place($cr.id, $pr, $pc, 'done');
        @items.push(%( r => $pr, c => $pc, kind => 'run', run => $cr ));
    }
    @items.push(%( r => $pile, c => $x0 + 1, kind => 'text', text => 'nothing yet', style => 'dim' )) unless @done;
    %( :%at, :%part, :@items, :$pile, :$per, done => @done.List, rows => $pile + ((@done.elems - 1) div $per max 0) + 1 );
}

#| The parts of the flow, in the order Tab goes through them.
constant FLOW-PARTS is export = <incoming agents harnesses done>;

#| Where the lens is in the flow, as a place name: a run's id,
#| 'agent:NAME' or 'harness:NAME'; '' where it is on nothing.
sub flow-here(Model $m --> Str) is export {
    $m.on-agent ne '' ?? "agent:{$m.on-agent}" !! $m.on-harness ne '' ?? "harness:{$m.on-harness}" !! ($m.selected.defined ?? $m.selected.id !! '');
}

#| Where the arrows go in the flow from where the lens is: a place name,
#| or '' where there is nothing that way.  Left and right keep to the
#| row, and in the pile walk through time, row to row; up and down go to
#| the nearest row that way with something on it.
sub flow-step(Model $m, Str $way --> Str) is export {
    my %l = flow-layout($m, $m.visible, $m.board-w);
    my %at = %l<at>;
    my $here = flow-here($m);
    my ($y, $x) = @(%at{$here} // return '');
    my @done = %l<done>.map(*.id);
    if $way eq 'left' | 'right' {
        my @row = %at.keys.grep({ $_ ne $here && %at{$_}[0] == $y && ($way eq 'left' ?? %at{$_}[1] < $x !! %at{$_}[1] > $x) });
        return @row.min({ abs(%at{$_}[1] - $x) }) if @row;
        # in the pile, past the end of a row is the next in time
        my $i = @done.first({ $_ eq $here }, :k);
        return '' without $i;
        my $j = $i + ($way eq 'left' ?? -1 !! 1);
        return 0 <= $j < @done ?? @done[$j] !! '';
    }
    my @to = %at.keys.grep({ $way eq 'up' ?? %at{$_}[0] < $y !! %at{$_}[0] > $y });
    return '' unless @to;
    my $near = @to.map({ abs(%at{$_}[0] - $y) }).min;
    @to.grep({ abs(%at{$_}[0] - $y) == $near }).min({ abs(%at{$_}[1] - $x) });
}

#| Tab in the flow: the first place in the next part that has one, or
#| the field after the last ('' then); Shift-Tab the other way, the field
#| before the first.  The parts hold still: only the lens moves.
sub flow-part(Model $m, Int $d --> Str) is export {
    my %l = flow-layout($m, $m.visible, $m.board-w);
    my $here = flow-here($m);
    my @parts = FLOW-PARTS.grep(-> $p { %l<part>.values.first($p).defined });
    return '' unless @parts;
    my $now = $m.mode eq 'input' ?? -1 !! (@parts.first({ $_ eq (%l<part>{$here} // '') }, :k) // -1);
    my $to = $now == -1 ?? ($d > 0 ?? 0 !! @parts.end) !! $now + $d;
    return '' unless 0 <= $to < @parts;
    my @in = %l<part>.keys.grep({ %l<part>{$_} eq @parts[$to] });
    @in.min({ %l<at>{$_}[0] * 1000 + %l<at>{$_}[1] });
}

#| An agent's role as the registry this machine synced gives it, or ''.
#| Read as data: nothing is loaded and nothing about any agent is known here.
sub agent-role(IO::Path $home, Str $id --> Str) is export {
    return '' if $id eq '';
    my $f = $home.add('registry').add('agents.json');
    return '' unless $f.e;
    my $doc = try parse-json($f.slurp);
    return '' unless $doc ~~ Associative;
    my $a = @($doc<agents> // []).first({ $_ ~~ Associative && (.<id> // '') eq $id });
    ($a // {})<role> // '';
}

#| Put the lens on a place in the flow: a run, an agent (whose newest run
#| is then the one the field speaks to), or a harness.
sub flow-go(Model $m, Str $to) is export {
    return if $to eq '';
    $m.on-agent = '';
    $m.on-harness = '';
    if $to.starts-with('agent:') {
        $m.on-agent = $to.substr(6);
        my @v = $m.visible;
        my $k = @v.grep({ .name eq $m.on-agent }).sort({ $^b.id cmp $^a.id }).head;
        $m.sel = @v.first({ .id eq $k.id }, :k) // $m.sel with $k;
        return;
    }
    if $to.starts-with('harness:') { $m.on-harness = $to.substr(8); return }
    $m.sel = $m.visible.first({ .id eq $to }, :k) // $m.sel;
}

#| Draw the flow into a board: rows $top to $bottom, columns $left to
#| $left + $w.  Everything above the pile is always shown; the pile shows
#| as many rows as are left, scrolled so the lens is always in sight,
#| what is above and below counted.  Nothing moves but the light of the
#| mark the lens is on.
sub draw-flow(Canvas $cv, Model $m, @crew, Int $top, Int $bottom, Int $left, Int $w) {
    $m.board-w = $w;
    my %l = flow-layout($m, @crew, $w);
    my $sc = $m.selected;
    my %zone = $m.zones;
    my $nav = $m.mode eq 'nav';
    my $br = $nav ?? 'bold+now' !! 'dim';
    my $here = flow-here($m);
    my $room = (($bottom - $top) - %l<pile>) max 1;          # rows the pile can have
    my $lens-row = (%l<at>{$here} // (-1, 0))[0];
    my $skip = $lens-row >= %l<pile> ?? (($lens-row - %l<pile>) - $room + 1) max 0 !! 0;
    my $last = %l<pile> + $skip + $room - 1;
    my sub on-screen(Int $r --> Int) { $r < %l<pile> ?? $top + $r !! $r > $last || $r < %l<pile> + $skip ?? -1 !! $top + $r - $skip }
    my sub lens(Int $y, Int $x, Int $wide = 1) { $cv.put($y, $x - 1, '❮', $br); $cv.put($y, $x + $wide, '❯', $br) }
    for %l<items>.list -> %i {
        my $y = on-screen(%i<r>);
        next if $y < 0 || $y >= $bottom;
        my $x = $left + %i<c>;
        given %i<kind> {
            when 'label' { $cv.put($y, $x, %i<text>, %i<style>) }
            when 'text'  { $cv.put($y, $x, %i<text>, %i<style>, :max($left + $w - $x)) }
            when 'agent' {
                my $who = $m.crew.first({ .name eq %i<name> });
                my $hue = $who.accent eq 'wait' ?? 'now' !! $who.accent;
                my $on = $here eq "agent:{%i<name>}";
                my $quiet = $m.only ne '' && $m.only ne %i<name>;
                $cv.put($y, $x, '■', $quiet ?? 'dim' !! $on ?? "bold+$hue" !! $hue);
                # the lens closes about the agent, its mark and its name
                lens($y, $x, 2 + %i<name>.chars) if $on;
                my $k = $cv.put($y, $x + 2, %i<name>, $quiet ?? 'dim' !! ($on || ($sc.defined && $sc.name eq %i<name> && $here eq $sc.id) ?? 'bold+' !! '') ~ $hue);
                $cv.put($y, $k + 2, %i<count>, 'dim') if %i<count>;
            }
            when 'harness' {
                # a harness's name stays on the screen, busy or not; the lens closes about it
                my $on = $here eq "harness:{%i<name>}";
                my $mine = $sc.defined && $here eq $sc.id && %i<runs>.first({ .id eq $sc.id }).defined;
                $cv.put($y, $x, %i<name>, $on || $mine ?? 'bold' !! %i<runs> ?? '' !! 'dim');
                lens($y, $x, %i<name>.chars) if $on;
            }
            when 'run' {
                my $c = %i<run>;
                my ($mark, $tone, $zone) = track-mark($c, $m.tick, :answered(%zone{$c.id} eq 'done'));
                # a run wears its agent's colour, at work and done; the
                # shape says its state, and what waits on the person, what
                # waits its turn and what did not happen keep their own tones
                my $hue = $tone eq 'bad' || $mark eq '◧' || $zone eq 'next' ?? $tone !! ($c.accent eq 'wait' ?? 'now' !! $c.accent);
                my $on = $here eq $c.id;
                $cv.put($y, $x, $mark, $on ?? 'bold+' ~ (lens-light($c, $m.clock) || $hue) !! $hue);
                lens($y, $x) if $on;
            }
        }
    }
    # the pile's window, counted where it is cut
    $cv.put($top + %l<pile> + 1, $left, "↑ {$skip * %l<per>}", 'dim') if $skip && $room > 1;
    my $below = (%l<done>.elems - ($skip + $room) * %l<per>) max 0;
    $cv.put($top + %l<pile> + $room - 1, $left, "↓ $below", 'dim') if $below && $room > 1;
    $cv.put($top + %l<pile>, $left + 5, " · {$m.only}", 'dim') if $m.only ne '';
}

#| What this is, said quietly at the right of the header, where 123 says
#| its own line.
constant STRAPLINE is export = 'Ready. Set. Do.';

constant PANEL-FROM is export = 140;
constant PANEL-WIDTH is export = 26;

#| The panel at the right of a large screen: the key to the shapes, with
#| the cursor's own picked out; what can be done to the job under the
#| cursor, by its state; and how to move.  Keys while the arrows are on
#| the lines, the same things as words at the prompt.
sub draw-panel(Canvas $cv, Model $m, Int $top, Int $bottom, Int $at, Int $width) {
    for $top ..^ $bottom -> $r { $cv.put($r, $at, '│', 'rule') }
    my $left = $at + 2;
    my $max = $width - 2;
    my $row = $top;
    my $sc = $m.selected;
    my $nav = $m.mode eq 'nav';
    my sub head(Str $t) { $cv.put($row++, $left, $t, 'dim') if $row < $bottom }
    # a section's words begin in one column, past its widest key
    my sub lines(@pairs, Str $ks, Str $ts, :&on) {
        my $in = @pairs.map(*[0].chars).max + 2;
        for @pairs -> ($k, $t) {
            last if $row >= $bottom;
            my $lit = &on.defined && on($k);
            $cv.put($row, $left, $k, $lit ?? 'bold' !! $ks);
            $cv.put($row++, $left + $in, fit($t, $max - $in), $lit ?? '' !! $ts);
        }
    }
    my $mine = $sc.defined ?? track-mark($sc, 0, :answered($m.zones{$sc.id} eq 'done'))[0] !! '';
    head('SHAPES');
    lines(TRACK-LEGEND.split('  ').map({ .split(' ', 2).List }).List, 'dim', 'dim', :on({ $_ eq $mine }));
    $row++;
    # what can be done to the job is the 3 2 1 over the prompt; here, how to move
    head('KEYS');
    my @move = $nav && $m.layout eq 'flow'
        ?? (('3 2 1', 'choose'), ('Enter', 'the first'), ('←→↑↓', 'within a part'), ('Tab', 'the next part'), ('↓', 'say something'), ('e', 'the receipt'), ('t', 'another view'))
        !! $nav
        ?? $m.zoom ?? (('3 2 1', 'choose'), ('Enter', 'the first'), ('←→', 'its other jobs'), ('↓', 'say something'), ('Esc', 'every line'))
                   !! (('3 2 1', 'choose'), ('Enter', 'the first'), ('←→', 'another job'), ('↑↓', 'another agent'), ('↓', 'say something'), ('Tab', 'what waits on you'), ('e', 'evidence'), ('t', 'table'))
        !! $m.mode eq 'choice' ?? (('↑↓', 'choice'), ('Enter', 'do it'), ('Esc', 'back'))
        !! (('Enter', 'send'), ('↑', 'the 3 2 1'), ('←→', 'another job'), ('Esc', 'the lines'));
    lines(@move, '', 'dim');
}

#| The deck: a table of runs, never more than a third of the screen, then
#| who the selected run is.  Returns the next free row.
sub draw-deck(Canvas $cv, Model $m, @crew, Int $top, Int $rows, Int $cols, Str $empty --> Int) {
    my $row = $top;
    my $deck-max = (($rows div 3) - 1) max 3;
    my $wide = $cols >= 110;
    # run, crew, harness, mission, state, met, last, tools, cost
    my @w = $wide ?? (6, 8, 13, 0, 30, 9, 6, 6, 9) !! (5, 7, 0, 0, 18, 6, 5, 0, 0);
    my $spare = $cols - 2 - @w.sum - 1;
    # the mission gets up to 44 columns; anything more goes to the state
    @w[3] = $spare min 44;
    @w[4] += $spare - @w[3];
    if $wide {
        $cv.put($row, 2, pad('RUN', @w[0]) ~ pad('CREW', @w[1]) ~ pad('HARNESS', @w[2]) ~ pad('MISSION', @w[3]) ~ pad('STATE', @w[4]) ~
            pad('MET', @w[5]) ~ pad('LAST', @w[6]) ~ pad('TOOLS', @w[7]) ~ 'COST', 'dim');
        $row++;
        $deck-max--;
    }
    my $first = 0;
    $first = $m.sel - $deck-max + 2 if $m.sel >= $deck-max - 1 && @crew > $deck-max;
    $first = 0 if $first < 0;
    my $shown = 0;
    for @crew.kv -> $i, $cr {
        next if $i < $first;
        if $shown == $deck-max - 1 && @crew - $i > 1 {
            my $rest = @crew - $i;
            $cv.put($row, 2, "and $rest more  ↑↓ to see them", 'dim');
            $row++;
            last;
        }
        my ($mark, $word, $tone) = crew-line($cr, $m.tick, :narrow(!$wide));
        my $sel = $i == $m.sel;
        $word ~= " · {$cr.unread} new" if !$sel && $cr.unread;
        my $c = $cv.put($row, 2, pad($cr.short, @w[0]), $sel ?? 'bold' !! '');
        # the agent first; the harness it runs on beside it, quieter
        $c = $cv.put($row, $c, pad($cr.name, @w[1] - 1) ~ ' ', ($sel ?? 'bold+' !! '') ~ $cr.accent);
        if $wide {
            $cv.put($row, $c, fit($cr.tag, @w[2] - 1), 'dim');
            $c += @w[2];
        }
        # a unit of an orchestration hangs under its plan
        my $branch = do with $cr.orchestration { .<unit> eq 'plan' ?? '' !! (@crew[$i + 1].defined && @crew[$i + 1].group eq $cr.group ?? '├ ' !! '└ ') } // '';
        $c = $cv.put($row, $c, $branch, 'dim') if $branch ne '';
        $c = $cv.put($row, $c, pad($cr.request, @w[3] - 1 - text-width($branch)) ~ ' ', $sel ?? 'bold' !! '');
        # the lens: 321's brackets about the run's own mark, in the cells
        # either side of it, kept whether it is there or not
        my $sc = $cv.put($row, $c, $mark ~ ' ', $sel ?? 'bold+' ~ (lens-light($cr, $m.clock) || $tone) !! $tone);
        if $sel { $cv.put($row, $c - 1, '❮', $m.mode eq 'nav' ?? 'bold+now' !! 'dim'); $cv.put($row, $c + 1, '❯', $m.mode eq 'nav' ?? 'bold+now' !! 'dim') }
        $cv.put($row, $sc, fit($word, @w[4] - 3), $tone eq 'ok' | 'now' ?? '' !! $tone);
        $c += @w[4];
        $c = $cv.put($row, $c, pad(met($cr), @w[5]), 'dim');
        $c = $cv.put($row, $c, pad(ago($cr.state.last-at), @w[6]), 'dim');
        if $wide {
            $c = $cv.put($row, $c, pad($cr.state.tools.Str, @w[7]), 'dim');
            $cv.put($row, $c, $cr.state.cost-text, 'dim');
        }
        $row++;
        $shown++;
    }
    unless @crew {
        $cv.put($row, 2, $empty, 'dim');
        $row++;
    }
    $cv.put($row, 0, '─' x $cols, $m.mode eq 'nav' ?? 'now' !! 'rule');
    $row++;
    my $sc = $m.selected;
    if $sc.defined {
        my $c = $cv.put($row, 1, $sc.display, 'bold+' ~ $sc.accent);
        $c = $cv.put($row, $c, ", {$sc.byline}") if $sc.byline ne '';
        my $right = "{$sc.short}{$sc.harness ne '' ?? ' · on ' ~ harness-name($sc.harness) !! ''} · {$sc.state.attempts > 1 ?? "attempt {$sc.state.attempts} · " !! ''}{$sc.origin ne '' ?? "from {$sc.origin} · " !! ''}{($sc.run<workspace> // '') || 'no workspace'}";
        $cv.put($row, ($c + 4) max ($cols - text-width($right) - 1), $right, 'dim', :max($cols - $c - 5));
    }
    $row + 1;
}

#| The crew as a rail: two rows a run, its state then its request.
sub draw-rail(Canvas $cv, Model $m, @crew, Int $top, Int $bottom, Int $w, Str $empty) {
    my $fits = ($bottom - $top) div 2;
    my $first = $m.sel >= $fits ?? $m.sel - $fits + 1 !! 0;
    my $r = $top;
    for @crew.kv -> $i, $cr {
        next if $i < $first;
        if $r + 1 >= $bottom { $cv.put($bottom - 1, 2, "and {@crew - $i} more  ↑↓", 'dim'); last }
        my $sel = $i == $m.sel;
        my ($mark, $word, $tone) = crew-line($cr, $m.tick, :narrow);
        $word ~= " · {$cr.unread} new" if !$sel && $cr.unread;
        my $c = $cv.put($r, 2, "{$cr.short} ", $sel ?? 'bold' !! '');
        $c = $cv.put($r, $c, pad($cr.name, 7) ~ ' ', ($sel ?? 'bold+' !! '') ~ $cr.accent);
        if $sel { $cv.put($r, $c - 1, '❮', $m.mode eq 'nav' ?? 'bold+now' !! 'dim'); $cv.put($r, $c + 1, '❯', $m.mode eq 'nav' ?? 'bold+now' !! 'dim') }
        $c = $cv.put($r, $c, $mark, $sel ?? 'bold+' ~ (lens-light($cr, $m.clock) || $tone) !! $tone);
        $c = $cv.put($r, $c, '  ');
        $cv.put($r, $c, fit($word, $w - $c - 1), $tone eq 'ok' | 'now' ?? 'dim' !! $tone);
        $cv.put($r + 1, 6, fit(($cr.tag ne '' ?? "{$cr.tag} · " !! '') ~ ($cr.origin ne '' ?? "from {$cr.origin} · " !! '') ~ $cr.request, $w - 7), 'dim');
        $r += 2;
    }
    unless @crew { $cv.put($top + 1, 2, $_, 'dim', :max($w - 3)) for wrap($empty, $w - 3)[0] }
}

#| A run's evidence, each row from a file or the kernel, with its source
#| where the words alone would overclaim.
sub evidence-rows(Crew $c --> List) is export {
    my $s = $c.state;
    my %h = $c.rd.host;
    my $hb = $c.heartbeat-age;
    my @r;
    @r.push(['phase', $c.phase ~ ($c.outcome ne '' ?? ", {$c.outcome}" !! ''), '']);
    my $h = $c.harness;
    @r.push(['harness', $h ne '' ?? harness-name($h) ~ ($s.harness eq '' ?? ', asked for' !! '') !! 'not chosen yet', '']);
    with known-registry().get($h) -> $a {
        my %ab = abilities($a);
        @r.push(['cannot', %ab<cannot>.join(', '), 'wait']) if %ab<cannot>;
    }
    my $held = held-words($c.rd.receipt);
    @r.push(['held to', $held ~ ', by policy', '']) if $held ne '';
    @r.push(['ran on', $s.ran-on ~ ($s.profile ne '' ?? " ({$s.profile})" !! ''), '']) if $s.ran-on ne '';
    @r.push(['attempts', $s.attempts.Str, '']);
    @r.push(['tools', many-of($s.tools, 'call'), '']);
    @r.push(['cost', $s.cost-reported ?? "{$s.cost-text}, as the harness reported it" !! 'none reported yet', '']);
    @r.push(['tokens', $s.tokens-text ne '' ?? $s.tokens-text !! 'not reported', $s.tokens-text ne '' ?? '' !! 'dim']);
    # what the run was started knowing, and what has been said of it since
    my %ap = runs-applied($c.rd.dir.parent.parent){$c.id} // {};
    @r.push(['place', %ap<place>, '']) if (%ap<place> // '') ne '';
    @r.push(['lessons', @(%ap<lessons> // []).join(', ') ~ ', given as advice', '']) if @(%ap<lessons> // []);
    if $c.phase eq 'ended' {
        my %oc = run-outcomes($c.rd.dir.parent.parent){$c.id} // {};
        @r.push(['outcome', (%oc<outcome> // '') ne '' ?? "{%oc<outcome>}, said by {%oc<by> // '?'}" !! 'not yet said: 321 outcome ' ~ $c.short ~ ' accepted', (%oc<outcome> // '') ne '' ?? '' !! 'dim']);
    }
    @r.push(['host', %h<pid> ?? "pid {%h<pid>}" ~ ($hb >= 0 ?? ", heartbeat {$hb}s ago" !! '') !! 'not started yet',
             $hb > HEARTBEAT-STALE && $c.active ?? 'wait' !! '']);
    my $u = $c.status<usage>;
    if $u ~~ Associative && $c.active {
        my $n = ($u<processes> // 0).Int;
        @r.push(['below it', "$n process{$n == 1 ?? '' !! 'es'}", '']);
        @r.push(['cpu, mem', sprintf('%.1fs, %d MB', ($u<cpuSeconds> // 0).Num, (($u<rssBytes> // 0) / 1_048_576).Int), '']);
    }
    @r.push(['workspace', ($c.run<workspace> // '') || 'none', '']);
    # where the work came from: the issuer's own references, or this machine
    @r.push(['from', $c.origin ne '' ?? $c.origin !! 'started here' ~ ((($c.run<launchedBy> // {})<via> // '') eq 'mission-control' ?? ', in Mission Control' !! ''), '']);
    # iz4's last word on that workspace, in its own words, as the status line shows it
    with iz4-last-line(($c.run<workspace> // '') ~~ Str ?? ($c.run<workspace> // '') !! '') -> $iz4 {
        @r.push(['iz4', $iz4.subst(/^ \S+ ' IZ4: '/, ''), $iz4.starts-with('◈') ?? 'ok' !! $iz4.starts-with('✗') ?? 'bad' !! 'wait']) if $iz4 ne '';
    }
    my $ctl = control-note($c) || $s.open-control;
    @r.push(['control', $ctl || 'none open', $ctl.contains('unconfirmed') ?? 'wait' !! '']);
    @r.push(['receipt', $c.rd.receipt-file.e ?? 'written by the runtime' !! $c.rd.ended-file.e ?? 'none; ended.json has the basis' !! 'not yet', '']);
    @r.push(['log', many-of($c.total, 'line') ~ ($s.dropped ?? ", {$s.dropped} only in events.jsonl" !! ''), '']);
    @r.List;
}

sub draw-evidence(Canvas $cv, Crew $c, Int $top, Int $bottom, Int $left, Int $w) {
    $cv.put($top, $left, 'EVIDENCE', 'dim');
    my $r = $top + 1;
    for evidence-rows($c) -> @e {
        last if $r >= $bottom;
        $cv.put($r, $left, pad(@e[0], 10), 'dim');
        $cv.put($r, $left + 10, fit(@e[1], $w - 10), @e[2]);
        $r++;
    }
}

#| The selected run's conversation in a box, following the newest line
#| unless the person scrolled up, or a find asked for a line.
sub draw-comms(Canvas $cv, Crew $sc, Int $top, Int $bottom, Int $left, Int $width, Bool :$narrow = False) {
    my $rows = $bottom - $top;
    return if $rows <= 0;
    my @starts;
    my @lines = comms-lines($sc, $width, :$narrow, :@starts);
    my $total = @lines.elems;
    with $sc.find-at -> $i {
        $sc.scroll = ($total - (@starts[$i] // 0) - ($rows div 2)) max 0;
        $sc.find-at = Int;
    }
    $sc.scroll-max = ($total - $rows) max 0;
    my $scroll = $sc.scroll min ($total - $rows max 0);
    $sc.scroll = $scroll;
    my $end = $total - $scroll;
    my $start = ($end - $rows) max 0;
    # what is said fills its space from the bottom, as 123's talk does:
    # the newest stands just over the choices, and spare rows are above
    my $pad = ($rows - ($end - $start)) max 0;
    my $r = $top + $pad;
    for @lines[$start ..^ $end] -> @l {
        my $c = $left;
        for @l -> ($text, $style) { $c = $cv.put($r, $c, $text, $style, :max(($left + $width - $c) max 0)) }
        $r++;
    }
    with $sc.hit -> $abs {
        my $h = $abs - $sc.state.dropped;
        if $h >= 0 && @starts[$h].defined {
            for @starts[$h] ..^ (@starts[$h + 1] // $total) -> $l {
                $cv.tint($top + $pad + $l - $start, $left, $left + $width, 'sel') if $start <= $l < $end;
            }
        }
    }
    if $scroll > 0 { $cv.put($bottom - 1, $left + $width - 21, pad("▼ {$scroll} more below", 21), 'dim') }
    else { $sc.seen = $sc.total }
}

#| The most rows the input area takes: it grows with what is typed, up
#| to eight rows or a third of the screen, then scrolls with the cursor.
sub input-max(Int $rows --> Int) is export { (($rows div 3) min 8) max 1 }

#| What is typed, laid out in rows $w wide: broken where a row is full
#| and where the person broke it (Alt-Enter).  Returns the rows shown
#| (at most $max, the ones around the cursor), and the cursor's row and
#| column among them.
sub input-layout(Str $text, Int $cursor, Int $w, Int $max --> Hash) is export {
    my $width = $w max 1;
    my @lines = '';
    my $col = 0;
    my ($cr, $cc) = (0, 0);
    my $i = 0;
    for $text.comb -> $ch {
        if $i == $cursor { ($cr, $cc) = (@lines.end, $col) }
        $i++;
        if $ch eq "\n" { @lines.push(''); $col = 0; next }
        my $cw = text-width($ch);
        if $col + $cw > $width { @lines.push(''); $col = 0 }
        @lines[*-1] ~= $ch;
        $col += $cw;
    }
    if $cursor >= $i { ($cr, $cc) = (@lines.end, $col) }
    # a cursor past a full row waits at the start of the next
    if $cc >= $width && $cr == @lines.end { @lines.push(''); $cr++; $cc = 0 }
    my $top = @lines > $max ?? (($cr - $max + 1) max 0) min (@lines - $max) !! 0;
    %( lines => @lines[$top ..^ (($top + $max) min @lines.elems)].List, row => $cr - $top, col => $cc, above => $top, total => @lines.elems );
}

#| The input area for this frame: its width, its rows and the cursor.
sub input-area(Model $m, Int $rows, Int $cols --> Hash) is export {
    my ($prompt) = prompt-and-hint($m, $cols);
    my $pc = ($prompt eq FIELD ?? field-col($rows, $cols) !! prompt-col($rows, $cols)) + text-width($prompt) + 1;
    my $t = $m.mode eq 'input' | 'find' ?? $m.input !! '';
    my %l = input-layout($t, $m.cursor, $cols - $pc - 1, $m.mode eq 'input' ?? input-max($rows) !! 1);
    %( |%l, left => $pc, height => %l<lines>.elems );
}

#| Where the cursor goes: in the typed text, on whichever row it is.
sub cursor-at(Model $m, Int $rows, Int $cols --> List) is export {
    return (-1, 0) unless $m.mode eq 'input' | 'find';
    my %a = input-area($m, $rows, $cols);
    ($rows - 1 - (is-strip($rows, $cols) ?? 0 !! 1) - %a<height> + %a<row>, (%a<left> + %a<col>) min ($cols - 1));
}

#| The field's word in its lens.
constant FIELD is export = '❮DO❯';

#| The column the field's lens begins in: the lit choice's '❮' stands there too.
sub field-col(Int $rows, Int $cols --> Int) { (prompt-col($rows, $cols) - 1) max 0 }

sub prompt-and-hint(Model $m, Int $cols --> List) {
    my $sc = $m.selected;
    my $narrow = $cols < 100;
    my $lines = $m.layout eq 'lines';
    # the footer is the keys that matter here, each in brackets with its
    # word, as 123 writes them
    my sub keys(*@k) { @k.join('   ') }
    given $m.mode {
        when 'confirm' { return ($m.confirm[0], '[y] yes   any other key cancels') }
        when 'find' { return ('find ❯', "words in {$sc.defined ?? $sc.name ~ ' ' ~ $sc.short !! 'this run'}'s conversation   [enter] older match   [esc] back") }
    }
    # the field, as 123 draws it: its word in the lens, in the column of
    # the 3 2 1's numbers; who the words go to is the run the lens is on
    my $to = FIELD;
    given $m.mode {
        when 'nav' {
            # about three, with their verbs, as 123 has it; the rest are
            # under [h] and /help
            # in the flow, what the lens is on says what can be done
            if $m.layout eq 'terrain' {
                return ($to, keys('[↑↓] steps', '[enter] why each was taken', '[o] its report', '[t] next view', '[h] more'));
            }
            if $m.layout eq 'flow' && !$m.zoom {
                return ($to, keys('[←→↑↓] move', '[enter] ' ~ ($m.only ne '' ?? 'every agent' !! 'only its runs'), '[tab] next part', '[h] more')) if $m.on-agent ne '';
                return ($to, keys('[←→↑↓] move', '[tab] next part', '[h] more')) if $m.on-harness ne '';
                return ($to, keys('[←→↑↓] move', '[3 2 1] choose', '[e] ' ~ ($m.evidence ?? 'conversation' !! 'receipt'), '[↓] say', '[h] more'));
            }
            my @k = $m.zoom ?? '[esc] every line' !! $lines ?? '[←→↑] move' !! '[↑↓] move';
            @k.append: '[3 2 1] choose', '[↓] say', '[h] more';
            return ($to, keys(@k));
        }
        when 'choice' { return ($to, keys('[↑↓] choice', '[enter] do it', '[esc] back')) }
    }
    my $slash = slash-hint($m);
    return ($to, $slash) if $slash ne '';
    ($to, keys('[enter] send', '[↑] choose', '[esc] back', '/ a word'));
}

#| A run's conversation as screen lines: each a list of [text, style].
#| :@starts receives the first screen line of each conversation line.
sub comms-lines(Crew $c, Int $w, Bool :$narrow = False, :@starts --> List) is export {
    my @out;
    my $time-w = 7;
    my $who-w = ($c.name.chars + 1) max 4;
    if $c.state.dropped {
        @out.push([[' ' x $time-w, ''], [fit("· {$c.state.dropped} earlier lines are in {$c.rd.events-file}", $w - $time-w), 'dim']]);
    }
    for $c.state.lines -> $l {
        @starts.push(@out.elems);
        my $t = hhmm($l.at);
        my $mark = $l.mark;
        given $l.who {
            when 'tool' | 'note' {
                my $text = "· {$l.text}";
                my $room = $w - $time-w - $who-w - (text-width($mark) + 2);
                my @wr = wrap($text, $room max 10);
                for @wr.kv -> $i, $part {
                    my @row = [' ' ~ pad($i ?? '' !! $t, $time-w - 1), 'dim'], [' ' x $who-w, ''], [pad($part, $room), $l.tone eq '' ?? 'dim' !! $l.tone];
                    @row.push([' ' ~ $mark, $l.tone || 'dim']) if $i == 0 && $mark ne '';
                    @out.push(@row);
                }
            }
            when 'end' {
                for wrap($l.text, $w - $time-w - 3).kv -> $i, $part {
                    @out.push([[' ' ~ pad($i ?? '' !! $t, $time-w - 1), 'dim'], [($i ?? '  ' !! (crew-line($c, 0)[0] ~ ' ')), $l.tone], [$part, "bold+{$l.tone}"]]);
                }
            }
            default {
                my $who = $l.who eq 'you' ?? 'you' !! $c.name;
                my $room = $w - $time-w - $who-w - ($mark ne '' ?? text-width($mark) + 2 !! 0);
                my @wr = wrap($l.text, $room max 10);
                for @wr.kv -> $i, $part {
                    my @row = [' ' ~ pad($i ?? '' !! $t, $time-w - 1), 'dim'], [pad($i ?? '' !! $who, $who-w), $l.who eq 'you' ?? 'bold' !! 'bold+' ~ $c.accent];
                    if $mark ne '' && $i == 0 { @row.push([pad($part, $room), '']); @row.push(['  ' ~ $mark, $l.tone || 'dim']) }
                    else { @row.push([$part, '']) }
                    @out.push(@row);
                }
            }
        }
    }
    # what this screen sent and the host has not yet delivered, echoed at
    # once, and called unconfirmed when no answer comes
    for $c.sent.kv -> $id, @v {
        next unless @v[0] eq 'steer' && !$c.state.controls{$id};
        my $late = now.Num - @v[1] > ACK-TIMEOUT;
        my $mark = $late ?? '… unconfirmed' !! '· sending';
        my $room = $w - $time-w - $who-w - text-width($mark) - 2;
        @out.push([[' ' x $time-w, ''], [pad('you', $who-w), 'bold'], [pad(fit((@v[2] // '').subst("\n", ' ', :g), $room), $room), ''], ['  ' ~ $mark, $late ?? 'wait' !! 'dim']]);
    }
    # a run that ended without a word from its log still says how it ended
    if !$c.state.lines.first(*.who eq 'end') && $c.phase eq 'ended' | 'lost' {
        my ($mark, $word, $tone) = crew-line($c, 0);
        @out.push([[' ' x $time-w, ''], ["$mark $word", "bold+$tone"]]);
    }
    @out.List;
}

# ------------------------------------------------------------ actions

#| The 3 2 1 for the run under the cursor: at most three things, the
#| first the likeliest.  Each is a word run as if typed at the prompt
#| (word), words begun at the prompt for the person to finish (type), or
#| something that only shows (act).  What a word sends is as careful as
#| when it is typed: a stop or a run again still asks first.
sub choices-for(Model $m --> List) is export {
    if $m.layout eq 'flow' && $m.on-agent ne '' {
        my $who = $m.crew.first({ .name eq $m.on-agent });
        my $n = $who.defined ?? $who.display !! $m.on-agent;
        return (
            $m.only eq $m.on-agent ?? %( label => "Every agent's runs", act => 'all' ) !! %( label => "Only {$n}'s runs", act => 'only' ),
            %( label => "Start $n on something", type => "/start {$m.on-agent.lc} " ),
        ).List;
    }
    my $c = $m.selected;
    return (%( label => 'Start an agent on something', type => '/start ' ),).List unless $c.defined;
    my $n = $c.display;
    my $watch = $m.zoom ?? %( label => 'Back to every line', act => 'unzoom' )
                        !! %( label => "Watch $n alone", act => 'zoom' );
    my $look  = $m.evidence ?? %( label => 'Put the evidence away', act => 'evidence' )
                            !! %( label => 'See the evidence', act => 'evidence' );
    my $stop  = %( label => 'Stop it', word => '/stop' );
    my $again = %( label => 'Run it again', word => '/restart' );
    my $force = %( label => 'Force stop it', act => 'force' );
    my $new   = %( label => "Start $n on something new", type => "/start {$c.name.lc} " );
    my $forced = $c.phase eq 'lost' || $c.live<unswept> || control-note($c).contains('unconfirmed')
        || ($c.phase eq 'stopping' && ($c.live<phase> // '') ne 'ended');
    my @a = do given $c.phase {
        when 'running'  { $watch, %( label => 'Hold it', word => '/hold' ), $stop }
        when 'held'     { %( label => 'Carry on', word => '/resume' ), $stop, $watch }
        when 'queued'   { %( label => 'Start it now', word => '/resume' ), $stop, $watch }
        when 'starting' { $watch, $stop, $look }
        when 'stopping' { $forced ?? ($force, $watch, $look) !! ($watch, $look, $new) }
        when 'lost'     { $again, $look, $force }
        default {
            given $c.outcome {
                when 'blocked' {
                    # it said what it needs: a person may run it again with that, and nothing else
                    my %a = $c.asks;
                    if %a<grant> || %a<skill> {
                        my @more = (|@(%a<grant>), |@(%a<skill>));
                        my $word = '/restart' ~ @(%a<grant>).map({ " --grant $_" }).join ~ @(%a<skill>).map({ " --skill $_" }).join;
                        %( label => "Run it again with {@more.join(', ')}", word => $word ), %( label => "Answer $n", type => '' ), $look
                    }
                    else { %( label => "Answer $n", type => '' ), $look, $again }
                }
                when 'done' | 'no_change' { $look, %( label => "Ask $n for more", type => '' ), $again }
                when 'stopped'            { $again, $look, $new }
                default                   { $again, $look, ($forced ?? $force !! $new) }
            }
        }
    };
    # a control nobody acknowledged: the way out leads
    @a = ($force, |@a).head(3) if $forced && !@a.first({ (.<act> // '') eq 'force' });
    @a.head(3).List;
}

#| Do one of the 3 2 1.  Returns False when there is no such choice.
sub do-choice(Model $m, Int $n --> Bool) is export {
    my %c = choices-for($m)[$n - 1] // return False;
    my $c = $m.selected;
    my $back = $m.mode eq 'nav' ?? 'nav' !! 'input';
    $m.lit = 0;
    .note("choice $n: {%c<label>}") with $m.log;
    with %c<type> {
        $m.mode = 'input';
        $m.input = $_; $m.cursor = $_.chars;
        $m.tell($_ eq '' ?? "say it to {$c.display}; Enter sends" !! 'say what it should do; Enter starts it');
        return True;
    }
    $m.mode = $back;
    with %c<word> { run-line($m, $_); return True }
    given %c<act> {
        when 'zoom'     { $m.zoom = True; $m.tell("{$c.name} {$c.short} alone   Esc for every line") }
        when 'unzoom'   { $m.zoom = False }
        when 'evidence' { show-evidence($m) }
        when 'force'    { do-action($m, 'force') }
        when 'only'     { $m.only = $m.on-agent; flow-go($m, "agent:{$m.on-agent}"); $m.tell("{$m.only}'s runs alone   [esc] every agent's") }
        when 'all'      { $m.only = ''; flow-go($m, "agent:{$m.on-agent}"); $m.tell("every agent's runs") }
    }
    True;
}

sub actions-for(Model $m --> List) is export {
    my $c = $m.selected;
    my @a;
    if $c.defined {
        given $c.phase {
            when 'running' {
                @a.push(%( key => 'hold', label => 'Hold', what => 'ends the current step now and waits; Resume continues the conversation' ));
                @a.push(%( key => 'stop', label => 'Stop', what => "ends this run; the others keep running" ));
            }
            when 'held' {
                @a.push(%( key => 'resume', label => 'Resume', what => 'continues the conversation where it was held' ));
                @a.push(%( key => 'stop', label => 'Stop', what => 'ends this run; the others keep running' ));
            }
            when 'queued' {
                @a.push(%( key => 'go', label => 'Go now', what => 'starts it now, ahead of its turn' ));
                @a.push(%( key => 'stop', label => 'Stop', what => 'ends it before it starts; nothing will have run' ));
            }
            when 'stopping' | 'starting' {
                @a.push(%( key => 'stop', label => 'Stop', what => 'ends this run; the others keep running' ));
            }
        }
        if $c.phase eq 'ended' | 'lost' {
            @a.push(%( key => 'restart', label => 'Run again', what => 'a new run of this request, with its own budget; this one stays as it ended' ));
        }
        if $c.phase eq 'lost' || $c.live<unswept> || control-note($c).contains('unconfirmed') || ($c.phase eq 'stopping' && ($c.live<phase> // '') ne 'ended') {
            @a.push(%( key => 'force', label => 'Force stop', what => 'stops its host and everything below it, checked by process identity' ));
        }
    }
    @a.push(%( key => 'new', label => 'New run', what => 'start an agent on something; it keeps going when you leave' ));
    my $next = %( all => 'active', active => 'needs', needs => 'all' ){$m.filter};
    @a.push(%( key => 'view', label => "Show {filter-word($next)}", what => "the deck shows {filter-word($m.filter)} now" ));
    @a.push(%( key => 'follow', label => 'Follow live', what => 'scroll to the newest line and stay there' )) if $c.defined;
    @a.push(%( key => 'quit', label => 'Leave', what => 'close Mission Control; every run keeps going' ));
    @a.List;
}

#| The same thing said at the shell, for a person learning the words:
#| 'CLI: 321 stop K3F'.  Only for what the shell takes word for word
#| (Do321::RunWords); DO_321_HINTS=0 leaves it out.
sub cli-hint(Str $verb, Crew $c, Str $rest = '' --> Str) is export {
    return '' if (%*ENV<DO_321_HINTS> // '1') eq '0';
    my $w = run-word($verb);
    return '' if !$w.defined || $w.screen-only;
    " · CLI: 321 $verb {$c.short}" ~ ($rest ne '' ?? " $rest" !! '');
}

sub send-control(Model $m, Str $kind) {
    my $c = $m.selected // return;
    my $id = try send-directive($c.rd, $kind, :reason("$kind from Mission Control"), :client('mission-control'));
    if $! { $m.tell("not sent: {$!.message}"); return }
    $c.sent{$id} = [$kind, now.Num, ''];
    $m.tell("{$kind} requested for {$c.name} {$c.short}" ~ cli-hint($kind, $c));
}

sub do-action(Model $m, Str $key) is export {
    my $c = $m.selected;
    given $key {
        when 'hold'   { send-control($m, 'hold') if $c.defined && $c.phase eq 'running' }
        when 'go'     { send-control($m, 'resume') if $c.defined && $c.phase eq 'queued' }
        when 'resume' { send-control($m, 'resume') if $c.defined && $c.phase eq 'held' }
        when 'stop' {
            return unless $c.defined && $c.active;
            my @others = $m.crew.grep({ .active && .id ne $c.id }).map({ "{.name} {.short}" });
            my $rest = @others ?? " {@others.head(3).join(', ')}{@others > 3 ?? ' and others' !! ''} keep{@others == 1 ?? 's' !! ''} running." !! '';
            $m.confirm = ["Stop {$c.name} {$c.short}?$rest", 'stop-now'];
            $m.mode = 'confirm';
        }
        when 'force' {
            return unless $c.defined;
            $m.confirm = ["Force stop {$c.name} {$c.short}? Its processes are killed, checked by identity.", 'force-now'];
            $m.mode = 'confirm';
        }
        when 'stop-now'  { send-control($m, 'stop') }
        when 'force-now' {
            my $rd = $c.rd;
            $m.tell("force stop of {$c.name} {$c.short} in progress");
            start { my %f = force-stop($rd); $m.tell(%f<done> ?? "force stopped {$c.short}: {+@(%f<signalled> // [])} processes signalled" !! "not needed: {%f<why>}") }
        }
        when 'restart' {
            return unless $c.defined;
            with restart-refusal($c.rd) { $m.tell("not now: $_"); return }
            $m.pick-harness = '';
            $m.pick-more = %();
            $m.confirm = [restart-question($c.rd), 'restart-now'];
            $m.mode = 'confirm';
        }
        when 'restart-now' {
            my ($rd, $err) = restart-run($c.rd, :harness($m.pick-harness), grant => @($m.pick-more<grant> // []), skill => @($m.pick-more<skill> // []));
            $m.pick-more = %();
            with $err { $m.tell("not started: $_"); return }
            $m.filter = 'all';
            $m.scan;
            $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
            $m.tell("started {$rd.short}, again of {$c.short}{$m.pick-harness ne '' ?? ' on ' ~ harness-name($m.pick-harness) !! ''}; it has its own budget");
        }
        when 'view' { cycle-filter($m) }
        when 'new'    { $m.mode = 'input'; $m.input = '/start '; $m.cursor = $m.input.chars }
        when 'follow' { .scroll = 0 with $c }
        when 'quit'   { $m.quit = True }
    }
}

#| The same runs as a line an agent, or as a table a run; the cursor
#| stays on the run it was on.
sub set-layout(Model $m, Str $layout) is export {
    my $keep = $m.selected;
    $m.zoom = False;
    $m.on-agent = ''; $m.on-harness = '';
    $m.only = '';
    $m.layout = $layout;
    $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
    $m.tell(do given $layout {
        when 'flow'  { 'the flow: agents, harnesses at work, done   the arrows walk it all' }
        when 'lines' { 'a line for each agent: done, now, next   ←→ through time   ↑↓ between agents   /view flow, /view table' }
        when 'terrain' { 'operations and steps, and the dossier of the step under the lens   [enter] why   [o] its report   /view flow' }
        default      { 'a row for each run   /view flow, /view lines' }
    });
}

#| The evidence for the run under the cursor, shown or put away.  It is
#| detail: there for a person who wants to look, out of the way otherwise.
sub show-evidence(Model $m) is export {
    $m.evidence = !$m.evidence;
    $m.tell($m.evidence ?? 'the evidence for the job under the cursor' !! 'the evidence is put away');
}

sub cycle-filter(Model $m) {
    my $keep = $m.selected;
    $m.filter = %( all => 'active', active => 'needs', needs => 'all' ){$m.filter};
    $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
    $m.tell("showing {filter-word($m.filter)}: {+$m.visible} of {+$m.crew}");
}

#| Bring the next older line that says what was typed into view; past the
#| oldest, start again from the newest.
sub find-next(Model $m) {
    my $c = $m.selected // return;
    my $q = $m.input.trim.lc;
    if $q eq '' { $m.tell('type what to look for'); return }
    my @lines = $c.state.lines;
    my $d = $c.state.dropped;
    my @hits = @lines.grep({ .text.lc.contains($q) }, :k);
    unless @hits { $m.tell("no line of {$c.name} {$c.short} says '{$m.input.trim}'"); return }
    my $from = $c.hit.defined ?? $c.hit - $d !! @lines.elems;
    my @older = @hits.grep(* < $from);
    my $i = @older ?? @older.tail !! @hits.tail;
    $c.hit = $i + $d;
    $c.find-at = $i;
    my $nth = @hits.elems - @hits.first({ $_ == $i }, :k);
    $m.tell("match $nth of {+@hits}, {hhmm(@lines[$i].at)}" ~ (@older ?? '' !! (@hits > 1 && $from <= @hits.head ?? '; back to the newest' !! '')));
}

#| The run a word names: '' is the one you are on; otherwise its id, or
#| the end of it.  A run the filter hides is shown, rather than refused.
sub pick-run(Model $m, Str $ref --> Crew) {
    return $m.selected if $ref eq '';
    my $want = $ref.uc;
    my $c = $m.crew.first({ .id eq $want || .id.ends-with($want) });
    without $c { $m.tell("no run here ends in '$ref'"); return Crew }
    unless $m.visible.first({ .id eq $c.id }) { $m.filter = 'all' }
    $m.sel = $m.visible.first({ .id eq $c.id }, :k) // $m.sel;
    $c;
}

#| Whether a line is a please-fix-this note: the token pft anywhere in
#| it, a word by itself, in either case, as 123 takes it.
sub is-pft(Str $line --> Bool) is export { so $line ~~ /:i [^ | <-alnum>] 'pft' [<-alnum> | $]/ }

#| Where the notes are kept: beside the screen's own log.
sub pft-path(--> IO::Path) is export { tui-log-path().parent.add('pft.log') }

#| Write a please-fix-this note down: what was said, where the person
#| was, the keys that led there and the screen as it stood.  It is the
#| one log that holds what was on screen, because it is asked for, one
#| note at a time; it stays on this machine, readable by its owner.
sub write-pft(Model $m, %note, Int $rows, Int $cols) is export {
    my $file = pft-path();
    my $c = $m.selected;
    my @tail = (try tui-log-path().lines.tail(30)) // ();
    my $cv = render($m, $rows, $cols);
    my $text = (
        '=== pft ' ~ DateTime.now(:timezone(0)).truncated-to('second'),
        'said: ' ~ (%note<words> || '(nothing more)'),
        "where: mode={$m.mode} layout={$m.layout} view={$m.filter}" ~ ($m.zoom ?? ' alone' !! '') ~ ($m.evidence ?? ' evidence' !! '')
            ~ ($c.defined ?? " run={$c.short} agent={$c.name} phase={$c.phase}" ~ ($c.outcome ne '' ?? " outcome={$c.outcome}" !! '') !! ' no run')
            ~ " size={$cols}x$rows",
        'said back before: ' ~ (%note<said> // ''),
        'keys:', |@tail.map({ '  ' ~ $_ }),
        'screen:', |(^$rows).map({ '  |' ~ $cv.line($_) }),
        '', '',
    ).join("\n");
    # a note that could not be written is said so, never claimed noted
    try {
        private-dir($file.parent);
        my $h = open($file, :a); $h.print($text); $h.close; $file.chmod(0o600);
        $m.tell("noted for fixing · {$file}");
        CATCH { default { $m.tell("the note could not be written to {$file}: {.message.lines.head}") } }
    }
}

#| A line from the input: a steer, or a run word said as '/word', the same
#| words '321 <word>' takes at the shell (Do321::RunWords).
sub run-line(Model $m, Str $line) is export {
    # what a person says to a run is theirs: the log keeps the word of a
    # /word and, of anything else, only how long it was
    .note($line.starts-with('/') ?? "line: {$line.words.head}" !! "line: {$line.chars} characters") with $m.log;
    # pft: please fix this.  A note for whoever mends 321, kept on this
    # machine with the screen it was said over.  Nothing is sent: not to
    # the run under the cursor, and nowhere else.
    if is-pft($line) {
        $m.pft.push(%( words => $line.trim.subst(/:i ^ '/'? 'pft' <|w> \s*/, '').trim, said => $m.flash ));
        $m.input = ''; $m.cursor = 0;
        return;
    }
    # a line that begins by naming an agent here is work for that agent
    my $said = $line;
    if $line.trim ~~ /^ '@' (\S+) \s+ \S / && agents-here().first({ .lc eq $0.Str.lc }) -> $name {
        $said = "/start $name " ~ $line.trim.split(/\s+/, 2)[1];
    }
    # a slash command that is not a word of this screen
    if $said.starts-with('/') && !$said.starts-with('//') {
        my $word = $said.substr(1).words.head // '';
        unless run-word($word) {
            $m.commands = all-commands(home => $m.home, run-words => run-words())[0].List unless $m.commands;
            with command-named($m.commands, $word) -> $c { return slash-run($m, $c, $said.trim.substr(1 + $word.chars).trim) }
        }
    }
    my %w = parse-run-line($said);
    with %w<error> { $m.tell($_); return }
    my $clear = { $m.input = ''; $m.cursor = 0 };
    given %w<verb> {
        when 'steer' {
            my $c = $m.selected;
            return $m.tell('no run is selected; /start begins one') unless $c.defined;
            unless $c.phase eq 'running' | 'held' | 'starting' | 'queued' {
                # the run is over, so the words begin the agent's next one:
                # same agent, same workspace, its conversation carried on
                return $m.tell("{$c.name} {$c.short} has been lost; /restart runs its request again") if $c.phase eq 'lost';
                return follow-up($m, $c, %w<words>, $clear);
            }
            my $id = try send-directive($c.rd, 'steer', :text(%w<words>), :client('mission-control'));
            if $! { $m.tell("not sent: {$!.message}"); return }
            $c.sent{$id} = ['steer', now.Num, %w<words>];
            $clear();
            $c.scroll = 0;
            $m.tell(($c.phase eq 'queued' ?? 'kept; it gets your words when its turn comes' !! steer-note($c.harness)) ~ cli-hint('steer', $c, '<words>'));
        }
        when 'start' {
            my $harness = '';
            if %w<harness> ne '' {
                my ($name, $why) = check-harness(%w<harness>);
                with $why { $m.tell($why); return }
                $harness = $name;
            }
            $clear();
            $m.tell("starting {%w<agent>}…");
            my ($rd, $err) = launch-run(%w<agent>, %w<words>, :via('mission-control'), :$harness,
                :workspace(%w<workspace>), :isolate(%w<isolate>));
            with $err { $m.tell("not started: $_"); return }
            $m.filter = 'all'; $m.scan;
            $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
            $m.tell("started {%w<agent>} {$rd.short}; it keeps going when you leave");
        }
        when 'stop' | 'hold' | 'resume' {
            my $c = pick-run($m, %w<run>) // return;
            $clear();
            my $verb = %w<force> ?? 'force' !! $_;
            if $verb eq 'hold' && $c.phase ne 'running' { return $m.tell("{$c.name} {$c.short} is not running; nothing to hold") }
            if $verb eq 'resume' && $c.phase eq 'queued' { return do-action($m, 'go') }
            if $verb eq 'resume' && $c.phase ne 'held' { return $m.tell("{$c.name} {$c.short} is not held") }
            if $verb eq 'stop' && !$c.active { return $m.tell("{$c.name} {$c.short} has already ended") }
            do-action($m, $verb);
        }
        when 'restart' {
            my $c = pick-run($m, %w<run>) // return;
            $clear();
            with restart-refusal($c.rd) { $m.tell("not now: $_"); return }
            my $harness = '';
            if %w<harness> ne '' {
                my ($name, $why) = check-harness(%w<harness>);
                with $why { $m.tell($why); return }
                $harness = $name;
            }
            $m.pick-harness = $harness;
            $m.pick-more = grant => [ |@(%w<grant> // []) ], skill => [ |@(%w<skill> // []) ];
            $m.confirm = [restart-question($c.rd, :$harness, |$m.pick-more), 'restart-now'];
            $m.mode = 'confirm';
        }
        when 'attach' {
            my $c = pick-run($m, %w<run>) // return;
            $clear();
            $m.tell("on {$c.name} {$c.short}");
        }
        when 'find' {
            return $m.tell('no run is selected') unless $m.selected.defined;
            $m.draft = '';
            $m.mode = 'find'; $m.input = %w<words>; $m.cursor = $m.input.chars;
            find-next($m);
        }
        when 'view' {
            $clear();
            if %w<view> eq '' { cycle-filter($m) }
            # mind: what the terrain view was first called, kept so the word still works
            elsif %w<view> eq 'flow' | 'lines' | 'table' | 'terrain' | 'mind' { set-layout($m, %w<view> eq 'mind' ?? 'terrain' !! %w<view>) }
            elsif %w<view> eq 'evidence' { show-evidence($m) }
            else {
                my $keep = $m.selected;
                $m.filter = %w<view>;
                $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
                $m.tell("showing {filter-word($m.filter)}: {+$m.visible} of {+$m.crew}");
            }
        }
        when 'edit' {
            # the words after it are the draft the editor opens on
            $m.input = %w<words>; $m.cursor = $m.input.chars;
            $m.want-editor = True;
        }
        when 'help' { $clear(); $m.help = True; .note('help shown') with $m.log }
        when 'quit' { $m.quit = True }
    }
}

#| Words to an agent whose run has ended: a new run of the same agent in
#| the same workspace, going on from the ended run's receipt, so the
#| agent answers with what it did in mind.  No question first: the words
#| are the person's own, the run has its own budget, and no approval
#| carries over.
sub follow-up(Model $m, Crew $c, Str $words, &clear) {
    my %run = $c.run;
    my $name = %run<agent><name> // '';
    return $m.tell("{$c.name} {$c.short} has ended; its run names no agent to ask") if $name eq '';
    clear();
    $m.tell("asking {$c.display}…");
    my ($rd, $err) = launch-run($name, $words, :via('mission-control'), :follows($c.rd),
        :workspace((%run<workspace> // '').Str), :harness(((%run<harness> // {})<requested> // '').Str));
    with $err { $m.tell("not asked: $_"); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // $m.sel;
    $m.tell("{$c.display} {$rd.short} goes on from {$c.short}; it answers here");
}

#| What '/' and the start of a word offer, for the line under the input.
#| Text cut at a word boundary to fit a width: (what fits, the rest).
sub split-at-width(Str $t, Int $w --> List) is export {
    my @words = $t.split(' ');
    my $first = '';
    while @words && text-width($first ~ ($first ne '' ?? ' ' !! '') ~ @words[0]) <= $w {
        $first ~= ($first ne '' ?? ' ' !! '') ~ @words.shift;
    }
    # a single word longer than the row is cut, never lost
    if $first eq '' { $first = $t.substr(0, $w); return ($first, $t.substr($w)) }
    ($first, @words.join(' '));
}

#| The agents a person can name here: the short names in their trust
#| file.  Read, never resolved or loaded.
sub agents-here(--> List) is export {
    my $f = %*ENV<DO_321_TRUST> ?? %*ENV<DO_321_TRUST>.IO !! ($*HOME // '/'.IO).add('.321/trust.json');
    return () unless $f.e;
    my $doc = try parse-json($f.slurp);
    return () unless $doc ~~ Associative;
    (($doc<aliases> // {}).keys.sort).List;
}

#| An agent being named at the end of the input line: '@b' anywhere, or
#| the word after /start.  Returns (what is typed of it, the names that
#| begin so, whether it wears an @), or () when no agent is being named.
sub mention(Str $t --> List) is export {
    return () if $t eq '' || $t.ends-with(' ');
    my @w = $t.words;
    my $last = @w.tail;
    my $at = $last.starts-with('@');
    my $start = $t.starts-with('/') && !$t.starts-with('//') && @w > 1
        && (run-word(@w[0].substr(1)) // run-words-starting(@w[0].substr(1)).head // RunWord).?name eq 'start'
        && (@w[1 ..^ @w.end].grep({ !.starts-with('--') }).elems == 0)
        && !$last.starts-with('-') && !(@w > 2 && @w[*-2] eq '--harness' | '--workspace');
    return () unless $at || $start;
    my $typed = $at ?? $last.substr(1) !! $last;
    ($typed, agents-here().grep({ .lc.starts-with($typed.lc) }).List, $at);
}

sub slash-hint(Model $m --> Str) {
    my $t = $m.input;
    # an agent being named: who it could be
    if mention($t) -> ($typed, @names, $at) {
        my $p = $at ?? '@' !! '';
        return "no agent here begins '{$p}{$typed}'; 321 agents lists them" unless @names;
        return "{$p}{@names[0]}   " ~ ($typed eq @names[0] ?? 'then what it should do' !! 'Tab completes') if @names == 1;
        return @names.map({ $p ~ $_ }).join('  ') ~ '   Tab completes';
    }
    return '' unless $t.starts-with('/') && !$t.starts-with('//');
    my $word = $t.substr(1).split(' ', 2)[0];
    # the palette shows the commands; the line under says what the lens is on
    if palette-open($m) {
        my $p = palette($m)[$m.pick] // return "nothing here is like '/{$word}'; Esc closes   /help lists every word";
        return "/{$p.name}" ~ ($p.hint ne '' ?? " {$p.hint}" !! '') ~ '   [↑↓] choose   [tab] complete   [enter] do it   [esc] close';
    }
    if !run-word($word) && $m.commands && command-named($m.commands, $word) -> $p {
        return "/{$p.name}" ~ ($p.hint ne '' ?? " {$p.hint}" !! '') ~ "   {$p.description}   Enter does it";
    }
    my @w = $t.contains(' ') ?? run-words().grep(*.name eq $word) !! run-words-starting($word);
    return "no word starts '/{$word}'; /help lists them" unless @w;
    return @w.map({ '/' ~ .name }).join('  ') ~ '   Tab completes' if @w > 1;
    # on the screen a run left out is the one you are on, and a steer has no run word
    my $usage = @w[0].name eq 'steer' ?? '<words...>' !! @w[0].usage.subst('<run>', '[run]');
    "/{@w[0].name} $usage   {@w[0].what}" ~ ($t.contains(' ') ?? '   Enter does it' !! '   Tab completes');
}

#| One key, applied to the model.  Keys are for moving and for the few
#| things done often; everything else is a word on the input line.
sub handle-key(Model $m, Key $k, Int :$page = 10) is export {
    my $c = $m.selected;
    # the arrows stop at the ends of the crew, as a list does; Tab cycles,
    # which is what Tab is for
    my sub move(Int $d, Bool :$cycle = False) {
        my $n = $m.visible.elems;
        return unless $n;
        $m.sel = $cycle ?? ($m.sel + $d) % $n !! (($m.sel + $d) max 0) min ($n - 1);
        $m.on-agent = ''; $m.on-harness = '';
    }
    # on tracklines the arrows go where the eye does: left and right
    # along one agent's line, through done, now and next, stopping at
    # its ends; up and down to the next agent, landing on what it has
    # in hand, else on the newest thing it did.
    my sub go($to) { with $to { $m.on-agent = ''; $m.on-harness = ''; $m.sel = $m.visible.first({ .id eq $to.id }, :k) // $m.sel } }
    my sub along(Int $d) {
        return flow-go($m, flow-step($m, $d < 0 ?? 'left' !! 'right')) if $m.layout eq 'flow';
        return move($d) unless $m.layout eq 'lines' && $c.defined;
        my @on = $m.visible.grep({ .name eq $c.name });
        my $k = @on.first({ .id eq $c.id }, :k) + $d;
        go(@on[$k]) if 0 <= $k < @on.elems;
    }
    my sub line(Int $d) {
        return flow-go($m, flow-step($m, $d < 0 ?? 'up' !! 'down')) if $m.layout eq 'flow';
        if $m.layout eq 'terrain' { .move($d) with $m.terrain; return }
        return move($d) unless $m.layout eq 'lines' && $c.defined;
        my @v = $m.visible;
        my %z = $m.zones;
        my @names = @v.map(*.name).unique;
        my $i = (@names.first({ $_ eq $c.name }, :k) // 0) + $d;
        return if $i < 0 || $i >= @names.elems;
        my @on = @v.grep({ .name eq @names[$i] });
        go(@on.first({ %z{.id} eq 'now' }) // @on.grep({ %z{.id} eq 'done' }).tail // @on.head);
    }
    # the arrows live in two places, one above the other: the lines and
    # the prompt.  Down from the last line goes to the prompt; up from
    # an empty prompt goes back to the lines.
    my sub down() {
        # in the flow, down from the lowest run in its part is the prompt
        if $m.layout eq 'flow' { my $to = flow-step($m, 'down'); if $to ne '' { flow-go($m, $to) } else { $m.mode = 'input' }; return }
        if $m.layout eq 'terrain' { $m.mode = 'input' unless $m.terrain.defined && $m.terrain.move(1); return }
        return line(1) unless $m.layout eq 'lines' && $c.defined;
        if $m.zoom || $c.name eq $m.visible.map(*.name).unique.tail { $m.mode = 'input' } else { line(1) }
    }
    my sub type(Str $text) { $m.mode = 'input'; $m.input = $text; $m.cursor = $text.chars }
    # Tab goes to the next run that waits on a person, as 123's goes to
    # what waits on you; with none waiting it goes round the runs
    my sub waiting() {
        my @v = $m.visible;
        my $n = @v.elems or return;
        my $to = (1 .. $n).map({ ($m.sel + $_) % $n }).first({ needs-you(@v[$_]) });
        with $to { $m.sel = $_ } else { move(1, :cycle) }
    }
    # Tab in the flow: the next part, or the field after the last
    my sub part(Int $d) {
        my $to = flow-part($m, $d);
        if $to eq '' { $m.mode = 'input'; return }
        $m.mode = 'nav';
        flow-go($m, $to);
    }
    my sub digit(--> Int) { $k.name eq 'char' && $k.text eq '1' | '2' | '3' ?? $k.text.Int !! 0 }
    my sub edit() {
        given $k.name {
            when 'char' | 'paste' {
                $m.input = $m.input.substr(0, $m.cursor) ~ $k.text ~ $m.input.substr($m.cursor);
                $m.cursor += $k.text.chars;
            }
            when 'alt-enter' { $m.input = $m.input.substr(0, $m.cursor) ~ "\n" ~ $m.input.substr($m.cursor); $m.cursor++ }
            when 'backspace' { if $m.cursor > 0 { $m.input = $m.input.substr(0, $m.cursor - 1) ~ $m.input.substr($m.cursor); $m.cursor-- } }
            when 'delete'    { $m.input = $m.input.substr(0, $m.cursor) ~ $m.input.substr($m.cursor + 1) if $m.cursor < $m.input.chars }
            when 'home' { $m.cursor = 0 }
            when 'end'  { $m.cursor = $m.input.chars }
            when 'left'  { $m.cursor-- if $m.cursor > 0 }
            when 'right' { $m.cursor++ if $m.cursor < $m.input.chars }
        }
        # what is typed changed: the palette's lens goes back to the best,
        # and a new '/' reads the commands again, so a file just written shows
        unless $k.name eq 'left' | 'right' | 'home' | 'end' {
            $m.pick = 0;
            $m.commands = () if $m.input eq '/';
        }
    }
    # the terminal's own interrupt still leaves; the runs keep going
    if $k.name eq 'ctrl-c' { $m.quit = True; return }
    # the help is over the work until a key is pressed; that key does nothing else
    if $m.help { $m.help = False; return }
    if $m.sheet { $m.sheet = Nil; return }
    # a long thought is written in the person's own editor
    if $k.name eq 'ctrl-g' && $m.mode eq 'input' { $m.want-editor = True; return }
    given $k.name {
        when 'pgup' { if $c.defined { $c.scroll += $page }; return }
        when 'pgdn' { if $c.defined { $c.scroll = ($c.scroll - $page) max 0 }; return }
    }
    given $m.mode {
        when 'confirm' {
            my $action = $m.confirm[1];
            $m.mode = 'nav';
            $m.confirm = Nil;
            if $k.name eq 'char' && $k.text eq 'y' | 'Y' { do-action($m, $action) } else { $m.tell('cancelled; nothing was sent') }
        }
        when 'find' {
            given $k.name {
                when 'esc'   { $m.mode = 'input'; $m.input = $m.draft; $m.cursor = $m.input.chars; $m.draft = ''; .hit = Int with $c }
                when 'enter' { find-next($m) }
                default      { edit(); .hit = Int with $c }
            }
        }
        when 'nav' {
            given $k.name {
                when 'left'  { along(-1) }
                when 'right' { along(1) }
                when 'up'    { line(-1) }
                when 'down'  { down() }
                when 'tab'       { if $m.layout eq 'flow' { part(1) } else { waiting() } }
                when 'shift-tab' { if $m.layout eq 'flow' { part(-1) } else { move(-1, :cycle) } }
                # Enter does the first thing offered, as on 123's line.
                # Esc comes back out a level; at the top it stays.
                when 'enter' { if $m.layout eq 'terrain' { terrain-sheet($m, 'why') } else { do-choice($m, 1) } }
                when 'esc' { if $m.only ne '' { my $was = $m.only; $m.only = ''; $m.tell("every agent's runs again, not {$was}'s alone") } elsif $m.zoom { $m.zoom = False } else { $m.tell('[↓] to say something   [q] leaves; every run keeps going') } }
                when 'char' {
                    # the digits choose; there are no letter keys for what
                    # is done to a run, as there are none on 123
                    if digit() -> $n { do-choice($m, $n); return }
                    given $k.text {
                        when 'h' | '?' { $m.help = True; .note('help shown') with $m.log }
                        when 'n' | '+' { type('/start ') }
                        when '/' { type('/') }
                        when 'v' { cycle-filter($m) }
                        when 'e' { show-evidence($m) }
                        when 't' { set-layout($m, %( flow => 'lines', lines => 'table', table => 'terrain', terrain => 'flow' ){$m.layout} // 'flow') }
                        when 'o' { terrain-sheet($m, 'report') if $m.layout eq 'terrain' }
                        when 'q' { $m.quit = True }
                        when 'i' { $m.mode = 'input' }
                        when 'k' { line(-1) }
                        when 'j' { down() }
                    }
                }
            }
        }
        when 'choice' {
            # walking the 3 2 1: Up counts up and away from the prompt,
            # Down back to it; Enter does the one the arrow is on
            my $n = choices-for($m).elems;
            given $k.name {
                when 'up' {
                    if $m.lit < $n { $m.lit++ }
                    elsif $m.layout eq 'lines' | 'flow' { $m.lit = 0; $m.mode = 'nav' }
                }
                when 'down'  { $m.lit--; if $m.lit < 1 { $m.lit = 0; $m.mode = 'input' } }
                when 'esc'   { $m.lit = 0; $m.mode = 'input' }
                when 'enter' { do-choice($m, $m.lit) }
                # the lens is on the 3 2 1: left and right move nothing
                # under it, so nothing moves that the person is not on
                when 'tab'   { $m.lit = 0; if $m.layout eq 'flow' { $m.mode = 'nav'; part(1) } else { $m.mode = 'input'; waiting() } }
                when 'char' | 'paste' {
                    if digit() -> $d { do-choice($m, $d) }
                    else { $m.lit = 0; $m.mode = 'input'; edit() }
                }
            }
        }
        default {   # input
            given $k.name {
                # the palette closes, and what was typed with it; the lens stays on its run
                when 'esc' { if palette-open($m) { $m.input = ''; $m.cursor = 0; $m.pick = 0 } else { $m.mode = 'nav' } }
                when 'tab' {
                    # a word being typed after '/' is finished; otherwise the next run
                    my $t = $m.input;
                    if $m.cursor == $t.chars && mention($t) -> ($typed, @names, $at) {
                        # an agent being named is finished: the first of the
                        # names shown under it, the one in bold, as on 123
                        my $head = $t.substr(0, $t.chars - $typed.chars);
                        type($head ~ @names[0] ~ ' ') if @names;
                    }
                    elsif palette-open($m) {
                        # the one the lens is on, ready for what it takes
                        with palette($m)[$m.pick] { type("/{.name} "); $m.pick = 0 }
                    }
                    elsif $m.layout eq 'flow' { part(1) }
                    else { waiting() }
                }
                when 'shift-tab' { if $m.layout eq 'flow' { part(-1) } else { move(-1, :cycle) } }
                # up from an empty prompt walks the 3 2 1, the nearest
                # first, and past them is back on the lines; with words
                # typed, the arrows read the conversation
                when 'up'   {
                    if palette-open($m) { $m.pick++ if $m.pick < palette($m).end }
                    elsif $m.input eq '' { $m.mode = 'choice'; $m.lit = 1 }
                    elsif $c.defined { $c.scroll += 1 }
                }
                when 'down' {
                    if palette-open($m) { $m.pick-- if $m.pick > 0 }
                    elsif $c.defined { $c.scroll = ($c.scroll - 1) max 0 }
                }
                # in the field the arrows are the field's, typed on or not:
                # the lens is here, and the runs hold still behind it
                when 'left' | 'right' { edit() }
                when 'enter' {
                    # an Enter with nothing typed is never a dead end: it says what it waits for
                    if $m.input.trim eq '' {
                        return $m.tell($c.defined ?? "type what {$c.display} {$c.short} should do, then [enter]" !! 'type /start <agent> <request...>, then [enter]');
                    }
                    # in the palette Enter does the one the lens is on; one that
                    # needs words is made ready for them instead
                    # a word typed whole is done as it is
                    if palette-open($m) && $m.input.substr(1) ne (palette($m)[$m.pick] // SlashCommand).?name && palette($m)[$m.pick] -> $p {
                        $m.pick = 0;
                        # on this screen a run left out is the one the lens is on
                        my $needs = $p.hint.subst(/^ '<run>' \s*/, '');
                        if $needs.starts-with('<') { type("/{$p.name} "); return $m.tell("/{$p.name} {$needs}: say it, then [enter]") }
                        return run-line($m, '/' ~ $p.name);
                    }
                    $m.pick = 0;
                    run-line($m, $m.input);
                }
                # on an empty prompt a digit chooses; once typed on, it is a character
                when 'char' { if $m.input eq '' && digit() -> $n { do-choice($m, $n) } else { edit() } }
                default { edit() }
            }
        }
    }
}

# ------------------------------------------------------------ the editor

#| The editor a person named: $VISUAL, else $EDITOR, else vi.
sub editor-command(--> Str) is export { (%*ENV<VISUAL> // '').trim || (%*ENV<EDITOR> // '').trim || 'vi' }

#| The draft, written in an editor: the input goes into a private file,
#| &open is handed its path and returns when the editor closes, and what
#| the file then holds is the input.  Nothing is sent: the person reads
#| it back on the input line and presses Enter themselves.  Returns what
#| went wrong, or Str.
sub edit-draft(Model $m, &open --> Str) is export {
    my $f = $m.draft-file;
    my $err = Str;
    {
        $f.spurt($m.input);
        $f.chmod(0o600);
        open($f);
        $m.input = $f.slurp.subst(/\n+ $/, '');
        $m.cursor = $m.input.chars;
        $m.mode = 'input';
        CATCH { default { $err = .message } }
    }
    try $f.unlink;
    $err;
}

# ------------------------------------------------------------ the loop

#| Open Mission Control.  Returns the exit code when the person leaves.
sub run-deck(Str :$focus = '', Bool :$welcome = False --> Int) is export {
    my $m = Model.new;
    $m.scan;
    # the flow: what is next, the agents, the harnesses, what is done.
    # DO_321_VIEW=lines or table opens on a trackline an agent, or a row a run.
    my $want = (%*ENV<DO_321_VIEW> // '').lc;
    $want = 'terrain' if $want eq 'mind';   # the view's first name, still read
    $m.layout = $want eq 'table' | 'lines' | 'terrain' ?? $want !! 'flow';
    # the cursor opens on work in hand, else on the newest thing
    $m.sel = $m.visible.first(*.active, :k) // ($m.layout eq 'table' ?? 0 !! ($m.visible.end max 0));
    if $focus ne '' { $m.sel = $m.visible.first({ .id eq $focus }, :k) // 0 }
    # the screen opens on the runs, as 123 opens on its line; with none
    # yet, on the prompt, where the first is started
    $m.mode = $m.visible ?? 'nav' !! 'input';
    my $t = Terminal.new;
    my $log = TuiLog.new.open;
    $m.log = $log;
    # a warning from anything the screen calls goes to the log, never
    # across the screen
    my $*ERR = (try open(tui-log-path(), :a)) // $*ERR;
    LEAVE { try $*ERR.close if $*ERR !=== $PROCESS::ERR }
    $t.size;                                   # the real size, not the defaults, in the log
    $log.note("open {$t.cols}x{$t.rows}, {+$m.crew} runs{$focus ne '' ?? ', on ' ~ $focus !! ''}");
    # what the person sees change after a key: the mode, the run, the view, a question
    my sub seen(--> Str) {
        my $c = $m.selected;
        "mode={$m.mode} run={$c.defined ?? $c.short !! '-'} view={$m.filter}" ~ ($m.confirm ?? " asking: {$m.confirm[0]}" !! '');
    }
    my $restore = { $t.leave };
    $t.enter;
    LEAVE $t.leave;
    signal(SIGTERM, SIGHUP).tap({ $t.leave; exit 0 });
    my $keys = Channel.new;
    $t.key-reader($keys);
    my $resized = False;
    signal(SIGWINCH).tap({ $resized = True });
    my $dirty = True;
    my $last-draw = 0e0;
    my $last-tick = now.Num;
    # the first time Mission Control opens on a machine, or when asked
    # for, the welcome plays first; then the screen is the person's
    my $show = WelcomeShow;
    if $welcome || welcome-owed() {
        $show = WelcomeShow.new(name => welcome-name(), agents => welcome-agents($m.home));
        welcome-given();
        $log.note('welcome' ~ ($show.still ?? ', still' !! ''));
    }
    # the harnesses here, found off the screen's thread: asking each for
    # its version takes seconds, and the screen does not wait for it
    my $found = start {
        my $k = known-registry();
        $k.all.grep({ !$k.hidden{.name} }).map(-> $a {
            my $d = $a.detect;
            %( adapter => $a.name, display => harness-name($a.name), version => $d.version.Str, available => so $d.available )
        }).List
    };
    until $m.quit {
        if !$m.harnesses && $found.status ~~ Kept { $m.harnesses = $found.result.List; $dirty = True }
        # keys first: input never waits for a draw
        while $keys.poll -> $k {
            my ($rows, $cols) = ($t.rows, $t.cols);
            my $name = $k.name eq 'char' ?? 'typed' !! $k.name eq 'paste' ?? "paste of {$k.text.chars} characters" !! $k.name;
            if $show.defined {
                # a key ends the welcome and is spent doing so: it reaches
                # nothing on the screen under it
                $show.key;
                $log.note("welcome ended by a key at {$show.ms}ms");
                $show = WelcomeShow;
                $t.invalidate;
                $dirty = True;
                next;
            }
            my $before = seen();
            try {
                handle-key($m, $k, :page(($rows - 12) max 5));
                CATCH { default {
                    $log.note("error after key $name: {.message}\n{.backtrace.Str}");
                    $m.tell("that went wrong: {.message.lines.head}; {$log.path} has the detail");
                } }
            }
            # a note for fixing is written with the screen as it stood when it was said
            while $m.pft { write-pft($m, $m.pft.shift, $rows, $cols); $log.note('pft noted') }
            my $after = seen();
            # a letter typed is logged only when it changed what is shown
            $log.note("key $name" ~ ($after ne $before ?? " → $after" !! '')) if $name ne 'typed' || $after ne $before;
            $dirty = True;
            last if $m.quit;
        }
        last if $m.quit;
        if $m.want-editor {
            $m.want-editor = False;
            my $ed = editor-command();
            $log.note("editor: $ed");
            # the screen and the keys go to the editor, and come back after
            $t.leave;
            sleep 0.2;
            my $why = edit-draft($m, -> $f { my $p = shell("$ed '{$f.Str.subst("'", "'\\''", :g)}'"); die "$ed ended {$p.exitcode}" if $p.exitcode != 0 });
            $t.enter;
            while $keys.poll { }
            $t.key-reader($keys);
            $t.invalidate;
            $m.tell($why.defined ?? "the editor did not finish: $why" !! $m.input eq '' ?? 'nothing was written' !! 'written; Enter sends it');
            $dirty = True;
        }
        if $resized { $resized = False; $t.size; $t.invalidate; $dirty = True; $log.note("resize {$t.cols}x{$t.rows}") }
        for $m.crew -> $c { $dirty = True if $c.refresh }
        $dirty = True if $m.notice;
        $dirty = True if sheet-ready($m);
        # a run started elsewhere shows within two seconds; a run started
        # here is scanned for at once
        if now.Num - $m.scanned > 2 { my $n = $m.crew.elems; $m.scan; $dirty = True if $m.crew.elems != $n }
        if now.Num - $last-tick >= 0.4 {
            $m.tick++;
            $last-tick = now.Num;
            # the beat moves while a run works; otherwise only the clock,
            # the flash and the 'ago' words change, once a second at most.
            # An idle screen is not redrawn more often than that
            $dirty = True if $m.crew.first(*.active) || $last-tick.Int != $last-draw.Int;
        }
        if $show.defined && $show.over {
            $log.note('welcome played to its end');
            $show = WelcomeShow;
            $t.invalidate;
            $dirty = True;
        }
        $dirty = True if $show.defined;
        # the lens's light changes smoothly while it is lit: about twelve frames a second
        $dirty = True if !$dirty && now.Num - $last-draw >= 0.08 && $m.selected.defined && lens-light($m.selected, now.Num) ne '';
        if $dirty && now.Num - $last-draw >= 1/30 {
            my ($rows, $cols) = ($t.rows, $t.cols);
            $m.now = 0e0;
            try {
                if $show.defined {
                    # no cursor while it plays: nothing is being typed yet
                    $t.draw($show.frame(now.Num, $rows, $cols, { render($m, $rows, $cols) }));
                }
                else {
                    my $cv = render($m, $rows, $cols);
                    my ($cr, $cc) = cursor-at($m, $rows, $cols);
                    $t.draw($cv, :cursor-row($cr), :cursor-col($cc));
                }
                CATCH { default {
                    # a welcome that cannot be drawn gives way to the screen
                    $show = WelcomeShow;
                    # said once per message, not thirty times a second
                    my $msg = .message.lines.head;
                    unless $m.flash.contains($msg) {
                        $log.note("error drawing {$cols}x{$rows}: {.message}\n{.backtrace.Str}");
                        $m.tell("the screen could not be drawn: $msg; {$log.path} has the detail");
                    }
                } }
            }
            $last-draw = now.Num;
            $dirty = False;
        }
        sleep 0.03;
    }
    $t.leave;
    my $live = $m.crew.grep(*.active).elems;
    $log.note("leave, {$live} still going");
    $log.close;
    say "{icon()} 321 tui: left Mission Control; " ~ ($live ?? "{many-of($live, 'run')} still going" !! 'nothing is running');
    say next-text('come back to them', '321 tui') if $live;
    0;
}
