# What an agent is told of earlier work, three ways, measured without a
# model: see lib/Do321/MindBench.rakumod and docs/mindspace-measurement.md.
# Usage: rakupp -Ilib bench/mindspace.raku [--budget N] [--json] [SCENARIO...]
use Do321::MindBench;
use Do321::JSON;

sub MAIN(*@names, Int :$budget = 1200, Bool :$json = False) {
    my $root = $*TMPDIR.add("mind-bench-{$*PID}");
    $root.mkdir;
    LEAVE run 'rm', '-rf', $root.Str;
    my @rows = (@names || SCENARIOS.keys.sort).map({ |run-scenario($_, $root, :$budget) });
    if $json { .&encode-json.say for @rows } else { print mind-report(@rows) }
}
