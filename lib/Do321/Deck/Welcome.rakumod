unit module Do321::Deck::Welcome;

#| The welcome: shown the first time Mission Control opens on a machine,
#| and again with '321 tui welcome'.  It is the launch the site opens
#| on: three rockets on the sea at night, each a harness with its name
#| down its side, ❮▣❯ on its body and the same crew of agents together in
#| its window, pulsing out of step; a countdown, rocket 3 away first, then
#| 2, then 1, each flying clean off the top of the screen, and then each
#| coming back down onto its pad in the same order.  Your agents, your
#| harness.  Then the brand grows in the middle (the mark large,
#| 321·do, its strapline, the person by name), beats twice and goes small
#| again onto Mission Control, where it is the lens on the run the keys
#| are on.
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

use Do321::Deck::Terminal;
use Do321::Screen::Palette;
use Do321::JSON :DEFAULT;

#| When each part of the story begins, in milliseconds.  Unhurried, as
#| 123's is: each part has time to be seen before the next begins.
constant HERO is export = 7000;       # the rockets down again, the brand grows in the middle
constant GROWN is export = HERO + 600;      # ...and is grown
constant WORDS is export = HERO + 500;      # its name
constant PROMISE is export = HERO + 850;    # its strapline
constant NAMED is export = HERO + 1200;     # the person, by name
constant BEAT is export = 2200;       # the heartbeat of the grown mark: one slow cycle of light
constant SHRINK is export = GROWN + 2 * BEAT;   # two beats, then the brand goes small again
# from here Mission Control is drawn, and the mark goes to its place on it
constant ARRIVE is export = SHRINK + 400;
constant WELCOME-END is export = ARRIVE + 700;
constant STILL-END is export = 2500;  # with motion turned down: the brand alone, this long

#| The strapline under the name: the one the site and the help have.
my constant TAGLINE = 'Ready. Set. Do.';
#| What 321 is, under the strapline: Set is also what agents learn, set in over time.
constant MISSIONS is export = 'Launch Agent Missions';

#| The agents' colours: distinct hues, none of them the lens's blue, so
#| the blue is the human's alone.
my constant @HUES = <#c678dd #5aa878 #e06c75 #56b6c2 #e0a040 #d19a66 #98c379 #b48ead>;

#| Whether the screen may move: DO_321_MOTION=0 keeps it still, as it
#| keeps every mark on Mission Control still.
sub welcome-motion(--> Bool) is export { (%*ENV<DO_321_MOTION> // '1') ne '0' }

#| Whether this terminal is taken to show more than ASCII.
sub welcome-unicode(--> Bool) is export {
    my $locale = %*ENV<LC_ALL> // %*ENV<LC_CTYPE> // %*ENV<LANG> // '';
    so ($locale ~~ /:i 'utf' '-'? '8'/) || (%*ENV<WT_SESSION> // '') ne '';
}

my sub ease(Num() $p --> Num) {
    my $q = ($p max 0e0) min 1e0;
    $q < 0.5e0 ?? 2e0 * $q * $q !! 1e0 - (-2e0 * $q + 2e0) ** 2 / 2e0;
}
my sub lerp(Num() $a, Num() $b, Num() $p --> Int) { ($a + ($b - $a) * $p).round.Int }
my sub part(Int $ms, Int $from, Int $to --> Num) { ((($ms - $from) / ($to - $from)).Num max 0e0) min 1e0 }

my %ASCII =
    '❮' => '<',
    '❯' => '>',
    '▣' => '#',
    '■' => '#',
    '·' => '.',
    '░' => ' ',
    '▪' => '*',
    '◧' => '?',
    '◆' => '@',
    '×' => 'x',
    '▏' => '|',
    '█' => '#',
    '▀' => '"',
    '▄' => '_',
    '▌' => '#',
    '▐' => '#',
    '▛' => '#',
    '▜' => '#',
    '▙' => '#',
    '▟' => '#',
    '▚' => '#',
    '▞' => '#',
    '▘' => "'",
    '▝' => "'",
    '▖' => '.',
    '▗' => '.',
    '•' => '*',
    '▲' => '^',
    '◢' => '/',
    '◣' => '\\',
    '▓' => '#',
    '▒' => ':',
    '─' => '-';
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
    %(
        :$R,
        :$sc,
        :$b,
        :$a,
        :$tip,
        :$cx,
        cy   => $h.Num,
        ring => ($R * 0.17e0) max 0.6e0,
        core => $R * 0.46e0,
        :$w,
    );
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
            my $d = to-segment($lx, $y, $!tip, $!cy, $!tip + $!a, $!cy - $!b)
                min to-segment($lx, $y, $!tip, $!cy, $!tip + $!a, $!cy + $!b);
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
my constant %GAIN =
    C => (0.55e0, 0.45e0),
    S => (0.8e0, 0.2e0),
    B => (0.9e0, 0.1e0);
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

# ------------------------------------------------------------ the launch

constant RISE is export = 1800;            # how long a rocket takes to leave the screen
constant AWAY is export = 1700 + RISE;     # the last of them is away: rocket 1 lights at 1700
constant LAND is export = 1600;            # how long a rocket takes to come down onto its pad
my constant BACK = AWAY + 300;             # the first comes back, once the sky has been empty a moment

#| The rockets, as the site draws them: each a harness, its name down its
#| side, the nearest the shore first away and first back.  Where each
#| stands across the screen and the row of its pad (as parts of the
#| screen), when it lights, when it comes back, and how many cells wide
#| it is.
my constant @ROCKETS =
    %(
        number  => 3,
        harness => 'Claude Code',
        across  => 0.617e0,
        pad     => 0.80e0,
        lights  => 500,
        returns => BACK,
        wide    => 9,
    ),
    %(
        number  => 2,
        harness => 'Codex',
        across  => 0.767e0,
        pad     => 0.68e0,
        lights  => 1100,
        returns => BACK + 400,
        wide    => 9,
    ),
    %(
        number  => 1,
        harness => 'Gemini',
        across  => 0.908e0,
        pad     => 0.585e0,
        lights  => 1700,
        returns => BACK + 800,
        wide    => 7,
    );
constant LANDED is export = BACK + 800 + LAND;   # the last is down on its pad
my constant SAID-DO = 1700 + 900;          # when the count says do
my constant CREW = 6;                      # the agents in the window: the same six in every rocket
my constant PULSE = 2600;                  # one slow pulse of an agent's light
my constant HORIZON = 0.56e0;              # where the sea meets the sky, as a part of the screen
my constant TRAIL = 0.25e0;                # how long a plume grows, as a part of the screen
my constant GLASS = '#0d1626';             # the window the crew look out of: night blue glass

#| Whether the screen has the room for the scene, the rockets standing
#| clear of each other; where it has not, the count alone.
my sub scene-fits(Int $rows, Int $cols --> Bool) { $cols >= 74 && $rows >= 20 }

#| A colour as light as $f of itself, toward the black of the screen;
#| plain dim where the terminal has not the colours.
my sub faded(Str $hex, Num() $f --> Str) {
    return 'dim' if colour-depth() < 8;
    '#' ~ $hex.substr(1).comb(2).map({ (:16($_) * ($f max 0e0)).round.Int.fmt('%02x') }).join;
}

#| A colour between two, $p of the way from the first.
my sub between(Str $a, Str $b, Num() $p --> Str) {
    my @a = $a.substr(1).comb(2).map({ :16($_) });
    my @b = $b.substr(1).comb(2).map({ :16($_) });
    '#' ~ (^3).map({ lerp(@a[$_], @b[$_], $p).fmt('%02x') }).join;
}

#| The launch: the scene, or on a screen too small for it, the count alone.
my sub launch(Int $t, Int $rows, Int $cols, &put, &centre, @agents) {
    return the-count-alone($t, $rows, &centre) unless scene-fits($rows, $cols);
    LaunchScene.new(:$t, :$rows, :$cols, put => &put, :@agents).draw;
}

#| The count as the site says it over the rockets: 3 · 2 · 1 · do, each
#| number as its rocket lights.
my sub the-count(Int $t --> Str) {
    my @said = @ROCKETS.grep({ $t >= .<lights> }).map(*.<number>);
    @said.push('do') if $t >= SAID-DO;
    @said.join(' · ');
}

my sub the-count-alone(Int $t, Int $rows, &centre) {
    my $count = the-count($t);
    centre($rows div 2, $count, 'brand') if $count ne '';
}

#| The launch at one moment, on one size of screen: the sea at night,
#| three rockets on their pads leaving in a countdown, 3, then 2, then 1,
#| each flying off the top of the screen with the same crew in its window
#| and coming back down onto its pad; at
#| the left, the count and what it means.  A method for each layer.
my class LaunchScene {
    has Int $.t;
    has Int $.rows;
    has Int $.cols;
    has &.put;
    has @.agents;

    has $!horizon;
    has Bool $!deep;    # whether the terminal has the colours for light and shade
    has $!light;        # how lit the scene is: 1, then down to 0 as it gives way to the brand
    has @!crew;         # the colours of the six at the windows

    submethod TWEAK {
        $!horizon = ($!rows * HORIZON).round.Int;
        $!deep = colour-depth() >= 8;
        $!light = 1e0 - ease(part($!t, LANDED + 300, HERO - 100));
        @!crew = (^CREW).map({ (@!agents[$_] // {})<hue> || @HUES[$_ % @HUES] }).List;
    }

    method draw {
        return if $!light <= 0e0;
        self!draw-the-night;
        for @ROCKETS.reverse -> %r {      # the furthest first: the nearest stands in front
            self!draw-the-pad(%r);
            self!draw-the-fire(%r) if self!burn(%r) > 0e0;
            self!draw-the-rocket(%r);
        }
        self!say-the-count;
    }

    #| A colour as lit as the scene is, and $f of itself.
    method !tone(Str $hex, Num() $f = 1e0 --> Str) { faded($hex, $f * $!light) }

    #| A cell's style: its glyph's colour on a ground, where the terminal has the colours.
    method !on(Str $glyph-hex, Str $ground-hex, Str $more = '' --> Str) {
        return $more if !$!deep;
        ($more ne '' ?? "$more+" !! '') ~ self!tone($glyph-hex) ~ '+on' ~ self!tone($ground-hex);
    }

    #| The stars, the line of the horizon, and the faint waves of the sea.
    method !draw-the-night {
        my $seed = 321;
        my sub next-of(Int $n --> Int) { $seed = ($seed * 1103515245 + 12345) % 2147483648; ($seed div 65536) % $n }
        for ^($!cols * $!horizon div 45) {
            my ($y, $x, $o) = next-of($!horizon - 1), next-of($!cols), 25 + next-of(65);
            &!put($y, $x, $o > 84 ?? '•' !! '·', self!tone('#e8e6df', $o / 100));
        }
        &!put($!horizon, 0, '─' x $!cols, self!tone('#7aa7f0', 0.35e0));
        return unless $!deep;
        # the sea: a few waves catch the light, fewer further out
        for ^($!cols * ($!rows - $!horizon) div 30) {
            my $y = $!horizon + 1 + next-of($!rows - $!horizon - 1);
            my $catch = 0.10e0 + 0.12e0 * ($y - $!horizon) / ($!rows - $!horizon);
            &!put($y, next-of($!cols), '~', self!tone('#7aa7f0', $catch));
        }
    }

    #| Where a rocket is drawn: its middle column, the row of its pad, its
    #| height, whether its name is down its side, and its lowest row now.
    method !where(%r --> Hash) {
        my $x = ($!cols * %r<across>).round.Int;
        my $pad = ($!rows * %r<pad>).round.Int;
        my $nose = (%r<wide> - 1) div 2;
        # the body: the window, a row, the name and a row (where it is named),
        # the number, a row, ❮▣❯, and a row by the fins
        my $window = self!window-rows((%r<wide> - 1) div 2);
        my $named-height = $nose + $window + 1 + %r<harness>.chars + 1 + 5;
        my $named = $pad - $named-height >= 1;      # down its side where, so tall, it stands on the screen
        my $h = $named ?? $named-height !! $nose + $window + 1 + 5;
        my $up = self!height-above-the-pad(%r, $pad + self!trail);
        %( :$x, :$pad, :$nose, :$h, :$named, bottom => $pad - 1 - $up );
    }

    #| How high a rocket stands above its pad now: up and away once it
    #| lights, faster as it goes, until it and its plume have left the top
    #| of the screen ($gone); out of sight while the sky is empty; then down
    #| again, slowing as it comes, until it stands on its pad.
    method !height-above-the-pad(%r, Int $gone --> Int) {
        return 0 if $!t < %r<lights> || $!t >= %r<returns> + LAND;
        return ($gone * part($!t, %r<lights>, %r<lights> + RISE) ** 2).round.Int if $!t < %r<lights> + RISE;
        return $gone if $!t < %r<returns>;
        ($gone * (1e0 - part($!t, %r<returns>, %r<returns> + LAND)) ** 2).round.Int;
    }

    #| How strongly its engine burns now, 0 when it is not: from lighting
    #| until it has gone, and again all the way down until it stands on its pad.
    method !burn(%r --> Num) {
        return part($!t, %r<lights>, %r<lights> + 450) if %r<lights> <= $!t < %r<lights> + RISE;
        return part($!t, %r<returns>, %r<returns> + 250) if %r<returns> <= $!t < %r<returns> + LAND;
        0e0;
    }

    #| Whether it is on its way down.
    method !coming-down(%r --> Bool) { $!t >= %r<returns> }

    #| The longest a plume grows: a rocket high in the sky trails it behind.
    method !trail(--> Int) { ($!rows * TRAIL).round.Int }

    method !draw-the-pad(%r) {
        my %w = self!where(%r);
        &!put(%w<pad>, %w<x> - 3, '▀' x 7, self!tone('#5a6478'));
        # a name that would not fit down its side is written on the water under its pad
        return if %w<named> || %w<pad> + 1 >= $!rows;
        &!put(%w<pad> + 1, %w<x> - %r<harness>.chars div 2, %r<harness>, self!tone('#c9d3e0', 0.8e0));
    }

    #| Once lit: the plume from the engine down to the pad, the smoke
    #| beside the pad, and the light of it on the water.
    method !draw-the-fire(%r) {
        my %w = self!where(%r);
        my ($x, $pad, $b) = %w<x>, %w<pad>, %w<bottom>;
        my $lit = self!burn(%r);
        # going up, the plume trails long behind; coming down, a short burn holds it up
        my $long = ($pad - $b) min (self!coming-down(%r) ?? self!trail div 2 !! self!trail);
        for 1 .. $long -> $d {
            my $f = $d / ($long max 1);
            my ($glyph, $hex) = self!plume-at($f);
            my $wide = $d <= 1 || $f <= 0.3e0 ?? 1 !! 0;
            &!put($b + $d, $x - $wide, $glyph x (2 * $wide + 1), self!tone($hex, $lit * (1e0 - 0.4e0 * $f)));
        }
        &!put($pad, $x - 6, '░░░', self!tone('#cfd3dc', 0.45e0 * $lit));
        &!put($pad, $x + 4, '░░░', self!tone('#cfd3dc', 0.4e0 * $lit));
        return unless $!deep;
        # the light of it on the water: ripples, longer and fainter further from the pad
        for $pad + 1 ..^ $!rows -> $y {
            my $d = $y - $pad;
            next unless $d %% 2;
            my $half = ($d div 3) + ($y + $x) % 2;
            my $fade = $lit * 0.55e0 * (1e0 - $d / ($!rows - $pad));
            &!put($y, $x - $half, '─' x (2 * $half + 1), self!tone('#f0b35a', $fade));
        }
    }

    #| The plume $f of the way down from the engine: white hot at the
    #| engine, cooling to orange and thinning to smoke at its end.
    method !plume-at($f --> List) {
        return ('█', '#fff6dd') if $f <= 0.25e0;
        return ('▓', '#ffd27a') if $f <= 0.5e0;
        return ('▒', '#f0a040') if $f <= 0.8e0;
        ('░', '#f0a040');
    }

    #| The colour of the body across it, light at the left, shaded at the right, as the site's.
    method !body-at(Int $dx, Int $half --> Str) {
        my $p = ($dx + $half) / (2 * $half);
        my $hex = $p <= 0.45e0
            ?? between('#9fb9e6', '#e6e3da', $p / 0.45e0)
            !! between('#e6e3da', '#b8b4aa', ($p - 0.45e0) / 0.55e0);
        $dx > 0 ?? between($hex, '#000000', 0.22e0) !! $hex;
    }

    #| A rocket: its nose, its body, the crew in its window, its harness
    #| down its side, its number and ❮▣❯, its fins and its engine.
    method !draw-the-rocket(%r) {
        my %w = self!where(%r);
        my ($x, $b, $nose) = %w<x>, %w<bottom>, %w<nose>;
        my $half = (%r<wide> - 1) div 2;
        my $top = $b - %w<h> + 1;
        my $body = $top + $nose;
        &!put($top, $x, '▲', $!deep ?? self!tone('#e6e3da') !! '');
        for 1 ..^ $nose -> $j { self!draw-a-row-of-the-body($top + $j, $x, $j, :sloped) }
        self!draw-a-row-of-the-body($_, $x, $half) for $body .. $b - 1;
        self!draw-the-window($body, $x, $half);
        my @letters = %w<named> ?? %r<harness>.comb !! ();
        my $named-from = $body + self!window-rows($half) + 1;
        my $under = $named-from + (@letters ?? @letters.elems + 1 !! 0);
        self!write-down-its-side(@letters, $named-from, $x, $half, $under);
        &!put($under, $x, ~%r<number>, self!on('#0c0c0d', self!body-at(0, $half), 'bold'));
        self!draw-the-mark-on-it($under + 2, $x, $half);
        for ($b - 2, '◢', '◣'), ($b - 1, '█', '█') -> ($y, $l, $r) {
            &!put($y, $x - $half - 1, $l, $!deep ?? self!tone('#4f7fd1') !! '');
            &!put($y, $x + $half + 1, $r, $!deep ?? self!tone('#3b63a8') !! '');
        }
        &!put($b, $x - 1, '▀▀▀', $!deep ?? self!tone('#6a7080') !! 'dim');
    }

    #| The harness's name down the middle of the body from $body, over its number.
    #| Without the colours for a ground the body is solid, so the gaps in
    #| the name, and under it, are cut out of it, and it reads as words.
    method !write-down-its-side(@letters, Int $body, Int $x, Int $half, Int $under) {
        my $style = self!on('#101014', self!body-at(0, $half), 'bold');
        for @letters.kv -> $i, $ch {
            next if $ch eq ' ' && $!deep;
            &!put($body + $i, $x, $ch, $style);
        }
        return if $!deep || !@letters;
        &!put($_, $x, ' ') for $body + @letters.elems ..^ $under;
    }

    #| 321's mark across the body, under the number: each rocket is 321's.
    method !draw-the-mark-on-it(Int $y, Int $x, Int $half) {
        for ('❮', -1), ('▣', 0), ('❯', 1) -> ($glyph, $dx) {
            &!put($y, $x + $dx, $glyph, self!on('#2a6fd6', self!body-at($dx, $half), 'bold'));
        }
    }

    #| A row of the body $half cells each side of its middle; a row of the
    #| nose slopes in at its ends.
    method !draw-a-row-of-the-body(Int $y, Int $x, Int $half, Bool :$sloped = False) {
        for -$half .. $half -> $dx {
            my $end = $sloped && $dx.abs == $half;
            my $glyph = $end ?? ($dx < 0 ?? '◢' !! '◣') !! $!deep ?? ' ' !! '█';
            my $style = !$!deep ?? ''
                     !! $end    ?? self!tone(self!body-at($dx, $half))
                     !!            'on' ~ self!tone(self!body-at($dx, $half));
            &!put($y, $x + $dx, $glyph, $style);
        }
    }

    #| How many abreast the crew sit: a cell apart, with a cell of glass
    #| between the outermost and the body, since a terminal draws ■ a
    #| little wider than its cell; three on a wide rocket, two on a narrow.
    method !abreast(Int $half --> Int) { $half - 1 }

    #| How many rows the window takes for the six.
    method !window-rows(Int $half --> Int) { (CREW / self!abreast($half)).ceiling }

    #| The window at the top of the body, a cell in from each side of it,
    #| with the whole crew in it together on the dark glass.
    method !draw-the-window(Int $top, Int $x, Int $half) {
        my $left = $x - $half + 1;
        for ^self!window-rows($half) -> $row {
            &!put($top + $row, $left, ' ' x (2 * $half - 1), $!deep ?? 'on' ~ self!tone(GLASS) !! '');
        }
        my $abreast = self!abreast($half);
        for ^CREW -> $i {
            my ($row, $col) = $i div $abreast, $i % $abreast;
            &!put($top + $row, $left + 1 + 2 * $col, '■', self!lit-in-the-window($i));
        }
    }

    #| Agent $i as lit now, in its own time so they never pulse in step,
    #| and glowing on the glass about it as it brightens.
    method !lit-in-the-window(Int $i --> Str) {
        my $k = self!pulse($i);
        return $k > 0.6e0 ?? 'bold' !! 'dim' unless $!deep;
        self!tone(@!crew[$i], $k) ~ '+on' ~ self!tone(between(GLASS, @!crew[$i], 0.3e0 * $k));
    }

    #| How lit agent $i is now: full, down to a third, and back, slowly.
    method !pulse(Int $i --> Num) {
        my $phase = (($!t - $i * 420) % PULSE) / PULSE;
        0.3e0 + 0.7e0 * (1e0 + cos(2e0 * pi * $phase)) / 2e0;
    }

    #| At the left, over the water: the count, what it means, and the crew by name.
    method !say-the-count {
        my $x = ($!cols * 0.06).round.Int max 2;
        my $y = ($!horizon - 5) max 1;
        my $count = the-count($!t);
        # 321·do as it is counted: in the brand's blue, as its name is under the mark
        &!put($y, $x, $count, $!deep ?? 'bold+' ~ self!tone('#' ~ colour-hex('blue')) !! 'brand') if $count ne '';
        return if $!t < @ROCKETS[1]<lights>;
        &!put($y + 2, $x, 'Your agents. Your harness.', $!deep ?? self!tone('#c9d3e0', 0.75e0) !! 'dim');
        my @named = @!agents.grep({ (.<name> // '') ne '' }).head(CREW);
        my $at = $x;
        for @named.kv -> $i, %a {
            &!put($y + 3, $at, '■', $!deep ?? self!tone(@!crew[$i], self!pulse($i)) !! '');
            &!put($y + 3, $at + 2, %a<name>, $!deep ?? self!tone('#c9d3e0', 0.75e0) !! 'dim');
            $at += %a<name>.chars + 4;
        }
    }
}

#| The frame of the welcome at $ms.  $still draws the brand alone.
#| $name, where known, is the person's, said in the welcome.
sub welcome-frame(Int $ms, Int $rows, Int $cols, Str :$name = '', :@agents = (), Bool :$still = False,
                  Bool :$ascii = !welcome-unicode() --> Canvas) is export {
    my $cv = Canvas.new(:$rows, :$cols);
    my ($y0, $x0) = ($rows div 2, $cols div 2);
    my sub put(Int $r, Int $c, Str $s, Str $style = '') { $cv.put($r, $c, glyphs($s, $ascii), $style) if $c >= 0 }
    my sub centre(Int $r, Str $s, Str $style = '') { put($r, (($cols - $s.chars) div 2) max 0, $s, $style) }
    my $t = $still ?? ARRIVE - 1 !! $ms;
    my sub held(Int $y) {
        put($y, $x0 - 1, '❮', 'now+bold');
        put($y, $x0, '▣', 'now');
        put($y, $x0 + 1, '❯', 'now+bold');
    }

    if $t < HERO {
        launch($t, $rows, $cols, &put, &centre, @agents);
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
        if $part eq 'G' { draw-the-glow($y, $left + $x, $up, $beat, &put); next }
        next if $ch eq ' ';
        put($y, $left + $x, $ch, lit-blue($k, $up, $at-full ?? gain($part, $beat) !! 1e0));
    }
}

#| The glow about the core: shaded, and only near the height of a beat.
my sub draw-the-glow($y, $x, $up, $beat, &put) {
    return unless $beat > 0.4e0 && colour-depth() >= 8;
    put($y, $x, '░', lit-blue(1e0, $up, 0.2e0 + 0.25e0 * $beat));
}

#| Under the mark: its name, then its promise and what it learns, then the person welcomed by name.
sub say-the-brand-words($r, Str $name, $t, Bool $still, &centre) {
    centre($r, '321·do', 'brand');
    centre($r + 1, TAGLINE, 'dim') if $still || $t >= PROMISE;
    centre($r + 2, MISSIONS, 'dim') if $still || $t >= PROMISE + 150;
    centre($r + 3, "Welcome, $name.", 'ok') if $name ne '' && ($still || $t >= NAMED);
}

#| The arrival: over Mission Control, already drawn, the mark goes from
#| where the brand stood to the lens on the run the keys are on, or to
#| the mark in the header where no run is lit, and is that at the end.
sub welcome-arrive(Canvas $cv, Int $ms --> Canvas) is export {
    return $cv if $ms >= WELCOME-END;
    my ($ty, $tx) = where-the-lens-is($cv);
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

#| Where the lens is drawn on Mission Control, under its header: the
#| first ❮ with its ❯ two cells on; (-1, -1) where there is none.
my sub where-the-lens-is(Canvas $cv --> List) {
    for 2 ..^ $cv.rows -> $r {
        my $line = $cv.line($r);
        my $i = $line.index('❮');
        next without $i;
        return ($r, $i) if $line.substr($i + 2, 1) eq '❯';
    }
    (-1, -1);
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

#| The agents the welcome names, up to six, the crew at the rockets'
#| windows: the ones the person has named in their trust file first, then
#| the registry they synced, each with its colour where the registry
#| gives one.  Read as data, never loaded; nothing here knows any agent
#| by name.  None is fine: the crew are then coloured marks without names.
sub welcome-agents(IO::Path $home --> List) is export {
    my sub doc(IO::Path $f) { $f.e ?? (try parse-json($f.slurp)) !! Any }
    my $reg = doc($home.add('registry').add('agents.json'));
    my @reg = $reg ~~ Associative ?? @($reg<agents> // []).grep(Associative) !! ();
    my %hue = @reg.map({ (.<id> // '').Str => (.<color> // '').Str });
    my $trust = doc($home.add('trust.json'));
    my @named = $trust ~~ Associative
        ?? ($trust<aliases> // {}).sort(*.key).map({ %( name => .key.Str, id => .value.Str ) })
        !! ();
    my @all = |@named, |@reg.map({ %( name => (.<name> // '').Str, id => (.<id> // '').Str ) });
    my %seen;
    my @out;
    for @all -> %a {
        next unless %a<name> ~~ / ^ <[\w .-]> ** 1..6 $ /;
        next if %seen{%a<id> || %a<name>}++;
        my $hue = %hue{%a<id>} // '';
        @out.push(%( name => %a<name>, hue => ($hue ~~ / ^ '#' <xdigit> ** 6 $ / ?? $hue.lc !! '') ));
        last if @out == 6;
    }
    @out.List;
}
