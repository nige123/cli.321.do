# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 status` says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Status.rakumod.  lib/Do321/CLI/Command/Status.rakumod
# decides when each is said.
unit module Do321::CLI::Command::Status::Words;

use Do321::Words;

# ---- status: a word it could not read

# ---- how long ago, as a person says it

# ---- here: the workspace and its IZ4

#| It keeps one, and each harness here says how it holds it, in the
#| controller's own headline.
sub and-how-its-iz4-is-held(@harnesses --> Str) is export {
    my @held = @harnesses.map({
        phrase('status.and-how-its-iz4-is-held.in-a-harness', headline => .<headline>.lc, harness => .<harness>)
    });
    phrase('status.and-how-its-iz4-is-held', held => @held.join('; '));
}

# ---- agents, deploy and receipts

# ---- the last runs

# ---- the one next step
