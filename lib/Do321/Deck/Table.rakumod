# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Table;

#| The crew as a table: a row a run over the conversation, or, on a wide
#| screen, a rail at the left with two rows a run.

use Do321::Deck::Model;
use Do321::Screen::Look;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Deck::Crew;
use Do321::Deck::Marks;

#| The deck: a table of runs, never more than a third of the screen, then
#| who the selected run is.  Returns the next free row.
sub draw-deck(Canvas $cv, Model $m, @crew, Int $top, Int $rows, Int $cols, Str $empty --> Int) is export {
    my $row = $top;
    my $deck-max = (($rows div 3) - 1) max 3;
    my $wide = $cols >= 110;
    my @w = deck-widths($cols, $wide);
    if $wide {
        my $heads = pad('RUN', @w[0]) ~ pad('CREW', @w[1]) ~ pad('HARNESS', @w[2]) ~ pad('MISSION', @w[3])
            ~ pad('STATE', @w[4]) ~ pad('MET', @w[5]) ~ pad('LAST', @w[6]) ~ pad('TOOLS', @w[7]) ~ 'COST';
        $cv.put($row, 2, $heads, 'dim');
        $row++;
        $deck-max--;
    }
    my $first = 0;
    $first = $m.lens.at - $deck-max + 2 if $m.lens.at >= $deck-max - 1 and @crew > $deck-max;
    $first = 0 if $first < 0;
    my $shown = 0;
    for @crew.kv -> $i, $cr {
        next if $i < $first;
        # past the room, the last row counts the rest
        my $rest = @crew - $i;
        my $no-more-room = $shown == $deck-max - 1 && $rest > 1;
        $cv.put($row++, 2, "and $rest more  ↑↓ to see them", 'dim') if $no-more-room;
        last if $no-more-room;
        draw-deck-row($cv, $m, @crew, $i, $row, @w, :$wide);
        $row++;
        $shown++;
    }
    unless @crew {
        $cv.put($row, 2, $empty, 'dim');
        $row++;
    }
    $cv.put($row, 0, '─' x $cols, $m.mode eq 'nav' ?? 'now' !! 'rule');
    $row++;
    draw-whose-run-it-is($cv, $m.selected, $row, $cols);
    $row + 1;
}

#| How wide each column of the deck is: run, crew, harness, mission,
#| state, met, last, tools, cost.  The mission gets up to 44 columns;
#| anything more goes to the state.
my sub deck-widths(Int $cols, Bool $wide --> List) {
    my @w = $wide ?? (6, 8, 13, 0, 30, 9, 6, 6, 9) !! (5, 7, 0, 0, 18, 6, 5, 0, 0);
    my $spare = $cols - 2 - @w.sum - 1;
    @w[3] = $spare min 44;
    @w[4] += $spare - @w[3];
    @w.List;
}

#| One run's row of the deck.
my sub draw-deck-row(Canvas $cv, Model $m, @crew, Int $i, Int $row, @w, Bool :$wide) {
    my $cr = @crew[$i];
    my ($mark, $word, $tone) = crew-line($cr, $m.tick, :narrow(!$wide));
    my $sel = $i == $m.lens.at;
    $word ~= " · {$cr.unread} new" if not $sel and $cr.unread;
    my $c = $cv.put($row, 2, pad($cr.short, @w[0]), $sel ?? 'bold' !! '');
    # the agent first; the harness it runs on beside it, quieter
    $c = $cv.put($row, $c, pad($cr.name, @w[1] - 1) ~ ' ', ($sel ?? 'bold+' !! '') ~ $cr.accent);
    if $wide {
        $cv.put($row, $c, fit($cr.tag, @w[2] - 1), 'dim');
        $c += @w[2];
    }
    my $branch = branch-of(@crew, $i);
    $c = $cv.put($row, $c, $branch, 'dim') if $branch ne '';
    $c = $cv.put($row, $c, pad($cr.request, @w[3] - 1 - text-width($branch)) ~ ' ', $sel ?? 'bold' !! '');
    # the lens: 321's brackets about the run's own mark, in the cells
    # either side of it, kept whether it is there or not
    my $sc = $cv.put($row, $c, $mark ~ ' ', $sel ?? 'bold+' ~ (lens-light($cr, $m.clock) || $tone) !! $tone);
    bracket-the-mark($cv, $row, $c, $m) if $sel;
    $cv.put($row, $sc, fit($word, @w[4] - 3), $tone eq 'ok' | 'now' ?? '' !! $tone);
    $c += @w[4];
    $c = $cv.put($row, $c, pad(met($cr), @w[5]), 'dim');
    $c = $cv.put($row, $c, pad(ago($cr.state.last-at), @w[6]), 'dim');
    return unless $wide;
    $c = $cv.put($row, $c, pad($cr.state.tools.Str, @w[7]), 'dim');
    $cv.put($row, $c, $cr.state.cost-text, 'dim');
}

#| A unit of an orchestration hangs under its plan: ├ while more of its
#| units follow, └ for the last; '' for anything else.
my sub branch-of(@crew, Int $i --> Str) {
    my $cr = @crew[$i];
    my $o = $cr.orchestration // return '';
    return '' if $o<unit> eq 'plan';
    @crew[$i + 1].defined && @crew[$i + 1].group eq $cr.group ?? '├ ' !! '└ ';
}

#| 321's brackets about a run's mark at $col, in the cells either side
#| of it: lit while the arrows are on the runs, dim while the keys are
#| in the field.
my sub bracket-the-mark(Canvas $cv, Int $row, Int $col, Model $m) {
    my $br = $m.mode eq 'nav' ?? 'bold+now' !! 'dim';
    $cv.put($row, $col - 1, '❮', $br);
    $cv.put($row, $col + 1, '❯', $br);
}

#| Under the deck: who the selected run is, and at the right its id, its
#| harness and where it came from.
my sub draw-whose-run-it-is(Canvas $cv, $sc, Int $row, Int $cols) {
    return unless $sc.defined;
    my $c = $cv.put($row, 1, $sc.display, 'bold+' ~ $sc.accent);
    $c = $cv.put($row, $c, ", {$sc.byline}") if $sc.byline ne '';
    my $on = $sc.harness ne '' ?? ' · on ' ~ harness-name($sc.harness) !! '';
    my $attempt = $sc.state.attempts > 1 ?? "attempt {$sc.state.attempts} · " !! '';
    my $from = $sc.origin ne '' ?? "from {$sc.origin} · " !! '';
    my $workspace = ($sc.run<workspace> // '') || 'no workspace';
    my $right = $sc.short ~ $on ~ ' · ' ~ $attempt ~ $from ~ $workspace;
    $cv.put($row, ($c + 4) max ($cols - text-width($right) - 1), $right, 'dim', :max($cols - $c - 5));
}

#| The crew as a rail: two rows a run, its state then its request.
sub draw-rail(Canvas $cv, Model $m, @crew, Int $top, Int $bottom, Int $w, Str $empty) is export {
    my $fits = ($bottom - $top) div 2;
    my $first = $m.lens.at >= $fits ?? $m.lens.at - $fits + 1 !! 0;
    my $r = $top;
    for @crew.kv -> $i, $cr {
        next if $i < $first;
        if $r + 1 >= $bottom { $cv.put($bottom - 1, 2, "and {@crew - $i} more  ↑↓", 'dim'); last }
        my $sel = $i == $m.lens.at;
        my ($mark, $word, $tone) = crew-line($cr, $m.tick, :narrow);
        $word ~= " · {$cr.unread} new" if not $sel and $cr.unread;
        my $c = $cv.put($r, 2, "{$cr.short} ", $sel ?? 'bold' !! '');
        $c = $cv.put($r, $c, pad($cr.name, 7) ~ ' ', ($sel ?? 'bold+' !! '') ~ $cr.accent);
        bracket-the-mark($cv, $r, $c, $m) if $sel;
        $c = $cv.put($r, $c, $mark, $sel ?? 'bold+' ~ (lens-light($cr, $m.clock) || $tone) !! $tone);
        $c = $cv.put($r, $c, '  ');
        $cv.put($r, $c, fit($word, $w - $c - 1), $tone eq 'ok' | 'now' ?? 'dim' !! $tone);
        my $tag = $cr.tag ne '' ?? "{$cr.tag} · " !! '';
        my $from = $cr.origin ne '' ?? "from {$cr.origin} · " !! '';
        $cv.put($r + 1, 6, fit($tag ~ $from ~ $cr.request, $w - 7), 'dim');
        $r += 2;
    }
    unless @crew { $cv.put($top + 1, 2, $_, 'dim', :max($w - 3)) for wrap($empty, $w - 3)[0] }
}
