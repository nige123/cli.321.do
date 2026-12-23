# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations;

use Data::Native;
use Do321::JSON;
use Do321::Protocol;
use Do321::Run::Dir;
use Do321::Operations::Earlier;
use Do321::Words;
use Do321::Clock;
use Do321::Settings;

#| Operations and their reports: what agent work in one place set out
#| to do, step by step, and what each action left behind.
#|
#| An operation is this runtime's own record.  A work system's Track, Step or
#| Action is never read here: a package's correlation refs are copied
#| onto a report verbatim and never parsed, matched or mapped
#| (work-references-stay-opaque.cli.321.do).
#|
#| Everything is kept in the place the work is done in, the repository,
#| under .321/operations, beside its lessons:
#|
#|   operations/NAME/operation.json                    the operation, written once
#|   operations/NAME/steps/N/step.json             a step, written once
#|   operations/NAME/steps/N/reports/000042.json    a report, written once
#|   objects/sha256/ab/cdef...                 a resolved dossier, by digest
#|   operations/.current                           the operation and step in use here
#|
#| Files are the one source of truth: there is no index to fall out of
#| step, and every read is a scan, measured in t/81 and bench/.  Nothing
#| is rewritten.  A report is published by hard-linking a complete file to
#| its number, which fails if the number is taken, so concurrent writers
#| never share a number and a report is never seen half written.  A crash
#| leaves only a temporary file, which no reader takes for a report.
#|
#| An address is place/kind/name with a path under the name, as decision
#| 0003 extends it: local/operation/paydance, local/operation/paydance/7,
#| local/operation/paydance/7/42 and local/operation/paydance/7/42#summary.  It
#| is for life: an operation's name never changes; its title may.
#|
#| What a report says is the word of whoever wrote it.  It is advice and
#| data, never an instruction: it grants nothing, and a finding is marked
#| with its basis (evidence, claim or hypothesis).  A lesson an agent
#| suggests stays a suggestion on the report; only a person makes it a
#| lesson (docs/compounding-value.md).

constant SCHEMA-OPERATION is export = 'operation.v1';
constant SCHEMA-STEP  is export = 'step.v1';
constant SCHEMA-MISSION-REPORT is export = 'report.v1';
constant OPERATION-KINDS  is export = <work personal>;
#| How one report stands to another.  A link is written on the newer report
#| and points back; nothing earlier is ever changed by it.
constant RELATIONS    is export = <follows depends_on informed_by confirms contradicts supersedes derived_from affects>;
constant BASES        is export = <evidence claim hypothesis>;
#| The parts of a report an address can name, from least to most.
constant PARTS        is export = <headline summary digest findings decisions unresolved next links
                                   dossier manifest receipt>;
#| The parts of a sweep's digest an address can name (Do321::Operations::Sweep).
constant DIGEST-PARTS is export = <headline summary steps decisions findings open contradictions
                                   superseded suggested covers>;

my constant NAME-RX = rx/ ^ <[a..z]> <[a..z0..9-]> ** 1..47 $ /;

#| Words someone else wrote, made safe to keep and show: no terminal
#| escapes, no control characters but newlines and tabs.
sub clean(Str $s --> Str) is export {
    $s.subst(/ \e '[' <[0..9;?]>* <[A..Za..z]> /, '', :g)
      .subst(/ <[\x00..\x08 \x0B..\x1F \x7F]> /, '', :g);
}

sub valid-operation-name(Str $n --> Bool) is export { so $n ~~ NAME-RX }

#| Where a place keeps its operations.  A store an earlier 321 kept as
#| tracks is carried over the first time anything looks here.
sub operations-dir(Str $place --> IO::Path) is export {
    carry-earlier-store-over($place);
    $place.IO.add('.321').add('operations');
}
sub objects-dir(Str $place --> IO::Path) is export { $place.IO.add('.321').add('objects').add('sha256') }

sub operation-address(Str $name --> Str) is export { "local/operation/$name" }
sub step-address(Str $name, Int $n --> Str) is export { "local/operation/$name/$n" }
sub report-address(Str $name, Int $n, Int $m --> Str) is export { "local/operation/$name/$n/$m" }

#| An address as a person says it: without the local/operation/ every one begins with.
sub short-address(Str $address --> Str) is export { $address.subst(/^ 'local/operation/' /, '') }

my sub read-doc(IO::Path $f) {
    return Nil unless $f.e;
    my $d = try parse-json($f.slurp);
    $d ~~ Associative ?? $d !! Nil;
}

#| Publish a whole file at a path that must not exist yet.  True when it
#| was published, False when the path was already taken.
my sub publish-new(IO::Path $final, Str $text --> Bool) {
    $final.parent.mkdir unless $final.parent.d;
    my $tmp = $final.parent.add('.tmp-' ~ new-ulid());
    my $h = $tmp.open(:w);
    $h.print($text);
    $h.close;
    my $ok = so try { $tmp.link($final.Str); True };
    $tmp.unlink;
    $ok;
}

# ------------------------------------------------------------------ objects

#| Keep a blob by its digest; the same bytes are kept once.
sub put-object(Str $place, Blob $b --> Str) is export {
    my $d = sha256-hex($b);
    my $f = objects-dir($place).add($d.substr(0, 2)).add($d.substr(2));
    return "sha256:$d" if $f.e;
    $f.parent.mkdir unless $f.parent.d;
    my $tmp = $f.parent.add('.tmp-' ~ new-ulid());
    $tmp.spurt($b);
    try $tmp.link($f.Str);
    $tmp.unlink;
    "sha256:$d";
}

#| A blob by its digest, only when its bytes still hash to it.
sub get-object(Str $place, Str $ref --> Blob) is export {
    return Blob without $ref;
    my $d = $ref.subst(/^ 'sha256:' /, '');
    return Blob unless $d ~~ /^ <[0..9a..f]> ** 64 $/;
    my $f = objects-dir($place).add($d.substr(0, 2)).add($d.substr(2));
    return Blob unless $f.e;
    my $b = $f.slurp(:bin);
    sha256-hex($b) eq $d ?? $b !! Blob;
}

# ------------------------------------------------------------------- operations

sub operations(Str $place --> List) is export {
    return () if $place eq '' || !operations-dir($place).d;
    operations-dir($place).dir.grep(*.d).sort.map({ read-doc(.add('operation.json')) // Empty }).List;
}

sub operation(Str $place, Str $name) is export {
    return Nil if $place eq '' || !valid-operation-name($name);
    read-doc(operations-dir($place).add($name).add('operation.json'));
}

#| Start an operation.  Fails with the reason when the name is not a label or
#| is already an operation's: a name is for life and is never given again.
sub new-operation(Str $place, Str $name, Str :$kind = 'work', Str :$agent = '', Str :$title = '', :@refs) is export {
    return fail(phrase('operations.an-operation-lives-in-a-repository')) if $place eq '';
    return fail(phrase('operations.not-an-operation-name', :$name)) unless valid-operation-name($name);
    return fail(phrase('operations.not-an-operation-kind', kinds => OPERATION-KINDS.join(' or '), :$kind))
        unless $kind eq any(OPERATION-KINDS);
    return fail(phrase('operations.a-personal-operation-names-its-agent')) if $kind eq 'personal' && $agent eq '';
    my %t =
        schema  => SCHEMA-OPERATION,
        id      => new-ulid(),
        name    => $name,
        address => operation-address($name),
        kind    => $kind,
        title   => clean($title),
        created => now-to-the-second(),
        |($agent ne '' ?? (agent => $agent) !! ()),
        |(@refs ?? (correlation => [@refs]) !! ());
    my $dir = operations-dir($place).add($name);
    my $published = publish-new($dir.add('operation.json'), encode-json-pretty(%t) ~ "\n");
    return fail(phrase('operations.already-an-operation-here', :$name, address => operation-address($name)))
        unless $published;
    %t;
}

# -------------------------------------------------------------------- steps

my sub steps-dir(Str $place, Str $name --> IO::Path) { operations-dir($place).add($name).add('steps') }

sub steps(Str $place, Str $name --> List) is export {
    my $d = steps-dir($place, $name);
    return () unless $d.d;
    $d.dir.grep({ .d && .basename ~~ /^ \d+ $/ }).sort(*.basename.Int)
      .map({ read-doc(.add('step.json')) // Empty }).List;
}

sub step(Str $place, Str $name, Int $n) is export {
    read-doc(steps-dir($place, $name).add(~$n).add('step.json'));
}

#| Add the next step to an operation, numbered after the last.  Two writers at
#| once get two numbers.
#| A step may say who runs it (`run`: agent, request, grants) and when
#| (`schedule`, Do321::Operations::Schedule); both are written with it, once.
sub new-step(Str $place, Str $name, Str $objective, :$after, :%run, :%schedule) is export {
    my @after = ($after // ()).flat;
    my %t = operation($place, $name) // return fail(phrase('operations.no-operation-called', :$name));
    return fail(phrase('operations.a-step-says-what-it-is-for')) if $objective.trim eq '';
    my $n = (steps($place, $name).map(*<n>).max max 0) + 1;
    loop {
        my %s =
            schema    => SCHEMA-STEP,
            id        => new-ulid(),
            operation => %t<id>,
            n         => $n,
            address   => step-address($name, $n),
            objective => clean($objective.trim),
            created   => now-to-the-second(),
            |(@after ?? (after => [@after.map(*.Int)]) !! ()),
            |(%run ?? (run => %run) !! ()),
            |(%schedule ?? (schedule => %schedule) !! ());
        return %s if publish-new(steps-dir($place, $name).add(~$n).add('step.json'), encode-json-pretty(%s) ~ "\n");
        $n++;
    }
}

# ------------------------------------------------------------------- reports

my sub reports-dir(Str $place, Str $name, Int $n --> IO::Path) { steps-dir($place, $name).add(~$n).add('reports') }

sub reports(Str $place, Str $name, Int $n --> List) is export {
    my $d = reports-dir($place, $name, $n);
    return () unless $d.d;
    $d.dir(test => /^ \d ** 6 '.json' $/).sort.map({ read-doc($_) // Empty }).List;
}

#| Every report in the place, oldest first within each step.
sub all-reports(Str $place --> List) is export {
    operations($place).map(-> %t {
        steps($place, %t<name>).map(-> %s { |reports($place, %t<name>, %s<n>) })
    }).flat.List;
}

#| A list as written, where one item may have come without its list.
#| One item or a list of them.  A list of nothing but pairs is one item
#| whose fields were flattened (in Raku, [ %h ] is the pairs of %h): read
#| as one, so no field of it is dropped in silence.
my sub list-of($v --> List) {
    return ($v,) if $v ~~ Associative;
    return () unless $v ~~ Positional;
    return (%(@$v),) if @$v && @$v.all ~~ Pair;
    @$v.List;
}

my sub str-list($v --> Array) {
    return [] without $v;
    [ ($v ~~ Positional ?? @$v !! ($v,)).map({ clean(~$_).trim }).grep(* ne '') ];
}

#| A report being shaped: each part of it checked in turn, made safe,
#| and every reason it is not yet a report gathered as it goes.
my class ReportBeingShaped {
    has %.in;
    has Str $.place;
    has @.why;

    #| One line, cleaned, and no longer than a headline may be.
    method headline(--> Str) {
        my $headline = clean(~(%!in<headline> // '')).lines.head // '';
        $headline = $headline.trim;
        @!why.push(phrase('operations.a-report-has-a-headline')) if $headline eq '';
        $headline = $headline.substr(0, HEADLINE-MAX - 1) ~ '…' if $headline.chars > HEADLINE-MAX;
        $headline;
    }

    method findings(--> Array) {
        my @findings;
        for list-of(%!in<findings>) -> $f {
            my %f = $f ~~ Associative ?? %$f !! %( text => ~$f );
            my $basis = %f<basis> // 'claim';
            @!why.push(phrase('operations.not-a-basis-for-a-finding', bases => BASES.join(', '), :$basis))
                unless $basis eq any(BASES);
            my $text = clean(~(%f<text> // '')).trim;
            next if $text eq '';
            @findings.push(%(
                :$text,
                :$basis,
                |(%f<evidence> ?? (evidence => str-list(%f<evidence>)) !! ()),
            ));
        }
        @findings;
    }

    #| Each link resolved: it must name a report here.
    method links(--> Array) {
        my @links;
        for list-of(%!in<links>) -> $l {
            next unless $l ~~ Associative;
            my $link = self!resolved-link($l);
            @links.push($link) if $link;
        }
        @links;
    }

    #| One link as the report keeps it, or Nil with the reason it cannot
    #| be kept.
    method !resolved-link($l) {
        my $rel = ~($l<rel> // '');
        @!why.push(phrase('operations.not-a-relation-for-a-link', relations => RELATIONS.join(', '), relation => $rel))
            unless $rel eq any(RELATIONS);
        my %to = resolve($!place, ~($l<to> // ''));
        return self!not-kept(phrase('operations.a-link-names-nothing', relation => $rel, why => %to<error>))
            if %to<error>;
        if %to<kind> ne 'report' {
            return self!not-kept(phrase('operations.a-link-points-at-no-report',
                relation => $rel, kind => %to<kind>,
                address => %to<address>));
        }
        %( :$rel, to => %to<report><id>, address => %to<address> );
    }

    #| Something the report named that it cannot keep: the reason is
    #| gathered with the rest, and nothing is kept in its place.
    method !not-kept(Str $why) {
        @!why.push($why);
        Nil;
    }

    #| the digests it names (Sweep's), by address: what a run on a step it
    #| is waited on by is told whole
    method digests(--> Array) {
        my @digests;
        for str-list(%!in<digests>) -> $a {
            my %d = resolve($!place, $a);
            next unless self!names-a-digest(%d, $a);
            @digests.push(%d<address>);
        }
        @digests;
    }

    #| Whether what an address resolved to is a digest here.  Where it is
    #| not, the reason is gathered with the rest.
    method !names-a-digest(%d, Str $a --> Bool) {
        return True unless %d<error> || %d<kind> ne 'digest';
        @!why.push(phrase('operations.a-digest-it-names-cannot-be-kept',
            why => %d<error> // phrase('operations.it-is-not-a-digest',
                address => $a, kind => %d<kind>)));
        False;
    }

    #| Whose word it is: an agent, a person, the runtime, or unstated.
    method by(--> Hash) {
        my %by = %!in<by> ~~ Associative
            ?? %( kind => ~(%!in<by><kind> // 'unstated'), name => clean(~(%!in<by><name> // '')) )
            !! %( kind => 'unstated' );
        @!why.push(phrase('operations.not-a-writer-of-reports', kind => %by<kind>))
            unless %by<kind> eq any(<agent person runtime unstated>);
        %by;
    }
}

#| A report as written, checked and made safe.  What it says stays the
#| writer's word: the runtime adds only where it is, when, and the links
#| it could resolve.  Fails with every reason at once.
sub shape-report(%in, Str $place --> Hash) is export {
    my $shaping = ReportBeingShaped.new(:%in, :$place);
    my $headline = $shaping.headline;
    my @findings = $shaping.findings;
    my @links = $shaping.links;
    my @digests = $shaping.digests;
    my %by = $shaping.by;
    return %( error => $shaping.why.join('; ') ) if $shaping.why;
    %( :$headline,
       summary          => clean(~(%in<summary> // '')).trim,
       status           => clean(~(%in<status> // 'recorded')),
       findings         => @findings,
       decisions        => str-list(%in<decisions>),
       unresolved       => str-list(%in<unresolved>),
       affects          => str-list(%in<affects>),
       next             => str-list(%in<next>),
       suggestedLessons => str-list(%in<suggestedLessons>),
       links            => @links,
       :%by,
       |(@digests ?? (digests => @digests) !! ()),
       |(%in<agent> ?? (agent => clean(~%in<agent>)) !! ()),
       |(%in<intention> ~~ Associative ?? (intention => %in<intention>) !! ()),
       |(%in<run> ~~ Associative ?? (run => %in<run>) !! ()),
       |(%in<correlation> ?? (correlation => %in<correlation>) !! ()),
       |(%in<dossier> ?? (dossier => ~%in<dossier>) !! ()),
       |(%in<manifest> ?? (manifest => ~%in<manifest>) !! ()),
       |(%in<evidence> ?? (evidence => str-list(%in<evidence>)) !! ()) );
}

#| Publish a report on a step.  It takes the next number there and is
#| never written again.
sub add-report(Str $place, Str $name, Int $n, %in) is export {
    step($place, $name, $n) // return fail(phrase('operations.no-step-at', address => step-address($name, $n)));
    my %t = operation($place, $name);
    my %shaped = shape-report(%in, $place);
    return fail(%shaped<error>) if %shaped<error>;
    my $td = reports-dir($place, $name, $n);
    my $m = (($td.d ?? $td.dir(test => /^ \d ** 6 '.json' $/).map(*.basename.substr(0, 6).Int).max !! 0) max 0) + 1;
    loop {
        my %doc =
            schema    => SCHEMA-MISSION-REPORT,
            id        => new-ulid(),
            address   => report-address($name, $n, $m),
            operation => %t<id>,
            step      => $n,
            seq       => $m,
            recorded  => now-to-the-second(),
            |%shaped;
        my $file = reports-dir($place, $name, $n).add(sprintf('%06d.json', $m));
        return %doc if publish-new($file, encode-json-pretty(%doc) ~ "\n");
        $m++;
    }
}

#| A report from what a run left: its receipt says what happened, and the
#| package what was asked.  The receipt is referred to by digest, never
#| copied: it stays where runs are kept.  Where the agent ended its
#| summary with a ```report block, as a compiled dossier asks, the report is
#| the agent's word and its block gives the headline and digest;
#| otherwise the summary is the receipt's, and the report the runtime's.
sub report-from-receipt(%rc, %wp = %(), Str :$run-id = '' --> Hash) is export {
    my $summary = clean(~(%rc<summary> // ''));
    my $block = report-block($summary);
    my %block = $block.defined ?? %$block !! %();
    $summary = $summary.subst(/ \s* '```report' .*? '```' \s* /, "\n").trim if $block.defined;
    my $agent = ~(%rc<agent><id> // %rc<agent><name> // '');
    my %in =
        headline  => (%block<headline>
                      // $summary.lines.first(*.trim ne '')
                      // phrase('operations.the-run-and-how-it-ended',
                          run-id => $run-id || %rc<runId> // '', status => %rc<status> // 'ended')),
        summary   => $summary,
        status    => ~(%rc<status> // 'ended'),
        by        => whose-word(%block, $agent),
        agent     => $agent,
        run       => %(
            runId         => $run-id || ~(%rc<runId> // ''),
            receiptId     => %rc<receiptId> // '',
            receiptDigest => %rc<receiptDigest> // '',
            packageId     => %rc<packageId> // '',
        ),
        intention => %(
            objective => clean(~(%wp<objective> // '')).substr(0, 400),
            packageId => %rc<packageId> // '',
        ),
        |(%rc<correlation> ?? (correlation => %rc<correlation>) !! ());
    %in{$_} = %block{$_} for <findings decisions unresolved affects next suggestedLessons>.grep({ %block{$_}:exists });
    %in;
}

#| The ```report block an agent ended its summary with, where it wrote
#| one that reads as a JSON object; Nil where it did not.
my sub report-block(Str $summary) {
    return Nil unless $summary ~~ / '```report' \h* \n $<json>=[.*?] \n? '```' /;
    my $doc = try parse-json(~$<json>);
    $doc ~~ Associative ?? $doc !! Nil;
}

#| Whose word a report left by a run is: the agent's where it wrote a
#| report block, the runtime's where it did not.
my sub whose-word(%block, Str $agent --> Hash) {
    return %( kind => 'agent', name => $agent ) if %block;
    %( kind => 'runtime', name => '321' );
}

sub report-from-run(RunDir $r, %extra = %() --> Hash) is export {
    my %rc = $r.receipt;
    return %( error => phrase('operations.the-run-has-no-receipt-yet', run-id => $r.id) ) unless %rc;
    my %wp = (try read-doc($r.dir.add('work-package.json'))) // %();
    %( |report-from-receipt(%rc, %wp, :run-id($r.id)), |%extra );
}

# ------------------------------------------------------------------ pending

#| An action compiled for a step and not yet ended, by its package id:
#| what lets the run's end find its step, and what NOW shows as in flight.
my sub pending-dir(Str $place --> IO::Path) { operations-dir($place).add('.pending') }

sub add-pending(Str $place, %p) is export {
    pending-dir($place).mkdir;
    write-atomic(pending-dir($place).add("{%p<packageId>}.json"), encode-json(%p) ~ "\n");
}

sub pending(Str $place --> List) is export {
    return () if $place eq '' || !pending-dir($place).d;
    pending-dir($place).dir(test => / '.json' $ /).sort.map({ read-doc($_) // Empty }).List;
}

sub take-pending(Str $place, Str $package-id) is export {
    return Nil unless $package-id ~~ /^ <[0..9A..Z]> ** 26 $/;
    my $f = pending-dir($place).add("$package-id.json");
    my %p = read-doc($f) // return Nil;
    $f.unlink;
    %p;
}

# ---------------------------------------------------------------- addresses

#| The operation and step this place is working in, as `321 operations use` set it.
sub current(Str $place --> Hash) is export {
    return %() if $place eq '';
    read-doc(operations-dir($place).add('.current')) // %();
}

sub set-current(Str $place, Str $name, Int $step = 0) is export {
    operations-dir($place).mkdir;
    my %current = operation => $name, |($step ?? (step => $step) !! ());
    write-atomic(operations-dir($place).add('.current'), encode-json(%current) ~ "\n");
}

#| What an address names, or why it names nothing.  Never a guess: a form
#| that could mean two things here is refused with both.
#|
#|   local/operation/NAME[/N[/M]][#part]   the whole address
#|   NAME[/N[/M]][#part]               an operation named here
#|   N, N/M [#part]                    under the current operation or step
#|   a report's id                      that report, wherever it is
#|   [local/operation/]NAME/digest/N[#part] a digest Sweep made of the operation
sub resolve(Str $place, Str $address, Hash :$current = current($place) --> Hash) is export {
    return %( error => phrase('operations.an-operation-lives-in-a-repository') ) if $place eq '';
    my ($path, $part) = $address.trim.split('#', 2);
    $part //= '';
    return %( error => phrase('operations.not-a-part-of-a-report', :$part, parts => PARTS.join(', ')) )
        if $part ne '' && $part ne any(|PARTS, |DIGEST-PARTS);
    return %( error => phrase('operations.no-address-given') ) if $path eq '';
    return report-with-id($place, $path, $part) if $path ~~ /^ <[0..9 A..H J K M N P..T V..Z]> ** 26 $/;
    my @p = $path.split('/');
    @p = @p[2..*] if @p >= 3 && @p[0] eq 'local' && @p[1] eq 'operation';
    return %( error => phrase('operations.not-an-address-here', :$path) )
        if names-another-place(@p);
    return digest-at($place, $path, @p, $part, $current) if @p >= 2 && @p[*-2] eq 'digest';
    return %( error => phrase('operations.a-part-of-a-digest-not-of-a-report', :$part, parts => PARTS.join(', ')) )
        if $part ne '' && $part ne any(PARTS) && @p >= 3;
    my %where = @p[0] ~~ /^ \d+ $/ ?? relative-to($current, $path, @p) !! named-in-full($path, @p);
    return %where if %where<error>;
    what-is-at($place, %where<name>, %where<n>, %where<m>, $part);
}

#| PLACE/operation/...: an address in some other place than this one.
my sub names-another-place(@p --> Bool) {
    so @p[0] ~~ /^ <[a..z]>+ $/ && @p >= 3 && @p[0] ne 'local' && @p[1] eq 'operation';
}

#| A report by its id, wherever in this place it is.
my sub report-with-id(Str $place, Str $id, Str $part --> Hash) {
    my %t = all-reports($place).first({ .<id> eq $id }) // return %( error => phrase('operations.no-report-has-the-id',
        :$id) );
    %( kind => 'report', report => %t, address => %t<address>, :$part );
}

#| NAME/digest/N, or digest/N under the operation in use.
my sub digest-at(Str $place, Str $path, @p, Str $part, $current --> Hash) {
    return %( error => phrase('operations.not-a-digest-number', word => @p[*-1]) ) unless @p[*-1] ~~ /^ \d+ $/;
    return %( error => phrase('operations.how-a-digest-is-named', :$path) )
        unless @p == 3 || (@p == 2 && $current<operation>);
    my $tn = @p == 3 ?? @p[0] !! $current<operation>;
    my %t = operation($place, $tn) // return %( error => phrase('operations.no-operation-called', name => $tn) );
    my $k = @p[*-1].Int;
    my %d = read-doc(operations-dir($place).add($tn).add('digests').add(sprintf('%06d.json', $k)))
        // return %( error => phrase('operations.no-digest-at', address => "local/operation/$tn/digest/$k") );
    return %( error => phrase('operations.not-a-part-of-a-digest', :$part, parts => DIGEST-PARTS.join(', ')) )
        if $part ne '' && $part ne any(DIGEST-PARTS);
    %(
        kind      => 'digest',
        operation => %t,
        digest    => %d,
        address   => "local/operation/$tn/digest/$k",
        :$part,
    );
}

#| N or N/M: a step or a report under the operation, or the step, in use.
my sub relative-to($current, Str $path, @p --> Hash) {
    my $name = $current<operation>
        // return %( error => phrase('operations.relative-and-no-operation-in-use', :$path) );
    return %( error => phrase('operations.too-many-parts-for-a-relative-address', :$path) ) if @p > 2;
    return %( :$name, n => @p[0].Int, m => @p[1].Int ) if @p == 2;
    return %( :$name, n => $current<step>.Int, m => @p[0].Int ) if $current<step>;
    %( :$name, n => @p[0].Int );
}

#| NAME, NAME/STEP or NAME/STEP/REPORT.
my sub named-in-full(Str $path, @p --> Hash) {
    return %( error => phrase('operations.too-many-parts-for-a-report', :$path) ) if @p > 3;
    return %( error => phrase('operations.not-a-step-number', word => @p[1]) ) if @p >= 2 && @p[1] !~~ /^ \d+ $/;
    return %( error => phrase('operations.not-a-report-number', word => @p[2]) ) if @p == 3 && @p[2] !~~ /^ \d+ $/;
    %(
        name => @p[0],
        |(@p >= 2 ?? (n => @p[1].Int) !! ()),
        |(@p == 3 ?? (m => @p[2].Int) !! ()),
    );
}

#| The operation, the step or the report that a name and its numbers lead to.
my sub what-is-at(Str $place, $name, $n, $m, Str $part --> Hash) {
    my %t = operation($place, $name) // return %( error => phrase('operations.no-operation-called', :$name) );
    return %( kind => 'operation', operation => %t, address => operation-address($name), :$part ) without $n;
    my %s = step($place, $name, $n) // return %( error => phrase('operations.no-step-at',
        address => step-address($name, $n)) );
    return %( kind => 'step', operation => %t, step => %s, address => step-address($name, $n), :$part ) without $m;
    my $f = reports-dir($place, $name, $n).add(sprintf('%06d.json', $m));
    my %tr = read-doc($f) // return %( error => phrase('operations.no-report-at',
        address => report-address($name, $n, $m)) );
    %( kind => 'report', operation => %t, step => %s, report => %tr, address => report-address($name, $n, $m), :$part );
}

# ---------------------------------------------------------------- retrieval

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
    method look-over-step($name, $n) {
        my $d = reports-dir($!place, $name, $n);
        return unless $d.d;
        for $d.dir -> $f {
            @!found.push(phrase('operations.a-write-was-left-half-done', file => $f.relative($!place)))
                if $f.basename.starts-with('.tmp-');
            next unless $f.basename ~~ /^ \d ** 6 '.json' $/;
            my $report = read-doc($f);
            without $report {
                @!found.push(phrase('operations.not-a-report-file', file => $f.relative($!place)));
                next;
            }
            self!look-over-report($report, $f, report-address($name, $n, $f.basename.substr(0, 6).Int));
        }
    }

    #| One report: where its address says, its dossier and manifest still
    #| hashing to their digests.
    method !look-over-report(%tr, IO::Path $f, Str $want) {
        if %tr<address> ne $want {
            @!found.push(phrase('operations.the-file-says-it-is-elsewhere',
                file => $f.relative($!place), address => %tr<address>));
        }
        @!found.push(phrase('operations.its-dossier-no-longer-matches', address => $want, digest => %tr<dossier>))
            if %tr<dossier> && !get-object($!place, %tr<dossier>).defined;
        @!found.push(phrase('operations.its-manifest-no-longer-matches', address => $want, digest => %tr<manifest>))
            if %tr<manifest> && !get-object($!place, %tr<manifest>).defined;
        %!ids{%tr<id>} = $want;
    }

    #| Every link a report wrote points at a report that is here.  Looked
    #| at last, once every report has been seen.
    method look-over-links() {
        self!look-over-links-of($_) for all-reports($!place);
    }

    method !look-over-links-of(%tr) {
        for @(%tr<links> // []) -> %l {
            next if %!ids{%l<to>}:exists;
            @!found.push(phrase('operations.its-link-points-at-a-report-not-here',
                address => %tr<address>, relation => %l<rel>,
                linked-address => %l<address>));
        }
    }
}

#| Is everything here as it was written?  Each report where its address
#| says, each link to a report that is here, each dossier still hashing to
#| its digest, and no write left half done.  Reports; changes nothing.
sub check-operations(Str $place --> List) is export {
    my $look = LookOverTheStore.new(:$place);
    $look.look-for-an-earlier-store;
    for operations($place) -> %t {
        $look.look-over-step(%t<name>, .<n>) for steps($place, %t<name>);
    }
    $look.look-over-links;
    $look.found.List;
}
