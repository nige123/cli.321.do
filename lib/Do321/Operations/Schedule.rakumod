# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Schedule;

use Do321::JSON;
use Do321::Protocol;
use Do321::Run::Dir;
use Do321::Sys;
use Do321::Operations;
use Do321::Words;
use Do321::Clock;

#| Future work is NEXT work with a time on it.  A step may say who runs it
#| (`run`: an agent and a request) and when (`schedule`: once at a time,
#| or every day at a time in a zone).  Nothing here wakes by itself: a
#| time kept in a file wakes no process.  `321 operations wake` starts what is
#| due, and something must call it: a person, or a line in their crontab
#| that `321 operations wake install` writes only when they say yes.
#|
#| What is due is decided without a model, in this order:
#|   held      a person held the step; nothing starts until it is released
#|   waiting   its time has not come
#|   claimed   this occurrence was already claimed, by this or another waker
#|   blocked   a step it waits on has no report that completed
#|   running   an action on it is in flight
#|   due       none of these
#|
#| An occurrence is claimed by creating its claim file, which fails if it
#| exists: two wakers never start the same occurrence.  A claim comes
#| before the start, so a waker that dies between the two leaves a claim
#| with no run: at most once, never twice, and said so.  A day missed is
#| not made up: only the latest occurrence runs, and the claim says how
#| many went by.  At a wake the run is built as any run is, under today's
#| trust and policy: nothing granted when the step was made carries over.

constant SCHEMA-CLAIM is export = 'schedule-claim.v1';
constant DONE-STATES  = <completed no_change>;

#| Seconds since the epoch for a wall-clock time in a zone, by the
#| system's zone database (GNU date).  UTC needs nothing.
sub epoch-at(Str $date, Str $time, Str $tz = 'UTC' --> Int) is export {
    return DateTime.new("{$date}T{$time}:00Z").posix if $tz eq 'UTC' | 'Z' | '';
    my $p = run 'date', '-d', "$date $time", '+%s', :out, :err, :env(%( |%*ENV, TZ => $tz ));
    my $o = $p.out.slurp(:close).trim;
    $p.err.slurp(:close);
    my $gave-a-number = $p.exitcode == 0 && $o ~~ /^ \d+ $/;
    die phrase('operations.schedule.the-time-could-not-be-read', :$date, :$time, zone => $tz) unless $gave-a-number;
    $o.Int;
}

#| The calendar date in a zone for a moment.
sub date-in(Int $epoch, Str $tz = 'UTC' --> Str) is export {
    return DateTime.new($epoch).yyyy-mm-dd if $tz eq 'UTC' | 'Z' | '';
    my $p = run 'date', '-d', "@$epoch", '+%F', :out, :err, :env(%( |%*ENV, TZ => $tz ));
    my $o = $p.out.slurp(:close).trim;
    $p.err.slurp(:close);
    $o;
}

#| A schedule as a person gives it, checked: `at` an ISO time with its
#| offset, or `every day` at HH:MM in a zone the system knows.
sub shape-schedule(Str :$at = '', Str :$every = '', Str :$time = '', Str :$tz = 'UTC' --> Hash) is export {
    if $at ne '' {
        return %( error => phrase('operations.schedule.at-or-every-not-both') ) if $every ne '';
        my $d = try DateTime.new($at);
        return %( error => phrase('operations.schedule.give-the-time-with-its-zone', :$at) ) without $d;
        return %( once => $d.utc.Str.subst(/\.\d+/, '') );
    }
    return %() if $every eq '';
    return %( error => phrase('operations.schedule.every-is-day-for-now', :$every) ) unless $every eq 'day';
    my $is-a-time-of-day = $time ~~ /^ (\d\d) ':' (\d\d) $/ && $0 < 24 && $1 < 60;
    return %( error => phrase('operations.schedule.time-is-hours-and-minutes', :$time) ) unless $is-a-time-of-day;
    # date(1) reads an unknown zone as UTC without a word: ask the zone files
    my $zones = (%*ENV<TZDIR> // '/usr/share/zoneinfo').IO;
    my $is-a-zone-here = $tz ~~ /^ <[A..Za..z0..9_+-]>+ ['/' <[A..Za..z0..9_+-]>+]* $/ && $zones.add($tz).f;
    return %( error => phrase('operations.schedule.not-a-zone-this-system-knows', zone => $tz) )
        if $tz ne 'UTC' and not $is-a-zone-here;
    %( every => 'day', :$time, :$tz );
}

# ------------------------------------------------------------ step state

my sub step-dir(Str $place, Str $name, Int $n --> IO::Path) {
    operations-kept-in($place).folder-of($name).step($n).dir;
}
my sub claims-dir(Str $place, Str $name, Int $n --> IO::Path) { step-dir($place, $name, $n).add('claims') }

sub held(Str $place, Str $name, Int $n --> Bool) is export { step-dir($place, $name, $n).add('held').e }
sub hold-step(Str $place, Str $name, Int $n, Str $by = '') is export {
    step-dir($place, $name, $n).add('held').spurt("$by {now-to-the-second()}\n");
}
#| Release a step: a hold is lifted, and an occurrence claimed whose run
#| could not start is let go, so the next wake tries it again.  A claim
#| whose run started is kept: that occurrence happened.
sub release-step(Str $place, Str $name, Int $n --> Int) is export {
    step-dir($place, $name, $n).add('held').unlink;
    my $d = claims-dir($place, $name, $n);
    return 0 unless $d.d;
    my $freed = 0;
    for $d.dir(test => / '.run.json' $ /) -> $r {
        my %run = (try parse-json($r.slurp)) // %();
        next unless %run<error>;
        $d.add($r.basename.subst('.run.json', '.json')).unlink;
        $r.unlink;
        $freed++;
    }
    $freed;
}

sub claims(Str $place, Str $name, Int $n --> List) is export {
    my $d = claims-dir($place, $name, $n);
    return () unless $d.d;
    $d.dir(test => / '.json' $ /).grep({ !.basename.ends-with('.run.json') }).sort.map({
        my %c = (try parse-json(.slurp)) // %();
        my $r = .parent.add(.basename.subst('.json', '.run.json'));
        %( |%c, |($r.e ?? (run => (try parse-json($r.slurp)) // %()) !! ()) );
    }).List;
}

#| The occurrence a step is at now: its slot name and when it fell due,
#| and how many earlier ones went by unclaimed.  Nil when none has come.
sub occurrence(%step, Int $now = time --> Hash) is export {
    my %s = %step<schedule> // return Nil;
    if %s<once> {
        my $t = DateTime.new(%s<once>).posix;
        return %( slot => 'once', at => $t, missed => 0 ) if $now >= $t;
        return %( next => $t );
    }
    my $tz = %s<tz> // 'UTC';
    my $today = date-in($now, $tz);
    my $t = epoch-at($today, %s<time>, $tz);
    my $created = DateTime.new(%step<created>).posix;
    if $now < $t {
        my $y = date-in($t - 86400, $tz);
        my $ty = epoch-at($y, %s<time>, $tz);
        return %( next => $t ) if $ty < $created;
        return %( slot => $y, at => $ty, missed => 0, next => $t );
    }
    return %( next => epoch-at(date-in($t + 86400, $tz), %s<time>, $tz) ) if $t < $created;
    %(
        slot   => $today,
        at     => $t,
        missed => 0,
        next   => epoch-at(date-in($t + 86400, $tz), %s<time>, $tz),
    );
}

#| Where a step stands, by the rules above, with the reason in words.
sub standing(Str $place, %operation, %step, Int $now = time --> Hash) is export {
    my $name = %operation<name>;
    my $n = %step<n>.Int;
    return stands('unscheduled', phrase('operations.schedule.no-one-is-set-to-run-it')) unless %step<run>;
    return stands('held', phrase('operations.schedule.a-person-held-it', step => "$name/$n"))
        if held($place, $name, $n);
    my %o = %step<schedule>
        ?? (occurrence(%step, $now) // %())
        !! %( slot => 'once', at => DateTime.new(%step<created>).posix, missed => 0 );
    return waiting-until(%o<next>) unless %o<slot>;
    my @c = claims($place, $name, $n);
    my %mine = @c.first({ .<slot> eq %o<slot> }) // %();
    return standing-when-claimed(%o, %mine, $name, $n) if %mine;
    for @(%step<after> // []) -> $a {
        my @t = reports($place, $name, $a.Int);
        my $has-completed = so @t && @t[*-1]<status> eq any(DONE-STATES);
        return stands('blocked', phrase('operations.schedule.it-waits-on-a-step-not-completed', step => "$name/$a"))
            unless $has-completed;
    }
    return stands('running', phrase('operations.schedule.an-action-on-it-is-in-flight'))
        if pending($place).first({ .<step> eq %step<address> });
    # a step to run once that someone has since done (a person, or a run
    # started by hand) is done: the wake does not do it again
    if %o<slot> eq 'once' and not %mine {
        my %done = done-since-it-was-set($place, $name, $n, %step);
        return stands('done', phrase('operations.schedule.done-since-it-was-set-to-run', report => %done<address>))
            if %done;
    }
    my $missed = %step<schedule> && %step<schedule><every> && @c
        ?? ((%o<at> - DateTime.new(@c[*-1]<at>).posix) / 86400).Int - 1 !! 0;
    my %when = slot => %o<slot>, at => %o<at>;
    stands('due', phrase('operations.schedule.due-now'), |%when, missed => max(0, $missed));
}

#| How a step stands, and why, with whatever else goes with that standing.
my sub stands(Str $state, Str $why, *%more --> Hash) { %( :$state, :$why, |%more ) }

#| A step whose time has not come: it waits, and says when its time is.
my sub waiting-until($next --> Hash) {
    stands('waiting', phrase('operations.schedule.its-time-is', when => DateTime.new($next).Str), :$next);
}

#| A step whose occurrence is already claimed: what came of the claim,
#| and when the next one falls.
my sub standing-when-claimed(%o, %mine, $name, $n --> Hash) {
    my $then = %o<next> ?? phrase('operations.schedule.and-the-next-is', when => DateTime.new(%o<next>).Str) !! '';
    my $how = how-the-claim-went(%mine, $name, $n);
    %(
        state => 'claimed',
        why   => phrase('operations.schedule.the-occurrence-is-claimed',
            slot => %o<slot>, how-it-went => $how,
            and-then => $then),
        slot  => %o<slot>,
        |(%o<next> ?? (next => %o<next>) !! ()),
    );
}

#| What became of a claim, in words: the run it started, or why none did.
my sub how-the-claim-went(%mine, $name, $n --> Str) {
    my $run = %mine<run>;
    return phrase('operations.schedule.claimed-and-no-run-recorded') unless $run;
    return phrase('operations.schedule.its-run-could-not-start', why => $run<error>, step => "$name/$n") if $run<error>;
    return phrase('operations.schedule.it-was-swept', report => $run<report>) if $run<swept>;
    phrase('operations.schedule.the-run-it-started', run-id => $run<runId>);
}

#| The report that did a step's work since it was set to run, if one did.
my sub done-since-it-was-set(Str $place, $name, $n, %step) {
    my $since = DateTime.new(%step<created>).posix;
    reports($place, $name, $n).first({
        .<status> eq any(DONE-STATES) && DateTime.new(.<recorded>).posix >= $since
    }) // %();
}

#| Claim one occurrence.  True for the one waker that made the claim.
sub claim(Str $place, Str $name, Int $n, %st --> Bool) is export {
    return False unless (%st<state> // '') eq 'due';
    return False unless %st<slot>;
    return False unless %st<at>.defined;
    my $d = claims-dir($place, $name, $n);
    $d.mkdir;
    my $f = $d.add("%st<slot>.json");
    my $tmp = $d.add(".tmp-{new-ulid()}");
    my %claim =
        schema  => SCHEMA-CLAIM,
        slot    => %st<slot>,
        at      => DateTime.new(%st<at>).Str,
        missed  => %st<missed> // 0,
        claimed => now-to-the-second(),
        pid     => my-pid();
    $tmp.spurt(encode-json(%claim) ~ "\n");
    my $ok = so try { $tmp.link($f.Str); True };
    $tmp.unlink;
    $ok;
}

sub record-start(Str $place, Str $name, Int $n, Str $slot, %what) is export {
    write-atomic(claims-dir($place, $name, $n).add("$slot.run.json"), encode-json(%what) ~ "\n");
}

#| Every step here that someone is set to run, with where it stands.
sub schedule-board(Str $place, Int $now = time --> List) is export {
    my @b;
    @b.append(board-rows($place, $_, $now)) for operations($place);
    @b.List;
}

#| The steps of one operation that someone is set to run, each with where
#| it stands.
my sub board-rows(Str $place, %t, Int $now --> List) {
    my @rows;
    for steps($place, %t<name>).grep(*<run>) -> %s {
        @rows.push(%( operation => %t, step => %s, |standing($place, %t, %s, $now) ));
    }
    @rows.List;
}

# ------------------------------------------------------------ the places a waker visits

#| The places that have something scheduled, kept in the home as paths
#| and nothing else, so one wake can visit them all.
sub places-file(IO::Path $home --> IO::Path) is export { $home.add('scheduled-places') }

sub scheduled-places(IO::Path $home --> List) is export {
    my $f = places-file($home);
    $f.e ?? $f.lines.grep({ $_ ne '' && .IO.d }).unique.List !! ();
}

sub note-place(IO::Path $home, Str $place) is export {
    return if $place eq any(scheduled-places($home));
    $home.mkdir;
    places-file($home).spurt("$place\n", :append);
}

# ------------------------------------------------------------ the wake mechanism

constant CRON-MARK is export = '# 321 operations wake';

sub crontab-bin(--> Str) { %*ENV<DO_321_CRONTAB> // 'crontab' }

#| The crontab as it is now, or Nil when there is no crontab to read.
sub crontab-now(--> Str) is export {
    my $p = try run crontab-bin(), '-l', :out, :err;
    return Str without $p;
    my $o = $p.out.slurp(:close);
    $p.err.slurp(:close);
    $p.exitcode == 0 ?? $o !! '';
}

sub wake-line(--> Str) is export {
    my @argv = runtime-argv().map({ .contains(' ') ?? "'$_'" !! $_ });
    "*/5 * * * * {@argv.join(' ')} --brief operations wake >/dev/null 2>&1 {CRON-MARK}";
}

#| Whether this machine wakes 321 to start what is due: only a line in
#| this person's crontab says yes.  Nothing else is claimed.
sub wake-installed(--> Bool) is export {
    my $c = crontab-now() // return False;
    so $c.lines.first(*.ends-with(CRON-MARK));
}

sub set-crontab(Str $text --> Str) {
    my $p = run crontab-bin(), '-', :in, :out, :err;
    $p.in.print($text);
    try { $p.in.close; Nil };
    $p.out.slurp(:close);
    my $e = $p.err.slurp(:close);
    $p.exitcode == 0 ?? '' !! ($e.trim || phrase('operations.schedule.crontab-refused-it'));
}

sub install-wake(--> Str) is export {
    my $c = crontab-now() // return phrase('operations.schedule.no-crontab-on-this-machine');
    return '' if $c.lines.first(*.ends-with(CRON-MARK));
    set-crontab($c ~ ($c eq '' || $c.ends-with("\n") ?? '' !! "\n") ~ wake-line() ~ "\n");
}

sub remove-wake(--> Str) is export {
    my $c = crontab-now() // return phrase('operations.schedule.no-crontab-on-this-machine');
    set-crontab($c.lines.grep({ !.ends-with(CRON-MARK) }).map({ "$_\n" }).join);
}
