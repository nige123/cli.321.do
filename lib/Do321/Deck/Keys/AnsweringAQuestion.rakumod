# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys::AnsweringAQuestion;

#| A key while a question stands in the prompt: y is a yes, and does
#| what the question said; any other key is a no, and nothing is sent.

use Do321::Deck::Keys::Pressed;
use Do321::Deck::Actions;

class AnsweringAQuestion is Pressed is export {
    method apply() {
        my $asked = $.m.take-the-question-down;
        return $.m.tell('cancelled; nothing was sent') unless self.is-a-yes;
        do-action($.m, $asked.then, :$asked);
    }

    method is-a-yes(--> Bool) { so $.key.name eq 'char' && $.key.text eq 'y' | 'Y' }
}
