# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Terminal;

#| The terminal, owned for the length of a full-screen session and given
#| back exactly as it was: raw keys in, a cell buffer out, only changed
#| rows redrawn.  Wide characters take two cells (wcwidth from libc).  If
#| the program dies, END and the signal handlers restore the terminal, so
#| a crash never leaves a person typing into a blind screen.

use NativeCall;
use Do321::Screen::Palette;

sub tcgetattr(int32, Buf --> int32) is native {*}
sub tcsetattr(int32, int32, Buf --> int32) is native {*}
sub cfmakeraw(Buf) is native {*}
sub ioctl(int32, uint64, Buf --> int32) is native {*}
sub c-read(int32, Buf, size_t --> ssize_t) is native is symbol('read') {*}
sub c-poll(Buf, uint64, int32 --> int32) is native is symbol('poll') {*}
sub c-wcwidth(int32 --> int32) is native is symbol('wcwidth') {*}
sub setlocale(int32, Str --> Str) is native {*}

# What differs between the systems this runs on.  Linux and macOS share
# the calls but not the numbers: the window-size request, the category
# meaning "every locale setting", and the size of the terminal settings
# (60 bytes on Linux, 72 on macOS; the buffer is roomier than either).
my constant DARWIN = $*KERNEL.name eq 'darwin';
my constant TIOCGWINSZ = DARWIN ?? 0x40087468 !! 0x5413;
my constant LC-ALL     = DARWIN ?? 0 !! 6;
my constant TERMIOS-BYTES = 256;

#| Whether Mission Control runs on this system.  Its host stands on Linux's
#| /proc, subreaper and inotify; macOS and Windows have the rest of 321.
sub screen-supported(--> Bool) is export { $*KERNEL.name eq 'linux' }

my $locale-set = False;

#| Columns a character takes: 2 for wide, 0 for combining, 1 otherwise.
sub cell-width(Str $c --> Int) is export {
    unless $locale-set { setlocale(LC-ALL, ''); $locale-set = True }
    my $o = $c.ord;
    return 1 if $o < 0x300;
    my $w = c-wcwidth($o);
    $w < 0 ?? 1 !! $w;
}

sub text-width(Str $s --> Int) is export { [+] $s.comb.map(&cell-width) }

#| Cut text to a width, with an ellipsis when it had to cut.
sub fit(Str $s, Int $w --> Str) is export {
    return '' if $w <= 0;
    return $s if text-width($s) <= $w;
    my $out = '';
    my $used = 0;
    for $s.comb -> $c {
        my $cw = cell-width($c);
        last if $used + $cw > $w - 1;
        $out ~= $c;
        $used += $cw;
    }
    $out ~ '…';
}

#| Pad (or cut) text to exactly a width.
sub pad(Str $s, Int $w --> Str) is export {
    my $t = fit($s, $w);
    $t ~ ' ' x ($w - text-width($t));
}

#| Words wrapped to a width, a long word broken where it must be.
sub wrap(Str $text, Int $w --> List) is export {
    return ('',) if $text eq '';
    my @out;
    @out.append(wrap-a-paragraph($_, $w)) for $text.split("\n");
    @out.List;
}

#| One paragraph's lines: each word joins the line if it fits.  A word
#| wider than the whole width takes lines of its own, all but its last
#| piece, and that piece starts the next line.
my sub wrap-a-paragraph(Str $para, Int $w --> List) {
    my @out;
    my $line = '';
    for $para.words -> $whole-word {
        my @pieces = broken-to-fit($whole-word, $w);
        my $word = @pieces.pop;
        if @pieces { @out.push($line) if $line ne ''; @out.append(@pieces); $line = '' }
        if $line eq '' { $line = $word }
        elsif text-width($line) + 1 + text-width($word) <= $w { $line ~= " $word" }
        else { @out.push($line); $line = $word }
    }
    @out.push($line);
    @out.List;
}

#| A word as pieces no wider than a width; a word that fits is one piece.
my sub broken-to-fit(Str $word, Int $w --> List) {
    my @pieces;
    my $rest = $word;
    while text-width($rest) > $w {
        my $part = the-part-that-fits($rest, $w);
        @pieces.push($part);
        $rest = $rest.substr($part.chars);
    }
    @pieces.push($rest);
    @pieces.List;
}

#| As much of the front of a word as fits in a width.
my sub the-part-that-fits(Str $word, Int $w --> Str) {
    my $part = '';
    for $word.comb -> $c {
        last if text-width($part ~ $c) > $w;
        $part ~= $c;
    }
    $part;
}

# ------------------------------------------------------------ styles

#| A style is a set of names joined by '+': brand, bold, dim, now, ok,
#| wait, bad, rule, sel, rev, an agent's own accent as #rrggbb, or a
#| cell's ground as on#rrggbb.  The
#| colours are the family's (Do321::Screen::Palette), only where the terminal and
#| NO_COLOR allow them; the selection stays visible without colour
#| (reverse video).
sub sgr(Str $style, Bool $colour --> Str) is export {
    return "\e[0m" if $style eq '';
    my @c = '0';
    for $style.split('+') -> $s {
        given $s {
            when 'bold' { @c.push('1') }
            when 'dim'  { @c.push('2') }
            when 'rev'  { @c.push('7') }
            when 'brand' { @c.push($colour ?? '1;' ~ colour-sgr('blue') !! '1') }
            when 'now'  { @c.push(colour-sgr('blue')) if $colour }
            when 'ok'   { @c.push(colour-sgr('green')) if $colour }
            when 'wait' { @c.push(colour-sgr('amber')) if $colour }
            when 'bad'  { @c.push(colour-sgr('red')) if $colour }
            when 'rule' { @c.push($colour ?? colour-sgr('hairline') !! '2') }
            when 'sel'  { @c.push($colour ?? colour-sgr('sel') !! '7') }
            when .starts-with('#') { @c.push(colour-sgr($s)) if $colour }
            when .starts-with('on#') { my $g = colour-sgr-behind($s.substr(2)); @c.push($g) if $colour && $g ne '' }
        }
    }
    "\e[" ~ @c.join(';') ~ 'm';
}

#| The terminal's own cursor in the family blue (OSC 12), and back to
#| its own colour (OSC 112) on leaving.  Terminals that do not know the
#| sequence ignore it.
sub cursor-colour-on(--> Str) is export { "\e]12;#{colour-hex('blue')}\a" }
sub cursor-colour-off(--> Str) is export { "\e]112\a" }

# ------------------------------------------------------------ the buffer

#| A screen's worth of cells.  Each row is a list of [text, style] runs;
#| put() writes into a row at a column, clipped to the width.
class Canvas is export {
    has Int $.rows;
    has Int $.cols;
    has @.grid;      # rows x cols of [char, style]; '' marks the right half of a wide char

    submethod TWEAK() { self.clear }

    method clear() {
        @!grid = (^$!rows).map({ [ (^$!cols).map({ [' ', ''] }) ] });
    }

    #| Write text at (row, col) in a style, no further than $max columns.
    #| Returns the column after the last one written.
    method put(Int $r, Int $c is copy, Str $text, Str $style = '', Int :$max = $!cols - $c --> Int) {
        return $c if $r < 0 or $r >= $!rows;
        my $end = ($c + $max) min $!cols;
        for $text.comb -> $ch {
            next if $ch eq "\n" | "\r" | "\t";
            my $w = cell-width($ch);
            next if $w == 0;
            last if $c + $w > $end;
            @!grid[$r][$c] = [$ch, $style];
            @!grid[$r][$c + 1] = ['', $style] if $w == 2;
            $c += $w;
        }
        $c;
    }

    #| Paint a style over a span (for a selected row's tint).
    method tint(Int $r, Int $from, Int $to, Str $style) {
        return if $r < 0 or $r >= $!rows;
        for $from ..^ ($to min $!cols) -> $c {
            my $s = @!grid[$r][$c][1];
            @!grid[$r][$c][1] = $s eq '' ?? $style !! "$s+$style";
        }
    }

    #| The row as plain text, for tests and snapshots.
    method line(Int $r --> Str) { @!grid[$r].map({ .[0] }).join.subst(/\s+$/, '') }
    method text(--> Str) { (^$!rows).map({ self.line($_) }).join("\n") }

    #| The row as terminal bytes.
    method render-row(Int $r, Bool $colour --> Str) {
        my $out = '';
        my $cur = Str;
        for @!grid[$r] -> ($ch, $st) {
            next if $ch eq '';
            if not $cur.defined or $st ne $cur { $out ~= sgr($st, $colour); $cur = $st }
            $out ~= $ch;
        }
        $out ~ "\e[0m";
    }
}

# ------------------------------------------------------------ keys

class Key is export {
    has Str $.name;          # char | enter | tab | backspace | delete | esc | up | down | left | right
                             # home | end | pgup | pgdn | paste | ctrl-a .. ctrl-z | alt-enter | resize
    has Str $.text = '';
    method Str { $!name eq 'char' ?? $!text !! "<$!name>" }
}

#| Bytes from the terminal as keys.  Returns (keys, leftover bytes that
#| are the start of a sequence or a character not yet complete).
sub decode-keys(Blob $b --> List) is export { KeyReading.new(:$b).keys-and-rest }

#| The keys a control sequence names: by its last letter, and for one
#| that ends in ~, by its number.
my constant %KEY-BY-LETTER =
    A => 'up',
    B => 'down',
    C => 'right',
    D => 'left',
    H => 'home',
    F => 'end',
    Z => 'shift-tab';
my constant %KEY-BY-NUMBER =
    '5' => 'pgup',
    '6' => 'pgdn',
    '3' => 'delete',
    '1' => 'home',
    '7' => 'home',
    '4' => 'end',
    '8' => 'end';

#| Bytes being read as keys: how far the reading has got, the keys so
#| far, and whether what is left is cut short (the start of a sequence
#| or of a character whose other bytes have not come yet).
my class KeyReading {
    has Blob $.b;
    has Int $!i = 0;
    has @!k;
    has Bool $!cut-short = False;

    method keys-and-rest(--> List) {
        self.take-one while $!i < $!b.elems && !$!cut-short;
        (@!k.List, $!cut-short ?? $!b.subbuf($!i) !! Buf.new);
    }

    #| A key is read: it took this many bytes.
    method key(Str $name, Int $took, Str $text = '') {
        @!k.push(Key.new(:$name, :$text));
        $!i += $took;
    }

    method take-one {
        my $x = $!b[$!i];
        return self.take-escape                        if $x == 0x1b;
        return self.key('enter', 1)                    if $x == 0x0d or $x == 0x0a;
        return self.key('tab', 1)                      if $x == 0x09;
        return self.key('backspace', 1)                if $x == 0x7f or $x == 0x08;
        return self.key('ctrl-' ~ (0x60 + $x).chr, 1)  if $x < 0x20;
        self.take-character;
    }

    #| One UTF-8 character.
    method take-character {
        my $x = $!b[$!i];
        my $len = $x < 0x80 ?? 1 !! $x < 0xe0 ?? 2 !! $x < 0xf0 ?? 3 !! 4;
        if $!i + $len > $!b.elems { $!cut-short = True; return }
        my $ch = try $!b.subbuf($!i, $len).decode('utf8');
        self.key('char', $len, $ch // '?');
    }

    #| Escape: the start of a paste, of a control sequence, alt-enter, or the key itself.
    method take-escape {
        my $n = $!b.elems;
        return self.take-paste          if $!i + 5 < $n and $!b.subbuf($!i, 6).decode('latin1') eq "\e[200~";
        return self.key('esc', 1)       if $!i + 1 >= $n;
        my $y = $!b[$!i + 1];
        return self.take-sequence       if $y == 0x5b or $y == 0x4f;     # CSI or SS3
        return self.key('alt-enter', 2) if $y == 0x0d or $y == 0x0a;
        self.key('esc', 1);
    }

    #| Bracketed paste: everything to the closing marker is text.
    method take-paste {
        my $s = $!b.subbuf($!i + 6).decode('utf8-c8');
        my $close = $s.index("\e[201~");
        without $close { $!cut-short = True; return }
        my $text = $s.substr(0, $close);
        self.key('paste', 6 + $text.encode('utf8-c8').elems + 6, $text);
    }

    #| A control sequence: its numbers, then the letter that ends it.  One
    #| that names no key here is passed over.
    method take-sequence {
        my $n = $!b.elems;
        my $j = $!i + 2;
        $j++ while $j < $n && (($!b[$j] >= 0x30 && $!b[$j] <= 0x3f) || $!b[$j] == 0x3b);
        if $j >= $n { $!cut-short = True; return }
        my $params = $!b.subbuf($!i + 2, $j - $!i - 2).decode('latin1');
        my $final = $!b[$j].chr;
        my $name = ($final eq '~' ?? %KEY-BY-NUMBER{$params} !! %KEY-BY-LETTER{$final}) // '';
        @!k.push(Key.new(:$name)) if $name ne '';
        $!i = $j + 1;
    }
}

# ------------------------------------------------------------ the terminal

class Terminal is export {
    has Buf $!saved;
    has Bool $.active = False;
    has Bool $!reading = False;
    has @!prev;
    has Bool $.colour = !(%*ENV<NO_COLOR> // '').chars;
    has Int $.rows = 24;
    has Int $.cols = 80;

    method size(--> List) {
        my $ws = Buf.allocate(8);
        if ioctl(1, TIOCGWINSZ, $ws) == 0 and $ws.read-uint16(2) > 0 {
            ($!rows, $!cols) = ($ws.read-uint16(0), $ws.read-uint16(2));
        }
        ($!rows, $!cols);
    }

    method enter() {
        $!saved = Buf.allocate(TERMIOS-BYTES);
        tcgetattr(0, $!saved);
        my $raw = Buf.new($!saved.list);
        cfmakeraw($raw);
        tcsetattr(0, 0, $raw);
        $!active = True;
        self.size;
        # alternate screen, cursor hidden, bracketed paste on; the cursor
        # in the family blue, the colour of the person's focus, where
        # colour is on at all
        $*OUT.print("\e[?1049h\e[?25l\e[?2004h\e[2J");
        $*OUT.print(cursor-colour-on()) if $!colour;
        $*OUT.flush;
        @!prev = ();
    }

    method leave() {
        return unless $!active;
        $!active = False;
        $!reading = False;
        $*OUT.print(cursor-colour-off()) if $!colour;
        $*OUT.print("\e[0m\e[?2004l\e[?25h\e[?1049l");
        $*OUT.flush;
        tcsetattr(0, 0, $!saved) with $!saved;
    }

    #| Draw a canvas: only rows that changed since the last frame.
    method draw(Canvas $cv, Int :$cursor-row = -1, Int :$cursor-col = 0) {
        my $out = '';
        if @!prev.elems != $cv.rows { @!prev = (); $out ~= "\e[2J" }
        for ^$cv.rows -> $r {
            my $row = $cv.render-row($r, $!colour);
            next if (@!prev[$r] // '') eq $row;
            @!prev[$r] = $row;
            $out ~= "\e[{$r + 1};1H\e[2K" ~ $row;
        }
        $out ~= $cursor-row >= 0 ?? "\e[{$cursor-row + 1};{$cursor-col + 1}H\e[?25h" !! "\e[?25l";
        $*OUT.print($out);
        $*OUT.flush;
    }

    method invalidate() { @!prev = () }

    #| Read keys on a thread of their own, into a channel, until the
    #| terminal is left.  The thread waits in poll, not in read: a thread
    #| blocked in read holds the process two seconds at exit, and that is
    #| the pause a person feels after /quit.
    method key-reader(Channel $ch) {
        $!reading = True;
        start {
            my $pending = Buf.new;
            my $buf = Buf.allocate(4096);
            # one struct pollfd: fd 0, events POLLIN
            my $fds = Buf.new;
            $fds.write-int32(0, 0, LittleEndian);
            $fds.write-int16(4, 1, LittleEndian);
            $fds.write-int16(6, 0, LittleEndian);
            while $!reading {
                my $ready = c-poll($fds, 1, 100);
                next if $ready == 0;
                last if $ready < 0;
                my $n = c-read(0, $buf, 4096);
                last if $n <= 0;
                my $b = Buf.new($pending.list, $buf.subbuf(0, $n).list);
                my ($keys, $rest) = decode-keys($b);
                # a lone ESC at the end of a read is the Esc key, not a prefix
                if $rest.elems == 1 and $rest[0] == 0x1b { $ch.send(Key.new(:name<esc>)); $rest = Buf.new }
                $ch.send($_) for @$keys;
                $pending = Buf.new($rest.list);
            }
        }
    }
}
