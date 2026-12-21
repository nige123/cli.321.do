# Copyright Nige Ltd. Author: Nigel Hamilton.
# What trust says, where saying it takes a choice: one of several sentences, a
# count, or a mark that depends on the terminal.  Each routine is named for
# the moment it is said and asks the dictionary for its pieces by key.  The
# words themselves, with every sentence that needs no choosing, are in
# lib/Do321/Words/EN/Trust.rakumod.  lib/Do321/Trust.rakumod decides when each
# is said.
#
# Many of these are pinned word for word by tests that protect promises
# (t/03-trust.rakutest and t/10-cli.rakutest among them): a change here is a
# change to what a person is told when 321 refuses to load something.
unit module Do321::Trust::Words;

use Do321::Words;

# ------------------------------------------------------------ loading a pinned package

#| A manifest that claims a publisher, pinned as a local package: where it
#| belongs instead.
sub declares-a-publisher-but-is-pinned-local($path, $declared, $id --> Str) is export {
    phrase('trust.declares-a-publisher-but-is-pinned-local', :$path, :$declared, :$id,
        publisher => $declared.split('/', 2)[0]);
}
