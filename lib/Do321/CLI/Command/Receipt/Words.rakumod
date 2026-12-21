# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 receipt` says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Receipt.rakumod.
# lib/Do321/CLI/Command/Receipt.rakumod decides when each is said.
unit module Do321::CLI::Command::Receipt::Words;

use Do321::Screen::Look;
use Do321::Words;

# ---- receipt: a word it could not read

# ---- receipt show

# ---- receipt verify: a word it could not read

# ---- receipt verify: it could not be checked

# ---- receipt verify: it held

#| The verdict, with the key the signature holds under.
sub the-receipt-is-verified($key-id --> Str) is export {
    phrase('receipt.the-receipt-is-verified', mark => glyph('yes'), :$key-id);
}
