# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 lessons` says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Lessons.rakumod.
# lib/Do321/CLI/Command/Lessons.rakumod decides when each is said.
unit module Do321::CLI::Command::Lessons::Words;

use Do321::Words;

# ------------------------------------------------------------ the lessons here

#| Added to that row when the store says which providers its lessons may reach.
sub placed-only-on(@providers --> Str) is export {
    phrase('lessons.placed-only-on',
        providers => @providers.join(', ') || phrase('lessons.placed-only-on.no-provider'));
}
