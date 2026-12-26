# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321TargetTest;

#| The fixture for work toward a target: a repository whose one commit
#| measures 2400, three checks that pass, a package that asks for under
#| 1500, and a stand-in agent that does what it is given at each
#| attempt, at a made-up price.  The test and the local demonstration
#| (tools/demo.raku) both run it: no harness, no model, no money.

use Do321Test;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Run;
use Do321::Skill::Bundle;
use Do321RunTest;

my $bg = Cancel.new;
my $agent = helper();

sub git-in(IO::Path $dir, *@args --> Str) is export {
    my $p = run 'git', '-C', $dir.Str, |@args, :out, :err;
    $p.err.slurp(:close);
    $p.out.slurp(:close);
}

#| A repository whose one commit measures $measures, with three checks
#| that pass and work of a person's own that nobody has committed.
sub workspace($measures = 2400 --> IO::Path) is export {
    my $ws = temp-dir();
    git-in($ws, 'init', '-q', '-b', 'main');
    .mkdir for $ws.add('bench'), $ws.add('checks'), $ws.add('state');
    $ws.add('bench/render.sh').spurt("#!/bin/sh\ncat state/render.txt\n");
    $ws.add("checks/$_.sh").spurt("#!/bin/sh\ngrep -qx ok state/$_.txt\n") for <checkout visible-content keyboard-access>;
    $ws.add("state/$_.txt").spurt("ok\n") for <checkout visible-content keyboard-access>;
    $ws.add('state/render.txt').spurt("$measures\n");
    git-in($ws, 'add', '-A');
    git-in($ws, '-c', 'user.name=A Person', '-c', 'user.email=person@example.test', 'commit', '-q', '-m', 'the fixture');
    $ws.add('in-progress.txt').spurt("a person's own work\n");
    $ws;
}

sub head-of(IO::Path $ws --> Str) is export { git-in($ws, 'rev-parse', 'HEAD').trim }
sub pin(IO::Path $ws, Str $rel) is export { %( $rel => blob-digest($ws.add($rel).slurp(:bin)) ) }

#| The fixture's package: render under 1500 ms, three checks that must
#| still pass, at most four attempts.  What is given replaces a field of
#| the target, of how it is measured, or of its bounds.
sub pkg(IO::Path $ws, :%target, :%measure, :%stop, :%baseline, :%limits --> Hash) is export {
    my %wp = pkg-for($agent, 'bring the render time down',
        'the product page renders in under 1.5 seconds', 'checkout, content and keyboard access still work');
    %wp<workspace> = load('Workspace', { kind => 'git', path => $ws.Str, ownership => 'caller' });
    %wp<capabilities><granted> = [CAP-REPO-READ, CAP-REPO-WRITE, CAP-SHELL-RUN];
    %wp<capabilities><limits> = load('Limits', %( maxUsd => 3, |%limits ));
    my @checks = <checkout visible-content keyboard-access>.map({
        %( name => $_, condition => 2, argv => ['sh', "checks/$_.sh"], files => pin($ws, "checks/$_.sh") )
    });
    @checks.push(%( name => 'fixture-render-v1', argv => ['sh', 'bench/render.sh'], files => pin($ws, 'bench/render.sh') ));
    %wp<completion> = load('Completion', {
        conditions => %wp<completion><conditions>,
        checks     => @checks,
        target     => {
            metric => 'product_page_render', unit => 'ms', direction => 'minimise', operator => 'lt', value => 1500,
            condition => 1, |%target,
            baseline => { revision => head-of($ws), expected => 2400, |%baseline },
            measure  => { check => 'fixture-render-v1', statistic => 'median', warmups => 1, samples => 5, |%measure },
            stop     => { maxAttempts => 4, attemptsWithoutProgress => 2, minimumImprovement => 25, |%stop },
        },
    });
    %wp;
}

#| An agent that says the work is done at every attempt, having done
#| what the test gave it for that attempt, at the price the test set.
class Tries is StubAdapter is export {
    has @.work;                 # what it does in each attempt, in turn: given where it works
    has @.costs;                # what each attempt costs; the last goes on for the rest
    has Str $.basis = COST-HARNESS;
    has @.seen;                 # what each attempt was handed
    method run(Cancel $ctx, Spec $spec, Control $ctl --> Outcome) {
        @!seen.push($spec);
        my $n = @!seen.elems;
        .($spec.workspace.IO) with @!work[$n - 1];
        my @conds = (^@($spec.package<completion><conditions>).elems).map({ %( met => True, proof => "attempt $n" ) });
        my %cost = usd => (@!costs[$n - 1] // @!costs.tail // 0), turns => 1, basis => $!basis;
        Outcome.new(:status(STATUS-COMPLETED.Str), :end-reason(STATUS-COMPLETED.Str), :summary('done'),
            :conditions(@conds), :session-ref("sess-$n"), :cost(load('Cost', %cost)));
    }
}

sub an-agent-that-tries(*@work, *%more --> Tries) is export {
    my %e = (FEAT-TOOL-ALLOWLIST, FEAT-STRUCTURED-OUTPUT, FEAT-TURN-LIMIT, FEAT-SPEND-LIMIT, FEAT-TIMEOUT,
             FEAT-EVENT-STREAM, FEAT-GRACEFUL-STOP, FEAT-SESSION-CONTINUE, FEAT-REPO-SCOPE, FEAT-NETWORK-DENY)
        .map({ $_ => True });
    Tries.new(:enf(%e), :@work, |%more);
}

sub renders-in($ms) is export { -> IO::Path $at { $at.add('state/render.txt').spurt("$ms\n") } }
sub breaks-checkout-and-renders-in($ms) is export {
    -> IO::Path $at { $at.add('state/checkout.txt').spurt("broken\n"); $at.add('state/render.txt').spurt("$ms\n") }
}

sub go(%wp, Tries $stub, Collector $col = Collector.new, *%opts) is export {
    runner(stub-registry($stub)).run($bg, %wp, $agent, Options.new(:adapter<stub>, :sink($col), |%opts));
}
