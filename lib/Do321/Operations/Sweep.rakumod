unit module Do321::Operations::Sweep;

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
constant SHOWN = %(
    decisions      => 8,
    findings       => 8,
    open           => 6,
    contradictions => 5,
    steps          => 6,
);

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

#| How an operation's reports stand to each other: which were superseded,
#| which contradicted, and each contradiction in the reports' own words.
my class Standing {
    has %.superseded-by;      # report id => the addresses of the reports that supersede it
    has %.contradicted-by;    # report id => the addresses of the reports that contradict it
    has @.contradictions;

    method of(@reports, %by-id --> Standing) {
        my $standing = self.new;
        for @reports -> %o {
            $standing.note-link(%o, $_, %by-id) for @(%o<links> // []);
        }
        $standing;
    }
    method note-link(%o, %l, %by-id) {
        %!superseded-by{%l<to>}.push(%o<address>) if %l<rel> eq 'supersedes';
        return unless %l<rel> eq 'contradicts';
        %!contradicted-by{%l<to>}.push(%o<address>);
        my %b = %by-id{%l<to>} // %( address => %l<address>, headline => '(not here)' );
        @!contradictions.push(%(
            report      => %o<address>,
            says        => %o<headline>,
            contradicts => %b<address>,
            said        => %b<headline>,
        ));
    }
}

#| One item per thing said, with every report that said it, newest first.
#| Each pair is (text, the report it is from, what else is known of it).
my sub said-once(@pairs --> Array) {
    my (%seen, @out);
    for @pairs -> ($text, $from, %extra) {
        my $k = key($text) ~ (%extra<basis> ?? "\t%extra<basis>" !! '');
        next if said-before(@out, %seen, $k, $from);
        %seen{$k} = @out.elems;
        @out.push(%( :$text, from => [$from], |%extra ));
    }
    @out;
}

#| Whether this was said before.  Where it was, the report it is from
#| joins those that said it.
my sub said-before(@out, %seen, Str $k, $from --> Bool) {
    return False unless %seen{$k}:exists;
    my $item = @out[%seen{$k}];
    $item<from>.push($from) unless $from eq any($item<from>);
    True;
}

#| A decision whose report was contradicted since is said to be, beside it.
my sub decisions-said(@live, %contradicted-by --> Array) {
    said-once(@live.map(-> %o {
        |%o<decisions>.map({ ($_, %o<address>, contested(%o, %contradicted-by)) })
    }));
}

#| What else is known of a decision: who contradicted its report since.
my sub contested(%o, %contradicted-by --> Hash) {
    %contradicted-by{%o<id>} ?? %( contested => %contradicted-by{%o<id>}.Array ) !! %();
}

#| What was found, the best-founded first.
my sub findings-said(@live --> Array) {
    said-once(@live.map(-> %o {
        |%o<findings>.map({ (.<text>, %o<address>, what-is-known-of($_)) })
    })).sort({ BASES.first(* eq .<basis>, :k) // 9 }).Array;
}

#| What else is known of a finding: its basis, and its evidence where it
#| has some.
my sub what-is-known-of($finding --> Hash) {
    %(
        basis => $finding<basis>,
        |($finding<evidence> ?? (evidence => $finding<evidence>.Array) !! ()),
    );
}

#| A plain list the reports keep (what is unresolved, a lesson suggested), said once.
my sub listed(@live, Str $list --> Array) {
    said-once(@live.map(-> %o { |%o{$list}.map({ ($_, %o<address>, %()) }) }));
}

#| Where each step stands: its latest report.  A step with no report is left out.
my sub step-states(Str $place, Str $name, @steps --> Array) {
    my @states;
    for @steps -> %s {
        my @ts = reports($place, $name, %s<n>.Int);
        next unless @ts;
        my %l = @ts.tail;
        @states.push(%(
            step      => %s<address>,
            objective => %s<objective>,
            status    => %l<status>,
            headline  => %l<headline>,
            latest    => %l<address>,
            reports   => @ts.elems,
        ));
    }
    @states;
}

my sub superseded-reports(@reports, %superseded-by --> Array) {
    @reports.grep({ %superseded-by{.<id>} }).map({ %(
        report    => .<address>,
        headline  => .<headline>,
        by        => %superseded-by{.<id>}.List,
        decisions => .<decisions>,
    ) }).Array;
}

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
    if %last && %last<coversDigest> eq $covers-digest {
        my $why = "{digest-address($name, %last<seq>.Int)} already covers all {@ids.elems}";
        return %( unchanged => True, :$why, digest => %last );
    }

    my %said = what-the-reports-say($place, $name, @steps, @reports);
    my $headline = "%t<name>: {many(@reports.elems, 'report')} over {many(%said<steps>.elems, 'step')}: "
        ~ "{many(%said<decisions>.elems, 'decision')}, {%said<open>.elems} open, "
        ~ "{many(%said<contradictions>.elems, 'contradiction')}";
    my %in =
        schema        => SCHEMA-DIGEST,
        operation     => %t<id>,
        operationName => $name,
        by            => %( kind => 'runtime', name => '321 sweep' ),
        :$headline,
        covers        => @ids,
        coversDigest  => $covers-digest,
        coversCount   => @ids.elems,
        span          => %( from => @reports.map(*<recorded>).min, to => @reports.map(*<recorded>).max ),
        |%said,
        note          => 'Made by 321 from what the reports say: each item is the word of the reports it names, '
                       ~ 'not a finding of its own. '
                       ~ 'Suggested lessons are suggestions; only a person makes one a lesson.',
        |(%last ?? (replaces => %( id => %last<id>, address => %last<address> )) !! ());
    publish-digest($place, $name, %in);
}

#| What an operation's reports say, consolidated: where each step stands,
#| what was decided, found and left open, what contradicts what, what was
#| superseded, and the lessons suggested.  A superseded report's word is
#| kept apart from the live ones.
my sub what-the-reports-say(Str $place, Str $name, @steps, @reports --> Hash) {
    my %by-id = all-reports($place).map({ .<id> => $_ });
    my $standing = Standing.of(@reports, %by-id);
    my %superseded-by = $standing.superseded-by;
    my @contradictions = $standing.contradictions;
    my @live = @reports.sort(*<recorded>).reverse.grep({ !%superseded-by{.<id>} });
    %(
        steps          => step-states($place, $name, @steps),
        decisions      => decisions-said(@live, $standing.contradicted-by),
        findings       => findings-said(@live),
        open           => listed(@live, 'unresolved'),
        :@contradictions,
        superseded     => superseded-reports(@reports, %superseded-by),
        suggested      => listed(@live, 'suggestedLessons'),
    );
}

my sub many(Int $n, Str $w --> Str) { "$n $w" ~ ($n == 1 ?? '' !! 's') }

my sub publish-digest(Str $place, Str $name, %in --> Hash) {
    my $d = digests-dir($place, $name);
    $d.mkdir;
    my $n = (digests($place, $name).map(*<seq>.Int).max max 0) + 1;
    loop {
        my %doc = %(
            |%in,
            id       => new-ulid(),
            seq      => $n,
            address  => digest-address($name, $n),
            recorded => stamp(),
        );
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

#| How each kind of item reads in a digest's summary, every one with the
#| reports it came from.
my sub decided-words($item --> Str) {
    my $since = $item<contested> ?? "(contradicted since by {$item<contested>.map(&short).join(', ')}) " !! '';
    $since ~ "$item<text> ({$item<from>.map(&short).join(', ')})";
}
my sub found-words($item --> Str) { "$item<text> ($item<basis>, {$item<from>.map(&short).head(2).join(', ')})" }
my sub open-words($item --> Str) { "$item<text> ({short($item<from>[0])})" }
my sub contradicted-words($item --> Str) { "{short($item<report>)} contradicts {short($item<contradicts>)}" }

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
    @bits.push('Decided: ' ~ cut('decisions', %d<decisions>, &decided-words)) if %d<decisions>;
    @bits.push('Found: ' ~ cut('findings', %d<findings>, &found-words)) if %d<findings>;
    @bits.push('Open: ' ~ cut('open', %d<open>, &open-words)) if %d<open>;
    @bits.push('Contradicted: ' ~ cut('contradictions', %d<contradictions>, &contradicted-words)) if %d<contradictions>;
    @bits.push("Superseded: {%d<superseded>.elems} reports, at $at#superseded") if %d<superseded>;
    @bits.push("Suggested lessons (not adopted): {%d<suggested>.elems}, at $at#suggested") if %d<suggested>;
    ($s, |@bits).join('. ').subst(/\s+/, ' ', :g) ~ " [runtime's digest of the reports' words]";
}

#| A digest whole, every item with the reports it came from: what a run
#| that must judge the digest itself (n1on's review) is told.
sub digest-full(%d --> Str) is export {
    my @l = "%d<headline> (covers {%d<coversCount>} reports to {%d<span><to>}) "
          ~ "[runtime's digest of the reports' words]";
    my sub from(@f) { @f.map(&short).join(', ') }
    @l.push("Step {short(.<step>)} {.<status>}: {.<headline>}") for @(%d<steps> // []);
    for @(%d<decisions> // []) {
        @l.push(.<contested>
            ?? "Decided, and contradicted since by {from(.<contested>)}: $_<text> ({from(.<from>)})"
            !! "Decided: $_<text> ({from(.<from>)})");
    }
    for @(%d<findings> // []) -> %f {
        my $ev = %f<evidence> ?? ': ' ~ %f<evidence>.join(', ') !! '';
        @l.push("Found (%f<basis>$ev): %f<text> ({from(%f<from>)})");
    }
    @l.push("Open: $_<text> ({from(.<from>)})") for @(%d<open> // []);
    for @(%d<contradictions> // []) {
        @l.push("Contradiction: {short(.<report>)} ({.<says>}) contradicts {short(.<contradicts>)} ({.<said>})");
    }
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
        @found.append(digest-problems($place, %t<name>, %ids));
    }
    @found.List;
}

#| What is wrong among one operation's digests: a write left half done, a
#| file that is not a digest, one not where its address says, or one that
#| covers reports no longer here.  A half-done write is said, then passed
#| over with anything else that is not a digest.
my sub digest-problems(Str $place, $name, %ids --> List) {
    my $d = digests-dir($place, $name);
    return () unless $d.d;
    my @found;
    for $d.dir -> $f {
        @found.push("a write was left half done: {$f.relative($place)}") if $f.basename.starts-with('.tmp-');
        next unless $f.basename ~~ /^ \d ** 6 '.json' $/;
        my %g = (try parse-json($f.slurp)) // do { @found.push("not a digest: {$f.relative($place)}"); next };
        my $want = digest-address($name, $f.basename.substr(0, 6).Int);
        @found.push("{$f.relative($place)} says it is %g<address>") if %g<address> ne $want;
        my @gone = @(%g<covers> // []).grep({ !%ids{$_} });
        @found.push("$want covers {many(@gone.elems, 'report')} no longer here") if @gone;
    }
    @found.List;
}
