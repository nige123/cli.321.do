# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Reading;

use Do321::JSON;
use Do321::Operations::Store;
use Do321::Operations::Objects;

#| Reading what the reports say: one part of one report, the reports
#| about some words, and how a report stands to the others.

#| One part of a report, as little as was asked for.  The digest is the
#| structured part without the prose; the dossier is the resolved text.
sub report-part(Str $place, %t, Str $part) is export {
    given $part {
        when 'headline' { %t<headline> }
        when 'summary'  { %t<summary> ne '' ?? %t<summary> !! %t<headline> }
        when 'digest'   { %( %t<findings decisions unresolved affects next links>:p.grep(*.value) ) }
        when 'dossier'  { my $b = get-object($place, %t<dossier> // Str); $b.defined ?? $b.decode !! Nil }
        when 'manifest' {
            my $b = get-object($place, %t<manifest> // Str);
            $b.defined ?? ((try parse-json($b.decode)) // Nil) !! Nil;
        }
        when 'receipt'  { %t<run> // Nil }
        default         { %t{$part} }
    }
}

#| Reports that say something about these words, most mentions first.  A
#| plain scan: a report says what it is about in its own words.
sub find-reports(Str $place, Str $text, Int :$limit = 20 --> List) is export {
    my @words = $text.lc.words.grep(*.chars > 1);
    return () unless @words;
    all-reports($place).map(-> %t {
        my $hay = (%t<headline>, %t<summary>, |%t<findings>.map(*<text>),
                   |%t<decisions>, |%t<unresolved>, |%t<affects>).join("\n").lc;
        my $hits = [+] @words.map({ +$hay.indices($_) });
        @words.map({ $hay.contains($_) }).all ?? %( report => %t, :$hits ) !! Empty;
    }).sort({ -.<hits>, .<report><recorded> }).head($limit).map(*<report>).List;
}

#| How a report stands to the others: what it points at, and what points
#| at it, with the relation.  Either way the link was written by the
#| newer report.
sub related(Str $place, %t --> List) is export {
    my @all = all-reports($place);
    my %by-id = @all.map({ .<id> => $_ });
    my @out;
    for @(%t<links> // []) -> %l {
        # a link to a report that is no longer here still says where it pointed
        my $report = %by-id{%l<to>} // %(
            id      => %l<to>,
            address => %l<address>,
            missing => True,
        );
        @out.push(%( way => 'to', rel => %l<rel>, report => $report ));
    }
    for @all -> %o {
        my @links-to-it = @(%o<links> // []).grep({ .<to> eq %t<id> });
        @out.push(%( way => 'from', rel => .<rel>, report => %o )) for @links-to-it;
    }
    @out.List;
}
