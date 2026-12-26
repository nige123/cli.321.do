# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Runner;

# What 321 says under the key 'runner.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== runner ====================

    # ---- refused at the door

    # The agent carries an IZ4 of its own, and it does not hold together.
    'runner.the-agents-own-iz4-is-not-valid' =>
        'the agent\'s own IZ4 is not valid',

    # ---- checks that cannot be run here

    # Why a package is refused when it binds a check 321 cannot run on this machine.
    'runner.the-package-binds-checks-that-cannot-run' =>
        'the package binds checks 321 cannot run here',

    # The package binds checks and names no workspace to run them in.
    'runner.checks-need-a-workspace' =>
        'checks are run in the workspace, and this package has none',

    # A check decides a done condition the package does not have.
    'runner.a-check-decides-no-such-condition' =>
        'the check \'{name}\' decides condition {condition}, and the package has {conditions}',

    # A check pins a file by a path that leaves the workspace.
    'runner.a-check-pins-what-is-outside' =>
        'the check \'{name}\' pins \'{path}\', which is not a path inside the workspace',

    # A check that pins no file and runs no command checks nothing.
    'runner.a-check-names-nothing' =>
        'the check \'{name}\' names no files and no command',

    # A check runs a command and the run itself may not.
    'runner.a-check-needs-shell-run' =>
        'the check \'{name}\' runs a command, and the run is not granted shell.run: a check does nothing'
            ~ ' the run could not',

    # A check runs a command and there is nothing here to confine it.
    'runner.a-check-needs-bwrap' =>
        'the check \'{name}\' runs a command, and this machine has no bwrap to confine it',

    # ---- resources that are not here

    # Why a package is refused when a resource it names cannot be found on this machine.
    'runner.a-resource-is-not-available-here' =>
        'a resource this package names is not available here',

    # One resource the package names and this machine does not have.
    'runner.a-resource-was-not-found' =>
        'the resource \'{name}\' was not found on this machine',

    # Why a package is refused when it would change a resource and holds no grant that changes files.
    'runner.nothing-granted-changes-files' =>
        'a resource is to be changed, and the package is granted nothing that changes files',

    # One resource the package asks to change.
    'runner.a-resource-is-to-be-changed' =>
        'the resource \'{name}\' is to be changed',

    # ---- skills that are not the release pinned

    # Why a package is refused when a skill it pins is not on this machine.
    'runner.a-pinned-skill-is-not-kept-here' =>
        'a skill this package pins is not kept on this machine',

    # Which release is missing, and that nothing is fetched to make up for it.
    'runner.the-release-is-not-here' =>
        '{id} version {version} is not here; nothing is fetched while a run starts',

    # Why a package is refused when the skill kept here is another release.
    'runner.not-the-release-pinned' =>
        'a skill kept here is not the release this package pins',

    # The digest the skill is kept with, beside the one the package pins.
    'runner.kept-with-another-digest' =>
        '{id} version {version} is kept with the digest {kept}, and the package pins {pinned}',

    # The digest kept, where none was.
    'runner.kept-with-another-digest.none' =>
        'none',

    # Why a package is refused when the copy of a pinned skill has changed since it was made.
    'runner.the-copy-is-no-longer-the-release' =>
        'the copy of a pinned skill kept here is no longer the release',

    # One thing wrong with that copy.
    'runner.what-is-wrong-with-the-copy' =>
        '{id} version {version}: {problem}',

    # Why a package is refused when a skill requires a grant the run does not have.
    'runner.a-skill-requires-what-is-not-granted' =>
        'a skill this package pins requires what the package is not granted',

    # What the skill requires that the run lacks: a skill adds no permission.
    'runner.a-skill-requires-more' =>
        '{id} requires {lacking}, which this run is not granted; a skill adds no permission',

    # ---- nothing here can run it

    # The package's request matched a procedure and nothing here executes procedures.
    'runner.no-procedure-executor-is-registered' =>
        'no procedure executor is registered',

    # Why a package is refused when no harness here can hold the run to what it is granted.
    'runner.no-adapter-can-enforce-it' =>
        'no installed adapter can enforce what this package requires',

    # Everything that had to be enforced, by name, under that refusal.
    'runner.enforcement-that-was-required' =>
        'required enforcement: {features}',

    # The step that most often puts it right: a shell with the network shut
    # needs a harness none installed is.  It begins with the words a screen
    # knows a remedy by (TO-RUN-IT-HERE).
    'runner.open-the-network-to-run-it-here' =>
        'to run it here: 321 trust network open grants the network to every run started here, --network'
            ~ ' open to one; shell.run never grants it by itself',

    # ---- the guarantees on the receipt

    # The detail of a guarantee no harness here could hold: who said so.
    'runner.they-could-not-hold-it' =>
        '{harnesses} could not hold it',

    # The detail of a guarantee the chosen harness holds: the grants it holds the run to.
    'runner.it-is-held-to' =>
        'held to {grants}',

    # Why what governs the work is a guarantee too.
    'runner.the-project-states-what-must-remain-true' =>
        'the project states what must remain true',

    # How the promises stood, for the one line a guarantee has: how many a
    # test checked, and how many are left to a person.
    'runner.how-the-promises-stood' => %(
        zero  => '; of {promises} promises, {passed} checked by tests that passed, {for-review} left for a person'
            ~ ' to review',
        other => '; of {promises} promises, {passed} checked by tests that passed, {n} by tests that failed,'
            ~ ' {for-review} left for a person to review',
    ),

    # ---- why this harness

    # The harness was named by whoever started the run.
    'runner.it-was-asked-for-by-name' =>
        'it was asked for by name',

    # The harness is the first that policy prefers and that can hold the run.
    'runner.first-that-policy-prefers' =>
        'it is the first in the order policy prefers that can hold this run to what it is granted',

    # The harness is the first of those tried here that can hold the run.
    'runner.first-in-the-order-tried-here' =>
        'it is the first in the order harnesses are tried here that can hold this run to what it is granted',

    # Said after the reason, every time: how earlier runs went chooses nothing.
    'runner.earlier-runs-chose-nothing' =>
        'nothing about how earlier runs went chose it: that is advice a person reads',

    # ---- a skill pinned for a procedure

    # On each skill pinned for a run a procedure does: there is no model to read it.
    'runner.a-procedure-reads-no-skill' =>
        'a procedure is steps the package wrote, with no model to read a skill: it was not given to the run',

    # ---- while attempts are made

    # The harness's adapter threw: what it said.
    'runner.the-adapter-failed' =>
        'adapter failed: {why}',

    # The harness's adapter came back with no outcome at all.
    'runner.the-adapter-returned-nothing' =>
        'adapter returned nothing',

    # Why an attempt calls for a stronger configuration: the harness failed or gave no result.
    'runner.the-harness-stopped-before-a-result' =>
        'the harness stopped before a result',

    # Why an attempt calls for a stronger configuration: the agent itself reported conditions unmet.
    'runner.conditions-were-not-met' =>
        '{unmet} of {conditions} done conditions were not met',

    # Told as progress when the run climbs a step of its plan: why, and from what to what.
    'runner.going-on-with-more' =>
        '{gap}; going on with more: {climbed}',

    # Told as progress when the agent said it was done and a check 321 ran did not pass.
    'runner.the-work-goes-back-for-a-check' =>
        'a check did not pass ({names}): the work goes back to the agent',

    # ---- tool results that failed

    # A failing tool result that does not say which tool it was.
    'runner.a-tool-that-was-not-named' =>
        'a tool',

    # How a failing tool result ended, where it gave an exit code and no other reason.
    'runner.it-exited-with-code' =>
        'exit {code}',

    # A failing tool result that gave no reason at all.
    'runner.it-failed-and-did-not-say-why' =>
        'failed',

    # After the few failures kept in words: how many more there were.
    'runner.more-failing-tool-results' =>
        'and {more} more failing tool result(s)',

    # ---- what a completion check came to

    # Told as progress while a check's command runs.
    'runner.checking-this-now' =>
        'checking: {name}',

    # Not run: the package names no workspace.
    'runner.no-workspace-to-check' =>
        'the run had no workspace to check',

    # Tampered: what became of the pinned files, each said by a-pinned-file-differs.
    'runner.pinned-files-are-not-as-pinned' =>
        'pinned files are not as the package pinned them: {how}',

    # One pinned file that is gone, or is no longer what was pinned.
    'runner.a-pinned-file-differs.gone' =>
        '{path} is gone',

    # One pinned file that is gone, or is no longer what was pinned.
    'runner.a-pinned-file-differs.not-gone' =>
        '{path} changed',

    # Passed: the check pins files, runs no command, and every file is as pinned.
    'runner.every-pinned-file-is-as-pinned' =>
        'every pinned file is as the package pinned it',

    # Not run: the check pins nothing and runs nothing.
    'runner.the-check-names-nothing' =>
        'the check names no files and no command',

    # Not run: the run was not granted the shell, so the check is not either.
    'runner.the-run-was-not-granted-a-shell' =>
        'the run was not granted shell.run, and a check does nothing the run could not',

    # Not run: there is nothing on this machine to confine the command.
    'runner.no-confinement-for-a-check' =>
        'no confinement for a check on this machine (bwrap is needed)',

    # Not run: the command could not be started, with the first line of why.
    'runner.the-check-could-not-be-started' =>
        'the check could not be started: {why}',

    # Failed: the command was still running when its time ran out.
    'runner.the-check-ran-past-its-time' =>
        'the check ran past its time ({timeout})',

    # Passed or failed: the exit code the command ended with.
    'runner.the-command-exited' =>
        'the command exited {code}',

    # ---- as the receipt is sealed

    # Left as uncertain on the receipt when the instruction history could not be kept.
    'runner.the-history-could-not-be-written' =>
        'instruction history could not be written: {why}',

    # ---- the guarantees on the receipt

    # The detail of that guarantee: how far the run saw it governed, at which
    # digest, and how its promises stood ($promises is how-the-promises-stood).
    'runner.how-far-it-governed' =>
        '{levels}{promises}',

    # The same, with the IZ4's digest.
    'runner.how-far-it-governed.at-a-digest' =>
        '{levels} at {digest}{promises}',

    # Not run: a check was asked for by a name the package does not bind.
    'runner.the-package-binds-no-such-check' =>
        'the package binds no check named {name}',

;

#| The English catalogue of the part 'runner': each key, and its words.
sub runner-in-english(--> Hash) is export { %in-english }
