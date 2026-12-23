# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys::WhileFinding;

#| A key while a find has the field: Enter goes to the next line that
#| says the words, Esc ends the find, anything else edits the words.

use Do321::Deck::Keys::Pressed;
use Do321::Deck::Actions;

class WhileFinding is Pressed is export {
    method apply() {
        given $.key.name {
            when 'esc'   { self.stop-finding }
            when 'enter' { find-next($.m) }
            default      { self.edit-the-field; self.forget-the-line-found }
        }
    }

    #| Esc ends a find: the draft comes back to the field.
    method stop-finding() {
        $.m.mode = 'input';
        $.m.field.take-the-draft-back;
        self.forget-the-line-found;
    }

    method forget-the-line-found() { .hit = Int with $.run }
}
