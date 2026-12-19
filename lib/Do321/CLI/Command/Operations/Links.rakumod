unit module Do321::CLI::Command::Operations::Links;

#| `321 operations link`: issued work joins an operation only through a
#| link a person made.

use Do321::Screen::Look;
use Do321::Learn;
use Do321::Operations;
use Do321::Operations::WorkLinks;
use Do321::Trust::Issuers;
use Do321::CLI::Command::Operations::Answer;

#| Issued work joins this place's operations only through these links: a
#| work system's reference (KIND:ID, opaque) tied to an operation by a person.
sub links-cmd(Out $o, Str $place --> Int) is export {
    my @l = work-links($place);
    if $o.json { $o.doc(%( schema => SCHEMA-WORK-LINKS, links => @l.Array )); return 0 }
    if $o.brief { $o.say(brief-line(ref-words(.<ref>), .<operation>, .<state>, .<at>)) for @l; return 0 }
    $o.say(header('operations links', @l ?? many-of(@l.elems, 'link') !! "none in {place-name($place)}"), '');
    unless @l {
        $o.say('Work issued elsewhere runs as issued and is told nothing of this place. '
                   ~ 'Linking its reference to an operation',
               'lets it run on a step there, told what earlier work found, beside the package; it grants nothing.', '',
               next-text('link one', '321 operations link OPERATION KIND:ID'));
        return 0;
    }
    my $w = @l.map({ ref-words(.<ref>).chars }).max;
    $o.say(link-line(%$_, $w)) for @l;
    $o.say('', next-text('stop one joining, keeping it', '321 operations suspend KIND:ID'));
    0;
}

#| One link on the list: its state, its reference padded to $w, its
#| operation, and who signs the work it brings.
my sub link-line(%l, Int $w --> Str) {
    my $mark = %l<state> eq 'active' ?? glyph('yes') !! '◫';
    my $signed = %l<issuer> ?? ", signed by %l<issuer>" !! '';
    "  $mark {ref-words(%l<ref>).fmt("%-{$w}s")}  {%l<operation>}  {%l<state>}$signed, since {%l<at>}";
}

sub link-cmd(Out $o, Str $place, @a --> Int) is export {
    my $issuer = take-opt(@a, '--issuer') // '';
    my ($operation, $ref) = @a[0] // '', @a[1] // '';
    return $o.fail('operations link', 'say the operation and the work reference',
        'for example', '321 operations link pay 123.do:track/abc') if $operation eq '' || $ref eq '';
    my %r = parse-ref($ref);
    return $o.fail('operations link', %r<error>) if %r<error>;
    my %l = link-work($place, $operation, %r, by => %*ENV<USER> // '', via => 'a person', :$issuer);
    return $o.fail('operations link', %l<error>, 'see the operations here', '321 operations') if %l<error>;
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $operation, 'active')); return 0 }
    my $for-whom = $issuer ne '' ?? ", for work $issuer signs" !! '';
    $o.say(header('operations link', "{ref-words(%r)} → $operation"), '',
        "{glyph('yes')} Linked$for-whom. Work issued with this reference now runs on a new step of $operation, "
            ~ 'told what earlier work',
        'there found, beside the package and never in it. It grants nothing; its receipt names the step, '
            ~ 'not what it was told.',
        |(%l<was> ?? ('', "It was linked to %l<was> before.") !! ()), '',
        next-text('see the links here', '321 operations links'));
    0;
}

sub unlink-cmd(Out $o, Str $place, Str $how, @a --> Int) is export {
    my $issuer = take-opt(@a, '--issuer') // '';
    my $ref = @a[0] // return $o.fail("operations $how", 'say the work reference',
        'for example', "321 operations $how 123.do:track/abc");
    my %r = parse-ref($ref);
    return $o.fail("operations $how", %r<error>) if %r<error>;
    my %res = $how eq 'unlink'
        ?? unlink-work($place, %r, :$issuer)
        !! set-link-state($place, %r, $how eq 'suspend' ?? 'suspended' !! 'active', :$issuer);
    return $o.fail("operations $how", %res<error>, 'see the links here', '321 operations links') if %res<error>;
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $how)); return 0 }
    $o.say(header("operations $how", ref-words(%r)), '', glyph('yes') ~ ' ' ~ what-the-link-does-now($how), '');
    0;
}

#| What a link unlinked, suspended or resumed does from now on.
my sub what-the-link-does-now(Str $how --> Str) {
    given $how {
        when 'unlink'  {
            'Unlinked. Work issued with it runs as issued, told nothing of this place. Its reports stay where they are.'
        }
        when 'suspend' { 'Suspended. Work issued with it is told nothing here until you resume it; the link is kept.' }
        default        { 'Resumed. Work issued with it runs on its operation again.' }
    }
}
