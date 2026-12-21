# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the harness adapters say, where saying it takes a choice: one of
# several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Harness.rakumod.
unit module Do321::Harness::Words;

use Do321::Words;

# ------------------------------------------------------------ a conversation through the protocol

# The three things 321 asks of an agent, as a refusal names them.  The
# conversation also remembers each request by these words, so the same
# constant marks the request and reads the answer.

# ------------------------------------------------------------ how an attempt ended

#| The agent's turn ended for a reason other than being finished.
sub the-turn-ended-otherwise(Str $harness, Str $stop-reason --> Str) is export {
    phrase('harness.the-turn-ended-otherwise', :$harness,
        stop-reason => $stop-reason || phrase('harness.the-turn-ended-otherwise.nothing'));
}
