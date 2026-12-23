# Copyright Nige Ltd. Author: Nigel Hamilton.
#| Links between a work system's references and this place's operations.
#|
#| An issued work package is run as issued.  It takes part in what this
#| place has learnt (its operations, reports and digests) only through a link
#| a person made, or an integration acting for them: a work reference,
#| a kind and an id said by whoever issues work, tied to a local operation.
#| A package that carries a linked reference runs on a new step of that
#| operation; it is told the step's dossier beside the package, never in it,
#| and leaves its report there.  A package with no link is told nothing
#| of this place.
#|
#| The reference is opaque: compared whole (kind and id, exactly), never
#| read for meaning, never of one work system more than another.  What
#| the dossier tells informs the work; it never changes the package's
#| objective, authority or done conditions, and grants nothing.
#|
#| A link may be bound to an issuer (Do321::Trust::Issuers): then it is joined
#| only by a package that issuer signed, and an unsigned one, or one
#| another issuer signed, never joins it.  An issuer a person trusted to
#| bring work here makes such links itself, one new operation per reference,
#| never onto an operation something else made.  One a person unlinks is kept
#| as unlinked, so it is never made again of itself.
#|
#| Kept in <place>/.321/work-links.json, written whole and atomically.
unit module Do321::Operations::WorkLinks;

use Do321::JSON;
use Do321::Run::Dir;
use Do321::Operations;
use Do321::Operations::Earlier;
use Do321::Words;
use Do321::Clock;
use Data::Native;

constant SCHEMA-WORK-LINKS is export = 'work-links.v1';
constant LINK-STATES       is export = <active suspended>;
constant LINK-UNLINKED     is export = 'unlinked';

#| Where a place keeps its links.  Links an earlier 321 wrote are carried
#| over with its store, the first time anything looks here.
my sub file-of(Str $place --> IO::Path) {
    carry-earlier-store-over($place);
    $place.IO.add('.321').add('work-links.json');
}

#| A reference as a person writes it: KIND:ID, split at the first colon.
sub parse-ref(Str $s --> Hash) is export {
    my ($kind, $id) = $s.split(':', 2);
    my $says-a-kind-and-an-id = ($kind // '') ~~ /^ <[\w.-]>+ $/ && ($id // '').trim ne '';
    return %( error => phrase('operations.not-a-work-reference', given => $s) ) unless $says-a-kind-and-an-id;
    %( kind => ~$kind, id => ~$id );
}
sub ref-words(%r --> Str) is export { "%r<kind>:%r<id>" }
my sub same(%a, %b --> Bool) { %a<kind> eq %b<kind> && %a<id> eq %b<id> }
# a link is its issuer's and its reference's: the same reference from another issuer is another link
my sub ours(%l, %ref, Str $issuer --> Bool) { same(%l<ref>, %ref) && (%l<issuer> // '') eq $issuer }

sub work-links(Str $place --> List) is export {
    my $f = file-of($place);
    return () unless $f.e;
    my $d = try parse-json($f.slurp);
    return () unless $d ~~ Associative;
    return () unless ($d<schema> // '') eq SCHEMA-WORK-LINKS;
    @($d<links> // []).List;
}

my sub save(Str $place, @links) {
    file-of($place).parent.mkdir;
    my %file = schema => SCHEMA-WORK-LINKS, links => @links.Array;
    write-atomic(file-of($place), encode-json-pretty(%file) ~ "\n");
}

#| Tie a reference to an operation.  One reference, one operation: linking it
#| again moves it, and says what it was linked to before.
sub link-work(Str $place, Str $operation, %ref,
              Str :$by = '', Str :$via = 'a person', Str :$issuer = '' --> Hash) is export {
    return %( error => phrase('operations.no-operation-called', name => $operation) )
        unless operation($place, $operation);
    my @l = work-links($place);
    my %was = @l.first({ ours($_, %ref, $issuer) }) // %();
    @l = @l.grep({ !ours($_, %ref, $issuer) });
    my %link =
        ref   => %(
            kind => %ref<kind>,
            id   => %ref<id>,
        ),
        :$operation,
        state => 'active',
        by    => $by,
        :$via,
        at    => now-to-the-second(),
        |($issuer ne '' ?? (:$issuer) !! ());
    @l.push(%link);
    save($place, @l);
    %( link => %link, |(%was ?? (was => %was<operation>) !! ()) );
}

sub unlink-work(Str $place, %ref, Str :$issuer = '' --> Hash) is export {
    my @l = work-links($place);
    my $k = @l.first({ ours($_, %ref, $issuer) && .<state> ne LINK-UNLINKED }, :k)
        // return %( error => phrase('operations.the-reference-is-not-linked-here', reference => ref-words(%ref)) );
    my %was = @l[$k];
    # an issuer's link is kept as unlinked, so its next package does not make it again
    if $issuer ne '' { @l[$k] = %( |%was, state => LINK-UNLINKED, at => now-to-the-second() ) }
    else { @l.splice($k, 1) }
    save($place, @l);
    %( unlinked => %was );
}

#| Suspend or resume a link: a suspended one is kept, and joins nothing.
sub set-link-state(Str $place, %ref, Str $state, Str :$issuer = '' --> Hash) is export {
    return %( error => phrase('operations.what-a-link-may-be', states => LINK-STATES.join(' or ')) )
        unless $state eq any(LINK-STATES);
    my @l = work-links($place);
    my $i = @l.first({ ours($_, %ref, $issuer) && .<state> ne LINK-UNLINKED }, :k)
        // return %( error => phrase('operations.the-reference-is-not-linked-here', reference => ref-words(%ref)) );
    @l[$i] = %( |@l[$i], :$state, at => now-to-the-second() );
    save($place, @l);
    %( link => @l[$i] );
}

#| The operation a package's references join, if any: an active link of one
#| of its references.  References linked to two operations join neither, and
#| say so: a package is never put on an operation by a guess.
sub joined-operation(Str $place, *@refs, Str :$issuer = '' --> Hash) is export {
    # a reference is a kind and an id, whole; anything else joins nothing
    @refs = @refs.grep({ $_ ~~ Associative && (.<kind> // '') ne '' && (.<id> // '') ne '' }).List;
    return %() if $place eq '' or not @refs;
    my @hit = work-links($place).grep(-> %l { %l<state> eq 'active' && @refs.first({ ours(%l, $_, $issuer) }) });
    return %() unless @hit;
    my @operations = @hit.map(*<operation>).unique;
    return %( error => phrase('operations.linked-to-more-than-one-operation', operations => @operations.join(', ')) )
        if @operations > 1;
    return %( error => phrase('operations.linked-to-an-operation-no-longer-here', operation => @operations[0]) )
        unless operation($place, @operations[0]);
    %( operation => @operations[0], refs => @hit.map(*<ref>).Array );
}

#| A trusted issuer's package whose reference of the kind it was trusted
#| for has no link here yet: a new operation for it, linked for that issuer.
#| Never onto an operation already here, never for a reference a person
#| unlinked or suspended, and never when the package carries more than
#| one reference of that kind.  Returns the link, or why not.
sub auto-link(Str $place, @refs, %issuer --> Hash) is export {
    my $kind = (%issuer<terrain><refKind> // '').Str;
    my @mine = @refs.grep({ $_ ~~ Associative && (.<kind> // '') eq $kind && (.<id> // '') ne '' })
                    .unique(:as({ "{.<kind>}:{.<id>}" }));
    return %() unless @mine;
    return %( why => phrase('operations.too-many-references-to-choose-from', references => @mine.elems, :$kind) )
        if @mine > 1;
    my %ref = %( kind => @mine[0]<kind>.Str, id => @mine[0]<id>.Str );
    with work-links($place).first({ ours($_, %ref, %issuer<name>) }) {
        return %( why => phrase('operations.only-a-person-links-it-again',
            reference => ref-words(%ref), issuer => %issuer<name>,
            state => .<state>) );
    }
    # a name of its own, the same for the same reference from the same issuer, and nobody else's
    my $name = 'w-' ~ sha256-hex("{%issuer<name>}\n{%ref<kind>}\n{%ref<id>}".encode).substr(0, 10);
    return %( why => phrase('operations.the-name-it-would-take-is-in-use', :$name) )
        if operation($place, $name);
    try new-operation($place, $name, :title(phrase('operations.work-from-the-issuer', issuer => %issuer<name>)));
    return %( why => phrase('operations.no-operation-could-be-made-for-it', why => $!.message) ) if $!;
    my %l = link-work($place, $name, %ref,
                      :by(%issuer<name>),
                      :via(phrase('operations.linked-by-a-trusted-issuer',
                          issuer => %issuer<name>, trusted-at => %issuer<at>)),
                      :issuer(%issuer<name>));
    return %( why => %l<error> ) if %l<error>;
    %( link => %l<link>, operation => $name );
}
