# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run's session says, in its own words: why a package is refused
# before anything runs, what the run may not be granted, what its
# controllers did and could not do, which limit ended it, why it ends
# blocked, and what its receipt says is uncertain.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: the roles under lib/Do321/Run/Session/ decide
# which one is said, and when.  A sentence with something in it is a sub
# named for the moment it is said; a sentence that never changes is a
# constant.  The words of the receipt's own vocabulary (a status, a path
# such as 'refused', a gap such as 'hook_unrecorded') stay beside the
# logic: programs read those.
unit module Do321::Run::Session::Words;

# ------------------------------------------------------------ a package refused before it starts

#| The package does not validate; the details are the validator's own.
constant THE-WORK-PACKAGE-IS-INVALID is export = 'the work package is invalid';

#| The package's time to start has passed.
constant THE-WORK-PACKAGE-HAS-EXPIRED is export = 'the work package has expired';

#| The package asks for one agent and another was loaded.
constant THE-PACKAGE-NAMES-A-DIFFERENT-AGENT is export = 'the work package names a different agent';

#| The package pins a version of the agent, and the one loaded is another.
constant THE-PINNED-VERSION-DOES-NOT-MATCH is export = 'the pinned agent version does not match';

#| The package pins a digest of the agent, and the one loaded has another.
constant THE-PINNED-DIGEST-DOES-NOT-MATCH is export = 'the pinned agent digest does not match';

#| The detail under any of those three: what was asked for, and what is here.
sub the-package-wants-and-what-was-loaded($wanted, $loaded --> Str) is export {
    "package wants $wanted, loaded $loaded";
}

#| The package is placed where its agent's own package does not let it run.
constant THE-PLACEMENT-IS-NOT-ALLOWED is export = "the package's placement is not allowed by the agent package";

#| The detail under that: where it was placed, and where the agent may run.
sub the-placement-and-what-the-agent-allows($placement, Str $allowed --> Str) is export {
    "placement $placement, agent allows $allowed";
}

#| The package asks 321 to make and own the workspace.
constant RUNTIME-OWNED-WORKSPACES-ARE-NOT-SUPPORTED is export =
    'runtime-owned workspaces are not supported in this release';

# ------------------------------------------------------------ a receipt that cannot be continued, or followed

#| The receipt to go on from belongs to another package.
constant THE-CONTINUED-RECEIPT-IS-FOR-ANOTHER-PACKAGE is export = 'the continued receipt is for a different package';

#| The detail under that: the package the receipt names, and this one.
sub the-receipts-package-and-this-one($receipts, $this --> Str) is export { "receipt $receipts, package $this" }

#| The receipt to go on from was made of a package document that has since changed.
constant THE-CONTINUED-RECEIPT-SAW-ANOTHER-DOCUMENT is export =
    'the continued receipt saw a different package document';

#| The detail under that: the document's digest then, and now.
sub the-digest-then-and-now($then, $now --> Str) is export { "receipt $then, now $now" }

#| The receipt to go on from was made by another build of the agent.
constant THE-CONTINUED-RECEIPT-RAN-ANOTHER-AGENT is export = 'the continued receipt ran a different agent package';

#| The detail under that, and under the same refusal of a followed receipt.
sub the-agent-it-ran-and-the-one-loaded($ran, $loaded --> Str) is export { "receipt $ran, loaded $loaded" }

#| The receipt to go on from has been altered since it was sealed.
constant THE-CONTINUED-RECEIPT-DOES-NOT-MATCH-ITS-DIGEST is export =
    'the continued receipt does not match its own digest';

#| The receipt to go on from is of a run that failed or was denied.
constant ONLY-SOME-RUNS-CAN-BE-CONTINUED is export = 'only a blocked, stopped or completed run can be continued';

#| The detail under that: how the earlier run ended.
sub the-previous-status-was($status --> Str) is export { 'previous status ' ~ $status }

#| The receipt a follow-up comes after has been altered since it was sealed.
constant THE-FOLLOWED-RECEIPT-DOES-NOT-MATCH-ITS-DIGEST is export =
    'the followed receipt does not match its own digest';

#| The receipt a follow-up comes after was made by another build of the agent.
constant THE-FOLLOWED-RECEIPT-RAN-ANOTHER-AGENT is export = 'the followed receipt ran a different agent package';

# ------------------------------------------------------------ the agent's own IZ4

#| Why the agent's own IZ4 was not read, where no controller of this run reads one.
constant NO-IZ4-CONTROLLER-DRIVES-THIS-RUN is export = 'no iz4 controller drives this run';

#| Why it was not read, where iz4 gave no reason of its own.
constant IZ4-READ-ANOTHER-FILE is export = 'iz4 read another file';

#| On the receipt's uncertain list: the agent's promises are not named, and why.
sub the-agents-own-iz4-was-not-read($why --> Str) is export {
    "the agent's own IZ4 was not read, so its promises are not named: " ~ $why;
}

# ------------------------------------------------------------ grants the run cannot work within

#| The agent requires a capability the caller, policy or the package withholds.
constant REQUIRED-CAPABILITIES-ARE-NOT-GRANTED is export = 'the package requires capabilities that are not granted';

#| The detail under that: which.
sub the-capabilities-missing(Str $capabilities --> Str) is export { 'missing: ' ~ $capabilities }

#| The run may fetch from the network and its network limit is closed.
constant NET-FETCH-NEEDS-AN-OPEN-NETWORK is export = 'net.fetch is granted but the network limit is not open';

#| The run may act on pages it may not open.
constant BROWSER-ACT-NEEDS-BROWSER-READ is export =
    'browser.act is granted without browser.read: a run cannot act on a page it may not open or read';

#| The run may have a browser and its network limit is closed.
constant A-BROWSER-NEEDS-AN-OPEN-NETWORK is export =
    'browser.read is granted but the network limit is not open: a browser reaches the web';

#| The run may have a browser and policy holds every run to its workspace.
constant A-BROWSER-REACHES-BEYOND-THE-WORKSPACE is export =
    'browser.read is granted but policy holds runs to their workspace: a browser reaches beyond it';

#| The run may have a browser and policy says no run keeps anything.
constant A-BROWSER-KEEPS-WHAT-IT-VISITS is export =
    'browser.read is granted but policy says nothing of the work is kept: a browser keeps what it visits';

# ------------------------------------------------------------ an operation put to the package's approval

#| The operation needs an approval and the package carries none.
constant NO-APPROVAL-ON-THE-PACKAGE is export = 'no approval on the package';

#| The approval's params are not the ones its hash was taken of.
constant THE-PARAMS-HASH-DOES-NOT-MATCH is export = 'paramsHash does not match the approved params';

#| The operation is not the one that was approved.
sub the-operation-is-not-the-one-approved($action, $target, $approved-action, $approved-target --> Str) is export {
    "operation $action on \"$target\" does not match "
        ~ "the approved $approved-action on \"$approved-target\"";
}

#| The operation is exactly the one approved: under which approval.
sub the-operation-matches-the-approval($approval-ref --> Str) is export {
    'operation matches approval ' ~ $approval-ref;
}

#| The error an operation is refused with, from the detail of its check.
sub the-approval-does-not-hold($detail --> Str) is export { 'approval: ' ~ $detail }

# ------------------------------------------------------------ a controller that governs the workspace

#| A controller governs the workspace and could not be applied: why.
sub the-controller-is-present-but-not-applied($label, $subject, $why --> Str) is export {
    "$label present at $subject; not applied: $why";
}

#| The gap that leaves: the controller's own program could not be driven.
sub it-is-not-driven($why --> Str) is export { "not driven: $why" }

#| The gap that leaves: its context for the prompt could not be had.
sub its-context-could-not-be-read($why --> Str) is export { "its context could not be read: $why" }

#| How the context control operates: 321 puts it there itself.
constant IN-THE-PROMPT is export = 'in the prompt';

#| The check recorded once the context is there.
constant THE-CONTEXT-IS-IN-THE-PROMPT is export = 'the context is in the prompt';

#| The gap where the harness has no such interception point.
sub the-control-is-not-available-in($control, $harness --> Str) is export {
    "$control is not available in $harness";
}

#| How a control operates where the project already has it wired.
sub installed-in-the-project($strength --> Str) is export { "installed in the project ($strength)" }

#| How a control operates where 321 registers it for this run alone.
sub registered-for-this-run($strength --> Str) is export { "registered for this run ($strength)" }

#| The gap where a control could not be registered for the run; why follows.
sub the-control-could-not-be-registered($control --> Str) is export {
    "$control could not be registered for this run";
}

#| Why it could not: 321 was started in a way it cannot call back.
constant THE-RUNTIME-COULD-NOT-NAME-ITS-COMMAND is export = ' (the runtime could not name its own command)';

#| Why it could not: the harness takes hooks only from the project.
sub the-harness-takes-no-hooks-for-one-run($harness --> Str) is export {
    " ($harness takes no hooks for a single run)";
}

#| How the end-of-run check operates where the harness has no hook for it.
constant BY-THE-RUNTIME-AT-THE-END-OF-THE-RUN is export = 'by the runtime, at the end of the run';

# ------------------------------------------------------------ what the hooks reported

#| The gap where a hook fired and its controller gave it no answer.
sub a-hook-could-not-ask($controller, $why --> Str) is export { "a hook could not ask $controller: $why" }

#| The human decision recorded when a hook refused an action for a person to decide.
constant A-PERSON-WAS-REQUIRED-DURING-THE-WORK is export =
    'required during the work: an action was refused until a person decides';

#| In the run's history: what governs the work changed between attempts.
sub what-governs-changed-and-was-re-read($label, $subject, $digest --> Str) is export {
    "$label $subject changed; re-read, $digest";
}

#| Told as progress when that happens.
sub the-policy-changed-during-the-run($label --> Str) is export {
    "$label policy: "
        ~ "what governs the work changed during the run; its context was re-read";
}

# ------------------------------------------------------------ the finished work, put to a controller

#| On the uncertain list: the controller's check of the finished work could not run.
sub the-finished-work-was-not-checked-by($label, $why --> Str) is export {
    "$label: the finished work was not checked: $why";
}

#| The gap that leaves.
sub the-finished-work-was-not-checked($why --> Str) is export { "the finished work was not checked: $why" }

#| What the run is blocked on then: nothing was found wrong, and nothing was checked.
sub enforcement-could-not-be-performed($label, $why --> Str) is export {
    "$label enforcement could not be performed: the finished work was not checked ($why). "
        ~ 'Nothing here says the work is wrong; a person should look before it is taken as done.';
}

#| Told as progress then.
sub the-policy-could-not-check-the-work($label --> Str) is export {
    "$label policy: the finished work could not be checked; "
        ~ "the run is blocked, not completed";
}

#| The human decision recorded when the work needs a person's agreement.
constant A-PERSON-MUST-AGREE-AND-NONE-HAS is export =
    'required: a person must agree to this change, and none has; the runtime never agrees for them';

#| Told as progress when the work needs a person's agreement.
sub the-policy-waits-for-a-person($label --> Str) is export {
    "$label policy: this work changes what the project commits to; "
        ~ "the run is blocked until a person decides";
}

#| Told as progress when the controller did not pass the finished work.
sub the-policy-did-not-pass-the-work($label --> Str) is export {
    "$label policy: the finished work did not pass; "
        ~ "the run is blocked, not completed";
}

#| The human decision recorded when the controller asked for none.
constant NO-HUMAN-DECISION-WAS-NEEDED is export = 'none was needed';

#| The gap where hooks were wired and some could not reach their controller.
sub some-hooks-could-not-ask-so-it-is-not-guarded($unanswered, $controller --> Str) is export {
    "interception was wired, but $unanswered hook call(s) could not ask $controller; "
        ~ "those actions were stopped, and the run is not counted as guarded";
}

#| The gap where hooks were wired and none said it had fired.
constant NO-HOOK-REPORTED-SO-IT-IS-NOT-GUARDED is export =
    'interception was wired, but no hook reported back, so it is not counted as guarded';

# ------------------------------------------------------------ a skill seen in use

#| How a read of a skill's SKILL.md was seen.
sub seen-in-a-tool-call($tool --> Str) is export { "a $tool call" }

#| How a run of one of a skill's scripts was seen.
sub seen-in-a-command-naming-it($tool --> Str) is export { "a $tool command naming it" }

#| What the count of a skill's reads cannot show.
constant A-FILE-READ-ANOTHER-WAY-IS-NOT-SEEN is export =
    'a file read by a command, or by any means but the tool that reads files, is not seen: '
        ~ 'not observed does not show the skill went unused';

#| What the list of a skill's scripts cannot show.
constant HOW-A-SCRIPT-ENDED-IS-NOT-KNOWN is export =
    'a script is listed when a command naming it was seen; how it ended is not known from that';

# ------------------------------------------------------------ a limit that ended the run

#| The run has spent what the package let it spend.
sub the-spend-reached-its-limit($spent, $limit --> Str) is export {
    sprintf('spend %.2f USD reached the limit of %.2f', $spent, $limit);
}

#| The run has taken the turns the package let it take.
sub the-turns-reached-their-limit($turns, $limit --> Str) is export {
    "$turns turns reached the limit of $limit";
}

#| The receipt's summary of a run its budget ended.
sub the-budget-is-exhausted($which --> Str) is export { 'budget exhausted: ' ~ $which }

#| The receipt's summary of a run its time limit ended.
constant NO-RESULT-WITHIN-THE-TIME-ALLOWED is export = 'no result within the time allowed';

#| Among the receipt's errors then: the limit that ran out.
sub the-timeout-that-ran-out($timeout --> Str) is export { 'timeout: ' ~ $timeout }

# ------------------------------------------------------------ the done conditions

#| On the uncertain list: no check decided any condition.
constant THE-CONDITIONS-ANSWERS-ARE-THE-AGENTS-OWN is export =
    "the done conditions' met and proof answers are the agent's own; 321 did not check them";

#| On the uncertain list: checks decided some conditions and not these.
sub the-answers-for-these-are-the-agents-own(Str $conditions --> Str) is export {
    "the met and proof answers for conditions $conditions are the agent's own; "
        ~ "321 did not check them";
}

#| On the uncertain list: a check the package bound to the work did not run.
sub the-check-was-not-run($name, $why --> Str) is export { "check '$name' was not run: $why" }

#| After an unmet condition whose own check ran and did not pass.
constant WHERE-ITS-CHECK-DID-NOT-PASS is export = ' (its check did not pass)';

#| Why the run is blocked: the conditions not met, the first few by name.
sub done-conditions-not-met($unmet, $wanted, Str $named --> Str) is export {
    "done conditions not met: $unmet of $wanted ($named)";
}

#| Why the run is blocked: checks bound to no condition that did not pass.
sub checks-did-not-pass(Str $checks --> Str) is export { "checks did not pass: $checks" }

#| Told as progress when either blocks the run.
sub so-the-run-is-blocked-not-completed(Str $why --> Str) is export {
    "$why; the run is blocked, not completed";
}

# ------------------------------------------------------------ what the receipt says of the last attempt

#| The proof given for a condition the agent said nothing of.
constant NO-ANSWER-WAS-REPORTED-FOR-THIS-CONDITION is export = 'no answer was reported for this condition';

#| Among the errors: a managed skill's folder is no longer its release.
sub the-skills-folder-changed-during-the-run($skill, Str $problems --> Str) is export {
    "the folder of the skill $skill changed during the run: $problems";
}

#| Among the errors: a resource given to read was changed.
sub a-resource-given-to-read-was-changed($name --> Str) is export {
    "the resource '$name' was given to read and was changed during the run";
}

#| The summary of a run that was stopped and gave none of its own.
sub stopped-and-why($reason --> Str) is export { 'stopped: ' ~ $reason }

#| On the uncertain list: a stop came after something was done outside.
constant AN-EXTERNAL-ACTION-IS-NOT-UNDONE is export =
    'an external action was recorded before the stop; it is not undone';

# ------------------------------------------------------------ what the agent said it needs

#| Why a capability asked for is refused: 321 has none by that name.
constant NOT-A-CAPABILITY-KNOWN-HERE is export = 'it is not a capability 321 knows';

#| Why nothing need be done: the run held it all along.
constant THE-RUN-WAS-GRANTED-IT is export = 'the run was granted it';

#| Why it is refused: the agent's package forbids it.
constant THE-PACKAGE-DENIES-IT is export = 'the package denies it';

#| Why it is refused: the agent's package does not list it.
constant THE-PACKAGE-DOES-NOT-ACCEPT-IT is export = 'the package does not accept it';

#| Why it is refused: it is above this machine's ceiling.
constant LOCAL-POLICY-DOES-NOT-ALLOW-IT is export = 'local policy does not allow it';

#| What a person may do for a capability that can be granted.
sub a-person-may-grant-it-again($capability --> Str) is export {
    "a person may grant it to a run again: --grant $capability";
}

#| Why a skill asked for is refused: its name is not a skill's.
constant NOT-PUBLISHER-SLASH-NAME is export = 'it is not PUBLISHER/NAME';

#| Why nothing need be done: the run had the skill all along.
constant THE-RUN-WAS-GIVEN-IT is export = 'the run was given it';

#| What a person may do for a skill that can be given.
sub a-person-may-give-it-again($skill --> Str) is export {
    "a person may give it to a run again: --skill $skill; it is checked against that run's grants then";
}
