# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations' says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Operations.rakumod.
# lib/Do321/CLI/Command/Operations.rakumod decides when each is said.
unit module Do321::CLI::Command::Operations::Words;

use Do321::Screen::Look;
use Do321::Words;

# ------------------------------------------------------------ a new operation

#| The operation is started; $whose is an-agents-own-operation, or nothing.
sub started-an-operation($address, $whose --> Str) is export {
    phrase('operations.command.started-an-operation', mark => glyph('yes'), :$address, :$whose);
}

# ------------------------------------------------------------ putting one in use

#| It is in use; $what-is-shorter is A-REPORT-ON-IT or A-STEP-ON-IT.
sub now-in-use($address, $what-is-shorter --> Str) is export {
    phrase('operations.command.now-in-use', mark => glyph('yes'), :$address, :$what-is-shorter);
}
