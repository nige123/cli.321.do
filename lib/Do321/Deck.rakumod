use Do321::Deck::Model;

#| Whoever can draw the screen can make its model: `use Do321::Deck` hands
#| the Model on.  It stands above `unit module` because that is where an
#| EXPORT is read from.
sub EXPORT { %( Model => Model ) }

unit module Do321::Deck;

#| Mission Control's screen.  The crew's deck over the selected run's
#| conversation, an input line, and one footer that teaches the keys.
#| Below 80 columns or 22 rows the deck folds into a one-line strip.
#|
#| The screen is a reader of run directories and a writer of inbox files,
#| nothing else: closing it, or its crashing, stops no run.  Every word
#| on it comes from a run's events, its receipt or the kernel.  A run is
#| "running" only while its host is that very process; a control is
#| "confirmed" only on the run's own evidence; "quiet for 6m" is said,
#| never "stuck".
#|
#| model -> render(model, rows, cols) -> Canvas is pure, so the screens
#| are tested at every size without a terminal.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Run::Host;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Run::Words;
use Do321::Deck::Log;
use Do321::Controller;
use Do321::Learn;
use Do321::Run::Evidence;
use Do321::Deck::Welcome;
use Do321::Screen::Palette;
use Do321::CLI::Slash;
use Do321::Deck::Terrain;
use Do321::Deck::Crew;
use Do321::Deck::Marks;
use Do321::Deck::Flow::Board;
use Do321::Deck::Flow;
use Do321::Deck::Demo;

# ------------------------------------------------------------ the lens's light

# ------------------------------------------------------------ render

#| One frame of the deck being drawn: the model, the canvas and its size,
#| which layout this size and the person's choice give, and, as the
#| drawing goes down the screen, the row it has reached and where the
#| field and the foot begin.
my class DeckFrame {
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
            ?? "No {filter-word($!m.filter)} right now.  /view all shows every run."
            !! 'No runs yet.  /start <agent> <request...> begins one; it keeps going when you close this screen.';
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
        draw-help($!cv, 2, $!foot, $!cols) if $!m.help;
        draw-sheet($!cv, $!m, 2, $!foot, $!cols) if $!m.sheet;
        self.draw-the-field;
    }

    #| The strip: one line for the crew; the selected run's conversation takes the rest.
    method draw-the-top-of-the-strip {
        my $c = $!cv.put(0, 0, "{icon()} 321 ", 'brand');
        for @!crew.kv -> $i, $cr {
            my ($mark, $, $tone) = crew-line($cr, $!m.tick, :narrow);
            my $label = "{$cr.short} {$cr.name}{$i != $!m.sel && $cr.unread ?? '+' ~ $cr.unread !! ''} ";
            if $c + text-width($label) + 4 > $!cols - 4 { $!cv.put(0, $c, "+{@!crew - $i}", 'dim'); last }
            my $on = $i == $!m.sel;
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
        my $from = $sc.origin ne '' ?? ' · from ' ~ $sc.origin !! '';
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
        return if $!flow || $!terrainv;   # drawn below, once the field's room is known
        if $!lines {
            $!row = draw-tracks($!cv, $!m, @!crew, $!row, $!rows, $!w, $!empty, :panel(?$!pw), :screen($!cols));
        }
        elsif !$!rail {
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
        my $sum = "{$active} active";
        $sum ~= " · $waiting wait{$waiting == 1 ?? 's' !! ''} on you" if $waiting;
        $sum ~= " · $bad need{$bad == 1 ?? 's' !! ''} a look" if $bad;
        $sum ~= " · $done done" if $done && $!cols >= 100;
        $sum ~= ' · ' ~ ($reported ?? sprintf('$%.2f reported', $usd) !! 'no cost reported') if $!cols >= 100;
        $sum ~= " · showing {filter-word($!m.filter)}" if $!m.filter ne 'all';
        $sum ~= ' · nothing waits on you' if @!all && !$waiting && !$bad && $!m.filter eq 'all';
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
        return self.say-nobody-is-in-the-flow   if $!flow && !@!all;
        return self.draw-the-flow-beside        if $!flow && $!cols >= 120;
        return self.draw-the-flow-above         if $!flow;
        return self.draw-the-rail               if $!rail;
        return self.draw-the-evidence           if $!m.evidence && $!sc.defined && $!foot - $!row > 0;
        if $!sc.defined && $!foot - $!row > 0 {
            draw-comms($!cv, $!sc, $!row, $!foot, 0, $!w - 1, :narrow($!cols < 80));
        }
        elsif !$!sc.defined && $!foot - $!row > 2 && $!strip {
            $!cv.put($!row + 1, 1, @!all ?? $!empty !! 'No runs yet.  /start begins one.', 'dim');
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
        return unless $!sc.defined && $!m.on-agent eq '' && $!m.on-harness eq '' && $!foot - $r > 2;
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
        return unless $!sc.defined && $!m.on-agent eq '' && $!m.on-harness eq '' && $!foot - $!row > 0;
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
        $!cv.put($!row, $c, "  on {harness-name($!sc.harness)}", 'dim', :max($mid + $mw - $c)) if $!sc.harness ne '';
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
        if $!ch && palette-open($!m) { draw-palette($!cv, $!m, $!foot + 1, $!ch, $!cols) }
        elsif $!ch                   { draw-choices($!cv, $!m, $!foot + 1, $!ch, $!cols) }
        $!in = $!foot + $!ch;
        my ($prompt, $hint) = prompt-and-hint($!m, $!cols);
        my $asks = '';
        if $!m.mode eq 'confirm' && text-width($prompt) > $!cols - 2 {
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
        if $!sc.defined && $!m.input eq '' && $!m.mode eq 'input' | 'nav' | 'choice' && !$!strip {
            my $ask = "what {$!sc.display} {$!sc.short} should do, or / for a word";
            $!cv.put($!in + 1, %!area<left>, $ask, 'dim', :max($!cols - %!area<left> - 1));
        }
        # rows scrolled out of the area are counted, never silently hidden
        $!cv.put($!in, $!cols - 14, " +{%!area<above>} above ", 'dim') if %!area<above> && $!cols > 30;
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
        if $flash ne '' && text-width($flash) > $!cols - 2 {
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
            $hint = '[tab] completes the name   [enter] send';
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
        return False unless $!m.mode eq 'input' && %!area<lines>.elems == 1;
        my $mention = mention($!m.input);
        return False unless $mention;
        self.draw-the-names(|$mention);
    }

    #| The names a mention could be, as many as fit, the first in bold.
    method draw-the-names($typed, @names, $at --> Bool) {
        return False unless @names && !(@names == 1 && @names[0] eq $typed);
        my $last = $!rows - 1;
        my $p = $at ?? '@' !! '';
        my $under = %!area<left> + text-width($!m.input) - text-width($typed) - $p.chars;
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

#| Draw the whole screen into a canvas.  Pure but for a find, which moves
#| the scroll once: the model and the size in, the canvas out.
#|
#| Three layouts: the strip below 80 columns or 22 rows; the deck over
#| the conversation; and from 150 columns the crew in a rail at the left,
#| the conversation in the middle and the run's evidence at the right.
sub render(Model $m, Int $rows, Int $cols --> Canvas) is export {
    my $cv = Canvas.new(:$rows, :$cols);
    return $cv if $rows < 6 || $cols < 30;
    DeckFrame.new(:$m, :$rows, :$cols, :$cv).draw;
    $cv;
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

#| Whether the screen is the strip: too small for the deck.
sub is-strip(Int $rows, Int $cols --> Bool) is export { $cols < 80 || $rows < 22 }

#| The column the prompt begins in: under the numbers of the 3 2 1.
sub prompt-col(Int $rows, Int $cols --> Int) is export { is-strip($rows, $cols) ?? 1 !! 4 }

#| The rows kept for the 3 2 1: three, always, so nothing moves as the
#| cursor goes from run to run, and on a tall screen an empty row under
#| them, as 123 has.  None on the strip, nor while a question or a find
#| has the keys.
sub choice-rows(Model $m, Int $rows, Int $cols --> Int) is export {
    is-strip($rows, $cols) || $m.mode eq 'confirm' | 'find' ?? 0 !! $rows >= 30 ?? 4 !! 3;
}

#| The 3 2 1: what can be done about the run under the cursor, counted
#| down to the prompt.  1 is the first thing offered and stands nearest
#| the prompt: Enter does it from the lines, and it is the first the
#| arrows reach from the prompt.  Beside each, quietly, the word that
#| does the same at the prompt.  The one the arrows are on has the blue
#| arrow before it and its words blue too.
#| The words and keys of this screen, as its lines.  The words come from
#| the table the screen itself reads, so none is listed that it does not
#| take, and none it takes is left out.
sub help-lines(--> List) is export {
    my @w = run-words();
    my $wide = @w.map({ .name.chars }).max + 1;
    (
        ('head', 'Mission Control: what you can say and press'),
        ('', ''),
        ('dim', 'Type to talk to the run you are on. A line that starts with / is a word:'),
        |@w.map({ ('word', '/' ~ .name ~ ' ' x ($wide - .name.chars), .what) }),
        ('', ''),
        ('dim', 'Keys, with nothing typed:'),
        ('word', '↑     ', 'up to the 3 2 1 choices, then to the runs'),
        ('word', '3 2 1 ', 'do the choice with that number'),
        ('word', '← →   ', 'the run before or after; in the flow the arrows walk every run'),
        ('word', 'Tab   ', 'the next run that waits on you; it also completes a word or a name'),
        ('word', '/     ', 'the palette: every command here as you type, from 321, this repository, you and your skills; ↑↓ choose, Tab completes, Enter does it, Esc closes'),
        ('word', 'Enter ', 'send what is typed, or do the first choice'),
        ('word', 'Esc   ', 'back out a level'),
        ('word', 'PgUp  ', 'and PgDn: read back through the conversation'),
        ('word', 'Ctrl-G', 'write a long thought in your own editor'),
        ('dim', 'On the runs:'),
        ('word', 'n v t ', 'a new run, which runs show, the flow, lines, a table or the operations'),
        ('word', '↵ o   ', 'on the operations: why each report was taken for a step, and the report it left'),
        ('word', 'e q   ', 'a run\'s evidence, leave'),
        ('', ''),
        ('dim', 'Any key closes this.   more: 321 help tui'),
    ).List;
}

#| The help, over the work: from $top to the row above $bottom.  Where
#| it does not all fit, the words come first and the last row says so.
sub draw-help(Canvas $cv, Int $top, Int $bottom, Int $cols) {
    for $top ..^ $bottom -> $r { $cv.put($r, 0, ' ' x $cols) }
    my @l = help-lines().map(-> @line {
        @line[0] eq 'word' ?? |a-word-and-the-rows-it-runs-on(@line, $cols) !! @line.item
    });
    my $room = $bottom - $top;
    return if $room < 1;
    my $cut = @l.elems > $room;
    @l = @l.head($room - 1) if $cut && $room > 1;
    for @l.kv -> $i, @line {
        last if $i >= $room;
        draw-a-help-line($cv, $top + $i, @line, $cols);
    }
    $cv.put($bottom - 1, 1, 'Any key closes this.   all of it: 321 help tui', 'dim', :max($cols - 2)) if $cut;
}

#| A word of the help and what it does: a line too long for the screen
#| carries on below, under its own words.
my sub a-word-and-the-rows-it-runs-on(@line, Int $cols --> List) {
    my $lead = 3 + text-width(@line[1]) + 2;
    my @parts = wrap(@line[2], ($cols - $lead - 1) max 10);
    (('word', @line[1], @parts[0] // ''), |@parts.skip(1).map({ ('more', $lead, $_) }));
}

#| One row of the help: its heading, a word and what it does, the rest
#| of what it does, or a quiet line.
my sub draw-a-help-line(Canvas $cv, Int $y, @line, Int $cols) {
    given @line[0] {
        when 'head' { $cv.put($y, 1, @line[1], 'bold', :max($cols - 2)) }
        when 'word' {
            my $c = $cv.put($y, 3, @line[1], 'bold+now', :max($cols - 4));
            $cv.put($y, $c + 2, @line[2], '', :max(($cols - $c - 3) max 0));
        }
        when 'more' { $cv.put($y, @line[1], @line[2], '', :max(($cols - @line[1] - 1) max 0)) }
        default { $cv.put($y, 1, @line[1], 'dim', :max($cols - 2)) }
    }
}

#| The palette: while a line is '/' and a word, the commands it could be
#| stand where the 3 2 1 do, the best nearest the prompt, the lens on one.
sub palette-open(Model $m --> Bool) is export {
    so $m.mode eq 'input'
        && $m.input.starts-with('/')
        && !$m.input.starts-with('//')
        && !$m.input.contains(' ')
        && !$m.input.contains("\n");
}

sub palette(Model $m --> List) is export {
    $m.commands = all-commands(home => $m.home, run-words => run-words())[0].List unless $m.commands;
    find-commands($m.commands, $m.input.substr(1)).List;
}

sub draw-palette(Canvas $cv, Model $m, Int $top, Int $rows, Int $cols) {
    my @p = palette($m);
    unless @p {
        $cv.put($top + $rows - 1, 4, "no command here is like '{$m.input}'; /help lists them", 'dim', :max($cols - 6));
        return;
    }
    $m.pick = @p.end if $m.pick > @p.end;
    my $first = ($m.pick - $rows + 1) max 0;
    my $nw = (@p.map({ .name.chars }).max + 1) min 16;
    for ^$rows -> $i {
        my $c = @p[$first + $i] // last;
        my $row = $top + $rows - 1 - $i;
        my $on = $first + $i == $m.pick;
        $cv.put($row, 4, '/' ~ $c.name, $on ?? 'bold+now' !! 'now');
        if $on { $cv.put($row, 3, '❮', 'bold+now'); $cv.put($row, 5 + $c.name.chars, '❯', 'bold+now') }
        my $what = $c.description ~ ($c.kind eq 'agent' && $c.scope ne 'builtin' ?? "  ({$c.scope})" !! '');
        $cv.put($row, 7 + $nw, $what, $on ?? '' !! 'dim', :max(($cols - 8 - $nw) max 0));
    }
}

#| A native command's answer, over the work, until a key is pressed.
sub draw-sheet(Canvas $cv, Model $m, Int $top, Int $bottom, Int $cols) {
    for $top ..^ $bottom -> $r { $cv.put($r, 0, ' ' x $cols) }
    my @l = @($m.sheet<lines>).grep({ $_ !~~ /^ \s* $/ || True });
    my $room = $bottom - $top - 1;
    return if $room < 2;
    my $cut = @l.elems > $room;
    @l = @l.head($room - 1) if $cut;
    $cv.put($top + $_, 1, @l[$_], '', :max($cols - 2)) for ^@l;
    my $more = $cut ?? "   all of it: 321 {$m.sheet<words>}" !! '';
    $cv.put($bottom - 1, 1, 'Any key closes this.' ~ $more, 'dim', :max($cols - 2));
}

#| In the operations view, the step under the lens explained in full: why
#| each report was taken or left out (321 operations dossier), or the report it
#| last left (321 reports show).  Read as any native command is, with no
#| model, and shown over the work.
sub terrain-sheet(Model $m, Str $what) is export {
    my $v = $m.terrain // return;
    my @words = $what eq 'report' ?? terrain-report-words($v) !! terrain-why-words($v);
    unless @words {
        $m.tell($what eq 'report' ?? 'this step has left no report yet' !! 'the lens is on no step');
        return;
    }
    my @argv = |mission-argv(), '--plain', |@words;
    my $title = $what eq 'report' ?? 'its report' !! 'why';
    $m.sheet-job = [
        $title,
        @words.join(' '),
        start {
            my $p = run(|@argv, :out, :err);
            my $o = $p.out.slurp(:close);
            my $e = $p.err.slurp(:close);
            $o ~ $e
        },
    ];
    $m.tell("reading {$title}…");
}

#| A native command's answer has come: it goes over the work.
sub sheet-ready(Model $m --> Bool) is export {
    my $j = $m.sheet-job // return False;
    my $st = $j[2].status.Str;
    return False if $st eq 'Planned';
    my $text = $st eq 'Kept' ?? $j[2].result !! "it did not finish: {$j[2].cause.message}";
    $m.sheet = %(
        title => $j[0],
        words => $j[1],
        lines => $text.lines.List,
    );
    $m.sheet-job = Nil;
    .note("sheet {$j[0]}") with $m.log;
    True;
}

#| A slash command that is not a word of this screen: a native one is
#| 321 run for its answer, with no model; an agent one starts a run of
#| the agent, given the command's skills and asking for what it requires,
#| which the trust file grants or refuses as for anyone.
sub slash-run(Model $m, SlashCommand $c, Str $rest) is export {
    my $clear = { $m.input = ''; $m.cursor = 0; $m.pick = 0 };
    if $c.kind eq 'native' {
        my @words = native-argv($c, $rest);
        $clear();
        my @argv = |mission-argv(), '--plain', |@words;
        $m.sheet-job = [
            "/{$c.name}",
            @words.join(' '),
            start {
                my $p = run(|@argv, :out, :err);
                my $o = $p.out.slurp(:close);
                my $e = $p.err.slurp(:close);
                $o ~ $e
            },
        ];
        $m.tell("reading /{$c.name}…");
        return;
    }
    my %i = split-invocation($rest);
    my $here = $m.on-agent ne '' ?? $m.on-agent !! ($m.selected.defined ?? $m.selected.name.lc !! '');
    my ($agent, $why) = agent-for($c, %i<agent>, $here, agents-here());
    with $why { $m.tell($why); return }
    my $harness = '';
    if %i<harness> ne '' {
        my ($name, $no) = check-harness(%i<harness>);
        with $no { $m.tell($no); return }
        $harness = $name;
    }
    $clear();
    $m.tell("starting $agent on /{$c.name}…");
    my ($rd, $err) = launch($m, $agent, render-command($c, %i<args>), :via('mission-control'), :$harness,
        :want($c.requires.List), :skill($c.skills.List), :isolate($c.context eq 'isolated'));
    with $err { $m.tell("not started: $_"); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
    my $asking = $c.requires ?? ", asking for {$c.requires.join(', ')}" !! '';
    $m.tell("started $agent {$rd.short} on /{$c.name}" ~ $asking ~ '; it keeps going when you leave');
}

sub draw-choices(Canvas $cv, Model $m, Int $top, Int $rows, Int $cols) {
    my @c = choices-for($m);
    # the words begin in one column, a little past the longest choice
    my $at = 4 + 4 + (@c.map({ text-width(.<label>) }).max // 0) + 3;
    for @c.kv -> $i, %c {
        my $n = $i + 1;
        my $row = $top + 3 - $n;
        my $on = $m.mode eq 'choice' && $m.lit == $n;
        # the lens about the choice's number, as 123 draws it: 1. is ❮1❯
        # while the arrows are on it, its bracket where the point was
        $cv.put($row, 4, "$n.  {%c<label>}", $on ?? 'now' !! '', :max($cols - 6));
        if $on { $cv.put($row, 3, '❮', 'bold+now'); $cv.put($row, 5, '❯', 'bold+now') }
        my $word = (%c<word> // %c<type> // '').trim;
        $cv.put($row, $at, $word, 'dim') if $word ne '' && $at + text-width($word) < $cols - 1;
    }
}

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
                Bool :$panel = False, Int :$screen = $cols --> Int) {
    Tracklines.new(:$cv, :$m, :@crew, :$top, :$rows, :$cols, :$empty, :$panel, :$screen).draw;
}

#| The lower window is the focus lens: it says in full what the lens is
#| on, run, agent or harness, under a title bar in reverse, so it reads as
#| the window onto that one thing.  Returns the next free row.
#| The lens's window being drawn: where it is on the screen, and the row
#| the drawing has reached.
my class LensWindow {
    has Canvas $.cv;
    has Model $.m;
    has Int $.top;
    has Int $.cols;
    has Int $.left;
    has Bool $.bar;
    has $!row;
    has $!sc;
    has %!zone;

    submethod TWEAK {
        $!row = $!top;
        $!sc = $!m.selected;
        %!zone = $!m.zones;
    }

    #| Says what the lens is on: a harness, an agent, or the job under the
    #| cursor.  Returns the next free row.
    method draw(--> Int) {
        return self.draw-a-harness if $!m.on-harness ne '';
        return self.draw-an-agent  if $!m.on-agent ne '';
        self.draw-the-job if $!sc.defined;
        $!row;
    }

    #| The title bar: the whole width, in reverse, while the flow has it.
    method title(**@parts) {
        $!cv.put($!row, $!left, ' ' x ($!cols - $!left), 'rev') if $!bar;
        my $c = $!left + 1;
        for @parts -> ($t, $s) {
            my $style = $!bar ?? ($s ?? "$s+" !! '') ~ 'rev' !! $s;
            $c = $!cv.put($!row, $c, fit($t, ($!cols - $c - 1) max 0), $style);
        }
        $!row++;
    }

    #| A labelled line, where there is something to say.
    method line(Str $label, Str $text, Str $style = '') {
        return if $text eq '';
        $!cv.put($!row, $!left + 3, $label, 'dim') if $label ne '';
        $!cv.put($!row, $!left + 3 + ($label ne '' ?? 13 !! 0), fit($text, ($!cols - $!left - 17) max 8), $style);
        $!row++;
    }

    #| The lens on a harness: what it is here, what it can hold to, what is on it.
    method draw-a-harness(--> Int) {
        my %h = $!m.harnesses.first({ .<display> eq $!m.on-harness }) // %( display => $!m.on-harness );
        self.title(
            (%h<display>, 'bold'),
            (%h<version> ?? "  {%h<version>}" !! '', ''),
            (%h<available> ?? '  · here' !! %h<adapter> ?? '  · not here' !! '', ''),
        );
        my @on = $!m.crew.grep({ .harness ne '' && harness-name(.harness) eq %h<display> });
        my $at = @on.grep({ %!zone{.id} eq 'now' }).elems;
        my $today = @on ?? " · {@on.elems} today" !! '';
        self.line('now', "$at run{$at == 1 ?? '' !! 's'} at work" ~ $today);
        self.say-what-it-holds-to($_) with %h<adapter>;
        my @w = $!m.work.grep({ .harness ne '' && harness-name(.harness) eq %h<display> });
        self.line('30 days', work-words(@w));
        self.line('', "more: 321 harness can {%h<adapter> // ''}".trim, 'dim');
        $!row;
    }

    #| What a harness's adapter holds a run to, and what it cannot.
    method say-what-it-holds-to($adapter) {
        my $ad = known-registry().get($adapter) // return;
        my %ab = abilities($ad);
        self.line('holds to', %ab<enforces>.join(', '));
        self.line('cannot', %ab<cannot>.join(', '), 'wait');
    }

    #| The lens on an agent: who it is, and what the record says of it,
    #| every figure from receipts and outcomes on this machine.
    method draw-an-agent(--> Int) {
        my @its = $!m.crew.grep({ .name eq $!m.on-agent });
        my $who = @its.head;
        return $!row without $who;
        my $hue = $who.accent eq 'wait' ?? 'now' !! $who.accent;
        my $id = ($who.run<agent> // {})<id> // '';
        my $role = agent-role($!m.home, $id);
        self.title(
            ('■ ', $!bar ?? '' !! $hue),
            ($who.display, 'bold'),
            ($who.byline ne '' ?? ", {$who.byline}" !! '', ''),
            ($role ne '' ?? "  · $role" !! '', ''),
        );
        my $at = @its.grep({ %!zone{.id} eq 'now' }).elems;
        my $next = @its.grep({ %!zone{.id} eq 'next' }).elems;
        my $waits = @its.grep({ needs-you($_) }).elems;
        my $now = ($at ?? "$at at work" !! 'nothing at work')
            ~ ($next ?? " · $next next" !! '')
            ~ ($waits ?? " · $waits wait{$waits == 1 ?? 's' !! ''} on you" !! '');
        self.line('now', $now);
        self.say-its-record($who, $id);
        $!row;
    }

    #| What the record says of an agent: its last 30 days, how they ended,
    #| its lessons, how it compares with the 30 before, and its harnesses.
    method say-its-record($who, Str $id) {
        my $lc = $who.run<agent><name> // $!m.on-agent.lc;
        my @w = $!m.work.grep({ .who eq $lc });
        self.line('30 days', work-words(@w));
        self.line('outcomes', outcome-words(@w));
        my %s = sums(@w);
        self.line('stepped in', %s<driven-runs>
            ?? "on {%s<stepped-in-runs>} of the {%s<driven-runs>} runs an outcome counted"
            !! '');
        self.line('lessons', lesson-words($!m, $id, @w));
        # against its 30 days before, like with like, where both have enough
        my @before = $!m.work(:before).grep({ .who eq $lc });
        for compare-periods(@w, @before).grep({ .<rate> || .<measure> eq 'median time' }).head(3) -> %c {
            self.line('since before', since-before(%c), 'dim');
        }
        my %by;
        %by{harness-name(.harness)}.push($_) for @w.grep(*.harness ne '');
        my @by-harness = %by.keys.sort({ -%by{$_}.elems }).map({
            "$_ {%by{$_}.elems}, {%by{$_}.grep(*.finished).elems} finished"
        });
        self.line('harnesses', @by-harness.join(' · '));
    }

    #| The job under the cursor: what it is, then how it stands.
    method draw-the-job {
        my ($mark, $tone) = track-mark($!sc, $!m.tick, :answered(%!zone{$!sc.id} eq 'done'));
        # its mark, without the cursor: the cursor is in one place only
        self.title(
            ("$mark ", $!bar ?? '' !! $tone),
            ($!sc.display, 'bold' ~ ($!bar ?? '' !! '+' ~ $!sc.accent)),
            (" {$!sc.short}  ", 'bold'),
            ($!sc.request, 'bold'),
        );
        # what a person wants at a glance: how it stands, the time it has
        # taken, what it has cost, and the harness it is on.  These are
        # kept whole; the status takes the room that is left.
        my ($, $word, $wt) = crew-line($!sc, $!m.tick, :narrow($!cols - $!left < 110));
        my $time = met($!sc);
        my $rest = ($time ne '' ?? " · $time" !! '')
            ~ ($!sc.state.cost-reported ?? " · {$!sc.state.cost-text}" !! '')
            ~ ($!sc.harness ne '' ?? " · on {harness-name($!sc.harness)}" !! '')
            ~ ($!sc.state.model ne '' && $!cols - $!left >= 110 ?? ", {$!sc.state.model}" !! '');
        my $from = $!sc.origin ne '' ?? " · from {$!sc.origin}" !! '';
        my $room = ($!cols - $!left - 4 - text-width($rest)) max 12;
        my $c = $!cv.put($!row, $!left + 3, fit($word, $room), $wt eq 'ok' | 'now' ?? '' !! $wt);
        $c = $!cv.put($!row, $c, fit($rest, $!cols - $c - 1));
        $!cv.put($!row, $c, fit($from, $!cols - $c - 1), 'dim') if $!cols - $c > 12;
        $!row++;
        $!row = draw-ending($!cv, $!sc, $!row, $!cols, :$!left);
    }
}

#| Draw the lens's window from $top down.  Returns the next free row.
sub draw-detail(Canvas $cv, Model $m, Int $top, Int $cols, Int :$left = 0, Bool :$bar = False --> Int) {
    LensWindow.new(:$cv, :$m, :$top, :$cols, :$left, :$bar).draw;
}

#| One measure of an agent's last 30 days against its 30 before: which
#| way it went, the two figures, and how many runs each stands on.
my sub since-before(%c --> Str) {
    my sub fig($v) { %c<rate> ?? (($v * 100).round ~ '%') !! duration($v.Int) }
    my $arrow = %c<before> == %c<now> ?? '=' !! %c<now> < %c<before> ?? '↓' !! '↑';
    my $runs = "({%c<runsBefore>} and {%c<runsNow>} runs)";
    "{%c<measure>} $arrow {fig(%c<before>)} to {fig(%c<now>)} $runs, {%c<group>.subst(/^ \S+ ' on '/, '')}";
}

#| A set of runs in a line: how many, how many finished, the middle time,
#| and what cost was reported, on how many of them.  '' for none.
sub work-words(@w --> Str) is export {
    return '' unless @w;
    my %s = sums(@w);
    my @p = "{%s<runs>} run{%s<runs> == 1 ?? '' !! 's'}", "{%s<finished>} finished";
    @p.push("median {duration(%s<median-seconds>)}") if %s<median-seconds>.defined && %s<median-seconds> > 0;
    @p.push(%s<priced-runs> ?? "{money(%s<usd>)} reported on {%s<priced-runs>}" !! 'no cost reported');
    @p.join(' · ');
}

#| What was said of a set of runs: by whom it was judged, and how many
#| nobody has said anything of.  '' for none.
sub outcome-words(@w --> Str) is export {
    return '' unless @w;
    my %s = sums(@w);
    my @p;
    @p.push("{%s<accepted>} accepted") if %s<accepted>;
    @p.push("{%s<corrected>} corrected") if %s<corrected>;
    @p.push("{%s<rejected>} rejected") if %s<rejected>;
    @p.push("{%s<unknown>} not said");
    @p.join(' · ');
}

#| The lessons for an agent in the places it has worked, by where each
#| stands: kept, on trial, reverted.  Read in each place's own folder;
#| nothing leaves it.  '' where there are none.
sub lesson-words(Model $m, Str $id, @w --> Str) is export {
    my @places = @w.map(*.place).grep(* ne '').unique;
    my @l = @places.map({ |lessons($_) }).grep({
        lesson-applies($_, agent => $id) || (.<state> // '') eq 'reverted'
    });
    return @places ?? 'none yet, in the places it worked' !! '' unless @l;
    my %n = @l.classify({ .<state> // 'trial' }).map({ .key => .value.elems });
    (
        ("{%n<kept>} kept" if %n<kept>),
        ("{%n<trial>} on trial" if %n<trial>),
        ("{%n<reverted>} reverted" if %n<reverted>),
    ).join(' · ') ~ " · in {@places.elems} place{@places == 1 ?? '' !! 's'}";
}

#| The receipt view, in the lens's window: a run that has ended, read
#| back from its receipt and what was kept beside it, section by section;
#| a run still going, its live evidence.  What does not fit is one key
#| away at the shell, and the last row says which.
sub draw-receipt(Canvas $cv, Model $m, Crew $sc, Int $top, Int $bottom, Int $left, Int $w) is export {
    unless $sc.rd.receipt-file.e {
        draw-evidence($cv, $sc, $top, $bottom, $left, $w);
        return;
    }
    my $row = $top;
    my @s = evidence-sections(run-evidence($sc.rd, $m.home));
    for @s -> %s {
        last if $row >= $bottom - 1;
        $cv.put($row++, $left, %s<title>, %s<title> eq 'NOT ESTABLISHED' ?? 'wait' !! 'dim');
        $row = draw-receipt-rows($cv, %s<rows>.list, $row, $bottom, $left, $w);
    }
    return unless $row >= $bottom - 1;
    $cv.put($bottom - 1, $left, fit("all of it: 321 receipt show {$sc.short}  ·  e puts it away", $w), 'dim');
}

#| A section's rows, each marked by its tone, as far down as there is
#| room.  Returns the row after the last.
my sub draw-receipt-rows(Canvas $cv, @rows, Int $top, Int $bottom, Int $left, Int $w --> Int) {
    my $kw = 16;
    my $row = $top;
    for @rows -> ($k, $t, $tone) {
        last if $row >= $bottom - 1;
        my $mark = $tone eq 'ok' ?? '✓' !! $tone eq 'bad' ?? '✗' !! $tone eq 'wait' ?? '?' !! ' ';
        $cv.put($row, $left, $mark, $tone eq 'dim' ?? '' !! $tone);
        $cv.put($row, $left + 2, fit($k, $kw - 1), 'dim');
        $cv.put($row++, $left + 2 + $kw, fit($t, ($w - $kw - 2) max 8), $tone eq 'dim' ?? 'dim' !! '');
    }
    $row;
}

#| How a run that has ended stands, in its own words and the runtime's:
#| a run that waits on the person says so first and asks its question; a
#| finished one says what its receipt is, signed or not, and what the
#| agent said of its work, as the agent's word, never as proof.
sub draw-ending(Canvas $cv, Crew $sc, Int $top, Int $cols, Int :$left = 0 --> Int) {
    my $row = $top;
    return $row unless $sc.phase eq 'ended';
    my %r = $sc.rd.receipt;
    if $sc.outcome eq 'blocked' {
        my $c = $cv.put($row, $left + 3, '◧ NEEDS YOU', 'bold+wait');
        my $ask = ($sc.state.summary || %r<summary> // '').subst(/\s+/, ' ', :g);
        $cv.put($row, $c + 2, fit($ask, $cols - $c - 3), 'bold') if $ask ne '';
        $row++;
        $cv.put($row++, $left + 5, fit('nothing goes on until you answer; [1] answers it', $cols - $left - 6), 'dim');
        return $row;
    }
    return $row unless %r;
    my $signed = (%r<signature> // '') ne '';
    my $said = (%r<summary> // '').subst(/\s+/, ' ', :g);
    my $c = $cv.put($row, $left + 3, $signed ?? '✓ receipt, signed' !! '· receipt, unsigned', $signed ?? 'ok' !! 'dim');
    $cv.put($row, $c, fit("  {$sc.display} said: $said", $cols - $c - 1), 'dim') if $said ne '';
    $row + 1;
}

# ------------------------------------------------------------ the flow

#| An agent's role as the registry this machine synced gives it, or ''.
#| Read as data: nothing is loaded and nothing about any agent is known here.
sub agent-role(IO::Path $home, Str $id --> Str) is export {
    return '' if $id eq '';
    my $f = $home.add('registry').add('agents.json');
    return '' unless $f.e;
    my $doc = try parse-json($f.slurp);
    return '' unless $doc ~~ Associative;
    my $a = @($doc<agents> // []).first({ $_ ~~ Associative && (.<id> // '') eq $id });
    ($a // {})<role> // '';
}

#| What this is, said quietly at the right of the header, where 123 says
#| its own line.
constant STRAPLINE is export = 'Ready. Set. Do.';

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
sub draw-panel(Canvas $cv, Model $m, Int $top, Int $bottom, Int $at, Int $width) {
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

#| The deck: a table of runs, never more than a third of the screen, then
#| who the selected run is.  Returns the next free row.
sub draw-deck(Canvas $cv, Model $m, @crew, Int $top, Int $rows, Int $cols, Str $empty --> Int) {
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
    $first = $m.sel - $deck-max + 2 if $m.sel >= $deck-max - 1 && @crew > $deck-max;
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
    my $sel = $i == $m.sel;
    $word ~= " · {$cr.unread} new" if !$sel && $cr.unread;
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
sub draw-rail(Canvas $cv, Model $m, @crew, Int $top, Int $bottom, Int $w, Str $empty) {
    my $fits = ($bottom - $top) div 2;
    my $first = $m.sel >= $fits ?? $m.sel - $fits + 1 !! 0;
    my $r = $top;
    for @crew.kv -> $i, $cr {
        next if $i < $first;
        if $r + 1 >= $bottom { $cv.put($bottom - 1, 2, "and {@crew - $i} more  ↑↓", 'dim'); last }
        my $sel = $i == $m.sel;
        my ($mark, $word, $tone) = crew-line($cr, $m.tick, :narrow);
        $word ~= " · {$cr.unread} new" if !$sel && $cr.unread;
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

#| A run's evidence, each row from a file or the kernel, with its source
#| where the words alone would overclaim.
sub evidence-rows(Crew $c --> List) is export {
    (|rows-on-how-it-stands($c), |rows-on-what-it-used($c), |rows-on-what-it-knew($c),
     |rows-on-its-host($c), |rows-on-where-it-works($c), |rows-on-its-record($c)).List;
}

my sub rows-on-how-it-stands(Crew $c --> Array) {
    my $s = $c.state;
    my @r;
    @r.push(['phase', $c.phase ~ ($c.outcome ne '' ?? ", {$c.outcome}" !! ''), '']);
    my $h = $c.harness;
    my $harness = $h ne '' ?? harness-name($h) ~ ($s.harness eq '' ?? ', asked for' !! '') !! 'not chosen yet';
    @r.push(['harness', $harness, '']);
    with known-registry().get($h) -> $a {
        my %ab = abilities($a);
        @r.push(['cannot', %ab<cannot>.join(', '), 'wait']) if %ab<cannot>;
    }
    my $held = held-words($c.rd.receipt);
    @r.push(['held to', $held ~ ', by policy', '']) if $held ne '';
    @r.push(['ran on', $s.ran-on ~ ($s.profile ne '' ?? " ({$s.profile})" !! ''), '']) if $s.ran-on ne '';
    @r;
}

my sub rows-on-what-it-used(Crew $c --> Array) {
    my $s = $c.state;
    my @r;
    @r.push(['attempts', $s.attempts.Str, '']);
    @r.push(['tools', many-of($s.tools, 'call'), '']);
    @r.push(['cost', $s.cost-reported ?? "{$s.cost-text}, as the harness reported it" !! 'none reported yet', '']);
    @r.push(['tokens', $s.tokens-text ne '' ?? $s.tokens-text !! 'not reported', $s.tokens-text ne '' ?? '' !! 'dim']);
    @r;
}

#| What the run was started knowing, and what has been said of it since.
my sub rows-on-what-it-knew(Crew $c --> Array) {
    my @r;
    my %ap = runs-applied($c.rd.dir.parent.parent){$c.id} // {};
    @r.push(['place', %ap<place>, '']) if (%ap<place> // '') ne '';
    my @lessons = @(%ap<lessons> // []);
    @r.push(['lessons', @lessons.join(', ') ~ ', given as advice', '']) if @lessons;
    if $c.phase eq 'ended' {
        my %oc = run-outcomes($c.rd.dir.parent.parent){$c.id} // {};
        my $said = (%oc<outcome> // '') ne '';
        my $outcome = $said
            ?? "{%oc<outcome>}, said by {%oc<by> // '?'}"
            !! 'not yet said: 321 outcome ' ~ $c.short ~ ' accepted';
        @r.push(['outcome', $outcome, $said ?? '' !! 'dim']);
    }
    @r;
}

my sub rows-on-its-host(Crew $c --> Array) {
    my %h = $c.rd.host;
    my $hb = $c.heartbeat-age;
    my @r;
    my $heartbeat = $hb >= 0 ?? ", heartbeat {$hb}s ago" !! '';
    my $host = %h<pid> ?? "pid {%h<pid>}" ~ $heartbeat !! 'not started yet';
    @r.push(['host', $host, $hb > HEARTBEAT-STALE && $c.active ?? 'wait' !! '']);
    my $u = $c.status<usage>;
    if $u ~~ Associative && $c.active {
        my $n = ($u<processes> // 0).Int;
        @r.push(['below it', "$n process{$n == 1 ?? '' !! 'es'}", '']);
        my $seconds = ($u<cpuSeconds> // 0).Num;
        my $megabytes = (($u<rssBytes> // 0) / 1_048_576).Int;
        @r.push(['cpu, mem', sprintf('%.1fs, %d MB', $seconds, $megabytes), '']);
    }
    @r;
}

my sub rows-on-where-it-works(Crew $c --> Array) {
    my @r;
    @r.push(['workspace', ($c.run<workspace> // '') || 'none', '']);
    # where the work came from: the issuer's own references, or this machine
    my $in-mission-control = (($c.run<launchedBy> // {})<via> // '') eq 'mission-control';
    my $here = 'started here' ~ ($in-mission-control ?? ', in Mission Control' !! '');
    @r.push(['from', $c.origin ne '' ?? $c.origin !! $here, '']);
    # iz4's last word on that workspace, in its own words, as the status line shows it
    with iz4-last-line(($c.run<workspace> // '') ~~ Str ?? ($c.run<workspace> // '') !! '') -> $iz4 {
        my $tone = $iz4.starts-with('◈') ?? 'ok' !! $iz4.starts-with('✗') ?? 'bad' !! 'wait';
        @r.push(['iz4', $iz4.subst(/^ \S+ ' IZ4: '/, ''), $tone]) if $iz4 ne '';
    }
    @r;
}

my sub rows-on-its-record(Crew $c --> Array) {
    my $s = $c.state;
    my @r;
    my $ctl = control-note($c) || $s.open-control;
    @r.push(['control', $ctl || 'none open', $ctl.contains('unconfirmed') ?? 'wait' !! '']);
    my $receipt = $c.rd.receipt-file.e ?? 'written by the runtime'
               !! $c.rd.ended-file.e    ?? 'none; ended.json has the basis'
               !!                          'not yet';
    @r.push(['receipt', $receipt, '']);
    @r.push(['log', many-of($c.total, 'line') ~ ($s.dropped ?? ", {$s.dropped} only in events.jsonl" !! ''), '']);
    @r;
}

sub draw-evidence(Canvas $cv, Crew $c, Int $top, Int $bottom, Int $left, Int $w) {
    $cv.put($top, $left, 'EVIDENCE', 'dim');
    my $r = $top + 1;
    for evidence-rows($c) -> @e {
        last if $r >= $bottom;
        $cv.put($r, $left, pad(@e[0], 10), 'dim');
        $cv.put($r, $left + 10, fit(@e[1], $w - 10), @e[2]);
        $r++;
    }
}

#| The selected run's conversation in a box, following the newest line
#| unless the person scrolled up, or a find asked for a line.
sub draw-comms(Canvas $cv, Crew $sc, Int $top, Int $bottom, Int $left, Int $width, Bool :$narrow = False) {
    my $rows = $bottom - $top;
    return if $rows <= 0;
    my @starts;
    my @lines = comms-lines($sc, $width, :$narrow, :@starts);
    my $total = @lines.elems;
    with $sc.find-at -> $i {
        $sc.scroll = ($total - (@starts[$i] // 0) - ($rows div 2)) max 0;
        $sc.find-at = Int;
    }
    $sc.scroll-max = ($total - $rows) max 0;
    my $scroll = $sc.scroll min ($total - $rows max 0);
    $sc.scroll = $scroll;
    my $end = $total - $scroll;
    my $start = ($end - $rows) max 0;
    # what is said fills its space from the bottom, as 123's talk does:
    # the newest stands just over the choices, and spare rows are above
    my $pad = ($rows - ($end - $start)) max 0;
    my $r = $top + $pad;
    for @lines[$start ..^ $end] -> @l {
        draw-a-said-line($cv, $r, $left, $width, @l);
        $r++;
    }
    # the line a find stopped on is lit, as much of it as shows
    with $sc.hit -> $abs {
        my $h = $abs - $sc.state.dropped;
        my $lit = $h >= 0 && @starts[$h].defined ?? @starts[$h] ..^ (@starts[$h + 1] // $total) !! ();
        $cv.tint($top + $pad + $_ - $start, $left, $left + $width, 'sel') for $lit.grep({ $start <= $_ < $end });
    }
    if $scroll > 0 { $cv.put($bottom - 1, $left + $width - 21, pad("▼ {$scroll} more below", 21), 'dim') }
    else { $sc.seen = $sc.total }
}

#| One row of the conversation: its runs of text, each in its style, as
#| far as the width goes.
my sub draw-a-said-line(Canvas $cv, Int $r, Int $left, Int $width, @l) {
    my $c = $left;
    for @l -> ($text, $style) { $c = $cv.put($r, $c, $text, $style, :max(($left + $width - $c) max 0)) }
}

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
    if $cc >= $width && $cr == @lines.end { @lines.push(''); $cr++; $cc = 0 }
    my $top = @lines > $max ?? (($cr - $max + 1) max 0) min (@lines - $max) !! 0;
    %(
        lines => @lines[$top ..^ (($top + $max) min @lines.elems)].List,
        row   => $cr - $top,
        col   => $cc,
        above => $top,
        total => @lines.elems,
    );
}

#| The input area for this frame: its width, its rows and the cursor.
sub input-area(Model $m, Int $rows, Int $cols --> Hash) is export {
    my ($prompt) = prompt-and-hint($m, $cols);
    my $pc = ($prompt eq FIELD ?? field-col($rows, $cols) !! prompt-col($rows, $cols)) + text-width($prompt) + 1;
    my $t = $m.mode eq 'input' | 'find' ?? $m.input !! '';
    my %l = input-layout($t, $m.cursor, $cols - $pc - 1, $m.mode eq 'input' ?? input-max($rows) !! 1);
    %( |%l, left => $pc, height => %l<lines>.elems );
}

#| Where the cursor goes: in the typed text, on whichever row it is.
sub cursor-at(Model $m, Int $rows, Int $cols --> List) is export {
    return (-1, 0) unless $m.mode eq 'input' | 'find';
    my %a = input-area($m, $rows, $cols);
    ($rows - 1 - (is-strip($rows, $cols) ?? 0 !! 1) - %a<height> + %a<row>, (%a<left> + %a<col>) min ($cols - 1));
}

#| The field's word in its lens.
constant FIELD is export = '❮DO❯';

#| The column the field's lens begins in: the lit choice's '❮' stands there too.
sub field-col(Int $rows, Int $cols --> Int) { (prompt-col($rows, $cols) - 1) max 0 }

sub prompt-and-hint(Model $m, Int $cols --> List) {
    my $sc = $m.selected;
    given $m.mode {
        when 'confirm' { return ($m.confirm[0], '[y] yes   any other key cancels') }
        when 'find' {
            my $whose = $sc.defined ?? $sc.name ~ ' ' ~ $sc.short !! 'this run';
            return ('find ❯', "words in {$whose}'s conversation   [enter] older match   [esc] back");
        }
    }
    # the field, as 123 draws it: its word in the lens, in the column of
    # the 3 2 1's numbers; who the words go to is the run the lens is on
    my $to = FIELD;
    given $m.mode {
        when 'nav'    { return ($to, keys-on-the-runs($m)) }
        when 'choice' { return ($to, the-keys('[↑↓] choice', '[enter] do it', '[esc] back')) }
    }
    my $slash = slash-hint($m);
    return ($to, $slash) if $slash ne '';
    ($to, the-keys('[enter] send', '[↑] choose', '[esc] back', '/ a word'));
}

#| The footer is the keys that matter here, each in brackets with its
#| word, as 123 writes them.
my sub the-keys(*@k) { @k.join('   ') }

#| The keys while the arrows are on the runs: about three, with their
#| verbs, as 123 has it; the rest are under [h] and /help.
my sub keys-on-the-runs(Model $m --> Str) {
    if $m.layout eq 'terrain' {
        return the-keys('[↑↓] steps', '[enter] why each was taken', '[o] its report', '[t] next view', '[h] more');
    }
    return keys-in-the-flow($m) if $m.layout eq 'flow' && !$m.zoom;
    my @k = $m.zoom ?? '[esc] every line' !! $m.layout eq 'lines' ?? '[←→↑] move' !! '[↑↓] move';
    @k.append: '[3 2 1] choose', '[↓] say', '[h] more';
    the-keys(@k);
}

#| In the flow, what the lens is on says what can be done: an agent, a
#| harness or a run.
my sub keys-in-the-flow(Model $m --> Str) {
    if $m.on-agent ne '' {
        my $enter = '[enter] ' ~ ($m.only ne '' ?? 'every agent' !! 'only its runs');
        return the-keys('[←→↑↓] move', $enter, '[tab] next part', '[h] more');
    }
    return the-keys('[←→↑↓] move', '[tab] next part', '[h] more') if $m.on-harness ne '';
    my $e = '[e] ' ~ ($m.evidence ?? 'conversation' !! 'receipt');
    the-keys('[←→↑↓] move', '[3 2 1] choose', $e, '[↓] say', '[h] more');
}

#| A run's conversation being laid out as screen rows, each a list of
#| [text, style]: the run, the width, and the two columns every row
#| begins with, the time and who spoke.
my class Conversation {
    has Crew $.c;
    has Int $.w;
    has Int $!time-w = 7;
    has Int $!who-w;

    submethod TWEAK { $!who-w = ($!c.name.chars + 1) max 4 }

    method rows(:@starts --> List) {
        my @out;
        if $!c.state.dropped {
            my $where = fit("· {$!c.state.dropped} earlier lines are in {$!c.rd.events-file}", $!w - $!time-w);
            @out.push([[' ' x $!time-w, ''], [$where, 'dim']]);
        }
        for $!c.state.lines -> $l {
            @starts.push(@out.elems);
            @out.append(self.rows-of($l));
        }
        @out.append(self.rows-being-sent);
        # a run that ended without a word from its log still says how it ended
        if !$!c.state.lines.first(*.who eq 'end') && $!c.phase eq 'ended' | 'lost' {
            my ($mark, $word, $tone) = crew-line($!c, 0);
            @out.push([[' ' x $!time-w, ''], ["$mark $word", "bold+$tone"]]);
        }
        @out.List;
    }

    method rows-of($l --> Array) {
        given $l.who {
            when 'tool' | 'note' { self.rows-of-a-note($l) }
            when 'end'           { self.rows-of-the-ending($l) }
            default              { self.rows-of-words($l) }
        }
    }

    #| What a tool did, or a note: quieter, under nobody's name.
    method rows-of-a-note($l --> Array) {
        my @rows;
        my $t = hhmm($l.at);
        my $mark = $l.mark;
        my $text = "· {$l.text}";
        my $room = $!w - $!time-w - $!who-w - (text-width($mark) + 2);
        my @wr = wrap($text, $room max 10);
        for @wr.kv -> $i, $part {
            my @row =
                [' ' ~ pad($i ?? '' !! $t, $!time-w - 1), 'dim'],
                [' ' x $!who-w, ''],
                [pad($part, $room), $l.tone eq '' ?? 'dim' !! $l.tone];
            @row.push([' ' ~ $mark, $l.tone || 'dim']) if $i == 0 && $mark ne '';
            @rows.push(@row);
        }
        @rows;
    }

    #| How the run ended, in its own mark and tone.
    method rows-of-the-ending($l --> Array) {
        my @rows;
        my $t = hhmm($l.at);
        for wrap($l.text, $!w - $!time-w - 3).kv -> $i, $part {
            @rows.push([
                [' ' ~ pad($i ?? '' !! $t, $!time-w - 1), 'dim'],
                [($i ?? '  ' !! (crew-line($!c, 0)[0] ~ ' ')), $l.tone],
                [$part, "bold+{$l.tone}"],
            ]);
        }
        @rows;
    }

    #| What the agent said, or the person: the speaker's name on the first row.
    method rows-of-words($l --> Array) {
        my @rows;
        my $t = hhmm($l.at);
        my $mark = $l.mark;
        my $who = $l.who eq 'you' ?? 'you' !! $!c.name;
        my $room = $!w - $!time-w - $!who-w - ($mark ne '' ?? text-width($mark) + 2 !! 0);
        my @wr = wrap($l.text, $room max 10);
        for @wr.kv -> $i, $part {
            my $speaker = $l.who eq 'you' ?? 'bold' !! 'bold+' ~ $!c.accent;
            my @row = [' ' ~ pad($i ?? '' !! $t, $!time-w - 1), 'dim'], [pad($i ?? '' !! $who, $!who-w), $speaker];
            # the mark stands at the end of the first row
            my $marked = $mark ne '' && $i == 0;
            @row.push([$marked ?? pad($part, $room) !! $part, '']);
            @row.push(['  ' ~ $mark, $l.tone || 'dim']) if $marked;
            @rows.push(@row);
        }
        @rows;
    }

    #| What this screen sent and the host has not yet delivered, echoed at
    #| once, and called unconfirmed when no answer comes.
    method rows-being-sent(--> Array) {
        my @rows;
        for $!c.sent.kv -> $id, @v {
            next unless @v[0] eq 'steer' && !$!c.state.controls{$id};
            my $late = now.Num - @v[1] > ACK-TIMEOUT;
            my $mark = $late ?? '… unconfirmed' !! '· sending';
            my $room = $!w - $!time-w - $!who-w - text-width($mark) - 2;
            my $said = pad(fit((@v[2] // '').subst("\n", ' ', :g), $room), $room);
            @rows.push([
                [' ' x $!time-w, ''],
                [pad('you', $!who-w), 'bold'],
                [$said, ''],
                ['  ' ~ $mark, $late ?? 'wait' !! 'dim'],
            ]);
        }
        @rows;
    }
}

#| A run's conversation as screen lines: each a list of [text, style].
#| :@starts receives the first screen line of each conversation line.
sub comms-lines(Crew $c, Int $w, Bool :$narrow = False, :@starts --> List) is export {
    Conversation.new(:$c, :$w).rows(:@starts);
}

# ------------------------------------------------------------ actions

#| The 3 2 1 for the run under the cursor: at most three things, the
#| first the likeliest.  Each is a word run as if typed at the prompt
#| (word), words begun at the prompt for the person to finish (type), or
#| something that only shows (act).  What a word sends is as careful as
#| when it is typed: a stop or a run again still asks first.
sub choices-for(Model $m --> List) is export {
    return choices-for-an-agent($m) if $m.layout eq 'flow' && $m.on-agent ne '';
    my $c = $m.selected;
    return (%( label => 'Start an agent on something', type => '/start ' ),).List unless $c.defined;
    RunChoices.new(:$m, :$c).three;
}

#| In the flow, with the lens on an agent: its runs alone or everyone's,
#| and something new for it.
my sub choices-for-an-agent(Model $m --> List) {
    my $who = $m.crew.first({ .name eq $m.on-agent });
    my $n = $who.defined ?? $who.display !! $m.on-agent;
    (
        $m.only eq $m.on-agent
            ?? %( label => "Every agent's runs", act => 'all' )
            !! %( label => "Only {$n}'s runs", act => 'only' ),
        %( label => "Start $n on something", type => "/start {$m.on-agent.lc} " ),
    ).List;
}

#| What can be offered for one run: each thing by name, and which three
#| fit how the run stands.
my class RunChoices {
    has Model $.m;
    has Crew $.c;

    method watch {
        return %( label => 'Back to every line', act => 'unzoom' ) if $!m.zoom;
        %( label => "Watch {$!c.display} alone", act => 'zoom' );
    }
    method look {
        return %( label => 'Put the evidence away', act => 'evidence' ) if $!m.evidence;
        %( label => 'See the evidence', act => 'evidence' );
    }
    method stop  { %( label => 'Stop it', word => '/stop' ) }
    method again { %( label => 'Run it again', word => '/restart' ) }
    method force { %( label => 'Force stop it', act => 'force' ) }
    method anew  { %( label => "Start {$!c.display} on something new", type => "/start {$!c.name.lc} " ) }
    method answer { %( label => "Answer {$!c.display}", type => '' ) }
    method more   { %( label => "Ask {$!c.display} for more", type => '' ) }

    #| A control nobody acknowledged, a run lost, or one that will not
    #| end: the way out is to force it.
    method must-be-forced(--> Bool) { needs-forcing($!c) }

    method three(--> List) {
        my @a = self.for-its-phase;
        # a control nobody acknowledged: the way out leads
        @a = (self.force, |@a).head(3) if self.must-be-forced && !@a.first({ (.<act> // '') eq 'force' });
        @a.head(3).List;
    }

    method for-its-phase(--> List) {
        given $!c.phase {
            when 'running'  { (self.watch, %( label => 'Hold it', word => '/hold' ), self.stop) }
            when 'held'     { (%( label => 'Carry on', word => '/resume' ), self.stop, self.watch) }
            when 'queued'   { (%( label => 'Start it now', word => '/resume' ), self.stop, self.watch) }
            when 'starting' { (self.watch, self.stop, self.look) }
            when 'stopping' {
                self.must-be-forced ?? (self.force, self.watch, self.look) !! (self.watch, self.look, self.anew)
            }
            when 'lost'     { (self.again, self.look, self.force) }
            default         { self.for-how-it-ended }
        }
    }

    method for-how-it-ended(--> List) {
        given $!c.outcome {
            when 'blocked'            { self.for-a-blocked-run }
            when 'done' | 'no_change' { (self.look, self.more, self.again) }
            when 'stopped'            { (self.again, self.look, self.anew) }
            default                   { (self.again, self.look, (self.must-be-forced ?? self.force !! self.anew)) }
        }
    }

    #| It said what it needs: a person may run it again with that, and
    #| nothing else.
    method for-a-blocked-run(--> List) {
        my %a = $!c.asks;
        return (self.answer, self.look, self.again) unless %a<grant> || %a<skill>;
        my @more = (|@(%a<grant>), |@(%a<skill>));
        my $grants = @(%a<grant>).map({ " --grant $_" }).join;
        my $skills = @(%a<skill>).map({ " --skill $_" }).join;
        my $word = '/restart' ~ $grants ~ $skills;
        (%( label => "Run it again with {@more.join(', ')}", word => $word ), self.answer, self.look);
    }
}

#| A control nobody acknowledged, a run lost, or one that will not end:
#| the way out is to force it.
my sub needs-forcing(Crew $c --> Bool) {
    so $c.phase eq 'lost' || $c.live<unswept> || control-note($c).contains('unconfirmed')
        || ($c.phase eq 'stopping' && ($c.live<phase> // '') ne 'ended');
}

#| Do one of the 3 2 1.  Returns False when there is no such choice.
sub do-choice(Model $m, Int $n --> Bool) is export {
    my %c = choices-for($m)[$n - 1] // return False;
    my $c = $m.selected;
    my $back = $m.mode eq 'nav' ?? 'nav' !! 'input';
    $m.lit = 0;
    .note("choice $n: {%c<label>}") with $m.log;
    with %c<type> {
        $m.mode = 'input';
        $m.input = $_; $m.cursor = $_.chars;
        $m.tell($_ eq '' ?? "say it to {$c.display}; Enter sends" !! 'say what it should do; Enter starts it');
        return True;
    }
    $m.mode = $back;
    with %c<word> { run-line($m, $_); return True }
    given %c<act> {
        when 'zoom'     { $m.zoom = True; $m.tell("{$c.name} {$c.short} alone   Esc for every line") }
        when 'unzoom'   { $m.zoom = False }
        when 'evidence' { show-evidence($m) }
        when 'force'    { do-action($m, 'force') }
        when 'only' {
            $m.only = $m.on-agent;
            flow-go($m, "agent:{$m.on-agent}");
            $m.tell("{$m.only}'s runs alone   [esc] every agent's");
        }
        when 'all'      { $m.only = ''; flow-go($m, "agent:{$m.on-agent}"); $m.tell("every agent's runs") }
    }
    True;
}

#| The view that comes after each, as v and /view go round them.
my constant %NEXT-FILTER =
    all    => 'active',
    active => 'needs',
    needs  => 'all';

sub actions-for(Model $m --> List) is export {
    my $c = $m.selected;
    my @a = $c.defined ?? actions-on-the-run($c) !! ();
    @a.push(an-action('new', 'New run', 'start an agent on something; it keeps going when you leave'));
    my $next = %NEXT-FILTER{$m.filter};
    @a.push(an-action('view', "Show {filter-word($next)}", "the deck shows {filter-word($m.filter)} now"));
    @a.push(an-action('follow', 'Follow live', 'scroll to the newest line and stay there')) if $c.defined;
    @a.push(an-action('quit', 'Leave', 'close Mission Control; every run keeps going'));
    @a.List;
}

#| What can be done to the run under the cursor, by how it stands.
my sub actions-on-the-run(Crew $c --> List) {
    my @a;
    given $c.phase {
        when 'running' {
            @a.push(an-action('hold', 'Hold',
                'ends the current step now and waits; Resume continues the conversation'));
            @a.push(an-action('stop', 'Stop', "ends this run; the others keep running"));
        }
        when 'held' {
            @a.push(an-action('resume', 'Resume', 'continues the conversation where it was held'));
            @a.push(an-action('stop', 'Stop', 'ends this run; the others keep running'));
        }
        when 'queued' {
            @a.push(an-action('go', 'Go now', 'starts it now, ahead of its turn'));
            @a.push(an-action('stop', 'Stop', 'ends it before it starts; nothing will have run'));
        }
        when 'stopping' | 'starting' {
            @a.push(an-action('stop', 'Stop', 'ends this run; the others keep running'));
        }
    }
    if $c.phase eq 'ended' | 'lost' {
        @a.push(an-action('restart', 'Run again',
            'a new run of this request, with its own budget; this one stays as it ended'));
    }
    if needs-forcing($c) {
        @a.push(an-action('force', 'Force stop',
            'stops its host and everything below it, checked by process identity'));
    }
    @a.List;
}

#| An action as the screen offers it: its key, its label and what it does.
my sub an-action(Str $key, Str $label, Str $what --> Hash) {
    %(
        :$key,
        :$label,
        :$what,
    );
}

#| The same thing said at the shell, for a person learning the words:
#| 'CLI: 321 stop K3F'.  Only for what the shell takes word for word
#| (Do321::Run::Words); DO_321_HINTS=0 leaves it out.
sub cli-hint(Str $verb, Crew $c, Str $rest = '' --> Str) is export {
    return '' if (%*ENV<DO_321_HINTS> // '1') eq '0';
    my $w = run-word($verb);
    return '' if !$w.defined || $w.screen-only;
    " · CLI: 321 $verb {$c.short}" ~ ($rest ne '' ?? " $rest" !! '');
}

sub send-control(Model $m, Str $kind) {
    my $c = $m.selected // return;
    my $id = try send-directive($c.rd, $kind,
        :reason("$kind from Mission Control"),
        :client('mission-control'));
    if $! { $m.tell("not sent: {$!.message}"); return }
    $c.sent{$id} = [$kind, now.Num, ''];
    $m.tell("{$kind} requested for {$c.name} {$c.short}" ~ cli-hint($kind, $c));
}

sub do-action(Model $m, Str $key) is export {
    my $c = $m.selected;
    given $key {
        when 'hold'   { send-control($m, 'hold') if $c.defined && $c.phase eq 'running' }
        when 'go'     { send-control($m, 'resume') if $c.defined && $c.phase eq 'queued' }
        when 'resume' { send-control($m, 'resume') if $c.defined && $c.phase eq 'held' }
        when 'stop'        { ask-before-stopping($m, $c) }
        when 'force'       { ask-before-forcing($m, $c) }
        when 'stop-now'    { send-control($m, 'stop') }
        when 'force-now'   { force-it-now($m, $c) }
        when 'restart'     { ask-before-running-again($m, $c) }
        when 'restart-now' { run-it-again-now($m, $c) }
        when 'view' { cycle-filter($m) }
        when 'new'    { $m.mode = 'input'; $m.input = '/start '; $m.cursor = $m.input.chars }
        when 'follow' { .scroll = 0 with $c }
        when 'quit'   { $m.quit = True }
    }
}

#| A stop is asked about first, and the question says who keeps running.
my sub ask-before-stopping(Model $m, $c) {
    return unless $c.defined && $c.active;
    my @others = $m.crew.grep({ .active && .id ne $c.id }).map({ "{.name} {.short}" });
    my $who = @others.head(3).join(', ') ~ (@others > 3 ?? ' and others' !! '');
    my $rest = @others ?? " $who keep{@others == 1 ?? 's' !! ''} running." !! '';
    $m.confirm = ["Stop {$c.name} {$c.short}?$rest", 'stop-now'];
    $m.mode = 'confirm';
}

my sub ask-before-forcing(Model $m, $c) {
    return unless $c.defined;
    $m.confirm = ["Force stop {$c.name} {$c.short}? Its processes are killed, checked by identity.", 'force-now'];
    $m.mode = 'confirm';
}

#| The killing is done off the screen's thread; what came of it is said
#| when it is known.
my sub force-it-now(Model $m, $c) {
    my $rd = $c.rd;
    $m.tell("force stop of {$c.name} {$c.short} in progress");
    start {
        my %f = force-stop($rd);
        $m.tell(%f<done>
            ?? "force stopped {$c.short}: {+@(%f<signalled> // [])} processes signalled"
            !! "not needed: {%f<why>}");
    }
}

my sub ask-before-running-again(Model $m, $c) {
    return unless $c.defined;
    with restart-refusal($c.rd) { $m.tell("not now: $_"); return }
    $m.pick-harness = '';
    $m.pick-more = %();
    $m.confirm = [restart-question($c.rd), 'restart-now'];
    $m.mode = 'confirm';
}

#| The run again, with the harness and whatever more the question named;
#| the lens goes to the new run.
my sub run-it-again-now(Model $m, $c) {
    my ($rd, $err) = restart-run($c.rd,
        :harness($m.pick-harness),
        grant => @($m.pick-more<grant> // []),
        skill => @($m.pick-more<skill> // []));
    $m.pick-more = %();
    with $err { $m.tell("not started: $_"); return }
    $m.filter = 'all';
    $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
    my $on = $m.pick-harness ne '' ?? ' on ' ~ harness-name($m.pick-harness) !! '';
    $m.tell("started {$rd.short}, again of {$c.short}$on; it has its own budget");
}

#| The same runs as a line an agent, or as a table a run; the cursor
#| stays on the run it was on.
sub set-layout(Model $m, Str $layout) is export {
    my $keep = $m.selected;
    $m.zoom = False;
    $m.on-agent = ''; $m.on-harness = '';
    $m.only = '';
    $m.layout = $layout;
    $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
    $m.tell(do given $layout {
        when 'flow'    { 'the flow: agents, harnesses at work, done   the arrows walk it all' }
        when 'lines'   {
            'a line for each agent: done, now, next   ←→ through time   ↑↓ between agents   /view flow, /view table'
        }
        when 'terrain' {
            'operations and steps, and the dossier of the step under the lens'
                ~ '   [enter] why   [o] its report   /view flow'
        }
        default        { 'a row for each run   /view flow, /view lines' }
    });
}

#| The evidence for the run under the cursor, shown or put away.  It is
#| detail: there for a person who wants to look, out of the way otherwise.
sub show-evidence(Model $m) is export {
    $m.evidence = !$m.evidence;
    $m.tell($m.evidence ?? 'the evidence for the job under the cursor' !! 'the evidence is put away');
}

sub cycle-filter(Model $m) {
    my $keep = $m.selected;
    $m.filter = %NEXT-FILTER{$m.filter};
    $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
    $m.tell("showing {filter-word($m.filter)}: {+$m.visible} of {+$m.crew}");
}

#| Bring the next older line that says what was typed into view; past the
#| oldest, start again from the newest.
sub find-next(Model $m) {
    my $c = $m.selected // return;
    my $q = $m.input.trim.lc;
    if $q eq '' { $m.tell('type what to look for'); return }
    my @lines = $c.state.lines;
    my $d = $c.state.dropped;
    my @hits = @lines.grep({ .text.lc.contains($q) }, :k);
    unless @hits { $m.tell("no line of {$c.name} {$c.short} says '{$m.input.trim}'"); return }
    my $from = $c.hit.defined ?? $c.hit - $d !! @lines.elems;
    my @older = @hits.grep(* < $from);
    my $i = @older ?? @older.tail !! @hits.tail;
    $c.hit = $i + $d;
    $c.find-at = $i;
    my $nth = @hits.elems - @hits.first({ $_ == $i }, :k);
    my $again = @older ?? '' !! (@hits > 1 && $from <= @hits.head ?? '; back to the newest' !! '');
    $m.tell("match $nth of {+@hits}, {hhmm(@lines[$i].at)}" ~ $again);
}

#| The run a word names: '' is the one you are on; otherwise its id, or
#| the end of it.  A run the filter hides is shown, rather than refused.
sub pick-run(Model $m, Str $ref --> Crew) {
    return $m.selected if $ref eq '';
    my $want = $ref.uc;
    my $c = $m.crew.first({ .id eq $want || .id.ends-with($want) });
    without $c { $m.tell("no run here ends in '$ref'"); return Crew }
    unless $m.visible.first({ .id eq $c.id }) { $m.filter = 'all' }
    $m.sel = $m.visible.first({ .id eq $c.id }, :k) // $m.sel;
    $c;
}

#| Whether a line is a please-fix-this note: the token pft anywhere in
#| it, a word by itself, in either case, as 123 takes it.
sub is-pft(Str $line --> Bool) is export { so $line ~~ /:i [^ | <-alnum>] 'pft' [<-alnum> | $]/ }

#| Where the notes are kept: beside the screen's own log.
sub pft-path(--> IO::Path) is export { tui-log-path().parent.add('pft.log') }

#| Write a please-fix-this note down: what was said, where the person
#| was, the keys that led there and the screen as it stood.  It is the
#| one log that holds what was on screen, because it is asked for, one
#| note at a time; it stays on this machine, readable by its owner.
sub write-pft(Model $m, %note, Int $rows, Int $cols) is export {
    my $file = pft-path();
    my $c = $m.selected;
    my @tail = (try tui-log-path().lines.tail(30)) // ();
    my $cv = render($m, $rows, $cols);
    my $text = (
        '=== pft ' ~ DateTime.now(:timezone(0)).truncated-to('second'),
        'said: ' ~ (%note<words> || '(nothing more)'),
        where-the-person-was($m, $c, $rows, $cols),
        'said back before: ' ~ (%note<said> // ''),
        'keys:', |@tail.map({ '  ' ~ $_ }),
        'screen:', |(^$rows).map({ '  |' ~ $cv.line($_) }),
        '', '',
    ).join("\n");
    # a note that could not be written is said so, never claimed noted
    try {
        private-dir($file.parent);
        my $h = open($file, :a); $h.print($text); $h.close; $file.chmod(0o600);
        $m.tell("noted for fixing · {$file}");
        CATCH { default { $m.tell("the note could not be written to {$file}: {.message.lines.head}") } }
    }
}

#| Where a person was when they asked for a fix: the screen's mode and
#| view, the run the lens was on, and the size of the screen.
my sub where-the-person-was(Model $m, $c, Int $rows, Int $cols --> Str) {
    my $how = ($m.zoom ?? ' alone' !! '') ~ ($m.evidence ?? ' evidence' !! '');
    "where: mode={$m.mode} layout={$m.layout} view={$m.filter}" ~ $how ~ the-run-it-was-on($c) ~ " size={$cols}x$rows";
}

my sub the-run-it-was-on($c --> Str) {
    return ' no run' unless $c.defined;
    my $outcome = $c.outcome ne '' ?? " outcome={$c.outcome}" !! '';
    " run={$c.short} agent={$c.name} phase={$c.phase}" ~ $outcome;
}

#| A line from the input: a steer, or a run word said as '/word', the same
#| words '321 <word>' takes at the shell (Do321::Run::Words).
sub run-line(Model $m, Str $line) is export {
    # what a person says to a run is theirs: the log keeps the word of a
    # /word and, of anything else, only how long it was
    .note($line.starts-with('/') ?? "line: {$line.words.head}" !! "line: {$line.chars} characters") with $m.log;
    return note-for-fixing($m, $line) if is-pft($line);
    my $said = as-work-for-an-agent-named($line);
    with a-command-not-of-this-screen($m, $said) -> $c {
        my $word = $said.substr(1).words.head // '';
        return slash-run($m, $c, $said.trim.substr(1 + $word.chars).trim);
    }
    my %w = parse-run-line($said);
    with %w<error> { $m.tell($_); return }
    given %w<verb> {
        when 'steer'   { steer-as-said($m, %w<words>) }
        when 'start'   { start-as-said($m, %w) }
        when 'stop' | 'hold' | 'resume' { control-as-said($m, %w, $_) }
        when 'restart' { ask-to-restart($m, %w) }
        when 'attach'  { attach-as-said($m, %w) }
        when 'find'    { find-as-said($m, %w<words>) }
        when 'view'    { clear-the-field($m); view-as-said($m, %w<view>) }
        when 'edit'    { edit-as-said($m, %w<words>) }
        when 'help'    { clear-the-field($m); $m.help = True; .note('help shown') with $m.log }
        when 'quit' { $m.quit = True }
    }
}

my sub clear-the-field(Model $m) { $m.input = ''; $m.cursor = 0 }

#| The command a '/word' names when the word is not one of this screen's
#| run words, or Nil.  The commands are read the first time one is asked for.
my sub a-command-not-of-this-screen(Model $m, Str $said) {
    return Nil unless $said.starts-with('/') && !$said.starts-with('//');
    my $word = $said.substr(1).words.head // '';
    return Nil if run-word($word);
    $m.commands = all-commands(home => $m.home, run-words => run-words())[0].List unless $m.commands;
    command-named($m.commands, $word);
}

my sub attach-as-said(Model $m, %w) {
    my $c = pick-run($m, %w<run>) // return;
    clear-the-field($m);
    $m.tell("on {$c.name} {$c.short}");
}

#| /find WORDS: the words looked for in the run under the lens.
my sub find-as-said(Model $m, Str $words) {
    return $m.tell('no run is selected') unless $m.selected.defined;
    $m.draft = '';
    $m.mode = 'find'; $m.input = $words; $m.cursor = $m.input.chars;
    find-next($m);
}

#| /edit WORDS: the words after it are the draft the editor opens on.
my sub edit-as-said(Model $m, Str $words) {
    $m.input = $words; $m.cursor = $m.input.chars;
    $m.want-editor = True;
}

#| pft: please fix this.  A note for whoever mends 321, kept on this
#| machine with the screen it was said over.  Nothing is sent: not to
#| the run under the cursor, and nowhere else.
my sub note-for-fixing(Model $m, Str $line) {
    $m.pft.push(%( words => $line.trim.subst(/:i ^ '/'? 'pft' <|w> \s*/, '').trim, said => $m.flash ));
    clear-the-field($m);
    return;
}

#| A line that begins by naming an agent here is work for that agent:
#| the same as /start with its name.  Any other line is as it was said.
my sub as-work-for-an-agent-named(Str $line --> Str) {
    if $line.trim ~~ /^ '@' (\S+) \s+ \S / && agents-here().first({ .lc eq $0.Str.lc }) -> $name {
        return "/start $name " ~ $line.trim.split(/\s+/, 2)[1];
    }
    $line;
}

#| Words for the run under the lens: a steer while it works; once it is
#| over, the beginning of the agent's next run.
my sub steer-as-said(Model $m, Str $words) {
    my $c = $m.selected;
    return $m.tell('no run is selected; /start begins one') unless $c.defined;
    unless $c.phase eq 'running' | 'held' | 'starting' | 'queued' {
        # the run is over, so the words begin the agent's next one:
        # same agent, same workspace, its conversation carried on
        return $m.tell("{$c.name} {$c.short} has been lost; /restart runs its request again") if $c.phase eq 'lost';
        return follow-up($m, $c, $words, { clear-the-field($m) });
    }
    my $id = try send-directive($c.rd, 'steer', :text($words), :client('mission-control'));
    if $! { $m.tell("not sent: {$!.message}"); return }
    $c.sent{$id} = ['steer', now.Num, $words];
    clear-the-field($m);
    $c.scroll = 0;
    my $note = $c.phase eq 'queued' ?? 'kept; it gets your words when its turn comes' !! steer-note($c.harness);
    $m.tell($note ~ cli-hint('steer', $c, '<words>'));
}

#| The harness a person named, as 321 knows it: its name, or why not.
#| No name asks for none, and is no reason to stop.
my sub harness-as-said(Str $said --> List) {
    return ('', Str) if $said eq '';
    check-harness($said);
}

my sub start-as-said(Model $m, %w) {
    my ($harness, $why) = harness-as-said(%w<harness>);
    with $why { $m.tell($why); return }
    clear-the-field($m);
    $m.tell("starting {%w<agent>}…");
    my ($rd, $err) = launch($m, %w<agent>, %w<words>, :via('mission-control'), :$harness,
        :workspace(%w<workspace>), :isolate(%w<isolate>));
    with $err { $m.tell("not started: $_"); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
    $m.tell("started {%w<agent>} {$rd.short}; it keeps going when you leave");
}

#| Stop, hold or resume the run named, or the one under the lens; said
#| of a run it does not fit, it says so and sends nothing.
my sub control-as-said(Model $m, %w, Str $said) {
    my $c = pick-run($m, %w<run>) // return;
    clear-the-field($m);
    my $verb = %w<force> ?? 'force' !! $said;
    if $verb eq 'hold' && $c.phase ne 'running' {
        return $m.tell("{$c.name} {$c.short} is not running; nothing to hold");
    }
    if $verb eq 'resume' && $c.phase eq 'queued' { return do-action($m, 'go') }
    if $verb eq 'resume' && $c.phase ne 'held' { return $m.tell("{$c.name} {$c.short} is not held") }
    if $verb eq 'stop' && !$c.active { return $m.tell("{$c.name} {$c.short} has already ended") }
    do-action($m, $verb);
}

#| A run again is asked about first: the question says what it would be
#| given, and the yes is the person's.
my sub ask-to-restart(Model $m, %w) {
    my $c = pick-run($m, %w<run>) // return;
    clear-the-field($m);
    with restart-refusal($c.rd) { $m.tell("not now: $_"); return }
    my ($harness, $why) = harness-as-said(%w<harness>);
    with $why { $m.tell($why); return }
    $m.pick-harness = $harness;
    $m.pick-more = grant => [ |@(%w<grant> // []) ], skill => [ |@(%w<skill> // []) ];
    $m.confirm = [restart-question($c.rd, :$harness, |$m.pick-more), 'restart-now'];
    $m.mode = 'confirm';
}

#| /view: the next filter, a layout, the evidence, or a filter by name.
my sub view-as-said(Model $m, Str $view) {
    given $view {
        when '' { cycle-filter($m) }
        # mind: what the terrain view was first called, kept so the word still works
        when 'flow' | 'lines' | 'table' | 'terrain' | 'mind' { set-layout($m, $view eq 'mind' ?? 'terrain' !! $view) }
        when 'evidence' { show-evidence($m) }
        default {
            my $keep = $m.selected;
            $m.filter = $view;
            $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
            $m.tell("showing {filter-word($m.filter)}: {+$m.visible} of {+$m.crew}");
        }
    }
}

#| Words to an agent whose run has ended: a new run of the same agent in
#| the same workspace, going on from the ended run's receipt, so the
#| agent answers with what it did in mind.  No question first: the words
#| are the person's own, the run has its own budget, and no approval
#| carries over.
sub follow-up(Model $m, Crew $c, Str $words, &clear) {
    my %run = $c.run;
    my $name = %run<agent><name> // '';
    return $m.tell("{$c.name} {$c.short} has ended; its run names no agent to ask") if $name eq '';
    clear();
    $m.tell("asking {$c.display}…");
    my ($rd, $err) = launch($m, $name, $words, :via('mission-control'), :follows($c.rd),
        :workspace((%run<workspace> // '').Str), :harness(((%run<harness> // {})<requested> // '').Str));
    with $err { $m.tell("not asked: $_"); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // $m.sel;
    $m.tell("{$c.display} {$rd.short} goes on from {$c.short}; it answers here");
}

#| What '/' and the start of a word offer, for the line under the input.
#| Text cut at a word boundary to fit a width: (what fits, the rest).
sub split-at-width(Str $t, Int $w --> List) is export {
    my @words = $t.split(' ');
    my $first = '';
    while @words && text-width($first ~ ($first ne '' ?? ' ' !! '') ~ @words[0]) <= $w {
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
    return () if $t eq '' || $t.ends-with(' ');
    my @w = $t.words;
    return () unless @w;        # new lines alone name nobody
    my $last = @w.tail;
    my $at = $last.starts-with('@');
    my $start = $t.starts-with('/') && !$t.starts-with('//') && @w > 1
        && (run-word(@w[0].substr(1)) // run-words-starting(@w[0].substr(1)).head // RunWord).?name eq 'start'
        && (@w[1 ..^ @w.end].grep({ !.starts-with('--') }).elems == 0)
        && !$last.starts-with('-') && !(@w > 2 && @w[*-2] eq '--harness' | '--workspace');
    return () unless $at || $start;
    my $typed = $at ?? $last.substr(1) !! $last;
    ($typed, agents-here().grep({ .lc.starts-with($typed.lc) }).List, $at);
}

sub slash-hint(Model $m --> Str) {
    my $t = $m.input;
    # an agent being named: who it could be
    if mention($t) -> ($typed, @names, $at) {
        my $p = $at ?? '@' !! '';
        return "no agent here begins '{$p}{$typed}'; 321 agents lists them" unless @names;
        my $then = $typed eq @names[0] ?? 'then what it should do' !! 'Tab completes';
        return "{$p}{@names[0]}   $then" if @names == 1;
        return @names.map({ $p ~ $_ }).join('  ') ~ '   Tab completes';
    }
    return '' unless $t.starts-with('/') && !$t.starts-with('//');
    my $word = $t.substr(1).split(' ', 2)[0];
    # the palette shows the commands; the line under says what the lens is on
    if palette-open($m) {
        my $p = palette($m)[$m.pick] // return "nothing here is like '/{$word}'; Esc closes   /help lists every word";
        my $hint = $p.hint ne '' ?? " {$p.hint}" !! '';
        return "/{$p.name}$hint" ~ '   [↑↓] choose   [tab] complete   [enter] do it   [esc] close';
    }
    if !run-word($word) && $m.commands && command-named($m.commands, $word) -> $p {
        return "/{$p.name}" ~ ($p.hint ne '' ?? " {$p.hint}" !! '') ~ "   {$p.description}   Enter does it";
    }
    my @w = $t.contains(' ') ?? run-words().grep(*.name eq $word) !! run-words-starting($word);
    return "no word starts '/{$word}'; /help lists them" unless @w;
    return @w.map({ '/' ~ .name }).join('  ') ~ '   Tab completes' if @w > 1;
    # on the screen a run left out is the one you are on, and a steer has no run word
    my $usage = @w[0].name eq 'steer' ?? '<words...>' !! @w[0].usage.subst('<run>', '[run]');
    "/{@w[0].name} $usage   {@w[0].what}" ~ ($t.contains(' ') ?? '   Enter does it' !! '   Tab completes');
}

#| The layout t goes to from each.
my constant %NEXT-LAYOUT =
    flow    => 'lines',
    lines   => 'table',
    table   => 'terrain',
    terrain => 'flow';

#| One key being applied to the model: the key, the model, and the run
#| the lens was on when the key came.
my class KeyPress {
    has Model $.m;
    has Key $.k;
    has Int $.page;
    has $!c;

    submethod TWEAK { $!c = $!m.selected }

    method apply {
        # the terminal's own interrupt still leaves; the runs keep going
        if $!k.name eq 'ctrl-c' { $!m.quit = True; return }
        # the help is over the work until a key is pressed; that key does nothing else
        if $!m.help { $!m.help = False; return }
        if $!m.sheet { $!m.sheet = Nil; return }
        # a long thought is written in the person's own editor
        if $!k.name eq 'ctrl-g' && $!m.mode eq 'input' { $!m.want-editor = True; return }
        return self.page-the-conversation if $!k.name eq 'pgup' | 'pgdn';
        given $!m.mode {
            when 'confirm' { self.answer-the-question }
            when 'find'    { self.key-while-finding }
            when 'nav'     { self.key-on-the-runs }
            when 'choice'  { self.key-on-the-choices }
            default        { self.key-in-the-field }
        }
    }

    method page-the-conversation {
        return unless $!c.defined;
        given $!k.name {
            when 'pgup' { $!c.scroll += $!page }
            when 'pgdn' { $!c.scroll = ($!c.scroll - $!page) max 0 }
        }
    }

    # ---- where the keys can be

    method answer-the-question {
        my $action = $!m.confirm[1];
        $!m.mode = 'nav';
        $!m.confirm = Nil;
        if $!k.name eq 'char' && $!k.text eq 'y' | 'Y' { do-action($!m, $action) }
        else { $!m.tell('cancelled; nothing was sent') }
    }

    method key-while-finding {
        given $!k.name {
            when 'esc'   { self.stop-finding }
            when 'enter' { find-next($!m) }
            default      { self.edit-the-field; .hit = Int with $!c }
        }
    }

    #| Esc ends a find: the draft comes back to the field.
    method stop-finding {
        $!m.mode = 'input';
        $!m.input = $!m.draft;
        $!m.cursor = $!m.input.chars;
        $!m.draft = '';
        .hit = Int with $!c;
    }

    method key-on-the-runs {
        given $!k.name {
            when 'left'  { self.along(-1) }
            when 'right' { self.along(1) }
            when 'up'    { self.to-the-line(-1) }
            when 'down'  { self.go-down }
            when 'tab' {
                if $!m.layout eq 'flow' { self.to-the-part(1) }
                else { self.to-what-waits }
            }
            when 'shift-tab' { self.back-with-shift-tab }
            # Enter does the first thing offered, as on 123's line.
            # Esc comes back out a level; at the top it stays.
            when 'enter' {
                if $!m.layout eq 'terrain' { terrain-sheet($!m, 'why') }
                else { do-choice($!m, 1) }
            }
            when 'esc'   { self.come-out-a-level }
            when 'char'  { self.letter-on-the-runs }
        }
    }

    method come-out-a-level {
        if $!m.only ne '' {
            my $was = $!m.only;
            $!m.only = '';
            $!m.tell("every agent's runs again, not {$was}'s alone");
        }
        elsif $!m.zoom { $!m.zoom = False }
        else { $!m.tell('[↓] to say something   [q] leaves; every run keeps going') }
    }

    #| The digits choose; there are no letter keys for what is done to a
    #| run, as there are none on 123.
    method letter-on-the-runs {
        if self.digit() -> $n { do-choice($!m, $n); return }
        given $!k.text {
            when 'h' | '?' { $!m.help = True; .note('help shown') with $!m.log }
            when 'n' | '+' { self.put-in-the-field('/start ') }
            when '/' { self.put-in-the-field('/') }
            when 'v' { cycle-filter($!m) }
            when 'e' { show-evidence($!m) }
            when 't' { set-layout($!m, %NEXT-LAYOUT{$!m.layout} // 'flow') }
            when 'o' { terrain-sheet($!m, 'report') if $!m.layout eq 'terrain' }
            when 'q' { $!m.quit = True }
            when 'i' { $!m.mode = 'input' }
            when 'k' { self.to-the-line(-1) }
            when 'j' { self.go-down }
        }
    }

    #| Walking the 3 2 1: Up counts up and away from the prompt, Down
    #| back to it; Enter does the one the arrow is on.
    method key-on-the-choices {
        my $n = choices-for($!m).elems;
        given $!k.name {
            when 'up' {
                if $!m.lit < $n { $!m.lit++ }
                elsif $!m.layout eq 'lines' | 'flow' { $!m.lit = 0; $!m.mode = 'nav' }
            }
            when 'down'  { $!m.lit--; if $!m.lit < 1 { $!m.lit = 0; $!m.mode = 'input' } }
            when 'esc'   { $!m.lit = 0; $!m.mode = 'input' }
            when 'enter' { do-choice($!m, $!m.lit) }
            # the lens is on the 3 2 1: left and right move nothing
            # under it, so nothing moves that the person is not on
            when 'tab' {
                $!m.lit = 0;
                if $!m.layout eq 'flow' { $!m.mode = 'nav'; self.to-the-part(1) }
                else { $!m.mode = 'input'; self.to-what-waits }
            }
            when 'char' | 'paste' {
                if self.digit() -> $d { do-choice($!m, $d) }
                else { $!m.lit = 0; $!m.mode = 'input'; self.edit-the-field }
            }
        }
    }

    method key-in-the-field {
        given $!k.name {
            # the palette closes, and what was typed with it; the lens stays on its run
            when 'esc' {
                if palette-open($!m) { $!m.input = ''; $!m.cursor = 0; $!m.pick = 0 }
                else { $!m.mode = 'nav' }
            }
            when 'tab'       { self.tab-in-the-field }
            when 'shift-tab' { self.back-with-shift-tab }
            when 'up'        { self.up-from-the-field }
            when 'down' {
                if palette-open($!m) { $!m.pick-- if $!m.pick > 0 }
                elsif $!c.defined { $!c.scroll = ($!c.scroll - 1) max 0 }
            }
            # in the field the arrows are the field's, typed on or not:
            # the lens is here, and the runs hold still behind it
            when 'left' | 'right' { self.edit-the-field }
            when 'enter' { self.send-what-is-typed }
            # on an empty prompt a digit chooses; once typed on, it is a character
            when 'char' {
                if $!m.input eq '' && self.digit() -> $n { do-choice($!m, $n) }
                else { self.edit-the-field }
            }
            default { self.edit-the-field }
        }
    }

    #| A word being typed after '/' is finished; otherwise the next run.
    method tab-in-the-field {
        my $t = $!m.input;
        if $!m.cursor == $t.chars && mention($t) -> ($typed, @names, $at) {
            # an agent being named is finished: the first of the
            # names shown under it, the one in bold, as on 123
            my $head = $t.substr(0, $t.chars - $typed.chars);
            self.put-in-the-field($head ~ @names[0] ~ ' ') if @names;
        }
        elsif palette-open($!m) {
            # the one the lens is on, ready for what it takes
            with palette($!m)[$!m.pick] { self.put-in-the-field("/{.name} "); $!m.pick = 0 }
        }
        elsif $!m.layout eq 'flow' { self.to-the-part(1) }
        else { self.to-what-waits }
    }

    #| Up from an empty prompt walks the 3 2 1, the nearest first, and
    #| past them is back on the lines; with words typed, the arrows read
    #| the conversation.
    method up-from-the-field {
        if palette-open($!m) { $!m.pick++ if $!m.pick < palette($!m).end }
        elsif $!m.input eq '' { $!m.mode = 'choice'; $!m.lit = 1 }
        elsif $!c.defined { $!c.scroll += 1 }
    }

    method send-what-is-typed {
        # an Enter with nothing typed is never a dead end: it says what it waits for
        if $!m.input.trim eq '' {
            return $!m.tell($!c.defined
                ?? "type what {$!c.display} {$!c.short} should do, then [enter]"
                !! 'type /start <agent> <request...>, then [enter]');
        }
        # a word typed whole is done as it is
        with self.the-command-the-lens-is-on -> $p { return self.do-the-command-the-lens-is-on($p) }
        $!m.pick = 0;
        run-line($!m, $!m.input);
    }

    #| In the palette, the command the lens is on, where the line does not
    #| already name it whole; Nil otherwise.
    method the-command-the-lens-is-on {
        return Nil unless palette-open($!m);
        my $p = palette($!m)[$!m.pick];
        return Nil if $!m.input.substr(1) eq ($p.?name // '');
        $p;
    }

    #| In the palette Enter does the one the lens is on; one that needs
    #| words is made ready for them instead.
    method do-the-command-the-lens-is-on($p) {
        $!m.pick = 0;
        # on this screen a run left out is the one the lens is on
        my $needs = $p.hint.subst(/^ '<run>' \s*/, '');
        return run-line($!m, '/' ~ $p.name) unless $needs.starts-with('<');
        self.put-in-the-field("/{$p.name} ");
        $!m.tell("/{$p.name} {$needs}: say it, then [enter]");
    }

    # ---- what a key can do

    #| The arrows stop at the ends of the crew, as a list does; Tab
    #| cycles, which is what Tab is for.
    method move(Int $d, Bool :$cycle = False) {
        my $n = $!m.visible.elems;
        return unless $n;
        $!m.sel = $cycle ?? ($!m.sel + $d) % $n !! (($!m.sel + $d) max 0) min ($n - 1);
        $!m.on-agent = ''; $!m.on-harness = '';
    }

    method go-to($to) {
        return without $to;
        $!m.on-agent = '';
        $!m.on-harness = '';
        $!m.sel = $!m.visible.first({ .id eq $to.id }, :k) // $!m.sel;
    }

    #| On tracklines the arrows go where the eye does: left and right
    #| along one agent's line, through done, now and next, stopping at
    #| its ends.
    method along(Int $d) {
        return flow-go($!m, flow-step($!m, $d < 0 ?? 'left' !! 'right')) if $!m.layout eq 'flow';
        return self.move($d) unless $!m.layout eq 'lines' && $!c.defined;
        my @on = $!m.visible.grep({ .name eq $!c.name });
        my $at = @on.first({ .id eq $!c.id }, :k) + $d;
        self.go-to(@on[$at]) if 0 <= $at < @on.elems;
    }

    #| Up and down to the next agent, landing on what it has in hand,
    #| else on the newest thing it did.
    method to-the-line(Int $d) {
        return flow-go($!m, flow-step($!m, $d < 0 ?? 'up' !! 'down')) if $!m.layout eq 'flow';
        if $!m.layout eq 'terrain' { .move($d) with $!m.terrain; return }
        return self.move($d) unless $!m.layout eq 'lines' && $!c.defined;
        my @v = $!m.visible;
        my %z = $!m.zones;
        my @names = @v.map(*.name).unique;
        my $i = (@names.first({ $_ eq $!c.name }, :k) // 0) + $d;
        return if $i < 0 || $i >= @names.elems;
        my @on = @v.grep({ .name eq @names[$i] });
        self.go-to(@on.first({ %z{.id} eq 'now' }) // @on.grep({ %z{.id} eq 'done' }).tail // @on.head);
    }

    #| The arrows live in two places, one above the other: the lines and
    #| the prompt.  Down from the last line goes to the prompt; up from
    #| an empty prompt goes back to the lines.
    method go-down {
        return self.down-in-the-flow if $!m.layout eq 'flow';
        if $!m.layout eq 'terrain' { $!m.mode = 'input' unless $!m.terrain.defined && $!m.terrain.move(1); return }
        return self.to-the-line(1) unless $!m.layout eq 'lines' && $!c.defined;
        if $!m.zoom || $!c.name eq $!m.visible.map(*.name).unique.tail { $!m.mode = 'input' }
        else { self.to-the-line(1) }
    }

    #| In the flow, down from the lowest run in its part is the prompt.
    method down-in-the-flow {
        my $to = flow-step($!m, 'down');
        if $to eq '' { $!m.mode = 'input'; return }
        flow-go($!m, $to);
    }

    method put-in-the-field(Str $text) { $!m.mode = 'input'; $!m.input = $text; $!m.cursor = $text.chars }

    #| Tab goes to the next run that waits on a person, as 123's goes to
    #| what waits on you; with none waiting it goes round the runs.
    method to-what-waits {
        my @v = $!m.visible;
        my $n = @v.elems or return;
        my $to = (1 .. $n).map({ ($!m.sel + $_) % $n }).first({ needs-you(@v[$_]) });
        with $to { $!m.sel = $_ }
        else { self.move(1, :cycle) }
    }

    #| Tab in the flow: the next part, or the field after the last.
    method to-the-part(Int $d) {
        my $to = flow-part($!m, $d);
        if $to eq '' { $!m.mode = 'input'; return }
        $!m.mode = 'nav';
        flow-go($!m, $to);
    }

    method back-with-shift-tab {
        if $!m.layout eq 'flow' { self.to-the-part(-1) }
        else { self.move(-1, :cycle) }
    }

    method digit(--> Int) { $!k.name eq 'char' && $!k.text eq '1' | '2' | '3' ?? $!k.text.Int !! 0 }

    method edit-the-field {
        given $!k.name {
            when 'char' | 'paste' {
                $!m.input = $!m.input.substr(0, $!m.cursor) ~ $!k.text ~ $!m.input.substr($!m.cursor);
                $!m.cursor += $!k.text.chars;
            }
            when 'alt-enter' {
                $!m.input = $!m.input.substr(0, $!m.cursor) ~ "\n" ~ $!m.input.substr($!m.cursor);
                $!m.cursor++;
            }
            when 'backspace' { self.delete-before-the-cursor }
            when 'delete'    { self.delete-at-the-cursor }
            when 'home' { $!m.cursor = 0 }
            when 'end'  { $!m.cursor = $!m.input.chars }
            when 'left'  { $!m.cursor-- if $!m.cursor > 0 }
            when 'right' { $!m.cursor++ if $!m.cursor < $!m.input.chars }
        }
        # what is typed changed: the palette's lens goes back to the best,
        # and a new '/' reads the commands again, so a file just written shows
        return if $!k.name eq 'left' | 'right' | 'home' | 'end';
        $!m.pick = 0;
        $!m.commands = () if $!m.input eq '/';
    }

    method delete-before-the-cursor {
        return unless $!m.cursor > 0;
        $!m.input = $!m.input.substr(0, $!m.cursor - 1) ~ $!m.input.substr($!m.cursor);
        $!m.cursor--;
    }

    method delete-at-the-cursor {
        return unless $!m.cursor < $!m.input.chars;
        $!m.input = $!m.input.substr(0, $!m.cursor) ~ $!m.input.substr($!m.cursor + 1);
    }
}

#| One key, applied to the model.  Keys are for moving and for the few
#| things done often; everything else is a word on the input line.
sub handle-key(Model $m, Key $k, Int :$page = 10) is export {
    KeyPress.new(:$m, :$k, :$page).apply;
}

# ------------------------------------------------------------ the editor

#| The editor a person named: $VISUAL, else $EDITOR, else vi.
sub editor-command(--> Str) is export { (%*ENV<VISUAL> // '').trim || (%*ENV<EDITOR> // '').trim || 'vi' }

#| The draft, written in an editor: the input goes into a private file,
#| &open is handed its path and returns when the editor closes, and what
#| the file then holds is the input.  Nothing is sent: the person reads
#| it back on the input line and presses Enter themselves.  Returns what
#| went wrong, or Str.
sub edit-draft(Model $m, &open --> Str) is export {
    my $f = $m.draft-file;
    my $err = Str;
    {
        $f.spurt($m.input);
        $f.chmod(0o600);
        open($f);
        $m.input = $f.slurp.subst(/\n+ $/, '');
        $m.cursor = $m.input.chars;
        $m.mode = 'input';
        CATCH { default { $err = .message } }
    }
    try $f.unlink;
    $err;
}

#| Start a run as the person asked: in the demo, one of Christmas Eve's
#| missions, and nothing is run.
my sub launch(Model $m, |c --> List) { $m.demo ?? $m.demo.launch(|c) !! launch-run(|c) }

# ------------------------------------------------------------ the loop

#| Open Mission Control.  Returns the exit code when the person leaves.
sub run-deck(Str :$focus = '', Bool :$welcome = False, Bool :$demo = False --> Int) is export {
    # the demo opens its own home first, so nothing after reads the person's
    my $evening = $demo ?? Demo.open !! Nil;
    LEAVE { .close with $evening }
    my $m = the-model-it-opens-on($focus);
    $m.demo = $evening;
    my $t = Terminal.new;
    my $log = TUILog.new.open;
    $m.log = $log;
    # a warning from anything the screen calls goes to the log, never
    # across the screen
    my $*ERR = (try open(tui-log-path(), :a)) // $*ERR;
    LEAVE { try $*ERR.close if $*ERR !=== $PROCESS::ERR }
    $t.size;                                   # the real size, not the defaults, in the log
    $log.note("open {$t.cols}x{$t.rows}, {+$m.crew} runs{$focus ne '' ?? ', on ' ~ $focus !! ''}");
    $t.enter;
    LEAVE $t.leave;
    signal(SIGTERM, SIGHUP).tap({ $t.leave; exit 0 });
    my $keys = Channel.new;
    $t.key-reader($keys);
    my $deck = MissionControlAtWork.new(:$m, :$t, :$log, :$keys);
    signal(SIGWINCH).tap({ $deck.resized = True });
    $deck.show = the-welcome-if-owed($m, $log, $welcome || $demo);
    # the harnesses here, found off the screen's thread: asking each for
    # its version takes seconds, and the screen does not wait for it
    $deck.found = start { harnesses-here() };
    $deck.until-the-person-leaves;
    $t.leave;
    return christmas-eve-is-over($log) if $demo;
    say-mission-control-is-left($m, $log);
}

#| The model the screen opens on: the flow, or the view DO_321_VIEW
#| names, with the cursor on work in hand, the run asked for, or the newest.
sub the-model-it-opens-on(Str $focus --> Model) {
    my $m = Model.new;
    $m.scan;
    # the flow: what is next, the agents, the harnesses, what is done.
    # DO_321_VIEW=lines or table opens on a trackline an agent, or a row a run.
    my $want = (%*ENV<DO_321_VIEW> // '').lc;
    $want = 'terrain' if $want eq 'mind';   # the view's first name, still read
    $m.layout = $want eq 'table' | 'lines' | 'terrain' ?? $want !! 'flow';
    # the cursor opens on work in hand, else on the newest thing
    $m.sel = $m.visible.first(*.active, :k) // ($m.layout eq 'table' ?? 0 !! ($m.visible.end max 0));
    if $focus ne '' { $m.sel = $m.visible.first({ .id eq $focus }, :k) // 0 }
    # the screen opens on the runs, as 123 opens on its line; with none
    # yet, on the prompt, where the first is started
    $m.mode = $m.visible ?? 'nav' !! 'input';
    $m;
}

#| The first time Mission Control opens on a machine, or when asked
#| for, the welcome plays first; then the screen is the person's.
sub the-welcome-if-owed(Model $m, $log, Bool $welcome --> WelcomeShow) {
    return WelcomeShow unless $welcome || welcome-owed();
    my $show = WelcomeShow.new(name => welcome-name(), agents => welcome-agents($m.home));
    welcome-given();
    $log.note('welcome' ~ ($show.still ?? ', still' !! ''));
    $show;
}

sub christmas-eve-is-over($log --> Int) {
    $log.note('leave the demo');
    $log.close;
    say "{icon()} 321 tui demo: Christmas Eve is over; no agent ran, and its home is gone";
    0;
}

sub say-mission-control-is-left(Model $m, $log --> Int) {
    my $live = $m.crew.grep(*.active).elems;
    $log.note("leave, {$live} still going");
    $log.close;
    my $going = $live ?? "{many-of($live, 'run')} still going" !! 'nothing is running';
    say "{icon()} 321 tui: left Mission Control; " ~ $going;
    say next-text('come back to them', '321 tui') if $live;
    0;
}

#| Mission Control while it is open: the keys taken as they come, the
#| screen handed to an editor and back, what changed noticed, and the
#| screen drawn when it is due, until the person leaves.
my class MissionControlAtWork {
    has Model $.m;
    has $.t;
    has $.log;
    has Channel $.keys;
    has $.found is rw;
    has $.show is rw = WelcomeShow;
    has Bool $.resized is rw = False;
    has Bool $!dirty = True;
    has $!last-draw = 0e0;
    has $!last-tick = now.Num;

    method until-the-person-leaves {
        until $!m.quit {
            if !$!m.harnesses && $!found.status ~~ Kept { $!m.harnesses = $!found.result.List; $!dirty = True }
            # keys first: input never waits for a draw
            self!take-the-keys-waiting;
            last if $!m.quit;
            self!hand-the-screen-to-the-editor if $!m.want-editor;
            self!notice-what-changed;
            self!draw-when-it-is-due;
            sleep 0.03;
        }
    }

    #| Every key that has come, as it came, until the person leaves.
    method !take-the-keys-waiting {
        while $!keys.poll -> $k {
            self!take-a-key($k);
            last if $!m.quit;
        }
    }

    #| What the person sees change after a key: the mode, the run, the view, a question.
    method !seen(--> Str) {
        my $c = $!m.selected;
        my $asking = $!m.confirm ?? " asking: {$!m.confirm[0]}" !! '';
        "mode={$!m.mode} run={$c.defined ?? $c.short !! '-'} view={$!m.filter}" ~ $asking;
    }

    method !take-a-key($k) {
        my ($rows, $cols) = ($!t.rows, $!t.cols);
        my $name = $k.name eq 'char'  ?? 'typed'
                !! $k.name eq 'paste' ?? "paste of {$k.text.chars} characters"
                !!                       $k.name;
        return self!end-the-welcome-with-a-key if $!show.defined;
        my $before = self!seen;
        try {
            handle-key($!m, $k, :page(($rows - 12) max 5));
            CATCH { default {
                $!log.note("error after key $name: {.message}\n{.backtrace.Str}");
                $!m.tell("that went wrong: {.message.lines.head}; {$!log.path} has the detail");
            } }
        }
        # a note for fixing is written with the screen as it stood when it was said
        while $!m.pft { write-pft($!m, $!m.pft.shift, $rows, $cols); $!log.note('pft noted') }
        my $after = self!seen;
        # a letter typed is logged only when it changed what is shown
        $!log.note("key $name" ~ ($after ne $before ?? " → $after" !! '')) if $name ne 'typed' || $after ne $before;
        $!dirty = True;
    }

    #| A key ends the welcome and is spent doing so: it reaches nothing on the screen under it.
    method !end-the-welcome-with-a-key {
        $!show.key;
        $!log.note("welcome ended by a key at {$!show.ms}ms");
        $!show = WelcomeShow;
        $!t.invalidate;
        $!dirty = True;
    }

    #| The screen and the keys go to the editor, and come back after.
    method !hand-the-screen-to-the-editor {
        $!m.want-editor = False;
        my $ed = editor-command();
        $!log.note("editor: $ed");
        $!t.leave;
        sleep 0.2;
        my $why = edit-draft($!m, -> $f {
            my $p = shell("$ed '{$f.Str.subst("'", "'\\''", :g)}'");
            die "$ed ended {$p.exitcode}" if $p.exitcode != 0;
        });
        $!t.enter;
        while $!keys.poll { }
        $!t.key-reader($!keys);
        $!t.invalidate;
        $!m.tell($why.defined     ?? "the editor did not finish: $why"
              !! $!m.input eq '' ?? 'nothing was written'
              !!                    'written; Enter sends it');
        $!dirty = True;
    }

    #| Whatever changed since the last look marks the screen to be drawn again.
    method !notice-what-changed {
        self!take-the-new-size if $!resized;
        $!dirty = True if $!m.demo && $!m.demo.play(tell => -> $words { $!m.tell($words) });
        for $!m.crew -> $c { $!dirty = True if $c.refresh }
        $!dirty = True if $!m.notice;
        $!dirty = True if sheet-ready($!m);
        # a run started elsewhere shows within two seconds; a run started
        # here is scanned for at once
        if now.Num - $!m.scanned > 2 { my $n = $!m.crew.elems; $!m.scan; $!dirty = True if $!m.crew.elems != $n }
        if now.Num - $!last-tick >= 0.4 {
            $!m.tick++;
            $!last-tick = now.Num;
            # the beat moves while a run works; otherwise only the clock,
            # the flash and the 'ago' words change, once a second at most.
            # An idle screen is not redrawn more often than that
            $!dirty = True if $!m.crew.first(*.active) || $!last-tick.Int != $!last-draw.Int;
        }
        if $!show.defined && $!show.over {
            $!log.note('welcome played to its end');
            $!show = WelcomeShow;
            $!t.invalidate;
            $!dirty = True;
        }
        $!dirty = True if $!show.defined;
        # the lens's light changes smoothly while it is lit: about twelve frames a second
        $!dirty = True if !$!dirty && now.Num - $!last-draw >= 0.08
            && $!m.selected.defined && lens-light($!m.selected, now.Num) ne '';
    }

    #| The terminal changed size: the screen is drawn again, whole, at the new one.
    method !take-the-new-size {
        $!resized = False;
        $!t.size;
        $!t.invalidate;
        $!dirty = True;
        $!log.note("resize {$!t.cols}x{$!t.rows}");
    }

    #| At most thirty frames a second, and only when something changed.
    method !draw-when-it-is-due {
        return unless $!dirty && now.Num - $!last-draw >= 1/30;
        my ($rows, $cols) = ($!t.rows, $!t.cols);
        $!m.now = 0e0;
        try {
            self!draw-a-frame($rows, $cols);
            CATCH { default { self!say-the-screen-could-not-be-drawn($_, $rows, $cols) } }
        }
        $!last-draw = now.Num;
        $!dirty = False;
    }

    #| The welcome while it plays, else the screen and its cursor.
    method !draw-a-frame(Int $rows, Int $cols) {
        # no cursor while the welcome plays: nothing is being typed yet
        return $!t.draw($!show.frame(now.Num, $rows, $cols, { render($!m, $rows, $cols) })) if $!show.defined;
        my $cv = render($!m, $rows, $cols);
        my ($cr, $cc) = cursor-at($!m, $rows, $cols);
        $!t.draw($cv, :cursor-row($cr), :cursor-col($cc));
    }

    #| A welcome that cannot be drawn gives way to the screen.  What went
    #| wrong is said once per message, not thirty times a second.
    method !say-the-screen-could-not-be-drawn($e, Int $rows, Int $cols) {
        $!show = WelcomeShow;
        my $msg = $e.message.lines.head;
        return if $!m.flash.contains($msg);
        $!log.note("error drawing {$cols}x{$rows}: {$e.message}\n{$e.backtrace.Str}");
        $!m.tell("the screen could not be drawn: $msg; {$!log.path} has the detail");
    }
}
