# Copyright Nige Ltd. Author: Nigel Hamilton.
# What an agent is told of earlier work, three ways, measured without a
# model: see lib/Do321/Bench/Terrain.rakumod and docs/terrain-measurement.md.
# Usage: rakupp -Ilib bench/terrain.raku [--budget N] [--json] [SCENARIO...]
use Do321::Bench::Terrain;
use Do321::JSON;

sub MAIN(*@names, Int :$budget = 1200, Bool :$json = False) {
    my $root = $*TMPDIR.add("terrain-bench-{$*PID}");
    $root.mkdir;
    LEAVE run 'rm', '-rf', $root.Str;
    my @rows = (@names || SCENARIOS.keys.sort).map({ |run-scenario($_, $root, :$budget) });
    if $json { .&encode-json.say for @rows } else { print terrain-report(@rows) }
}
