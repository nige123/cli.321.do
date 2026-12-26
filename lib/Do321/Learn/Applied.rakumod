# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Applied;

use Do321::Run::Dir;
use Do321::Clock;
use Do321::Learn::Files;

#| What a run was started knowing: kept in ~/.321/learn/applied.ndjson,
#| a line for each run built on this machine.

sub applied-file(IO::Path $home --> IO::Path) is export { $home.add('learn').add('applied.ndjson') }

#| A run built on this machine: the place it works in, and the lessons
#| and skills it was started with.  The lessons that were for its work
#| are kept apart from those it was told: one past the cap was eligible
#| and not supplied, and only what was supplied can have helped.
sub record-applied(IO::Path $home, Str $run-id, Str :$agent = '', Str :$place = '', Str :$harness = '',
                   :@lessons, :@skills, :@eligible) is export {
    my $nothing-to-say = $place eq '' && @lessons.elems == 0 && @skills.elems == 0;
    return if $nothing-to-say;
    private-dir($home);
    private-dir($home.add('learn'));
    append-line(applied-file($home), %(
        runId   => $run-id,
        agent   => $agent,
        place   => $place,
        harness => $harness,
        lessons => [ |@lessons ],
        |(@eligible ?? (eligible => [ |@eligible ]) !! ()),
        skills  => [ |@skills ],
        at      => now-to-the-second(),
    ));
}
