unit module Do321::TrackCmds;

use Do321::JSON;
use Do321::Look;
use Do321::Learn;
use Do321::RunDir;
use Do321::Tracks;
use Do321::Careometer;
use Do321::Handoff;
use Do321::Schedule;
use Do321::Sweep;
use Do321::Sys;
use Do321::WorkLinks;
use Do321::Issuers;

#| The words `321 tracks` and `321 trails`: the screens over Do321::Tracks.
#| The place is the repository the command is typed in; outside one there
#| are no tracks.  `--json` gives the document, `--brief` one record per
#| line; a single part of a trail (`#summary`) is printed alone, for the
#| program that asked for just that much.

constant EXIT-USAGE = 64;
constant EXIT-FOUND = 1;

my class Out {
    has $.w;
    has $.e;
    has Bool $.json;
    has Bool $.brief;
    method say(*@l) { $!w.say($_) for @l }
    method doc(%d) { $!w.say(encode-json-pretty(%d)) }
    method fail(Str $cmd, Str $m, Str $advice = '', Str $example = '' --> Int) {
        $!e.say("321 $cmd: $m");
        $!e.say(next-text($advice, $example)) if $advice ne '' && !$!brief;
        EXIT-USAGE;
    }
}

#| Pull `--name VALUE` out of the words; the rest stay in order.
my sub take-opt(@a, Str $flag --> Str) {
    my $i = @a.first(* eq $flag, :k) // return Str;
    my $v = @a[$i + 1] // '';
    @a.splice($i, 2);
    $v;
}

my sub steps-word(Int $n --> Str) { many-of($n, 'step') }

sub tracks-command($env, Str $place, @args, Bool :$json = False, Bool :$brief = False, IO::Path :$home = home-dir() --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! 'list';
    return $o.fail('tracks', "it is list, new, step, use, show, horizon, due, wake, hold, release, link, links, unlink, suspend or resume, not '$sub'", 'see what each does', '321 help tracks')
        unless $sub eq any(<list new step use show horizon due wake hold release link links unlink suspend resume>);
    return $o.fail('tracks', 'a track lives in a repository, and this directory is in none',
        'work from inside the repository, or name it', '321 --workspace <repo> tracks') if $place eq '' && $sub ne 'list' | 'wake';
    given $sub {
        when 'list' { list-tracks($o, $place) }
        when 'new'  { new-track-cmd($o, $place, @a) }
        when 'step' { new-step-cmd($o, $place, @a, $home) }
        when 'due'  { due-cmd($o, $place) }
        when 'wake' { wake-cmd($o, $place, $home, @a) }
        when 'hold' | 'release' { hold-cmd($o, $place, $sub, @a) }
        when 'use'  { use-cmd($o, $place, @a) }
        when 'show' { show-cmd($o, $place, @a) }
        when 'horizon' { horizon-cmd($o, $place, @a) }
        when 'links'   { links-cmd($o, $place) }
        when 'link'    { link-cmd($o, $place, @a) }
        when 'unlink' | 'suspend' | 'resume' { unlink-cmd($o, $place, $sub, @a) }
    }
}

#| Issued work joins this place's tracks only through these links: a
#| work system's reference (KIND:ID, opaque) tied to a track by a person.
my sub links-cmd(Out $o, Str $place --> Int) {
    my @l = work-links($place);
    if $o.json { $o.doc(%( schema => SCHEMA-WORK-LINKS, links => @l.Array )); return 0 }
    if $o.brief { $o.say(brief-line(ref-words(.<ref>), .<track>, .<state>, .<at>)) for @l; return 0 }
    $o.say(header('tracks links', @l ?? many-of(@l.elems, 'link') !! "none in {place-name($place)}"), '');
    unless @l {
        $o.say('Work issued elsewhere runs as issued and is told nothing of this place. Linking its reference to a track',
               'lets it run on a step there, told what earlier work found, beside the package; it grants nothing.', '',
               next-text('link one', '321 tracks link TRACK KIND:ID'));
        return 0;
    }
    my $w = @l.map({ ref-words(.<ref>).chars }).max;
    for @l -> %l {
        $o.say("  {%l<state> eq 'active' ?? glyph('yes') !! '◫'} {ref-words(%l<ref>).fmt("%-{$w}s")}  {%l<track>}  {%l<state>}{%l<issuer> ?? ", signed by %l<issuer>" !! ''}, since {%l<at>}");
    }
    $o.say('', next-text('stop one joining, keeping it', '321 tracks suspend KIND:ID'));
    0;
}

my sub link-cmd(Out $o, Str $place, @a --> Int) {
    my $issuer = take-opt(@a, '--issuer') // '';
    my ($track, $ref) = @a[0] // '', @a[1] // '';
    return $o.fail('tracks link', 'say the track and the work reference', 'for example', '321 tracks link pay 123.do:track/abc') if $track eq '' || $ref eq '';
    my %r = parse-ref($ref);
    return $o.fail('tracks link', %r<error>) if %r<error>;
    my %l = link-work($place, $track, %r, by => %*ENV<USER> // '', via => 'a person', :$issuer);
    return $o.fail('tracks link', %l<error>, 'see the tracks here', '321 tracks') if %l<error>;
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $track, 'active')); return 0 }
    $o.say(header('tracks link', "{ref-words(%r)} → $track"), '',
        "{glyph('yes')} Linked{$issuer ne '' ?? ", for work $issuer signs" !! ''}. Work issued with this reference now runs on a new step of $track, told what earlier work",
        'there found, beside the package and never in it. It grants nothing; its receipt names the step, not what it was told.',
        |(%l<was> ?? ('', "It was linked to %l<was> before.") !! ()), '',
        next-text('see the links here', '321 tracks links'));
    0;
}

my sub unlink-cmd(Out $o, Str $place, Str $how, @a --> Int) {
    my $issuer = take-opt(@a, '--issuer') // '';
    my $ref = @a[0] // return $o.fail("tracks $how", 'say the work reference', 'for example', "321 tracks $how 123.do:track/abc");
    my %r = parse-ref($ref);
    return $o.fail("tracks $how", %r<error>) if %r<error>;
    my %res = $how eq 'unlink' ?? unlink-work($place, %r, :$issuer) !! set-link-state($place, %r, $how eq 'suspend' ?? 'suspended' !! 'active', :$issuer);
    return $o.fail("tracks $how", %res<error>, 'see the links here', '321 tracks links') if %res<error>;
    if $o.brief || $o.json { $o.say(brief-line(ref-words(%r), $how)); return 0 }
    $o.say(header("tracks $how", ref-words(%r)), '', glyph('yes') ~ ' ' ~ do given $how {
        when 'unlink'  { 'Unlinked. Work issued with it runs as issued, told nothing of this place. Its trails stay where they are.' }
        when 'suspend' { 'Suspended. Work issued with it is told nothing here until you resume it; the link is kept.' }
        default        { 'Resumed. Work issued with it runs on its track again.' }
    }, '');
    0;
}

#| What a run on a step would be told now, and why: the Careometer's
#| choice and the compiler's lines, without running anything.
my sub horizon-cmd(Out $o, Str $place, @a --> Int) {
    my @named;
    while (my $r = take-opt(@a, '--recall')).defined { @named.push($r) }
    my $budget = (take-opt(@a, '--budget') // DEFAULT-BUDGET).Int;
    my $where = @a.shift // do { my %c = current($place); %c<step> ?? "%c<track>/%c<step>" !! Str };
    return $o.fail('tracks horizon', 'say which step', 'for example', '321 tracks horizon paydance/2') without $where;
    my %c = compile-handoff($place, $where, :@named, :$budget);
    return $o.fail('tracks horizon', %c<error>, 'see the tracks here', '321 tracks') if %c<error>;
    my %m = %c<manifest>;
    if $o.json { $o.doc(%( |%m, lines => %c<lines>, instruction => %c<instruction> )); return 0 }
    if $o.brief { $o.say(brief-line(.<why>, .<level>, .<tokens>, .<address>)) for @(%m<selected>); return 0 }
    my $s = %m<step>.subst('local/track/', '');
    $o.say(header('tracks horizon', %m<step>), '', row-lines('for', %m<objective>).join("\n"), '');
    if %m<selected> {
        $o.say("  DONE  {.<address>.subst('local/track/', '')}  {.<level>}, {.<tokens>} tokens: {.<why>.subst('-', ' ')}" ~ (.<mandatory> ?? ', always kept' !! '')) for @(%m<selected>);
    }
    else { $o.say('  DONE  nothing earlier work left bears on it yet') }
    $o.say("  NOW   {many-of(%m<inFlight>, 'other action')} in flight here");
    $o.say("  NEXT  {many-of(%m<next>, 'thing')} to be aware of, not to do");
    $o.say('');
    $o.say(row-lines('left out', %m<omitted>.map({ "{.<address>.subst('local/track/', '')}: {.<why>}" }).join('; ')).join("\n")) if %m<omitted>;
    $o.say(row-lines('problems', %m<problems>.join('; ')).join("\n")) if %m<problems>;
    $o.say(row-lines('size', "about {%m<tokens>} tokens of a budget of {%m<budget>} ({%m<tokenBasis>}), from {many-of(%m<considered>, 'trail')} considered").join("\n"));
    $o.say(row-lines('took', "{%m<compileMs>}ms").join("\n"));
    $o.say(row-lines('always', 'the project\'s IZ4, the done conditions and the authority are told whole by the runtime, never by this').join("\n"), '');
    $o.say(next-text('run it on this step', "321 --step $s <agent> <request...>"));
    0;
}

my sub list-tracks(Out $o, Str $place --> Int) {
    my @t = tracks($place);
    my %cur = current($place);
    my @rows = @t.map(-> %t {
        my @s = steps($place, %t<name>);
        my @tr = @s.map({ |trails($place, %t<name>, .<n>) });
        %( address => %t<address>, kind => %t<kind>, title => %t<title> // '', steps => @s.elems, trails => @tr.elems,
           latest => (@tr ?? @tr.max(*<recorded>)<headline> !! '') );
    });
    if $o.json { $o.doc(%( schema => '321-tracks/1', place => ($place || Nil), current => (%cur<track> ?? track-address(%cur<track>) !! Nil), tracks => @rows )); return 0 }
    if $o.brief { $o.say(brief-line(.<address>, .<kind>, .<steps>, .<trails>, .<latest>)) for @rows; return 0 }
    if $place eq '' {
        $o.say(header('tracks', 'no repository here'), '',
            'A track is kept in the repository its work is done in, under .321/tracks. This directory is in none.', '',
            next-text('see a repository\'s tracks', '321 --workspace <repo> tracks'));
        return 0;
    }
    unless @rows {
        $o.say(header('tracks', "none yet in {place-name($place)}"), '',
            'A track is what agent work here set out to do, step by step. Each action leaves a trail on its step,',
            'so later work starts knowing what earlier work found.', '',
            next-text('start one', '321 tracks new NAME --title "what it is for"'));
        return 0;
    }
    $o.say(header('tracks', "{@rows.elems} in {place-name($place)}"), '');
    my $w = @rows.map(*<address>.chars).max;
    for @rows -> %r {
        $o.say(sprintf("  %-{$w}s  %-8s  %-9s %-10s %s", %r<address>, %r<kind>, steps-word(%r<steps>), many-of(%r<trails>, 'trail'), %r<latest> || %r<title>));
    }
    $o.say('');
    $o.say(row-lines('in use', track-address(%cur<track>) ~ (%cur<step> ?? "/%cur<step>" !! '')).join("\n"), '') if %cur<track>;
    $o.say(next-text('see a track\'s steps', "321 tracks show {@rows[0]<address>.subst('local/track/', '')}"));
    0;
}

my sub new-track-cmd(Out $o, Str $place, @a --> Int) {
    my $title = take-opt(@a, '--title') // '';
    my $agent = take-opt(@a, '--personal');
    my $name = @a.shift // return $o.fail('tracks new', 'a track needs a name', 'name it', '321 tracks new paydance --title "invoice validation"');
    my %t = (try new-track($place, $name, :$title, kind => ($agent.defined ?? 'personal' !! 'work'), agent => $agent // '')) // return $o.fail('tracks new', ~$!.message);
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(%t<address>); return 0 }
    $o.say(header('tracks new', %t<address>), '',
        "{glyph('yes')} Started {%t<address>}" ~ (%t<kind> eq 'personal' ?? ", {%t<agent>}'s own track" !! '') ~ '. Its name is its address for life.', '',
        next-text('give it a first step', "321 tracks step $name \"what this step is for\""));
    0;
}

my sub new-step-cmd(Out $o, Str $place, @a, IO::Path $home --> Int) {
    my $after = take-opt(@a, '--after');
    my $agent = take-opt(@a, '--agent');
    my $request = take-opt(@a, '--request');
    my %sched = shape-schedule(at => take-opt(@a, '--at') // '', every => take-opt(@a, '--every') // '',
                               time => take-opt(@a, '--time') // '', tz => take-opt(@a, '--tz') // 'UTC');
    my @grants;
    while (my $gr = take-opt(@a, '--grant')).defined { @grants.push($gr) }
    my @leases;
    while (my $ls = take-opt(@a, '--lease')).defined { @leases.push($ls) }
    my $isolate = so @a.first('--isolate');
    @a = @a.grep(* ne '--isolate');
    my $sweep = take-opt(@a, '--sweep');
    my $schema = take-opt(@a, '--schema');
    return $o.fail('tracks step', '--sweep runs no agent: give one or the other') if $sweep.defined && $agent.defined;
    return $o.fail('tracks step', %sched<error>) if %sched<error>;
    return $o.fail('tracks step', 'a time to run needs someone to run it: give --agent, or --sweep', 'for example', '321 tracks step n1on "sweep" --sweep all --every day --time 02:00') if %sched && !$agent.defined && !$sweep.defined;
    my $where = @a.shift // return $o.fail('tracks step', 'say which track, and what the step is for', 'for example', '321 tracks step paydance "find why duplicates get through"');
    my $objective = @a.join(' ');
    my %r = resolve($place, $where);
    return $o.fail('tracks step', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return $o.fail('tracks step', "%r<address> is a %r<kind>; a step is added to a track") unless %r<kind> eq 'track';
    my %run = $sweep.defined ?? %( agent => '321 sweep', sweep => $sweep ) !! $agent.defined ?? %( agent => $agent, request => ($request // $objective), |(@grants ?? (grants => @grants) !! ()), |(@leases ?? (leases => @leases) !! ()), |($schema.defined ?? (schema => $schema) !! ()), |($isolate ?? (isolate => True) !! ()) ) !! %();
    my %s = (try new-step($place, %r<track><name>, $objective, |($after ?? (after => $after.split(',')) !! ()), :%run, schedule => %sched)) // return $o.fail('tracks step', ~$!.message);
    note-place($home, $place) if %run;
    if $o.json { $o.doc(%s); return 0 }
    if $o.brief { $o.say(%s<address>); return 0 }
    my $when = !%run ?? '' !! %sched<once> ?? "%run<agent> runs it at %sched<once>" !! %sched<every> ?? "%run<agent> runs it every day at %sched<time> %sched<tz>" !! "%run<agent> runs it at the next wake";
    $o.say(header('tracks step', %s<address>), '', "{glyph('yes')} %s<objective>" ~ ($when ne '' ?? ". $when, once what it waits on is done." !! ''), '');
    if %run && !wake-installed() {
        $o.say(row-lines('wakes', 'nothing on this machine wakes 321 yet: it starts when 321 tracks wake is run').join("\n"), '');
        $o.say(next-text('let this machine wake it every five minutes', '321 tracks wake install'));
    }
    elsif %run { $o.say(next-text('see what is due', '321 tracks due')) }
    else { $o.say(next-text('run it, told its horizon', "321 --step {%r<track><name>}/%s<n> <agent> <request...>")) }
    0;
}

my sub when-text(%b --> Str) {
    %b<step><schedule>
        ?? (%b<step><schedule><once> ?? "once at %b<step><schedule><once>" !! "daily %b<step><schedule><time> %b<step><schedule><tz>")
        !! 'at the next wake';
}

my sub due-cmd(Out $o, Str $place --> Int) {
    my @b = schedule-board($place);
    if $o.json { $o.doc(%( schema => '321-tracks-due/1', wakes => wake-installed(), steps => @b.map({ %( address => .<step><address>, state => .<state>, why => .<why>, agent => .<step><run><agent>, when => when-text($_) ) }) )); return 0 }
    if $o.brief { $o.say(brief-line(.<state>, .<step><address>, .<step><run><agent>, .<why>)) for @b; return 0 }
    $o.say(header('tracks due', @b ?? "{@b.grep(*<state> eq 'due').elems} of {@b.elems} due now" !! 'nothing scheduled here'), '');
    for @b -> %b {
        $o.say(sprintf("  %-9s %s  %s, %s", %b<state>, %b<step><address>.subst('local/track/', ''), %b<step><run><agent>, when-text(%b)));
        $o.say("            {%b<why>}") unless %b<state> eq 'due';
    }
    $o.say('') if @b;
    $o.say(row-lines('wakes', wake-installed() ?? 'every five minutes, by a line in your crontab' !! 'nothing wakes 321 on this machine: what is due starts when 321 tracks wake is run').join("\n"), '');
    $o.say(@b.first(*<state> eq 'due') ?? next-text('start what is due', '321 tracks wake') !! wake-installed() ?? next-text('see a step', '321 tracks show TRACK/STEP') !! next-text('let this machine wake it', '321 tracks wake install'));
    0;
}

my sub hold-cmd(Out $o, Str $place, Str $how, @a --> Int) {
    my $where = @a.shift // return $o.fail("tracks $how", 'say which step', 'for example', "321 tracks $how n1on/1");
    my %r = resolve($place, $where);
    return $o.fail("tracks $how", %r<error>) if %r<error>;
    return $o.fail("tracks $how", "%r<address> is a %r<kind>; a step is held") unless %r<kind> eq 'step';
    my $freed = $how eq 'hold' ?? hold-step($place, %r<track><name>, %r<step><n>.Int, %*ENV<USER> // '') && 0 !! release-step($place, %r<track><name>, %r<step><n>.Int);
    if $o.brief || $o.json { $o.say(%r<address>); return 0 }
    $o.say(header("tracks $how", %r<address>), '',
        $how eq 'hold' ?? "{glyph('yes')} Held. Nothing on it starts until you release it; what is running is not stopped (321 stop does that)."
                       !! "{glyph('yes')} Released{$freed ?? ', and the start that failed is let go' !! ''}. It starts at the next wake once it is due.", '');
    0;
}

#| Start what is due, here and in every place with something scheduled.
#| Each occurrence is claimed first, and only by one waker.  A run is
#| started as `321 start --step` starts one: under today's trust.
my sub wake-cmd(Out $o, Str $place, IO::Path $home, @a --> Int) {
    my $how = @a.shift // '';
    given $how {
        when 'status' {
            my $on = wake-installed();
            if $o.json { $o.doc(%( schema => '321-wake/1', installed => $on, line => wake-line(), places => scheduled-places($home) )); return 0 }
            if $o.brief { $o.say($on ?? 'installed' !! 'not-installed'); return 0 }
            $o.say(header('tracks wake', $on ?? 'this machine wakes 321 every five minutes' !! 'nothing wakes 321 on this machine'), '');
            $o.say(row-lines('places', scheduled-places($home).join(', ') || 'none has anything scheduled').join("\n"), '');
            $o.say($on ?? next-text('stop it', '321 tracks wake remove') !! next-text('let it', '321 tracks wake install'));
            return 0;
        }
        when 'install' | 'remove' {
            unless so @a.first('--yes') {
                $o.say(header("tracks wake $how", 'your crontab'), '',
                    $how eq 'install' ?? "This adds one line to your crontab, so this machine starts what is due every five minutes:" !! 'This takes the line 321 added out of your crontab.',
                    '', "  {wake-line()}", '', next-text('do it', "321 tracks wake $how --yes"));
                return 0;
            }
            my $why = $how eq 'install' ?? install-wake() !! remove-wake();
            return $o.fail("tracks wake $how", $why) if $why ne '';
            $o.say($how eq 'install' ?? "{glyph('yes')} This machine now starts what is due every five minutes. 321 tracks wake remove stops it."
                                      !! "{glyph('yes')} Nothing on this machine wakes 321 now.");
            return 0;
        }
        when '' { }
        default { return $o.fail('tracks wake', "it is wake, wake status, wake install or wake remove, not '$how'") }
    }
    my @places = ($place ne '' ?? ($place,) !! ()).Slip, |scheduled-places($home);
    my @started;
    my @recovered;
    for @places.unique -> $p {
        # what died on a step is recorded first, so the step is not left looking busy
        @recovered.append(reconcile-pending($p, :$home).map({ %( place => $p, text => $_ ) }));
        for schedule-board($p).grep(*<state> eq 'due') -> %b {
            my ($name, $n) = %b<track><name>, %b<step><n>.Int;
            next unless claim($p, $name, $n, %b);
            my %run = %b<step><run>;
            if %run<sweep>.defined {
                # Sweep is the runtime's own work: no agent, no model, a trail all the same
                my @r = sweep($p, track => (%run<sweep> eq 'all' | '' ?? '' !! %run<sweep>));
                my @made = @r.grep(*<address>);
                my @same = @r.grep(*<unchanged>);
                my %t = (try add-trail($p, $name, $n, %( headline => @made ?? "swept: {many-of(@made.elems, 'digest')} made" !! 'swept: nothing new',
                    summary => (|@made.map({ "{.<address>}: {.<headline>}" }), |@r.grep(*<error>).map({ "{.<track>}: {.<error>}" }),
                                |(@same ?? ("{many-of(@same.elems, 'track')} had nothing new to consolidate",) !! ())).join("\n"),
                    digests => @made.map(*<address>).Array,
                    status => (@r.first(*<error>) ?? 'failed' !! @made ?? 'completed' !! 'no_change'), by => %( kind => 'runtime', name => '321 sweep' ) ))) // %();
                my %what = %t ?? %( swept => @made.map(*<address>).Array, trail => %t<address>, started => DateTime.now.utc.Str.subst(/\.\d+/, '') )
                                !! %( error => 'the sweep left no trail' );
                record-start($p, $name, $n, %b<slot>, %what);
                @started.push(%( address => %b<step><address>, slot => %b<slot>, missed => %b<missed> // 0, runId => (%t<address> // ''), |%what ));
                next;
            }
            my @argv = |runtime-argv(), '--workspace', $p, '--brief', 'start', '--step', %b<step><address>,
                       |(%run<grants> // []).map({ ('--grant', $_) }).flat, |(%run<isolate> ?? ('--isolate',) !! ()),
                       |(%run<leases> // []).map({ ('--lease', $_) }).flat, |(%run<schema> ?? ('--schema', %run<schema>) !! ()), %run<agent>, %run<request>;
            my $proc = run |@argv, :out, :err;
            my $out = $proc.out.slurp(:close);
            my $err = $proc.err.slurp(:close).trim;
            my %what = $proc.exitcode == 0
                ?? %( runId => $out.split("\t")[0].trim, started => DateTime.now.utc.Str.subst(/\.\d+/, '') )
                !! %( error => ($err.lines.first(*.trim ne '') // "exit {$proc.exitcode}") );
            record-start($p, $name, $n, %b<slot>, %what);
            @started.push(%( address => %b<step><address>, slot => %b<slot>, missed => %b<missed> // 0, |%what ));
        }
    }
    if $o.json { $o.doc(%( schema => '321-wake-result/1', started => @started, recovered => @recovered.map(*<text>).Array )); return @started.first(*<error>) ?? EXIT-FOUND !! 0 }
    if $o.brief {
        $o.say(brief-line(.<error> ?? 'failed' !! 'started', .<address>, .<slot>, .<runId> // .<error>)) for @started;
        $o.say(brief-line('recovered', .<text>)) for @recovered;
        return @started.first(*<error>) ?? EXIT-FOUND !! 0;
    }
    $o.say(header('tracks wake', @started ?? "{many-of(@started.elems, 'step')} started" !! 'nothing is due'), '');
    for @started -> %s {
        $o.say(%s<error> ?? "  {glyph('no')} %s<address>: it could not start: %s<error>"
                         !! "  {glyph('yes')} %s<address>, the %s<slot> occurrence: run %s<runId>" ~ (%s<missed> ?? "; %s<missed> earlier ones went by and are not made up" !! ''));
    }
    $o.say('') if @started;
    if @recovered {
        $o.say("  {glyph('no')} {.<text>}") for @recovered;
        $o.say('');
    }
    $o.say(next-text('watch them', '321 status'));
    @started.first(*<error>) ?? EXIT-FOUND !! 0;
}

my sub use-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('tracks use', 'say which track or step', 'for example', '321 tracks use paydance/2');
    my %r = resolve($place, $where, current => %());
    return $o.fail('tracks use', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return $o.fail('tracks use', "%r<address> is a trail; a track or a step is put in use") if %r<kind> eq 'trail';
    set-current($place, %r<track><name>, %r<step> ?? %r<step><n>.Int !! 0);
    if $o.brief || $o.json { $o.say(%r<address>); return 0 }
    my $rel = %r<kind> eq 'step' ?? 'A trail on it' !! 'A step on it';
    $o.say(header('tracks use', %r<address>), '', "{glyph('yes')} In use: %r<address>. $rel is now just its number.", '',
        next-text('see it', '321 tracks show ' ~ %r<address>.subst('local/track/', '')));
    0;
}

my sub show-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // do { my %c = current($place); %c<track> ?? %c<track> ~ (%c<step> ?? "/%c<step>" !! '') !! Str };
    return $o.fail('tracks show', 'say which track or step', 'see the tracks here', '321 tracks') without $where;
    my %r = resolve($place, $where);
    return $o.fail('tracks show', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return show-trail($o, $place, %r) if %r<kind> eq 'trail';
    my $name = %r<track><name>;
    if %r<kind> eq 'track' {
        my @s = steps($place, $name).map(-> %s { my @t = trails($place, $name, %s<n>); %( |%s, trails => @t.elems, latest => (@t ?? @t[*-1]<headline> !! '') ) });
        if $o.json { $o.doc(%( |%r<track>, steps => @s )); return 0 }
        if $o.brief { $o.say(brief-line(.<address>, .<trails>, .<objective>, .<latest>)) for @s; return 0 }
        $o.say(header('tracks show', %r<address>), '');
        $o.say(row-lines('title', %r<track><title>).join("\n")) if %r<track><title>;
        $o.say(row-lines('kind', %r<track><kind> ~ (%r<track><agent> ?? ", %r<track><agent>'s own" !! '')).join("\n"));
        $o.say(row-lines('since', %r<track><created>).join("\n"));
        $o.say('');
        if @s {
            $o.say(sprintf("  %-4s %-10s %s", ~.<n>, many-of(.<trails>, 'trail'), .<objective>)) for @s;
            $o.say('');
            $o.say(next-text('see what a step left', "321 tracks show $name/{@s[*-1]<n>}"));
        }
        else { $o.say('  no steps yet', '', next-text('give it one', "321 tracks step $name \"what this step is for\"")) }
        return 0;
    }
    my @t = trails($place, $name, %r<step><n>);
    if $o.json { $o.doc(%( |%r<step>, trails => @t.map({ %( address => .<address>, status => .<status>, headline => .<headline>, recorded => .<recorded> ) }) )); return 0 }
    if $o.brief { $o.say(brief-line(.<address>, .<status>, .<headline>)) for @t; return 0 }
    $o.say(header('tracks show', %r<address>), '', row-lines('for', %r<step><objective>).join("\n"));
    $o.say(row-lines('after', %r<step><after>.map({ "$name/$_" }).join(', ')).join("\n")) if %r<step><after>;
    $o.say('');
    if @t {
        $o.say(sprintf("  %-4s %s %s", .<seq>, status-glyph(.<status>), .<headline>)) for @t;
        $o.say('', next-text('read a trail', "321 trails show $name/{%r<step><n>}/{@t[*-1]<seq>}"));
    }
    else { $o.say('  no trails yet', '', next-text('leave one from a run that ended', "321 trails record RUN --step $name/{%r<step><n>}")) }
    0;
}

# ------------------------------------------------------------------- trails

sub trails-command($env, Str $place, IO::Path $home, @args, Bool :$json = False, Bool :$brief = False --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! '';
    return $o.fail('trails', "it is show, record, add, find, related, check or sweep, not '$sub'", 'see what each does', '321 help trails')
        unless $sub eq any(<show record add find related check sweep>);
    return $o.fail('trails', 'a trail is kept in a repository, and this directory is in none',
        'work from inside the repository, or name it', "321 --workspace <repo> trails $sub") if $place eq '';
    given $sub {
        when 'show' {
            my $where = @a.shift // return $o.fail('trails show', 'say which trail', 'for example', '321 trails show paydance/2/1');
            my %r = resolve($place, $where);
            return $o.fail('trails show', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
            return show-digest($o, $place, %r) if %r<kind> eq 'digest';
            return $o.fail('trails show', "%r<address> is a %r<kind>, not a trail", 'see it', "321 tracks show $where") unless %r<kind> eq 'trail';
            show-trail($o, $place, %r);
        }
        when 'record' { record-cmd($o, $place, $home, @a) }
        when 'add'    { add-cmd($o, $place, $env, @a) }
        when 'find'   { find-cmd($o, $place, @a) }
        when 'related' { related-cmd($o, $place, @a) }
        when 'check'  { check-cmd($o, $place) }
        when 'sweep'  { sweep-cmd($o, $place, @a) }
    }
}

#| Consolidate the trails here into digests: no model, nothing rewritten,
#| and nothing made where nothing is new.
my sub sweep-cmd(Out $o, Str $place, @a --> Int) {
    my $which = @a.shift // '';
    if $which ne '' {
        my %r = resolve($place, $which);
        return $o.fail('trails sweep', %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
        $which = %r<track><name>;
    }
    my $t0 = now;
    my @r = sweep($place, :track($which));
    my $ms = ((now - $t0) * 1000).round;
    if $o.json { $o.doc(%( schema => '321-trails-sweep/1', ms => $ms, tracks => @r.map({ %( track => .<track>, made => (.<address> // Nil), why => (.<why> // Nil), error => (.<error> // Nil) ) }) )); return 0 }
    if $o.brief {
        for @r { $o.say(.<error> ?? brief-line('failed', .<track>, .<error>) !! .<unchanged> ?? brief-line('unchanged', .<track>, .<why>) !! brief-line('made', .<address>, .<coversCount>, .<headline>)) }
        return 0;
    }
    my @made = @r.grep(*<address>);
    $o.say(header('trails sweep', place-name($place)), '');
    for @r -> %x {
        if %x<error> { $o.say("  {glyph('no')} %x<track>: %x<error>"); next }
        if %x<unchanged> { $o.say("  {glyph('yes')} %x<track>: nothing new, %x<why>"); next }
        $o.say("  {glyph('yes')} {%x<address>.subst('local/track/', '')}  %x<headline>");
    }
    $o.say('', row-lines('took', "{$ms} ms, no model").join("
"), '',
        'a digest is the runtime\'s word about what the trails say; every trail stays as written');
    $o.say('', @made ?? next-text('read one', "321 trails show {@made[0]<address>.subst('local/track/', '')}") !! next-text('see the tracks', '321 tracks'));
    0;
}

my sub show-digest(Out $o, Str $place, %r --> Int) {
    my %d = %r<digest>;
    if %r<part> {
        given %r<part> {
            when 'headline' { $o.say(%d<headline>) }
            when 'summary'  { $o.say(digest-text(%d)) }
            when 'covers'   { $o.doc(%( items => %d<covers> )) }
            default         { $o.doc(%( items => %d{$_} // [] )) }
        }
        return 0;
    }
    if $o.json { $o.doc(%d); return 0 }
    if $o.brief { $o.say(brief-line(%d<address>, %d<coversCount>, %d<headline>)); return 0 }
    my $at = %d<address>.subst('local/track/', '');
    $o.say(header('trails show', %d<address>), '', "{glyph('yes')} %d<headline>", '');
    $o.say(row-lines('covers', "{many-of(%d<coversCount>, 'trail')}, %d<span><from> to %d<span><to>").join("\n"));
    $o.say(row-lines('replaces', %d<replaces><address>.subst('local/track/', '')).join("\n")) if %d<replaces>;
    my @chunks = ('steps', %d<steps>.map({ "{.<step>.subst('local/track/', '')} {.<status>}: {.<headline>}" })),
                 ('decided', %d<decisions>.map({ "$_<text> ({.<from>.map(*.subst('local/track/', '')).join(', ')})" })),
                 ('found', %d<findings>.map({ "$_<text> ($_<basis>; {.<from>.map(*.subst('local/track/', '')).join(', ')})" })),
                 ('open', %d<open>.map({ "$_<text> ({.<from>[0].subst('local/track/', '')})" })),
                 ('contradicts', %d<contradictions>.map({ "{.<trail>.subst('local/track/', '')} contradicts {.<contradicts>.subst('local/track/', '')}" })),
                 ('superseded', %d<superseded>.map({ "{.<trail>.subst('local/track/', '')} by {.<by>.map(*.subst('local/track/', '')).join(', ')}" })),
                 ('suggests', %d<suggested>.map({ "$_<text> (a suggestion; a person makes it a lesson)" }));
    for @chunks -> ($label, @items) {
        next unless @items;
        $o.say('');
        $o.say(row-lines($label, @items[0]).join("\n"));
        $o.say(row-lines('', $_).join("\n")) for @items[1 .. (5 min @items.end)];
        $o.say(row-lines('', "{@items - 6} more: 321 trails show $at#{ %( steps => 'steps', decided => 'decisions', found => 'findings', open => 'open', contradicts => 'contradictions', superseded => 'superseded', suggests => 'suggested' ){$label} }").join("\n")) if @items > 6;
    }
    $o.say('', 'the runtime\'s word about what the trails say, each item naming its trails; they stay as written', '',
        next-text('see the evidence for an item', "321 trails show {(%d<decisions>[0]<from>[0] // %d<findings>[0]<from>[0] // %d<steps>[0]<latest> // %d<address>).subst('local/track/', '')}"));
    0;
}

my sub show-trail(Out $o, Str $place, %r --> Int) {
    my %t = %r<trail>;
    if %r<part> {
        my $v = trail-part($place, %t, %r<part>);
        return $o.fail('trails show', "%r<address> has no %r<part>") without $v;
        if $v ~~ Associative | Positional { $o.doc($v ~~ Associative ?? %$v !! %( items => @$v )) }
        else { $o.w.print($v ~ ($v.ends-with("\n") ?? '' !! "\n")) }
        return 0;
    }
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(brief-line(%t<address>, %t<status>, %t<headline>)); return 0 }
    my $who = %t<by><kind> eq 'unstated' ?? 'whoever wrote it did not say' !! "%t<by><kind>" ~ (%t<by><name> ?? " %t<by><name>" !! '');
    $o.say(header('trails show', %t<address>), '', "{status-glyph(%t<status>)} %t<headline>", '');
    $o.say(row-lines('written by', "$who, %t<recorded>").join("\n"));
    $o.say(row-lines('asked', %t<intention><objective>).join("\n")) if %t<intention> && %t<intention><objective>;
    $o.say(row-lines('run', "%t<run><runId>, receipt {%t<run><receiptDigest>.substr(0, 19)}").join("\n")) if %t<run> && %t<run><runId>;
    $o.say('', wrap-at(%t<summary>, 76).map({ "  $_" })) if %t<summary> ne '' && %t<summary> ne %t<headline>;
    my @chunks = ('found', %t<findings>.map({ "$_<text> ($_<basis>)" })), ('decided', %t<decisions>), ('open', %t<unresolved>),
                 ('touches', %t<affects>), ('next', %t<next>), ('suggests', %t<suggestedLessons>.map({ "$_ (a suggestion; a person makes it a lesson)" })),
                 ('links', %t<links>.map({ "$_<rel> $_<address>" }));
    for @chunks -> ($label, @items) {
        next unless @items;
        $o.say('');
        $o.say(row-lines($label, @items[0]).join("\n"));
        $o.say(row-lines('', $_).join("\n")) for @items[1..*];
    }
    $o.say('', 'what a trail says is its writer\'s word, kept as written; it grants nothing', '',
        next-text('read one part, as little as you need', "321 trails show {%t<address>.subst('local/track/', '')}#summary"));
    0;
}

my sub publish(Out $o, Str $place, Str $cmd, Str $step-addr, %in --> Int) {
    my %r = resolve($place, $step-addr);
    return $o.fail($cmd, %r<error>, 'see the tracks here', '321 tracks') if %r<error>;
    return $o.fail($cmd, "%r<address> is a %r<kind>; a trail goes on a step", 'name the step', "321 $cmd ... --step {%r<address>.subst('local/track/', '')}/1") unless %r<kind> eq 'step';
    my %t = (try add-trail($place, %r<track><name>, %r<step><n>.Int, %in)) // return $o.fail($cmd, ~$!.message);
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(%t<address>); return 0 }
    $o.say(header($cmd, %t<address>), '', "{glyph('yes')} Left a trail: %t<headline>", '',
        next-text('read it', "321 trails show {%t<address>.subst('local/track/', '')}"));
    0;
}

my sub step-or-current(Out $o, Str $place, @a --> Str) {
    take-opt(@a, '--step') // do { my %c = current($place); %c<step> ?? "%c<track>/%c<step>" !! Str };
}

my sub record-cmd(Out $o, Str $place, IO::Path $home, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $name = @a.shift // return $o.fail('trails record', 'say which run', 'for example', '321 trails record 01M9Q9MQ --step paydance/2');
    return $o.fail('trails record', 'say which step the trail goes on', 'name it', "321 trails record $name --step TRACK/STEP") without $step;
    my ($r, $err) = find-run($name, $home);
    return $o.fail('trails record', $err, 'see the runs there are', '321 status') without $r;
    my %in = trail-from-run($r);
    return $o.fail('trails record', %in<error>, 'see where it is', "321 status $name") if %in<error>;
    publish($o, $place, 'trails record', $step, %in);
}

my sub read-all($in --> Str) {
    my @l;
    while $in.next -> $l { @l.push($l) }
    @l.join("\n");
}

my sub add-cmd(Out $o, Str $place, $env, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $src = @a.shift // return $o.fail('trails add', 'give the trail as a JSON file, or - to read it', 'for example', '321 trails add trail.json --step paydance/2');
    return $o.fail('trails add', 'say which step the trail goes on', 'name it', "321 trails add $src --step TRACK/STEP") without $step;
    return $o.fail('trails add', "no file $src") unless $src eq '-' || $src.IO.f;
    my $text = $src eq '-' ?? read-all($env.stdin) !! $src.IO.slurp;
    my $doc = try parse-json($text);
    return $o.fail('trails add', 'a trail is a JSON object: headline, summary, findings, decisions, unresolved, next, links') unless $doc ~~ Associative;
    publish($o, $place, 'trails add', $step, %$doc);
}

my sub find-cmd(Out $o, Str $place, @a --> Int) {
    my $words = @a.join(' ');
    return $o.fail('trails find', 'say what to look for', 'for example', '321 trails find duplicate invoice') if $words.trim eq '';
    my $t0 = now;
    my @f = find-trails($place, $words);
    my $ms = ((now - $t0) * 1000).round;
    if $o.json { $o.doc(%( schema => '321-trails-found/1', words => $words, trails => @f.map({ %( address => .<address>, status => .<status>, headline => .<headline> ) }) )); return @f ?? 0 !! EXIT-FOUND }
    if $o.brief { $o.say(brief-line(.<address>, .<status>, .<headline>)) for @f; return @f ?? 0 !! EXIT-FOUND }
    $o.say(header('trails find', @f ?? many-of(@f.elems, 'trail') ~ " say \"$words\"" !! "none say \"$words\""), '');
    $o.say(sprintf("  %s %s  %s", status-glyph(.<status>), .<address>.subst('local/track/', ''), .<headline>)) for @f;
    $o.say('') if @f;
    $o.say(row-lines('searched', "{many-of(all-trails($place).elems, 'trail')} in {place-name($place)}, {$ms}ms").join("\n"), '');
    $o.say(@f ?? next-text('read the first', "321 trails show {@f[0]<address>.subst('local/track/', '')}") !! next-text('try fewer words', "321 trails find {$words.words[0]}"));
    @f ?? 0 !! EXIT-FOUND;
}

my sub related-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('trails related', 'say which trail', 'for example', '321 trails related paydance/1/1');
    my %r = resolve($place, $where);
    return $o.fail('trails related', %r<error>) if %r<error>;
    return $o.fail('trails related', "%r<address> is a %r<kind>, not a trail") unless %r<kind> eq 'trail';
    my @rel = related($place, %r<trail>);
    if $o.json { $o.doc(%( schema => '321-trails-related/1', trail => %r<address>, related => @rel.map({ %( way => .<way>, rel => .<rel>, address => .<trail><address>, headline => .<trail><headline> // Nil, missing => so .<trail><missing> ) }) )); return 0 }
    if $o.brief { $o.say(brief-line(.<way>, .<rel>, .<trail><address>, .<trail><headline> // '')) for @rel; return 0 }
    $o.say(header('trails related', %r<address>), '', "  %r<trail><headline>", '');
    unless @rel { $o.say('  no trail links to it, and it links to none', ''); return 0 }
    for @rel -> %x {
        my $a = %x<trail><address>.subst('local/track/', '');
        $o.say(%x<way> eq 'to' ?? "  it %x<rel>  $a  {%x<trail><headline> // '(not here)'}" !! "  $a %x<rel> it  %x<trail><headline>");
    }
    $o.say('', next-text('read one', "321 trails show {@rel[0]<trail><address>.subst('local/track/', '')}"));
    0;
}

my sub check-cmd(Out $o, Str $place --> Int) {
    my @f = |check-tracks($place), |check-digests($place);
    my $n = all-trails($place).elems;
    if $o.json { $o.doc(%( schema => '321-trails-check/1', trails => $n, found => @f )); return @f ?? EXIT-FOUND !! 0 }
    if $o.brief { $o.say(@f ?? "found\t$_" !! ()) for @f; $o.say("intact\t$n") unless @f; return @f ?? EXIT-FOUND !! 0 }
    $o.say(header('trails check', place-name($place)), '');
    if @f {
        $o.say("  {glyph('no')} $_") for @f;
        $o.say('', 'nothing was changed: a trail is never rewritten, and what to do with these is yours to decide');
        return EXIT-FOUND;
    }
    $o.say(all-well('intact', "{many-of($n, 'trail')}, each where its address says, every link and handoff as written."));
    0;
}

#| `321 issuers`: the work systems a person trusts, once, to bring their
#| signed work into this machine's Terrain.  Trust grants nothing to run.
sub issuers-command($env, @args, Bool :$json = False, Bool :$brief = False, IO::Path :$home = home-dir() --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! 'list';
    return $o.fail('issuers', "it is list, trust, refresh, key, forget, suspend or resume, not '$sub'", 'see what each does', '321 help issuers')
        unless $sub eq any(<list trust refresh key forget suspend resume>);
    given $sub {
        when 'list' {
            my @i = issuers($home);
            my sub live(%i) { @(%i<keys> // []).grep(*<state> eq 'active').map(*<keyId>).join(' ') }
            if $o.json { $o.doc(%( schema => SCHEMA-ISSUERS, issuers => @i.Array )); return 0 }
            if $o.brief { $o.say(brief-line(.<name>, .<state>, live($_), .<terrain><refKind> // '', @(.<terrain><places> // []).join(' '))) for @i; return 0 }
            $o.say(header('issuers', @i ?? many-of(@i.elems, 'issuer') !! 'none trusted'), '');
            unless @i {
                $o.say('Work a system issues runs as issued, and joins no Terrain here unless a person links it. Trust an issuer once',
                       'and its signed work keeps its own tracks here, each reference to one, without asking again. It grants nothing.', '',
                       next-text('trust one', '321 issuers trust NAME --key BASE64 --link-kind KIND --place DIR'));
                return 0;
            }
            for @i -> %i {
                my $where = @(%i<terrain><places> // []).map({ $_ eq 'any' ?? 'any repository' !! $_ }).join(', ');
                my @k = @(%i<keys> // []);
                $o.say("  {%i<state> eq 'active' ?? glyph('yes') !! '◫'} %i<name>  {many-of(@k.grep(*<state> eq 'active').elems, 'key')} ({live(%i)}){%i<requireSignature> ?? ', signatures required' !! ''}  %i<state>, since %i<at>");
                $o.say("      key $_<keyId> revoked, $_<at>") for @k.grep(*<state> eq 'revoked');
                $o.say("      key $_<keyId> offered, endorsed by $_<endorsedBy>: 321 issuers key %i<name> --accept $_<keyId>") for @(%i<offers> // []);
                $o.say((%i<terrain><refKind> // '') ne ''
                    ?? "      its %i<terrain><refKind> references join tracks of their own in: $where"
                    !! '      trusted for signatures only: its work joins no track of itself');
            }
            $o.say('', next-text('stop one bringing work in, keeping it', '321 issuers suspend NAME'));
            0;
        }
        when 'trust' {
            my $key = take-opt(@a, '--key') // '';
            my $kind = take-opt(@a, '--link-kind') // '';
            my $until = take-opt(@a, '--valid-until') // '';
            my $require = so @a.first('--require-signature');
            @a = @a.grep(* ne '--require-signature');
            my @places;
            while (my $p = take-opt(@a, '--place')).defined { @places.push($p) }
            my $name = @a[0] // '';
            return $o.fail('issuers trust', 'say the issuer and its public key', 'for example', '321 issuers trust 123.do --key BASE64 --link-kind track --place .')
                if $name eq '' || $key eq '';
            my %r = trust-issuer($home, $name, $key, :ref-kind($kind), :@places, :by(%*ENV<USER> // ''), :$require, :valid-until($until));
            return $o.fail('issuers trust', %r<error>, 'for example', '321 issuers trust 123.do --key BASE64 --link-kind track --place .') if %r<error>;
            my $kid = %r<issuer><keys>[0]<keyId>;
            if $o.brief || $o.json { $o.say(brief-line($name, 'active', $kid)); return 0 }
            $o.say(header('issuers trust', $name), '',
                "{glyph('yes')} Trusted, by key {$kid}{$require ?? '; work naming it that comes unsigned, or whose signature fails, is refused' !! ''}." ~ ($kind ne ''
                    ?? " Work $name signs, with a $kind reference, now keeps a track of its own here, made the first time and"
                    !! " Its signatures are checked; its work joins no track of itself."),
                |($kind ne '' ?? ('joined after that, told what earlier work on it found. Nothing else is joined, and it grants nothing.',) !! ()),
                |(%r<was> ?? ('', "It was trusted before; that trust, and its keys, are replaced.") !! ()), '',
                next-text('see what work it has brought in', '321 tracks links'));
            0;
        }
        when 'key' {
            my $add = take-opt(@a, '--add') // '';
            my $revoke = take-opt(@a, '--revoke') // '';
            my $accept = take-opt(@a, '--accept') // '';
            my $until = take-opt(@a, '--valid-until') // '';
            my $name = @a[0] // '';
            return $o.fail('issuers key', 'say the issuer, and --add a key, --accept a key it offers, or --revoke a key id', 'for example', '321 issuers key api.123.do --revoke 0123456789abcdef')
                if $name eq '' || ($add eq '' && $revoke eq '' && $accept eq '');
            my %r = issuer-key($home, $name, :$add, :$revoke, :$accept, :valid-until($until));
            return $o.fail('issuers key', %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
            my $what = $revoke ne '' ?? 'revoked' !! $accept ne '' ?? 'accepted' !! 'added';
            if $o.brief || $o.json { $o.say(brief-line($name, $what)); return 0 }
            $o.say(header('issuers key', $name), '', glyph('yes') ~ ' ' ~ ($what eq 'revoked'
                ?? "Revoked. Work signed with key $revoke is refused from now on, and the key is never trusted again."
                !! ($what eq 'accepted' ?? 'Accepted. ' !! 'Added. ') ~ 'Work signed with it now joins as work signed with the others does; the others keep verifying until revoked.'), '');
            0;
        }
        when 'refresh' {
            my $from = take-opt(@a, '--from') // '';
            my $name = @a[0] // '';
            return $o.fail('issuers refresh', "say the issuer, and --from the file of its key document (or - to read it)", 'for example', '321 issuers refresh api.123.do --from keys.json')
                if $name eq '' || $from eq '';
            my $text = $from eq '-' ?? $*IN.slurp !! ($from.IO.f ?? $from.IO.slurp !! '');
            my $doc = try parse-json($text);
            return $o.fail('issuers refresh', "$from is not a key document") unless $doc ~~ Associative;
            my %r = refresh-issuer($home, $name, %$doc);
            return $o.fail('issuers refresh', %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
            if $o.json { $o.doc(%( schema => '321-issuers-refresh/1', issuer => $name, revoked => %r<revoked>, offered => %r<offered>, appears => %r<appears>, shortened => %r<shortened>, unverified => %r<unverified> )); return 0 }
            if $o.brief {
                $o.say(brief-line('revoked', $_)) for @(%r<revoked>);
                $o.say(brief-line('offered', $_)) for @(%r<offered>);
                $o.say(brief-line('appears', $_)) for @(%r<appears>);
                return 0;
            }
            my @l = header('issuers refresh', $name), '';
            @l.push("  ✕ key $_ revoked: work signed with it is refused from now on") for @(%r<revoked>);
            @l.push("  ? key $_ is offered, endorsed by a key you trust: nothing signed with it joins until you accept it") for @(%r<offered>);
            @l.push("  ? key $_ appears, not endorsed: compare its fingerprint with what $name shows you before adding it") for @(%r<appears>);
            @l.push("  · key $_ now ends sooner, as $name says") for @(%r<shortened>);
            @l.push("  ? {$_}: its signatures did not hold, and nothing came of it") for @(%r<unverified>);
            @l.push("{glyph('yes')} Up to date: no key revoked, offered or new.") unless %r<revoked> || %r<offered> || %r<appears> || %r<unverified>;
            @l.push('');
            @l.push(%r<offered> ?? next-text('trust the key it offers', "321 issuers key $name --accept {%r<offered>[0]}") !! next-text('see the issuers trusted here', '321 issuers'));
            $o.say(|@l);
            0;
        }
        default {
            my $name = @a[0] // return $o.fail("issuers $sub", 'say the issuer', 'for example', "321 issuers $sub 123.do");
            my %r = $sub eq 'forget' ?? forget-issuer($home, $name) !! set-issuer-state($home, $name, $sub eq 'suspend' ?? 'suspended' !! 'active');
            return $o.fail("issuers $sub", %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
            if $o.brief || $o.json { $o.say(brief-line($name, $sub)); return 0 }
            $o.say(header("issuers $sub", $name), '', glyph('yes') ~ ' ' ~ do given $sub {
                when 'forget'  { 'Forgotten. Its work runs as issued and joins nothing here of itself. The tracks it made, and their trails, stay.' }
                when 'suspend' { 'Suspended. Its work joins nothing here until you resume it; the trust is kept.' }
                default        { 'Resumed. Its signed work joins its tracks here again.' }
            }, '');
            0;
        }
    }
}
