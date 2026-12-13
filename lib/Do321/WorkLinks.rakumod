#| Links between a work system's references and this place's tracks.
#|
#| An issued work package is run as issued.  It takes part in what this
#| place has learnt (its tracks, trails and digests) only through a link
#| a person made, or an integration acting for them: a work reference,
#| a kind and an id said by whoever issues work, tied to a local track.
#| A package that carries a linked reference runs on a new step of that
#| track; it is told the step's horizon beside the package, never in it,
#| and leaves its trail there.  A package with no link is told nothing
#| of this place.
#|
#| The reference is opaque: compared whole (kind and id, exactly), never
#| read for meaning, never of one work system more than another.  What
#| the horizon tells informs the work; it never changes the package's
#| objective, authority or done conditions, and grants nothing.
#|
#| Kept in <place>/.321/work-links.json, written whole and atomically.
unit module Do321::WorkLinks;

use Do321::JSON;
use Do321::RunDir;
use Do321::Tracks;

constant SCHEMA-WORK-LINKS is export = 'work-links.v1';
constant LINK-STATES       is export = <active suspended>;

my sub file-of(Str $place --> IO::Path) { $place.IO.add('.321').add('work-links.json') }
my sub stamp(--> Str) { DateTime.now(:timezone(0)).truncated-to('second').Str }

#| A reference as a person writes it: KIND:ID, split at the first colon.
sub parse-ref(Str $s --> Hash) is export {
    my ($kind, $id) = $s.split(':', 2);
    return %( error => "'$s' is not a work reference: KIND:ID, as the work system names it" )
        unless ($kind // '') ~~ /^ <[\w.-]>+ $/ && ($id // '').trim ne '';
    %( kind => ~$kind, id => ~$id );
}
sub ref-words(%r --> Str) is export { "%r<kind>:%r<id>" }
my sub same(%a, %b --> Bool) { %a<kind> eq %b<kind> && %a<id> eq %b<id> }

sub work-links(Str $place --> List) is export {
    my $f = file-of($place);
    return () unless $f.e;
    my $d = try parse-json($f.slurp);
    return () unless $d ~~ Associative && ($d<schema> // '') eq SCHEMA-WORK-LINKS;
    @($d<links> // []).List;
}

my sub save(Str $place, @links) {
    file-of($place).parent.mkdir;
    write-atomic(file-of($place), encode-json-pretty(%( schema => SCHEMA-WORK-LINKS, links => @links.Array )) ~ "\n");
}

#| Tie a reference to a track.  One reference, one track: linking it
#| again moves it, and says what it was linked to before.
sub link-work(Str $place, Str $track, %ref, Str :$by = '', Str :$via = 'a person' --> Hash) is export {
    return %( error => "there is no track called '$track' here" ) unless track($place, $track);
    my @l = work-links($place);
    my %was = @l.first({ same(.<ref>, %ref) }) // %();
    @l = @l.grep({ !same(.<ref>, %ref) });
    my %link = ref => %( kind => %ref<kind>, id => %ref<id> ), :$track, state => 'active', by => $by, :$via, at => stamp();
    @l.push(%link);
    save($place, @l);
    %( link => %link, |(%was ?? (was => %was<track>) !! ()) );
}

sub unlink-work(Str $place, %ref --> Hash) is export {
    my @l = work-links($place);
    my %was = @l.first({ same(.<ref>, %ref) }) // return %( error => "{ref-words(%ref)} is not linked here" );
    save($place, @l.grep({ !same(.<ref>, %ref) }));
    %( unlinked => %was );
}

#| Suspend or resume a link: a suspended one is kept, and joins nothing.
sub set-link-state(Str $place, %ref, Str $state --> Hash) is export {
    return %( error => "a link is {LINK-STATES.join(' or ')}" ) unless $state eq any(LINK-STATES);
    my @l = work-links($place);
    my $i = @l.first({ same(.<ref>, %ref) }, :k) // return %( error => "{ref-words(%ref)} is not linked here" );
    @l[$i] = %( |@l[$i], :$state, at => stamp() );
    save($place, @l);
    %( link => @l[$i] );
}

#| The track a package's references join, if any: an active link of one
#| of its references.  References linked to two tracks join neither, and
#| say so: a package is never put on a track by a guess.
sub joined-track(Str $place, *@refs --> Hash) is export {
    # a reference is a kind and an id, whole; anything else joins nothing
    @refs = @refs.grep({ $_ ~~ Associative && (.<kind> // '') ne '' && (.<id> // '') ne '' }).List;
    return %() if $place eq '' || !@refs;
    my @hit = work-links($place).grep(-> %l { %l<state> eq 'active' && @refs.first({ same($_, %l<ref>) }) });
    return %() unless @hit;
    my @tracks = @hit.map(*<track>).unique;
    return %( error => "its references are linked to more than one track ({@tracks.join(', ')}): it joins none" ) if @tracks > 1;
    return %( error => "it is linked to '{@tracks[0]}', which is no longer here" ) unless track($place, @tracks[0]);
    %( track => @tracks[0], refs => @hit.map(*<ref>).Array );
}
