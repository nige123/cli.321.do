# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a sweep says, where saying it takes a choice: one of several sentences,
# a count, or a mark that depends on the terminal.  Each routine is named for
# the moment it is said and asks the dictionary for its pieces by key.  The
# words themselves, with every sentence that needs no choosing, are in
# lib/Do321/Words/EN/Operations.rakumod.  lib/Do321/Operations/Sweep.rakumod
# decides when each is said.
#
# A digest is the runtime's word about the reports' words, and a run reads it
# as part of what it is told: every line here names the reports it came from,
# and says so in the same way each time.
unit module Do321::Operations::Sweep::Words;

use Do321::Operations;
use Do321::Words;

#| The reports an item came from, as a person says their addresses.
my sub the-reports(@addresses --> Str) { @addresses.map(&short-address).join(', ') }

# ------------------------------------------------------------ the digest as it is kept

#| The digest's headline: how much it consolidates, in one line.
sub what-the-sweep-consolidated($operation, Int :$reports, Int :$steps, Int :$decisions, Int :$open,
                                Int :$contradictions --> Str) is export {
    phrase('operations.sweep.what-the-sweep-consolidated', :$operation, :$open,
        reports        => phrase('operations.sweep.what-the-sweep-consolidated.reports', n => $reports),
        steps          => phrase('operations.sweep.what-the-sweep-consolidated.steps', n => $steps),
        decisions      => phrase('operations.sweep.what-the-sweep-consolidated.decisions', n => $decisions),
        contradictions => phrase('operations.sweep.what-the-sweep-consolidated.contradictions', n => $contradictions));
}

# ------------------------------------------------------------ the digest in short, as a run is told it

#| How it opens at every level: the headline, and how far it reaches.
sub what-the-digest-covers(%digest --> Str) is export {
    phrase('operations.sweep.what-the-digest-covers', headline => %digest<headline>,
        covers => %digest<coversCount>, to => %digest<span><to>);
}

#| One item of each list, with the reports it came from.
sub decided-words($item --> Str) is export {
    return phrase('operations.sweep.decided-words', text => $item<text>, from => the-reports($item<from>))
        unless $item<contested>;
    phrase('operations.sweep.decided-words.contested', contested => the-reports($item<contested>),
        text => $item<text>, from => the-reports($item<from>));
}
sub found-words($item --> Str) is export {
    phrase('operations.sweep.found-words', text => $item<text>, basis => $item<basis>,
        from => $item<from>.map(&short-address).head(2).join(', '));
}
sub open-words($item --> Str) is export {
    phrase('operations.sweep.open-words', text => $item<text>, from => short-address($item<from>[0]));
}
sub contradicted-words($item --> Str) is export {
    phrase('operations.sweep.contradicted-words', report => short-address($item<report>),
        contradicts => short-address($item<contradicts>));
}

# ------------------------------------------------------------ the digest whole, a line an item

#| Where one step stands, by its latest report.
sub where-the-step-stands($step --> Str) is export {
    phrase('operations.sweep.where-the-step-stands', step => short-address($step<step>),
        status => $step<status>, headline => $step<headline>);
}

#| A decision, and who contradicted its report since where anyone did.
sub the-decision-in-full($item --> Str) is export {
    my $from = the-reports($item<from>);
    return phrase('operations.sweep.the-decision-in-full', text => $item<text>, :$from) unless $item<contested>;
    phrase('operations.sweep.the-decision-in-full.contested', contested => the-reports($item<contested>),
        text => $item<text>, :$from);
}

#| A finding with its basis, and its evidence where it has some.
sub the-finding-in-full(%finding --> Str) is export {
    return phrase('operations.sweep.the-finding-in-full', basis => %finding<basis>, text => %finding<text>,
        from => the-reports(%finding<from>)) unless %finding<evidence>;
    phrase('operations.sweep.the-finding-in-full.with-evidence', basis => %finding<basis>,
        evidence => %finding<evidence>.join(', '), text => %finding<text>, from => the-reports(%finding<from>));
}

#| A question a report left open.
sub the-question-in-full($item --> Str) is export {
    phrase('operations.sweep.the-question-in-full', text => $item<text>, from => the-reports($item<from>));
}

#| A contradiction, both sides in their own headlines.
sub the-contradiction-in-full($item --> Str) is export {
    phrase('operations.sweep.the-contradiction-in-full', report => short-address($item<report>),
        says => $item<says>, contradicts => short-address($item<contradicts>), said => $item<said>);
}

#| A report a later one superseded, and by which.
sub the-superseded-in-full($item --> Str) is export {
    phrase('operations.sweep.the-superseded-in-full', report => short-address($item<report>),
        headline => $item<headline>, by => the-reports($item<by>));
}

#| A lesson an agent suggested: a suggestion still.
sub the-suggestion-in-full($item --> Str) is export {
    phrase('operations.sweep.the-suggestion-in-full', text => $item<text>, from => the-reports($item<from>));
}
