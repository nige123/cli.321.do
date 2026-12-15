unit module Do321::Welcome;

#| The welcome: shown the first time Mission Control opens on a machine,
#| and again with '321 tui welcome'.  It tells 321's story with few
#| words, what 321 does: work comes in; an agent takes it on, often
#| several pieces at once; the agent sends each to a harness that can do
#| it, where the runs rise and fall like an equalizer; the results come
#| back to the person, whose lens takes them in.  Then that lens comes to
#| the middle and grows into the brand (the mark large, 321.do, its
#| strapline, the person by name), beats twice, and goes small again
#| onto Mission Control, where it is the lens on the run the keys are on.
#| 123's welcome is possibilities converging on one NOW; 321's is work
#| flowing through agents and harnesses and back to the person.
#|
#| It keeps the rules 123's welcome keeps.  A frame is a pure function of
#| the time since it began, so a slow terminal drops frames and never
#| falls behind, a resize draws the same moment, and a test asks for any
#| moment it likes.  Nothing here reads the clock, the keys, the runs or
#| the network, and nothing is started, approved or changed.  A key ends
#| it and is spent doing so: it reaches nothing under it.
#| DO_321_MOTION=0 shows the brand still; a screen too small for the
#| large mark draws the mark as it is held; a terminal without UTF-8
#| gets plain characters.

use Do321::Term;
use Do321::Palette;
use Do321::JSON :DEFAULT;

#| When each part of the story begins, in milliseconds.  Unhurried, as
#| 123's is: each part has time to be seen before the next begins.
constant STREAM is export = 0;        # work begins to come in
constant LAST-IN is export = 2105;    # the last of it comes in
constant HOME is export = 5100;       # every result is back with the person
constant HERO is export = 5500;       # the person's lens, come to the middle, grows into the brand
constant GROWN is export = HERO + 600;      # ...and is grown
constant WORDS is export = HERO + 500;      # its name
constant PROMISE is export = HERO + 850;    # its strapline
constant NAMED is export = HERO + 1200;     # the person, by name
constant BEAT is export = 2200;       # the heartbeat of the grown mark: one slow cycle of light
constant SHRINK is export = GROWN + 2 * BEAT;   # two beats, then the brand goes small again
constant ARRIVE is export = SHRINK + 400;       # from here Mission Control is drawn, and the mark goes to its place on it
constant WELCOME-END is export = ARRIVE + 700;
constant STILL-END is export = 2500;  # with motion turned down: the brand alone, this long

#| The strapline under the name: the one the site and the help have.
my constant TAGLINE = 'Ready. Set. Do.';
#| What 321 is, under the strapline: Set is also what agents learn, set in over time.
constant LEARNS is export = 'Drive agents that learn while they work.';

#| The agents' colours: distinct hues, none of them the lens's blue, so
#| the blue is the human's alone.
my constant @HUES = <#c678dd #5aa878 #e06c75 #56b6c2 #e0a040 #d19a66 #98c379 #b48ead>;

#| Whether the screen may move: DO_321_MOTION=0 keeps it still, as it
#| keeps every mark on Mission Control still.
sub welcome-motion(--> Bool) is export { (%*ENV<DO_321_MOTION> // '1') ne '0' }

#| Whether this terminal is taken to show more than ASCII.
sub welcome-unicode(--> Bool) is export {
    so ((%*ENV<LC_ALL> // %*ENV<LC_CTYPE> // %*ENV<LANG> // '') ~~ /:i 'utf' '-'? '8'/) || (%*ENV<WT_SESSION> // '') ne '';
}

my sub ease(Num() $p --> Num) { my $q = ($p max 0e0) min 1e0; $q < 0.5e0 ?? 2e0 * $q * $q !! 1e0 - (-2e0 * $q + 2e0) ** 2 / 2e0 }
my sub lerp(Num() $a, Num() $b, Num() $p --> Int) { ($a + ($b - $a) * $p).round.Int }
my sub part(Int $ms, Int $from, Int $to --> Num) { ((($ms - $from) / ($to - $from)).Num max 0e0) min 1e0 }

my %ASCII = '❮' => '<', '❯' => '>', '▣' => '#', '■' => '#', '·' => '.', '░' => ' ', '▪' => '*', '◧' => '?', '◆' => '@', '×' => 'x', '▏' => '|',
    '█' => '#', '▀' => '"', '▄' => '_', '▌' => '#', '▐' => '#', '▛' => '#', '▜' => '#', '▙' => '#', '▟' => '#',
    '▚' => '#', '▞' => '#', '▘' => "'", '▝' => "'", '▖' => '.', '▗' => '.';
my sub glyphs(Str $s, Bool $ascii --> Str) { $ascii ?? $s.comb.map({ %ASCII{$_} // $_ }).join !! $s }

#| The large mark, ❮▣❯, h cells high, drawn as shapes rather than steps:
#| the brackets two strokes of even width meeting at a point, their ends
#| round, as 123 draws its own; and 321's square focus, a square ring
#| about a filled square, as the logo has it.  Each cell is four
#| quarter-blocks, each quarter sampled sixteen times; a quarter is drawn
#| where the shape covers enough of it, and an edge cell is lit as much
#| as the shape covers it, so the edges are soft.  Units: a cell is one
#| wide and two high, as a terminal's cell is.
my sub hero-geometry(Int $h --> Hash) {
    my $R  = $h - 0.4e0;                 # the square's outer half side
    my $sc = ($R * 0.27e0) max 0.9e0;    # a bracket's stroke, heavy as the font draws ❮
    my $b  = $R * 0.86e0 - $sc / 2;      # a bracket's half height, to the middle of its stroke
    my $a  = $b * 0.66e0;                # how far its arms reach back
    my $g  = $R * 0.45e0;                # the space between a bracket and the square
    my $tip = $sc / 2 + 0.15e0;
    my $w = (2 * ($tip + $a + $sc / 2 + $g + $R)).ceiling;
    my $cx = $w / 2;                     # on the middle of the cells, so the brackets are each other's mirror
    $tip = $cx - $R - $g - $sc / 2 - $a;
    %( :$R, :$sc, :$b, :$a, :$tip, :$cx, cy => $h.Num, ring => ($R * 0.17e0) max 0.6e0, core => $R * 0.46e0, :$w );
}

my sub hero-width(Int $h --> Int) { hero-geometry($h)<w> }

#| Distance from a point to a segment.
my sub to-segment(Num $px, Num $py, Num $ax, Num $ay, Num $bx, Num $by --> Num) {
    my ($dx, $dy) = ($bx - $ax, $by - $ay);
    my $t = ((($px - $ax) * $dx + ($py - $ay) * $dy) / ($dx * $dx + $dy * $dy) max 0e0) min 1e0;
    my ($qx, $qy) = ($ax + $t * $dx - $px, $ay + $t * $dy - $py);
    sqrt($qx * $qx + $qy * $qy);
}

my constant QUARTERS = (' ', '▘', '▝', '▀', '▖', '▌', '▞', '▛', '▗', '▚', '▐', '▜', '▄', '▙', '▟', '█');

#| The mark at one height, worked out from its geometry: which part of it
#| a point is in, and each cell of it drawn in quarter blocks.
my class MarkAtAHeight {
    has $.R;
    has $.sc;
    has $.b;
    has $.a;
    has $.tip;
    has $.cx;
    has $.cy;
    has $.ring;
    has $.core;
    has $.w;
    has $!mid;

    submethod TWEAK { $!mid = $!R - $!ring / 2 }

    #| Which part of the mark a point is in: B a bracket, S the square's
    #| ring, C its core, G the space just about the core, where the
    #| heartbeat's glow is; '' none.
    method shape(Num $x, Num $y --> Str) {
        my $lx = $x <= $!cx ?? $x !! 2 * $!cx - $x;      # the brackets are each other's mirror
        if $lx < $!tip + $!a + $!sc {
            my $d = to-segment($lx, $y, $!tip, $!cy, $!tip + $!a, $!cy - $!b) min to-segment($lx, $y, $!tip, $!cy, $!tip + $!a, $!cy + $!b);
            return $d <= $!sc / 2 ?? 'B' !! '';
        }
        # the square focus: how far from the middle, the larger of across and down
        my $d = abs($x - $!cx) max abs($y - $!cy);
        return 'S' if abs($d - $!mid) <= $!ring / 2;
        return 'C' if $d <= $!core;
        $d <= $!core + ($!mid - $!ring / 2 - $!core) * 0.4e0 ?? 'G' !! '';
    }

    #| One cell: a quarter block lit where the mark covers six of a
    #| quarter's sixteen points, and what it is a part of.
    method cell(Int $i, Int $j --> List) {
        my ($mask, $lit, $on, $what, $glow) = 0, 0e0, 0, '', 0;
        for ^4 -> $q {
            my ($hits, $first, $glows) = self!quarter($i, $j, $q);
            $glow += $glows;
            $what ||= $first;
            next unless $hits >= 6;
            $mask +|= 1 +< $q; $lit += $hits / 16; $on++;
        }
        # a cell the shape leaves empty but the glow fills is drawn only as the heart beats
        $what = 'G' if !$mask && $glow >= 32;
        (QUARTERS[$mask], $on ?? ($lit / $on).Num !! 0e0, $what);
    }

    #| One quarter of a cell, sampled four by four: how many points the
    #| mark covers, the first part of it met, and how many are its glow.
    method !quarter(Int $i, Int $j, Int $q --> List) {
        my ($qx, $qy) = $q % 2, $q div 2;
        my ($hits, $what, $glow) = 0, '', 0;
        for ^16 -> $n {
            my ($sy, $sx) = $n div 4, $n % 4;
            my $p = self.shape($i + ($qx + ($sx + 0.5e0) / 4) / 2, 2 * $j + $qy + ($sy + 0.5e0) / 4);
            if $p eq 'G' { $glow++ }
            elsif $p ne '' { $hits++; $what ||= $p }
        }
        ($hits, $what, $glow);
    }
}

my %ART;      # drawn once a height: the welcome asks for the same few many times a second
my sub hero-art(Int $h --> List) {
    return %ART{$h} if %ART{$h}:exists;
    my $mark = MarkAtAHeight.new(|hero-geometry($h));
    my @rows;
    for ^$h -> $j {
        my @cells;
        @cells.push($mark.cell($_, $j)) for ^$mark.w;
        @rows.push(@cells.List);
    }
    %ART{$h} = (@rows.List, $mark.w);
}

#| The mark's blue, as lit as a cell is covered (a soft edge), and lit
#| from above: a little lighter at the top ($f 0), a little deeper at the
#| foot ($f 1), the family blue between.  Where the terminal has not the
#| colours, the plain blue, dim at the edge.
my constant LIGHT = (0x78, 0xc8, 0xff);
my constant DEEP  = (0x44, 0xa4, 0xf2);
my sub lit-blue(Num() $k, Num() $f = 0.5e0, Num() $gain = 1e0 --> Str) {
    return $k >= 0.6e0 ?? 'now' !! 'now+dim' if colour-depth() < 8;
    my $v = (0.6e0 + 0.4e0 * (($k - 0.375e0) / 0.625e0 max 0e0)) * $gain;
    my $g = ($f max 0e0) min 1e0;
    '#' ~ (^3).map({ ((LIGHT[$_] + (DEEP[$_] - LIGHT[$_]) * $g) * $v).round.Int.fmt('%02x') }).join;
}

#| The heartbeat: how lit the mark is at a moment of its beat, 0 at rest
#| and 1 at the height of it, a smooth swell and fall (never a switch).
#| Each part answers it as much as it holds the energy: the core most,
#| the ring less, the brackets least.
sub heartbeat(Int $ms --> Num) is export { (1e0 - cos(2e0 * pi * ($ms % BEAT) / BEAT)) / 2e0 }
my constant %GAIN = C => (0.55e0, 0.45e0), S => (0.8e0, 0.2e0), B => (0.9e0, 0.1e0);
my sub gain(Str $part, Num $beat --> Num) { my ($rest, $swell) = @(%GAIN{$part} // (1e0, 0e0)); $rest + $swell * $beat }

#| How large the brand can be drawn here (cells high), 0 where the screen is too small for it.
my constant TALLEST = 9;    # heroic, not overbearing: 123's welcome holds its lens to the same
my constant LEAST = 5;      # under five cells high the square breaks up: the mark is drawn as it is held
my sub hero-height(Int $rows, Int $cols --> Int) {
    my $h = (($rows * 0.3).Int min TALLEST);
    $h-- while $h >= LEAST && hero-width($h) > $cols - 4;
    $h >= LEAST ?? $h !! 0;
}

#| Where the brand stands: its top row, its height (0 where it cannot be
#| large: the mark as it is held, one row) and the first row under it,
#| where its words are; three rows of them are always kept, so it stands
#| in the same place whatever is said under it.
sub hero-place(Int $rows, Int $cols --> List) is export {
    my $h = hero-height($rows, $cols);
    my $tall = ($h || 1) + 1 + 4;
    my $top = (($rows - $tall) div 2) max 1;
    ($top, $h, $top + ($h || 1) + 1);
}

#| The harnesses the work goes to: three backends 321 has adapters for,
#| and WildMunkAI standing for every other there is or will be.
my constant @HARNESSES = 'Claude Code', 'Codex', 'Gemini', 'WildMunkAI';

#| One piece of work: when it comes in, the agent that takes it on, the
#| harness that agent sends it to, how long it is at work there, and
#| whether it waits on the person a while.  The same every time.
constant WORK-N is export(:TEST) = 24;
my constant IN-TAKES = 400;      # from the top edge to the planner
my constant PLAN-TAKES = 300;    # from the planner to the agent
my constant SENT-TAKES = 300;    # from the agent to the harness
my constant BACK-TAKES = 550;    # from the harness to the pile
#| Work comes in as objectives, and the planner hands each to one agent,
#| or splits it among two or three: most go to one, as they should.
my constant @SPLITS = 1, 2, 1, 3, 1, 2;
my constant @OBJECTIVE = do {
    my @o; my ($k, $i) = 0, 0;
    while $k < WORK-N { my $n = @SPLITS[$i % @SPLITS] min (WORK-N - $k); @o.push($i) for ^$n; $k += $n; $i++ }
    @o.List;
};
sub work(Int $k --> Hash) is export(:TEST) {
    # it comes in slowly at first, then in a burst
    my $o = @OBJECTIVE[$k];
    my $in = 150 + (1950 * ($o / @OBJECTIVE.tail) ** 0.62e0).round.Int;
    my $waits = $k % 6 == 4;
    my $long = 700 + ($k * 263) % 600 + ($waits ?? 300 !! 0);
    my $at = $in + IN-TAKES + PLAN-TAKES + SENT-TAKES;
    %( :$k, :$in, objective => $o, split => @OBJECTIVE.grep(* == $o).elems, agent => ($k * 3) % 5, harness => ($k * 3 + $k div 4) % 4, :$long, :$waits,
       :$at, done => $at + $long, home => $at + $long + BACK-TAKES );
}

#| A colour as light as $f of itself, toward the black of the screen;
#| plain dim where the terminal has not the colours.  Named tones are
#| their palette's hexes; the white of work coming in is the screen's ink.
my constant %TONE = ok => '5aa878', now => '5ab8ff', wait => 'e0a040', bold => 'c9d3e0';
my sub faded(Str $style, Num() $f --> Str) {
    return 'dim' if colour-depth() < 8;
    my $hex = $style.starts-with('#') ?? $style.substr(1) !! %TONE{$style} // 'c9d3e0';
    '#' ~ $hex.comb(2).map({ (:16($_) * $f).round.Int.fmt('%02x') }).join;
}
#| A colour lit toward white by $k: the lens as a result lands in it.
my sub brightened(Str $hex, Num() $k --> Str) {
    '#' ~ $hex.comb(2).map({ my $v = :16($_); ($v + (0xf0 - $v) * ($k max 0e0)).round.Int.fmt('%02x') }).join;
}

my constant SHOWN = 5;        # agents across the top
my constant PILE-ROW = 12;    # results to a row of the pile

#| The flow, top to bottom, as an hourglass: work falling to the agents,
#| each in its own colour, many across the top; from them into the neck,
#| the harnesses, few, where what is at work stands as a bar over each
#| harness's name and rises and falls like an equalizer; and out, as
#| results, spreading into a pile in their agents' colours, over the
#| person's lens.  A mark says its state as on Mission Control, so colour
#| is never the only sign: ▪ work coming in, ▣ at work, ◧ waits on the
#| person, ■ a result.  An agent with more than one piece in hand says
#| how many.  After the last result is home the lens goes to the middle.
my sub flow(Int $t, Int $rows, Int $cols, &put, &centre, &free, @agents) {
    return lens-alone($t, $rows, $cols, &put) if $cols < 60 || $rows < 23;
    FlowScene.new(:$t, :$rows, :$cols, put => &put, centre => &centre, free => &free, :@agents).draw;
}

#| A screen too small for the flow has the person's lens alone, waiting.
my sub lens-alone(Int $t, Int $rows, Int $cols, &put) {
    return unless $t >= 300;
    my ($y, $x) = ($rows div 2, $cols div 2);
    put($y, $x - 1, '❮', 'now+bold');
    put($y, $x, '▣', 'now');
    put($y, $x + 1, '❯', 'now+bold');
}

#| The flow at one moment, on one size of screen: where everything stands,
#| and a method for each layer of the picture.  Top to bottom, an
#| hourglass: the agents across the top, many; the harnesses in the neck,
#| few; what is done spreading out under them; and the person's lens under
#| that, where the field is on Mission Control.  Above the agents, the one
#| that plans: work falls to it, and it hands each objective on, to one
#| agent or split among a few.  It is named where an agent here delegates;
#| nothing here knows one by name.
my class FlowScene {
    has Int $.t;
    has Int $.rows;
    has Int $.cols;
    has &.put;
    has &.centre;
    has &.free;
    has @.agents;

    has $!planner;
    has @!team;
    has $!y0;
    has $!mid;
    has $!dy;       # the planner
    has $!ay;       # the agents' marks; their names under
    has $!base;     # the lowest run at a harness
    has $!hy;       # the harnesses' names
    has $!py;       # the pile, two rows
    has $!ly;       # the person's lens
    has $!dx;
    has @!ax;
    has @!hx;
    has $!pstep;
    has $!px0;
    has @!w;        # the pieces of work
    has %!order;    # where each lands in the pile: in the order it came home
    has $!gone;
    has $!deep;
    has $!fade;

    submethod TWEAK {
        $!planner = @!agents.first({ .<delegates> });
        @!team = @!agents.grep({ !.<delegates> }).List;
        $!y0 = (($!rows - 23) div 2) max 0;
        $!mid = $!rows div 2;
        $!dy = $!y0 + 2;
        $!ay = $!y0 + 5;
        $!base = $!y0 + 12;
        $!hy = $!y0 + 13;
        $!py = $!y0 + 16;
        $!ly = $!y0 + 19;
        $!dx = $!cols div 2;
        @!ax = (^SHOWN).map({ lerp($!cols * 0.08, $!cols * 0.92, $_ / (SHOWN - 1)) });
        @!hx = (^@HARNESSES).map({ lerp($!cols / 2 - 16.5, $!cols / 2 + 16.5, $_ / (@HARNESSES - 1)) });
        $!pstep = (($!cols - 20) div PILE-ROW) min 5;
        $!px0 = ($!cols - $!pstep * (PILE-ROW - 1)) div 2;
        @!w = (^WORK-N).map(&work);
        for @!w.sort(*.<home>).kv -> $n, %p { %!order{%p<k>} = $n }
        $!gone = ease(part($!t, HOME, HERO - 100));
        $!deep = colour-depth() >= 8;
        $!fade = $!gone > 0e0;
    }

    method slot(Int $n --> List) { ($!py + $n div PILE-ROW, $!px0 + $!pstep * ($n % PILE-ROW)) }

    #| An agent's colour: its own where it has one, else the welcome's.
    method hue-of(Int $a --> Str) { (@!team[$a] // {})<hue> || @HUES[$a % @HUES] }

    method draw {
        self.draw-the-work unless $!gone >= 1e0;
        self.draw-the-person;
        self.say-what-is-happening;
    }

    method draw-the-work {
        self.draw-lanes if $!deep && !$!fade;
        self.draw-harness($_, @HARNESSES[$_]) for ^@HARNESSES;
        self.draw-what-moves;
        self.draw-pile;
        self.draw-planner;
        # the agents last, so what moves passes under them
        self.draw-agent($_) for ^SHOWN;
    }

    #| The lanes: faint, the way work falls to each agent, and the way
    #| from an agent to a harness lit, faintly, while work is on it.
    method draw-lanes {
        &!put($_, $!dx, '┆', faded('bold', 0.18e0)) for 0 ..^ ($!dy - 1);
        for ^SHOWN -> $a { &!put($_, @!ax[$a], '┆', faded('bold', 0.18e0)) for ($!dy + 1) ..^ ($!ay - 1) }
        for @!w -> %p {
            next unless $!t >= %p<in> + IN-TAKES && $!t < %p<in> + IN-TAKES + PLAN-TAKES;
            for 0, 1/5 ... 1 -> $q { &!put(lerp($!dy + 1, $!ay - 1, $q), lerp($!dx, @!ax[%p<agent>], $q), '·', faded(self.hue-of(%p<agent>), 0.22e0)) }
        }
        for @!w -> %p {
            next unless $!t >= %p<in> + IN-TAKES + PLAN-TAKES && $!t < %p<at>;
            for 0, 1/6 ... 1 -> $q {
                &!put(lerp($!ay + 2, $!base - 3, $q), lerp(@!ax[%p<agent>], @!hx[%p<harness>], $q), '·', faded(self.hue-of(%p<agent>), 0.22e0));
            }
        }
    }

    #| How many pieces are at work at a harness at a moment.
    method busy-at(Int $h, Int $tt) { @!w.grep({ .<harness> == $h && $tt >= .<at> && $tt < .<done> }).elems }

    #| A harness: its name, and the equalizer over it: what is at work at
    #| this harness now, a bar rising from its name, four high at most.
    method draw-harness(Int $h, Str $name) {
        &!put($!hy, @!hx[$h] - ($name.chars div 2), $name, $!fade ?? 'dim' !! '');
        my @at = @!w.grep({ .<harness> == $h && $!t >= .<at> && $!t < .<done> }).head(4);
        # the peak cap, as on a meter: where the bar last reached,
        # falling back a place every 350ms
        my $peak = ((0, 50 ... 1600).map({ self.busy-at($h, $!t - $_) - $_ / 350 }).max.floor max @at.elems) min 4;
        &!put($!base - $peak, @!hx[$h], '▁', 'dim') if $peak >= 1 && !$!fade;
        for @at.kv -> $s, %p {
            my $waiting = %p<waits> && $!t < %p<at> + 500;
            &!put($!base - $s, @!hx[$h], $waiting ?? '◧' !! '▣', $waiting ?? 'wait' !! self.hue-of(%p<agent>));
        }
    }

    #| Where a piece of work is at a moment, and how it looks there.
    method at(%p, Int $tt --> List) {
        my $hue = self.hue-of(%p<agent>);
        my $ax = @!ax[%p<agent>];
        # an objective falls to the planner whole, then goes out in parts
        if $tt >= %p<in> && $tt < %p<in> + IN-TAKES {
            return (lerp(0, $!dy - 1, ease(part($tt, %p<in>, %p<in> + IN-TAKES))), $!dx, '▪', 'bold');
        }
        my $handed = %p<in> + IN-TAKES + PLAN-TAKES;
        if $tt >= %p<in> + IN-TAKES && $tt < $handed {
            my $q = ease(part($tt, %p<in> + IN-TAKES, $handed));
            return (lerp($!dy + 1, $!ay - 1, $q), lerp($!dx, $ax, $q), '▪', $hue);
        }
        if $tt >= $handed && $tt < %p<at> {
            my $q = ease(part($tt, $handed, %p<at>));
            return (lerp($!ay + 2, $!base - 3, $q), lerp($ax, @!hx[%p<harness>], $q), '▣', $hue);
        }
        if $tt >= %p<done> && $tt < %p<home> {
            my $q = ease(part($tt, %p<done>, %p<home>));
            my ($sy, $sx) = self.slot(%!order{%p<k>});
            return (lerp($!hy + 1, $sy, $q), lerp(@!hx[%p<harness>], $sx, $q), '■', $hue);
        }
        ();
    }

    #| What moves leaves a short tail of light, fading to the dark, on
    #| cells nothing else is drawn on; then the marks themselves.
    method draw-what-moves {
        my @heads = @!w.map({ $(self.at($_, $!t)) }).grep(*.elems);
        my %head;
        %head{"{.[0]},{.[1]}"} = True for @heads;
        self.draw-tail-of($_, %head) for @!w;
        &!put(.[0], .[1], .[2], .[3]) for @heads;
    }

    method draw-tail-of(%p, %head) {
        for (45, 0.5e0), (90, 0.28e0), (135, 0.14e0) -> ($back, $f) {
            my @a = self.at(%p, $!t - $back);
            next unless @a;
            my @now = self.at(%p, $!t);
            next if @now && @now[0] == @a[0] && @now[1] == @a[1];
            next if %head{"{@a[0]},{@a[1]}"} || !(&!free(@a[0], @a[1]));
            &!put(@a[0], @a[1], '·', faded(@a[3], $f));
        }
    }

    #| The pile: what is done, in its agent's colour, where it landed.
    method draw-pile {
        for @!w.grep({ $!t >= .<home> }) -> %p {
            my ($sy, $sx) = self.slot(%!order{%p<k>});
            &!put($sy, $sx, '■', $!fade ?? 'dim' !! self.hue-of(%p<agent>));
        }
    }

    #| The planner: lit while it holds an objective, and saying how it
    #| was split as it hands it on.
    method draw-planner {
        my @now = @!w.grep({ $!t >= .<in> + IN-TAKES - 80 && $!t < .<in> + IN-TAKES + PLAN-TAKES });
        my $lit = so @now;
        # a mark of its own: the brackets are the person's lens alone
        &!put($!dy, $!dx, '◆', $!fade ?? 'dim' !! $lit ?? 'bold+now' !! 'now');
        my $who = $!planner.defined ?? $!planner<name> !! 'plans';
        &!put($!dy, $!dx + 3, $who, $!fade ?? 'dim' !! 'now');
        return unless @now && !$!fade;
        my $n = @now[0]<split>;
        &!put($!dy, $!dx + 4 + $who.chars, $n == 1 ?? '→ one agent' !! "→ $n agents", 'dim');
    }

    #| An agent: its mark, how many pieces it has in hand, and its name.
    method draw-agent(Int $a) {
        my $hue = self.hue-of($a);
        my $held = @!w.grep({ .<agent> == $a && $!t >= .<in> + IN-TAKES + PLAN-TAKES && $!t < .<done> }).elems;
        # the more it has in hand, the brighter it is
        my $glow = $!deep ?? faded($hue, (0.55e0 + 0.15e0 * $held) min 1e0) !! $hue;
        &!put($!ay, @!ax[$a], '■', $!fade ?? 'dim' !! $held >= 3 ?? "bold+$glow" !! $glow);
        &!put($!ay, @!ax[$a] + 2, "×$held", 'dim') if $held > 1 && !$!fade;
        my $name = (@!team[$a] // {})<name> // '';
        &!put($!ay + 1, @!ax[$a] - ($name.chars div 2), $name, $!fade ?? 'dim' !! $hue) if $name ne '';
    }

    #| The person: the lens under the pile, taking the results in, then
    #| going to the middle, where it grows into the brand.
    method draw-the-person {
        # a result landing lights the lens, a moment, then it settles
        my $k = @!w.map({ $!t >= .<home> && $!t < .<home> + 350 ?? 1e0 - ($!t - .<home>) / 350 !! 0e0 }).max;
        my $go = ease(part($!t, HOME, HERO));
        my ($y, $x) = (lerp($!ly, $!mid, $go), $!cols div 2);
        return unless $!t >= 300;
        my $br = $!deep && $k > 0e0 ?? 'bold+' ~ brightened('5ab8ff', 0.35e0 * $k) !! 'now+bold';
        &!put($y, $x - 1, '❮', $br);
        &!put($y, $x, '▣', $!deep && $k > 0e0 ?? 'bold+' ~ brightened('5ab8ff', 0.8e0 * $k) !! $k > 0e0 || $go > 0e0 ?? 'now+bold' !! 'now');
        &!put($y, $x + 1, '❯', $br);
        &!put($y + 1, $x - 1, 'you', 'dim') if $go == 0e0;
    }

    #| One line under it all that says what is going on.
    method say-what-is-happening {
        my $say = $!t < 1300 ?? 'Work comes in.'
            !! $!t < 2300 ?? ($!planner.defined ?? "{$!planner<name>} plans it: one agent, or a few at once." !! 'It is planned: one agent, or a few at once.')
            !! $!t < 3600 ?? 'Agents take it on, on the harness that can do it.'
            !! $!t < HOME ?? 'The results come back to you.' !! '';
        &!centre($!y0 + 22, $say, 'dim') if $say ne '' && $!t >= 300;
    }
}

#| The frame of the welcome at $ms.  $still draws the brand alone.
#| $name, where known, is the person's, said in the welcome.
sub welcome-frame(Int $ms, Int $rows, Int $cols, Str :$name = '', :@agents = (), Bool :$still = False, Bool :$ascii = !welcome-unicode() --> Canvas) is export {
    my $cv = Canvas.new(:$rows, :$cols);
    my ($y0, $x0) = ($rows div 2, $cols div 2);
    my sub put(Int $r, Int $c, Str $s, Str $style = '') { $cv.put($r, $c, glyphs($s, $ascii), $style) if $c >= 0 }
    my sub centre(Int $r, Str $s, Str $style = '') { put($r, (($cols - $s.chars) div 2) max 0, $s, $style) }
    my sub held(Int $y) { put($y, $x0 - 1, '❮', 'now+bold'); put($y, $x0, '▣', 'now'); put($y, $x0 + 1, '❯', 'now+bold') }
    my $t = $still ?? ARRIVE - 1 !! $ms;

    if $t < HERO {
        my sub free(Int $r, Int $c --> Bool) { 0 <= $r < $rows && 0 <= $c < $cols && $cv.grid[$r][$c][0] eq ' ' }
        flow($t, $rows, $cols, &put, &centre, &free, @agents);
        return $cv;
    }

    # the brand: the mark grown large, then its name and its promise under it
    my ($place, $full, $under) = hero-place($rows, $cols);
    my $grow = $still ?? 1e0 !! ease(part($t, HERO, GROWN)) - ease(part($t, SHRINK, ARRIVE));
    my $h = $full ?? lerp(1, $full, $grow) !! 0;
    my $words = $still || ($t >= WORDS && $t < SHRINK);
    # the heart beats while the mark stands grown, and never with motion turned down
    my $beat = $still || $t < GROWN || $t >= SHRINK ?? 0e0 !! heartbeat($t - GROWN);
    my $top = $place + ((($full || 1) - ($h >= LEAST ?? $h !! 1)) div 2);     # growing about its middle
    if $h >= LEAST { draw-the-mark-large($h, $full, $top, $beat, $cols, &put) }
    else {
        # too small to be drawn large, or going small: the mark as the person will hold it
        held($words ?? $top !! $y0);
    }
    say-the-brand-words($under, $name, $t, $still, &centre) if $words;
    $cv;
}

#| The mark drawn $h rows high from $top, its rows lit by how high they
#| stand and, at its full height, by the beat of its heart.
sub draw-the-mark-large($h, $full, $top, $beat, $cols, &put) {
    my ($art, $w) = hero-art($h);
    my $left = ($cols - $w) div 2;
    for $art.kv -> $j, @cells {
        draw-a-row-of-the-mark($top + $j, $left, $j / ($h - 1), @cells, $h == $full, $beat, &put);
    }
}

sub draw-a-row-of-the-mark($y, $left, $up, @cells, Bool $at-full, $beat, &put) {
    for @cells.kv -> $x, ($ch, $k, $part) {
        if $part eq 'G' {
            # the glow about the core: shaded, and only near the height of a beat
            put($y, $left + $x, '░', lit-blue(1e0, $up, 0.2e0 + 0.25e0 * $beat)) if $beat > 0.4e0 && colour-depth() >= 8;
            next;
        }
        next if $ch eq ' ';
        put($y, $left + $x, $ch, lit-blue($k, $up, $at-full ?? gain($part, $beat) !! 1e0));
    }
}

#| Under the mark: its name, then its promise and what it learns, then the person welcomed by name.
sub say-the-brand-words($r, Str $name, $t, Bool $still, &centre) {
    centre($r, '321.do', 'brand');
    centre($r + 1, TAGLINE, 'dim') if $still || $t >= PROMISE;
    centre($r + 2, LEARNS, 'dim') if $still || $t >= PROMISE + 150;
    centre($r + 3, "Welcome, $name.", 'ok') if $name ne '' && ($still || $t >= NAMED);
}

#| The arrival: over Mission Control, already drawn, the mark goes from
#| where the brand stood to the lens on the run the keys are on, or to
#| the mark in the header where no run is lit, and is that at the end.
sub welcome-arrive(Canvas $cv, Int $ms --> Canvas) is export {
    return $cv if $ms >= WELCOME-END;
    my ($ty, $tx) = (-1, -1);
    for 2 ..^ $cv.rows -> $r {
        my $line = $cv.line($r);
        with $line.index('❮') -> $i {
            if $line.substr($i + 2, 1) eq '❯' { ($ty, $tx) = ($r, $i); last }
        }
    }
    ($ty, $tx) = (0, 0) if $ty < 0 && $cv.line(0).starts-with('❮▣❯');
    return $cv if $ty < 0;
    my $mid = $cv.grid[$ty][$tx + 1];
    my ($mark, $tone) = $ty == 0 ?? ('▣', 'brand') !! ($mid[0], $mid[1]);
    my $p = ease(part($ms, ARRIVE, WELCOME-END));
    my ($y, $x) = (lerp($cv.rows div 2, $ty, $p), lerp($cv.cols div 2 - 1, $tx, $p));
    $cv.put($ty, $tx, '   ') unless $y == $ty && $x == $tx;     # one mark on the screen, the one on its way
    $cv.put($y, $x, '❮', 'now+bold');
    $cv.put($y, $x + 1, $mark, $tone);
    $cv.put($y, $x + 2, '❯', 'now+bold');
    $cv;
}

#| The welcome as it is being shown: when it began, whether it is still
#| (motion turned down), and whether a key has ended it.
class WelcomeShow is export {
    has Num $.began = now.Num;
    has Bool $.still = !welcome-motion();
    has Bool $.skipped is rw = False;
    has Str $.name = '';
    has @.agents;

    method ms(Num() $now = now.Num --> Int) { (($now - $!began) * 1000).round.Int }
    method end(--> Int) { $!still ?? STILL-END !! WELCOME-END }
    #| Over once a key has been pressed or its time is up: the screen is the person's.
    method over(Num() $now = now.Num --> Bool) { $!skipped || self.ms($now) >= self.end }
    #| A key while it plays ends it, and is spent doing so: it reaches
    #| nothing under it, so it cannot act on whatever the lens is on.
    method key() { $!skipped = True }

    #| The frame of this moment: the welcome, then the screen it arrives
    #| on (&screen draws Mission Control as it is); the screen alone once
    #| it is over.
    method frame(Num() $now, Int $rows, Int $cols, &screen --> Canvas) {
        my $ms = self.ms($now);
        return screen() if self.over($now);
        return welcome-frame($ms, $rows, $cols, :$!name, :@!agents, :still) if $!still;
        $ms < ARRIVE ?? welcome-frame($ms, $rows, $cols, :$!name, :@!agents) !! welcome-arrive(screen(), $ms);
    }
}

#| The mark the first welcome leaves, so it is shown once on a machine.
my sub mark-file(--> IO::Path) {
    (%*ENV<DO_321_HOME> ?? %*ENV<DO_321_HOME>.IO !! $*HOME.add('.321')).add('welcomed');
}

#| Whether this machine has not been welcomed yet.
sub welcome-owed(--> Bool) is export { !mark-file().e }

#| The welcome has been shown here.
sub welcome-given() is export {
    try {
        my $f = mark-file();
        $f.parent.mkdir unless $f.parent.e;
        $f.spurt('');
    }
}

#| What the person is called here, for the welcome: their login name.
sub welcome-name(--> Str) is export {
    my $n = (%*ENV<USER> // %*ENV<USERNAME> // '').trim;
    $n ~~ / ^ <[\w .-]> ** 1..32 $ / ?? $n !! '';
}

#| The agents the welcome names, up to five: the ones the person has
#| named in their trust file first, then the registry they synced, each
#| with its colour where the registry gives one.  Read as data, never
#| loaded; nothing here knows any agent by name.  None is fine: the
#| welcome's agents are then coloured marks without names.
sub welcome-agents(IO::Path $home --> List) is export {
    my sub doc(IO::Path $f) { $f.e ?? (try parse-json($f.slurp)) !! Any }
    my $reg = doc($home.add('registry').add('agents.json'));
    my @reg = $reg ~~ Associative ?? @($reg<agents> // []).grep(Associative) !! ();
    my %hue = @reg.map({ (.<id> // '').Str => (.<color> // '').Str });
    my $trust = doc($home.add('trust.json'));
    my @named = $trust ~~ Associative ?? ($trust<aliases> // {}).sort(*.key).map({ %( name => .key.Str, id => .value.Str ) }) !! ();
    my @all = |@named, |@reg.map({ %( name => (.<name> // '').Str, id => (.<id> // '').Str ) });
    # whether an agent delegates is its package's word, read where the
    # trust file says the package is
    my sub delegates(Str $id --> Bool) {
        return False unless $trust ~~ Associative && $id.contains('/');
        my ($pub, $nm) = $id.split('/', 2);
        my $path = ((($trust<publishers> // {}){$pub} // {})<packages> // {}){$nm}<path> // (($trust<local> // {}){$nm} // {})<path> // '';
        return False if $path eq '';
        my $m = doc($path.IO.add('agent.json'));
        so $m ~~ Associative && $m<delegates> ~~ Associative;
    }
    my %seen;
    my @out;
    my $planner = False;
    for @all -> %a {
        next unless %a<name> ~~ / ^ <[\w .-]> ** 1..6 $ /;
        next if %seen{%a<id> || %a<name>}++;
        my $hue = %hue{%a<id>} // '';
        my $d = delegates(%a<id>);
        next if $d && $planner;
        next if !$d && @out.grep({ !.<delegates> }) == 5;
        $planner ||= $d;
        @out.push(%( name => %a<name>, hue => ($hue ~~ / ^ '#' <xdigit> ** 6 $ / ?? $hue.lc !! ''), |($d ?? (delegates => True) !! ()) ));
    }
    @out.List;
}
