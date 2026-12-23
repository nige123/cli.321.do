# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys::OnTheChoices;

#| A key while the arrows walk the 3 2 1: Up counts up and away from the
#| prompt, Down back to it; Enter does the one the arrow is on.

use Do321::Deck::Keys::Pressed;
use Do321::Deck::Keys::MovesTheLens;
use Do321::Deck::Choices;

class OnTheChoices is Pressed does MovesTheLens is export {
    method apply() {
        given $.key.name {
            when 'up'    { self.up-a-choice }
            when 'down'  { $.m.lit--; self.back-to-the-field if $.m.lit < 1 }
            when 'esc'   { self.back-to-the-field }
            when 'enter' { do-choice($.m, $.m.lit) }
            # the lens is on the 3 2 1: left and right move nothing
            # under it, so nothing moves that the person is not on
            when 'tab'   { self.leave-with-tab }
            when 'char' | 'paste' { self.choose-or-type }
        }
    }

    #| Past the last choice is back on the lines, where there are lines.
    method up-a-choice() {
        if $.m.lit < choices-for($.m).elems { $.m.lit++; return }
        return unless $.m.layout eq 'lines' | 'flow';
        $.m.lit = 0;
        $.m.mode = 'nav';
    }

    method back-to-the-field() {
        $.m.lit = 0;
        $.m.mode = 'input';
    }

    method leave-with-tab() {
        $.m.lit = 0;
        $.m.mode = $.m.layout eq 'flow' ?? 'nav' !! 'input';
        self.on-with-tab;
    }

    #| A digit chooses; anything else is the start of something typed.
    method choose-or-type() {
        if self.digit() -> $n { do-choice($.m, $n); return }
        self.back-to-the-field;
        self.edit-the-field;
    }
}
