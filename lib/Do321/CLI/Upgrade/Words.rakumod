# Copyright Nige Ltd. Author: Nigel Hamilton.
# Why an upgrade was refused, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Upgrade.rakumod.  lib/Do321/CLI/Upgrade.rakumod
# decides when each is said.
unit module Do321::CLI::Upgrade::Words;

use Do321::Words;

# ---------------------------------------------------------------- finding the latest release

#| The releases did not answer; what curl said of it follows in brackets.
sub the-releases-could-not-be-reached(Str $curl-said --> Str) is export {
    return phrase('upgrade.the-releases-could-not-be-reached') if $curl-said eq '';
    phrase('upgrade.the-releases-could-not-be-reached.curl-said', :$curl-said);
}

# ---------------------------------------------------------------- fetching a release's file

#| The file did not come down; what curl said of it follows in brackets.
sub the-file-could-not-be-fetched(Str $name, Str $version, Str $curl-said --> Str) is export {
    return phrase('upgrade.the-file-could-not-be-fetched', :$name, :$version) if $curl-said eq '';
    phrase('upgrade.the-file-could-not-be-fetched.curl-said', :$name, :$version, :$curl-said);
}
