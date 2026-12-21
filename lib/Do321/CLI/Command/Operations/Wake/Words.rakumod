# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations due', 'hold', 'release' and 'wake' say, where saying it
# takes a choice: one of several sentences, a count, or a mark that depends on
# the terminal.  Each routine is named for the moment it is said and asks the
# dictionary for its pieces by key.  The words themselves, with every sentence
# that needs no choosing, are in lib/Do321/Words/EN/Operations.rakumod.
# lib/Do321/CLI/Command/Operations/Wake.rakumod decides when each is said.
unit module Do321::CLI::Command::Operations::Wake::Words;

use Do321::Screen::Look;
use Do321::Words;

# ------------------------------------------------------------ what is due

#| The title of what is due: how many of the scheduled steps, or that
#| nothing is scheduled.
sub how-many-are-due-now($due, $scheduled --> Str) is export {
    return phrase('operations.command.wake.how-many-are-due-now.nothing-scheduled') unless $scheduled;
    phrase('operations.command.wake.how-many-are-due-now', :$due, :$scheduled);
}

# ------------------------------------------------------------ the wake

#| A step the wake could not start, and why.
sub it-could-not-start($address, $error --> Str) is export {
    phrase('operations.command.wake.it-could-not-start', mark => glyph('no'), :$address, :$error);
}

#| A step the wake started: which occurrence, and the run it started.
sub started-its-occurrence($address, $slot, $run-id --> Str) is export {
    phrase('operations.command.wake.started-its-occurrence', mark => glyph('yes'), :$address, :$slot, :$run-id);
}
