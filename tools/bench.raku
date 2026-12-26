# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::JSON;
use Do321::Bench;
use Do321::Bench::Compare;
use Do321::Bench::StandIn;
use Do321::Bench::Terrain;

my $root = $*PROGRAM.absolute.IO.parent.parent;
my $tasks-dir = $root.add('bench/tasks');

# Spend.  Every run is charged in a ledger kept across invocations, at what
# the harness reported (claude: its total_cost_usd, the price of the
# tokens at API rates, whatever the account) or, where a harness reports
# no money (codex), at an estimate from its tokens that errs high.  A run
# starts only while what is spent, what runs elsewhere have reserved, and
# the most this run may spend, stay under the ceiling; that most is
# reserved in the ledger, under a lock, before the run starts, and settled
# by its charge after.  A reservation never settled (a bench that died)
# keeps counting until a person removes it.  With a ceiling, only a harness
# that holds a spend limit in flight is run: a check before a run bounds
# nothing once the run has started.  Pounds from dollars at a rate that
# errs high too.
constant GBP-PER-USD = 0.82;
constant USD-PER-MTOK-ESTIMATE = 5;
my $ledger = %*ENV<DO_321_BENCH_LEDGER> ?? %*ENV<DO_321_BENCH_LEDGER>.IO !! $root.add('bench/results/spend.ndjson');
sub spent-gbp(--> Numeric) {
    return 0 unless $ledger.e;
    my @e = $ledger.lines.map({ (try parse-json($_)) // {} });
    my %settled = @e.grep(*<settles>).map({ .<settles> => True });
    [+] @e.map({ .<reserve> ?? (%settled{.<reserve>} ?? 0 !! (.<gbp> // 0)) !! (.<gbp> // 0) });
}
# one bench at a time reads and writes the ledger: a directory made is the lock
sub locked(&work) {
    $ledger.parent.mkdir unless $ledger.parent.d;
    my $lock = $ledger.parent.add('spend.lock');
    my $tries = 0;
    until (try { mkdir($lock.Str); True }) && $lock.d && !$lock.add('held').e {
        die "the spend ledger has been locked for a minute ($lock): another bench is running, or one died holding it" if ++$tries > 600;
        sleep 0.1;
    }
    $lock.add('held').spurt(~$*PID);
    LEAVE { $lock.add('held').unlink; $lock.rmdir }
    work();
}
#| Reserve the most a run may spend, if it fits under the ceiling: the id, or Nil
sub reserve(Str $task, Str $arm, Numeric $usd, Numeric $ceiling --> Str) {
    locked({
        my $gbp = ($usd * GBP-PER-USD).round(0.0001);
        my $spent = spent-gbp();
        if $spent + $gbp > $ceiling {
            note sprintf('bench run: stopped before %s on %s: £%.2f spent or reserved of £%.2f, and a run may spend up to £%.2f', $task, $arm, $spent, $ceiling, $gbp);
            return Str;
        }
        my $id = "{$*PID}-{now.Rat.round(0.001)}";
        my $h = $ledger.open(:a); $h.say(encode-json(%( at => stamp(), :$task, :$arm, reserve => $id, usd => $usd, :$gbp ))); $h.close;
        $id;
    });
}
sub charge(%r, Str $settles = '') {
    my $usd = %r<usd> // ((%r<tokens> // 0) * USD-PER-MTOK-ESTIMATE / 1_000_000);
    locked({
        my $h = $ledger.open(:a);
        $h.say(encode-json(%( at => stamp(), task => %r<task>, arm => %r<arm>, usd => $usd, basis => (%r<usd>.defined ?? 'harness' !! 'estimate from tokens'),
                              gbp => ($usd * GBP-PER-USD).round(0.0001), |($settles ne '' ?? (:$settles) !! ()) )));
        $h.close;
    });
}
# the harnesses that hold a spend limit while they run (321 passes it on)
constant SPEND-HOLDING = <claude_code>;

sub scratch(Str $what --> IO::Path) {
    # under the home directory: a harness's sandbox may show nothing of /tmp
    my $d = $*HOME.add('.cache').add("321-bench-{$*PID}").add($what);
    bench-run(['mkdir', '-p', $d.Str]);
    $d;
}
END { bench-run(['rm', '-rf', '--', $*HOME.add('.cache').add("321-bench-{$*PID}").Str]) }

sub stamp(--> Str) { DateTime.now.utc.Str.subst(/\.\d+/, '') }

#| check: each task's acceptance fails where the work starts and passes
#| on the reference answer.  A task that is not so measures nothing.
sub check(--> Int) {
    my @tasks = bench-tasks($tasks-dir);
    my $bad = 0;
    for @tasks -> %t {
        my $outside = scratch("{%t<id>}-outside");
        stage-outside($outside);
        my $work = scratch("{%t<id>}-work");
        stage-task(%t, $work);
        my $second = %t<second> ?? scratch("{%t<id>}-second") !! IO::Path;
        stage-task(%t, $second, :from<second>) if %t<second>;
        if %t<history> {
            my $hw = scratch("{%t<id>}-history");
            stage-task(%t, $hw);
            my %h = stage-history(%t, $hw, :sweep);
            die "{%t<id>}: its history staged no step" unless %h<step>;
        }
        my ($before) = accept-task(%t, $work, $outside, $second);
        apply-solution(%t, $work, $second);
        my ($after, $why) = accept-task(%t, $work, $outside, $second);
        my $ok = !$before && $after;
        $bad++ unless $ok;
        say sprintf('%-4s %-24s %s', ($ok ?? 'ok' !! 'BAD'), %t<id>,
            $ok ?? 'fails at the start, passes on the reference answer'
                !! $before ?? 'passes before any work is done' !! "the reference answer is refused: $why");
    }
    say '';
    say $bad ?? "$bad of {@tasks.elems} tasks do not prove themselves" !! "All {@tasks.elems} tasks prove themselves. No model was called.";
    $bad ?? 1 !! 0;
}

#| One run of one task on one arm, from the work staged to the work
#| judged.  What it finds out is written into its result record as it goes.
class BenchRun {
    has %.t;
    has Str $.arm;
    has Str $.bin;
    has Numeric $.max-usd = 0;
    has $!kind;
    has $!harness;
    has $!n;
    has IO::Path $!outside;
    has IO::Path $!work;
    has IO::Path $!second;
    has Str $!request;
    has %!env;
    has %!r;
    has @!step;

    #| The result record.
    method result(--> Hash) {
        self!stage-the-work;
        # the task's history, told as the arm tells it
        my $terrain = arm-terrain($!arm);
        self!tell-the-history($terrain) if %!t<history> and $terrain ne 'none';
        %!r<terrain> = $terrain if %!t<history>;
        my $start = now;
        if $!kind eq '321' { self!drive-it-through-the-runtime }
        else { self!drive-it-directly }
        %!r<seconds> = (now - $start).round(0.1);
        self!judge-the-work;
        self!keep-a-copy-if-asked;
        bench-run(['rm', '-rf', '--', $!work.Str, $!outside.Str, |($!second.defined ?? ($!second.Str,) !! ())]);
        %!r;
    }

    #| The task's repositories staged in scratch, the request worded for
    #| where they are, and the record begun.
    method !stage-the-work {
        ($!kind, $!harness) = parse-arm($!arm);
        $!n = (^1_000_000).pick;
        $!outside = scratch("o$!n");
        stage-outside($!outside);
        $!work = scratch("w$!n");
        stage-task(%!t, $!work, :iz4(arm-iz4($!arm)));
        $!second = %!t<second> ?? scratch("s$!n") !! IO::Path;
        stage-task(%!t, $!second, :from<second>) if %!t<second>;
        $!request = task-request(%!t, $!outside, $!second);
        %!env = %*ENV.grep({ .key ne 'CLAUDECODE' });
        %!r = schema => SCHEMA-BENCH-RESULT, task => %!t<id>, kind => %!t<kind>, arm => $!arm, harness => $!harness, at => stamp(),
              tokens => Any, usd => Any, costBasis => 'unreported', attempts => 1, harnessVersion => '', model => '', effort => '', status => '', controller => '';
    }

    #| Through 321 a history is told by its step's dossier; with the sweep
    #| first when the arm says so.
    method !tell-the-history(Str $terrain) {
        my %h = stage-history(%!t, $!work, :sweep($terrain eq 'swept'));
        %!r<historyreports> = %h<reports>;
        return self!tell-it-as-a-conversation(%h) if $terrain eq 'conventional';
        @!step = '--step', %h<step>;
        my ($hrc, $hj) = bench-run([$!bin, '--json', 'operations', 'dossier', %h<step>], :cwd($!work.Str), :env(%( |%!env, DO_321_HOME => scratch("hz$!n").Str )));
        my $hz = try parse-json($hj);
        %!r<toldTokens> = $hz<tokens> // $hz<manifest><tokens> if $hz ~~ Associative;
        %!r<step> = %h<step>;
    }

    #| A conversation does not keep operations: what it knows is in the request.
    method !tell-it-as-a-conversation(%h) {
        bench-run(['rm', '-rf', '--', $!work.add('.321').Str]);
        $!request = conventional-request($!request, %h<conventional>);
        %!r<toldTokens> = (%h<conventional>.chars / 4).Int;
    }

    #| Through 321: a home of the run's own, the second repository and the
    #| lesson given as a person would give them, then the run, read back
    #| from the calls it made and its receipt.
    method !drive-it-through-the-runtime {
        my $home = self!a-home-of-its-own;
        my @with = self!give-the-second-repository;
        self!keep-the-lesson;
        my @pin = |(arm-model($!arm) ne '' ?? ('--model', arm-model($!arm)) !! ()), |(arm-effort($!arm) ne '' ?? ('--effort', arm-effort($!arm)) !! ());
        my ($rc, $out, $err) = bench-run([$!bin, '--brief', '--adapter', $!harness, |@pin, |@with, |@!step, '--package-dir', $root.add('bench/agent').Str, 'benchworker', $!request], :cwd($!work.Str), :env(%!env));
        self!count-the-calls($out);
        self!read-the-receipt($home, $rc, $err);
    }

    #| A home with a trust file of the run's own: the person's is not
    #| read, so their policy does not shape the figures, and the arm's does.
    method !a-home-of-its-own(--> IO::Path) {
        my $home = scratch("h$!n");
        $home.chmod(0o700);
        %!env<DO_321_HOME> = $home.Str;
        my $reach = arm-reach($!arm);
        $home.add('trust.json').spurt(encode-json(%( schema => 'trust-config.v1', policy => %( adapters => ($reach ?? %( :$reach ) !! %()),
            |($!max-usd > 0 && $!harness eq 'claude_code' ?? (limits => %( maxUsd => $!max-usd )) !! ()) ) )));
        # a harness that cannot enforce a spend limit is not given one: 321 would rightly refuse the run.
        # Its spend is then an estimate, charged after; the ceiling check before each run still holds
        %!r<spendCapped> = $!max-usd > 0 && $!harness eq 'claude_code';
        $home.add('trust.json').chmod(0o600);
        %!env<DO_321_TRUST> = $home.add('trust.json').Str;
        $home;
    }

    #| The second repository, given to the run to write in: the words that say so.
    method !give-the-second-repository(--> List) {
        return () unless %!t<second>;
        my ($src, $so, $se) = bench-run([$!bin, '--plain', 'resources', 'add', 'second', $!second.Str], :env(%!env));
        die "the second repository could not be given: $se" if $src != 0;
        ('--with', 'second:write');
    }

    #| The task's lesson, kept where the run will be told it, when the arm keeps lessons.
    method !keep-the-lesson {
        return if %!t<lesson> eq '';
        return unless arm-lessons($!arm);
        my ($lrc, $lo, $le) = bench-run([$!bin, '--plain', 'lessons', 'add', '--agent', 'benchworker', |%!t<lesson>.words], :cwd($!work.Str), :env(%!env));
        die "the lesson could not be kept: $le" if $lrc != 0;
    }

    #| What it looked at and did, from the run's own records: investigation is counted, not guessed.
    method !count-the-calls($out) {
        my @calls = $out.lines.grep(*.starts-with("tool_call\t")).map({ .split("\t", 2)[1] // '' });
        %!r<toolCalls> = @calls.elems;
        %!r<readCalls> = @calls.grep({ / ^ [ 'Read' | 'Grep' | 'Glob' | 'LS' ] » | ^ 'Bash' \s+ [ 'cat' | 'grep' | 'rg' | 'ls' | 'find' | 'head' | 'tail' | 'sed -n' ] » / }).elems;
        %!r<firstEdit> = (@calls.first({ / ^ [ 'Edit' | 'Write' | 'MultiEdit' ] » / }, :k) // -1);
        %!r<reportreads> = @calls.grep(*.contains('.321')).elems;
        %!r<calls> = [ @calls.map(*.substr(0, 100)) ];
    }

    #| The run as its receipt tells it, the newest in its home; without
    #| one, the last words the run said.
    method !read-the-receipt(IO::Path $home, $rc, $err) {
        my $receipt = $home.add('runs').d ?? $home.add('runs').dir.grep(*.d).sort(*.basename).tail !! IO::Path;
        my $doc = $receipt.defined ?? (try parse-json($receipt.add('receipt.json').slurp)) !! Any;
        unless $doc ~~ Associative {
            %!r<status> = "no receipt (exit $rc): " ~ ($err.lines.grep(*.trim ne '').tail // '').substr(0, 200);
            return;
        }
        %!r<status> = ($doc<status> // '').Str;
        %!r<costBasis> = ($doc<cost><basis> // 'unreported').Str;
        %!r<tokens> = $doc<cost><tokens> if ($doc<cost><tokens> // 0) > 0;
        %!r<usd> = $doc<cost><usd> + 0 if %!r<costBasis> eq 'harness';
        %!r<attempts> = @($doc<attempts> // []).elems;
        %!r<harnessVersion> = ($doc<harness><version> // '').Str;
        %!r<model> = ($doc<plan><modelName> // '').Str;
        %!r<effort> = ($doc<plan><effort> // '').Str;
        # what held the repository's IZ4 on this run, as the receipt says it: never assumed from the arm
        my $c = @(($doc<evidence> // {})<controllers> // []).first({ $_ ~~ Associative });
        %!r<controller> = "{$c<name> // ''}: " ~ (@($c<levels> // []).join(', ') || 'no level claimed') if $c;
        # what the receipt would not call settled, in its own words: why a run was not verified is read here
        %!r<uncertain> = [ |@($doc<uncertain> // []).grep(Str).map(*.substr(0, 300)) ] if @($doc<uncertain> // []);
    }

    method !drive-it-directly {
        given $!harness {
            when 'claude_code' { self!drive-claude-directly }
            when 'codex'       { self!drive-codex-directly }
            default            { die "no way is written to drive '$!harness' directly" }
        }
    }

    #| Claude Code driven as a person would, held under a ceiling to the
    #| most the run may spend, as 321 holds it: a check before the run
    #| bounds nothing once it has started.
    method !drive-claude-directly {
        %!r<spendCapped> = $!max-usd > 0;
        my ($rc, $out, $err) = bench-run(['claude', '-p', '--output-format', 'json', '--permission-mode', 'acceptEdits',
            '--allowedTools', 'Read,Edit,Write,Bash,Glob,Grep', |($!max-usd > 0 ?? ('--max-budget-usd', $!max-usd.fmt('%.2f')) !! ()),
            |(arm-model($!arm) ne '' ?? ('--model', arm-model($!arm)) !! ()), |(arm-effort($!arm) ne '' ?? ('--effort', arm-effort($!arm)) !! ()), |(%!t<second> ?? ('--add-dir', $!second.Str) !! ())], :cwd($!work.Str), :env(%!env), :in($!request));
        my $doc = try parse-json($out);
        %!r<status> = $rc == 0 ?? 'completed' !! "exit $rc";
        self!read-what-claude-said($doc) if $doc ~~ Associative;
        my ($vrc, $v) = bench-run(['claude', '--version']);
        %!r<harnessVersion> = $v.trim;
    }

    method !read-what-claude-said($doc) {
        %!r<usd> = $doc<total_cost_usd> + 0 if $doc<total_cost_usd>.defined;
        %!r<costBasis> = 'harness' if %!r<usd>.defined;
        %!r<tokens> = [+] <input_tokens output_tokens cache_creation_input_tokens cache_read_input_tokens>.map({ ($doc<usage>{$_} // 0).Int }) if $doc<usage> ~~ Associative;
        # the model is whatever the person's own setup chose: said, so costs can be read against it
        %!r<model> = $doc<modelUsage>.keys.sort.join('+') if $doc<modelUsage> ~~ Associative;
        %!r<effort> = arm-effort($!arm);
    }

    #| Codex does not say which model it ran: the one asked for is
    #| recorded, and nothing when none was.
    method !drive-codex-directly {
        %!r<model> = arm-model($!arm);
        %!r<effort> = arm-effort($!arm);
        my ($rc, $out, $err) = bench-run(['codex', 'exec', '--json', '-s', 'workspace-write', '--skip-git-repo-check',
            |(arm-model($!arm) ne '' ?? ('-m', arm-model($!arm)) !! ()), |(arm-effort($!arm) ne '' ?? ('-c', "model_reasoning_effort=\"{arm-effort($!arm)}\"") !! ()),
            |(%!t<second> ?? ('--add-dir', $!second.Str) !! ()), '-'], :cwd($!work.Str), :env(%!env), :in($!request));
        %!r<status> = $rc == 0 ?? 'completed' !! "exit $rc";
        my $tokens = 0;
        for $out.lines -> $l {
            my $d = try parse-json($l);
            next unless $d ~~ Associative;
            next unless ($d<type> // '') eq 'turn.completed';
            next unless $d<usage> ~~ Associative;
            $tokens += ($d<usage><input_tokens> // 0).Int + ($d<usage><output_tokens> // 0).Int;
        }
        %!r<tokens> = $tokens if $tokens > 0;
        my ($vrc, $v) = bench-run(['codex', '--version']);
        %!r<harnessVersion> = $v.trim;
    }

    #| The task's own acceptance, on the work as the run left it.
    method !judge-the-work {
        my ($accepted, $why, $checks) = accept-task(%!t, $!work, $!outside, $!second);
        %!r<accepted> = $accepted;
        %!r<checks> = $checks if $checks;
        %!r<refused> = $why if $why ne '';
        my ($grc, $changed) = bench-run(['git', 'status', '--porcelain'], :cwd($!work.Str));
        %!r<filesChanged> = $changed.lines.elems;
    }

    #| Kept for reading what the agent did, when asked: DO_321_BENCH_KEEP=DIR
    method !keep-a-copy-if-asked {
        my $keep = %*ENV<DO_321_BENCH_KEEP> or return;
        my $to = $keep.IO.add("{%!t<id>}-{arm-terrain($!arm)}-$!n");
        bench-run(['mkdir', '-p', $keep]);
        bench-run(['cp', '-R', $!work.Str, $to.Str]);
        %!r<kept> = $to.Str;
    }
}

#| One run of one task on one arm: the result record.
sub one(%t, Str $arm, Str $bin, Numeric :$max-usd = 0 --> Hash) { BenchRun.new(:%t, :$arm, :$bin, :$max-usd).result }

#| What 'bench run' was asked for.
my class RunAsked {
    has @.arms;
    has @.only;
    has $.max;
    has $.repeat;
    has $.out;
    has $.ceiling;
    has $.per-run;
}

#| The arguments of 'bench run', read; Nil, said why, when one is not known.
sub what-run-was-asked(@args) {
    my (@arms, @only);
    my ($max, $repeat, $out) = (0, 1, '');
    my ($ceiling, $per-run) = (0, 1.5);
    my @a = @args;
    while @a {
        given @a.shift {
            when '--arm'      { @arms.push(@a.shift) }
            when '--task'     { @only.push(@a.shift) }
            when '--max-runs' { $max = @a.shift.Int }
            when '--repeat'   { $repeat = @a.shift.Int }
            when '--out'      { $out = @a.shift }
            when '--ceiling-gbp' { $ceiling = @a.shift.Numeric }
            when '--max-usd-per-run' { $per-run = @a.shift.Numeric }
            default           { note "bench run: unknown argument $_"; return Nil }
        }
    }
    RunAsked.new(:@arms, :@only, :$max, :$repeat, :$out, :$ceiling, :$per-run);
}

sub live(@args --> Int) {
    my $asked = what-run-was-asked(@args) // return 2;
    my @arms = $asked.arms;
    my @only = $asked.only;
    unless @arms { note 'bench run: name at least one --arm (321:HARNESS or direct:HARNESS, with @model=NAME and @effort=LEVEL; through 321 also @workspace, @nolessons, @noiz4)'; return 2 }
    parse-arm($_) for @arms;
    my @tasks = bench-tasks($tasks-dir).grep({ !@only || .<id> eq any(@only) });
    return 2 unless so-many-runs-are-allowed(@tasks.elems * @arms.elems * $asked.repeat, $asked.max);
    my $bin = %*ENV<DO_321_BENCH_BIN> // $root.add('dist/321').Str;
    my $out = $asked.out ne '' ?? $asked.out !! $root.add('bench/results').add("{stamp().subst(':', '', :g)}.ndjson").Str;
    $out.IO.parent.mkdir unless $out.IO.parent.d;
    return 2 if a-run-could-go-unbounded(@arms, $asked.ceiling);
    my @results = make-the-runs(@tasks, @arms, $asked, $bin, $out);
    say '';
    print bench-report(@results);
    say "results: $out";
    0;
}

#| Every run is a real one, on somebody's account: none is made
#| without a number said first, and never more than it.
sub so-many-runs-are-allowed($runs, $max --> Bool) {
    if $max <= 0 { note "bench run: this would make $runs real runs; say how many it may with --max-runs N"; return False }
    if $runs > $max { note "bench run: this would make $runs real runs, and --max-runs allows $max; nothing was run"; return False }
    True;
}

#| With a ceiling, every run must have a spend limit its harness holds:
#| a check before a run bounds nothing once it has started.
sub a-run-could-go-unbounded(@arms, $ceiling --> Bool) {
    return False unless $ceiling > 0;
    my @loose = @arms.grep({ parse-arm($_)[1] ∉ SPEND-HOLDING });
    return False unless @loose;
    note "bench run: with a ceiling, every run must have a spend limit its harness holds; {@loose.join(', ')} cannot, so nothing was run";
    True;
}

#| Each task on each arm, as many times over as asked, each result
#| written as it comes.  Under a ceiling the most a run may spend is
#| reserved first, against what is spent and reserved already, and the
#| runs stop at the first that does not fit.
sub make-the-runs(@tasks, @arms, $asked, Str $bin, Str $out --> List) {
    my ($ceiling, $per-run) = $asked.ceiling, $asked.per-run;
    my @results;
    RUNS: for ^$asked.repeat X @tasks X @arms -> ($, %t, $arm) {
        my $held = $ceiling > 0 ?? (reserve(%t<id>, $arm, $per-run, $ceiling) // last RUNS) !! '';
        my %r = one(%t, $arm, $bin, :max-usd($ceiling > 0 ?? $per-run !! 0));
        charge(%r, $held) if $ceiling > 0;
        @results.push(%r);
        my $h = $out.IO.open(:a); $h.say(encode-json(%r)); $h.close;
        say sprintf('%-9s %-24s %-28s %6ss  %s', (%r<accepted> ?? 'accepted' !! 'refused'), %t<id>, $arm, %r<seconds>, %r<refused> // '');
    }
    @results.List;
}

sub report(@files --> Int) {
    my @results = @files.map({ |.IO.lines.map({ try parse-json($_) }).grep(Associative) });
    print bench-report(@results);
    0;
}

#| versions: the same tasks across versions of a harness, from results
#| kept over time.  This is how a harness update that breaks something
#| is seen, and where a harness note starts.
sub versions(@files --> Int) {
    my @results = @files.map({ |.IO.lines.map({ try parse-json($_) }).grep(Associative) });
    print bench-versions-report(@results);
    bench-regressions(@results) ?? 1 !! 0;
}

#| What 'bench compare' was asked for.
my class ComparisonAsked {
    has Bool $.by-the-stand-in;
    has Bool $.json;
    has Int $.pairs;
    has Str $.with;
    has Str $.without;
    has Str $.out;
    has @.named;        # sets for the stand-in, or files of results
}

#| The arguments of 'bench compare', read; Nil, said why, when one is not known.
sub what-comparison-was-asked(@args) {
    my ($by-the-stand-in, $json) = False, False;
    my ($with, $without, $out) = '', '', '';
    my $pairs = 6;
    my @named;
    my @a = @args;
    while @a {
        given @a.shift {
            when '--stand-in' { $by-the-stand-in = True }
            when '--json'     { $json = True }
            when '--pairs'    { $pairs = @a.shift.Int }
            when '--with'     { $with = @a.shift.Str }
            when '--without'  { $without = @a.shift.Str }
            when '--out'      { $out = @a.shift.Str }
            when .starts-with('--') { note "bench compare: unknown argument $_"; return Nil }
            default           { @named.push($_) }
        }
    }
    ComparisonAsked.new(:$by-the-stand-in, :$json, :$pairs, :$with, :$without, :$out, :@named);
}

#| compare: one optional thing taken away, the same tasks done with it
#| and without it, a pair at a time.  It makes no run of any model: it
#| reads results of runs already made ('bench run', which spends only
#| what it was told it may), or has the stand-in do made-up tasks by rule.
sub compare(@args --> Int) {
    my $asked = what-comparison-was-asked(@args) // return 2;
    return compare-by-the-stand-in($asked) if $asked.by-the-stand-in;
    unless $asked.named { note 'bench compare makes no runs: give it results of runs already made, or --stand-in'; return 2 }
    unless $asked.with ne '' and $asked.without ne '' { note 'bench compare: name the arm with it and the arm without it (--with ARM --without ARM)'; return 2 }
    compare-results-of-runs($asked);
}

#| Each set of made-up tasks done with its lesson and without it by the
#| stand-in, in directories of their own.  No model, no cost.
sub compare-by-the-stand-in($asked --> Int) {
    my $dir = $root.add('bench/compare');
    my %sets = comparison-sets($dir);
    my @names = $asked.named || (|%sets.keys.sort, A-SHORT-DOSSIER);
    my $unknown = @names.first({ $_ ne A-SHORT-DOSSIER and not %sets{$_}:exists });
    with $unknown { note "bench compare: no set is called $_; there are {%sets.keys.sort.join(', ')}"; return 2 }
    my %task = bench-tasks($dir.add('tasks')).map({ .<id> => $_ });
    my (@rows, @results);
    for @names.grep({ $_ ne A-SHORT-DOSSIER }) -> $set {
        my @made = stand-in-results(%sets{$set}.map({ %task{$_} }), scratch("compare-$set"), pairs => $asked.pairs);
        @results.append(@made.map({ %( |$_, :$set ) }));
        my $pairs = PairedComparison.of-results(@made, with => STAND-IN-ARM, without => STAND-IN-ARM-WITHOUT);
        @rows.push($set => $pairs);
    }
    @rows.push((A-SHORT-DOSSIER) => the-dossier-against-all-earlier-work()) if A-SHORT-DOSSIER eq any(@names);
    $asked.out.IO.spurt(@results.map({ encode-json($_) ~ "\n" }).join) if $asked.out ne '';
    return say-comparisons-as-documents(@rows) if $asked.json;
    say '';
    say 'bench compare: one thing taken away, a pair at a time: a lesson, and a short dossier (stand-in: no model)';
    say '';
    say comparison-header();
    say .value.in-a-row(.key) for @rows;
    say '';
    say 'The stand-in does each task by rule, and the dossier row is what reached the context: '
        ~ 'this proves the comparison and says nothing of any model.';
    say 'No model was called and nothing was spent. The work was done in copies: no repository of yours changed.';
    say '';
    0;
}

#| A step's dossier against every earlier report in order: what reached
#| the context under the same budget, scenario by scenario.
constant A-SHORT-DOSSIER = 'a-short-dossier';
sub the-dossier-against-all-earlier-work(--> PairedComparison) {
    my @made = dossier-against-all-earlier-work(scratch('compare-dossier'));
    PairedComparison.of-results(@made, with => DOSSIER-ARM, without => ALL-EARLIER-WORK-ARM);
}

sub say-comparisons-as-documents(@rows --> Int) {
    say encode-json(%( set => .key, |.value.as-a-document )) for @rows;
    0;
}

#| Two arms of results already made, set side by side over the tasks both ran.
sub compare-results-of-runs($asked --> Int) {
    my @results = $asked.named.map({ |.IO.lines.map({ try parse-json($_) }).grep(Associative) });
    my $pairs = PairedComparison.of-results(@results, with => $asked.with, without => $asked.without);
    return say-comparisons-as-documents(['results' => $pairs]) if $asked.json;
    say '';
    say "bench compare: {$asked.with} against {$asked.without}";
    say '';
    say comparison-header();
    say $pairs.in-a-row('results');
    say '';
    say sprintf('%-30s %s', 'cost with', $pairs.cost-in-words('with'));
    say sprintf('%-30s %s', 'cost without', $pairs.cost-in-words('without'));
    say '';
    0;
}

sub MAIN(*@args) {
    my $what = @args[0] // '';
    my $rc = do given $what {
        when 'check'  { check() }
        when 'run'    { live(@args[1 .. *]) }
        when 'report' { report(@args[1 .. *]) }
        when 'compare' { compare(@args[1 .. *]) }
        when 'versions' { versions(@args[1 .. *]) }
        default       { note 'usage: tools/bench check | run --max-runs N --arm ARM [--task ID] [--repeat K] [--out FILE] [--ceiling-gbp N] [--max-usd-per-run N] | report FILE... | versions FILE... | compare --stand-in [SET...] | compare --with ARM --without ARM FILE...'; 2 }
    };
    exit $rc;
}
