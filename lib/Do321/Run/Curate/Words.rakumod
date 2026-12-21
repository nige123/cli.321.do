# Copyright Nige Ltd. Author: Nigel Hamilton.
# What curation says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Run.rakumod.  lib/Do321/Run/Curate.rakumod decides
# when each is said.
unit module Do321::Run::Curate::Words;

use Do321::Words;

# ------------------------------------------------------------ what moved the choice

#| Comparable runs on the profile in hand cost more than the job may spend: one step down.
sub it-costs-more-than-the-limit($chosen, $median-usd, $max-usd, $down --> Str) is export {
    phrase('run.curate.it-costs-more-than-the-limit', chosen => sprintf('%s', $chosen),
        median-usd => sprintf('%.2f', $median-usd), max-usd => sprintf('%.2f', $max-usd),
        down => sprintf('%s', $down));
}

# ------------------------------------------------------------ what the choice rests on

#| There are comparable runs on the chosen profile, with too little said of them.
sub too-few-comparable-runs-to-weigh($comparable, $judged, $chosen --> Str) is export {
    phrase('run.curate.too-few-comparable-runs-to-weigh', :$chosen,
        runs   => phrase('run.curate.too-few-comparable-runs-to-weigh.runs', n => $comparable),
        judged => phrase('run.curate.too-few-comparable-runs-to-weigh.judged', n => $judged));
}
