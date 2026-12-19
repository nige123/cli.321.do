unit module Do321::CLI::Operations;

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Run::Dir;
use Do321::Operations;
use Do321::Operations::NeedToKnow;
use Do321::Operations::Dossier;
use Do321::Operations::Schedule;
use Do321::Operations::Sweep;
use Do321::Sys;
use Do321::Operations::WorkLinks;
use Do321::Trust::Issuers;

#| The words `321 operations` and `321 reports`: the screens over Do321::Operations.
#| The place is the repository the command is typed in; outside one there
#| are no operations.  `--json` gives the document, `--brief` one record per
#| line; a single part of a report (`#summary`) is printed alone, for the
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

#| Pull every `--name VALUE` out of the words, in the order they came.
my sub take-every(@a, Str $flag --> List) {
    my @values;
    while (my $v = take-opt(@a, $flag)).defined { @values.push($v) }
    @values.List;
}

my sub steps-word(Int $n --> Str) { many-of($n, 'step') }

#| An address as a person types it: without the 'local/operation/' every
#| local one begins with.
my sub as-typed($address) { $address.subst('local/operation/', '') }

sub operations-command($env, Str $place, @args, Bool :$json = False, Bool :$brief = False,
                       IO::Path :$home = home-dir() --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! 'list';
    my $words = 'list, new, step, use, show, dossier, due, wake, hold, release, link, links, unlink, suspend or resume';
    return $o.fail('operations', "it is $words, not '$sub'", 'see what each does', '321 help operations')
        unless $sub eq any(<list new step use show dossier due wake hold release link links unlink suspend resume>);
    return $o.fail('operations', 'an operation lives in a repository, and this directory is in none',
        'work from inside the repository, or name it', '321 --workspace <repo> operations')
        if $place eq '' && $sub ne 'list' | 'wake';
    given $sub {
        when 'list' { list-operations($o, $place) }
        when 'new'  { new-operation-cmd($o, $place, @a) }
        when 'step' { new-step-cmd($o, $place, @a, $home) }
        when 'due'  { due-cmd($o, $place) }
        when 'wake' { wake-cmd($o, $place, $home, @a) }
        when 'hold' | 'release' { hold-cmd($o, $place, $sub, @a) }
        when 'use'  { use-cmd($o, $place, @a) }
        when 'show' { show-cmd($o, $place, @a) }
        when 'dossier' { dossier-cmd($o, $place, @a) }
        when 'links'   { links-cmd($o, $place) }
        when 'link'    { link-cmd($o, $place, @a) }
        when 'unlink' | 'suspend' | 'resume' { unlink-cmd($o, $place, $sub, @a) }
    }
}

#| Issued work joins this place's operations only through these links: a
#| work system's reference (KIND:ID, opaque) tied to an operation by a person.
my sub links-cmd(Out $o, Str $place --> Int) {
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

my sub link-cmd(Out $o, Str $place, @a --> Int) {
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

my sub unlink-cmd(Out $o, Str $place, Str $how, @a --> Int) {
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

#| What a run on a step would be told now, and why: need to know's
#| choice and the compiler's lines, without running anything.
my sub dossier-cmd(Out $o, Str $place, @a --> Int) {
    my @named = take-every(@a, '--recall');
    my $budget = (take-opt(@a, '--budget') // DEFAULT-BUDGET).Int;
    my $where = @a.shift // do { my %c = current($place); %c<step> ?? "%c<operation>/%c<step>" !! Str };
    return $o.fail('operations dossier', 'say which step', 'for example', '321 operations dossier paydance/2')
        without $where;
    my %c = compile-dossier($place, $where, :@named, :$budget);
    return $o.fail('operations dossier', %c<error>, 'see the operations here', '321 operations') if %c<error>;
    my %m = %c<manifest>;
    if $o.json { $o.doc(%( |%m, lines => %c<lines>, instruction => %c<instruction> )); return 0 }
    if $o.brief { $o.say(brief-line(.<why>, .<level>, .<tokens>, .<address>)) for @(%m<selected>); return 0 }
    my $s = %m<step>.subst('local/operation/', '');
    $o.say(header('operations dossier', %m<step>), '', row-lines('for', %m<objective>).join("\n"), '');
    if %m<selected> {
        $o.say(done-line($_)) for @(%m<selected>);
    }
    else { $o.say('  DONE  nothing earlier work left bears on it yet') }
    $o.say("  NOW   {many-of(%m<inFlight>, 'other action')} in flight here");
    $o.say("  NEXT  {many-of(%m<next>, 'thing')} to be aware of, not to do");
    $o.say('');
    say-what-the-dossier-weighed($o, %m);
    $o.say(next-text('run it on this step', "321 --step $s <agent> <request...>"));
    0;
}

#| One report the dossier keeps, and why.
my sub done-line($kept --> Str) {
    my $always = $kept<mandatory> ?? ', always kept' !! '';
    my $why = $kept<why>.subst('-', ' ');
    "  DONE  {as-typed($kept<address>)}  {$kept<level>}, {$kept<tokens>} tokens: $why" ~ $always;
}

#| What the dossier left out, what went wrong, its size against its
#| budget, how long it took, and what it is never the one to tell.
my sub say-what-the-dossier-weighed(Out $o, %m) {
    $o.say(row-lines('left out', %m<omitted>.map({ "{as-typed(.<address>)}: {.<why>}" }).join('; ')).join("\n"))
        if %m<omitted>;
    $o.say(row-lines('problems', %m<problems>.join('; ')).join("\n")) if %m<problems>;
    my $size = "about {%m<tokens>} tokens of a budget of {%m<budget>} ({%m<tokenBasis>}), "
        ~ "from {many-of(%m<considered>, 'report')} considered";
    $o.say(row-lines('size', $size).join("\n"));
    $o.say(row-lines('took', "{%m<compileMs>}ms").join("\n"));
    my $always = 'the project\'s IZ4, the done conditions and the authority are told whole by the runtime, '
        ~ 'never by this';
    $o.say(row-lines('always', $always).join("\n"), '');
}

my sub list-operations(Out $o, Str $place --> Int) {
    my @t = operations($place);
    my %cur = current($place);
    my @rows = @t.map(-> %t { operation-row($place, %t) });
    if $o.json {
        $o.doc(%(
            schema     => '321-operations/1',
            place      => ($place || Nil),
            current    => (%cur<operation> ?? operation-address(%cur<operation>) !! Nil),
            operations => @rows,
        ));
        return 0;
    }
    if $o.brief { $o.say(brief-line(.<address>, .<kind>, .<steps>, .<reports>, .<latest>)) for @rows; return 0 }
    return say-no-repository-here($o) if $place eq '';
    return say-no-operation-yet($o, $place) unless @rows;
    $o.say(header('operations', "{@rows.elems} in {place-name($place)}"), '');
    my $w = @rows.map(*<address>.chars).max;
    for @rows -> %r {
        $o.say(sprintf("  %-{$w}s  %-8s  %-9s %-10s %s", %r<address>, %r<kind>, steps-word(%r<steps>),
            many-of(%r<reports>, 'report'), %r<latest> || %r<title>));
    }
    $o.say('');
    if %cur<operation> {
        my $in-use = operation-address(%cur<operation>) ~ (%cur<step> ?? "/%cur<step>" !! '');
        $o.say(row-lines('in use', $in-use).join("\n"), '');
    }
    $o.say(next-text('see an operation\'s steps', "321 operations show {as-typed(@rows[0]<address>)}"));
    0;
}

#| One operation on the list: its address, kind and title, how many steps
#| and reports it has, and the headline of its latest report.
my sub operation-row(Str $place, %t --> Hash) {
    my @s = steps($place, %t<name>);
    my @tr = @s.map({ |reports($place, %t<name>, .<n>) });
    %(
        address => %t<address>,
        kind    => %t<kind>,
        title   => %t<title> // '',
        steps   => @s.elems,
        reports => @tr.elems,
        latest  => (@tr ?? @tr.max(*<recorded>)<headline> !! ''),
    );
}

my sub say-no-repository-here(Out $o --> Int) {
    $o.say(header('operations', 'no repository here'), '',
        'An operation is kept in the repository its work is done in, under .321/operations. '
            ~ 'This directory is in none.', '',
        next-text('see a repository\'s operations', '321 --workspace <repo> operations'));
    0;
}

my sub say-no-operation-yet(Out $o, Str $place --> Int) {
    $o.say(header('operations', "none yet in {place-name($place)}"), '',
        'An operation is what agent work here set out to do, step by step. '
            ~ 'Each action leaves a report on its step,',
        'so later work starts knowing what earlier work found.', '',
        next-text('start one', '321 operations new NAME --title "what it is for"'));
    0;
}

my sub new-operation-cmd(Out $o, Str $place, @a --> Int) {
    my $title = take-opt(@a, '--title') // '';
    my $agent = take-opt(@a, '--personal');
    my $name = @a.shift // return $o.fail('operations new', 'an operation needs a name',
        'name it', '321 operations new paydance --title "invoice validation"');
    my $kind = $agent.defined ?? 'personal' !! 'work';
    my %t = (try new-operation($place, $name, :$title, :$kind, agent => $agent // ''))
        // return $o.fail('operations new', ~$!.message);
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(%t<address>); return 0 }
    my $whose = %t<kind> eq 'personal' ?? ", {%t<agent>}'s own operation" !! '';
    $o.say(header('operations new', %t<address>), '',
        "{glyph('yes')} Started {%t<address>}" ~ $whose ~ '. Its name is its address for life.', '',
        next-text('give it a first step', "321 operations step $name \"what this step is for\""));
    0;
}

my sub new-step-cmd(Out $o, Str $place, @a, IO::Path $home --> Int) {
    my $after = take-opt(@a, '--after');
    my $agent = take-opt(@a, '--agent');
    my $request = take-opt(@a, '--request');
    my %sched = shape-schedule(
        at    => take-opt(@a, '--at') // '',
        every => take-opt(@a, '--every') // '',
        time  => take-opt(@a, '--time') // '',
        tz    => take-opt(@a, '--tz') // 'UTC',
    );
    my @grants = take-every(@a, '--grant');
    my @leases = take-every(@a, '--lease');
    my $isolate = so @a.first('--isolate');
    @a = @a.grep(* ne '--isolate');
    my $sweep = take-opt(@a, '--sweep');
    my $schema = take-opt(@a, '--schema');
    return $o.fail('operations step', '--sweep runs no agent: give one or the other')
        if $sweep.defined && $agent.defined;
    return $o.fail('operations step', %sched<error>) if %sched<error>;
    return $o.fail('operations step', 'a time to run needs someone to run it: give --agent, or --sweep',
        'for example', '321 operations step n1on "sweep" --sweep all --every day --time 02:00')
        if %sched && !$agent.defined && !$sweep.defined;
    my $where = @a.shift // return $o.fail('operations step', 'say which operation, and what the step is for',
        'for example', '321 operations step paydance "find why duplicates get through"');
    my $objective = @a.join(' ');
    my %r = resolve($place, $where);
    return $o.fail('operations step', %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return $o.fail('operations step', "%r<address> is a %r<kind>; a step is added to an operation")
        unless %r<kind> eq 'operation';
    my %run = the-run-asked-for(
        :$sweep, :$agent, request => ($request // $objective), :@grants, :@leases, :$schema, :$isolate,
    );
    my %s = (try new-step($place, %r<operation><name>, $objective,
                          |($after ?? (after => $after.split(',')) !! ()), :%run, schedule => %sched))
        // return $o.fail('operations step', ~$!.message);
    note-place($home, $place) if %run;
    say-the-new-step($o, %s, %r, %run, %sched);
}

#| What runs a step, if anything does: the runtime's sweep, or an agent
#| with what it is asked and granted.  Empty when nothing is to run it.
my sub the-run-asked-for(:$sweep, :$agent, :$request, :@grants, :@leases, :$schema, :$isolate --> Hash) {
    return %( agent => '321 sweep', sweep => $sweep ) if $sweep.defined;
    return %() unless $agent.defined;
    %(
        agent   => $agent,
        request => $request,
        |(@grants ?? (grants => @grants) !! ()),
        |(@leases ?? (leases => @leases) !! ()),
        |($schema.defined ?? (schema => $schema) !! ()),
        |($isolate ?? (isolate => True) !! ()),
    );
}

#| When a step runs, in words; '' when nothing is set to run it.
my sub when-it-runs(%run, %sched --> Str) {
    return '' unless %run;
    return "%run<agent> runs it at %sched<once>" if %sched<once>;
    return "%run<agent> runs it every day at %sched<time> %sched<tz>" if %sched<every>;
    "%run<agent> runs it at the next wake";
}

#| The step just added, when it runs, and what to do next: let this
#| machine wake it, see what is due, or run it by hand when nothing is
#| set to run it.
my sub say-the-new-step(Out $o, %s, %r, %run, %sched --> Int) {
    if $o.json { $o.doc(%s); return 0 }
    if $o.brief { $o.say(%s<address>); return 0 }
    my $when = when-it-runs(%run, %sched);
    my $then = $when ne '' ?? ". $when, once what it waits on is done." !! '';
    $o.say(header('operations step', %s<address>), '', "{glyph('yes')} %s<objective>" ~ $then, '');
    unless %run {
        $o.say(next-text('run it, told its dossier', "321 --step {%r<operation><name>}/%s<n> <agent> <request...>"));
        return 0;
    }
    if wake-installed() { $o.say(next-text('see what is due', '321 operations due')); return 0 }
    my $nothing-wakes = 'nothing on this machine wakes 321 yet: it starts when 321 operations wake is run';
    $o.say(row-lines('wakes', $nothing-wakes).join("\n"), '');
    $o.say(next-text('let this machine wake it every five minutes', '321 operations wake install'));
    0;
}

my sub when-text(%b --> Str) {
    my $schedule = %b<step><schedule>;
    return 'at the next wake' unless $schedule;
    return "once at $schedule<once>" if $schedule<once>;
    "daily $schedule<time> $schedule<tz>";
}

my sub due-cmd(Out $o, Str $place --> Int) {
    my @b = schedule-board($place);
    if $o.json {
        $o.doc(%(
            schema => '321-operations-due/1',
            wakes  => wake-installed(),
            steps  => @b.map({ due-record($_) }),
        ));
        return 0;
    }
    if $o.brief { $o.say(brief-line(.<state>, .<step><address>, .<step><run><agent>, .<why>)) for @b; return 0 }
    my $how-many = @b ?? "{@b.grep(*<state> eq 'due').elems} of {@b.elems} due now" !! 'nothing scheduled here';
    $o.say(header('operations due', $how-many), '');
    for @b -> %b {
        $o.say(sprintf("  %-9s %s  %s, %s",
            %b<state>, as-typed(%b<step><address>), %b<step><run><agent>, when-text(%b)));
        $o.say("            {%b<why>}") unless %b<state> eq 'due';
    }
    $o.say('') if @b;
    my $wakes = wake-installed()
        ?? 'every five minutes, by a line in your crontab'
        !! 'nothing wakes 321 on this machine: what is due starts when 321 operations wake is run';
    $o.say(row-lines('wakes', $wakes).join("\n"), '');
    $o.say(@b.first(*<state> eq 'due') ?? next-text('start what is due', '321 operations wake')
        !! wake-installed()            ?? next-text('see a step', '321 operations show OPERATION/STEP')
        !!                                next-text('let this machine wake it', '321 operations wake install'));
    0;
}

#| One scheduled step as a record of the JSON list.
my sub due-record(%b --> Hash) {
    %(
        address => %b<step><address>,
        state   => %b<state>,
        why     => %b<why>,
        agent   => %b<step><run><agent>,
        when    => when-text(%b),
    );
}

my sub hold-cmd(Out $o, Str $place, Str $how, @a --> Int) {
    my $where = @a.shift // return $o.fail("operations $how", 'say which step',
        'for example', "321 operations $how n1on/1");
    my %r = resolve($place, $where);
    return $o.fail("operations $how", %r<error>) if %r<error>;
    return $o.fail("operations $how", "%r<address> is a %r<kind>; a step is held") unless %r<kind> eq 'step';
    my ($name, $n) = %r<operation><name>, %r<step><n>.Int;
    my $freed = $how eq 'hold'
        ?? hold-step($place, $name, $n, %*ENV<USER> // '') && 0
        !! release-step($place, $name, $n);
    if $o.brief || $o.json { $o.say(%r<address>); return 0 }
    my $let-go = $freed ?? ', and the start that failed is let go' !! '';
    my $done = $how eq 'hold'
        ?? 'Held. Nothing on it starts until you release it; what is running is not stopped (321 stop does that).'
        !! "Released$let-go. It starts at the next wake once it is due.";
    $o.say(header("operations $how", %r<address>), '', "{glyph('yes')} $done", '');
    0;
}

#| Start what is due, here and in every place with something scheduled.
#| Each occurrence is claimed first, and only by one waker.  A run is
#| started as `321 start --step` starts one: under today's trust.
my sub wake-cmd(Out $o, Str $place, IO::Path $home, @a --> Int) {
    my $how = @a.shift // '';
    my $words = "it is wake, wake status, wake install or wake remove, not '$how'";
    given $how {
        when 'status'             { return say-wake-status($o, $home) }
        when 'install' | 'remove' { return install-or-remove-wake($o, $how, @a) }
        when ''                   { }
        default                   { return $o.fail('operations wake', $words) }
    }
    my @places = ($place ne '' ?? ($place,) !! ()).Slip, |scheduled-places($home);
    my @started;
    my @recovered;
    for @places.unique -> $p {
        # what died on a step is recorded first, so the step is not left looking busy
        @recovered.append(reconcile-pending($p, :$home).map({ %( place => $p, text => $_ ) }));
        @started.append(start-what-is-due($p));
    }
    say-what-woke($o, @started, @recovered);
}

my sub say-wake-status(Out $o, IO::Path $home --> Int) {
    my $on = wake-installed();
    if $o.json {
        $o.doc(%(
            schema    => '321-wake/1',
            installed => $on,
            line      => wake-line(),
            places    => scheduled-places($home),
        ));
        return 0;
    }
    if $o.brief { $o.say($on ?? 'installed' !! 'not-installed'); return 0 }
    my $what-wakes = $on ?? 'this machine wakes 321 every five minutes' !! 'nothing wakes 321 on this machine';
    $o.say(header('operations wake', $what-wakes), '');
    $o.say(row-lines('places', scheduled-places($home).join(', ') || 'none has anything scheduled').join("\n"), '');
    $o.say($on ?? next-text('stop it', '321 operations wake remove')
               !! next-text('let it', '321 operations wake install'));
    0;
}

#| The line in the crontab is a person's to add or take out: without
#| --yes this only shows what would change.
my sub install-or-remove-wake(Out $o, Str $how, @a --> Int) {
    unless so @a.first('--yes') {
        my $what = $how eq 'install'
            ?? "This adds one line to your crontab, so this machine starts what is due every five minutes:"
            !! 'This takes the line 321 added out of your crontab.';
        $o.say(header("operations wake $how", 'your crontab'), '', $what,
            '', "  {wake-line()}", '', next-text('do it', "321 operations wake $how --yes"));
        return 0;
    }
    my $why = $how eq 'install' ?? install-wake() !! remove-wake();
    return $o.fail("operations wake $how", $why) if $why ne '';
    my $done = $how eq 'install'
        ?? 'This machine now starts what is due every five minutes. 321 operations wake remove stops it.'
        !! 'Nothing on this machine wakes 321 now.';
    $o.say("{glyph('yes')} $done");
    0;
}

#| Every step due in one place, claimed and started: what came of each.
my sub start-what-is-due($p --> List) {
    my @started;
    for schedule-board($p).grep(*<state> eq 'due') -> %b {
        next unless claim($p, %b<operation><name>, %b<step><n>.Int, %b);
        @started.push(%b<step><run><sweep>.defined ?? sweep-as-a-step($p, %b) !! start-the-run-of($p, %b));
    }
    @started.List;
}

#| Sweep is the runtime's own work: no agent, no model, a report all the same.
my sub sweep-as-a-step($p, %b --> Hash) {
    my ($name, $n) = %b<operation><name>, %b<step><n>.Int;
    my %run = %b<step><run>;
    my @r = sweep($p, operation => (%run<sweep> eq 'all' | '' ?? '' !! %run<sweep>));
    my @made = @r.grep(*<address>);
    my %t = (try add-report($p, $name, $n, report-of-the-sweep(@r, @made))) // %();
    my %what = %t
        ?? %(
            swept   => @made.map(*<address>).Array,
            report  => %t<address>,
            started => DateTime.now.utc.Str.subst(/\.\d+/, ''),
        )
        !! %( error => 'the sweep left no report' );
    record-start($p, $name, $n, %b<slot>, %what);
    %(
        address => %b<step><address>,
        slot    => %b<slot>,
        missed  => %b<missed> // 0,
        runId   => (%t<address> // ''),
        |%what,
    );
}

#| The report a sweep leaves on its step: the digests it made, the
#| operations it could not sweep, and how many had nothing new.
my sub report-of-the-sweep(@r, @made --> Hash) {
    my @same = @r.grep(*<unchanged>);
    my @summary = |@made.map({ "{.<address>}: {.<headline>}" }),
                  |@r.grep(*<error>).map({ "{.<operation>}: {.<error>}" }),
                  |(@same ?? ("{many-of(@same.elems, 'operation')} had nothing new to consolidate",) !! ());
    %(
        headline => @made ?? "swept: {many-of(@made.elems, 'digest')} made" !! 'swept: nothing new',
        summary  => @summary.join("\n"),
        digests  => @made.map(*<address>).Array,
        status   => (@r.first(*<error>) ?? 'failed' !! @made ?? 'completed' !! 'no_change'),
        by       => %( kind => 'runtime', name => '321 sweep' ),
    );
}

#| A step's run, started as `321 start --step` starts one, and noted on
#| the step: its run id, or why it could not start.
my sub start-the-run-of($p, %b --> Hash) {
    my %run = %b<step><run>;
    my @argv = |runtime-argv(), '--workspace', $p, '--brief', 'start', '--step', %b<step><address>,
               |(%run<grants> // []).map({ ('--grant', $_) }).flat,
               |(%run<isolate> ?? ('--isolate',) !! ()),
               |(%run<leases> // []).map({ ('--lease', $_) }).flat,
               |(%run<schema> ?? ('--schema', %run<schema>) !! ()),
               %run<agent>, %run<request>;
    my $proc = run |@argv, :out, :err;
    my $out = $proc.out.slurp(:close);
    my $err = $proc.err.slurp(:close).trim;
    my %what = $proc.exitcode == 0
        ?? %( runId => $out.split("\t")[0].trim, started => DateTime.now.utc.Str.subst(/\.\d+/, '') )
        !! %( error => ($err.lines.first(*.trim ne '') // "exit {$proc.exitcode}") );
    record-start($p, %b<operation><name>, %b<step><n>.Int, %b<slot>, %what);
    %(
        address => %b<step><address>,
        slot    => %b<slot>,
        missed  => %b<missed> // 0,
        |%what,
    );
}

my sub say-what-woke(Out $o, @started, @recovered --> Int) {
    my $rc = @started.first(*<error>) ?? EXIT-FOUND !! 0;
    if $o.json {
        $o.doc(%(
            schema    => '321-wake-result/1',
            started   => @started,
            recovered => @recovered.map(*<text>).Array,
        ));
        return $rc;
    }
    if $o.brief {
        $o.say(brief-line(.<error> ?? 'failed' !! 'started', .<address>, .<slot>, .<runId> // .<error>)) for @started;
        $o.say(brief-line('recovered', .<text>)) for @recovered;
        return $rc;
    }
    my $how-many = @started ?? "{many-of(@started.elems, 'step')} started" !! 'nothing is due';
    $o.say(header('operations wake', $how-many), '');
    $o.say(started-line($_)) for @started;
    $o.say('') if @started;
    if @recovered {
        $o.say("  {glyph('no')} {.<text>}") for @recovered;
        $o.say('');
    }
    $o.say(next-text('watch them', '321 status'));
    $rc;
}

#| One step the wake started, or could not start.
my sub started-line(%s --> Str) {
    return "  {glyph('no')} %s<address>: it could not start: %s<error>" if %s<error>;
    my $missed = %s<missed> ?? "; %s<missed> earlier ones went by and are not made up" !! '';
    "  {glyph('yes')} %s<address>, the %s<slot> occurrence: run %s<runId>" ~ $missed;
}

my sub use-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('operations use', 'say which operation or step',
        'for example', '321 operations use paydance/2');
    my %r = resolve($place, $where, current => %());
    return $o.fail('operations use', %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return $o.fail('operations use', "%r<address> is a report; an operation or a step is put in use")
        if %r<kind> eq 'report';
    set-current($place, %r<operation><name>, %r<step> ?? %r<step><n>.Int !! 0);
    if $o.brief || $o.json { $o.say(%r<address>); return 0 }
    my $rel = %r<kind> eq 'step' ?? 'A report on it' !! 'A step on it';
    $o.say(header('operations use', %r<address>), '',
        "{glyph('yes')} In use: %r<address>. $rel is now just its number.", '',
        next-text('see it', '321 operations show ' ~ as-typed(%r<address>)));
    0;
}

my sub show-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // the-one-in-use($place);
    return $o.fail('operations show', 'say which operation or step', 'see the operations here', '321 operations')
        without $where;
    my %r = resolve($place, $where);
    return $o.fail('operations show', %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return show-report($o, $place, %r) if %r<kind> eq 'report';
    return show-an-operation($o, $place, %r) if %r<kind> eq 'operation';
    show-a-step($o, $place, %r);
}

#| The operation, or the step of one, in use here; Str when none is.
my sub the-one-in-use(Str $place) {
    my %c = current($place);
    %c<operation> ?? %c<operation> ~ (%c<step> ?? "/%c<step>" !! '') !! Str;
}

#| An operation: what it is for, whose it is, and each of its steps.
my sub show-an-operation(Out $o, Str $place, %r --> Int) {
    my $name = %r<operation><name>;
    my @s = steps($place, $name).map(-> %s { step-row($place, $name, %s) });
    if $o.json { $o.doc(%( |%r<operation>, steps => @s )); return 0 }
    if $o.brief { $o.say(brief-line(.<address>, .<reports>, .<objective>, .<latest>)) for @s; return 0 }
    $o.say(header('operations show', %r<address>), '');
    $o.say(row-lines('title', %r<operation><title>).join("\n")) if %r<operation><title>;
    my $whose = %r<operation><agent> ?? ", %r<operation><agent>'s own" !! '';
    $o.say(row-lines('kind', %r<operation><kind> ~ $whose).join("\n"));
    $o.say(row-lines('since', %r<operation><created>).join("\n"));
    $o.say('');
    unless @s {
        $o.say('  no steps yet', '', next-text('give it one', "321 operations step $name \"what this step is for\""));
        return 0;
    }
    $o.say(sprintf("  %-4s %-10s %s", ~.<n>, many-of(.<reports>, 'report'), .<objective>)) for @s;
    $o.say('');
    $o.say(next-text('see what a step left', "321 operations show $name/{@s[*-1]<n>}"));
    0;
}

#| One step of an operation, with how many reports it has and the
#| headline of its latest.
my sub step-row(Str $place, $name, %s --> Hash) {
    my @t = reports($place, $name, %s<n>);
    %( |%s, reports => @t.elems, latest => (@t ?? @t[*-1]<headline> !! '') );
}

#| A step: what it is for, what it waits on, and the reports left on it.
my sub show-a-step(Out $o, Str $place, %r --> Int) {
    my $name = %r<operation><name>;
    my @t = reports($place, $name, %r<step><n>);
    if $o.json { $o.doc(%( |%r<step>, reports => @t.map({ report-record($_) }) )); return 0 }
    if $o.brief { $o.say(brief-line(.<address>, .<status>, .<headline>)) for @t; return 0 }
    $o.say(header('operations show', %r<address>), '', row-lines('for', %r<step><objective>).join("\n"));
    $o.say(row-lines('after', %r<step><after>.map({ "$name/$_" }).join(', ')).join("\n")) if %r<step><after>;
    $o.say('');
    unless @t {
        $o.say('  no reports yet', '',
            next-text('leave one from a run that ended', "321 reports record RUN --step $name/{%r<step><n>}"));
        return 0;
    }
    $o.say(sprintf("  %-4s %s %s", .<seq>, status-glyph(.<status>), .<headline>)) for @t;
    $o.say('', next-text('read a report', "321 reports show $name/{%r<step><n>}/{@t[*-1]<seq>}"));
    0;
}

#| One report on a step, as a record of the JSON list.
my sub report-record(%t --> Hash) {
    %(
        address  => %t<address>,
        status   => %t<status>,
        headline => %t<headline>,
        recorded => %t<recorded>,
    );
}

# ------------------------------------------------------------------- reports

sub reports-command($env, Str $place, IO::Path $home, @args, Bool :$json = False, Bool :$brief = False
                    --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! '';
    return $o.fail('reports', "it is show, record, add, find, related, check or sweep, not '$sub'",
        'see what each does', '321 help reports')
        unless $sub eq any(<show record add find related check sweep>);
    return $o.fail('reports', 'a report is kept in a repository, and this directory is in none',
        'work from inside the repository, or name it', "321 --workspace <repo> reports $sub") if $place eq '';
    given $sub {
        when 'show'   { reports-show-cmd($o, $place, @a) }
        when 'record' { record-cmd($o, $place, $home, @a) }
        when 'add'    { add-cmd($o, $place, $env, @a) }
        when 'find'   { find-cmd($o, $place, @a) }
        when 'related' { related-cmd($o, $place, @a) }
        when 'check'  { check-cmd($o, $place) }
        when 'sweep'  { sweep-cmd($o, $place, @a) }
    }
}

#| `321 reports show`: a report, or a digest of reports.
my sub reports-show-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('reports show', 'say which report',
        'for example', '321 reports show paydance/2/1');
    my %r = resolve($place, $where);
    return $o.fail('reports show', %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return show-digest($o, $place, %r) if %r<kind> eq 'digest';
    return $o.fail('reports show', "%r<address> is a %r<kind>, not a report", 'see it', "321 operations show $where")
        unless %r<kind> eq 'report';
    show-report($o, $place, %r);
}

#| Consolidate the reports here into digests: no model, nothing rewritten,
#| and nothing made where nothing is new.
my sub sweep-cmd(Out $o, Str $place, @a --> Int) {
    my $which = @a.shift // '';
    if $which ne '' {
        my %r = resolve($place, $which);
        return $o.fail('reports sweep', %r<error>, 'see the operations here', '321 operations') if %r<error>;
        $which = %r<operation><name>;
    }
    my $t0 = now;
    my @r = sweep($place, :operation($which));
    my $ms = ((now - $t0) * 1000).round;
    if $o.json {
        $o.doc(%(
            schema     => '321-reports-sweep/1',
            ms         => $ms,
            operations => @r.map({ sweep-record($_) }),
        ));
        return 0;
    }
    if $o.brief { $o.say(sweep-brief-line($_)) for @r; return 0 }
    my @made = @r.grep(*<address>);
    $o.say(header('reports sweep', place-name($place)), '');
    for @r -> %x {
        if %x<error> { $o.say("  {glyph('no')} %x<operation>: %x<error>"); next }
        if %x<unchanged> { $o.say("  {glyph('yes')} %x<operation>: nothing new, %x<why>"); next }
        $o.say("  {glyph('yes')} {as-typed(%x<address>)}  %x<headline>");
    }
    $o.say('', row-lines('took', "{$ms} ms, no model").join("\n"), '',
        'a digest is the runtime\'s word about what the reports say; every report stays as written');
    $o.say('', @made ?? next-text('read one', "321 reports show {as-typed(@made[0]<address>)}")
                     !! next-text('see the operations', '321 operations'));
    0;
}

#| One operation the sweep looked at, as a record of the JSON list.
my sub sweep-record(%x --> Hash) {
    %(
        operation => %x<operation>,
        made      => (%x<address> // Nil),
        why       => (%x<why> // Nil),
        error     => (%x<error> // Nil),
    );
}

#| One operation the sweep looked at, as a brief record.
my sub sweep-brief-line(%x) {
    return brief-line('failed', %x<operation>, %x<error>) if %x<error>;
    return brief-line('unchanged', %x<operation>, %x<why>) if %x<unchanged>;
    brief-line('made', %x<address>, %x<coversCount>, %x<headline>);
}

my sub show-digest(Out $o, Str $place, %r --> Int) {
    my %d = %r<digest>;
    return show-a-digest-part($o, %d, %r<part>) if %r<part>;
    if $o.json { $o.doc(%d); return 0 }
    if $o.brief { $o.say(brief-line(%d<address>, %d<coversCount>, %d<headline>)); return 0 }
    my $at = as-typed(%d<address>);
    $o.say(header('reports show', %d<address>), '', "{glyph('yes')} %d<headline>", '');
    $o.say(row-lines('covers', "{many-of(%d<coversCount>, 'report')}, %d<span><from> to %d<span><to>").join("\n"));
    $o.say(row-lines('replaces', as-typed(%d<replaces><address>)).join("\n")) if %d<replaces>;
    # the part of the digest that holds each chunk, for the line that says
    # how to read the rest of a long one
    my %part-of =
        steps       => 'steps',
        decided     => 'decisions',
        found       => 'findings',
        open        => 'open',
        contradicts => 'contradictions',
        superseded  => 'superseded',
        suggests    => 'suggested';
    for digest-chunks(%d) -> ($label, @items) {
        next unless @items;
        $o.say('');
        $o.say(row-lines($label, @items[0]).join("\n"));
        $o.say(row-lines('', $_).join("\n")) for @items[1 .. (5 min @items.end)];
        my $part = %part-of{$label};
        $o.say(row-lines('', "{@items - 6} more: 321 reports show $at#$part").join("\n")) if @items > 6;
    }
    my $evidence = %d<decisions>[0]<from>[0] // %d<findings>[0]<from>[0] // %d<steps>[0]<latest> // %d<address>;
    $o.say('',
        'the runtime\'s word about what the reports say, each item naming its reports; they stay as written', '',
        next-text('see the evidence for an item', "321 reports show {as-typed($evidence)}"));
    0;
}

#| One part of a digest, alone, for the program that asked for just that.
my sub show-a-digest-part(Out $o, %d, $part --> Int) {
    given $part {
        when 'headline' { $o.say(%d<headline>) }
        when 'summary'  { $o.say(digest-text(%d)) }
        when 'covers'   { $o.doc(%( items => %d<covers> )) }
        default         { $o.doc(%( items => %d{$_} // [] )) }
    }
    0;
}

#| What a digest says, in the order it is shown: each label with its items.
my sub digest-chunks(%d --> List) {
    (
        ('steps',       %d<steps>.map({ "{as-typed(.<step>)} {.<status>}: {.<headline>}" })),
        ('decided',     %d<decisions>.map({ "$_<text> ({.<from>.map(&as-typed).join(', ')})" })),
        ('found',       %d<findings>.map({ "$_<text> ($_<basis>; {.<from>.map(&as-typed).join(', ')})" })),
        ('open',        %d<open>.map({ "$_<text> ({as-typed(.<from>[0])})" })),
        ('contradicts', %d<contradictions>.map({ "{as-typed(.<report>)} contradicts {as-typed(.<contradicts>)}" })),
        ('superseded',  %d<superseded>.map({ "{as-typed(.<report>)} by {.<by>.map(&as-typed).join(', ')}" })),
        ('suggests',    %d<suggested>.map({ "$_<text> (a suggestion; a person makes it a lesson)" })),
    );
}

my sub show-report(Out $o, Str $place, %r --> Int) {
    my %t = %r<report>;
    return show-a-report-part($o, $place, %r) if %r<part>;
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(brief-line(%t<address>, %t<status>, %t<headline>)); return 0 }
    my $who = %t<by><kind> eq 'unstated'
        ?? 'whoever wrote it did not say'
        !! "%t<by><kind>" ~ (%t<by><name> ?? " %t<by><name>" !! '');
    $o.say(header('reports show', %t<address>), '', "{status-glyph(%t<status>)} %t<headline>", '');
    $o.say(row-lines('written by', "$who, %t<recorded>").join("\n"));
    $o.say(row-lines('asked', %t<intention><objective>).join("\n")) if %t<intention> && %t<intention><objective>;
    $o.say(row-lines('run', "%t<run><runId>, receipt {%t<run><receiptDigest>.substr(0, 19)}").join("\n"))
        if %t<run> && %t<run><runId>;
    $o.say('', wrap-at(%t<summary>, 76).map({ "  $_" })) if %t<summary> ne '' && %t<summary> ne %t<headline>;
    my @chunks = ('found',    %t<findings>.map({ "$_<text> ($_<basis>)" })),
                 ('decided',  %t<decisions>),
                 ('open',     %t<unresolved>),
                 ('touches',  %t<affects>),
                 ('next',     %t<next>),
                 ('suggests', %t<suggestedLessons>.map({ "$_ (a suggestion; a person makes it a lesson)" })),
                 ('links',    %t<links>.map({ "$_<rel> $_<address>" }));
    for @chunks -> ($label, @items) {
        next unless @items;
        $o.say('');
        $o.say(row-lines($label, @items[0]).join("\n"));
        $o.say(row-lines('', $_).join("\n")) for @items[1..*];
    }
    $o.say('', 'what a report says is its writer\'s word, kept as written; it grants nothing', '',
        next-text('read one part, as little as you need', "321 reports show {as-typed(%t<address>)}#summary"));
    0;
}

#| One part of a report, alone: a document for a list or a record, and
#| words as they are.
my sub show-a-report-part(Out $o, Str $place, %r --> Int) {
    my %t = %r<report>;
    my $v = report-part($place, %t, %r<part>);
    return $o.fail('reports show', "%r<address> has no %r<part>") without $v;
    if $v ~~ Associative | Positional { $o.doc($v ~~ Associative ?? %$v !! %( items => @$v )) }
    else { $o.w.print($v ~ ($v.ends-with("\n") ?? '' !! "\n")) }
    0;
}

my sub publish(Out $o, Str $place, Str $cmd, Str $step-addr, %in --> Int) {
    my %r = resolve($place, $step-addr);
    return $o.fail($cmd, %r<error>, 'see the operations here', '321 operations') if %r<error>;
    return $o.fail($cmd, "%r<address> is a %r<kind>; a report goes on a step",
        'name the step', "321 $cmd ... --step {as-typed(%r<address>)}/1") unless %r<kind> eq 'step';
    my %t = (try add-report($place, %r<operation><name>, %r<step><n>.Int, %in))
        // return $o.fail($cmd, ~$!.message);
    if $o.json { $o.doc(%t); return 0 }
    if $o.brief { $o.say(%t<address>); return 0 }
    $o.say(header($cmd, %t<address>), '', "{glyph('yes')} Left a report: %t<headline>", '',
        next-text('read it', "321 reports show {as-typed(%t<address>)}"));
    0;
}

my sub step-or-current(Out $o, Str $place, @a --> Str) {
    take-opt(@a, '--step') // do { my %c = current($place); %c<step> ?? "%c<operation>/%c<step>" !! Str };
}

my sub record-cmd(Out $o, Str $place, IO::Path $home, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $name = @a.shift // return $o.fail('reports record', 'say which run',
        'for example', '321 reports record 01M9Q9MQ --step paydance/2');
    return $o.fail('reports record', 'say which step the report goes on',
        'name it', "321 reports record $name --step OPERATION/STEP") without $step;
    my ($r, $err) = find-run($name, $home);
    return $o.fail('reports record', $err, 'see the runs there are', '321 status') without $r;
    my %in = report-from-run($r);
    return $o.fail('reports record', %in<error>, 'see where it is', "321 status $name") if %in<error>;
    publish($o, $place, 'reports record', $step, %in);
}

my sub read-all($in --> Str) {
    my @l;
    while $in.next -> $l { @l.push($l) }
    @l.join("\n");
}

my sub add-cmd(Out $o, Str $place, $env, @a --> Int) {
    my $step = step-or-current($o, $place, @a);
    my $src = @a.shift // return $o.fail('reports add', 'give the report as a JSON file, or - to read it',
        'for example', '321 reports add report.json --step paydance/2');
    return $o.fail('reports add', 'say which step the report goes on',
        'name it', "321 reports add $src --step OPERATION/STEP") without $step;
    return $o.fail('reports add', "no file $src") unless $src eq '-' || $src.IO.f;
    my $text = $src eq '-' ?? read-all($env.stdin) !! $src.IO.slurp;
    my $doc = try parse-json($text);
    my $shape = 'a report is a JSON object: headline, summary, findings, decisions, unresolved, next, links';
    return $o.fail('reports add', $shape) unless $doc ~~ Associative;
    publish($o, $place, 'reports add', $step, %$doc);
}

my sub find-cmd(Out $o, Str $place, @a --> Int) {
    my $words = @a.join(' ');
    return $o.fail('reports find', 'say what to look for', 'for example', '321 reports find duplicate invoice')
        if $words.trim eq '';
    my $t0 = now;
    my @f = find-reports($place, $words);
    my $ms = ((now - $t0) * 1000).round;
    my $rc = @f ?? 0 !! EXIT-FOUND;
    if $o.json {
        $o.doc(%(
            schema  => '321-reports-found/1',
            words   => $words,
            reports => @f.map({ %(
                address  => .<address>,
                status   => .<status>,
                headline => .<headline>,
            ) }),
        ));
        return $rc;
    }
    if $o.brief { $o.say(brief-line(.<address>, .<status>, .<headline>)) for @f; return $rc }
    my $found = @f ?? many-of(@f.elems, 'report') ~ " say \"$words\"" !! "none say \"$words\"";
    $o.say(header('reports find', $found), '');
    $o.say(sprintf("  %s %s  %s", status-glyph(.<status>), as-typed(.<address>), .<headline>)) for @f;
    $o.say('') if @f;
    my $searched = "{many-of(all-reports($place).elems, 'report')} in {place-name($place)}, {$ms}ms";
    $o.say(row-lines('searched', $searched).join("\n"), '');
    $o.say(@f ?? next-text('read the first', "321 reports show {as-typed(@f[0]<address>)}")
              !! next-text('try fewer words', "321 reports find {$words.words[0]}"));
    $rc;
}

my sub related-cmd(Out $o, Str $place, @a --> Int) {
    my $where = @a.shift // return $o.fail('reports related', 'say which report',
        'for example', '321 reports related paydance/1/1');
    my %r = resolve($place, $where);
    return $o.fail('reports related', %r<error>) if %r<error>;
    return $o.fail('reports related', "%r<address> is a %r<kind>, not a report") unless %r<kind> eq 'report';
    my @rel = related($place, %r<report>);
    if $o.json {
        $o.doc(%(
            schema  => '321-reports-related/1',
            report  => %r<address>,
            related => @rel.map({ related-record($_) }),
        ));
        return 0;
    }
    if $o.brief { $o.say(brief-line(.<way>, .<rel>, .<report><address>, .<report><headline> // '')) for @rel; return 0 }
    $o.say(header('reports related', %r<address>), '', "  %r<report><headline>", '');
    unless @rel { $o.say('  no report links to it, and it links to none', ''); return 0 }
    $o.say(related-line($_)) for @rel;
    $o.say('', next-text('read one', "321 reports show {as-typed(@rel[0]<report><address>)}"));
    0;
}

#| One report related to another, as a record of the JSON list.
my sub related-record(%x --> Hash) {
    %(
        way      => %x<way>,
        rel      => %x<rel>,
        address  => %x<report><address>,
        headline => %x<report><headline> // Nil,
        missing  => so %x<report><missing>,
    );
}

#| One report related to another, and which way the link runs.
my sub related-line(%x --> Str) {
    my $a = as-typed(%x<report><address>);
    return "  it %x<rel>  $a  {%x<report><headline> // '(not here)'}" if %x<way> eq 'to';
    "  $a %x<rel> it  %x<report><headline>";
}

my sub check-cmd(Out $o, Str $place --> Int) {
    my @f = |check-operations($place), |check-digests($place);
    my $n = all-reports($place).elems;
    my $rc = @f ?? EXIT-FOUND !! 0;
    if $o.json {
        $o.doc(%(
            schema  => '321-reports-check/1',
            reports => $n,
            found   => @f,
        ));
        return $rc;
    }
    if $o.brief { $o.say(@f ?? "found\t$_" !! ()) for @f; $o.say("intact\t$n") unless @f; return $rc }
    $o.say(header('reports check', place-name($place)), '');
    if @f {
        $o.say("  {glyph('no')} $_") for @f;
        $o.say('', 'nothing was changed: a report is never rewritten, and what to do with these is yours to decide');
        return EXIT-FOUND;
    }
    my $intact = "{many-of($n, 'report')}, each where its address says, every link and dossier as written.";
    $o.say(all-well('intact', $intact));
    0;
}

#| `321 issuers`: the work systems a person trusts, once, to bring their
#| signed work into this machine's Terrain.  Trust grants nothing to run.
sub issuers-command($env, @args, Bool :$json = False, Bool :$brief = False,
                    IO::Path :$home = home-dir() --> Int) is export {
    my $o = Out.new(w => $env.stdout, e => $env.stderr, :$json, :$brief);
    my @a = @args.Array;
    my $sub = @a ?? @a.shift !! 'list';
    return $o.fail('issuers', "it is list, trust, refresh, key, forget, suspend or resume, not '$sub'",
        'see what each does', '321 help issuers')
        unless $sub eq any(<list trust refresh key forget suspend resume>);
    given $sub {
        when 'list'    { list-issuers($o, $home) }
        when 'trust'   { trust-an-issuer($o, $home, @a) }
        when 'key'     { change-issuer-key($o, $home, @a) }
        when 'refresh' { refresh-an-issuer($o, $home, @a) }
        default        { forget-suspend-or-resume($o, $home, $sub, @a) }
    }
}

#| The ids of the keys an issuer's work is verified with today.
my sub live-keys(%i --> Str) { @(%i<keys> // []).grep(*<state> eq 'active').map(*<keyId>).join(' ') }

my sub list-issuers(Out $o, IO::Path $home --> Int) {
    my @i = issuers($home);
    if $o.json { $o.doc(%( schema => SCHEMA-ISSUERS, issuers => @i.Array )); return 0 }
    if $o.brief { $o.say(issuer-record($_)) for @i; return 0 }
    $o.say(header('issuers', @i ?? many-of(@i.elems, 'issuer') !! 'none trusted'), '');
    return say-no-issuer-yet($o) unless @i;
    $o.say(|issuer-lines($_)) for @i;
    $o.say('', next-text('stop one bringing work in, keeping it', '321 issuers suspend NAME'));
    0;
}

#| One issuer as a brief record: its name, state, live keys, and where its
#| work may join.
my sub issuer-record(%i) {
    brief-line(%i<name>, %i<state>, live-keys(%i), %i<terrain><refKind> // '', @(%i<terrain><places> // []).join(' '));
}

my sub say-no-issuer-yet(Out $o --> Int) {
    $o.say('Work a system issues runs as issued, and joins no Terrain here unless a person links it. '
               ~ 'Trust an issuer once',
           'and its signed work keeps its own operations here, each reference to one, without asking again. '
               ~ 'It grants nothing.', '',
           next-text('trust one', '321 issuers trust NAME --key BASE64 --link-kind KIND --place DIR'));
    0;
}

#| One issuer on the list: its state and keys, then what is revoked, what
#| it offers, and where its work may join.
my sub issuer-lines(%i --> List) {
    my $where = @(%i<terrain><places> // []).map({ $_ eq 'any' ?? 'any repository' !! $_ }).join(', ');
    my @k = @(%i<keys> // []);
    my $mark = %i<state> eq 'active' ?? glyph('yes') !! '◫';
    my $keys = "{many-of(@k.grep(*<state> eq 'active').elems, 'key')} ({live-keys(%i)})";
    my $required = %i<requireSignature> ?? ', signatures required' !! '';
    my @l = "  $mark %i<name>  $keys$required  %i<state>, since %i<at>";
    @l.push("      key $_<keyId> revoked, $_<at>") for @k.grep(*<state> eq 'revoked');
    @l.push("      key $_<keyId> offered, endorsed by $_<endorsedBy>: 321 issuers key %i<name> --accept $_<keyId>")
        for @(%i<offers> // []);
    @l.push((%i<terrain><refKind> // '') ne ''
        ?? "      its %i<terrain><refKind> references join operations of their own in: $where"
        !! '      trusted for signatures only: its work joins no operation of itself');
    @l.List;
}

my sub trust-an-issuer(Out $o, IO::Path $home, @a --> Int) {
    my $key = take-opt(@a, '--key') // '';
    my $kind = take-opt(@a, '--link-kind') // '';
    my $until = take-opt(@a, '--valid-until') // '';
    my $require = so @a.first('--require-signature');
    my @rest = @a.grep(* ne '--require-signature');
    my @places = take-every(@rest, '--place');
    my $name = @rest[0] // '';
    my $example = '321 issuers trust 123.do --key BASE64 --link-kind track --place .';
    return $o.fail('issuers trust', 'say the issuer and its public key', 'for example', $example)
        if $name eq '' || $key eq '';
    my %r = trust-issuer($home, $name, $key,
        ref-kind    => $kind,
        :@places,
        by          => %*ENV<USER> // '',
        :$require,
        valid-until => $until,
    );
    return $o.fail('issuers trust', %r<error>, 'for example', $example) if %r<error>;
    my $kid = %r<issuer><keys>[0]<keyId>;
    if $o.brief || $o.json { $o.say(brief-line($name, 'active', $kid)); return 0 }
    my $refused = $require ?? '; work naming it that comes unsigned, or whose signature fails, is refused' !! '';
    my $joins = $kind ne ''
        ?? " Work $name signs, with a $kind reference, now keeps an operation of its own here, made the first time and"
        !! " Its signatures are checked; its work joins no operation of itself.";
    my @after = $kind ne ''
        ?? ('joined after that, told what earlier work on it found. Nothing else is joined, and it grants nothing.',)
        !! ();
    $o.say(header('issuers trust', $name), '',
        "{glyph('yes')} Trusted, by key {$kid}$refused." ~ $joins,
        |@after,
        |(%r<was> ?? ('', "It was trusted before; that trust, and its keys, are replaced.") !! ()), '',
        next-text('see what work it has brought in', '321 operations links'));
    0;
}

my sub change-issuer-key(Out $o, IO::Path $home, @a --> Int) {
    my $add = take-opt(@a, '--add') // '';
    my $revoke = take-opt(@a, '--revoke') // '';
    my $accept = take-opt(@a, '--accept') // '';
    my $until = take-opt(@a, '--valid-until') // '';
    my $name = @a[0] // '';
    return $o.fail('issuers key', 'say the issuer, and --add a key, --accept a key it offers, or --revoke a key id',
        'for example', '321 issuers key api.123.do --revoke 0123456789abcdef')
        if $name eq '' || ($add eq '' && $revoke eq '' && $accept eq '');
    my %r = issuer-key($home, $name, :$add, :$revoke, :$accept, :valid-until($until));
    return $o.fail('issuers key', %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
    my $what = $revoke ne '' ?? 'revoked' !! $accept ne '' ?? 'accepted' !! 'added';
    if $o.brief || $o.json { $o.say(brief-line($name, $what)); return 0 }
    my $done = $what eq 'revoked'
        ?? "Revoked. Work signed with key $revoke is refused from now on, and the key is never trusted again."
        !! ($what eq 'accepted' ?? 'Accepted. ' !! 'Added. ')
            ~ 'Work signed with it now joins as work signed with the others does; '
            ~ 'the others keep verifying until revoked.';
    $o.say(header('issuers key', $name), '', glyph('yes') ~ ' ' ~ $done, '');
    0;
}

my sub refresh-an-issuer(Out $o, IO::Path $home, @a --> Int) {
    my $from = take-opt(@a, '--from') // '';
    my $name = @a[0] // '';
    return $o.fail('issuers refresh', "say the issuer, and --from the file of its key document (or - to read it)",
        'for example', '321 issuers refresh api.123.do --from keys.json')
        if $name eq '' || $from eq '';
    my $text = $from eq '-' ?? $*IN.slurp !! ($from.IO.f ?? $from.IO.slurp !! '');
    my $doc = try parse-json($text);
    return $o.fail('issuers refresh', "$from is not a key document") unless $doc ~~ Associative;
    my %r = refresh-issuer($home, $name, %$doc);
    return $o.fail('issuers refresh', %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
    if $o.json {
        $o.doc(%(
            schema     => '321-issuers-refresh/1',
            issuer     => $name,
            revoked    => %r<revoked>,
            offered    => %r<offered>,
            appears    => %r<appears>,
            shortened  => %r<shortened>,
            unverified => %r<unverified>,
        ));
        return 0;
    }
    if $o.brief { $o.say(|refresh-records(%r)); return 0 }
    $o.say(|refresh-lines($name, %r));
    0;
}

my sub refresh-records(%r --> List) {
    ( |@(%r<revoked>).map({ brief-line('revoked', $_) }),
      |@(%r<offered>).map({ brief-line('offered', $_) }),
      |@(%r<appears>).map({ brief-line('appears', $_) }) );
}

#| What an issuer's key document changed here, a line a key, and the one
#| thing to do about it.
my sub refresh-lines(Str $name, %r --> List) {
    my @l = header('issuers refresh', $name), '';
    @l.push("  ✕ key $_ revoked: work signed with it is refused from now on") for @(%r<revoked>);
    @l.push("  ? key $_ is offered, endorsed by a key you trust: nothing signed with it joins until you accept it")
        for @(%r<offered>);
    @l.push("  ? key $_ appears, not endorsed: compare its fingerprint with what $name shows you before adding it")
        for @(%r<appears>);
    @l.push("  · key $_ now ends sooner, as $name says") for @(%r<shortened>);
    @l.push("  ? {$_}: its signatures did not hold, and nothing came of it") for @(%r<unverified>);
    @l.push("{glyph('yes')} Up to date: no key revoked, offered or new.")
        unless %r<revoked> || %r<offered> || %r<appears> || %r<unverified>;
    @l.push('');
    @l.push(%r<offered> ?? next-text('trust the key it offers', "321 issuers key $name --accept {%r<offered>[0]}")
                        !! next-text('see the issuers trusted here', '321 issuers'));
    @l.List;
}

my sub forget-suspend-or-resume(Out $o, IO::Path $home, Str $sub, @a --> Int) {
    my $name = @a[0] // return $o.fail("issuers $sub", 'say the issuer', 'for example', "321 issuers $sub 123.do");
    my %r = $sub eq 'forget'
        ?? forget-issuer($home, $name)
        !! set-issuer-state($home, $name, $sub eq 'suspend' ?? 'suspended' !! 'active');
    return $o.fail("issuers $sub", %r<error>, 'see the issuers trusted here', '321 issuers') if %r<error>;
    if $o.brief || $o.json { $o.say(brief-line($name, $sub)); return 0 }
    $o.say(header("issuers $sub", $name), '', glyph('yes') ~ ' ' ~ what-the-issuer-does-now($sub), '');
    0;
}

#| What an issuer forgotten, suspended or resumed does from now on.
my sub what-the-issuer-does-now(Str $sub --> Str) {
    given $sub {
        when 'forget'  {
            'Forgotten. Its work runs as issued and joins nothing here of itself. '
                ~ 'The operations it made, and their reports, stay.'
        }
        when 'suspend' { 'Suspended. Its work joins nothing here until you resume it; the trust is kept.' }
        default        { 'Resumed. Its signed work joins its operations here again.' }
    }
}
