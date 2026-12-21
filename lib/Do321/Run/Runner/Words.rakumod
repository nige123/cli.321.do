# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the runner says of a run, where saying it takes a choice: one of
# several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Runner.rakumod.
#
# These go on the receipt and into the run's events, and a person reads them
# on the screens.  The words that act on a run ('start', 'steer', 'stop') are
# another thing, in lib/Do321/Run/Words.rakumod; what the run is told before
# it starts is in lib/Do321/Run/Prompt/Words.rakumod.
unit module Do321::Run::Runner::Words;

use Do321::Words;

# ------------------------------------------------------------ the guarantees on the receipt

#| The detail of that guarantee: how far the run saw it governed, at which
#| digest, and how its promises stood ($promises is how-the-promises-stood).
sub how-far-it-governed(@levels, Str $digest, Str $promises --> Str) is export {
    return phrase('runner.how-far-it-governed', levels => @levels.join(', '), :$promises) if $digest eq '';
    phrase('runner.how-far-it-governed.at-a-digest', levels => @levels.join(', '), :$digest, :$promises);
}
