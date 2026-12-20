# Copyright Nige Ltd. Author: Nigel Hamilton.
# What hosting a run says, in its own words: why a run a person typed
# cannot be launched, why a package cannot be hosted, what the host says
# of itself and of the run it waits behind, why a request to a run was
# refused, how a run was stopped, and the question asked before a restart.
# The sentences live here, apart from the logic that chooses them, so they
# can be read and rewritten as writing: lib/Do321/Run/Host.rakumod and the
# modules under lib/Do321/Run/Host/ decide which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.  One refusal stays beside
# its logic in Stopping ('it is lost: ...'): the command line reads it by
# its first words.
unit module Do321::Run::Host::Words;

# ------------------------------------------------------------ a run a person typed, that cannot be launched

#| Nothing was typed after the agent's name.
constant SAY-WHAT-THE-AGENT-SHOULD-DO is export = 'say what the agent should do';

#| A follow-up was asked of a run that is still going.
sub it-has-no-receipt-yet-so-steer-it($run --> Str) is export {
    "$run has no receipt yet; a run is talked to while it works with steer";
}

#| The receipt of the run a follow-up comes after could not be read.
sub cannot-read-the-receipt-of-the-run($run, $why --> Str) is export { "cannot read {$run}'s receipt: $why" }

#| A worktree was asked for of a workspace git does not keep.
sub no-worktree-of-what-is-not-a-repository($workspace --> Str) is export {
    "$workspace is not a git repository, so a run cannot have a worktree of it";
}

#| A run another run delegates to would hold more than that run may hand on.
sub it-would-be-granted-what-may-not-be-handed-on($agent, Str $capabilities --> Str) is export {
    "$agent would be granted $capabilities, "
        ~ "which the run that delegates to it may not hand on";
}

#| A worktree could not be made of one of its resources: which, before why.
sub of-the-resource-named($name, $why --> Str) is export { "the resource '$name': $why" }

#| The package of a follow-up, with the followed run's grants, does not validate.
sub the-follow-up-package-is-not-valid($problems --> Str) is export {
    "the follow-up package is not valid: $problems";
}

#| The run a follow-up comes after held a grant local policy no longer allows.
sub local-policy-does-not-allow-what-it-ran-with($capability, $run, $trust-file --> Str) is export {
    "local policy does not allow $capability, which $run ran with "
        ~ "(policy.capabilityCeiling in $trust-file)";
}

# ------------------------------------------------------------ a package that cannot be hosted

#| The package file named is not there.
sub no-such-package-file($file --> Str) is export { "no such file: $file" }

#| The package, or a receipt it goes on from, is there and could not be read.
sub it-could-not-be-read($file, $why --> Str) is export { "cannot read $file: $why" }

#| The package file does not hold a JSON object.
sub the-package-is-not-json($file --> Str) is export { "$file is not JSON" }

#| The signature file named is not there.
sub no-such-signature-file($file --> Str) is export { "no such signature file: $file" }

#| The signature file does not hold a JSON object.
sub it-is-not-a-signature($file --> Str) is export { "$file is not a signature: it is not a JSON object" }

#| The file is JSON and does not read, or validate, as a work package: why.
sub it-is-not-a-work-package($file, $why --> Str) is export { "$file is not a work package: $why" }

#| The workspace the caller or the package names is not a directory.
sub no-such-workspace-directory($directory --> Str) is export { "no such directory: $directory" }

#| The package's id cannot be the name of a run's directory.
sub its-package-id-cannot-name-a-run($id --> Str) is export {
    "packageId '$id' is not a ULID, so it cannot name a run";
}

#| The receipt named with --continue or --follows is not there.
sub no-such-receipt-file($file --> Str) is export { "no such receipt: $file" }

#| The file named with --continue or --follows is not a run receipt.
sub it-is-not-a-run-receipt($file --> Str) is export { "$file is not a run receipt" }

#| The receipt named with --continue belongs to another package.
sub it-is-the-receipt-of-another-package($file, $its-package, $this-package --> Str) is export {
    "$file is the receipt of package $its-package, not $this-package";
}

#| Both --continue and --follows were given.
constant GIVE-CONTINUE-OR-FOLLOWS is export =
    '--continue goes on with the same package, --follows comes after another: give one';

#| The receipt named with --follows is this package's own.
sub it-is-the-receipt-of-this-same-package($file --> Str) is export {
    "$file is the receipt of this same package: a run that goes on from it takes --continue";
}

#| The package names an issuer trusted here only when it signs, and came unsigned.
sub its-issuer-is-trusted-only-for-signed-work($issuer --> Str) is export {
    "it names issuer $issuer, trusted here only for signed work, and comes unsigned. "
        ~ "Nothing was run.";
}

#| The signature that came with the package does not hold: why.
sub its-signature-is-refused($why --> Str) is export {
    "its signature was checked and is refused: {$why}. Nothing was run.";
}

# ------------------------------------------------------------ a run directory that cannot be made

#| The runs would be kept on a network filesystem, where control files cannot be trusted.
sub runs-need-a-local-filesystem($runs-root, $filesystem --> Str) is export {
    "$runs-root is on $filesystem, and runs need a local filesystem; "
        ~ "set DO_321_HOME to a local directory";
}

#| The words a package started a second time is known by.  The refusal
#| below says them, and the launch looks for them: a refusal that has
#| them already says what to do, so it gets no preface.
constant ALREADY-EXISTS is export = 'already exists';

#| A package was started a second time under the id it already ran with.
sub the-run-already-exists($id --> Str) is export {
    "run $id {ALREADY-EXISTS}: a package starts once, "
        ~ "and a continuation names its receipt with --continue";
}

#| The preface to any other reason the run's directory could not be made.
constant CANNOT-MAKE-THE-RUN-DIRECTORY is export = 'cannot make the run directory: ';

# ------------------------------------------------------------ a host that did not start

#| The run's directory is made and its host could not be started: why.
sub the-host-did-not-start($why --> Str) is export { "the host did not start: $why" }

#| There is no setsid to give the host a session of its own.
constant SETSID-IS-NOT-INSTALLED is export = 'setsid is not installed';

#| setsid is there and could not be run.
sub could-not-run-setsid($why --> Str) is export { "could not run setsid: $why" }

#| setsid ran and did not start the host.
sub setsid-exited-with($exit-code --> Str) is export { "setsid exited $exit-code" }

# ------------------------------------------------------------ the host, to its own log

#| The run's directory is not safe to keep control files in: why, and the remedy.
sub the-host-cannot-use-its-directory($directory, $why, Str $remedy --> Str) is export {
    "321 host: $directory is not safe to use: $why" ~ $remedy;
}

#| A second host was started for a run that has one.
sub the-run-already-has-a-host($run-id --> Str) is export { "321 host: run $run-id already has a host" }

#| Where the figures of what a run's processes use come from.
constant USAGE-IS-READ-FROM-PROC is export = '/proc, every process below the host';

# ------------------------------------------------------------ a run that waits its turn

#| Who an agent or a run is called when it has no name of its own.
constant THE-AGENT-WITH-NO-NAME is export = 'the agent';
constant A-RUN-WITH-NO-NAME     is export = 'a run';

#| One run is ahead, or several are.
my sub is-or-are(Int $runs --> Str) { $runs == 1 ?? 'is' !! 'are' }

#| It waits for something it leases, which the runs ahead of it hold.
sub they-hold-what-it-needs(Str $names, Int $runs, Str $leases --> Str) is export {
    "$names {$runs == 1 ?? 'holds' !! 'hold'} $leases, which it needs";
}

#| It waits for its workspace, where the runs ahead of it are at work.
sub they-are-ahead-of-it-in(Str $names, Int $runs, Str $workspace --> Str) is export {
    "$names {is-or-are($runs)} ahead of it in $workspace";
}

#| It waits for a place: its agent has as many runs going as policy lets it.
sub the-agent-works-on-so-many-at-once($agent, $limit, Str $names, Int $runs --> Str) is export {
    "$agent works on $limit at once here, "
        ~ "and $names {is-or-are($runs)} ahead";
}

#| Why it stopped waiting: nothing is ahead of it any more.
constant ITS-TURN-CAME is export = 'its turn';

#| Why it stopped waiting: its package's time to start passed.
constant ITS-PACKAGE-EXPIRED-WHILE-IT-WAITED is export = 'its package expired while it waited';

#| Why it stopped waiting: a person stopped it before it had run.
constant STOPPED-WHILE-IT-WAITED is export = 'stopped while it waited';

#| Why it stopped waiting: a person told it to go ahead of its turn.
constant ASKED-TO-GO-NOW is export = 'asked to go now';

# ------------------------------------------------------------ a request the host refuses

#| A file in the inbox was not believed: why.
sub the-request-was-not-read($why --> Str) is export { "the request was not read: $why" }

#| A request arrived, or was still waiting, once the runtime had gone.
constant THE-RUN-HAS-ENDED is export = 'the run has ended';

#| The runtime is still there and no longer takes what is handed to it.
constant THE-RUNTIME-IS-NO-LONGER-LISTENING is export = 'the runtime is no longer listening';

#| The reason of a stop the host makes of a signal sent to it.
sub a-signal-to-the-host($signal --> Str) is export { "signal $signal to the host" }

# ------------------------------------------------------------ how a run ended, or was stopped

#| The runtime went without leaving a receipt.
sub the-runtime-exited-without-a-receipt($exit-code --> Str) is export {
    "the runtime exited $exit-code without writing a receipt";
}

#| The reason of a stop nobody gave another reason for.
constant STOPPED-FROM-MISSION-CONTROL is export = 'stopped from Mission Control';

#| A stop was asked of a run that has ended: how it ended.
sub it-has-already-ended($outcome --> Str) is export { "it has already ended: $outcome" }

#| A force stop signalled something, and the run had left no receipt.
constant STOPPED-BY-FORCE-WITH-NO-RECEIPT is export = 'stopped by force; the run left no receipt';

#| A force stop found the host gone and nothing of the run still alive.
constant THE-HOST-WAS-GONE-AND-NOTHING-RAN is export =
    'the host was gone and left no receipt; nothing of it was still running';

#| What stands for the command of the host itself among the processes signalled.
constant THE-RUN-HOST is export = 'the run host';

# ------------------------------------------------------------ a restart

#| A restart was asked of a run that has not ended.
sub it-is-still-going-so-stop-it-first($phase --> Str) is export { "it is still $phase; stop it first" }

#| In the question below: a capability the new run is granted besides.
sub granted-as-well($capability --> Str) is export { "granted $capability" }

#| In the question below: a skill the new run is given besides.
sub given-the-skill-as-well($skill --> Str) is export { "given the skill $skill" }

#| In the question below: the harness the new run was asked to go to.
sub on-the-harness-named(Str $harness --> Str) is export { ' on ' ~ $harness }

#| What a person is asked before an ended run's request is run again: what
#| the old run did, and that the new one starts from nothing.
sub run-its-request-again(Str $who, Str $where, Str $also, $files, $tools --> Str) is export {
    "Run {$who}'s request again{$where}{$also}? It changed {$files} file{$files == 1 ?? '' !! 's'} "
        ~ "and ran {$tools} tool{$tools == 1 ?? '' !! 's'}; "
        ~ "the new run has its own budget, and no approval carries over.";
}
