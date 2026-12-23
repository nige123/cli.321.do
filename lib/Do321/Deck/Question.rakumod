# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Question;

#| What a person is asked before something is done that they may not
#| want: the words of the question, and what a yes does.

class Question is export {
    has Str $.words;            # the question, as it is asked
    has Str $.then;             # the action a yes does
    has Str $.harness = '';     # for a run again: the harness named for it, if one was
    has %.more;                 # for a run again: the grants and skills added to it
}
