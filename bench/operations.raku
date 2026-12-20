# Copyright Nige Ltd. Author: Nigel Hamilton.
# How long recall takes over a place's reports, as a scan of the files.
# Usage: rakupp -Ilib bench/operations.raku [REPORTS]   (default 2000)
# Prints one line per measure; nothing is kept after.
use Do321::Operations;

my $n = (@*ARGS[0] // 2000).Int;
my $place = $*TMPDIR.add("operations-bench-{$*PID}");
$place.mkdir;
run 'git', '-C', $place.Str, 'init', '-q';
new-operation(~$place, 'bench');
my $steps = ($n / 50).ceiling;
new-step(~$place, 'bench', "step $_") for 1..$steps;
my $t0 = now;
for ^$n -> $i {
    add-report(~$place, 'bench', ($i % $steps) + 1, %( headline => "note $i about " ~ <invoices ledgers refunds payouts>[$i % 4],
        summary => 'routine work ' x 20, decisions => ["decided $i"] ));
}
my $write = now - $t0;
my sub ms(&f, Int $times = 20) { my $t = now; f() for ^$times; ((now - $t) / $times * 1000).round(0.1) }
say "reports            $n over $steps steps";
say "publish           {($write / $n * 1000).round(0.01)} ms a report";
say "resolve by addr   {ms({ resolve(~$place, "bench/7/20", current => %()) })} ms";
say "resolve by id     {my $id = resolve(~$place, 'bench/7/20', current => %())<report><id>; ms({ resolve(~$place, $id, current => %()) }, 5)} ms";
say "find by words     {ms({ find-reports(~$place, 'refunds 1999') }, 5)} ms";
say "related           {my %t = resolve(~$place, 'bench/7/20', current => %())<report>; ms({ related(~$place, %t) }, 5)} ms";
say "check             {ms({ check-operations(~$place) }, 1)} ms";
run 'rm', '-rf', $place.Str;
