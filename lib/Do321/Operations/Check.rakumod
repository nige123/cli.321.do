# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Check;

use Do321::Words;
use Do321::Operations::Address;
use Do321::Operations::Folder;
use Do321::Operations::Store;
use Do321::Operations::Objects;

#| Is everything a place keeps as it was written?

#| A look over everything kept here, gathering what it finds.  It keeps
#| the id of every report it read where its address says, so each link
#| can be checked against what is really here.
my class LookOverTheStore {
    has Str $.place;
    has @.found;
    has %!ids;

    #| An earlier store is carried over where it can be
    #| (Do321::Operations::Earlier); one still here was not.
    method look-for-an-earlier-store() {
        return unless $!place.IO.add('.321').add('tracks').d;
        @!found.push(phrase('operations.an-earlier-store-is-still-here'));
    }

    #| Every file among one step's reports.  A write left half done is
    #| said, and then passed over with anything else that is not a report.
    method look-over-step(StepFolder $step) {
        return unless $step.reports-dir.d;
        for $step.reports-dir.dir -> $f {
            @!found.push(phrase('operations.a-write-was-left-half-done', file => $f.relative($!place)))
                if $f.basename.starts-with('.tmp-');
            next unless $f.basename ~~ /^ \d ** 6 '.json' $/;
            my $report = self!report-read-from($f) // next;
            self!look-over-report($report, $f, report-address($step.operation, $step.n, $f.basename.substr(0, 6).Int));
        }
    }

    #| The report a file holds.  Where it holds none, that is said.
    method !report-read-from(IO::Path $f) {
        my $report = document-at($f);
        @!found.push(phrase('operations.not-a-report-file', file => $f.relative($!place))) without $report;
        $report;
    }

    #| One report: where its address says, its dossier and manifest still
    #| hashing to their digests.
    method !look-over-report(%report, IO::Path $f, Str $want) {
        if %report<address> ne $want {
            @!found.push(phrase('operations.the-file-says-it-is-elsewhere',
                file => $f.relative($!place), address => %report<address>));
        }
        @!found.push(phrase('operations.its-dossier-no-longer-matches', address => $want, digest => %report<dossier>))
            if self!no-longer-matches(%report<dossier>);
        @!found.push(phrase('operations.its-manifest-no-longer-matches', address => $want, digest => %report<manifest>))
            if self!no-longer-matches(%report<manifest>);
        %!ids{%report<id>} = $want;
    }

    #| A digest the report names whose bytes are gone, or have changed.
    method !no-longer-matches($digest --> Bool) {
        return False unless $digest;
        not get-object($!place, $digest).defined;
    }

    #| Every link a report wrote points at a report that is here.  Looked
    #| at last, once every report has been seen.
    method look-over-links() {
        self!look-over-links-of($_) for all-reports($!place);
    }

    method !look-over-links-of(%report) {
        for @(%report<links> // []) -> %link {
            next if %!ids{%link<to>}:exists;
            @!found.push(phrase('operations.its-link-points-at-a-report-not-here',
                address => %report<address>, relation => %link<rel>,
                linked-address => %link<address>));
        }
    }
}

#| Is everything here as it was written?  Each report where its address
#| says, each link to a report that is here, each dossier still hashing to
#| its digest, and no write left half done.  Reports; changes nothing.
sub check-operations(Str $place --> List) is export {
    my $look = LookOverTheStore.new(:$place);
    $look.look-for-an-earlier-store;
    my $kept = operations-kept-in($place);
    for $kept.all -> %operation {
        my $folder = $kept.folder-of(%operation<name>);
        $look.look-over-step($folder.step(.<n>)) for $folder.steps;
    }
    $look.look-over-links;
    $look.found.List;
}
