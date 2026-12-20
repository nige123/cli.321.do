# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a sweep says, in its own words: the digest it makes of an operation's
# reports, as a run is told it in short and whole, why it made none, and
# what a look over the digests found.  The sentences live here, apart from
# the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/Operations/Sweep.rakumod decides which one is said,
# when, and how many of each list a run is told.  A sentence with something
# in it is a sub named for the moment it is said; a sentence that never
# changes is a constant.
#
# A digest is the runtime's word about the reports' words, and a run reads
# it as part of what it is told: every line here names the reports it came
# from, and says so in the same way each time.
unit module Do321::Operations::Sweep::Words;

use Do321::Operations;
use Do321::Screen::Look;

#| The reports an item came from, as a person says their addresses.
my sub the-reports(@addresses --> Str) { @addresses.map(&short-address).join(', ') }

# ------------------------------------------------------------ why no digest was made

#| The operation has nothing to consolidate.
constant IT-HAS-NO-REPORTS-YET is export = 'it has no reports yet';

#| The latest digest already covers every report there is.
sub a-digest-already-covers-them(Str $address, Int $reports --> Str) is export {
    "$address already covers all $reports";
}

# ------------------------------------------------------------ the digest as it is kept

#| The digest's headline: how much it consolidates, in one line.
sub what-the-sweep-consolidated($operation, Int :$reports, Int :$steps, Int :$decisions, Int :$open,
                                Int :$contradictions --> Str) is export {
    "$operation: {many-of($reports, 'report')} over {many-of($steps, 'step')}: "
        ~ "{many-of($decisions, 'decision')}, $open open, "
        ~ "{many-of($contradictions, 'contradiction')}";
}

#| Kept on every digest: whose word it is, and that it adopts no lesson.
constant THE-WORD-OF-THE-REPORTS-IT-NAMES is export =
    'Made by 321 from what the reports say: each item is the word of the reports it names, '
        ~ 'not a finding of its own. '
        ~ 'Suggested lessons are suggestions; only a person makes one a lesson.';

#| The headline of a report a contradiction points at that is no longer here.
constant THE-REPORT-IS-NOT-HERE is export = '(not here)';

# ------------------------------------------------------------ the digest in short, as a run is told it

#| How it opens at every level: the headline, and how far it reaches.
sub what-the-digest-covers(%digest --> Str) is export {
    "%digest<headline> (covers {%digest<coversCount>} reports to {%digest<span><to>})";
}

#| How it closes at every level: whose word this is.
sub said-as-the-runtimes-digest(Str $text --> Str) is export {
    "$text [runtime's digest of the reports' words]";
}

#| Each list, cut to a few, under its own word.
sub what-was-decided(Str $decisions --> Str) is export { 'Decided: ' ~ $decisions }
sub what-was-found(Str $findings --> Str) is export { 'Found: ' ~ $findings }
sub what-is-open(Str $questions --> Str) is export { 'Open: ' ~ $questions }
sub what-is-contradicted(Str $contradictions --> Str) is export { 'Contradicted: ' ~ $contradictions }

#| One item of each list, with the reports it came from.
sub decided-words($item --> Str) is export {
    my $since = $item<contested> ?? "(contradicted since by {the-reports($item<contested>)}) " !! '';
    $since ~ "$item<text> ({the-reports($item<from>)})";
}
sub found-words($item --> Str) is export {
    "$item<text> ($item<basis>, {$item<from>.map(&short-address).head(2).join(', ')})";
}
sub open-words($item --> Str) is export { "$item<text> ({short-address($item<from>[0])})" }
sub contradicted-words($item --> Str) is export {
    "{short-address($item<report>)} contradicts {short-address($item<contradicts>)}";
}

#| After a list that was cut: how many more there are, and where.
sub and-more-at(Int $more, Str $digest, Str $part --> Str) is export { "; $more more at $digest#$part" }

#| What is only counted in short, and where the whole of it is.
sub how-many-were-superseded(Int $reports, Str $digest --> Str) is export {
    "Superseded: $reports reports, at $digest#superseded";
}
sub how-many-lessons-were-suggested(Int $lessons, Str $digest --> Str) is export {
    "Suggested lessons (not adopted): $lessons, at $digest#suggested";
}

# ------------------------------------------------------------ the digest whole, a line an item

#| Where one step stands, by its latest report.
sub where-the-step-stands($step --> Str) is export {
    "Step {short-address($step<step>)} {$step<status>}: {$step<headline>}";
}

#| A decision, and who contradicted its report since where anyone did.
sub the-decision-in-full($item --> Str) is export {
    my $from = the-reports($item<from>);
    $item<contested>
        ?? "Decided, and contradicted since by {the-reports($item<contested>)}: $item<text> ($from)"
        !! "Decided: $item<text> ($from)";
}

#| A finding with its basis, and its evidence where it has some.
sub the-finding-in-full(%finding --> Str) is export {
    my $evidence = %finding<evidence> ?? ': ' ~ %finding<evidence>.join(', ') !! '';
    "Found (%finding<basis>$evidence): %finding<text> ({the-reports(%finding<from>)})";
}

#| A question a report left open.
sub the-question-in-full($item --> Str) is export { "Open: $item<text> ({the-reports($item<from>)})" }

#| A contradiction, both sides in their own headlines.
sub the-contradiction-in-full($item --> Str) is export {
    "Contradiction: {short-address($item<report>)} ({$item<says>}) "
        ~ "contradicts {short-address($item<contradicts>)} ({$item<said>})";
}

#| A report a later one superseded, and by which.
sub the-superseded-in-full($item --> Str) is export {
    "Superseded: {short-address($item<report>)} ({$item<headline>}) by {the-reports($item<by>)}";
}

#| A lesson an agent suggested: a suggestion still.
sub the-suggestion-in-full($item --> Str) is export {
    "Suggested lesson, not adopted: $item<text> ({the-reports($item<from>)})";
}

# ------------------------------------------------------------ a look over the digests

#| A file numbered as a digest that does not read as one.
sub not-a-digest-file($file --> Str) is export { "not a digest: $file" }

#| A digest that covers reports which have gone since it was made.
sub it-covers-reports-no-longer-here(Str $address, Int $gone --> Str) is export {
    "$address covers {many-of($gone, 'report')} no longer here";
}
