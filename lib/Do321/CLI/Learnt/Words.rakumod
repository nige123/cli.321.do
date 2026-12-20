# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the learning commands say alike, in their own words: that there is no
# repository here, how far back they looked, and what a set of runs came
# to.  The sentences live here, apart from the logic that chooses them, so
# they can be read and rewritten as writing: lib/Do321/CLI/Learnt.rakumod
# decides which one is said, and when.  A sentence with something in it is
# a sub named for the moment it is said; a sentence that never changes is a
# constant.
unit module Do321::CLI::Learnt::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ where there is no repository

#| A command that needs a repository was typed outside one: what that
#| means for it, to standard error.
sub this-directory-is-in-no-repository(Str $so --> Str) is export {
    "321: this directory is in no repository, so $so";
}

#| The next step then.
constant WORK-FROM-INSIDE-THE-REPOSITORY is export = 'work from inside the repository, or name it';

#| The same command again, with the repository left blank.
sub the-command-with-its-repository-named(Str $command --> Str) is export {
    "321 --workspace <repo> $command";
}

# ------------------------------------------------------------ how far back

#| How far back a command looked, when that is one day.
constant THE-LAST-DAY is export = 'the last day';

#| How far back it looked, when that is more.
sub the-last-days(Int $days --> Str) is export { "the last $days days" }

# ------------------------------------------------------------ what a set of runs came to

#| The 'spent:' row: money, and how many runs' harnesses reported it.
sub spent-as-the-harness-reported(Str $money, $runs --> Str) is export {
    $money ~ ", reported by the harness for {many-of($runs, 'run')}";
}

#| The 'spent:' row when no run reported a cost.
constant NO-SPEND-REPORTED is export = 'nothing reported';

#| Added to that row for runs with a model and no cost: unknown is never free.
sub some-reported-no-cost($runs --> Str) is export {
    "; {many-of($runs, 'run')} reported no cost: unknown, not free";
}

#| Added to that row for runs that used no model at all.
sub some-used-no-model($runs --> Str) is export { "; {many-of($runs, 'run')} used no model" }

#| The 'tokens:' row: how many, over the runs that said.
sub tokens-over-the-runs-that-reported(Str $tokens, $runs --> Str) is export {
    $tokens ~ " over {many-of($runs, 'run')} that reported them";
}

#| The 'tokens:' row when no run said.
constant A-FIGURE-NOT-REPORTED is export = 'not reported';

#| The 'time:' row: how long the agents worked, over how many runs.
sub agent-time-over-the-runs(Str $time, $runs --> Str) is export {
    $time ~ " of agent time over {many-of($runs, 'run')}";
}

#| Added to that row when runs were tried again.
sub retries-as-well($retries --> Str) is export {
    ", {many-of($retries, 'retry').subst('retrys', 'retries')}";
}

#| Within the 'outcomes:' row: the runs a person accepted.
sub runs-accepted($runs --> Str) is export { "$runs accepted" }

#| Within it: the runs a person corrected.
sub runs-corrected($runs --> Str) is export { "$runs corrected" }

#| Within it: the runs a person rejected.
sub runs-rejected($runs --> Str) is export { "$runs rejected" }

#| Within it: the runs nobody has judged.
sub runs-not-yet-said($runs --> Str) is export { "$runs not yet said" }

#| Within it, when there is none of those to count.
constant NO-OUTCOMES-SAID is export = 'none';

#| The 'outcomes:' row: how many runs finished, then what people said of them.
sub finished-and-what-was-said($finished, $runs, Str $outcomes --> Str) is export {
    "$finished of $runs finished; " ~ $outcomes;
}

#| The 'stepped in:' row: how often a person had to drive the work by hand,
#| over the runs a work system reported on.
sub how-often-a-person-stepped-in($times, $on-runs, $reported-runs, $a-run --> Str) is export {
    "{many-of($times, 'time')} on $on-runs of the "
        ~ "{many-of($reported-runs, 'run')} a work system reported on"
        ~ sprintf(', %.1f a run', $a-run);
}
