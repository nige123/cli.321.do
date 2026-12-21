# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a receipt's view says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Run.rakumod.  lib/Do321/Run/Evidence.rakumod decides
# when each is said.
unit module Do321::Run::Evidence::Words;

use Do321::Words;

# ------------------------------------------------------------ CHECKED

#| A condition and the agent's own answer to it.
sub the-agent-says-of-the-condition($met, $condition --> Str) is export {
    return phrase('run.evidence.the-agent-says-of-the-condition.met', :$condition) if $met;
    phrase('run.evidence.the-agent-says-of-the-condition.not-met', :$condition);
}

# ------------------------------------------------------------ TIME AND COST

#| The cost, where the harness gave a figure for it.
sub cost-as-the-harness-reported-it($usd --> Str) is export {
    phrase('run.evidence.cost-as-the-harness-reported-it', usd => sprintf('%.2f', $usd));
}

# ------------------------------------------------------------ SAID SINCE

#| The outcome said of the run, who said it, and what kind of judge they are.
sub the-outcome-and-who-said-it($outcome, $by, $judge-kind --> Str) is export {
    phrase('run.evidence.the-outcome-and-who-said-it', :$outcome, :$judge-kind,
        by => $by || phrase('run.evidence.the-outcome-and-who-said-it.someone-unnamed'));
}
