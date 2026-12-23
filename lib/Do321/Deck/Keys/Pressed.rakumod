# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys::Pressed;

#| One key pressed: the key, the model it is applied to, and the run the
#| lens was on when it came.  What a key can do in more than one mode is
#| here; each mode's own keys are a class of their own beside this one.

use Do321::Deck::Model;
use Do321::Deck::Terminal;

class Pressed is export {
    has Model $.m;
    has Key $.key;
    has Int $.page = 10;
    has $.run;

    submethod TWEAK { $!run = $!m.selected }

    #| 1, 2 or 3 where the key is one of the digits that choose; else 0.
    method digit(--> Int) { $!key.name eq 'char' && $!key.text eq '1' | '2' | '3' ?? $!key.text.Int !! 0 }

    #| The person is on the field, and it holds these words.
    method put-in-the-field(Str $words) {
        $!m.mode = 'input';
        $!m.field.put($words);
    }

    #| A key that edits the line edits it.
    method edit-the-field() {
        my $field = $!m.field;
        given $!key.name {
            when 'char' | 'paste' { $field.type($!key.text) }
            when 'alt-enter'      { $field.type("\n") }
            when 'backspace'      { $field.delete-before-the-cursor }
            when 'delete'         { $field.delete-at-the-cursor }
            when 'home'           { $field.to-the-start }
            when 'end'            { $field.to-the-end }
            when 'left'           { $field.left }
            when 'right'          { $field.right }
        }
        # what is typed changed: the palette's lens goes back to the best,
        # and a new '/' reads the commands again, so a file just written shows
        return if $!key.name eq 'left' | 'right' | 'home' | 'end';
        $!m.palette.back-to-the-best;
        $!m.palette.read-them-again if $field.text eq '/';
    }
}
