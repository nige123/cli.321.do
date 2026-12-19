unit module Do321::CLI::Command::Reports;

#| `321 reports`: show, record, add, find, related, check and sweep.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Run::Dir;
use Do321::Operations;
use Do321::Operations::Sweep;
use Do321::CLI::Command::Operations::Answer;

sub reports-command($env, Str $place, IO::Path $home, @args, Bool :$json = False, Bool :$brief = False
                    --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! '';
    return $o.fail('reports', "it is show, record, add, find, related, check or sweep, not '$sub'",
        'see what each does', '321 help reports')
        unless $sub eq any(<show record add find related check sweep>);
    return $o.fail('reports', 'a report is kept in a repository, and this directory is in none',
        'work from inside the repository, or name it', "321 --workspace <repo> reports $sub") if $place eq '';
    given $sub {
        when 'show'   { reports-show-cmd($o, $place, @a) }
        when 'record' { record-cmd($o, $place, $home, @a) }
        when 'add'    { add-cmd($o, $place, $env, @a) }
        when 'find'   { find-cmd($o, $place, @a) }
        when 'related' { related-cmd($o, $place, @a) }
        when 'check'  { check-cmd($o, $place) }
        when 'sweep'  { sweep-cmd($o, $place, @a) }
    }
}

#| `321 reports show`: a report, or a digest of reports.
my sub reports-show-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('reports show', 'say which report',
        'for example', '321 reports show paydance/2/1');
    my %r = resolve($place, $where);
    return $o.fail('reports show', %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return show-digest($o, $place, %r) if %r<kind> eq 'digest';
    return $o.fail('reports show', "%r<address> is a %r<kind>, not a report", 'see it', "321 operations show $where")
        unless %r<kind> eq 'report';
    show-report($o, $place, %r);
}

#| Consolidate the reports here into digests: no model, nothing rewritten,
#| and nothing made where nothing is new.
my sub sweep-cmd(Out $o, Str $place, @a --> Int) {
    my $which = @a.shift // '';
    if $which ne '' {
        my %r = resolve($place, $which);
        return $o.fail('reports sweep', %r<error>, 'see the operations here', '321 operations') if %r<error>;
        $which = %r<operation><name>;
    }
    my $t0 = now;
    my @r = sweep($place, :operation($which));
    my $ms = ((now - $t0) * 1000).round;
    if $o.json {
        $o.doc(%(
            schema     => '321-reports-sweep/1',
            ms         => $ms,
            operations => @r.map({ sweep-record($_) }),
        ));
        return 0;
    }
    if $o.brief { $o.say(sweep-brief-line($_)) for @r; return 0 }
    my @made = @r.grep(*<address>);
    $o.say(header('reports sweep', place-name($place)), '');
    for @r -> %x {
        if %x<error> { $o.say("  {glyph('no')} %x<operation>: %x<error>"); next }
        if %x<unchanged> { $o.say("  {glyph('yes')} %x<operation>: nothing new, %x<why>"); next }
        $o.say("  {glyph('yes')} {as-typed(%x<address>)}  %x<headline>");
    }
    $o.say('', row-lines('took', "{$ms} ms, no model").join("\n"), '',
        'a digest is the runtime\'s word about what the reports say; every report stays as written');
    $o.say('', @made ?? next-text('read one', "321 reports show {as-typed(@made[0]<address>)}")
                     !! next-text('see the operations', '321 operations'));
    0;
}

#| One operation the sweep looked at, as a record of the JSON list.
my sub sweep-record(%x --> Hash) {
    %(
        operation => %x<operation>,
        made      => (%x<address> // Nil),
        why       => (%x<why> // Nil),
        error     => (%x<error> // Nil),
    );
}

#| One operation the sweep looked at, as a brief record.
my sub sweep-brief-line(%x) {
    return brief-line('failed', %x<operation>, %x<error>) if %x<error>;
    return brief-line('unchanged', %x<operation>, %x<why>) if %x<unchanged>;
    brief-line('made', %x<address>, %x<coversCount>, %x<headline>);
}

my sub show-digest(Out $o, Str $place, %r --> Int) {
    my %d = %r<digest>;
    return show-a-digest-part($o, %d, %r<part>) if %r<part>;
    if $o.json { $o.doc(%d); return 0 }
    if $o.brief { $o.say(brief-line(%d<address>, %d<coversCount>, %d<headline>)); return 0 }
    my $at = as-typed(%d<address>);
    $o.say(header('reports show', %d<address>), '', "{glyph('yes')} %d<headline>", '');
    $o.say(row-lines('covers', "{many-of(%d<coversCount>, 'report')}, %d<span><from> to %d<span><to>").join("\n"));
    $o.say(row-lines('replaces', as-typed(%d<replaces><address>)).join("\n")) if %d<replaces>;
    # the part of the digest that holds each chunk, for the line that says
    # how to read the rest of a long one
    my %part-of =
        steps       => 'steps',
        decided     => 'decisions',
        found       => 'findings',
        open        => 'open',
        contradicts => 'contradictions',
        superseded  => 'superseded',
        suggests    => 'suggested';
    for digest-chunks(%d) -> ($label, @items) {
        next unless @items;
        $o.say('');
        $o.say(row-lines($label, @items[0]).join("\n"));
        $o.say(row-lines('', $_).join("\n")) for @items[1 .. (5 min @items.end)];
        my $part = %part-of{$label};
        $o.say(row-lines('', "{@items - 6} more: 321 reports show $at#$part").join("\n")) if @items > 6;
    }
    my $evidence = %d<decisions>[0]<from>[0] // %d<findings>[0]<from>[0] // %d<steps>[0]<latest> // %d<address>;
    $o.say('',
        'the runtime\'s word about what the reports say, each item naming its reports; they stay as written', '',
        next-text('see the evidence for an item', "321 reports show {as-typed($evidence)}"));
    0;
}

#| One part of a digest, alone, for the program that asked for just that.
my sub show-a-digest-part(Out $o, %d, $part --> Int) {
    given $part {
        when 'headline' { $o.say(%d<headline>) }
        when 'summary'  { $o.say(digest-text(%d)) }
        when 'covers'   { $o.doc(%( items => %d<covers> )) }
        default         { $o.doc(%( items => %d{$_} // [] )) }
    }
    0;
}

#| What a digest says, in the order it is shown: each label with its items.
my sub digest-chunks(%d --> List) {
    (
        ('steps',       %d<steps>.map({ "{as-typed(.<step>)} {.<status>}: {.<headline>}" })),
        ('decided',     %d<decisions>.map({ "$_<text> ({.<from>.map(&as-typed).join(', ')})" })),
        ('found',       %d<findings>.map({ "$_<text> ($_<basis>; {.<from>.map(&as-typed).join(', ')})" })),
        ('open',        %d<open>.map({ "$_<text> ({as-typed(.<from>[0])})" })),
        ('contradicts', %d<contradictions>.map({ "{as-typed(.<report>)} contradicts {as-typed(.<contradicts>)}" })),
        ('superseded',  %d<superseded>.map({ "{as-typed(.<report>)} by {.<by>.map(&as-typed).join(', ')}" })),
        ('suggests',    %d<suggested>.map({ "$_<text> (a suggestion; a person makes it a lesson)" })),
    );
}

sub show-report(Out $o, Str $place, %r --> Int) is export {
    my %t = %r<report>;
    return show-a-report-part($o, $place, %r) if %r<part>;
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(brief-line(%t<address>, %t<status>, %t<headline>)); return 0 }
    my $who = %t<by><kind> eq 'unstated'
        ?? 'whoever wrote it did not say'
        !! "%t<by><kind>" ~ (%t<by><name> ?? " %t<by><name>" !! '');
    $o.say(header('reports show', %t<address>), '', "{status-glyph(%t<status>)} %t<headline>", '');
    $o.say(row-lines('written by', "$who, %t<recorded>").join("\n"));
    $o.say(row-lines('asked', %t<intention><objective>).join("\n")) if %t<intention> && %t<intention><objective>;
    $o.say(row-lines('run', "%t<run><runId>, receipt {%t<run><receiptDigest>.substr(0, 19)}").join("\n"))
        if %t<run> && %t<run><runId>;
    $o.say('', wrap-at(%t<summary>, 76).map({ "  $_" })) if %t<summary> ne '' && %t<summary> ne %t<headline>;
    my @chunks = ('found',    %t<findings>.map({ "$_<text> ($_<basis>)" })),
                 ('decided',  %t<decisions>),
                 ('open',     %t<unresolved>),
                 ('touches',  %t<affects>),
                 ('next',     %t<next>),
                 ('suggests', %t<suggestedLessons>.map({ "$_ (a suggestion; a person makes it a lesson)" })),
                 ('links',    %t<links>.map({ "$_<rel> $_<address>" }));
    for @chunks -> ($label, @items) {
        next unless @items;
        $o.say('');
        $o.say(row-lines($label, @items[0]).join("\n"));
        $o.say(row-lines('', $_).join("\n")) for @items[1..*];
    }
    $o.say('', 'what a report says is its writer\'s word, kept as written; it grants nothing', '',
        next-text('read one part, as little as you need', "321 reports show {as-typed(%t<address>)}#summary"));
    0;
}

#| One part of a report, alone: a document for a list or a record, and
#| words as they are.
my sub show-a-report-part(Out $o, Str $place, %r --> Int) {
    my %t = %r<report>;
    my $v = report-part($place, %t, %r<part>);
    return $o.fail('reports show', "%r<address> has no %r<part>") without $v;
    if $v ~~ Associative | Positional { $o.doc($v ~~ Associative ?? %$v !! %( items => @$v )) }
    else { $o.w.print($v ~ ($v.ends-with("\n") ?? '' !! "\n")) }
    0;
}

my sub publish(Out $o, Str $place, Str $cmd, Str $step-addr, %in --> Int) {
    my %r = resolve($place, $step-addr);
    return $o.fail($cmd, %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return $o.fail($cmd, "%r<address> is a %r<kind>; a report goes on a step",
        'name the step', "321 $cmd ... --step {as-typed(%r<address>)}/1") unless %r<kind> eq 'step';
    my %t = (try add-report($place, %r<operation><name>, %r<step><n>.Int, %in))
        // return $o.fail($cmd, ~$!.message);
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(%t<address>); return 0 }
    $o.say(header($cmd, %t<address>), '', "{glyph('yes')} Left a report: %t<headline>", '',
        next-text('read it', "321 reports show {as-typed(%t<address>)}"));
    0;
}

my sub step-or-current(Out $o, Str $place, @a --> Str) {
    take-opt(@a, '--step') // do { my %c = current($place); %c<step> ?? "%c<operation>/%c<step>" !! Str };
}

my sub record-cmd(Out $o, Str $place, IO::Path $home, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $name = @a.shift // return $o.fail('reports record', 'say which run',
        'for example', '321 reports record 01M9Q9MQ --step paydance/2');
    return $o.fail('reports record', 'say which step the report goes on',
        'name it', "321 reports record $name --step OPERATION/STEP") without $step;
    my ($r, $err) = find-run($name, $home);
    return $o.fail('reports record', $err, 'see the runs there are', '321 status') without $r;
    my %in = report-from-run($r);
    return $o.fail('reports record', %in<error>, 'see where it is', "321 status $name") if %in<error>;
    publish($o, $place, 'reports record', $step, %in);
}

my sub read-all($in --> Str) {
    my @l;
    while $in.next -> $l { @l.push($l) }
    @l.join("\n");
}

my sub add-cmd(Out $o, Str $place, $env, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $src = @a.shift // return $o.fail('reports add', 'give the report as a JSON file, or - to read it',
        'for example', '321 reports add report.json --step paydance/2');
    return $o.fail('reports add', 'say which step the report goes on',
        'name it', "321 reports add $src --step OPERATION/STEP") without $step;
    return $o.fail('reports add', "no file $src") unless $src eq '-' || $src.IO.f;
    my $text = $src eq '-' ?? read-all($env.stdin) !! $src.IO.slurp;
    my $doc = try parse-json($text);
    my $shape = 'a report is a JSON object: headline, summary, findings, decisions, unresolved, next, links';
    return $o.fail('reports add', $shape) unless $doc ~~ Associative;
    publish($o, $place, 'reports add', $step, %$doc);
}

my sub find-cmd(Out $o, Str $place, @a --> Int) {
    my $words = @a.join(' ');
    return $o.fail('reports find', 'say what to look for', 'for example', '321 reports find duplicate invoice')
        if $words.trim eq '';
    my $t0 = now;
    my @f = find-reports($place, $words);
    my $ms = ((now - $t0) * 1000).round;
    my $rc = @f ?? 0 !! EXIT-FOUND;
    if $o.json {
        $o.doc(%(
            schema  => '321-reports-found/1',
            words   => $words,
            reports => @f.map({ %(
                address  => .<address>,
                status   => .<status>,
                headline => .<headline>,
            ) }),
        ));
        return $rc;
    }
    if $o.brief { $o.say(brief-line(.<address>, .<status>, .<headline>)) for @f; return $rc }
    my $found = @f ?? many-of(@f.elems, 'report') ~ " say \"$words\"" !! "none say \"$words\"";
    $o.say(header('reports find', $found), '');
    $o.say(sprintf("  %s %s  %s", status-glyph(.<status>), as-typed(.<address>), .<headline>)) for @f;
    $o.say('') if @f;
    my $searched = "{many-of(all-reports($place).elems, 'report')} in {place-name($place)}, {$ms}ms";
    $o.say(row-lines('searched', $searched).join("\n"), '');
    $o.say(@f ?? next-text('read the first', "321 reports show {as-typed(@f[0]<address>)}")
              !! next-text('try fewer words', "321 reports find {$words.words[0]}"));
    $rc;
}

my sub related-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('reports related', 'say which report',
        'for example', '321 reports related paydance/1/1');
    my %r = resolve($place, $where);
    return $o.fail('reports related', %r<error>) if %r<error>;
    return $o.fail('reports related', "%r<address> is a %r<kind>, not a report") unless %r<kind> eq 'report';
    my @rel = related($place, %r<report>);
    if $o.json {
        $o.doc(%(
            schema  => '321-reports-related/1',
            report  => %r<address>,
            related => @rel.map({ related-record($_) }),
        ));
        return 0;
    }
    if $o.brief { $o.say(brief-line(.<way>, .<rel>, .<report><address>, .<report><headline> // '')) for @rel; return 0 }
    $o.say(header('reports related', %r<address>), '', "  %r<report><headline>", '');
    unless @rel { $o.say('  no report links to it, and it links to none', ''); return 0 }
    $o.say(related-line($_)) for @rel;
    $o.say('', next-text('read one', "321 reports show {as-typed(@rel[0]<report><address>)}"));
    0;
}

#| One report related to another, as a record of the JSON list.
my sub related-record(%x --> Hash) {
    %(
        way      => %x<way>,
        rel      => %x<rel>,
        address  => %x<report><address>,
        headline => %x<report><headline> // Nil,
        missing  => so %x<report><missing>,
    );
}

#| One report related to another, and which way the link runs.
my sub related-line(%x --> Str) {
    my $a = as-typed(%x<report><address>);
    return "  it %x<rel>  $a  {%x<report><headline> // '(not here)'}" if %x<way> eq 'to';
    "  $a %x<rel> it  %x<report><headline>";
}

my sub check-cmd(Out $o, Str $place --> Int) {
    my @f = |check-operations($place), |check-digests($place);
    my $n = all-reports($place).elems;
    my $rc = @f ?? EXIT-FOUND !! 0;
    if $o.json {
        $o.doc(%(
            schema  => '321-reports-check/1',
            reports => $n,
            found   => @f,
        ));
        return $rc;
    }
    if $o.brief { $o.say(@f ?? "found\t$_" !! ()) for @f; $o.say("intact\t$n") unless @f; return $rc }
    $o.say(header('reports check', place-name($place)), '');
    if @f {
        $o.say("  {glyph('no')} $_") for @f;
        $o.say('', 'nothing was changed: a report is never rewritten, and what to do with these is yours to decide');
        return EXIT-FOUND;
    }
    my $intact = "{many-of($n, 'report')}, each where its address says, every link and dossier as written.";
    $o.say(all-well('intact', $intact));
    0;
}
