# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys::OnTheRuns;

#| A key while the person is on the runs: the arrows and Tab move the
#| lens, Enter does the first thing offered, the digits choose, and a
#| few letters change the view.

use Do321::Deck::Keys::Pressed;
use Do321::Deck::Keys::MovesTheLens;
use Do321::Deck::Slash;
use Do321::Deck::Actions;
use Do321::Deck::Choices;

#| The layout t goes to from each.
my constant %NEXT-LAYOUT =
    flow    => 'lines',
    lines   => 'table',
    table   => 'terrain',
    terrain => 'flow';

class OnTheRuns is Pressed does MovesTheLens is export {
    method apply() {
        given $.key.name {
            when 'left'      { self.along(-1) }
            when 'right'     { self.along(1) }
            when 'up'        { self.to-the-line(-1) }
            when 'down'      { self.go-down }
            when 'tab'       { self.on-with-tab }
            when 'shift-tab' { self.back-with-shift-tab }
            when 'enter'     { self.do-the-first-thing-offered }
            when 'esc'       { self.come-out-a-level }
            when 'char'      { self.a-letter }
        }
    }

    #| Enter does the first thing offered, as on 123's line.
    method do-the-first-thing-offered() {
        return terrain-sheet($.m, 'why') if $.m.layout eq 'terrain';
        do-choice($.m, 1);
    }

    #| Esc comes back out a level; at the top it stays.
    method come-out-a-level() {
        my $lens = $.m.lens;
        if $lens.only ne '' {
            my $was = $lens.only;
            $lens.only = '';
            return $.m.tell("every agent's runs again, not {$was}'s alone");
        }
        if $lens.zoom { $lens.zoom = False; return }
        $.m.tell('[↓] to say something   [q] leaves; every run keeps going');
    }

    #| The digits choose; there are no letter keys for what is done to a
    #| run, as there are none on 123.
    method a-letter() {
        if self.digit() -> $n { do-choice($.m, $n); return }
        given $.key.text {
            when 'h' | '?' { $.m.over.help = True; .note('help shown') with $.m.log }
            when 'n' | '+' { self.put-in-the-field('/start ') }
            when '/' { self.put-in-the-field('/') }
            when 'v' { cycle-filter($.m) }
            when 'e' { show-evidence($.m) }
            when 't' { set-layout($.m, %NEXT-LAYOUT{$.m.layout} // 'flow') }
            when 'o' { terrain-sheet($.m, 'report') if $.m.layout eq 'terrain' }
            when 'q' { $.m.quit = True }
            when 'i' { $.m.mode = 'input' }
            when 'k' { self.to-the-line(-1) }
            when 'j' { self.go-down }
        }
    }
}
