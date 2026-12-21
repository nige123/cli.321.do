# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said of a resource, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Run.rakumod.  lib/Do321/Run/Resources.rakumod decides
# when each is said.
unit module Do321::Run::Resources::Words;

use Do321::Words;

# ------------------------------------------------------------ a resource a package names

#| A package names a resource this machine has not been told of: how to
#| say where it is, with the address the package knows it by.
sub the-resource-is-not-known-here(Str $name, Str $url --> Str) is export {
    return phrase('run.resources.the-resource-is-not-known-here', :$name) if $url eq '';
    phrase('run.resources.the-resource-is-not-known-here.url', :$name, :$url);
}
