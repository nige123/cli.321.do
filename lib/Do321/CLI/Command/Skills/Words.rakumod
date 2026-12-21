# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 skills` says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Skills.rakumod.  lib/Do321/CLI/Command/Skills.rakumod
# decides when each is said.
unit module Do321::CLI::Command::Skills::Words;

use Do321::Words;

# ------------------------------------------------------------ making one

#| The 'made of:' row of a skill made from kept lessons, which stay where they are.
sub made-of-kept-lessons(@lessons, Str $place --> Str) is export {
    phrase('skills.made-of-kept-lessons', n => @lessons.elems, :$place, lessons => @lessons.join(', '));
}
