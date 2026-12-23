# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Flow;

#| The flow: an hourglass of what is coming in, the agents, the harnesses
#| at work and what is done.  Here is how the lens walks it and how it is
#| drawn; where things sit is Do321::Deck::Flow::Board's.

use Do321::Deck::Model;
use Do321::Deck::Terminal;
use Do321::Deck::Marks;
use Do321::Deck::Flow::Board;

#| Where the lens is in the flow, as a place name: a run's id,
#| 'agent:NAME' or 'harness:NAME'; '' where it is on nothing.
sub flow-here(Model $m --> Str) is export {
    return "agent:{$m.lens.agent}"     if $m.lens.is-on-an-agent;
    return "harness:{$m.lens.harness}" if $m.lens.is-on-a-harness;
    $m.selected.defined ?? $m.selected.id !! '';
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
        my @row = %at.keys.grep({
            $_ ne $here && %at{$_}[0] == $y && ($way eq 'left' ?? %at{$_}[1] < $x !! %at{$_}[1] > $x)
        });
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
    return put-the-lens-on-the-agent($m, $to.substr(6)) if $to.starts-with('agent:');
    return $m.lens.on-the-harness($to.substr(8)) if $to.starts-with('harness:');
    $m.lens.back-on-the-runs;
    $m.put-the-lens-on($to);
}

#| On an agent, the lens is at its newest run: the one the field speaks to.
my sub put-the-lens-on-the-agent(Model $m, Str $name) {
    $m.lens.on-the-agent($name);
    my $newest = $m.visible.grep({ .name eq $name }).sort({ $^b.id cmp $^a.id }).head;
    $m.put-the-lens-on($newest.id) with $newest;
}

#| The flow being drawn into a board: where the board is, how the flow
#| is laid out, where the lens is, and which rows of the pile show.
my class FlowDrawing {
    has Canvas $.cv;
    has Model $.m;
    has @.crew;
    has Int $.top;
    has Int $.bottom;
    has Int $.left;
    has Int $.w;
    has %!l;            # the layout: what goes where
    has $!sc;           # the run the lens is on
    has %!zone;
    has $!br;           # the style of the lens's brackets
    has $!here;         # what the lens is on: a run's id, agent:NAME or harness:NAME
    has $!room;         # rows the pile can have
    has $!skip;         # rows of the pile scrolled past, so the lens is in sight
    has $!last;         # the last row of the layout that shows

    submethod TWEAK {
        %!l = flow-layout($!m, @!crew, $!w);
        $!sc = $!m.selected;
        %!zone = $!m.zones;
        $!br = $!m.mode eq 'nav' ?? 'bold+now' !! 'dim';
        $!here = flow-here($!m);
        $!room = (($!bottom - $!top) - %!l<pile>) max 1;
        my $lens-row = (%!l<at>{$!here} // (-1, 0))[0];
        $!skip = $lens-row >= %!l<pile> ?? (($lens-row - %!l<pile>) - $!room + 1) max 0 !! 0;
        $!last = %!l<pile> + $!skip + $!room - 1;
    }

    method draw {
        for %!l<items>.list -> %i {
            my $y = self.on-screen(%i<r>);
            next if $y < 0 or $y >= $!bottom;
            my $x = $!left + %i<c>;
            given %i<kind> {
                when 'label'   { $!cv.put($y, $x, %i<text>, %i<style>) }
                when 'text'    { $!cv.put($y, $x, %i<text>, %i<style>, :max($!left + $!w - $x)) }
                when 'agent'   { self.draw-an-agent(%i, $y, $x) }
                when 'harness' { self.draw-a-harness(%i, $y, $x) }
                when 'run'     { self.draw-a-run(%i<run>, $y, $x) }
            }
        }
        self.count-where-the-pile-is-cut;
    }

    #| The screen row of a row of the layout, or -1 where the pile's
    #| window does not reach it.
    method on-screen(Int $r --> Int) {
        return $!top + $r if $r < %!l<pile>;
        return -1 if $r > $!last or $r < %!l<pile> + $!skip;
        $!top + $r - $!skip;
    }

    method lens(Int $y, Int $x, Int $wide = 1) {
        $!cv.put($y, $x - 1, '❮', $!br);
        $!cv.put($y, $x + $wide, '❯', $!br);
    }

    method draw-an-agent(%i, Int $y, Int $x) {
        my $who = $!m.crew.first({ .name eq %i<name> });
        my $hue = $who.accent eq 'wait' ?? 'now' !! $who.accent;
        my $on = $!here eq "agent:{%i<name>}";
        my $quiet = $!m.lens.only ne '' && $!m.lens.only ne %i<name>;
        $!cv.put($y, $x, '■', $quiet ?? 'dim' !! $on ?? "bold+$hue" !! $hue);
        # the lens closes about the agent, its mark and its name
        self.lens($y, $x, 2 + %i<name>.chars) if $on;
        # its name is bold too while the lens is on one of its runs
        my $on-its-run = $!sc.defined && $!sc.name eq %i<name> && $!here eq $!sc.id;
        my $k = $!cv.put($y, $x + 2, %i<name>, $quiet ?? 'dim' !! ($on || $on-its-run ?? 'bold+' !! '') ~ $hue);
        $!cv.put($y, $k + 2, %i<count>, 'dim') if %i<count>;
    }

    #| A harness's name stays on the screen, busy or not; the lens closes about it.
    method draw-a-harness(%i, Int $y, Int $x) {
        my $on = $!here eq "harness:{%i<name>}";
        my $mine = $!sc.defined && $!here eq $!sc.id && %i<runs>.first({ .id eq $!sc.id }).defined;
        $!cv.put($y, $x, %i<name>, $on || $mine ?? 'bold' !! %i<runs> ?? '' !! 'dim');
        self.lens($y, $x, %i<name>.chars) if $on;
    }

    #| A run wears its agent's colour, at work and done; the shape says
    #| its state, and what waits on the person, what waits its turn and
    #| what did not happen keep their own tones.
    method draw-a-run($c, Int $y, Int $x) {
        my ($mark, $tone, $zone) = track-mark($c, $!m.tick, :answered(%!zone{$c.id} eq 'done'));
        my $hue = $c.accent eq 'wait' ?? 'now' !! $c.accent;
        $hue = $tone if $tone eq 'bad' or $mark eq '◧' or $zone eq 'next';
        my $on = $!here eq $c.id;
        $!cv.put($y, $x, $mark, $on ?? 'bold+' ~ (lens-light($c, $!m.clock) || $hue) !! $hue);
        self.lens($y, $x) if $on;
    }

    #| The pile's window, counted where it is cut.
    method count-where-the-pile-is-cut {
        $!cv.put($!top + %!l<pile> + 1, $!left, "↑ {$!skip * %!l<per>}", 'dim') if $!skip and $!room > 1;
        my $below = (%!l<done>.elems - ($!skip + $!room) * %!l<per>) max 0;
        $!cv.put($!top + %!l<pile> + $!room - 1, $!left, "↓ $below", 'dim') if $below and $!room > 1;
        $!cv.put($!top + %!l<pile>, $!left + 5, " · {$!m.lens.only}", 'dim') if $!m.lens.only ne '';
    }
}

#| Draw the flow into a board: rows $top to $bottom, columns $left to
#| $left + $w.  Everything above the pile is always shown; the pile shows
#| as many rows as are left, scrolled so the lens is always in sight,
#| what is above and below counted.  Nothing moves but the light of the
#| mark the lens is on.
sub draw-flow(Canvas $cv, Model $m, @crew, Int $top, Int $bottom, Int $left, Int $w) is export {
    $m.board-w = $w;
    FlowDrawing.new(:$cv, :$m, :@crew, :$top, :$bottom, :$left, :$w).draw;
}
