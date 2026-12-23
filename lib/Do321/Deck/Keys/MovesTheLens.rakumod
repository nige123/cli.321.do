# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys::MovesTheLens;

#| How the arrows and Tab move the lens over the runs, by the layout
#| shown: a list in the table, one agent's line on tracklines, the board
#| in the flow, the steps in the operations view.

use Do321::Deck::Crew;
use Do321::Deck::Flow;

role MovesTheLens is export {
    #| On tracklines, with the lens on a run: the arrows follow its line.
    method is-on-a-trackline(--> Bool) { so $.m.layout eq 'lines' && $.run.defined }

    #| The arrows stop at the ends of the crew, as a list does; Tab
    #| cycles, which is what Tab is for.
    method move(Int $d, Bool :$cycle = False) {
        my $n = $.m.visible.elems;
        return unless $n;
        my $lens = $.m.lens;
        $lens.at = $cycle ?? ($lens.at + $d) % $n !! (($lens.at + $d) max 0) min ($n - 1);
        $lens.back-on-the-runs;
    }

    method go-to($to) {
        return without $to;
        $.m.lens.back-on-the-runs;
        $.m.put-the-lens-on($to.id);
    }

    #| On tracklines the arrows go where the eye does: left and right
    #| along one agent's line, through done, now and next, stopping at
    #| its ends.
    method along(Int $d) {
        return flow-go($.m, flow-step($.m, $d < 0 ?? 'left' !! 'right')) if $.m.layout eq 'flow';
        return self.move($d) unless self.is-on-a-trackline;
        my @on = $.m.visible.grep({ .name eq $.run.name });
        my $at = @on.first({ .id eq $.run.id }, :k) + $d;
        self.go-to(@on[$at]) if 0 <= $at < @on.elems;
    }

    #| Up and down to the next agent, landing on what it has in hand,
    #| else on the newest thing it did.
    method to-the-line(Int $d) {
        return flow-go($.m, flow-step($.m, $d < 0 ?? 'up' !! 'down')) if $.m.layout eq 'flow';
        if $.m.layout eq 'terrain' { .move($d) with $.m.terrain; return }
        return self.move($d) unless self.is-on-a-trackline;
        my @v = $.m.visible;
        my %z = $.m.zones;
        my @names = @v.map(*.name).unique;
        my $i = (@names.first({ $_ eq $.run.name }, :k) // 0) + $d;
        return if $i < 0 || $i >= @names.elems;
        my @on = @v.grep({ .name eq @names[$i] });
        self.go-to(@on.first({ %z{.id} eq 'now' }) // @on.grep({ %z{.id} eq 'done' }).tail // @on.head);
    }

    #| The arrows live in two places, one above the other: the lines and
    #| the prompt.  Down from the last line goes to the prompt; up from
    #| an empty prompt goes back to the lines.
    method go-down() {
        return self.down-in-the-flow if $.m.layout eq 'flow';
        return self.down-in-the-terrain if $.m.layout eq 'terrain';
        return self.to-the-line(1) unless self.is-on-a-trackline;
        my $nothing-is-below = $.m.lens.zoom || $.run.name eq $.m.visible.map(*.name).unique.tail;
        return self.to-the-line(1) unless $nothing-is-below;
        $.m.mode = 'input';
    }

    #| In the operations view, down from the last step is the prompt.
    method down-in-the-terrain() {
        my $moved = $.m.terrain.defined && $.m.terrain.move(1);
        $.m.mode = 'input' unless $moved;
    }

    #| In the flow, down from the lowest run in its part is the prompt.
    method down-in-the-flow() {
        my $to = flow-step($.m, 'down');
        if $to eq '' { $.m.mode = 'input'; return }
        flow-go($.m, $to);
    }

    #| Tab goes to the next run that waits on a person, as 123's goes to
    #| what waits on you; with none waiting it goes round the runs.
    method to-what-waits() {
        my @v = $.m.visible;
        my $n = @v.elems or return;
        my $to = (1 .. $n).map({ ($.m.lens.at + $_) % $n }).first({ needs-you(@v[$_]) });
        return self.move(1, :cycle) without $to;
        $.m.lens.at = $to;
    }

    #| Tab in the flow: the next part, or the field after the last.
    method to-the-part(Int $d) {
        my $to = flow-part($.m, $d);
        if $to eq '' { $.m.mode = 'input'; return }
        $.m.mode = 'nav';
        flow-go($.m, $to);
    }

    #| Tab's way on: through the parts of the flow, or to what waits.
    method on-with-tab() {
        return self.to-the-part(1) if $.m.layout eq 'flow';
        self.to-what-waits;
    }

    method back-with-shift-tab() {
        return self.to-the-part(-1) if $.m.layout eq 'flow';
        self.move(-1, :cycle);
    }
}
