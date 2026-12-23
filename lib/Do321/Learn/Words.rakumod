# Copyright Nige Ltd. Author: Nigel Hamilton.
# What learning says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Learning.rakumod.  The modules under lib/Do321/Learn
# decide when each is said.
unit module Do321::Learn::Words;

use Do321::Words;

# ------------------------------------------------------------ who may be told a lesson

#| Said after them, when the store names the providers its lessons may reach.
sub and-sent-only-to(@providers --> Str) is export {
    phrase('learning.and-sent-only-to',
        providers => @providers.join(', ') || phrase('learning.and-sent-only-to.no-provider'));
}

# ------------------------------------------------------------ one period against another, and savings

#| The work that is compared like with like: who, on what, doing what.
sub like-with-like(Str $who, Str $harness, Str $task --> Str) is export {
    phrase('learning.like-with-like', :$who,
        harness => $harness || phrase('learning.like-with-like.no-harness'),
        task    => $task || phrase('learning.like-with-like.any-work'));
}
