# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Steering;

#| What a person types while a run is on, made into directives.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::CLI::Wire;

sub local-directive(Str $package-id, Int $seq, Str $kind, Str $text, Str $reason, Str $issuer --> Hash) is export {
    my $user = %*ENV<USER> // '';
    my %d = doc('WorkDirective',
        schema      => SCHEMA-WORK-DIRECTIVE,
        directiveId => 'local-' ~ new-ulid(),
        packageId   => $package-id,
        seq         => $seq,
        issuer      => {
            kind => 'local',
            id   => "$user/$issuer",
        },
        issuedAt    => now-stamp(),
        kind        => $kind,
        payload     => {
            text   => $text,
            reason => $reason,
        },
    );
    %d<digest> = directive-digest(%d);
    %d;
}

#| Terminal lines as local directives.
sub read-steering(Cancel $ctx, LineSource $in, Mailbox $ch, Str $package-id) is export {
    my $seq = 0;
    loop {
        last if $ctx.done;
        my $l = $in.next;
        last without $l;
        my $line = $l.trim;
        next if $line eq '';
        $seq++;
        my %d = the-directive-typed($package-id, $seq, $line);
        $ch.send(%d, :cancel($ctx));
    }
}

#| What a line typed at the terminal asks for: a pause, a resume, a stop,
#| or words to steer the run by.
my sub the-directive-typed(Str $package-id, Int $seq, Str $line --> Hash) {
    my %d = do given $line {
        when '/pause'  { local-directive($package-id, $seq, DIRECTIVE-PAUSE, '', '', 'terminal') }
        when '/resume' { local-directive($package-id, $seq, DIRECTIVE-RESUME, '', '', 'terminal') }
        when '/stop'   { local-directive($package-id, $seq, DIRECTIVE-STOP, '', 'stopped at the terminal', 'terminal') }
        default        { local-directive($package-id, $seq, DIRECTIVE-STEER, $line, '', 'terminal') }
    };
    %d;
}
