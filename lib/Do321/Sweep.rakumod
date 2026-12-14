unit module Do321::Sweep;

use Data::Native;
use Do321::JSON;
use Do321::Protocol;
use Do321::Operations;

#| Sweep: an operation's understanding, consolidated, so a run can take in
#| what a thousand actions left without reading a thousand reports.
#|
#| A digest is a new record beside the reports, never a change to one:
#|
#|   operations/NAME/digests/000003.json   local/operation/NAME/digest/3
#|
#| It is made without a model, from what the reports say and how they are
#| linked, and it is the runtime's word about their words:
#|
#|   steps          where each step stands, by its latest report
#|   decisions      every decision, once, with the reports that made it;
#|                  one a superseded report made is kept apart
#|   findings       every finding, once, by basis: evidence before claims
#|                  before hypotheses, never one passed off as another
#|   open           what any report left open, unless it was superseded:
#|                  a question is never dropped because a later report
#|                  did not repeat it
#|   contradictions each `contradicts` link, both sides named
#|   superseded     each report a later one superseded, and by which
#|   suggested      lessons agents suggested: suggestions, never lessons;
#|                  only a person makes a lesson (docs/compounding-value.md)
#|
#| Every item names the reports it came from, so the evidence is one
#| address away.  A digest covers the reports that were there when it was
#| made, by id; a sweep that would cover the same ones makes nothing, so
#| sweeping again costs nothing and repeats nothing.  A new digest links
#| to the one it replaces, which stays.  Judgement (which findings are
#| the same thing said twice, which contradict without saying so) is an
#| agent's, on a step of its own, and is its word on its own report.

constant SCHEMA-DIGEST is export = 'digest.v1';
#| How much of each list a run is told at the summary level; the rest is
#| one address away, and the text says where.
constant SHOWN = %( decisions => 8, findings => 8, open => 6, contradictions => 5, steps => 6 );

my sub stamp(--> Str) { DateTime.now.utc.Str.subst(/\.\d+/, '') }
my sub key(Str $s --> Str) { $s.lc.subst(/<[\W_]>+/, ' ', :g).trim }
my sub short(Str $a --> Str) { $a.subst(/^ 'local/operation/' /, '') }

sub digests-dir(Str $place, Str $name --> IO::Path) is export { operations-dir($place).add($name).add('digests') }
sub digest-address(Str $name, Int $n --> Str) is export { "local/operation/$name/digest/$n" }

sub digests(Str $place, Str $name --> List) is export {
    my $d = digests-dir($place, $name);
    return () unless $d.d;
    $d.dir(test => /^ \d ** 6 '.json' $/).sort.map({ (try parse-json(.slurp)) // Empty }).grep(Associative).List;
}

sub digest(Str $place, Str $name, Int $n) is export {
    my $f = digests-dir($place, $name).add(sprintf('%06d.json', $n));
    $f.e ?? ((try parse-json($f.slurp)) // Nil) !! Nil;
}

sub latest-digest(Str $place, Str $name) is export { digests($place, $name).tail // Nil }

#| Consolidate one operation.  Returns the digest made, or why none was:
#| `unchanged` when the latest digest already covers every report.
sub sweep-operation(Str $place, Str $name --> Hash) is export {
    my %t = operation($place, $name) // return %( error => "there is no operation called '$name' here" );
    my @steps = steps($place, $name);
    my @reports = @steps.map({ |reports($place, $name, .<n>.Int) });
    return %( unchanged => True, why => 'it has no reports yet' ) unless @reports;
    my @ids = @reports.map(*<id>).sort;
    my $covers-digest = 'sha256:' ~ sha256-hex(@ids.join("\n").encode);
    my %last = latest-digest($place, $name) // %();
    return %( unchanged => True, why => "{digest-address($name, %last<seq>.Int)} already covers all {@ids.elems}", digest => %last )
        if %last && %last<coversDigest> eq $covers-digest;

    my %by-id = all-reports($place).map({ .<id> => $_ });
    my (%superseded-by, @contradictions, %contradicted-by);
    for @reports -> %o {
        for @(%o<links> // []) -> %l {
            %superseded-by{%l<to>}.push(%o<address>) if %l<rel> eq 'supersedes';
            if %l<rel> eq 'contradicts' {
                %contradicted-by{%l<to>}.push(%o<address>);
                my %b = %by-id{%l<to>} // %( address => %l<address>, headline => '(not here)' );
                @contradictions.push(%( report => %o<address>, says => %o<headline>, contradicts => %b<address>, said => %b<headline> ));
            }
        }
    }
    # one item per thing said, with every report that said it, newest first
    my sub gather(@pairs --> Array) {
        my (%seen, @out);
        for @pairs -> ($text, $from, %extra) {
            my $k = key($text) ~ (%extra<basis> ?? "\t%extra<basis>" !! '');
            if %seen{$k}:exists { @out[%seen{$k}]<from>.push($from) unless $from eq any(@out[%seen{$k}]<from>); next }
            %seen{$k} = @out.elems;
            @out.push(%( :$text, from => [$from], |%extra ));
        }
        @out;
    }
    my @newest = @reports.sort(*<recorded>).reverse;
    my @live = @newest.grep({ !%superseded-by{.<id>} });
    # a decision whose report was contradicted since is said to be, beside it
    my @decisions = gather(@live.map(-> %o { |%o<decisions>.map({ ($_, %o<address>, (%contradicted-by{%o<id>} ?? %( contested => %contradicted-by{%o<id>}.Array ) !! %())) }) }));
    my @findings = gather(@live.map(-> %o { |%o<findings>.map({ (.<text>, %o<address>, %( basis => .<basis>, |(.<evidence> ?? (evidence => .<evidence>.Array) !! ()) )) }) }))
        .sort({ BASES.first(* eq .<basis>, :k) // 9 }).Array;
    my @step-states;
    my @open;
    for @steps -> %s {
        my @ts = reports($place, $name, %s<n>.Int);
        next unless @ts;
        my %l = @ts.tail;
        @step-states.push(%( step => %s<address>, objective => %s<objective>, status => %l<status>, headline => %l<headline>, latest => %l<address>, reports => @ts.elems ));
    }
    @open = gather(@live.map(-> %o { |%o<unresolved>.map({ ($_, %o<address>, %()) }) }));
    my @superseded = @reports.grep({ %superseded-by{.<id>} }).map({ %( report => .<address>, headline => .<headline>, by => %superseded-by{.<id>}.List,
        decisions => .<decisions> ) }).Array;
    my @suggested = gather(@live.map(-> %o { |%o<suggestedLessons>.map({ ($_, %o<address>, %()) }) }));

    my $headline = "%t<name>: {many(@reports.elems, 'report')} over {many(@step-states.elems, 'step')}: "
        ~ "{many(@decisions.elems, 'decision')}, {@open.elems} open, {many(@contradictions.elems, 'contradiction')}";
    my %in = schema => SCHEMA-DIGEST, operation => %t<id>, operationName => $name,
        by => %( kind => 'runtime', name => '321 sweep' ),
        :$headline, covers => @ids, coversDigest => $covers-digest, coversCount => @ids.elems,
        span => %( from => @reports.map(*<recorded>).min, to => @reports.map(*<recorded>).max ),
        steps => @step-states, decisions => @decisions, findings => @findings, open => @open,
        :@contradictions, :@superseded, suggested => @suggested,
        note => 'Made by 321 from what the reports say: each item is the word of the reports it names, not a finding of its own. '
              ~ 'Suggested lessons are suggestions; only a person makes one a lesson.',
        |(%last ?? (replaces => %( id => %last<id>, address => %last<address> )) !! ());
    publish-digest($place, $name, %in);
}

my sub many(Int $n, Str $w --> Str) { "$n $w" ~ ($n == 1 ?? '' !! 's') }

my sub publish-digest(Str $place, Str $name, %in --> Hash) {
    my $d = digests-dir($place, $name);
    $d.mkdir;
    my $n = (digests($place, $name).map(*<seq>.Int).max max 0) + 1;
    loop {
        my %doc = %( |%in, id => new-ulid(), seq => $n, address => digest-address($name, $n), recorded => stamp() );
        my $f = $d.add(sprintf('%06d.json', $n));
        my $tmp = $d.add('.tmp-' ~ new-ulid());
        $tmp.spurt(encode-json-pretty(%doc) ~ "\n");
        my $ok = so try { $tmp.link($f.Str); True };
        $tmp.unlink;
        return %doc if $ok;
        $n++;
    }
}

#| Sweep every operation here, or one.  Returns one result per operation.
sub sweep(Str $place, Str :$operation = '' --> List) is export {
    my @names = $operation ne '' ?? ($operation,) !! operations($place).map(*<name>);
    @names.map(-> $n { %( operation => $n, |sweep-operation($place, $n) ) }).List;
}

#| A digest as a run reads it.  At the summary level each list is cut to
#| a few, newest first, and says how many more there are and where.
sub digest-text(%d, Str $level = 'summary' --> Str) is export {
    return digest-full(%d) if $level eq 'full';
    my $s = "%d<headline> (covers {%d<coversCount>} reports to {%d<span><to>})";
    return "$s [runtime's digest of the reports' words]" if $level eq 'headline';
    my $at = short(%d<address>);
    my sub cut(Str $part, @items, &say --> Str) {
        return '' unless @items;
        my $k = SHOWN{$part} // 6;
        my $more = @items > $k ?? "; {@items - $k} more at $at#$part" !! '';
        @items.head($k).map(&say).join('; ') ~ $more;
    }
    my @bits;
    @bits.push('Decided: ' ~ cut('decisions', %d<decisions>, { (.<contested> ?? "(contradicted since by {.<contested>.map(&short).join(', ')}) " !! '') ~ "$_<text> ({.<from>.map(&short).join(', ')})" })) if %d<decisions>;
    @bits.push('Found: ' ~ cut('findings', %d<findings>, { "$_<text> ($_<basis>, {.<from>.map(&short).head(2).join(', ')})" })) if %d<findings>;
    @bits.push('Open: ' ~ cut('open', %d<open>, { "$_<text> ({short(.<from>[0])})" })) if %d<open>;
    @bits.push('Contradicted: ' ~ cut('contradictions', %d<contradictions>, { "{short(.<report>)} contradicts {short(.<contradicts>)}" })) if %d<contradictions>;
    @bits.push("Superseded: {%d<superseded>.elems} reports, at $at#superseded") if %d<superseded>;
    @bits.push("Suggested lessons (not adopted): {%d<suggested>.elems}, at $at#suggested") if %d<suggested>;
    ($s, |@bits).join('. ').subst(/\s+/, ' ', :g) ~ " [runtime's digest of the reports' words]";
}

#| A digest whole, every item with the reports it came from: what a run
#| that must judge the digest itself (n1on's review) is told.
sub digest-full(%d --> Str) is export {
    my @l = "%d<headline> (covers {%d<coversCount>} reports to {%d<span><to>}) [runtime's digest of the reports' words]";
    my sub from(@f) { @f.map(&short).join(', ') }
    @l.push("Step {short(.<step>)} {.<status>}: {.<headline>}") for @(%d<steps> // []);
    @l.push(.<contested> ?? "Decided, and contradicted since by {from(.<contested>)}: $_<text> ({from(.<from>)})" !! "Decided: $_<text> ({from(.<from>)})") for @(%d<decisions> // []);
    for @(%d<findings> // []) -> %f {
        my $ev = %f<evidence> ?? ': ' ~ %f<evidence>.join(', ') !! '';
        @l.push("Found (%f<basis>$ev): %f<text> ({from(%f<from>)})");
    }
    @l.push("Open: $_<text> ({from(.<from>)})") for @(%d<open> // []);
    @l.push("Contradiction: {short(.<report>)} ({.<says>}) contradicts {short(.<contradicts>)} ({.<said>})") for @(%d<contradictions> // []);
    @l.push("Superseded: {short(.<report>)} ({.<headline>}) by {from(.<by>)}") for @(%d<superseded> // []);
    @l.push("Suggested lesson, not adopted: $_<text> ({from(.<from>)})") for @(%d<suggested> // []);
    @l.join("\n");
}

#| Is every digest here what it says: each where its address says, each
#| report it covers still here.  Reports; changes nothing.
sub check-digests(Str $place --> List) is export {
    my @found;
    my %ids = all-reports($place).map({ .<id> => True });
    for operations($place) -> %t {
        my $d = digests-dir($place, %t<name>);
        next unless $d.d;
        for $d.dir -> $f {
            if $f.basename.starts-with('.tmp-') { @found.push("a write was left half done: {$f.relative($place)}"); next }
            next unless $f.basename ~~ /^ \d ** 6 '.json' $/;
            my %g = (try parse-json($f.slurp)) // do { @found.push("not a digest: {$f.relative($place)}"); next };
            my $want = digest-address(%t<name>, $f.basename.substr(0, 6).Int);
            @found.push("{$f.relative($place)} says it is %g<address>") if %g<address> ne $want;
            my @gone = @(%g<covers> // []).grep({ !%ids{$_} });
            @found.push("$want covers {many(@gone.elems, 'report')} no longer here") if @gone;
        }
    }
    @found.List;
}
