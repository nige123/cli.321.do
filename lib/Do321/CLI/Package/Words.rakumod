# Copyright Nige Ltd. Author: Nigel Hamilton.
# Why a run is refused before it starts, where saying it takes a choice: one
# of several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Loading.rakumod.
# lib/Do321/CLI/Package.rakumod decides when each is said.
unit module Do321::CLI::Package::Words;

use Do321::Words;

# --------------------------------------------------------------- the output schema

#| --schema names one the package does not list; those it does follow.
sub it-names-no-such-output-schema($agent, $schema, @named --> Str) is export {
    return phrase('loading.it-names-no-such-output-schema', :$agent, :$schema) unless @named;
    phrase('loading.it-names-no-such-output-schema.named', :$agent, :$schema, named => @named.join(', '));
}
