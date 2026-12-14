unit module Do321::Deck::Flow;

#| The flow: an hourglass of what is coming in, the agents, the harnesses
#| at work and what is done.  Here is how the lens walks it and how it is
#| drawn; where things sit is Do321::Deck::Flow::Board's.

use Do321::Deck::Model;
use Do321::Term;
use Do321::Deck::Marks;
use Do321::Deck::Flow::Board;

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
sub draw-flow(Canvas $cv, Model $m, @crew, Int $top, Int $bottom, Int $left, Int $w) is export {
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
