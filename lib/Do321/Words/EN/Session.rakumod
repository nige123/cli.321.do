# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Session;

# What 321 says under the key 'session.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== session ====================

    # ---- a package refused before it starts

    # The package does not validate; the details are the validator's own.
    'session.the-work-package-is-invalid' =>
        'the work package is invalid',

    # The package's time to start has passed.
    'session.the-work-package-has-expired' =>
        'the work package has expired',

    # The package asks for one agent and another was loaded.
    'session.the-package-names-a-different-agent' =>
        'the work package names a different agent',

    # The package pins a version of the agent, and the one loaded is another.
    'session.the-pinned-version-does-not-match' =>
        'the pinned agent version does not match',

    # The package pins a digest of the agent, and the one loaded has another.
    'session.the-pinned-digest-does-not-match' =>
        'the pinned agent digest does not match',

    # The detail under any of those three: what was asked for, and what is here.
    'session.the-package-wants-and-what-was-loaded' =>
        'package wants {wanted}, loaded {loaded}',

    # The package is placed where its agent's own package does not let it run.
    'session.the-placement-is-not-allowed' =>
        'the package\'s placement is not allowed by the agent package',

    # The detail under that: where it was placed, and where the agent may run.
    'session.the-placement-and-what-the-agent-allows' =>
        'placement {placement}, agent allows {allowed}',

    # The package asks 321 to make and own the workspace.
    'session.runtime-owned-workspaces-are-not-supported' =>
        'runtime-owned workspaces are not supported in this release',

    # ---- a receipt that cannot be continued, or followed

    # The receipt to go on from belongs to another package.
    'session.the-continued-receipt-is-for-another-package' =>
        'the continued receipt is for a different package',

    # The detail under that: the package the receipt names, and this one.
    'session.the-receipts-package-and-this-one' =>
        'receipt {receipts}, package {this}',

    # The receipt to go on from was made of a package document that has since changed.
    'session.the-continued-receipt-saw-another-document' =>
        'the continued receipt saw a different package document',

    # The detail under that: the document's digest then, and now.
    'session.the-digest-then-and-now' =>
        'receipt {then}, now {now}',

    # The receipt to go on from was made by another build of the agent.
    'session.the-continued-receipt-ran-another-agent' =>
        'the continued receipt ran a different agent package',

    # The detail under that, and under the same refusal of a followed receipt.
    'session.the-agent-it-ran-and-the-one-loaded' =>
        'receipt {ran}, loaded {loaded}',

    # The receipt to go on from has been altered since it was sealed.
    'session.the-continued-receipt-does-not-match-its-digest' =>
        'the continued receipt does not match its own digest',

    # The receipt to go on from is of a run that failed or was denied.
    'session.only-some-runs-can-be-continued' =>
        'only a blocked, stopped or completed run can be continued',

    # The detail under that: how the earlier run ended.
    'session.the-previous-status-was' =>
        'previous status {status}',

    # The receipt a follow-up comes after has been altered since it was sealed.
    'session.the-followed-receipt-does-not-match-its-digest' =>
        'the followed receipt does not match its own digest',

    # The receipt a follow-up comes after was made by another build of the agent.
    'session.the-followed-receipt-ran-another-agent' =>
        'the followed receipt ran a different agent package',

    # ---- the agent's own IZ4

    # Why the agent's own IZ4 was not read, where no controller of this run reads one.
    'session.no-iz4-controller-drives-this-run' =>
        'no iz4 controller drives this run',

    # Why it was not read, where iz4 gave no reason of its own.
    'session.iz4-read-another-file' =>
        'iz4 read another file',

    # On the receipt's uncertain list: the agent's promises are not named, and why.
    'session.the-agents-own-iz4-was-not-read' =>
        'the agent\'s own IZ4 was not read, so its promises are not named: {why}',

    # ---- grants the run cannot work within

    # The agent requires a capability the caller, policy or the package withholds.
    'session.required-capabilities-are-not-granted' =>
        'the package requires capabilities that are not granted',

    # The detail under that: which.
    'session.the-capabilities-missing' =>
        'missing: {capabilities}',

    # The run may fetch from the network and its network limit is closed.
    'session.net-fetch-needs-an-open-network' =>
        'net.fetch is granted but the network limit is not open',

    # The run may act on pages it may not open.
    'session.browser-act-needs-browser-read' =>
        'browser.act is granted without browser.read: a run cannot act on a page it may not open or read',

    # The run may have a browser and its network limit is closed.
    'session.a-browser-needs-an-open-network' =>
        'browser.read is granted but the network limit is not open: a browser reaches the web',

    # The run may have a browser and policy holds every run to its workspace.
    'session.a-browser-reaches-beyond-the-workspace' =>
        'browser.read is granted but policy holds runs to their workspace: a browser reaches beyond it',

    # The run may have a browser and policy says no run keeps anything.
    'session.a-browser-keeps-what-it-visits' =>
        'browser.read is granted but policy says nothing of the work is kept: a browser keeps what it visits',

    # ---- an operation put to the package's approval

    # The operation needs an approval and the package carries none.
    'session.no-approval-on-the-package' =>
        'no approval on the package',

    # The approval's params are not the ones its hash was taken of.
    'session.the-params-hash-does-not-match' =>
        'paramsHash does not match the approved params',

    # The operation is not the one that was approved.
    'session.the-operation-is-not-the-one-approved' =>
        'operation {action} on "{target}" does not match the approved {approved-action} on "{approved-target}"',

    # The operation is exactly the one approved: under which approval.
    'session.the-operation-matches-the-approval' =>
        'operation matches approval {approval-ref}',

    # The error an operation is refused with, from the detail of its check.
    'session.the-approval-does-not-hold' =>
        'approval: {detail}',

    # ---- a controller that governs the workspace

    # A controller governs the workspace and could not be applied: why.
    'session.the-controller-is-present-but-not-applied' =>
        '{label} present at {subject}; not applied: {why}',

    # The gap that leaves: the controller's own program could not be driven.
    'session.it-is-not-driven' =>
        'not driven: {why}',

    # The gap that leaves: its context for the prompt could not be had.
    'session.its-context-could-not-be-read' =>
        'its context could not be read: {why}',

    # How the context control operates: 321 puts it there itself.
    'session.in-the-prompt' =>
        'in the prompt',

    # The check recorded once the context is there.
    'session.the-context-is-in-the-prompt' =>
        'the context is in the prompt',

    # The gap where the harness has no such interception point.
    'session.the-control-is-not-available-in' =>
        '{control} is not available in {harness}',

    # How a control operates where the project already has it wired.
    'session.installed-in-the-project' =>
        'installed in the project ({strength})',

    # How a control operates where 321 registers it for this run alone.
    'session.registered-for-this-run' =>
        'registered for this run ({strength})',

    # The gap where a control could not be registered for the run; why follows.
    'session.the-control-could-not-be-registered' =>
        '{control} could not be registered for this run',

    # Why it could not: 321 was started in a way it cannot call back.
    'session.the-runtime-could-not-name-its-command' =>
        ' (the runtime could not name its own command)',

    # Why it could not: the harness takes hooks only from the project.
    'session.the-harness-takes-no-hooks-for-one-run' =>
        ' ({harness} takes no hooks for a single run)',

    # How the end-of-run check operates where the harness has no hook for it.
    'session.by-the-runtime-at-the-end-of-the-run' =>
        'by the runtime, at the end of the run',

    # ---- what the hooks reported

    # The gap where a hook fired and its controller gave it no answer.
    'session.a-hook-could-not-ask' =>
        'a hook could not ask {controller}: {why}',

    # The human decision recorded when a hook refused an action for a person to decide.
    'session.a-person-was-required-during-the-work' =>
        'required during the work: an action was refused until a person decides',

    # In the run's history: what governs the work changed between attempts.
    'session.what-governs-changed-and-was-re-read' =>
        '{label} {subject} changed; re-read, {digest}',

    # Told as progress when that happens.
    'session.the-policy-changed-during-the-run' =>
        '{label} policy: what governs the work changed during the run; its context was re-read',

    # ---- the finished work, put to a controller

    # On the uncertain list: the controller's check of the finished work could not run.
    'session.the-finished-work-was-not-checked-by' =>
        '{label}: the finished work was not checked: {why}',

    # The gap that leaves.
    'session.the-finished-work-was-not-checked' =>
        'the finished work was not checked: {why}',

    # What the run is blocked on then: nothing was found wrong, and nothing was checked.
    'session.enforcement-could-not-be-performed' =>
        '{label} enforcement could not be performed: the finished work was not checked ({why}). Nothing'
            ~ ' here says the work is wrong; a person should look before it is taken as done.',

    # Told as progress then.
    'session.the-policy-could-not-check-the-work' =>
        '{label} policy: the finished work could not be checked; the run is blocked, not completed',

    # The human decision recorded when the work needs a person's agreement.
    'session.a-person-must-agree-and-none-has' =>
        'required: a person must agree to this change, and none has; the runtime never agrees for them',

    # Told as progress when the work needs a person's agreement.
    'session.the-policy-waits-for-a-person' =>
        '{label} policy: this work changes what the project commits to; the run is blocked until a person'
            ~ ' decides',

    # Told as progress when the controller did not pass the finished work.
    'session.the-policy-did-not-pass-the-work' =>
        '{label} policy: the finished work did not pass; the run is blocked, not completed',

    # The human decision recorded when the controller asked for none.
    'session.no-human-decision-was-needed' =>
        'none was needed',

    # The gap where hooks were wired and some could not reach their controller.
    'session.some-hooks-could-not-ask-so-it-is-not-guarded' =>
        'interception was wired, but {unanswered} hook call(s) could not ask {controller}; those actions'
            ~ ' were stopped, and the run is not counted as guarded',

    # The gap where hooks were wired and none said it had fired.
    'session.no-hook-reported-so-it-is-not-guarded' =>
        'interception was wired, but no hook reported back, so it is not counted as guarded',

    # ---- a skill seen in use

    # How a read of a skill's SKILL.md was seen.
    'session.seen-in-a-tool-call' =>
        'a {tool} call',

    # How a run of one of a skill's scripts was seen.
    'session.seen-in-a-command-naming-it' =>
        'a {tool} command naming it',

    # What the count of a skill's reads cannot show.
    'session.a-file-read-another-way-is-not-seen' =>
        'a file read by a command, or by any means but the tool that reads files, is not seen: not'
            ~ ' observed does not show the skill went unused',

    # What the list of a skill's scripts cannot show.
    'session.how-a-script-ended-is-not-known' =>
        'a script is listed when a command naming it was seen; how it ended is not known from that',

    # ---- a limit that ended the run

    # The run has taken the turns the package let it take.
    'session.the-turns-reached-their-limit' =>
        '{turns} turns reached the limit of {limit}',

    # The receipt's summary of a run its budget ended.
    'session.the-budget-is-exhausted' =>
        'budget exhausted: {which}',

    # The receipt's summary of a run its time limit ended.
    'session.no-result-within-the-time-allowed' =>
        'no result within the time allowed',

    # Among the receipt's errors then: the limit that ran out.
    'session.the-timeout-that-ran-out' =>
        'timeout: {timeout}',

    # ---- the done conditions

    # On the uncertain list: no check decided any condition.
    'session.the-conditions-answers-are-the-agents-own' =>
        'the done conditions\' met and proof answers are the agent\'s own; 321 did not check them',

    # On the uncertain list: checks decided some conditions and not these.
    'session.the-answers-for-these-are-the-agents-own' =>
        'the met and proof answers for conditions {conditions} are the agent\'s own; 321 did not check them',

    # On the uncertain list: a check the package bound to the work did not run.
    'session.the-check-was-not-run' =>
        'check \'{name}\' was not run: {why}',

    # After an unmet condition whose own check ran and did not pass.
    'session.where-its-check-did-not-pass' =>
        ' (its check did not pass)',

    # Why the run is blocked: the conditions not met, the first few by name.
    'session.done-conditions-not-met' =>
        'done conditions not met: {unmet} of {wanted} ({named})',

    # Why the run is blocked: checks bound to no condition that did not pass.
    'session.checks-did-not-pass' =>
        'checks did not pass: {checks}',

    # Told as progress when either blocks the run.
    'session.so-the-run-is-blocked-not-completed' =>
        '{why}; the run is blocked, not completed',

    # ---- what the receipt says of the last attempt

    # The proof given for a condition the agent said nothing of.
    'session.no-answer-was-reported-for-this-condition' =>
        'no answer was reported for this condition',

    # Among the errors: a managed skill's folder is no longer its release.
    'session.the-skills-folder-changed-during-the-run' =>
        'the folder of the skill {skill} changed during the run: {problems}',

    # Among the errors: a resource given to read was changed.
    'session.a-resource-given-to-read-was-changed' =>
        'the resource \'{name}\' was given to read and was changed during the run',

    # The summary of a run that was stopped and gave none of its own.
    'session.stopped-and-why' =>
        'stopped: {reason}',

    # On the uncertain list: a stop came after something was done outside.
    'session.an-external-action-is-not-undone' =>
        'an external action was recorded before the stop; it is not undone',

    # ---- what the agent said it needs

    # Why a capability asked for is refused: 321 has none by that name.
    'session.not-a-capability-known-here' =>
        'it is not a capability 321 knows',

    # Why nothing need be done: the run held it all along.
    'session.the-run-was-granted-it' =>
        'the run was granted it',

    # Why it is refused: the agent's package forbids it.
    'session.the-package-denies-it' =>
        'the package denies it',

    # Why it is refused: the agent's package does not list it.
    'session.the-package-does-not-accept-it' =>
        'the package does not accept it',

    # Why it is refused: it is above this machine's ceiling.
    'session.local-policy-does-not-allow-it' =>
        'local policy does not allow it',

    # What a person may do for a capability that can be granted.
    'session.a-person-may-grant-it-again' =>
        'a person may grant it to a run again: --grant {capability}',

    # Why a skill asked for is refused: its name is not a skill's.
    'session.not-publisher-slash-name' =>
        'it is not PUBLISHER/NAME',

    # Why nothing need be done: the run had the skill all along.
    'session.the-run-was-given-it' =>
        'the run was given it',

    # What a person may do for a skill that can be given.
    'session.a-person-may-give-it-again' =>
        'a person may give it to a run again: --skill {skill}; it is checked against that run\'s grants then',

    # ---- a limit that ended the run

    # The run has spent what the package let it spend.
    'session.the-spend-reached-its-limit' =>
        'spend {spent} USD reached the limit of {limit}',

    # ---- a target the package set for a measure of the work

    # Why a package with a target is refused: it names no workspace to copy.
    'session.target.it-needs-a-workspace' =>
        'a target is worked toward in a copy of a workspace, and the package names no workspace',

    # Why a run that met its target ends blocked: its work could not go into the workspace.
    'session.target.the-best-stays-in-the-copy' =>
        'the target was met, and the work could not be brought into the workspace: {why}. It is in {copy}',

    # The reason a package is refused over its target; the detail under it says which.
    'session.target.the-work-cannot-start' =>
        'the package sets a target 321 cannot work toward here',

    # The detail: the commit the work starts from could not be measured.
    'session.target.the-baseline-cannot-be-measured' =>
        'the commit the work starts from could not be measured: {why}',

    # The detail: it measured further from what the package expected than the package allows.
    'session.target.the-baseline-is-not-as-expected' =>
        'the commit the work starts from measures {measured} and the package expected {expected}, give or take'
            ~ ' {tolerance}%: the two are not measuring the same thing',

    # The summary of a run that needed no attempt, and told as progress.
    'session.target.it-is-already-met' =>
        '{metric} is {measured} as the work stands, which is {line}: there is nothing to do',

    # Told as progress after each attempt is measured.
    'session.target.an-attempt-came-to' =>
        'attempt {attempt}: {came-to}',

    # What an attempt came to where the agent did not say it was done.
    'session.target.the-agent-did-not-finish' =>
        'the agent did not finish ({status}), so nothing was measured',

    # Why there is no measurement: the measuring check did not pass.
    'session.target.the-measurement-did-not-pass' =>
        'the measurement could not be taken: {check} {result} ({why})',

    # Why there is no measurement: the measuring check printed no line that is a number alone.
    'session.target.the-measurement-printed-no-number' =>
        'the measurement could not be taken: {check} printed no number',

    # What an attempt came to: the best so far.
    'session.target.it-is-kept' =>
        '{measured}, and every check passed: kept as the best so far',

    # What an attempt came to: a check failed, so its figure does not count.
    'session.target.it-is-put-aside-for-its-checks' =>
        '{measured}, and a check did not pass ({failed}): put aside',

    # What an attempt came to: it passed, and is no better than what stands.
    'session.target.it-is-no-better' =>
        '{measured}, which is no better than {to-beat}: put aside',

    # In place of a figure, where a candidate could not be measured.
    'session.target.not-measured' =>
        'not measured',

    # The reason on the check named target, where the figure that stands meets the line.
    'session.target.it-meets-the-line' =>
        '{metric} is {measured}, which is {line}',

    # The same, where it does not.
    'session.target.it-does-not-meet-the-line' =>
        '{metric} is {measured}, which is not {line}',

    # Told as progress when the run ends with no candidate kept.
    'session.target.no-candidate-passed' =>
        '{metric}: no attempt bettered {from} and passed every check; the target is {line}',

    # Told as progress when the run ends with the target met.
    'session.target.in-a-line.met' =>
        '{metric}: {from} to {to}, {percent}% better and {line}: the target is met',

    # Told as progress when the run ends with a better candidate that misses the target.
    'session.target.in-a-line.not-met' =>
        '{metric}: {from} to {to}, {percent}% better and not {line}: the target is not met',

;

#| The English catalogue of the part 'session': each key, and its words.
sub session-in-english(--> Hash) is export { %in-english }
