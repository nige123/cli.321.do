# Copyright Nige Ltd. Author: Nigel Hamilton.
# What need to know says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Operations.rakumod.
# lib/Do321/Operations/NeedToKnow.rakumod decides when each is said.
#
# The reasons a thing is taken (WHY and WHY-SHORT) are a table of their own in
# that module, keyed by the reason's name: they are read there.
unit module Do321::Operations::NeedToKnow::Words;

use Do321::Words;

# ------------------------------------------------------------ a name that is no report here

#| What the caller named is neither a report nor a digest here.
sub what-was-named-is-neither($named, $why, $kind --> Str) is export {
    phrase('operations.need-to-know.what-was-named-is-neither', :$named,
        why => $why // phrase('operations.need-to-know.what-was-named-is-neither.another-kind', :$kind));
}
