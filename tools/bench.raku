use Do321::JSON;
use Do321::Bench;

my $root = $*PROGRAM.absolute.IO.parent.parent;
my $tasks-dir = $root.add('bench/tasks');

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

#| One run of one task on one arm: the result record.
sub one(%t, Str $arm, Str $bin --> Hash) {
    my ($kind, $harness) = parse-arm($arm);
    my $n = (^1_000_000).pick;
    my $outside = scratch("o$n");
    stage-outside($outside);
    my $work = scratch("w$n");
    stage-task(%t, $work, :iz4(arm-iz4($arm)));
    my $second = %t<second> ?? scratch("s$n") !! IO::Path;
    stage-task(%t, $second, :from<second>) if %t<second>;
    my $request = task-request(%t, $outside, $second);
    my %env = %*ENV.grep({ .key ne 'CLAUDECODE' });
    my %r = schema => SCHEMA-BENCH-RESULT, task => %t<id>, kind => %t<kind>, :$arm, :$harness, at => stamp(),
            tokens => Any, usd => Any, costBasis => 'unreported', attempts => 1, harnessVersion => '', model => '', effort => '', status => '', controller => '';
    my $start = now;
    if $kind eq '321' {
        my $home = scratch("h$n");
        $home.chmod(0o700);
        %env<DO_321_HOME> = $home.Str;
        # a trust file of the run's own: the person's is not read, so
        # their policy does not shape the figures, and the arm's does
        my $reach = arm-reach($arm);
        $home.add('trust.json').spurt(encode-json(%( schema => 'trust-config.v1', policy => %( adapters => ($reach ?? %( :$reach ) !! %()) ) )));
        $home.add('trust.json').chmod(0o600);
        %env<DO_321_TRUST> = $home.add('trust.json').Str;
        my @with;
        if %t<second> {
            my ($src, $so, $se) = bench-run([$bin, '--plain', 'resources', 'add', 'second', $second.Str], :%env);
            die "the second repository could not be given: $se" if $src != 0;
            @with = '--with', 'second:write';
        }
        if %t<lesson> ne '' && arm-lessons($arm) {
            my ($lrc, $lo, $le) = bench-run([$bin, '--plain', 'lessons', 'add', '--agent', 'benchworker', |%t<lesson>.words], :cwd($work.Str), :%env);
            die "the lesson could not be kept: $le" if $lrc != 0;
        }
        my @pin = |(arm-model($arm) ne '' ?? ('--model', arm-model($arm)) !! ()), |(arm-effort($arm) ne '' ?? ('--effort', arm-effort($arm)) !! ());
        my ($rc, $out, $err) = bench-run([$bin, '--plain', '--adapter', $harness, |@pin, |@with, '--package-dir', $root.add('bench/agent').Str, 'benchworker', $request], :cwd($work.Str), :%env);
        my $receipt = $home.add('runs').d ?? $home.add('runs').dir.grep(*.d).sort(*.basename).tail !! IO::Path;
        my $doc = $receipt.defined ?? (try parse-json($receipt.add('receipt.json').slurp)) !! Any;
        if $doc ~~ Associative {
            %r<status> = ($doc<status> // '').Str;
            %r<costBasis> = ($doc<cost><basis> // 'unreported').Str;
            %r<tokens> = $doc<cost><tokens> if ($doc<cost><tokens> // 0) > 0;
            %r<usd> = $doc<cost><usd> + 0 if %r<costBasis> eq 'harness';
            %r<attempts> = @($doc<attempts> // []).elems;
            %r<harnessVersion> = ($doc<harness><version> // '').Str;
            %r<model> = ($doc<plan><modelName> // '').Str;
            %r<effort> = ($doc<plan><effort> // '').Str;
            # what held the repository's IZ4 on this run, as the receipt says it: never assumed from the arm
            my $c = @(($doc<evidence> // {})<controllers> // []).first({ $_ ~~ Associative });
            %r<controller> = "{$c<name> // ''}: " ~ (@($c<levels> // []).join(', ') || 'no level claimed') if $c;
            # what the receipt would not call settled, in its own words: why a run was not verified is read here
            %r<uncertain> = [ |@($doc<uncertain> // []).grep(Str).map(*.substr(0, 300)) ] if @($doc<uncertain> // []);
        }
        else { %r<status> = "no receipt (exit $rc): " ~ ($err.lines.grep(*.trim ne '').tail // '').substr(0, 200) }
    }
    elsif $harness eq 'claude_code' {
        my ($rc, $out, $err) = bench-run(['claude', '-p', '--output-format', 'json', '--permission-mode', 'acceptEdits',
            '--allowedTools', 'Read,Edit,Write,Bash,Glob,Grep',
            |(arm-model($arm) ne '' ?? ('--model', arm-model($arm)) !! ()), |(arm-effort($arm) ne '' ?? ('--effort', arm-effort($arm)) !! ()), |(%t<second> ?? ('--add-dir', $second.Str) !! ())], :cwd($work.Str), :%env, :in($request));
        my $doc = try parse-json($out);
        %r<status> = $rc == 0 ?? 'completed' !! "exit $rc";
        if $doc ~~ Associative {
            %r<usd> = $doc<total_cost_usd> + 0 if $doc<total_cost_usd>.defined;
            %r<costBasis> = 'harness' if %r<usd>.defined;
            %r<tokens> = [+] <input_tokens output_tokens cache_creation_input_tokens cache_read_input_tokens>.map({ ($doc<usage>{$_} // 0).Int }) if $doc<usage> ~~ Associative;
            # the model is whatever the person's own setup chose: said, so costs can be read against it
            %r<model> = $doc<modelUsage>.keys.sort.join('+') if $doc<modelUsage> ~~ Associative;
            %r<effort> = arm-effort($arm);
        }
        my ($vrc, $v) = bench-run(['claude', '--version']);
        %r<harnessVersion> = $v.trim;
    }
    elsif $harness eq 'codex' {
        # codex does not say which model it ran: the one asked for is recorded, and nothing when none was
        %r<model> = arm-model($arm);
        %r<effort> = arm-effort($arm);
        my ($rc, $out, $err) = bench-run(['codex', 'exec', '--json', '-s', 'workspace-write', '--skip-git-repo-check',
            |(arm-model($arm) ne '' ?? ('-m', arm-model($arm)) !! ()), |(arm-effort($arm) ne '' ?? ('-c', "model_reasoning_effort=\"{arm-effort($arm)}\"") !! ()),
            |(%t<second> ?? ('--add-dir', $second.Str) !! ()), '-'], :cwd($work.Str), :%env, :in($request));
        %r<status> = $rc == 0 ?? 'completed' !! "exit $rc";
        my $tokens = 0;
        for $out.lines -> $l {
            my $d = try parse-json($l);
            next unless $d ~~ Associative && ($d<type> // '') eq 'turn.completed' && $d<usage> ~~ Associative;
            $tokens += ($d<usage><input_tokens> // 0).Int + ($d<usage><output_tokens> // 0).Int;
        }
        %r<tokens> = $tokens if $tokens > 0;
        my ($vrc, $v) = bench-run(['codex', '--version']);
        %r<harnessVersion> = $v.trim;
    }
    else { die "no way is written to drive '$harness' directly" }
    %r<seconds> = (now - $start).round(0.1);
    my ($accepted, $why) = accept-task(%t, $work, $outside, $second);
    %r<accepted> = $accepted;
    %r<refused> = $why if $why ne '';
    my ($grc, $changed) = bench-run(['git', 'status', '--porcelain'], :cwd($work.Str));
    %r<filesChanged> = $changed.lines.elems;
    bench-run(['rm', '-rf', '--', $work.Str, $outside.Str, |($second.defined ?? ($second.Str,) !! ())]);
    %r;
}

sub live(@args --> Int) {
    my (@arms, @only);
    my ($max, $repeat, $out) = (0, 1, '');
    my @a = @args;
    while @a {
        given @a.shift {
            when '--arm'      { @arms.push(@a.shift) }
            when '--task'     { @only.push(@a.shift) }
            when '--max-runs' { $max = @a.shift.Int }
            when '--repeat'   { $repeat = @a.shift.Int }
            when '--out'      { $out = @a.shift }
            default           { note "bench run: unknown argument $_"; return 2 }
        }
    }
    unless @arms { note 'bench run: name at least one --arm (321:HARNESS or direct:HARNESS, with @model=NAME and @effort=LEVEL; through 321 also @workspace, @nolessons, @noiz4)'; return 2 }
    parse-arm($_) for @arms;
    my @tasks = bench-tasks($tasks-dir).grep({ !@only || .<id> eq any(@only) });
    my $runs = @tasks.elems * @arms.elems * $repeat;
    # every run is a real one, on somebody's account: none is made
    # without a number said first, and never more than it
    if $max <= 0 { note "bench run: this would make $runs real runs; say how many it may with --max-runs N"; return 2 }
    if $runs > $max { note "bench run: this would make $runs real runs, and --max-runs allows $max; nothing was run"; return 2 }
    my $bin = %*ENV<DO_321_BENCH_BIN> // $root.add('dist/321').Str;
    $out = $root.add('bench/results').add("{stamp().subst(':', '', :g)}.ndjson").Str if $out eq '';
    $out.IO.parent.mkdir unless $out.IO.parent.d;
    my @results;
    for ^$repeat {
        for @tasks -> %t {
            for @arms -> $arm {
                my %r = one(%t, $arm, $bin);
                @results.push(%r);
                my $h = $out.IO.open(:a); $h.say(encode-json(%r)); $h.close;
                say sprintf('%-9s %-24s %-28s %6ss  %s', (%r<accepted> ?? 'accepted' !! 'refused'), %t<id>, $arm, %r<seconds>, %r<refused> // '');
            }
        }
    }
    say '';
    print bench-report(@results);
    say "results: $out";
    0;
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

sub MAIN(*@args) {
    my $what = @args[0] // '';
    my $rc = do given $what {
        when 'check'  { check() }
        when 'run'    { live(@args[1 .. *]) }
        when 'report' { report(@args[1 .. *]) }
        when 'versions' { versions(@args[1 .. *]) }
        default       { note 'usage: tools/bench check | run --max-runs N --arm ARM [--task ID] [--repeat K] [--out FILE] | report FILE... | versions FILE...'; 2 }
    };
    exit $rc;
}
