# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 upgrade' and '321 completion' say, where saying it takes a choice:
# one of several sentences, a count, or a mark that depends on the terminal.
# Each routine is named for the moment it is said and asks the dictionary for
# its pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Upgrade.rakumod.
# lib/Do321/CLI/Command/Upgrade.rakumod decides when each is said.
unit module Do321::CLI::Command::Upgrade::Words;

use Do321::Screen::Look;
use Do321::Words;

# ---------------------------------------------------------------- where this 321 stands

#| Said last when there is nothing newer.
sub this-is-the-latest($version --> Str) is export {
    phrase('upgrade.command.this-is-the-latest', mark => glyph('yes'), :$version);
}

# ---------------------------------------------------------------- the upgrade itself

#| Said last, and the step that undoes it.
sub you-are-on(Str $want --> Str) is export {
    phrase('upgrade.command.you-are-on', mark => glyph('yes'), :$want);
}
