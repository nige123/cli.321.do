# Copyright Nige Ltd. Author: Nigel Hamilton.
# Why a harness is the advice, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Harness.rakumod.  lib/Do321/Harness/Recommend.rakumod
# decides when each is said.
unit module Do321::Harness::Recommend::Words;

use Do321::Words;

# ------------------------------------------------------------ nothing to choose between

#| One harness may have it, and it has enough judged runs to give its record.
sub the-only-harness-and-its-record(%evidence --> Str) is export {
    phrase('harness.recommend.the-only-harness-and-its-record',
        accepted => %evidence<accepted>, judged => %evidence<judged>);
}

# ------------------------------------------------------------ the order is all there is

#| Several may have it and only one has enough judged runs: no comparison.
sub only-one-has-enough-judged-runs(%evidence --> Str) is export {
    phrase('harness.recommend.only-one-has-enough-judged-runs', harness => %evidence<harness>,
        accepted => %evidence<accepted>, judged => %evidence<judged>);
}

# ------------------------------------------------------------ two or more with enough judged runs

#| One harness's record, as the list of those level with each other gives it.
sub its-runs-accepted(%evidence --> Str) is export {
    phrase('harness.recommend.its-runs-accepted', harness => %evidence<harness>,
        accepted => %evidence<accepted>, judged => %evidence<judged>);
}

#| One harness's record, as the list of those the pick is set against gives it.
sub its-runs-against(%evidence --> Str) is export {
    phrase('harness.recommend.its-runs-against', harness => %evidence<harness>,
        accepted => %evidence<accepted>, judged => %evidence<judged>);
}

#| One harness is ahead: its record against the others', and a caution
#| where any of them has few runs.
sub ahead-on-judged-runs(%evidence, Str $against, :$few-runs --> Str) is export {
    return phrase('harness.recommend.ahead-on-judged-runs', harness => %evidence<harness>,
        accepted => %evidence<accepted>, judged => %evidence<judged>, :$against) unless $few-runs;
    phrase('harness.recommend.ahead-on-judged-runs.few-runs', harness => %evidence<harness>,
        accepted => %evidence<accepted>, judged => %evidence<judged>, :$against);
}
