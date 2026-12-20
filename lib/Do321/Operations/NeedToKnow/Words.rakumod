# Copyright Nige Ltd. Author: Nigel Hamilton.
# What need to know says, in its own words: how a report reads to the
# action that is told it, why a thing was left out of a dossier, what is
# wrong with a name it was given, and what comes next.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/Operations/NeedToKnow.rakumod decides
# which one is said, and when.  A sentence with something in it is a sub
# named for the moment it is said; a sentence that never changes is a
# constant.
#
# The reasons a thing is taken (WHY and WHY-SHORT) are a table of their own
# in that module, keyed by the reason's name: they are read there.
unit module Do321::Operations::NeedToKnow::Words;

# ------------------------------------------------------------ a report as the action reads it

#| Whose word a report is, said after it in brackets.
sub the-word-of($kind --> Str) is export { "{$kind}'s word" }

#| The same, of a report that does not say who wrote it.
constant WORD-UNSTATED is export = 'word unstated';

#| What it found, decided and left open, each after the summary.
sub and-what-it-found(Str $findings --> Str) is export { '. Found: ' ~ $findings }
sub and-what-it-decided(Str $decisions --> Str) is export { '. Decided: ' ~ $decisions }
sub and-what-it-left-open(Str $questions --> Str) is export { '. Open: ' ~ $questions }

#| What it says of another report, so a disagreement is told as one.
sub and-what-it-says-of-another($address, Bool :$contradicts --> Str) is export {
    my $says = $contradicts ?? 'Contradicts' !! 'Supersedes';
    ". $says $address";
}

# ------------------------------------------------------------ a name that is no report here

#| A report taken names a digest that is not one, or is not here.
sub the-report-names-no-digest($report, $named, $why --> Str) is export {
    "$report names $named: " ~ ($why // 'not a digest');
}

#| What the caller named is neither a report nor a digest here.
sub what-was-named-is-neither($named, $why, $kind --> Str) is export {
    "$named: " ~ ($why // "a $kind, not a report or a digest");
}

#| A step this one waits on has nothing to tell yet.
sub waited-on-and-no-report-yet(Str $step --> Str) is export {
    "$step is waited on and has left no report yet";
}

# ------------------------------------------------------------ why a thing was left out

#| A report the operation's digest covers, left to the digest.
sub left-to-the-digest($digest --> Str) is export { "in the digest $digest" }

#| The operation's own digest, when it would add nothing.
constant EVERY-REPORT-IT-COVERS-IS-TAKEN is export = 'every report it covers is taken itself';

#| There was no room: the budget, and the reason it was wanted.
sub over-the-budget(Int $budget, $wanted-because --> Str) is export {
    "over the budget of $budget tokens; " ~ $wanted-because;
}

#| How the reason begins when a newer report superseded this one.  The
#| dossier tells such reports apart from those short of room by these
#| words (lib/Do321/Operations/Dossier.rakumod), so they are said once.
constant SUPERSEDED-BY is export = 'superseded by';

#| A report a newer one superseded, and which.
sub superseded-by-the-reports(@addresses --> Str) is export {
    SUPERSEDED-BY ~ ' ' ~ @addresses.join(', ');
}

# ------------------------------------------------------------ what comes next

#| A step that waits on this one, by its objective.
sub a-step-that-waits-on-this($objective --> Str) is export { "$objective (waits on this step)" }

#| Why a question is among what comes next.
constant LEFT-OPEN-BY-A-REPORT-TAKEN is export = 'left open by a report taken';

#| Something a report taken said comes next.
sub said-to-come-next($what --> Str) is export { "said to come next: $what" }

#| Why it is among what comes next.
constant NAMED-NEXT-BY-A-REPORT-TAKEN is export = 'named next by a report taken';

# ------------------------------------------------------------ a dossier that cannot be given

#| A dossier was asked of an operation or a report.
sub a-dossier-is-a-steps($address, $kind --> Str) is export {
    "$address is a $kind; a dossier is a step's";
}

#| What must be told is more than the budget: said, never silent.
sub the-must-haves-are-over-the-budget($tokens, Int $budget --> Str) is export {
    "what it must have is $tokens tokens (an estimate), over the budget of $budget; "
        ~ "each such item is at its shortest";
}

#| What must be told is more than any action could hold: refused.
sub more-than-an-action-can-hold($tokens, $ceiling-factor, Int $budget --> Str) is export {
    "what this step must have is $tokens tokens (an estimate), past $ceiling-factor times the budget "
        ~ "of $budget: name fewer reports, or sweep the operations it waits on, and ask again";
}

# ------------------------------------------------------------ the core of a dossier

#| How the project's IZ4 is told: it is only named in the dossier.
constant WHOLE-BY-THE-RUNTIME-ON-EVERY-RUN is export = 'whole, by the runtime, on every run';
