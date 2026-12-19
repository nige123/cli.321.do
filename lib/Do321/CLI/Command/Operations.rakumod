unit module Do321::CLI::Command::Operations;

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
use Do321::CLI::Command::Operations::Answer;
use Do321::CLI::Command::Reports;
use Do321::CLI::Command::Operations::Links;
use Do321::CLI::Command::Operations::Dossier;
use Do321::CLI::Command::Operations::Steps;
use Do321::CLI::Command::Operations::Wake;

#| The words `321 operations` and `321 reports`: the screens over Do321::Operations.
#| The place is the repository the command is typed in; outside one there
#| are no operations.  `--json` gives the document, `--brief` one record per
#| line; a single part of a report (`#summary`) is printed alone, for the
#| program that asked for just that much.

my sub steps-word(Int $n --> Str) { many-of($n, 'step') }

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

