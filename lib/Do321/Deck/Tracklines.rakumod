unit module Do321::Deck::Tracklines;

#| Tracklines: a line an agent, its runs along it as shapes, done at the
#| left, now in the middle, next at the right.  And the panel a large
#| screen has beside them: the key to the shapes and the keys that act.

use Do321::Deck::Model;
use Do321::Deck::Terminal;
use Do321::Deck::Crew;
use Do321::Deck::Marks;
use Do321::Deck::Detail;

#| The tracklines: a row an agent, time running left to right.  What
#| it has done leads up to NOW; everything it has in hand stands side
#| by side between two blue bars, which line up down the screen as one
#| band, so what is happening now is a column the eye runs down; what
#| waits its turn follows.  Marks only: what a job is, is said for the
#| one under the cursor, in the detail beneath.  The cursor is 321's
#| own mark closed on a job.  Never more than two fifths of the screen;
#| rows past that are counted, above and below.  Returns the next free row.
#| The tracklines being drawn: where the three zones stand across the
#| screen, which agents' lines fit, and the row the drawing has reached.
my class Tracklines {
    has Canvas $.cv;
    has Model $.m;
    has @.crew;
    has Int $.top;
    has Int $.rows;
    has Int $.cols;
    has Str $.empty;
    has Bool $.panel;
    has Int $.screen;
    has $!row;
    has $!sc;           # the run the lens is on
    has %!zone;         # done, now or next, by run
    has @!names;        # the agents, a line each
    has %!of;           # each agent's runs by zone
    has $!nw;           # how wide the names are
    has $!step;         # room between the marks, so each reads as a thing of its own
    has $!slots;        # how many marks the band shows
    has $!done-w;
    has $!bar;          # the left bar of NOW
    has $!bar2;         # the right bar
    has $!band-w;
    has $!key-at;       # where the key to the shapes would begin
    has $!key-beside;   # whether it fits beside the headings
    has $!first;        # the first line shown
    has $!fits;         # how many are
    has $!zoom;         # the cursor's row alone; the conversation has the rest

    submethod TWEAK {
        $!row = $!top;
        $!sc = $!m.selected;
        %!zone = $!m.zones;
        @!names = @!crew.map(*.name).unique;
        %!of = @!names.map(-> $n {
            $n => %(
                done => [],
                now  => [],
                next => [],
            )
        });
        %!of{.name}{%!zone{.id}}.push($_) for @!crew;
        self.place-the-zones;
        self.choose-the-lines-that-show;
    }

    method place-the-zones {
        $!nw = (@!names.map(*.chars).max // 4) max 4;
        my $left = 2 + $!nw + 2;
        $!step = $!cols >= 100 ?? 4 !! 3;
        # the band is as wide as the busiest agent needs, the same on every row
        my $most = (@!names.map({ %!of{$_}<now>.elems }).max // 0) max 1;
        my $cap = ((($!cols - $left) div (2 * $!step)) max 2) min 12;
        $!slots = $most min $cap;
        $!band-w = $!step * $!slots + ($!step - 2) + ($most > $cap ?? 3 !! 0);
        # NOW is the middle of the screen: the band sits centred, what was
        # done runs up to it from the left and what waits runs on to the
        # right.  A narrow screen keeps room for a short memory of the done.
        # The middle is the whole screen's, a panel at the side or not, as
        # long as the band and a little of what is next still fit beside it.
        my $up-to-the-middle = (($!screen - $!band-w - 2) div 2) - $left;
        my $all-that-is-left = $!cols - $left - $!band-w - 2 - 2 * $!step - 4;
        $!done-w = ($up-to-the-middle min $all-that-is-left) max (3 * $!step + 5);
        $!bar = $left + $!done-w;
        $!bar2 = $!bar + $!band-w + 1;
        # the key to the shapes: beside the headings where there is room past
        # NEXT, else on a row of its own where the screen is tall or wide
        $!key-at = $!cols - 1 - text-width(TRACK-LEGEND);
        $!key-beside = !$!panel && $!key-at > $!bar2 + 6 * $!step + 8;
    }

    method choose-the-lines-that-show {
        my $at = $!sc.defined ?? (@!names.first({ $_ eq $!sc.name }, :k) // 0) !! 0;
        my $max = ((($!rows * 2) div 5) - 4) max 3;
        $!fits = @!names <= $max ?? @!names.elems !! $max - 1;
        $!first = @!names <= $max ?? 0 !! ((($at - $!fits + 1) max 0) min (@!names - $!fits));
        $!zoom = $!m.zoom && $!sc.defined && @!names.elems > 0;
        if $!zoom { $!first = $at; $!fits = 1 }
    }

    #| Draws the lines and, under them, what the lens is on.  Returns the
    #| row after that.
    method draw(--> Int) {
        self.draw-the-headings;
        self.draw-the-line-of($_) for @!names[$!first ..^ ($!first + $!fits)];
        if @!names > $!fits && !$!zoom {
            my ($above, $below) = $!first, @!names - $!first - $!fits;
            my $counted = ($above ?? "↑ $above above" !! '')
                ~ ($above && $below ?? '   ' !! '')
                ~ ($below ?? "↓ $below below" !! '');
            $!cv.put($!row++, 2, $counted, 'dim');
        }
        unless @!crew { $!cv.put($!row, 2, $_, 'dim', :max($!cols - 3)) for wrap($!empty, $!cols - 3)[0]; $!row++ }
        $!cv.put($!row++, 2, TRACK-LEGEND, 'dim') if self.key-has-a-row-of-its-own;
        $!cv.put($!row, 0, '─' x $!cols, $!m.mode eq 'nav' ?? 'now' !! 'rule');
        $!row++;
        draw-detail($!cv, $!m, $!row, $!cols);
    }

    #| The key to the shapes has a row of its own where it is neither
    #| beside the headings nor in the panel, and the screen is tall or wide.
    method key-has-a-row-of-its-own(--> Bool) {
        !$!panel && !$!key-beside && !$!zoom && ($!rows >= 30 || $!key-at > $!cols div 2) && $!key-at >= 2;
    }

    method draw-the-headings {
        $!cv.put($!row, 2, 'CREW', 'dim');
        $!cv.put($!row, $!bar - 5, 'DONE', 'ok');
        # NOW sits over the middle of the band
        $!cv.put($!row, $!bar + 1 + (($!band-w - 3) div 2 max 0), fit('NOW', $!band-w), 'now');
        $!cv.put($!row, $!bar2 + $!step - 1, 'NEXT', 'wait');
        $!cv.put($!row, $!key-at, TRACK-LEGEND, 'dim') if $!key-beside;
        $!row++;
    }

    #| One agent's line: what it has done, what it is doing between the
    #| bars, and what waits its turn.
    method draw-the-line-of(Str $name) {
        my %z = %!of{$name};
        my $bold = $!sc.defined && $!sc.name eq $name ?? 'bold+' !! '';
        $!cv.put($!row, 2, pad($name, $!nw), $bold ~ (@!crew.first({ .name eq $name }).accent));
        # done: the newest nearest now, the rest counted
        my @shown = self.window(%z<done>, ($!done-w - 5) div $!step, :newest);
        my $col = $!bar - $!step * @shown.elems;
        my $more = "+{%z<done> - @shown}";
        $!cv.put($!row, $col - $!step - $more.chars, $more, 'dim') if %z<done> > @shown;
        for @shown -> $d { self.square($col, $d); $col += $!step }
        # now: side by side between the bars; a still point when there is none
        $!cv.put($!row, $!bar, '│', 'now');
        $!cv.put($!row, $!bar2, '│', 'now');
        my @now = self.window(%z<now>, $!slots);
        $col = $!bar + $!step - 1;
        for @now -> $n { self.square($col, $n); $col += $!step }
        $!cv.put($!row, $!bar + $!step - 1, '·', 'dim') unless @now;
        $!cv.put($!row, $col, "+{%z<now> - @now}", 'dim') if %z<now> > @now;
        # next: what waits its turn, oldest first, the rest counted
        my @q = self.window(%z<next>, ((($!cols - $!bar2 - 7) div $!step) max 1));
        $col = $!bar2 + $!step - 1;
        for @q -> $n { self.square($col, $n); $col += $!step }
        $!cv.put($!row, $col, "+{%z<next> - @q}", 'dim') if %z<next> > @q;
        $!row++;
    }

    #| The cursor is 321's own mark closing on a job: ❮▣❯.  The square
    #| keeps its state's colour; the brackets wear the focus blue.
    method square(Int $col, Crew $c) {
        my ($mark, $tone) = track-mark($c, $!m.tick, :answered(%!zone{$c.id} eq 'done'));
        my $on = $!sc.defined && $c.id eq $!sc.id;
        $!cv.put($!row, $col, $mark, $on ?? 'bold+' ~ (lens-light($c, $!m.clock) || $tone) !! $tone);
        # lit while the arrows are on the lines; dim while the keys have
        # gone into the field, where it still says who the words go to
        # (one lens lit at a time, as 123 has it)
        my $br = $!m.mode eq 'nav' ?? 'bold+now' !! 'dim';
        if $on { $!cv.put($!row, $col - 1, '❮', $br); $!cv.put($!row, $col + 1, '❯', $br) }
    }

    #| As many as fit, around the cursor's own, which is always on the line.
    method window(@all, Int $fit, Bool :$newest --> List) {
        return @all.List if @all <= $fit;
        my $k = $!sc.defined ?? @all.first({ .id eq $!sc.id }, :k) !! Int;
        my $from = $newest ?? @all - $fit !! 0;
        with $k { $from = $k if $k < $from; $from = $k - $fit + 1 if $k >= $from + $fit }
        @all[$from ..^ ($from + $fit)].List;
    }
}

#| Draw the tracklines from $top down, and under them what the lens is on.
#| Returns the row after that.
sub draw-tracks(Canvas $cv, Model $m, @crew, Int $top, Int $rows, Int $cols, Str $empty,
                Bool :$panel = False, Int :$screen = $cols --> Int) is export {
    Tracklines.new(:$cv, :$m, :@crew, :$top, :$rows, :$cols, :$empty, :$panel, :$screen).draw;
}

constant PANEL-FROM is export = 140;

constant PANEL-WIDTH is export = 26;

#| How to move, as the panel lists it: in the flow, on one agent's line
#| alone, on the lines, among the 3 2 1, and at the prompt.
my constant MOVES-IN-THE-FLOW = (
    ('3 2 1', 'choose'),
    ('Enter', 'the first'),
    ('←→↑↓',  'within a part'),
    ('Tab',   'the next part'),
    ('↓',     'say something'),
    ('e',     'the receipt'),
    ('t',     'another view'),
);

my constant MOVES-ON-ONE-LINE = (
    ('3 2 1', 'choose'),
    ('Enter', 'the first'),
    ('←→',    'its other jobs'),
    ('↓',     'say something'),
    ('Esc',   'every line'),
);

my constant MOVES-ON-THE-LINES = (
    ('3 2 1', 'choose'),
    ('Enter', 'the first'),
    ('←→',    'another job'),
    ('↑↓',    'another agent'),
    ('↓',     'say something'),
    ('Tab',   'what waits on you'),
    ('e',     'evidence'),
    ('t',     'table'),
);

my constant MOVES-AMONG-THE-CHOICES = (
    ('↑↓',    'choice'),
    ('Enter', 'do it'),
    ('Esc',   'back'),
);

my constant MOVES-AT-THE-PROMPT = (
    ('Enter', 'send'),
    ('↑',     'the 3 2 1'),
    ('←→',    'another job'),
    ('Esc',   'the lines'),
);

#| The panel at the right of a large screen: the key to the shapes, with
#| the cursor's own picked out; what can be done to the job under the
#| cursor, by its state; and how to move.  Keys while the arrows are on
#| the lines, the same things as words at the prompt.
sub draw-panel(Canvas $cv, Model $m, Int $top, Int $bottom, Int $at, Int $width) is export {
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
    lines(TRACK-LEGEND.split('  ').map({ .split(' ', 2).List }).List, 'dim', 'dim',
          :on({ $_ eq $mine }));
    $row++;
    # what can be done to the job is the 3 2 1 over the prompt; here, how to move
    head('KEYS');
    my @move = $nav && $m.layout eq 'flow' ?? MOVES-IN-THE-FLOW
            !! $nav && $m.zoom              ?? MOVES-ON-ONE-LINE
            !! $nav                         ?? MOVES-ON-THE-LINES
            !! $m.mode eq 'choice'          ?? MOVES-AMONG-THE-CHOICES
            !!                                 MOVES-AT-THE-PROMPT;
    lines(@move, '', 'dim');
}
