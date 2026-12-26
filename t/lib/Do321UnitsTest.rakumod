# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321UnitsTest;

# For tests of units that write: a workspace git keeps, a team with an
# agent that must write, and a way to run a plan there to its end.
# Against the stand-in harness: no model is called.

use Test;
use Do321Test;
use Do321::JSON;
use Do321::Protocol;
use Do321::Trust::Digest;
use Do321::Trust;
use Do321::Run::Dir;
use Do321::Run::Host;
use Do321::Run::Host::Stopping;
use Do321::Orchestrate;

# These tests make repositories of their own and commit in them.  Run by
# a commit hook, they would inherit that commit's author, index and
# settings from git; they begin as a person at a terminal would.
%*ENV{$_}:delete for %*ENV.keys.grep(*.starts-with('GIT_')).List;

#| Run git in a directory; what it printed.
sub git-in(IO::Path $dir, *@args --> Str) is export {
    my $p = run 'git', '-C', $dir.Str, |@args, :out, :err;
    my $out = $p.out.slurp(:close);
    $p.err.slurp(:close);
    $out;
}

#| A workspace git keeps: one commit by a person, and work in progress
#| of theirs that nobody has added.
sub a-workspace(--> IO::Path) is export {
    my $ws = temp-dir();
    git-in($ws, 'init', '-q', '-b', 'main', '.');
    git-in($ws, 'config', 'user.email', 'person@example.test');
    git-in($ws, 'config', 'user.name', 'A Person');
    $ws.add('notes.txt').spurt((1..10).map({ "line $_\n" }).join);
    git-in($ws, 'add', '-A');
    git-in($ws, 'commit', '-qm', 'the start');
    $ws.add('in-progress.txt').spurt("a person's work in progress\n");
    $ws;
}

#| The plan the stand-in planner answers with.
sub a-plan-of(**@units --> Str) is export { encode-json([ @units ]) }

#| An agent that must write: the helper, requiring repo.write.
my sub a-writer(--> IO::Path) {
    my $dir = temp-dir().add('writer');
    copy-tree(fixture('example.test/helper'), $dir);
    my %m = parse-json($dir.add('agent.json').slurp);
    %m<id> = 'example.test/writer';
    %m<name> = 'writer';
    %m<capabilities><required> = ['repo.read', 'repo.write'];
    %m<capabilities><optional> = ['shell.run'];
    $dir.add('agent.json').spurt(encode-json(%m));
    $dir.add('DIGEST').spurt(compute($dir)[0] ~ "\n");
    $dir;
}

#| A home whose planner may hand work to a writer, and the orchestrations run in it.
class WritingTeam is export {
    has IO::Path $.home = temp-dir();
    has @!orchestrations;

    #| Trust the two agents and point 321 at this home and the stand-in harness.
    method is-set-up(--> WritingTeam) {
        $!home.chmod(0o700);
        my %packages = writer => a-writer(), planner => fixture('example.test/planner');
        my %pinned = %packages.map({ .key => %(
            path    => .value.Str,
            version => (.key eq 'writer' ?? '1.2.0' !! '0.1.0'),
            digest  => compute(.value)[0],
            trust   => LEVEL-DEVELOPMENT,
        ) });
        $!home.add('trust.json').spurt(encode-json({
            schema     => SCHEMA-TRUST-CONFIG,
            publishers => { 'example.test' => { packages => %pinned } },
            aliases    => { writer => 'example.test/writer', planner => 'example.test/planner' },
        }));
        my %env = DO_321_HOME => $!home.Str, DO_321_TRUST => $!home.add('trust.json').Str,
            DO_321_CLAUDE_BINARY => fake-claude().Str, FAKE_CLAUDE_WRITE_NAMED => '1',
            DO_321_IZ4 => '/nonexistent/iz4', DP_BIN => '', DP_EXECUTE => '', DO_321_BRIEF => '';
        %*ENV{.key} = .value for %env;
        self;
    }

    #| Run the plan in FAKE_CLAUDE_UNITS in a workspace to its end; the
    #| orchestration's receipt.
    method orchestrate-in(IO::Path $ws, Str $objective, Str :$step = '' --> Hash) {
        my @cmd = %*ENV<DO_321_MC_TEST_BIN> ?? (%*ENV<DO_321_MC_TEST_BIN>,)
            !! ($*EXECUTABLE.Str, '-I', repo-root().add('lib').Str, repo-root().add('bin/321').Str);
        my @on-a-step = $step ne '' ?? ('--step', $step) !! ();
        my $p = run |@cmd, '--brief', |@on-a-step, 'planner', $objective, :out, :err, :cwd($ws.Str);
        my ($out, $err) = $p.out.slurp(:close), $p.err.slurp(:close);
        is $p.exitcode, 0, "started: $objective" or diag $err;
        my ($o) = find-orchestration($out.split("\t")[0], $!home);
        @!orchestrations.push($o);
        ok self!waits-for({ $o.receipt-file.e }), 'it ends' or diag $o.log-file.slurp;
        $o.receipt;
    }

    method !waits-for(&happened, Num $seconds = 180e0 --> Bool) {
        my $end = now + $seconds;
        while now < $end {
            return True if happened();
            sleep 0.2;
        }
        False;
    }

    #| The record of the run a unit's attempt was.
    method run-of(%unit, Int $attempt = 0 --> Hash) { run-dir(%unit<attempts>[$attempt]<runId>, $!home).run }

    #| The receipt of the run a unit's attempt was.
    method receipt-of(%unit, Int $attempt = 0 --> Hash) { run-dir(%unit<attempts>[$attempt]<runId>, $!home).receipt }

    #| Stop whatever is still going: for the end of a test file.
    method stop-everything() {
        try request-orchestration-stop($_) for @!orchestrations;
        for all-runs($!home) -> $run {
            try force-stop($run) if liveness($run)<phase> ne 'ended';
        }
    }
}
