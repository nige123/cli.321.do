# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Input;

#| The typed line, laid out: how many rows it may take, where it wraps,
#| where a long line is split, and which agent a half-typed name means.

use Do321::JSON;
use Do321::Deck::Terminal;
use Do321::Run::Words;

#| Whether the screen is the strip: too small for the deck.
sub is-strip(Int $rows, Int $cols --> Bool) is export { $cols < 80 || $rows < 22 }

#| The column the prompt begins in: under the numbers of the 3 2 1.
sub prompt-col(Int $rows, Int $cols --> Int) is export { is-strip($rows, $cols) ?? 1 !! 4 }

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
    if $cc >= $width and $cr == @lines.end { @lines.push(''); $cr++; $cc = 0 }
    my $top = @lines > $max ?? (($cr - $max + 1) max 0) min (@lines - $max) !! 0;
    %(
        lines => @lines[$top ..^ (($top + $max) min @lines.elems)].List,
        row   => $cr - $top,
        col   => $cc,
        above => $top,
        total => @lines.elems,
    );
}

#| What '/' and the start of a word offer, for the line under the input.
#| Text cut at a word boundary to fit a width: (what fits, the rest).
sub split-at-width(Str $t, Int $w --> List) is export {
    my @words = $t.split(' ');
    my $first = '';
    while @words and text-width($first ~ ($first ne '' ?? ' ' !! '') ~ @words[0]) <= $w {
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
    return () if $t eq '' or $t.ends-with(' ');
    my @w = $t.words;
    return () unless @w;        # new lines alone name nobody
    my $last = @w.tail;
    my $at = $last.starts-with('@');
    my $start = $t.starts-with('/') && !$t.starts-with('//') && @w > 1
        && (run-word(@w[0].substr(1)) // run-words-starting(@w[0].substr(1)).head // RunWord).?name eq 'start'
        && (@w[1 ..^ @w.end].grep({ !.starts-with('--') }).elems == 0)
        && !$last.starts-with('-') && !(@w > 2 && @w[*-2] eq '--harness' | '--workspace');
    return () if not $at and not $start;
    my $typed = $at ?? $last.substr(1) !! $last;
    ($typed, agents-here().grep({ .lc.starts-with($typed.lc) }).List, $at);
}
