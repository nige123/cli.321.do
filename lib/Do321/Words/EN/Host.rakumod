# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Host;

# What 321 says under the key 'host.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== host ====================

    # ---- a run a person typed, that cannot be launched

    # Nothing was typed after the agent's name.
    'host.say-what-the-agent-should-do' =>
        'say what the agent should do',

    # A follow-up was asked of a run that is still going.
    'host.it-has-no-receipt-yet-so-steer-it' =>
        '{run} has no receipt yet; a run is talked to while it works with steer',

    # The receipt of the run a follow-up comes after could not be read.
    'host.cannot-read-the-receipt-of-the-run' =>
        'cannot read {run}\'s receipt: {why}',

    # A worktree was asked for of a workspace git does not keep.
    'host.no-worktree-of-what-is-not-a-repository' =>
        '{workspace} is not a git repository, so a run cannot have a worktree of it',

    # A run another run delegates to would hold more than that run may hand on.
    'host.it-would-be-granted-what-may-not-be-handed-on' =>
        '{agent} would be granted {capabilities}, which the run that delegates to it may not hand on',

    # A worktree could not be made of one of its resources: which, before why.
    'host.of-the-resource-named' =>
        'the resource \'{name}\': {why}',

    # The package of a follow-up, with the followed run's grants, does not validate.
    'host.the-follow-up-package-is-not-valid' =>
        'the follow-up package is not valid: {problems}',

    # The run a follow-up comes after held a grant local policy no longer allows.
    'host.local-policy-does-not-allow-what-it-ran-with' =>
        'local policy does not allow {capability}, which {run} ran with (policy.capabilityCeiling in'
            ~ ' {trust-file})',

    # ---- a package that cannot be hosted

    # The package file named is not there.
    'host.no-such-package-file' =>
        'no such file: {file}',

    # The package, or a receipt it goes on from, is there and could not be read.
    'host.it-could-not-be-read' =>
        'cannot read {file}: {why}',

    # The package file does not hold a JSON object.
    'host.the-package-is-not-json' =>
        '{file} is not JSON',

    # The signature file named is not there.
    'host.no-such-signature-file' =>
        'no such signature file: {file}',

    # The signature file does not hold a JSON object.
    'host.it-is-not-a-signature' =>
        '{file} is not a signature: it is not a JSON object',

    # The file is JSON and does not read, or validate, as a work package: why.
    'host.it-is-not-a-work-package' =>
        '{file} is not a work package: {why}',

    # The workspace the caller or the package names is not a directory.
    'host.no-such-workspace-directory' =>
        'no such directory: {directory}',

    # The package's id cannot be the name of a run's directory.
    'host.its-package-id-cannot-name-a-run' =>
        'packageId \'{id}\' is not a ULID, so it cannot name a run',

    # The receipt named with --continue or --follows is not there.
    'host.no-such-receipt-file' =>
        'no such receipt: {file}',

    # The file named with --continue or --follows is not a run receipt.
    'host.it-is-not-a-run-receipt' =>
        '{file} is not a run receipt',

    # The receipt named with --continue belongs to another package.
    'host.it-is-the-receipt-of-another-package' =>
        '{file} is the receipt of package {its-package}, not {this-package}',

    # Both --continue and --follows were given.
    'host.give-continue-or-follows' =>
        '--continue goes on with the same package, --follows comes after another: give one',

    # The receipt named with --follows is this package's own.
    'host.it-is-the-receipt-of-this-same-package' =>
        '{file} is the receipt of this same package: a run that goes on from it takes --continue',

    # The package names an issuer trusted here only when it signs, and came unsigned.
    'host.its-issuer-is-trusted-only-for-signed-work' =>
        'it names issuer {issuer}, trusted here only for signed work, and comes unsigned. Nothing was run.',

    # The signature that came with the package does not hold: why.
    'host.its-signature-is-refused' =>
        'its signature was checked and is refused: {why}. Nothing was run.',

    # ---- a run directory that cannot be made

    # The runs would be kept on a network filesystem, where control files cannot be trusted.
    'host.runs-need-a-local-filesystem' =>
        '{runs-root} is on {filesystem}, and runs need a local filesystem; set DO_321_HOME to a local'
            ~ ' directory',

    # The words a package started a second time is known by.  The refusal
    # below says them, and the launch looks for them: a refusal that has
    # them already says what to do, so it gets no preface.
    'host.already-exists' =>
        'already exists',

    # A package was started a second time under the id it already ran with.
    'host.the-run-already-exists' =>
        'run {id} already exists: a package starts once, and a continuation names its receipt with --continue',

    # The preface to any other reason the run's directory could not be made.
    'host.cannot-make-the-run-directory' =>
        'cannot make the run directory: ',

    # ---- a host that did not start

    # The run's directory is made and its host could not be started: why.
    'host.the-host-did-not-start' =>
        'the host did not start: {why}',

    # There is no setsid to give the host a session of its own.
    'host.setsid-is-not-installed' =>
        'setsid is not installed',

    # setsid is there and could not be run.
    'host.could-not-run-setsid' =>
        'could not run setsid: {why}',

    # setsid ran and did not start the host.
    'host.setsid-exited-with' =>
        'setsid exited {exit-code}',

    # ---- the host, to its own log

    # The run's directory is not safe to keep control files in: why, and the remedy.
    'host.the-host-cannot-use-its-directory' =>
        '321 host: {directory} is not safe to use: {why}{remedy}',

    # A second host was started for a run that has one.
    'host.the-run-already-has-a-host' =>
        '321 host: run {run-id} already has a host',

    # Where the figures of what a run's processes use come from.
    'host.usage-is-read-from-proc' =>
        '/proc, every process below the host',

    # ---- a run that waits its turn

    # Who an agent or a run is called when it has no name of its own.
    'host.the-agent-with-no-name' =>
        'the agent',

    'host.a-run-with-no-name' =>
        'a run',

    # Why it stopped waiting: nothing is ahead of it any more.
    'host.its-turn-came' =>
        'its turn',

    # Why it stopped waiting: its package's time to start passed.
    'host.its-package-expired-while-it-waited' =>
        'its package expired while it waited',

    # Why it stopped waiting: a person stopped it before it had run.
    'host.stopped-while-it-waited' =>
        'stopped while it waited',

    # Why it stopped waiting: a person told it to go ahead of its turn.
    'host.asked-to-go-now' =>
        'asked to go now',

    # ---- a request the host refuses

    # A file in the inbox was not believed: why.
    'host.the-request-was-not-read' =>
        'the request was not read: {why}',

    # A request arrived, or was still waiting, once the runtime had gone.
    'host.the-run-has-ended' =>
        'the run has ended',

    # The runtime is still there and no longer takes what is handed to it.
    'host.the-runtime-is-no-longer-listening' =>
        'the runtime is no longer listening',

    # The reason of a stop the host makes of a signal sent to it.
    'host.a-signal-to-the-host' =>
        'signal {signal} to the host',

    # ---- how a run ended, or was stopped

    # The runtime went without leaving a receipt.
    'host.the-runtime-exited-without-a-receipt' =>
        'the runtime exited {exit-code} without writing a receipt',

    # The reason of a stop nobody gave another reason for.
    'host.stopped-from-mission-control' =>
        'stopped from Mission Control',

    # A stop was asked of a run that has ended: how it ended.
    'host.it-has-already-ended' =>
        'it has already ended: {outcome}',

    # A force stop signalled something, and the run had left no receipt.
    'host.stopped-by-force-with-no-receipt' =>
        'stopped by force; the run left no receipt',

    # A force stop found the host gone and nothing of the run still alive.
    'host.the-host-was-gone-and-nothing-ran' =>
        'the host was gone and left no receipt; nothing of it was still running',

    # What stands for the command of the host itself among the processes signalled.
    'host.the-run-host' =>
        'the run host',

    # ---- a restart

    # A restart was asked of a run that has not ended.
    'host.it-is-still-going-so-stop-it-first' =>
        'it is still {phase}; stop it first',

    # In the question below: a capability the new run is granted besides.
    'host.granted-as-well' =>
        'granted {capability}',

    # In the question below: a skill the new run is given besides.
    'host.given-the-skill-as-well' =>
        'given the skill {skill}',

    # In the question below: the harness the new run was asked to go to.
    'host.on-the-harness-named' =>
        ' on {harness}',

    # ---- a run that waits its turn

    # It waits for something it leases, which the runs ahead of it hold.
    'host.they-hold-what-it-needs' => %(
        one   => '{names} holds {leases}, which it needs',
        other => '{names} hold {leases}, which it needs',
    ),

    # It waits for its workspace, where the runs ahead of it are at work.
    'host.they-are-ahead-of-it-in' => %(
        one   => '{names} is ahead of it in {workspace}',
        other => '{names} are ahead of it in {workspace}',
    ),

    # It waits for a place: its agent has as many runs going as policy lets it.
    'host.the-agent-works-on-so-many-at-once' => %(
        one   => '{agent} works on {limit} at once here, and {names} is ahead',
        other => '{agent} works on {limit} at once here, and {names} are ahead',
    ),

    # ---- a restart

    # What a person is asked before an ended run's request is run again: what
    # the old run did, and that the new one starts from nothing.
    'host.run-its-request-again' =>
        'Run {who}\'s request again{where}{also}? It changed {files} and ran {tools}; the new run has its'
            ~ ' own budget, and no approval carries over.',

    # The files it changed and the tools it ran, each counted.
    'host.run-its-request-again.files' => %(
        one   => '{n} file',
        other => '{n} files',
    ),

    'host.run-its-request-again.tools' => %(
        one   => '{n} tool',
        other => '{n} tools',
    ),
;

#| The English catalogue of the part 'host': each key, and its words.
sub host-in-english(--> Hash) is export { %in-english }
