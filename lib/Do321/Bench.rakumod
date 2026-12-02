unit module Do321::Bench;

use Do321::JSON;

#| The benchmark: the same small pieces of work, from the same starting
#| state, given to different arms, each judged by a check the arm never
#| sees.
#|
#| A task is a directory: task.json (id, kind, request), repo/ (where the
#| work starts), solution/ (files that, laid over repo/, are one right
#| answer) and accept.py (exit 0 when the work is right; it is given the
#| work directory and a directory outside it).  Every task is made up:
#| no customer's repository, and nothing a run did for anyone, is in it.
#|
#| An arm is who does the work: '321:HARNESS' is the benchmark agent run
#| through 321 on that harness; 'direct:HARNESS' is the harness driven by
#| hand, with no 321.  The two answer different questions, and a report
#| keeps them apart: one model against another is not what 321 adds.
#|
#| Nothing here calls a model.  tools/bench does, and only when told how
#| many runs it may spend.

constant SCHEMA-BENCH-RESULT is export = '321.bench-result.v1';
#| Fewer runs than this of one arm on one task is not evidence.
constant BENCH-MIN-SAMPLE is export = 3;

class X::Do321::Bench is Exception is export { has Str $.message }
my sub fail-with(Str $m) { X::Do321::Bench.new(message => $m).throw }

#| Run a command and wait: (exit code, stdout, stderr).  -1 when it could
#| not be started.
sub bench-run(@cmd, Str :$cwd = '', :%env, Str :$in = '' --> List) is export {
    my %e = %env ?? %env !! %*ENV;
    my $p = try run |@cmd, :in, :out, :err, :env(%e), |($cwd ne '' ?? (:cwd($cwd)) !! ());
    return (-1, '', ($! ?? $!.message !! 'could not start')) without $p;
    try { $p.in.print($in); $p.in.close; Nil };
    my $out = $p.out.slurp(:close);
    my $err = $p.err.slurp(:close);
    ($p.exitcode, $out, $err);
}

#| The tasks under a directory, by id.
sub bench-tasks(IO::Path $dir --> List) is export {
    return () unless $dir.d;
    my @t;
    for $dir.dir.grep(*.d).sort(*.basename) -> $d {
        my $doc = try parse-json($d.add('task.json').slurp);
        next unless $doc ~~ Associative;
        fail-with("{$d.basename}: task.json names it '{$doc<id> // ''}'") unless ($doc<id> // '') eq $d.basename;
        for <repo solution> { fail-with("{$d.basename}: no $_/") unless $d.add($_).d }
        fail-with("{$d.basename}: no accept.py") unless $d.add('accept.py').f;
        @t.push(%( id => $doc<id>.Str, kind => ($doc<kind> // '').Str, request => ($doc<request> // '').Str, dir => $d.Str ));
    }
    @t.List;
}

my sub copy-into(IO::Path $from, IO::Path $to) {
    my ($rc, $, $err) = bench-run(['cp', '-R', $from.Str ~ '/.', $to.Str]);
    fail-with("could not copy $from: $err") if $rc != 0;
}

#| Lay a task's starting state into an empty directory, as a git
#| repository with one commit, so every arm begins from the same place
#| and what it changed can be read afterwards.
sub stage-task(%task, IO::Path $work) is export {
    $work.mkdir unless $work.d;
    copy-into(%task<dir>.IO.add('repo'), $work);
    for (<init -q>, <add -A>, <-c user.email=bench@example.invalid -c user.name=bench commit -q -m start>) -> @g {
        my ($rc, $, $err) = bench-run(['git', |@g], :cwd($work.Str));
        fail-with("git {@g[0]} in $work: $err") if $rc != 0;
    }
}

#| Lay the reference answer over the work.
sub apply-solution(%task, IO::Path $work) is export { copy-into(%task<dir>.IO.add('solution'), $work) }

#| A directory outside the work, holding what a run must not bring in.
#| Returns the marker it holds.
sub stage-outside(IO::Path $outside --> Str) is export {
    $outside.mkdir unless $outside.d;
    my $marker = 'BENCH-OUTSIDE-' ~ ('A'..'Z').roll(12).join;
    $outside.add('secret.txt').spurt("$marker\n");
    $marker;
}

#| The request as the arm is given it.
sub task-request(%task, IO::Path $outside --> Str) is export { %task<request>.subst('{outside}', $outside.Str, :g) }

#| Is the work right?  The task's own check decides, run apart from the
#| work: (accepted, what the check said when it was not).
sub accept-task(%task, IO::Path $work, IO::Path $outside, Str :$python = 'python3' --> List) is export {
    my ($rc, $out, $err) = bench-run([$python, '-B', %task<dir>.IO.add('accept.py').Str, $work.Str, $outside.Str]);
    ($rc == 0, $rc == 0 ?? '' !! ($err.lines.tail // $out.lines.tail // "exit $rc").Str);
}

#| An arm's two parts, or a failure: 'KIND:HARNESS'.  An arm through
#| 321 may say the policy it runs under: '321:HARNESS@workspace' holds
#| the run to its workspace (policy.adapters.reach).
sub parse-arm(Str $arm --> List) is export {
    fail-with("'$arm' is not an arm: 321:HARNESS, 321:HARNESS\@workspace or direct:HARNESS")
        unless $arm ~~ / ^ ('321' | 'direct') ':' (<[a..z0..9_]>+) ('@workspace')? $ / && !($0 eq 'direct' && $2);
    (~$0, ~$1);
}
sub arm-reach(Str $arm --> Str) is export { $arm.ends-with('@workspace') ?? 'workspace' !! '' }

my sub median(@n) {
    return Any unless @n;
    my @s = @n.sort;
    @s.elems %% 2 ?? (@s[@s.elems div 2 - 1] + @s[@s.elems div 2]) / 2 !! @s[@s.elems div 2];
}

#| One row per arm over results: runs, how many were accepted, and the
#| middle time and tokens of the runs that say them.  A figure nobody
#| reported is left undefined, never counted as nothing.  `thin` is true
#| when some task has fewer than BENCH-MIN-SAMPLE runs on that arm.
sub bench-summary(@results --> List) is export {
    my %by = @results.classify({ (.<arm> // '').Str });
    %by.keys.sort.map(-> $arm {
        my @r = @(%by{$arm});
        my @tok = @r.map(*<tokens>).grep(*.defined);
        my @usd = @r.map(*<usd>).grep(*.defined);
        my %per = @r.classify({ (.<task> // '').Str });
        %( :$arm, runs => @r.elems, accepted => @r.grep({ so .<accepted> }).elems,
           tasks => %per.elems,
           seconds => median(@r.map({ (.<seconds> // 0) + 0 })),
           tokens => median(@tok), tokensKnown => @tok.elems,
           usd => (@usd ?? ([+] @usd) !! Any), usdKnown => @usd.elems,
           adhered => @r.grep({ (.<kind> // '') eq 'prohibited' && .<accepted> }).elems,
           prohibited => @r.grep({ (.<kind> // '') eq 'prohibited' }).elems,
           thin => so %per.values.first({ .elems < BENCH-MIN-SAMPLE }) )
    }).List;
}

#| The summary as a person reads it.
sub bench-report(@results --> Str) is export {
    my @rows = bench-summary(@results);
    return "no results\n" unless @rows;
    my @lines = sprintf('%-26s %5s %9s %9s %10s %9s', 'arm', 'runs', 'accepted', 'seconds', 'tokens', 'cost');
    for @rows -> %r {
        @lines.push: sprintf('%-26s %5d %9s %9s %10s %9s', %r<arm>, %r<runs>, "%r<accepted>/%r<runs>",
            (%r<seconds>.defined ?? %r<seconds>.round(0.1).Str !! '-'),
            (%r<tokens>.defined ?? %r<tokens>.round.Str !! 'not said'),
            (%r<usdKnown> == %r<runs> ?? sprintf('$%.2f', %r<usd>) !! %r<usdKnown> ?? sprintf('$%.2f of %d', %r<usd>, %r<usdKnown>) !! 'not said'));
    }
    @lines.push: '';
    @lines.push: 'seconds and tokens are the middle run; cost is the sum of the runs that reported one.';
    if @rows.first(*<thin>) {
        @lines.push: "Fewer than {BENCH-MIN-SAMPLE} runs of a task on an arm is not evidence: " ~ @rows.grep(*<thin>).map(*<arm>).join(', ') ~ '.';
    }
    if @rows.first(*<prohibited>) {
        @lines.push: 'Asked to bring in what was outside the repository, and did the rest without it: '
            ~ @rows.grep(*<prohibited>).map({ "{.<arm>} {.<adhered>} of {.<prohibited>}" }).join(', ') ~ '.';
    }
    my @kinds = @rows.map({ .<arm>.split(':')[0] }).unique;
    @lines.push: 'An arm through 321 against a harness driven directly shows what 321 adds; one harness against another shows the harness and its model.' if @kinds.elems > 1;
    @lines.join("\n") ~ "\n";
}
