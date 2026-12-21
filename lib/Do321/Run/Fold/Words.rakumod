# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run's conversation says of the run itself, where saying it takes a
# choice: one of several sentences, a count, or a mark that depends on the
# terminal.  Each routine is named for the moment it is said and asks the
# dictionary for its pieces by key.  The words themselves, with every sentence
# that needs no choosing, are in lib/Do321/Words/EN/Run.rakumod.
# lib/Do321/Run/Fold.rakumod decides when each is said.
#
# The words for a run's phase, outcome and activity are not here: programs
# read those from the status file, and they stay beside the fold.
unit module Do321::Run::Fold::Words;

use Do321::Words;

# ------------------------------------------------------------ as the run begins

#| Which harness it runs in, and on what where the runtime named a model or an effort.
sub it-runs-in($harness, Str $ran-on --> Str) is export {
    return phrase('run.fold.it-runs-in', :$harness) if $ran-on eq '';
    phrase('run.fold.it-runs-in.on', :$harness, :$ran-on);
}

# ------------------------------------------------------------ while it works

#| A stop has reached the run, with the reason where one was given.
sub it-is-stopping($reason --> Str) is export {
    return phrase('run.fold.it-is-stopping') if $reason eq '';
    phrase('run.fold.it-is-stopping.because', :$reason);
}

# ------------------------------------------------------------ its tokens, its model, its cost

#| What it is running on: the model the runtime named, or the harness's own, and the effort.
sub what-it-runs-on(Str $model, Str $effort --> Str) is export {
    my $on = $model ne '' ?? $model !! phrase('run.fold.what-it-runs-on.its-own-model');
    return $on if $effort eq '';
    phrase('run.fold.what-it-runs-on.effort', model => $on, :$effort);
}
