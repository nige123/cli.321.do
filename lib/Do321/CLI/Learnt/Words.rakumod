# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the learning commands say alike, where saying it takes a choice: one of
# several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Learning.rakumod.
# lib/Do321/CLI/Learnt.rakumod decides when each is said.
unit module Do321::CLI::Learnt::Words;

use Do321::Words;

# ------------------------------------------------------------ what a set of runs came to

#| The 'stepped in:' row: how often a person had to drive the work by hand,
#| over the runs a work system reported on.
sub how-often-a-person-stepped-in($times, $on-runs, $reported-runs, $a-run --> Str) is export {
    phrase('learning.learnt.how-often-a-person-stepped-in', :$on-runs,
        times         => phrase('learning.learnt.how-often-a-person-stepped-in.times', n => $times),
        reported-runs => phrase('learning.learnt.how-often-a-person-stepped-in.reported-runs', n => $reported-runs),
        a-run         => sprintf('%.1f', $a-run));
}
