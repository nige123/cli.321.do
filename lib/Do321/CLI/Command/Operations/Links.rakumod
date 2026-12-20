# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Operations::Links;

#| `321 operations link`: issued work joins an operation only through a
#| link a person made.

use Do321::Screen::Look;
use Do321::Learn;
use Do321::Operations;
use Do321::Operations::WorkLinks;
use Do321::Trust::Issuers;
use Do321::CLI::Command::Operations::Answer;
use Do321::CLI::Command::Operations::Links::Words;
use Do321::CLI::Command::Operations::Words :alike;

#| Issued work joins this place's operations only through these links: a
#| work system's reference (KIND:ID, opaque) tied to an operation by a person.
sub links-cmd(Out $o, Str $place --> Int) is export {
    my @l = work-links($place);
    if $o.json { $o.doc(%( schema => SCHEMA-WORK-LINKS, links => @l.Array )); return 0 }
    if $o.brief { $o.say(brief-line(ref-words(.<ref>), .<operation>, .<state>, .<at>)) for @l; return 0 }
    $o.say(header('operations links', how-many-links-here(@l.elems, place-name($place))), '');
    unless @l {
        $o.say(|WHAT-LINKING-A-REFERENCE-DOES, '',
               next-text(LINK-ONE, '321 operations link OPERATION KIND:ID'));
        return 0;
    }
    my $w = @l.map({ ref-words(.<ref>).chars }).max;
    $o.say(link-line(%$_, $w)) for @l;
    $o.say('', next-text(STOP-ONE-JOINING-AND-KEEP-IT, '321 operations suspend KIND:ID'));
    0;
}

#| One link on the list: its state, its reference padded to $w, its
#| operation, and who signs the work it brings.
my sub link-line(%l, Int $w --> Str) {
    my $mark = %l<state> eq 'active' ?? glyph('yes') !! '◫';
    my $signed = %l<issuer> ?? its-work-is-signed-by(%l<issuer>) !! '';
    a-link-on-the-list($mark, ref-words(%l<ref>).fmt("%-{$w}s"), %l<operation>, %l<state> ~ $signed, %l<at>);
}

sub link-cmd(Out $o, Str $place, @a --> Int) is export {
    my $issuer = take-opt(@a, '--issuer') // '';
    my ($operation, $ref) = @a[0] // '', @a[1] // '';
    return $o.fail('operations link', SAY-THE-OPERATION-AND-THE-REFERENCE,
        FOR-EXAMPLE, '321 operations link pay 123.do:track/abc') if $operation eq '' || $ref eq '';
    my %r = parse-ref($ref);
    return $o.fail('operations link', %r<error>) if %r<error>;
    my %l = link-work($place, $operation, %r, by => %*ENV<USER> // '', via => 'a person', :$issuer);
    return $o.fail('operations link', %l<error>, SEE-THE-OPERATIONS-HERE, '321 operations') if %l<error>;
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $operation, 'active')); return 0 }
    my $for-whom = $issuer ne '' ?? for-work-it-signs($issuer) !! '';
    $o.say(header('operations link', "{ref-words(%r)} → $operation"), '',
        |now-linked($for-whom, $operation),
        |(%l<was> ?? ('', it-was-linked-before(%l<was>)) !! ()), '',
        next-text(SEE-THE-LINKS-HERE, '321 operations links'));
    0;
}

sub unlink-cmd(Out $o, Str $place, Str $how, @a --> Int) is export {
    my $issuer = take-opt(@a, '--issuer') // '';
    my $ref = @a[0] // return $o.fail("operations $how", SAY-THE-WORK-REFERENCE,
        FOR-EXAMPLE, "321 operations $how 123.do:track/abc");
    my %r = parse-ref($ref);
    return $o.fail("operations $how", %r<error>) if %r<error>;
    my %res = $how eq 'unlink'
        ?? unlink-work($place, %r, :$issuer)
        !! set-link-state($place, %r, $how eq 'suspend' ?? 'suspended' !! 'active', :$issuer);
    return $o.fail("operations $how", %res<error>, SEE-THE-LINKS-HERE, '321 operations links') if %res<error>;
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $how)); return 0 }
    $o.say(header("operations $how", ref-words(%r)), '', glyph('yes') ~ ' ' ~ what-the-link-does-now($how), '');
    0;
}

#| What a link unlinked, suspended or resumed does from now on.
my sub what-the-link-does-now(Str $how --> Str) {
    given $how {
        when 'unlink'  { NOW-UNLINKED }
        when 'suspend' { LINK-NOW-SUSPENDED }
        default        { LINK-NOW-RESUMED }
    }
}
