unit module Do321::Deck::Marks;

#| A run's state as a person reads it at a glance: its mark, its word and
#| its tone in the table; its shape on a trackline; and the light of the
#| mark the lens is on.  Every one is read from the run's own state.

use Do321::Run::Dir;
use Do321::Deck::Welcome;
use Do321::Screen::Palette;
use Do321::Deck::Crew;

#| An activity beat stops this long after the last event.
constant BEAT-QUIET = 20;

#| A living run with no event for this long is called quiet.
constant QUIET-WARN = 300;

sub ago(Str $iso --> Str) is export {
    return '' if $iso eq '';
    my $t = try DateTime.new($iso);
    return '' without $t;
    my $s = (now - $t.Instant).Int max 0;
    $s < 60 ?? "{$s}s" !! $s < 3600 ?? "{$s div 60}m" !! $s < 86400 ?? "{$s div 3600}h" !! "{$s div 86400}d";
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
        when 'queued' {
            my $word = $s.activity.starts-with('queued') ?? $s.activity !! 'queued';
            return ('▫', $word ~ ($ctl ne '' ?? " · $ctl" !! ''), 'dim');
        }
        when 'running'  { return running-line($c, $quiet, $ctl) }
        when 'held'     { return ('‖', 'held' ~ ($ctl ne '' ?? " · $ctl" !! ''), 'wait') }
        when 'stopping' { return ('◉', 'stopping' ~ (motion() ?? '·' x (1 + $tick % 3) !! ''), 'wait') }
        when 'lost'     { return ('✗', 'lost: ' ~ ($c.live<why> // 'host gone'), 'bad') }
        when 'ended'    { return ended-line($c, :$narrow) }
    }
    ('?', $c.phase, 'dim');
}

#| A run at work: its activity, unless it has gone quiet or its host's
#| heartbeat has stopped.
my sub running-line(Crew $c, $quiet, Str $ctl --> List) {
    my $s = $c.state;
    # a host whose heartbeat stopped is said so; liveness still decides lost
    my $hb = $c.heartbeat-age;
    return ('◌', "no heartbeat for {$hb}s", 'wait')
        if $hb > HEARTBEAT-STALE && ($c.live<phase> // '') eq 'running';
    my $word = $quiet > QUIET-WARN ?? "quiet for {ago($s.last-at)}" !! $s.activity;
    $word ~= " · $ctl" if $ctl ne '';
    ('◉', $word, $ctl.contains('unconfirmed') || $quiet > QUIET-WARN ?? 'wait' !! 'now');
}

#| A run that has ended: how it ended, and how long ago.
my sub ended-line(Crew $c, Bool :$narrow --> List) {
    my $s = $c.state;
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
    my $tone = %(
        done => 'ok',
        now  => 'now',
        next => 'wait',
    ){$zone};
    my $mark = do given $c.phase {
        when 'queued'   { '□' }
        when 'starting' { '▣' }
        when 'held'     { '◫' }
        when 'stopping' { '▣' }
        when 'running'  { '▣' }
        when 'lost'     { '⊠' }
        default         { ended-mark($c.outcome) }
    };
    $tone = 'bad' if $mark eq '⊠';
    ($mark, $tone, $zone);
}

#| An ended run's square, by how it ended.
my sub ended-mark(Str $outcome --> Str) {
    given $outcome {
        when 'done'      { return '■' }
        when 'no_change' { return '▪' }
        when 'stopped'   { return '⊟' }
        when 'blocked'   { return '◧' }
        default          { return '⊠' }
    }
}

constant TRACK-LEGEND is export =
    '■ done  ▪ no change  ⊟ stopped  ⊠ did not happen  ◧ waits on you  ▣ working  ◫ held  □ next';
