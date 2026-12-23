# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Runs;

#| runs and harnesses: what is here.  Every run with its phase, and the
#| engines this machine has, with what each can do for a person watching.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Run::Dir;
use Do321::Harness::Names;
use Do321::CLI::Mission::Asked;
use Do321::CLI::Mission::Saying;
use Do321::Words;

constant EXIT-OK       = 0;

#| Every run here with its phase, one record per line.  A stand-in for
#| the live section of `321 log` until that lands.
sub cmd-runs(AskedOfMissionControl $asked --> Int) is export {
    my @rows;
    for all-runs() -> $r {
        my %l = liveness($r);
        my %run = $r.run;
        # a run started elsewhere has no run.json: its package and receipt say who and what
        my %wp = %run ?? %() !! ((read-json-file($r.package-file, :group-ok) // {}).Hash);
        my %rc = %run ?? %() !! $r.receipt;
        @rows.push(%(
            runId   => $r.id,
            phase   => %l<phase>,
            outcome => %l<outcome> // '',
            agent   => %run<agent><id> // (%rc<agent> // {})<id> // '',
            harness => ((%run<harness> // {})<requested> || (%rc<harness> // {})<adapter> // ''),
            request => %run<request> // %wp<objective> // '',
            why     => %l<why> // '',
        ));
    }
    if $asked.json { say encode-json(%( runs => @rows )); return EXIT-OK }
    say record-line(.<runId>, .<phase>, .<outcome>, .<agent>, .<harness>, .<request>) for @rows;
    EXIT-OK;
}

# ---------------------------------------------------------------- harnesses

#| The engines this machine has, whether 321 drives each, and what each
#| can do for a person watching a run.
sub cmd-harnesses(AskedOfMissionControl $asked --> Int) is export {
    my @h = harness-records();
    if $asked.json { say encode-json(%( schema => SCHEMA-HARNESS-CAPABILITIES, harnesses => @h )); return EXIT-OK }
    if $asked.brief {
        say record-line(.<name>, (.<ready> ?? 'ready' !! .<available> ?? 'not driven' !! 'not installed'), .<version>,
            .<enforces>.join(','), .<cannot>.join(',')) for @h;
        return EXIT-OK;
    }
    my $ready = @h.grep(*<ready>).elems;
    say title('harness can', phrase('mission.harnesses-ready', :$ready, all => +@h));
    say '';
    say-a-harness($_) for @h;
    say '';
    my $first = (@h.first(*<ready>) // @h[0] // {})<name> // 'NAME';
    say next-text(phrase('mission.run-an-agent-on-one'), phrase('mission.start-on-the-harness', name => $first));
    EXIT-OK;
}

#| One harness: whether it is here and driven, and what it enforces.
my sub say-a-harness(%h) {
    my $state = %h<ready>     ?? phrase('mission.ready-at-version', version => %h<version>)
             !! %h<available> ?? phrase('mission.installed-but-not-driven', version => %h<version>)
             !!                  phrase('mission.not-here-because', reason => %h<reason>);
    my $standing = %h<standing> eq 'supported' ?? '' !! "{%h<standing>}; ";
    .say for row-lines(%h<display> ~ ':', $standing ~ $state);
    return unless %h<available>;
    .say for row-lines('  enforces:', %h<enforces>.join(', '));
    .say for row-lines('  cannot:', %h<cannot>.join(', ') || phrase('mission.nothing-it-is-asked-for'));
    for (%h<native> // {}).sort(*.key) -> $n { .say for row-lines('  its own:', native-words($n.key, $n.value)) }
}
