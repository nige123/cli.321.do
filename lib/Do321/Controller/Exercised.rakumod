# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Controller::Exercised;

#| What the hooks really did for a project: one small record per hook
#| call, kept under ~/.321/exercised, so that `321 iz4 status` can say
#| when the controller last checked work here and not only what is wired.
#|
#| A record is deliberately small: when, which harness and session, which
#| control, and the outcome.  No command, no file, no reason: those are
#| the hook's business at the moment, and nothing kept here is evidence
#| against a person later.  Recording never stops a hook: a line that
#| cannot be written is simply not there, and a status with no records
#| says nothing ran, never that something was wrong.
#|
#| Outcomes:
#|   checked      the controller answered, and the work went on
#|   refused      the controller answered, and kept the work back
#|   unanswered   the controller could not be asked
#|   delivered    the context was given (told, never checked)
#|
#| A hook that owed no question (a turn that could not have changed a
#| file) writes no record, so "last checked" always means the controller
#| really answered.

use Data::Native;
use Do321::JSON;
use Do321::Protocol;
use Do321::Controller;
use Do321::Settings;
use Do321::Words;

constant OUT-CHECKED    is export = 'checked';
constant OUT-REFUSED    is export = 'refused';
constant OUT-UNANSWERED is export = 'unanswered';
constant OUT-DELIVERED  is export = 'delivered';

sub outcomes(--> List) is export { (OUT-CHECKED, OUT-REFUSED, OUT-UNANSWERED, OUT-DELIVERED) }

#| Where a project's records live: one file per project, named by a digest
#| of the key (the IZ4's path, or the workspace when there is none).
sub exercised-file(IO::Path $home, Str $key --> IO::Path) is export {
    # The path as the filesystem has it: a hook that could not reach the
    # controller names the directory it was given, the controller names
    # the real one, and where a link lies between them both must agree.
    $home.add('exercised').add(sha256-hex($key.IO.absolute.IO.resolve.Str.encode).substr(0, 16) ~ '.ndjson');
}

#| The outcome to record for one hook call, from the controller's answer;
#| '' when there is nothing to record.
sub exercised-outcome(Str $control, Verdict $v --> Str) is export {
    return '' unless $v.asked;
    return OUT-UNANSWERED unless $v.ran;
    return OUT-DELIVERED if $control eq CTRL-AUTHORITATIVE-CONTEXT;
    $v.stops ?? OUT-REFUSED !! OUT-CHECKED;
}

#| Append one record: a whole line in one append, since several sessions
#| write at once.  Never throws and never holds the hook up: the hook's
#| answer is the same whether or not this line lands.
sub record-exercised(IO::Path $home, Str $key, Str $harness, Str $session, Str $control, Str $outcome) is export {
    return if $outcome eq '';
    my $f = exercised-file($home, $key);
    try {
        mkdir-private($home);
        mkdir-p($f.parent);
        my $fh = $f.open(:a);
        my %record =
            at      => now-stamp(),
            harness => $harness,
            session => $session,
            control => $control,
            outcome => $outcome;
        $fh.print(encode-json(%record) ~ "\n");
        $fh.close;
        prune($f);
    }
}

#| Keep the file to the window: once its oldest record is older than EXERCISED-DAYS,
#| everything older goes.  The first line says whether there is anything
#| to do, so the usual call reads one line.  A line another session
#| appends during the rare rewrite can be lost; that costs a count in a
#| status, never an answer.
sub prune(IO::Path $f) {
    my $first = try $f.open.lines.head;
    return without $first;
    my $oldest = at-of($first);
    my $since = now - EXERCISED-DAYS * 86400;
    my $none-is-old = $oldest.defined && $oldest >= $since;
    return if $none-is-old and $f.s < EXERCISED-BYTES;
    my @keep = $f.lines.grep({ my $t = at-of($_); $t.defined && $t >= $since });
    @keep = @keep.tail(EXERCISED-KEEP) if @keep.elems > EXERCISED-KEEP;
    $f.spurt(@keep.join("\n") ~ (@keep ?? "\n" !! ''));
}

#| A record's time as an Instant, or Nil.
sub at-of(Str $line) {
    my $r = try parse-json($line);
    return Nil unless $r ~~ Associative;
    my $t = try parse-time(($r<at> // '').Str);
    $t.defined ?? $t.Instant !! Nil;
}

#| What the records say for one harness: the counts of the last :days,
#| when the controller last answered, and how many calls since that answer
#| could not reach it.  An empty hash when the harness has no records.
#| It says a hook ran and what the controller answered, never that an
#| invariant held or the work is safe.
sub exercised-summary(IO::Path $home, Str $key, Str $harness, Int :$days = EXERCISED-DAYS --> Hash) is export {
    my $f = exercised-file($home, $key);
    return %() unless $f.f;
    my $since = now - $days * 86400;
    my %n = outcomes().map({ $_ => 0 });
    my ($answered, $latest, $unanswered-since) = '', '', 0;
    for $f.lines -> $l {
        my $r = try parse-json($l);
        next unless $r ~~ Associative;
        next unless ($r<harness> // '') eq $harness;
        next unless (%n{$r<outcome> // ''}:exists);
        my $at = ($r<at> // '').Str;
        my $t = try parse-time($at);
        next without $t;
        $latest = $at;
        if $r<outcome> eq OUT-CHECKED or $r<outcome> eq OUT-REFUSED { $answered = $at; $unanswered-since = 0 }
        elsif $r<outcome> eq OUT-UNANSWERED { $unanswered-since++ }
        %n{$r<outcome>}++ if $t.Instant >= $since;
    }
    return %() if $latest eq '';
    %(
        schema          => 'exercised.v1',
        days            => $days,
        |%n,
        lastAnswered    => $answered,
        latest          => $latest,
        unansweredSince => $unanswered-since,
    );
}

#| How long ago, in words read once: just now, 3 minutes ago, 2 hours ago,
#| 4 days ago.
sub ago-words(Str $iso --> Str) is export {
    my $t = try parse-time($iso);
    return '' without $t;
    my $s = (now - $t.Instant).Int max 0;
    return phrase('controller.only-just-now') if $s < 60;
    my ($n, $unit) = $s < 3600 ?? ($s div 60, 'minute') !! $s < 86400 ?? ($s div 3600, 'hour') !! ($s div 86400, 'day');
    phrase('controller.so-long-ago', :$n, :$unit);
}

#| The clause a status row adds after what is wired: what really happened.
#| Something to act on comes first; otherwise when the controller last
#| answered; '' when there is nothing to say.
sub exercised-words(%x, Str :$controller = phrase('controller.the-controller-unnamed') --> Str) is export {
    return '' unless %x;
    my $u = %x<unansweredSince> // 0;
    return phrase('controller.but-checks-could-not-reach', n => $u, :$controller) if $u > 0;
    return '' if (%x<lastAnswered> // '') eq '';
    phrase('controller.last-checked-so-long-ago', ago => ago-words(%x<lastAnswered>));
}

#| The counts as one row, for --verbose.
sub exercised-row(%x --> Str) is export {
    return '' unless %x;
    my @p = phrase('controller.so-many-checked', n => %x<checked>);
    @p.push(phrase('controller.so-many-kept-back', n => %x<refused>)) if %x<refused>;
    @p.push(phrase('controller.so-many-unanswered', n => %x<unanswered>)) if %x<unanswered>;
    my $latest = (%x<latest> // '') ne '' ?? phrase('controller.the-latest-was', ago => ago-words(%x<latest>)) !! '';
    phrase('controller.counted-in-the-last-days', counts => @p.join(', '), days => %x<days>) ~ $latest;
}
