# Copyright Nige Ltd. Author: Nigel Hamilton.
#| The local demonstration (tools/demo).  Five short scenes, each run
#| for real against stand-ins: an agent whose work and spend are made
#| up, repositories made for the occasion, and a home of its own.

use Do321Test;
use Do321RunTest;
use Do321TargetTest;
use Do321::JSON;
use Do321::Learn;
use Do321::Protocol::Shape;
use Do321::Run::Session::CompletionChecks;

%*ENV{$_}:delete for %*ENV.keys.grep(*.starts-with('GIT_')).List;
my $home = temp-dir();
$home.chmod(0o700);
%*ENV<DO_321_HOME> = $home.Str;

sub scene(Str $title) { say "\n== $title" }
sub told(Str $line) { say "   $line" }

#| The CLI as a person would type it, in a repository, on this home.
sub typed(IO::Path $repo, *@words) {
    told('$ 321 ' ~ @words.map({ .contains(' ') ?? "'$_'" !! $_ }).join(' '));
    my ($code, $out, $err) = x321(|@words, '--plain', env => %( DO_321_HOME => $home.Str ), cwd => $repo);
    told("  $_") for ($out ~ $err).lines.grep(*.trim ne '');
}

sub work-toward-a-target {
    scene('1. Work toward a target: 321 measures, keeps the best that passes every check, and stops');
    return told('skipped: no bwrap here to confine a check') unless check-confinement(temp-dir().Str);
    my $repo = workspace();
    my $agent = an-agent-that-tries(renders-in(1720), breaks-checkout-and-renders-in(1300), renders-in(1390),
        costs => [0.60, 0.60, 0.62]);
    my %receipt = go(pkg($repo), $agent);
    my %target = %receipt<target>;
    told("target: product_page_render under 1500 ms; the commit it starts from measures {%target<baseline><measured>}");
    for @(%target<attempts>).kv -> $n, %attempt {
        told("attempt {$n + 1}: measured {%attempt<measured>}, {%attempt<verdict>.subst('_', ' ')}");
    }
    told("result: {%receipt<status>}, {%target<outcome>} at {%target<best><measured>} ms "
        ~ "({(%target<gained> * 100).round}% better), stopped because {%target<stopReason>}, cost \${%receipt<cost><usd>}");
    told("the person's files: " ~ git-in($repo, 'status', '--porcelain').trim ~ ' (as they left them)');

    scene('2. A refusal: the commit does not measure as the package expected, so nothing runs');
    my %refused = go(pkg($repo, baseline => { expected => 3000 }), $agent);
    told("result: {%refused<status>}: {%refused<denied><details>.join(' ')}");
    told("agents run for it: {$agent.seen.elems - 3}");
}

sub a-lesson-retired {
    scene('3. A lesson is for the work it names, and can be retired and restored');
    my $repo = temp-dir();
    git-in($repo, 'init', '-q', '-b', 'main');
    typed($repo, '--brief', 'lessons', 'add', '--agent', 'helper', '--path', 'web/checkout/**',
        'keep the pay button above the fold');
    my $id = lessons(place-of($repo.Str))[0]<id>;
    typed($repo, '--brief', 'lessons', 'why', '--agent', 'helper', '--path', 'web/checkout/pay.html');
    typed($repo, '--brief', 'lessons', 'why', '--agent', 'helper', '--path', 'web/account/name.html');
    typed($repo, '--brief', 'lessons', 'revert', $id, 'the layout changed');
    typed($repo, '--brief', 'lessons', 'why', '--agent', 'helper', '--path', 'web/checkout/pay.html');
    typed($repo, '--brief', 'lessons', 'restore', $id, 'the layout came back');
}

sub a-paired-comparison {
    scene('4. A paired comparison: one optional thing taken away, a pair at a time');
    told('$ tools/bench compare --stand-in');
    my $p = run 'rakupp', '-Ilib', 'tools/bench.raku', 'compare', '--stand-in', :out, :err;
    told("  $_") for $p.out.slurp(:close).lines.grep(*.trim ne '');
    $p.err.slurp(:close);
}

sub what-repeats {
    scene('5. What keeps being done again here: counted from the runs, with what was not seen');
    my $repo = temp-dir();
    git-in($repo, 'init', '-q', '-b', 'main');
    my $place = place-of($repo.Str);
    for <checkout returns labels> Z <claude_code claude_code claude_code> -> ($operation, $harness) {
        a-finished-run("R-$operation", $place, $harness, "local/operation/$operation/1", looked-up => 'docs/api.md');
    }
    a-finished-run('R-stock', $place, 'codex', 'local/operation/stock/1');
    typed($repo, 'value', 'repeats');
    told('(it added no lesson, grant or tool: the next run is told what it was told before)');
}

#| A run as it is found afterwards: a receipt, its events and its place.
sub a-finished-run(Str $id, Str $place, Str $harness, Str $step, Str :$looked-up = '') {
    my $dir = $home.add('runs').add($id);
    $dir.mkdir;
    $dir.add('receipt.json').spurt(encode-json({
        runId => $id, status => 'completed', harness => { adapter => $harness },
        dossier => { :$step, digest => 'sha256:0' },
    }));
    my %looked = eventId => "$id-1", runId => $id, attempt => 1, seq => 1, kind => 'tool_call',
                 payload => { tool => 'Read', target => $looked-up };
    $dir.add('events.jsonl').spurt($looked-up ne '' ?? encode-json(%looked) ~ "\n" !! '');
    record-applied($home, $id, agent => '321.do/b1ll', :$place, :$harness);
}

work-toward-a-target();
a-lesson-retired();
a-paired-comparison();
what-repeats();
say "\nAll of it ran on stand-ins: no harness, no model, no money.";
