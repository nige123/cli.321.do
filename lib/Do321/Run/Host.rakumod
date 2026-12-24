# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Host;

#| The run host: one detached process per run, which outlives the
#| terminal that started it.  It runs the same runtime a person or a work
#| system runs (`321 run --package FILE`), as its child, so there is one
#| runtime path: trust, grants, approvals, ordered directives and the
#| receipt are all the runtime's, unchanged.  The host adds only what a
#| run needs to be watched and controlled from elsewhere:
#|
#|   - it records who it is (pid, start time, boot) so nothing is mistaken
#|     for it after it is gone;
#|   - it is the only writer of the run's event log;
#|   - it takes requests from the run's inbox, numbers them in the order
#|     they arrive and hands them to the runtime as directives;
#|   - it is the subreaper of everything below it, and when the runtime
#|     ends it stops whatever the agent left running, and records that.
#|
#| It never writes the receipt and never changes one (the receipt is the
#| runtime's: work-package-immutable.cli.321.do).  A stop always reaches
#| the runtime first; signals are the fallback, never the first word
#| (a person can always stop the run, and safely).

use Do321::JSON;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Harness::Names;
use Do321::Run::Host::HostOfARun;
use Do321::Run::Host::RunBeingLaunched;
use Do321::Run::Host::PackageBeingHosted;
use Do321::Run::Host::Words;
use Do321::Words;

#| Exit code when a run started and how it ended is unknown.
constant EXIT-LOST is export = 6;

# ---------------------------------------------------------------- launch

#| Start a run that outlives this terminal.  The package is built exactly
#| as `321 <agent> <request>` builds it, through the CLI's own builder:
#| the same trust, the same grants inside the same policy ceiling.  A run
#| launched here carries no approval; an approval stays where a person
#| gives one.  Returns (RunDir, error).
sub launch-run(Str $agent-name, Str $request, Str :$workspace = '', Str :$trust-path = '',
               IO::Path :$home = home-dir(), Str :$via = 'mission-control', :%continues, RunDir :$follows,
               Str :$harness = '', Bool :$isolate = False, :@with, :@grant, :@want, :@skill, :%orchestration,
               :$ceiling, :$max-usd, Str :$timeout = '', Str :$step = '', :@recall, :@lease,
               Str :$schema = '', Bool :$beside-others = False --> List) is export {
    RunBeingLaunched.new(:$agent-name, :$request, :$workspace, :$trust-path, :$home, :$via, :%continues,
        :$follows, :$harness, :$isolate, :@with, :@grant, :@want, :@skill, :%orchestration, :$ceiling,
        :$max-usd, :$timeout, :$step, :@recall, :@lease, :$schema, :$beside-others).launch;
}

#| Host a package something else issued: `321 start --package FILE`.  The
#| package arrives whole, grants and all, so nothing is built here and no
#| trust is read for it: the runtime re-checks every grant as it does for
#| any package, and a package it will not run ends the run with the
#| reason on the receipt.  The run id is the packageId, so the issuer
#| knows it before the host answers.  A continuation runs the same
#| package again from its receipt, so that run needs an id of its own,
#| and the issuer reads it from the answer.  Returns (RunDir, error).
sub launch-package(IO::Path $file, Str :$workspace = '', Str :$continue = '', Str :$follows = '',
                   IO::Path :$home = home-dir(), Str :$via = '321 start --package', Str :$harness = '',
                   Str :$signature = '' --> List) is export {
    PackageBeingHosted.new(:$file, :$workspace, :$continue, :$follows, :$home, :$via, :$harness, :$signature).host;
}

# ---------------------------------------------------------------- the host

#| `321 host DIR`: be the host of one run.  Returns the exit code.
sub host-main(Str $dir --> Int) is export {
    HostOfARun.new(r => RunDir.new(:dir($dir.IO.absolute.IO))).host;
}

# ---------------------------------------------------------------- restart

#| Why a run cannot be started again, or Str when it can: only a run that
#| has ended (or is lost) has a request to run again.
sub restart-refusal(RunDir $r --> Str) is export {
    my %l = liveness($r);
    return Str if %l<phase> eq 'ended' | 'lost';
    phrase('host.it-is-still-going-so-stop-it-first', phase => %l<phase>);
}

#| The question a person answers before a run's request is run again: what
#| the old run did, and that the new one starts from nothing.
sub restart-question(RunDir $r, Str :$harness = '', :@grant, :@skill --> Str) is export {
    my %run = $r.run;
    my %rc = $r.receipt;
    my $files = @(%rc<evidence><filesChanged> // []).elems;
    my $tools = $r.events-file.e
        ?? fold($r.events-file.lines.map({ try parse-json($_) }).grep(Associative)).tools
        !! 0;
    my $who = "{%run<agent><displayName> // %run<agent><name> // phrase('host.the-agent-with-no-name')} {$r.short}";
    my $more = (|@grant.map({ phrase('host.granted-as-well', capability => $_) }),
        |@skill.map({ phrase('host.given-the-skill-as-well', skill => $_) })).join(', ');
    my $where = $harness ne '' ?? phrase('host.on-the-harness-named', harness => harness-name($harness)) !! '';
    my $also = $more ne '' ?? ", $more" !! '';
    run-its-request-again($who, $where, $also, $files, $tools);
}

#| A new run of an ended run's request: its own id, its own package, its
#| own budget.  The old run and its receipt are untouched; the new one
#| names the old one and the digest of the receipt it read.
sub restart-run(RunDir $r, Str :$via = 'mission-control', Str :$harness = '', :@grant, :@skill --> List) is export {
    with restart-refusal($r) { return (RunDir, $_) }
    my %run = $r.run;
    my %continues =
        runId         => $r.id,
        receiptDigest => ($r.receipt-file.e ?? digest-bytes($r.receipt-file.slurp(:bin)) !! Nil);
    # A run that had a worktree gets a fresh one of the same workspace:
    # it never inherits the other run's half-finished files.
    my %iso = (%run<isolation> // {}).Hash;
    my $ws = %iso ?? (%iso<of> // '') !! (%run<workspace> // '');
    my $h = $harness ne '' ?? $harness !! ((%run<harness> // {})<requested> // '');
    launch-run(%run<agent><name> // '', %run<request> // '',
        :workspace($ws), :$via, :%continues, :harness($h), :isolate(so %iso),
        with => @(%run<with> // []).map(*.Str).List,
        # what a person adds here is theirs to grant, checked as any grant is
        grant => (|@(%run<asked> // []).map(*.Str), |@grant).unique.List,
        skill => (|@(%run<skills> // []).map(*.Str), |@skill).unique.List,
        # a run on a step restarts on it, told its dossier as it is now
        step => ~(%run<step> // ''), recall => @(%run<recall> // []).map(*.Str).List,
        lease => @((%run<queue> // {})<leases> // []).map(*.Str).List, schema => ~(%run<outputSchema> // ''));
}
