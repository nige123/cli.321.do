# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the offline measurement of Terrain says, in its own words: the
# title of its table and the words to read it by.  The sentences live here,
# apart from the logic that chooses them, so they can be read and rewritten
# as writing: lib/Do321/Bench/Terrain.rakumod decides which one is said,
# and when.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  What each arm
# and each scenario is (ARM-WORDS, SCENARIO-WORDS) is already a table of
# words there, exported by name; the made-up histories are data.
unit module Do321::Bench::Terrain::Words;

# ------------------------------------------------------------ a scenario nobody made

#| The name is none of the scenarios.
sub no-scenario-is-called(Str $name --> Str) is export { "no scenario called $name" }

# ------------------------------------------------------------ the report

#| The title: what is measured, and that no model is called for it.
constant WHAT-REACHED-THE-CONTEXT is export =
    'Terrain, offline: what reached the context (told+reachable/planted), no model called';

#| Under it: that the tokens are estimated, and how.
sub tokens-are-an-estimate($basis --> Str) is export { "tokens are an estimate: $basis" }

#| The head of one scenario: what it is, how large all its earlier work
#| is, and the budget each arm was given.
sub a-scenario-and-its-size($scenario, $what-it-is, $all-tokens, $budget --> Str) is export {
    "$scenario: " ~ $what-it-is ~ "; all earlier work is $all-tokens tokens, the budget $budget";
}

#| Under the table: what the stale and contra columns count.
constant WHAT-STALE-AND-CONTRA-COUNT is export =
    'stale: an overturned decision told as if it stood.  contra: disagreements told as such.';

#| And the unrelated column.
constant WHAT-UNRELATED-COUNTS is export = 'unrelated: the share of lines from work the step does not depend on.';
