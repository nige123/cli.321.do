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
use Do321::Words;

#| Issued work joins this place's operations only through these links: a
#| work system's reference (KIND:ID, opaque) tied to an operation by a person.
sub links-cmd(Out $o, Str $place --> Int) is export {
    my @l = work-links($place);
    if $o.json { $o.doc(%( schema => SCHEMA-WORK-LINKS, links => @l.Array )); return 0 }
    if $o.brief { $o.say(brief-line(ref-words(.<ref>), .<operation>, .<state>, .<at>)) for @l; return 0 }
    $o.say(header('operations links', how-many-links-here(@l.elems, place-name($place))), '');
    unless @l {
        $o.say(|phrases('operations.command.links.what-linking-a-reference-does'), '',
               next-text(phrase('operations.command.links.link-one'), '321 operations link OPERATION KIND:ID'));
        return 0;
    }
    my $w = @l.map({ ref-words(.<ref>).chars }).max;
    $o.say(link-line(%$_, $w)) for @l;
    $o.say('',
        next-text(phrase('operations.command.links.stop-one-joining-and-keep-it'), '321 operations suspend KIND:ID'));
    0;
}

#| One link on the list: its state, its reference padded to $w, its
#| operation, and who signs the work it brings.
my sub link-line(%l, Int $w --> Str) {
    my $mark = %l<state> eq 'active' ?? glyph('yes') !! '◫';
    my $signed = %l<issuer> ?? phrase('operations.command.links.its-work-is-signed-by', issuer => %l<issuer>) !! '';
    phrase('operations.command.links.a-link-on-the-list',
        :$mark, reference => ref-words(%l<ref>).fmt("%-{$w}s"), operation => %l<operation>,
        state => %l<state> ~ $signed, since => %l<at>);
}

sub link-cmd(Out $o, Str $place, @a --> Int) is export {
    my $issuer = take-opt(@a, '--issuer') // '';
    my ($operation, $ref) = @a[0] // '', @a[1] // '';
    return $o.fail('operations link', phrase('operations.command.links.say-the-operation-and-the-reference'),
        phrase('operations.command.for-example'), '321 operations link pay 123.do:track/abc')
        if $operation eq '' || $ref eq '';
    my %r = parse-ref($ref);
    return $o.fail('operations link', %r<error>) if %r<error>;
    my %l = link-work($place, $operation, %r, by => %*ENV<USER> // '', via => 'a person', :$issuer);
    return $o.fail('operations link', %l<error>, phrase('operations.command.see-the-operations-here'), '321 operations')
        if %l<error>;
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $operation, 'active')); return 0 }
    my $for-whom = $issuer ne '' ?? phrase('operations.command.links.for-work-it-signs', :$issuer) !! '';
    $o.say(header('operations link', "{ref-words(%r)} → $operation"), '',
        |now-linked($for-whom, $operation),
        |(%l<was> ?? ('', phrase('operations.command.links.it-was-linked-before', operation => %l<was>)) !! ()), '',
        next-text(phrase('operations.command.links.see-the-links-here'), '321 operations links'));
    0;
}

sub unlink-cmd(Out $o, Str $place, Str $how, @a --> Int) is export {
    my $issuer = take-opt(@a, '--issuer') // '';
    my $ref = @a[0] // return $o.fail("operations $how", phrase('operations.command.links.say-the-work-reference'),
        phrase('operations.command.for-example'), "321 operations $how 123.do:track/abc");
    my %r = parse-ref($ref);
    return $o.fail("operations $how", %r<error>) if %r<error>;
    my %res = $how eq 'unlink'
        ?? unlink-work($place, %r, :$issuer)
        !! set-link-state($place, %r, $how eq 'suspend' ?? 'suspended' !! 'active', :$issuer);
    if %res<error> {
        return $o.fail("operations $how",
            %res<error>, phrase('operations.command.links.see-the-links-here'), '321 operations links');
    }
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $how)); return 0 }
    $o.say(header("operations $how", ref-words(%r)), '', glyph('yes') ~ ' ' ~ what-the-link-does-now($how), '');
    0;
}

#| What a link unlinked, suspended or resumed does from now on.
my sub what-the-link-does-now(Str $how --> Str) {
    given $how {
        when 'unlink'  { phrase('operations.command.links.now-unlinked') }
        when 'suspend' { phrase('operations.command.links.link-now-suspended') }
        default        { phrase('operations.command.links.link-now-resumed') }
    }
}
