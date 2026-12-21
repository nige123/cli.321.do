# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 trust` says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Trust.rakumod.  lib/Do321/CLI/Command/Trust.rakumod
# decides when each is said.
unit module Do321::CLI::Command::Trust::Words;

use Do321::Words;

# ---- trust: a word it could not read

# ---- trust show: what the trust file pins

# ---- trust project: what this project pins, beside what is here

# ---- trust check: whether every agent named loads as pinned

#| Said last, when every agent named in the trust file loaded.
sub all-the-agents-load(Int $agents --> Str) is export {
    phrase('trust.command.all-the-agents-load', n => $agents);
}

# ---- trust network: the network a run started here gets

# ---- trust now: how many runs of one agent work at once

# ---- the standing policy, in words
