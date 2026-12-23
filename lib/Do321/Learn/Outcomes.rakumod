# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Outcomes;

#| What came of a run: the outcome a person, a check or the run itself
#| gave it, and the place it was recorded in, kept beside the lessons.

use Do321::Run::Dir;
use Do321::Learn;
use Do321::Learn::Files;
use Do321::Learn::Words;
use Do321::Clock;
use Do321::Words;

sub outcomes-file(IO::Path $home --> IO::Path) is export { $home.add('learn').add('outcomes.ndjson') }

#| A run of a package issued elsewhere: the place it works in, and no
#| more, since what it was told is the issuer's to know.  A run already
#| noted is left as it was.
sub record-place(IO::Path $home, Str $run-id, Str :$agent = '', Str :$workspace = '') is export {
    return if $run-id eq '' or (runs-applied($home){$run-id}:exists);
    my $place = place-of($workspace);
    return if $place eq '';
    private-dir($home);
    private-dir($home.add('learn'));
    append-line(applied-file($home), %(
        runId => $run-id,
        agent => $agent,
        place => $place,
        at    => now-to-the-second(),
    ));
}

#| run id -> where it worked and what it was started with.
sub runs-applied(IO::Path $home --> Hash) is export {
    %( read-lines(applied-file($home)).map({ (.<runId> // '') => $_ }) );
}

#| The kind of issuer a run's package had, as the run's own files say
#| (its receipt, else what it was launched with), or '' when nothing
#| here says.  Unknown is not local.
sub run-issuer-kind(IO::Path $home, Str $run-id --> Str) is export {
    my $dir = $home.add('runs').add($run-id);
    for <receipt.json run.json work-package.json> -> $f {
        my $doc = read-doc($dir.add($f)) // next;
        my $kind = (($doc<issuer> // {})<kind> // '').Str;
        return $kind if $kind ne '';
    }
    '';
}

#| What a person or a work system says came of a run.  A run that
#| finished is not thereby accepted: until this is said, it is unknown.
#| `steers` and `answered` say what a person had to do while the run went
#| on (a work system that saw it says so): the words they steered it with,
#| and how many of its questions they answered.  Absent, it is unknown,
#| which is not the same as none.  `steered` is a count of steers whose
#| words stay with whoever reports them: counted, and never a lesson.
sub record-outcome(IO::Path $home, Str $run-id, Str $outcome, Str :$note = '', Str :$by = '',
                   :@steers, :$answered, :$steered, Str :$cause = '', :%judge --> Hash) is export {
    die phrase('learning.not-a-cause-of-an-outcome', causes => CAUSES.join(', '), :$cause)
        if $cause ne '' and not ($cause (elem) CAUSES);
    die phrase('learning.not-a-kind-of-judge', judges => JUDGES.join(', '), kind => %judge<kind>)
        if (%judge<kind> // '') ne '' and not (%judge<kind> (elem) JUDGES);
    private-dir($home);
    private-dir($home.add('learn'));
    my %o =
        schema  => SCHEMA-OUTCOME,
        runId   => $run-id,
        outcome => $outcome,
        note    => $note,
        by      => $by,
        at      => now-to-the-second();
    %o<cause> = $cause if $cause ne '';
    # what the judge said, as it said it: which conditions were met and
    # which not, and the rework it asks for; kept, never read as proof
    my %j = %judge.grep({ .value.defined && .value ne '' && !(.value ~~ Positional && !.value) });
    if %j {
        %o<judge> = %(
            |%j,
            |(%j<met> ?? (met => [ @(%j<met> // []) ]) !! ()),
            |(%j<unmet> ?? (unmet => [ @(%j<unmet> // []) ]) !! ()),
        );
    }
    my @s = @steers.map(*.Str.trim.subst(/\s+/, ' ', :g)).grep(* ne '');
    my $said = so(@steers || $answered.defined || $steered.defined);
    %o<steers> = @s.Array if $said;
    %o<answered> = ($answered // 0).Int if $said;
    %o<steered> = $steered.Int if $steered.defined;
    append-line(outcomes-file($home), %o);
    %o;
}

#| run id -> the last thing said of it.
sub run-outcomes(IO::Path $home --> Hash) is export {
    %( read-lines(outcomes-file($home)).map({ (.<runId> // '') => $_ }) );
}

#| Was this outcome the agent's own word on its own run?  It is kept and
#| shown as said, and it is never evidence: an agent does not pass its own
#| work, so it moves no lesson, no harness and no plan.
sub self-judged(%o --> Bool) is export { so %o<judge> ~~ Associative && (%o<judge><kind> // '') eq 'self' }

#| run id -> the last thing said of it by anyone but the agent itself: what
#| the sums may count.  A self-judged word said after a person's does not
#| displace the person's.
sub judged-outcomes(IO::Path $home --> Hash) is export {
    %( read-lines(outcomes-file($home)).grep({ !self-judged($_) }).map({ (.<runId> // '') => $_ }) )
}
