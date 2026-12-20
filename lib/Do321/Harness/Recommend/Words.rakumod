# Copyright Nige Ltd. Author: Nigel Hamilton.
# Why a harness is the advice, in the runtime's own words: the `why` of a
# harness recommendation.  The sentences live here, apart from the logic
# that chooses them, so they can be read and rewritten as writing:
# lib/Do321/Harness/Recommend.rakumod decides which one is said, and when.
# A sentence with something in it is a sub named for the moment it is
# said; a sentence that never changes is a constant.  The basis words
# ('evidence', 'level', 'one', 'order', 'none') are fields a program reads
# and stay beside the logic.
unit module Do321::Harness::Recommend::Words;

# ------------------------------------------------------------ nothing to choose between

#| No harness may have the work at all.
constant NO-HARNESS-MAY-HAVE-THIS-WORK is export = 'no harness here may have this work';

#| One harness may have it, and it has too few judged runs to say more.
constant THE-ONLY-HARNESS-THAT-MAY is export = 'it is the only harness here that may have this work';

#| One harness may have it, and it has enough judged runs to give its record.
sub the-only-harness-and-its-record(%evidence --> Str) is export {
    "it is the only harness here that may have this work; "
        ~ "%evidence<accepted> of %evidence<judged> judged runs on it were accepted";
}

# ------------------------------------------------------------ the order is all there is

#| Several may have it and none has enough judged runs.
sub nothing-to-tell-them-apart-yet($enough-runs --> Str) is export {
    "no harness has $enough-runs judged runs of this agent yet, so there is nothing to tell them apart; "
        ~ "this is the order 321 takes them in";
}

#| Several may have it and only one has enough judged runs: no comparison.
sub only-one-has-enough-judged-runs(%evidence --> Str) is export {
    "only %evidence<harness> has enough judged runs to say anything "
        ~ "(%evidence<accepted> of %evidence<judged> accepted), "
        ~ "and one harness alone is not a comparison; this is the order 321 takes them in";
}

# ------------------------------------------------------------ two or more with enough judged runs

#| One harness's record, as the list of those level with each other gives it.
sub its-runs-accepted(%evidence --> Str) is export {
    "%evidence<harness> %evidence<accepted> of %evidence<judged> accepted";
}

#| The best of them are level: their records, and that the order stands.
sub nothing-between-them(Str $their-records --> Str) is export {
    "nothing between them on what was said: " ~ $their-records ~ '; this is the order 321 takes them in';
}

#| One harness's record, as the list of those the pick is set against gives it.
sub its-runs-against(%evidence --> Str) is export { "%evidence<harness> %evidence<accepted> of %evidence<judged>" }

#| One harness is ahead: its record against the others', and a caution
#| where any of them has few runs.
sub ahead-on-judged-runs(%evidence, Str $against, :$few-runs --> Str) is export {
    "%evidence<harness> %evidence<accepted> of %evidence<judged> judged runs accepted, against " ~ $against
        ~ ($few-runs ?? '; few runs, so a lean and not a finding' !! '');
}
