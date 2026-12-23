# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Frame;

#| One frame of Mission Control: where each part of the screen goes at this
#| size, and the drawing of each in its place.

use Do321::Deck::Model;
use Do321::Screen::Look;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Deck::Terrain;
use Do321::Deck::Crew;
use Do321::Deck::Marks;
use Do321::Deck::Flow::Board;
use Do321::Deck::Flow;
use Do321::Deck::Evidence;
use Do321::Deck::Comms;
use Do321::Deck::Detail;
use Do321::Deck::Tracklines;
use Do321::Deck::Table;
use Do321::Deck::Input;
use Do321::Deck::Slash;
use Do321::Deck::Prompt;
use Do321::Deck::Help;
use Do321::Deck::Choices;
use Do321::Settings;
use Do321::Deck::Words;
use Do321::Words;

#| One frame of the deck being drawn: the model, the canvas and its size,
#| which layout this size and the person's choice give, and, as the
#| drawing goes down the screen, the row it has reached and where the
#| field and the foot begin.
class DeckFrame is export {
    has Model $.m;
    has Int $.rows;
    has Int $.cols;
    has Canvas $.cv;
    has $!strip;        # below 80 columns or 22 rows: one line for the crew
    has $!lines;        # the tracklines
    has $!flow;
    has $!terrainv;
    has $!rail;         # from 150 columns: the crew in a rail at the left
    has @!all;
    has @!crew;         # the runs shown, under the filter
    has $!empty;        # what is said where there are none
    has $!pw;           # the panel's width at the right, 0 where there is none
    has $!w;            # the width the work keeps
    has $!row = 0;      # the next row down
    has %!area;         # the input area
    has $!ch;           # rows the 3 2 1 take
    has $!foot;         # the row of the rule over the field
    has $!in;           # the row over the input area
    has $!sc;           # the run the lens is on

    submethod TWEAK {
        $!strip = $!cols < 80 || $!rows < 22;
        $!lines = !$!strip && $!m.layout eq 'lines';
        $!flow = !$!strip && $!m.layout eq 'flow';
        $!terrainv = !$!strip && $!m.layout eq 'terrain';
        $!rail = !$!strip && !$!lines && !$!flow && $!cols >= 150;
        @!all = $!m.crew;
        @!crew = $!m.visible;
        $!empty = @!all
            ?? phrase('deck.none-of-these-right-now', view => filter-word($!m.filter))
            !! phrase('deck.no-runs-yet');
        # a large screen has a panel at the right: the key to the shapes, and
        # the keys that act on the job under the cursor.  The work keeps the
        # rest, and is drawn as if the screen ended where the panel begins.
        $!pw = $!lines && $!cols >= PANEL-FROM && $!rows >= 30 ?? PANEL-WIDTH !! 0;
        $!w = $!cols - ($!pw ?? $!pw + 1 !! 0);
    }

    method draw {
        $!strip ?? self.draw-the-top-of-the-strip !! self.draw-the-header;
        self.measure-what-is-below;
        self.draw-the-work;
        draw-panel($!cv, $!m, 2, $!foot, $!w, $!pw) if $!pw;
        draw-help($!cv, 2, $!foot, $!cols) if $!m.over.help;
        draw-sheet($!cv, $!m, 2, $!foot, $!cols) if $!m.over.sheet;
        self.draw-the-field;
    }

    #| The strip: one line for the crew; the selected run's conversation takes the rest.
    method draw-the-top-of-the-strip {
        my $c = $!cv.put(0, 0, "{icon()} 321 ", 'brand');
        for @!crew.kv -> $i, $cr {
            my ($mark, $, $tone) = crew-line($cr, $!m.tick, :narrow);
            my $label = "{$cr.short} {$cr.name}{$i != $!m.lens.at && $cr.unread ?? '+' ~ $cr.unread !! ''} ";
            if $c + text-width($label) + 4 > $!cols - 4 { $!cv.put(0, $c, "+{@!crew - $i}", 'dim'); last }
            my $on = $i == $!m.lens.at;
            $c = $!cv.put(0, $c, $label, ($on ?? 'bold+' !! '') ~ $cr.accent);
            # the lens about the run's own mark, its cells kept either way
            my $br = $!m.mode eq 'nav' ?? 'bold+now' !! 'dim';
            $c = $!cv.put(0, $c, $on ?? '❮' !! ' ', $br);
            $c = $!cv.put(0, $c, $mark, $on ?? 'bold+' ~ (lens-light($cr, $!m.clock) || $tone) !! $tone);
            $c = $!cv.put(0, $c, $on ?? '❯' !! ' ', $br);
            $c = $!cv.put(0, $c, ' ');
        }
        $!cv.put(1, 0, '─' x $!cols, 'rule');
        $!row = 2;
        my $sc = $!m.selected;
        return unless $sc.defined;
        my $right = "{met($sc)} · {ago($sc.state.last-at)}";
        my $nc = $!cv.put($!row, 1, $sc.name, 'bold+' ~ $sc.accent);
        my $tag = $sc.tag ne '' ?? ' · ' ~ $sc.tag !! '';
        my $from = $sc.origin ne '' ?? ' · ' ~ phrase('deck.from-where', origin => $sc.origin) !! '';
        my $room = $!cols - $nc - text-width($right) - 2;
        $!cv.put($!row, $nc, " {$sc.short}$tag$from · {$sc.request}", 'bold', :max($room));
        $!cv.put($!row, $!cols - text-width($right) - 1, $right, 'dim');
        $!row++;
    }

    #| The family's header: the mark and the name, as 123 has them, how
    #| the crew stands, and what this is at the right where there is room.
    #| Under it the deck or the tracklines, where the layout has them at the top.
    method draw-the-header {
        my $c = $!cv.put(0, 0, "{icon()} 321·do", 'brand');
        my $e = $!cv.put(0, $c + 3, self.how-the-crew-stands, 'dim', :max($!cols - $c - 4));
        $!cv.put(0, $!cols - text-width(STRAPLINE), STRAPLINE, 'dim') if $!cols - text-width(STRAPLINE) >= $e + 3;
        # the line under the header is blue while the arrows are on the runs
        $!cv.put(1, 0, '─' x $!cols, $!m.mode eq 'nav' ?? 'now' !! 'rule');
        $!row = 2;
        return if $!flow or $!terrainv;   # drawn below, once the field's room is known
        if $!lines {
            $!row = draw-tracks($!cv, $!m, @!crew, $!row, $!rows, $!w, $!empty, :panel(?$!pw), :screen($!cols));
        }
        elsif not $!rail {
            $!row = draw-deck($!cv, $!m, @!crew, $!row, $!rows, $!cols, $!empty);
        }
    }

    method how-the-crew-stands(--> Str) {
        my $active = @!all.grep(*.active).elems;
        my $waiting = @!all.grep({ .phase eq 'ended' && .outcome eq 'blocked' }).elems;
        my $bad = @!all.grep({ .phase eq 'lost' || (.phase eq 'ended' && .outcome eq 'failed' | 'lost') }).elems;
        my $done = @!all.grep({ .phase eq 'ended' && .outcome eq 'done' | 'no_change' }).elems;
        my $usd = [+] @!all.map({ .state.cost-reported ?? .state.usd !! 0 });
        my $reported = @!all.first(*.state.cost-reported).defined;
        my $sum = phrase('deck.so-many-active', :$active);
        $sum ~= ' · ' ~ phrase('deck.so-many-wait-on-you', n => $waiting) if $waiting;
        $sum ~= ' · ' ~ phrase('deck.so-many-need-a-look', n => $bad) if $bad;
        $sum ~= ' · ' ~ phrase('deck.so-many-done', :$done) if $done and $!cols >= 100;
        $sum ~= ' · ' ~ ($reported ?? cost-reported-in-all($usd) !! phrase('deck.no-cost-reported')) if $!cols >= 100;
        $sum ~= ' · ' ~ phrase('deck.showing-only', view => filter-word($!m.filter)) if $!m.filter ne 'all';
        my $shows-every-run = @!all.elems > 0 && $!m.filter eq 'all';
        $sum ~= ' · ' ~ phrase('deck.nothing-waits-on-you') if $shows-every-run and $waiting + $bad == 0;
        $sum;
    }

    #| From the bottom up: the footer, the status row, the input area (it
    #| grows with what is typed), the 3 2 1, and the rule over them.  The
    #| strip has no room for a status row or the choices.
    method measure-what-is-below {
        %!area = input-area($!m, $!rows, $!cols);
        my $ih = %!area<height>;
        my $status = $!strip ?? 0 !! 1;
        $!ch = choice-rows($!m, $!rows, $!cols);
        $!foot = $!rows - 2 - $status - $ih - $!ch;
        $!sc = $!m.selected;
    }

    #| The work, between the top and the field: whichever the layout has there.
    method draw-the-work {
        return self.draw-the-terrain            if $!terrainv;
        return self.say-nobody-is-in-the-flow   if $!flow and not @!all;
        return self.draw-the-flow-beside        if $!flow and $!cols >= 120;
        return self.draw-the-flow-above         if $!flow;
        return self.draw-the-rail               if $!rail;
        return self.draw-the-evidence           if $!m.evidence and $!sc.defined and $!foot - $!row > 0;
        if $!sc.defined and $!foot - $!row > 0 {
            draw-comms($!cv, $!sc, $!row, $!foot, 0, $!w - 1, :narrow($!cols < 80));
        }
        elsif not $!sc.defined and $!foot - $!row > 2 and $!strip {
            $!cv.put($!row + 1, 1, @!all ?? $!empty !! phrase('deck.no-runs-yet-on-the-strip'), 'dim');
        }
    }

    method draw-the-terrain {
        $!m.terrain //= TerrainView.new(home => $!m.home);
        $!m.terrain.refresh($!m.crew.map(*.run).List);
        draw-terrain($!cv, $!m.terrain, $!row, $!foot, $!cols, :nav($!m.mode eq 'nav'));
    }

    method say-nobody-is-in-the-flow {
        $!cv.put($!row + 1, 2, $_, 'dim', :max($!cols - 3)) for wrap($!empty, $!cols - 3)[0];
    }

    #| A wide screen: the hourglass a pane at the left, what the lens is
    #| on and its conversation beside it, neither taking the other's rows.
    method draw-the-flow-beside {
        my $bw = (($!cols * 0.5).Int min 72) max 56;
        for $!row ..^ $!foot -> $r { $!cv.put($r, $bw, '│', $!m.mode eq 'nav' ?? 'now' !! 'rule') }
        draw-flow($!cv, $!m, @!crew, $!row, $!foot, 0, $bw - 1);
        my $r = draw-detail($!cv, $!m, $!row, $!cols, :left($bw + 1), :bar);
        return unless $!sc.defined;
        return unless $!m.lens.is-on-a-run;
        return unless $!foot - $r > 2;
        if $!m.evidence { draw-receipt($!cv, $!m, $!sc, $r + 1, $!foot, $bw + 2, $!cols - $bw - 3) }
        else { draw-comms($!cv, $!sc, $r + 1, $!foot, $bw + 2, $!cols - $bw - 3) }
    }

    #| The hourglass over what the lens is on, then its conversation.  The
    #| board takes what it needs, up to nine twentieths: room it does not
    #| use is the window's.
    method draw-the-flow-above {
        my $need = flow-layout($!m, @!crew, $!cols - 1)<rows> + 1;
        my $board = ((((($!foot - $!row) * 9) div 20) max 6) min ($need max 6)) min ($!foot - $!row - 3);
        draw-flow($!cv, $!m, @!crew, $!row, $!row + $board, 0, $!cols - 1);
        $!row += $board;
        $!row = draw-detail($!cv, $!m, $!row, $!cols, :bar);
        return unless $!sc.defined;
        return unless $!m.lens.is-on-a-run;
        return unless $!foot - $!row > 0;
        if $!m.evidence { draw-receipt($!cv, $!m, $!sc, $!row, $!foot, 1, $!cols - 2) }
        else { draw-comms($!cv, $!sc, $!row, $!foot, 0, $!cols - 1, :narrow($!cols < 100)) }
    }

    #| The crew in a rail at the left, the conversation in the middle and
    #| the run's evidence at the right.
    method draw-the-rail {
        my $rw = 30;
        my $ew = 40;
        my $mid = $rw + 2;
        my $mw = $!cols - $ew - 1 - $mid - 1;
        for $!row ..^ $!foot -> $r { $!cv.put($r, $rw, '│', 'rule'); $!cv.put($r, $!cols - $ew - 1, '│', 'rule') }
        draw-rail($!cv, $!m, @!crew, $!row, $!foot, $rw, $!empty);
        unless $!sc.defined { $!cv.put($!row + 1, $mid, $!empty, 'dim', :max($mw)); return }
        my $c = $!cv.put($!row, $mid, $!sc.display, 'bold+' ~ $!sc.accent, :max($mw));
        $c = $!cv.put($!row, $c, ", {$!sc.byline}", '', :max($mid + $mw - $c)) if $!sc.byline ne '';
        if $!sc.harness ne '' {
            $!cv.put($!row,
                $c, '  ' ~ phrase('deck.on-the-harness', harness => harness-name($!sc.harness)), 'dim',
                :max($mid + $mw - $c));
        }
        draw-comms($!cv, $!sc, $!row + 1, $!foot, $mid, $mw);
        draw-evidence($!cv, $!sc, $!row, $!foot, $!cols - $ew + 1, $ew - 1);
    }

    #| The evidence, when a person asks to look: beside what the run says
    #| where there is room, and in its place where there is not.
    method draw-the-evidence {
        my $ew = 40;
        if $!w < 100 { draw-evidence($!cv, $!sc, $!row, $!foot, 1, $!w - 2); return }
        for $!row ..^ $!foot -> $r { $!cv.put($r, $!w - $ew - 1, '│', 'rule') }
        draw-comms($!cv, $!sc, $!row, $!foot, 0, $!w - $ew - 2);
        draw-evidence($!cv, $!sc, $!row, $!foot, $!w - $ew + 1, $ew - 1);
    }

    #| The 3 2 1, the input line, the status row and the footer.
    method draw-the-field {
        $!cv.put($!foot, 0, '─' x $!cols, 'rule');
        if $!ch and palette-open($!m) { draw-palette($!cv, $!m, $!foot + 1, $!ch, $!cols) }
        elsif $!ch { draw-choices($!cv, $!m, $!foot + 1, $!ch, $!cols) }
        $!in = $!foot + $!ch;
        my ($prompt, $hint) = prompt-and-hint($!m, $!cols);
        my $asks = '';
        if $!m.mode eq 'confirm' and text-width($prompt) > $!cols - 2 {
            # a long question begins in the lens's heading and ends on the
            # row under it, so the end, which asks, is never cut
            ($asks, $prompt) = split-at-width($prompt, $!cols - 8);
        }
        self.draw-the-prompt($prompt);
        self.draw-what-is-typed;
        # What was just said back has a row of its own over the footer, so it
        # never hides the keys and nothing moves when it comes or goes.  One
        # too long for the row runs on into the footer: its end, which says
        # what to do, is never cut.  The strip has one row for both.
        my $flash = (now.Num - $!m.flash-at < 6 && $!m.mode eq 'input' | 'nav' | 'choice' | 'find') ?? $!m.flash !! '';
        return self.draw-the-foot-of-the-strip($flash, $hint) if $!strip;
        self.draw-the-lens($asks);
        self.draw-the-foot($flash, $hint);
    }

    #| The arrow before the cursor is where the person is: blue while the
    #| prompt has the keys, quiet while they are elsewhere.
    method draw-the-prompt(Str $prompt) {
        my $base = prompt-col($!rows, $!cols);
        my $here = $!m.mode eq 'input' | 'find' | 'confirm';
        if $prompt eq FIELD {
            # the lens round DO: lit blue while the field has the keys, dim
            # while they are elsewhere, and always drawn, so nothing moves
            my $fc = field-col($!rows, $!cols);
            $!cv.put($!in + 1, $fc, '❮', $here ?? 'bold+now' !! 'dim');
            $!cv.put($!in + 1, $fc + 1, 'DO', $here ?? 'bold' !! 'dim');
            $!cv.put($!in + 1, $fc + 3, '❯', $here ?? 'bold+now' !! 'dim');
        }
        elsif $prompt.ends-with('❯') {
            my $c = $!cv.put($!in + 1, $base, $prompt.chop, $here ?? 'bold' !! 'dim');
            $!cv.put($!in + 1, $c, '❯', $here ?? 'now' !! 'dim');
        }
        else { $!cv.put($!in + 1, $base, $prompt, 'bold') }
    }

    method draw-what-is-typed {
        for %!area<lines>.kv -> $i, $line { $!cv.put($!in + 1 + $i, %!area<left>, $line) }
        # an empty prompt says what it is for
        if $!sc.defined and $!m.field.text eq '' and $!m.mode eq 'input' | 'nav' | 'choice' and not $!strip {
            my $ask = phrase('deck.what-it-should-do-here', agent => $!sc.display, short => $!sc.short);
            $!cv.put($!in + 1, %!area<left>, $ask, 'dim', :max($!cols - %!area<left> - 1));
        }
        # rows scrolled out of the area are counted, never silently hidden
        $!cv.put($!in, $!cols - 14, phrase('deck.so-many-rows-above', rows => %!area<above>), 'dim')
            if %!area<above> and $!cols > 30;
    }

    #| The lens about what can be done, as 123 frames its NOW: heavy lines
    #| about the 3 2 1 and the field, headed by the run they act on and
    #| the ways the arrows can go.  Faint while the keys are on the lines,
    #| bold once they have gone in.  What is said back is in its foot.
    method draw-the-lens(Str $asks) {
        my $last = $!rows - 1;
        my $ls = $!m.mode eq 'nav' ?? 'now' !! 'bold+now';
        my $ways = %(
            nav    => '↓',
            choice => '↑ ↓',
            input  => '↑',
        ){$!m.mode} // '';
        my $title = $asks || ($!sc.defined ?? "{$!sc.display} {$!sc.short}" !! '');
        lens-edge($!cv, $!foot, $!cols, $ls, :$title, :$ways);
        $!cv.put($!foot, 3, $asks, 'bold') if $asks ne '';
        for $!foot ^..^ $last - 1 { $!cv.put($_, 0, '┃', $ls); $!cv.put($_, $!cols - 1, '┃', $ls) }
        lens-edge($!cv, $last - 1, $!cols, $ls, :foot);
    }

    #| The strip has one row for what was said back and for the keys.
    method draw-the-foot-of-the-strip($flash is copy, Str $hint) {
        my $last = $!rows - 1;
        if $flash ne '' and text-width($flash) > $!cols - 2 {
            my ($first, $rest) = split-at-width($flash, $!cols - 2);
            $!cv.put($!in, 0, ' ' x $!cols);
            $!cv.put($!in, 1, $first, 'wait');
            $flash = $rest;
        }
        $!cv.put($last, 1, $flash ne '' ?? $flash !! $hint, $flash ne '' ?? 'wait' !! 'dim');
    }

    #| What was said back in the lens's foot, and the keys in the middle
    #| of the last row, as 123 has them.  While an agent is being named,
    #| who it could be takes the row for what is said back.
    method draw-the-foot($flash is copy, $hint is copy) {
        my $last = $!rows - 1;
        if self.draw-who-could-be-named {
            $flash = '';
            $hint = phrase('deck.keys-while-naming-an-agent');
        }
        my $rest = '';
        ($flash, $rest) = split-at-width($flash, $!cols - 6) if text-width($flash) > $!cols - 6;
        $!cv.put($last - 1, 2, " $flash ", 'wait') if $flash ne '';
        if $rest ne '' { $!cv.put($last, 1, $rest, 'wait', :max($!cols - 2)); return }
        my $hw = text-width($hint) min ($!cols - 2);
        $!cv.put($last, (($!cols - $hw) div 2) max 1, $hint, 'dim', :max($!cols - 2));
    }

    #| An agent being named: who it could be, under the @ where they fit
    #| there, the first in bold, as 123 shows them.  They stand in the
    #| lens's foot, on a clear stretch of it.  Says whether any were drawn.
    method draw-who-could-be-named(--> Bool) {
        return False unless $!m.mode eq 'input';
        return False unless %!area<lines>.elems == 1;
        my $mention = mention($!m.field.text);
        return False unless $mention;
        self.draw-the-names(|$mention);
    }

    #| The names a mention could be, as many as fit, the first in bold.
    method draw-the-names($typed, @names, $at --> Bool) {
        return False unless @names;
        return False if (@names == 1 && @names[0] eq $typed);
        my $last = $!rows - 1;
        my $p = $at ?? '@' !! '';
        my $under = %!area<left> + text-width($!m.field.text) - text-width($typed) - $p.chars;
        my $wide = @names.map({ .chars + $p.chars + 2 }).sum;
        my $nc = $under + $wide < $!cols - 2 ?? $under !! 2;
        $!cv.put($last - 1, $nc - 1, ' ' x (($wide + 1) min ($!cols - $nc)));
        for @names.kv -> $i, $n {
            my $fits = $nc + $n.chars + $p.chars <= $!cols - 2;
            $!cv.put($last - 1, $nc, '…', 'dim') unless $fits;
            last unless $fits;
            $nc = $!cv.put($last - 1, $nc, $p ~ $n, $i == 0 ?? 'bold' !! 'dim') + 2;
        }
        True;
    }
}

#| An edge of the lens, top or foot: heavy lines, the top headed by what
#| it is on and ending in the ways the arrows can take the keys.
sub lens-edge(Canvas $cv, Int $row, Int $cols, Str $style, Str :$title = '', Str :$ways = '', Bool :$foot) {
    my $len = ($cols - 2) max 0;
    my ($l, $r) = $foot ?? ('┗', '┛') !! ('┏', '┓');
    my $head = $title ne '' && text-width($title) + 6 <= $len ?? "━ $title " !! '';
    my $end = $ways ne '' && text-width($head) + text-width($ways) + 6 <= $len ?? " $ways ━" !! '';
    $cv.put($row, 0, $l ~ $head ~ '━' x ($len - text-width($head) - text-width($end)) ~ $end ~ $r, $style);
}

#| What this is, said quietly at the right of the header, where 123 says
#| its own line.
constant STRAPLINE is export = 'Ready. Set. Do.';
