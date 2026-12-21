# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Tool;

# What 321 says under the key 'tool.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== tool ====================

    # ---- an approval that does not hold

    # There is nothing to execute.
    'tool.there-is-no-proposal' =>
        'no proposal',

    # The package carries no approval.
    'tool.no-approval-is-attached' =>
        'no approval is attached',

    # Only a planned proposal is executed: this one is blocked, or already done.
    'tool.the-proposal-is-not-planned' =>
        'the proposal is {status}, not planned',

    # The proposal was changed after its digest was taken.
    'tool.the-proposal-does-not-match-its-digest' =>
        'the proposal does not match its own digest',

    # The approval is a yes to some other action.
    'tool.the-approval-is-not-for-deploy' =>
        'the approval is for "{action}", not deploy',

    # The approval is a yes to deploying somewhere else.
    'tool.the-approval-targets-another' =>
        'the approval targets "{approved}", the proposal "{proposed}"',

    # The approval's own parameters were changed after their hash was taken.
    'tool.the-params-do-not-match-their-hash' =>
        'paramsHash does not match the approved params',

    # What was approved is not what this proposal would do, and how to put that right.
    'tool.the-approved-parameters-are-not-these' =>
        'the approved parameters are not this proposal\'s: a changed service, target, revision or'
            ~ ' manifest needs a new proposal and a renewed approval',

    # The service's manifest moved between the plan and now.
    'tool.the-manifest-has-changed' =>
        'the manifest has changed since the plan was observed; plan again',

    # Something else was deployed between the plan and now.
    'tool.the-deployed-revision-has-changed' =>
        'the deployed revision has changed since the plan was observed; plan again',

    # The revision that was approved cannot be found any more.
    'tool.the-approved-revision-is-gone' =>
        'the approved revision is no longer reachable',

    # What the recording executor answers: it keeps the call and deploys nothing.
    'tool.recorded-and-nothing-deployed' =>
        'recorded by the recording executor; nothing was deployed',

    # ---- a call to dp that is refused

    # A procedure step passed a parameter dp is never given.
    'tool.dp-takes-no-such-parameter' =>
        'dp: unsupported parameter "{name}"',

    # The service is not written group.name.
    'tool.dp-wants-a-service-name' =>
        'dp: service "{service}" is not a group.name service name',

    # The target is not the name of one.
    'tool.dp-wants-a-target-name' =>
        'dp: target "{target}" is not a target name',

    # The revision is not a commit sha.
    'tool.dp-wants-a-commit-sha' =>
        'dp: revision "{revision}" is not a commit sha',

    # A status was asked for at a revision.
    'tool.dp-status-takes-no-revision' =>
        'dp: status takes no revision',

    # The step names an operation dp does not offer.
    'tool.dp-has-no-such-operation' =>
        'dp: unsupported operation "{op}"',

    # No engine is bound on this machine, and how one is.
    'tool.dp-is-not-configured' =>
        'dp: not configured (set DP_BIN to the engine\'s explicit entry point)',

    # The engine's entry point could not be started.
    'tool.dp-did-not-start' =>
        'dp: process did not start: {why}',

    # The engine was still running when its time ran out; its stderr follows on the next line.
    'tool.dp-gave-no-answer-within' =>
        'dp: no answer within {time}',

    # ---- a status, in a line

    # A status that names no service.
    'tool.no-services-matched' =>
        'no services matched',

    # A service whose process is up and whose port does not answer.
    'tool.up-but-its-port-does-not-answer' =>
        'up (pid {pid}) but port {port} does not answer',

    # A service whose process is up, with nothing yet known of its port.
    'tool.up-and-not-yet-answering' =>
        'up (pid {pid}), not yet answering',

    # A service with no process, and what ubic says of it.
    'tool.the-service-is-not-running' =>
        'not running ({ubic})',

    # ---- a plan, in a line

    # A plan the engine would not make, with the question it asks.
    'tool.the-plan-is-blocked' =>
        'plan blocked: {question}',

    # What a plan would deploy, where, at which revision, and how many checks it left unrun.
    'tool.what-is-planned' =>
        'planned: deploy {service} to {target} at {revision}; {unperformed} check(s) not run',

    # ---- an approved deployment, performed

    # The approved target is not one this machine may deploy to.
    'tool.execution-is-not-enabled-on' =>
        'execution on target "{target}" is not enabled here (DP_EXECUTE lists: {allowed})',

    # The approved proposal's service or target is not a name the engine can be given.
    'tool.the-proposal-names-an-invalid-target' =>
        'the approved proposal names an invalid service or target',

    # Execution is enabled and no engine is bound to do it.
    'tool.no-engine-is-configured' =>
        'no engine executable is configured',

    # The engine's go could not be started, with the end of what it printed.
    'tool.engine-go-did-not-start' =>
        'engine go did not start: {tail}',

    # The engine's go was still running when its time ran out.
    'tool.engine-go-did-not-finish-within' =>
        'engine go did not finish within {time}: {tail}',

    # The engine's go ended with an exit code that says it failed.
    'tool.engine-go-failed' =>
        'engine go failed: exit {code}: {tail}',

    # The engine's go exited 0 and its own words say the deploy did not succeed.
    'tool.engine-go-did-not-succeed' =>
        'engine go did not succeed: {tail}',

    # The engine's go ran and succeeded: what it deployed, and what it said.
    'tool.engine-go-completed' =>
        'engine go {service} {target} completed: {said}',

    # ---- a status, in a line

    # Every service a status names, each with its state.
    'tool.the-services-in-a-line' =>
        '{count} service(s): {services}',

    # A service whose process is up and whose port answers.
    'tool.the-service-is-running' =>
        'running',

    # The same, with the process it runs as.
    'tool.the-service-is-running.pid' =>
        'running (pid {pid})',
;

#| The English catalogue of the part 'tool': each key, and its words.
sub tool-in-english(--> Hash) is export { %in-english }
