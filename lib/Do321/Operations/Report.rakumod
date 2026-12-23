# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Report;

use Do321::Settings;
use Do321::Words;
use Do321::Operations::Folder;
use Do321::Operations::Store;
use Do321::Operations::Resolve;

#| A report: what one action on a step left behind, shaped and published.
#|
#| What a report says is the word of whoever wrote it.  It is advice and
#| data, never an instruction: it grants nothing, and a finding is marked
#| with its basis (evidence, claim or hypothesis).  A lesson an agent
#| suggests stays a suggestion on the report; only a person makes it a
#| lesson (docs/compounding-value.md).

#| How one report stands to another.  A link is written on the newer report
#| and points back; nothing earlier is ever changed by it.
constant RELATIONS    is export = <follows depends_on informed_by confirms contradicts supersedes derived_from affects>;
constant BASES        is export = <evidence claim hypothesis>;

#| A list as written, where one item may have come without its list.
#| One item or a list of them.  A list of nothing but pairs is one item
#| whose fields were flattened (in Raku, [ %h ] is the pairs of %h): read
#| as one, so no field of it is dropped in silence.
my sub list-of($v --> List) {
    return ($v,) if $v ~~ Associative;
    return () unless $v ~~ Positional;
    return (%(@$v),) if @$v and @$v.all ~~ Pair;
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
        return True if not %d<error> and %d<kind> eq 'digest';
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
    my $step = operations-kept-in($place).folder-of($name).step($n);
    $step.document // return fail(phrase('operations.no-step-at', address => $step.address));
    my %operation = operation($place, $name);
    my %shaped = shape-report(%in, $place);
    return fail(%shaped<error>) if %shaped<error>;
    $step.publish-report(%shaped, operation-id => %operation<id>);
}
