# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 issuers' says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Issuers.rakumod.
# lib/Do321/CLI/Command/Issuers.rakumod decides when each is said.
unit module Do321::CLI::Command::Issuers::Words;

use Do321::Screen::Look;
use Do321::Words;

# ------------------------------------------------------------ trusting an issuer

#| The issuer is trusted: by which key, and what is refused, if anything.
sub trusted-by-key($key-id, $refused --> Str) is export {
    phrase('issuers.command.trusted-by-key', mark => glyph('yes'), :$key-id, :$refused);
}

# ------------------------------------------------------------ refreshing from a key document

# what the key document changed here, a line a key

#| The document changed nothing here.
sub the-keys-are-up-to-date(--> Str) is export {
    phrase('issuers.command.the-keys-are-up-to-date', mark => glyph('yes'));
}
