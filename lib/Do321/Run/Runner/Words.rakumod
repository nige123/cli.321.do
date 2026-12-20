# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the runner says of a run, in its own words: why a package is refused
# before anything starts, what a completion check came to, who holds each
# guarantee, why this harness, and the few things said while attempts are
# made.  The sentences live here, apart from the logic that chooses them, so
# they can be read and rewritten as writing: the session and the runner in
# lib/Do321/Run.rakumod decide which is said, and when.  A sentence with
# something in it is a sub named for the moment it is said; a sentence that
# never changes is a constant.
#
# These go on the receipt and into the run's events, and a person reads
# them on the screens.  The words that act on a run ('start', 'steer',
# 'stop') are another thing, in lib/Do321/Run/Words.rakumod; what the run is
# told before it starts is in lib/Do321/Run/Prompt/Words.rakumod.
unit module Do321::Run::Runner::Words;

use Do321::Run::Fold::Words;

# ------------------------------------------------------------ refused at the door

#| The agent carries an IZ4 of its own, and it does not hold together.
constant THE-AGENTS-OWN-IZ4-IS-NOT-VALID is export = "the agent's own IZ4 is not valid";

# ------------------------------------------------------------ checks that cannot be run here

#| Why a package is refused when it binds a check 321 cannot run on this machine.
constant THE-PACKAGE-BINDS-CHECKS-THAT-CANNOT-RUN is export = 'the package binds checks 321 cannot run here';

#| The package binds checks and names no workspace to run them in.
constant CHECKS-NEED-A-WORKSPACE is export = 'checks are run in the workspace, and this package has none';

#| A check decides a done condition the package does not have.
sub a-check-decides-no-such-condition(Str $name, Int $condition, Int $conditions --> Str) is export {
    "the check '$name' decides condition $condition, and the package has $conditions";
}

#| A check pins a file by a path that leaves the workspace.
sub a-check-pins-what-is-outside(Str $name, $path --> Str) is export {
    "the check '$name' pins '$path', which is not a path inside the workspace";
}

#| A check that pins no file and runs no command checks nothing.
sub a-check-names-nothing(Str $name --> Str) is export { "the check '$name' names no files and no command" }

#| A check runs a command and the run itself may not.
sub a-check-needs-shell-run(Str $name --> Str) is export {
    "the check '$name' runs a command, and the run is not granted shell.run: "
        ~ "a check does nothing the run could not";
}

#| A check runs a command and there is nothing here to confine it.
sub a-check-needs-bwrap(Str $name --> Str) is export {
    "the check '$name' runs a command, and this machine has no bwrap to confine it";
}

# ------------------------------------------------------------ resources that are not here

#| Why a package is refused when a resource it names cannot be found on this machine.
constant A-RESOURCE-IS-NOT-AVAILABLE-HERE is export = 'a resource this package names is not available here';

#| One resource the package names and this machine does not have.
sub a-resource-was-not-found($name --> Str) is export { "the resource '$name' was not found on this machine" }

#| Why a package is refused when it would change a resource and holds no grant that changes files.
constant NOTHING-GRANTED-CHANGES-FILES is export =
    'a resource is to be changed, and the package is granted nothing that changes files';

#| One resource the package asks to change.
sub a-resource-is-to-be-changed($name --> Str) is export { "the resource '$name' is to be changed" }

# ------------------------------------------------------------ skills that are not the release pinned

#| Why a package is refused when a skill it pins is not on this machine.
constant A-PINNED-SKILL-IS-NOT-KEPT-HERE is export = 'a skill this package pins is not kept on this machine';

#| Which release is missing, and that nothing is fetched to make up for it.
sub the-release-is-not-here(Str $id, Str $version --> Str) is export {
    "$id version $version is not here; nothing is fetched while a run starts";
}

#| Why a package is refused when the skill kept here is another release.
constant NOT-THE-RELEASE-PINNED is export = 'a skill kept here is not the release this package pins';

#| The digest the skill is kept with, beside the one the package pins.
sub kept-with-another-digest(Str $id, Str $version, $kept, Str $pinned --> Str) is export {
    "$id version $version is kept with the digest {$kept // 'none'}, and the package pins $pinned";
}

#| Why a package is refused when the copy of a pinned skill has changed since it was made.
constant THE-COPY-IS-NO-LONGER-THE-RELEASE is export = 'the copy of a pinned skill kept here is no longer the release';

#| One thing wrong with that copy.
sub what-is-wrong-with-the-copy(Str $id, Str $version, $problem --> Str) is export {
    "$id version $version: $problem";
}

#| Why a package is refused when a skill requires a grant the run does not have.
constant A-SKILL-REQUIRES-WHAT-IS-NOT-GRANTED is export =
    'a skill this package pins requires what the package is not granted';

#| What the skill requires that the run lacks: a skill adds no permission.
sub a-skill-requires-more(Str $id, @lacking --> Str) is export {
    "$id requires {@lacking.join(', ')}, which this run is not granted; a skill adds no permission";
}

# ------------------------------------------------------------ nothing here can run it

#| The package's request matched a procedure and nothing here executes procedures.
constant NO-PROCEDURE-EXECUTOR-IS-REGISTERED is export = 'no procedure executor is registered';

#| Why a package is refused when no harness here can hold the run to what it is granted.
constant NO-ADAPTER-CAN-ENFORCE-IT is export = 'no installed adapter can enforce what this package requires';

#| Everything that had to be enforced, by name, under that refusal.
sub enforcement-that-was-required(@features --> Str) is export {
    'required enforcement: ' ~ @features.join(', ');
}

#| The step that most often puts it right: a shell with the network shut
#| needs a harness none installed is.  It begins with the words a screen
#| knows a remedy by (TO-RUN-IT-HERE).
constant OPEN-THE-NETWORK-TO-RUN-IT-HERE is export =
    TO-RUN-IT-HERE ~ ': 321 trust network open grants the network to every run started here, '
        ~ '--network open to one; shell.run never grants it by itself';

# ------------------------------------------------------------ the guarantees on the receipt

#| The detail of a guarantee no harness here could hold: who said so.
sub they-could-not-hold-it(Str $harnesses --> Str) is export { $harnesses ~ ' could not hold it' }

#| The detail of a guarantee the chosen harness holds: the grants it holds the run to.
sub it-is-held-to(@grants --> Str) is export { 'held to ' ~ @grants.join(', ') }

#| Why what governs the work is a guarantee too.
constant THE-PROJECT-STATES-WHAT-MUST-REMAIN-TRUE is export = 'the project states what must remain true';

#| The detail of that guarantee: how far the run saw it governed, at which
#| digest, and how its promises stood ($promises is how-the-promises-stood).
sub how-far-it-governed(@levels, Str $digest, Str $promises --> Str) is export {
    @levels.join(', ') ~ ($digest ne '' ?? " at $digest" !! '') ~ $promises;
}

#| How the promises stood, for the one line a guarantee has: how many a
#| test checked, and how many are left to a person.
sub how-the-promises-stood(Int $promises, Int $passed, Int $failed, Int $for-review --> Str) is export {
    "; of $promises promises, $passed checked by tests that passed"
        ~ ($failed ?? ", $failed by tests that failed" !! '')
        ~ ", $for-review left for a person to review";
}

# ------------------------------------------------------------ why this harness

#| The harness was named by whoever started the run.
constant IT-WAS-ASKED-FOR-BY-NAME is export = 'it was asked for by name';

#| The harness is the first that policy prefers and that can hold the run.
constant FIRST-THAT-POLICY-PREFERS is export =
    'it is the first in the order policy prefers that can hold this run to what it is granted';

#| The harness is the first of those tried here that can hold the run.
constant FIRST-IN-THE-ORDER-TRIED-HERE is export =
    'it is the first in the order harnesses are tried here that can hold this run to what it is granted';

#| Said after the reason, every time: how earlier runs went chooses nothing.
constant EARLIER-RUNS-CHOSE-NOTHING is export =
    'nothing about how earlier runs went chose it: that is advice a person reads';

# ------------------------------------------------------------ a skill pinned for a procedure

#| On each skill pinned for a run a procedure does: there is no model to read it.
constant A-PROCEDURE-READS-NO-SKILL is export =
    'a procedure is steps the package wrote, with no model to read a skill: it was not given to the run';

# ------------------------------------------------------------ while attempts are made

#| The harness's adapter threw: what it said.
sub the-adapter-failed($why --> Str) is export { 'adapter failed: ' ~ $why }

#| The harness's adapter came back with no outcome at all.
constant THE-ADAPTER-RETURNED-NOTHING is export = 'adapter returned nothing';

#| Why an attempt calls for a stronger configuration: the harness failed or gave no result.
constant THE-HARNESS-STOPPED-BEFORE-A-RESULT is export = 'the harness stopped before a result';

#| Why an attempt calls for a stronger configuration: the agent itself reported conditions unmet.
sub conditions-were-not-met(Int $unmet, Int $conditions --> Str) is export {
    "$unmet of $conditions done conditions were not met";
}

#| Told as progress when the run climbs a step of its plan: why, and from what to what.
sub going-on-with-more(Str $gap, Str $climbed --> Str) is export { "$gap; going on with more: $climbed" }

# ------------------------------------------------------------ tool results that failed

#| A failing tool result that does not say which tool it was.
constant A-TOOL-THAT-WAS-NOT-NAMED is export = 'a tool';

#| How a failing tool result ended, where it gave an exit code and no other reason.
sub it-exited-with-code($code --> Str) is export { "exit $code" }

#| A failing tool result that gave no reason at all.
constant IT-FAILED-AND-DID-NOT-SAY-WHY is export = 'failed';

#| After the few failures kept in words: how many more there were.
sub more-failing-tool-results(Int $more --> Str) is export { "and $more more failing tool result(s)" }

# ------------------------------------------------------------ what a completion check came to

#| Told as progress while a check's command runs.
sub checking-this-now($name --> Str) is export { "checking: $name" }

#| Not run: the package names no workspace.
constant NO-WORKSPACE-TO-CHECK is export = 'the run had no workspace to check';

#| Tampered: what became of the pinned files, each said by a-pinned-file-differs.
sub pinned-files-are-not-as-pinned(Str $how --> Str) is export {
    'pinned files are not as the package pinned them: ' ~ $how;
}

#| One pinned file that is gone, or is no longer what was pinned.
sub a-pinned-file-differs($path, Bool :$gone --> Str) is export {
    $gone ?? "$path is gone" !! "$path changed";
}

#| Passed: the check pins files, runs no command, and every file is as pinned.
constant EVERY-PINNED-FILE-IS-AS-PINNED is export = 'every pinned file is as the package pinned it';

#| Not run: the check pins nothing and runs nothing.
constant THE-CHECK-NAMES-NOTHING is export = 'the check names no files and no command';

#| Not run: the run was not granted the shell, so the check is not either.
constant THE-RUN-WAS-NOT-GRANTED-A-SHELL is export =
    'the run was not granted shell.run, and a check does nothing the run could not';

#| Not run: there is nothing on this machine to confine the command.
constant NO-CONFINEMENT-FOR-A-CHECK is export = 'no confinement for a check on this machine (bwrap is needed)';

#| Not run: the command could not be started, with the first line of why.
sub the-check-could-not-be-started($why --> Str) is export { "the check could not be started: $why" }

#| Failed: the command was still running when its time ran out.
sub the-check-ran-past-its-time($timeout --> Str) is export { "the check ran past its time ($timeout)" }

#| Passed or failed: the exit code the command ended with.
sub the-command-exited($code --> Str) is export { "the command exited $code" }

# ------------------------------------------------------------ as the receipt is sealed

#| Left as uncertain on the receipt when the instruction history could not be kept.
sub the-history-could-not-be-written($why --> Str) is export {
    'instruction history could not be written: ' ~ $why;
}
