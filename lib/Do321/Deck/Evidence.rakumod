# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Evidence;

#| A run's evidence on the screen: what its receipt and its events show,
#| as rows beside the conversation or in its place, and the few words
#| that sum up an agent's work, its outcomes and its lessons.

use Do321::Deck::Model;
use Do321::Screen::Look;
use Do321::Run::Dir;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Controller;
use Do321::Learn;
use Do321::Learn::Value;
use Do321::Learn::Measures;
use Do321::Learn::Outcomes;
use Do321::Run::Evidence;
use Do321::Deck::Welcome;
use Do321::Deck::Crew;
use Do321::Deck::Marks;
use Do321::Settings;
use Do321::Deck::Words;
use Do321::Words;

#| A set of runs in a line: how many, how many finished, the middle time,
#| and what cost was reported, on how many of them.  '' for none.
sub work-words(@w --> Str) is export {
    return '' unless @w;
    my %s = sums(@w);
    my @p = phrase('deck.so-many-runs', n => %s<runs>), phrase('deck.so-many-finished', finished => %s<finished>);
    @p.push(phrase('deck.the-median-time', time => duration(%s<median-seconds>)))
        if %s<median-seconds>.defined and %s<median-seconds> > 0;
    @p.push(%s<priced-runs>
        ?? phrase('deck.cost-reported-on', money => money(%s<usd>), priced-runs => %s<priced-runs>)
        !! phrase('deck.no-cost-reported'));
    @p.join(' · ');
}

#| What was said of a set of runs: by whom it was judged, and how many
#| nobody has said anything of.  '' for none.
sub outcome-words(@w --> Str) is export {
    return '' unless @w;
    my %s = sums(@w);
    my @p;
    @p.push(phrase('deck.so-many-accepted', runs => %s<accepted>)) if %s<accepted>;
    @p.push(phrase('deck.so-many-corrected', runs => %s<corrected>)) if %s<corrected>;
    @p.push(phrase('deck.so-many-rejected', runs => %s<rejected>)) if %s<rejected>;
    @p.push(phrase('deck.so-many-not-said', runs => %s<unknown>));
    @p.join(' · ');
}

#| The lessons for an agent in the places it has worked, by where each
#| stands: kept, on trial, reverted.  Read in each place's own folder;
#| nothing leaves it.  '' where there are none.
sub lesson-words(Model $m, Str $id, @w --> Str) is export {
    my @places = @w.map(*.place).grep(* ne '').unique;
    my @l = @places.map({ |lessons($_) }).grep({
        lesson-applies($_, agent => $id) || (.<state> // '') eq 'reverted'
    });
    return @places ?? phrase('deck.no-lessons-yet-there') !! '' unless @l;
    my %n = @l.classify({ .<state> // 'trial' }).map({ .key => .value.elems });
    (
        (phrase('deck.lessons-kept', lessons => %n<kept>) if %n<kept>),
        (phrase('deck.lessons-on-trial', lessons => %n<trial>) if %n<trial>),
        (phrase('deck.lessons-reverted', lessons => %n<reverted>) if %n<reverted>),
    ).join(' · ') ~ ' · ' ~ phrase('deck.in-so-many-places', n => @places.elems);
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
    for @s -> %s {
        last if $row >= $bottom - 1;
        $cv.put($row++, $left, %s<title>, %s<title> eq 'NOT ESTABLISHED' ?? 'wait' !! 'dim');
        $row = draw-receipt-rows($cv, %s<rows>.list, $row, $bottom, $left, $w);
    }
    return unless $row >= $bottom - 1;
    $cv.put($bottom - 1, $left, fit(phrase('deck.all-of-the-receipt', short => $sc.short), $w), 'dim');
}

#| A section's rows, each marked by its tone, as far down as there is
#| room.  Returns the row after the last.
my sub draw-receipt-rows(Canvas $cv, @rows, Int $top, Int $bottom, Int $left, Int $w --> Int) {
    my $kw = 16;
    my $row = $top;
    for @rows -> ($k, $t, $tone) {
        last if $row >= $bottom - 1;
        my $mark = $tone eq 'ok' ?? '✓' !! $tone eq 'bad' ?? '✗' !! $tone eq 'wait' ?? '?' !! ' ';
        $cv.put($row, $left, $mark, $tone eq 'dim' ?? '' !! $tone);
        $cv.put($row, $left + 2, fit($k, $kw - 1), 'dim');
        $cv.put($row++, $left + 2 + $kw, fit($t, ($w - $kw - 2) max 8), $tone eq 'dim' ?? 'dim' !! '');
    }
    $row;
}

#| How a run that has ended stands, in its own words and the runtime's:
#| a run that waits on the person says so first and asks its question; a
#| finished one says what its receipt is, signed or not, and what the
#| agent said of its work, as the agent's word, never as proof.
sub draw-ending(Canvas $cv, Crew $sc, Int $top, Int $cols, Int :$left = 0 --> Int) is export {
    my $row = $top;
    return $row unless $sc.phase eq 'ended';
    my %r = $sc.rd.receipt;
    if $sc.outcome eq 'blocked' {
        my $c = $cv.put($row, $left + 3, phrase('deck.it-needs-you'), 'bold+wait');
        my $ask = ($sc.state.summary || %r<summary> // '').subst(/\s+/, ' ', :g);
        $cv.put($row, $c + 2, fit($ask, $cols - $c - 3), 'bold') if $ask ne '';
        $row++;
        $cv.put($row++, $left + 5, fit(phrase('deck.nothing-goes-on-until-you-answer'), $cols - $left - 6), 'dim');
        return $row;
    }
    return $row unless %r;
    my $signed = (%r<signature> // '') ne '';
    my $said = (%r<summary> // '').subst(/\s+/, ' ', :g);
    my $c = $cv.put($row,
        $left + 3, $signed ?? phrase('deck.receipt-signed') !! phrase('deck.receipt-unsigned'),
        $signed ?? 'ok' !! 'dim');
    $cv.put($row, $c, fit(phrase('deck.the-agent-said-of-it', agent => $sc.display, :$said), $cols - $c - 1), 'dim')
        if $said ne '';
    $row + 1;
}

#| A run's evidence, each row from a file or the kernel, with its source
#| where the words alone would overclaim.
sub evidence-rows(Crew $c --> List) is export {
    (|rows-on-how-it-stands($c), |rows-on-what-it-used($c), |rows-on-what-it-knew($c),
     |rows-on-its-host($c), |rows-on-where-it-works($c), |rows-on-its-record($c)).List;
}

my sub rows-on-how-it-stands(Crew $c --> Array) {
    my $s = $c.state;
    my @r;
    @r.push(['phase', $c.phase ~ ($c.outcome ne '' ?? ", {$c.outcome}" !! ''), '']);
    my $h = $c.harness;
    my $harness = $h ne ''
        ?? the-harness-it-is-on(harness-name($h), asked-for => $s.harness eq '')
        !! phrase('deck.harness-not-chosen-yet');
    @r.push(['harness', $harness, '']);
    with known-registry().get($h) -> $a {
        my %ab = abilities($a);
        @r.push(['cannot', %ab<cannot>.join(', '), 'wait']) if %ab<cannot>;
    }
    my $held = held-words($c.rd.receipt);
    @r.push(['held to', phrase('deck.held-to-by-policy', :$held), '']) if $held ne '';
    @r.push(['ran on', $s.ran-on ~ ($s.profile ne '' ?? " ({$s.profile})" !! ''), '']) if $s.ran-on ne '';
    @r;
}

my sub rows-on-what-it-used(Crew $c --> Array) {
    my $s = $c.state;
    my @r;
    @r.push(['attempts', $s.attempts.Str, '']);
    @r.push(['tools', phrase('deck.so-many-tool-calls', n => $s.tools), '']);
    @r.push(['cost', $s.cost-reported
        ?? phrase('deck.cost-as-the-harness-reported', cost => $s.cost-text)
        !! phrase('deck.no-cost-reported-yet'), '']);
    @r.push(['tokens',
        $s.tokens-text ne '' ?? $s.tokens-text !! phrase('deck.not-reported'),
        $s.tokens-text ne '' ?? '' !! 'dim']);
    @r;
}

#| What the run was started knowing, and what has been said of it since.
my sub rows-on-what-it-knew(Crew $c --> Array) {
    my @r;
    my %ap = runs-applied($c.rd.dir.parent.parent){$c.id} // {};
    @r.push(['place', %ap<place>, '']) if (%ap<place> // '') ne '';
    my @lessons = @(%ap<lessons> // []);
    @r.push(['lessons', phrase('deck.lessons-given-as-advice', lessons => @lessons.join(', ')), '']) if @lessons;
    if $c.phase eq 'ended' {
        my %oc = run-outcomes($c.rd.dir.parent.parent){$c.id} // {};
        my $said = (%oc<outcome> // '') ne '';
        my $outcome = $said
            ?? phrase('deck.outcome-said-by', outcome => %oc<outcome>, by => %oc<by> // '?')
            !! phrase('deck.outcome-not-yet-said', short => $c.short);
        @r.push(['outcome', $outcome, $said ?? '' !! 'dim']);
    }
    @r;
}

my sub rows-on-its-host(Crew $c --> Array) {
    my %h = $c.rd.host;
    my $hb = $c.heartbeat-age;
    my @r;
    my $host = the-host-in-words(%h<pid>, $hb);
    @r.push(['host', $host, $hb > HEARTBEAT-STALE && $c.active ?? 'wait' !! '']);
    my $u = $c.status<usage>;
    if $u ~~ Associative and $c.active {
        my $n = ($u<processes> // 0).Int;
        @r.push(['below it', phrase('deck.so-many-processes', :$n), '']);
        my $seconds = ($u<cpuSeconds> // 0).Num;
        my $megabytes = (($u<rssBytes> // 0) / 1_048_576).Int;
        @r.push(['cpu, mem', sprintf('%.1fs, %d MB', $seconds, $megabytes), '']);
    }
    @r;
}

my sub rows-on-where-it-works(Crew $c --> Array) {
    my @r;
    @r.push(['workspace', ($c.run<workspace> // '') || 'none', '']);
    # where the work came from: the issuer's own references, or this machine
    my $in-mission-control = (($c.run<launchedBy> // {})<via> // '') eq 'mission-control';
    @r.push(['from', $c.origin ne '' ?? $c.origin !! started-here($in-mission-control), '']);
    # iz4's last word on that workspace, in its own words, as the status line shows it
    with iz4-last-line(($c.run<workspace> // '') ~~ Str ?? ($c.run<workspace> // '') !! '') -> $iz4 {
        my $tone = $iz4.starts-with('◈') ?? 'ok' !! $iz4.starts-with('✗') ?? 'bad' !! 'wait';
        @r.push(['iz4', $iz4.subst(/^ \S+ ' IZ4: '/, ''), $tone]) if $iz4 ne '';
    }
    @r;
}

my sub rows-on-its-record(Crew $c --> Array) {
    my $s = $c.state;
    my @r;
    my $ctl = control-note($c) || $s.open-control;
    @r.push(['control', $ctl || phrase('deck.no-control-open'), $ctl.contains('unconfirmed') ?? 'wait' !! '']);
    my $receipt = $c.rd.receipt-file.e ?? phrase('deck.receipt-written-by-the-runtime')
               !! $c.rd.ended-file.e    ?? phrase('deck.no-receipt-but-ended-json')
               !!                          phrase('deck.no-receipt-yet');
    @r.push(['receipt', $receipt, '']);
    @r.push(['log', so-many-log-lines($c.total, $s.dropped), '']);
    @r;
}

sub draw-evidence(Canvas $cv, Crew $c, Int $top, Int $bottom, Int $left, Int $w) is export {
    $cv.put($top, $left, phrase('deck.evidence-heading'), 'dim');
    my $r = $top + 1;
    for evidence-rows($c) -> @e {
        last if $r >= $bottom;
        $cv.put($r, $left, pad(@e[0], 10), 'dim');
        $cv.put($r, $left + 10, fit(@e[1], $w - 10), @e[2]);
        $r++;
    }
}
