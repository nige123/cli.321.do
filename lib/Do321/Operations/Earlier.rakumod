# Copyright Nige Ltd. Author: Nigel Hamilton.
#| The store an earlier 321 kept, carried over to today's words.
#|
#| Before decision 0009 an operation was a track and a report a trail:
#| .321/tracks/NAME/track.json, steps/N/trails/, addresses that began
#| local/track/.  This is the only code that reads that form, and it reads
#| it once, to carry it over.  What a report says is left word for word,
#| and nothing kept by its digest is touched.
unit module Do321::Operations::Earlier;

use Do321::JSON;
use Do321::Run::Dir;

my constant TODAYS-KEY      = %(
    track         => 'operation',
    trail         => 'report',
    trails        => 'reports',
    handoff       => 'dossier',
    handoffDigest => 'dossierDigest',
);
my constant TODAYS-SCHEMA   = %( 'track.v1' => 'operation.v1', 'trail.v1' => 'report.v1' );
my constant EARLIER-ADDRESS = 'local/track/';
my constant TODAYS-ADDRESS  = 'local/operation/';

#| A schema name or an address as it is written today; any other words as they are.
my sub todays-word(Str $word --> Str) {
    return TODAYS-SCHEMA{$word} if TODAYS-SCHEMA{$word}:exists;
    return TODAYS-ADDRESS ~ $word.substr(EARLIER-ADDRESS.chars) if $word.starts-with(EARLIER-ADDRESS);
    $word;
}

#| A document in today's words: its keys, its schema name and each address in it.
#| A work system's own reference ({ kind => 'track', id => ... }) is a value, and stays.
my sub in-todays-words($part) {
    given $part {
        when Associative { %( $part.map({ (TODAYS-KEY{.key} // .key) => in-todays-words(.value) }) ) }
        when Positional  { [ $part.map({ in-todays-words($_) }) ] }
        when Str         { todays-word($part) }
        default          { $part }
    }
}

my sub rewrite-in-todays-words(IO::Path $file) {
    my $document = try parse-json($file.slurp);
    return unless $document ~~ Associative;          # not a record of ours: left as it is
    write-atomic($file, encode-json-pretty(in-todays-words($document)) ~ "\n");
}

my sub rename-if-there(IO::Path $from, IO::Path $to) {
    $from.rename($to) if $from.e and not $to.e;
}

#| track.json becomes operation.json, and each step's trails its reports.
my sub take-todays-names(IO::Path $store) {
    for $store.dir.grep(*.d) -> $operation {
        rename-if-there($operation.add('track.json'), $operation.add('operation.json'));
        next unless $operation.add('steps').d;
        rename-if-there(.add('trails'), .add('reports')) for $operation.add('steps').dir.grep(*.d);
    }
}

my sub files-under(IO::Path $top --> List) {
    my @to-visit = $top;
    my @files;
    while @to-visit {
        for @to-visit.shift.dir -> $entry { ($entry.d ?? @to-visit !! @files).push($entry) }
    }
    @files.List;
}

#| Does this directory hold what an earlier 321 kept?  One operation in
#| either name is enough; a directory we do not recognise is left alone.
my sub holds-an-earlier-store(IO::Path $store --> Bool) {
    so $store.dir.grep(*.d).first({ .add('track.json').e || .add('operation.json').e });
}

#| Carry an earlier store over, once.  True when one was carried.
#|
#| Safe to interrupt: every step can be done again, and the directory
#| takes its new name last, so by name a store is the earlier one or
#| today's and never half of each.  Where both are here, neither is
#| touched: that is a person's to settle, and `321 reports check` says so.
sub carry-earlier-store-over(Str $place --> Bool) is export {
    my $kept    = $place.IO.add('.321');
    my $earlier = $kept.add('tracks');
    my $todays  = $kept.add('operations');
    return False unless $earlier.d;
    return False if $todays.e;
    return False unless holds-an-earlier-store($earlier);

    take-todays-names($earlier);
    rewrite-in-todays-words($_) for files-under($earlier);
    rewrite-in-todays-words($kept.add('work-links.json')) if $kept.add('work-links.json').e;
    $earlier.rename($todays);
    True;
}
