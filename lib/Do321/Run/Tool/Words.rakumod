# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a bound tool says, in its own words: why an approval does not
# authorise a deployment, why a call to dp is refused, what a status or a
# plan comes to in a line, and what the engine did when it was asked to
# deploy.  The sentences live here, apart from the logic that chooses them,
# so they can be read and rewritten as writing: lib/Do321/Run/Tool.rakumod
# decides which is said, and when.  A sentence with something in it is a
# sub named for the moment it is said; a sentence that never changes is a
# constant.
#
# Most of these are the message of a refusal: they reach a person on the
# receipt of the run whose procedure made the call.
unit module Do321::Run::Tool::Words;

# ------------------------------------------------------------ an approval that does not hold

#| There is nothing to execute.
constant THERE-IS-NO-PROPOSAL is export = 'no proposal';

#| The package carries no approval.
constant NO-APPROVAL-IS-ATTACHED is export = 'no approval is attached';

#| Only a planned proposal is executed: this one is blocked, or already done.
sub the-proposal-is-not-planned($status --> Str) is export { "the proposal is $status, not planned" }

#| The proposal was changed after its digest was taken.
constant THE-PROPOSAL-DOES-NOT-MATCH-ITS-DIGEST is export = 'the proposal does not match its own digest';

#| The approval is a yes to some other action.
sub the-approval-is-not-for-deploy($action --> Str) is export { "the approval is for \"$action\", not deploy" }

#| The approval is a yes to deploying somewhere else.
sub the-approval-targets-another($approved, Str $proposed --> Str) is export {
    "the approval targets \"$approved\", the proposal \"$proposed\"";
}

#| The approval's own parameters were changed after their hash was taken.
constant THE-PARAMS-DO-NOT-MATCH-THEIR-HASH is export = 'paramsHash does not match the approved params';

#| What was approved is not what this proposal would do, and how to put that right.
constant THE-APPROVED-PARAMETERS-ARE-NOT-THESE is export =
    'the approved parameters are not this proposal\'s: a changed service, target, revision or manifest '
        ~ 'needs a new proposal and a renewed approval';

#| The service's manifest moved between the plan and now.
constant THE-MANIFEST-HAS-CHANGED is export = 'the manifest has changed since the plan was observed; plan again';

#| Something else was deployed between the plan and now.
constant THE-DEPLOYED-REVISION-HAS-CHANGED is export =
    'the deployed revision has changed since the plan was observed; plan again';

#| The revision that was approved cannot be found any more.
constant THE-APPROVED-REVISION-IS-GONE is export = 'the approved revision is no longer reachable';

#| What the recording executor answers: it keeps the call and deploys nothing.
constant RECORDED-AND-NOTHING-DEPLOYED is export = 'recorded by the recording executor; nothing was deployed';

# ------------------------------------------------------------ a call to dp that is refused

#| A procedure step passed a parameter dp is never given.
sub dp-takes-no-such-parameter($name --> Str) is export { "dp: unsupported parameter \"$name\"" }

#| The service is not written group.name.
sub dp-wants-a-service-name($service --> Str) is export {
    "dp: service \"$service\" is not a group.name service name";
}

#| The target is not the name of one.
sub dp-wants-a-target-name($target --> Str) is export { "dp: target \"$target\" is not a target name" }

#| The revision is not a commit sha.
sub dp-wants-a-commit-sha($revision --> Str) is export { "dp: revision \"$revision\" is not a commit sha" }

#| A status was asked for at a revision.
constant DP-STATUS-TAKES-NO-REVISION is export = 'dp: status takes no revision';

#| The step names an operation dp does not offer.
sub dp-has-no-such-operation($op --> Str) is export { "dp: unsupported operation \"$op\"" }

#| No engine is bound on this machine, and how one is.
constant DP-IS-NOT-CONFIGURED is export = 'dp: not configured (set DP_BIN to the engine\'s explicit entry point)';

#| The engine's entry point could not be started.
sub dp-did-not-start($why --> Str) is export { "dp: process did not start: $why" }

#| The engine was still running when its time ran out; its stderr follows on the next line.
sub dp-gave-no-answer-within(Str $time --> Str) is export { "dp: no answer within $time" }

# ------------------------------------------------------------ a status, in a line

#| A status that names no service.
constant NO-SERVICES-MATCHED is export = 'no services matched';

#| Every service a status names, each with its state.
sub the-services-in-a-line(@services --> Str) is export {
    "{@services.elems} service(s): {@services.join('; ')}";
}

#| A service whose process is up and whose port answers.
sub the-service-is-running($pid --> Str) is export { $pid ?? "running (pid $pid)" !! 'running' }

#| A service whose process is up and whose port does not answer.
sub up-but-its-port-does-not-answer($pid, $port --> Str) is export {
    "up (pid $pid) but port $port does not answer";
}

#| A service whose process is up, with nothing yet known of its port.
sub up-and-not-yet-answering($pid --> Str) is export { "up (pid $pid), not yet answering" }

#| A service with no process, and what ubic says of it.
sub the-service-is-not-running(Str $ubic --> Str) is export { "not running ($ubic)" }

# ------------------------------------------------------------ a plan, in a line

#| A plan the engine would not make, with the question it asks.
sub the-plan-is-blocked(Str $question --> Str) is export { "plan blocked: $question" }

#| What a plan would deploy, where, at which revision, and how many checks it left unrun.
sub what-is-planned(Str $service, Str $target, Str $revision, Int $unperformed --> Str) is export {
    "planned: deploy $service to $target at $revision; $unperformed check(s) not run";
}

# ------------------------------------------------------------ an approved deployment, performed

#| The approved target is not one this machine may deploy to.
sub execution-is-not-enabled-on($target, @allowed --> Str) is export {
    "execution on target \"$target\" is not enabled here "
        ~ "(DP_EXECUTE lists: {@allowed.join(', ')})";
}

#| The approved proposal's service or target is not a name the engine can be given.
constant THE-PROPOSAL-NAMES-AN-INVALID-TARGET is export = 'the approved proposal names an invalid service or target';

#| Execution is enabled and no engine is bound to do it.
constant NO-ENGINE-IS-CONFIGURED is export = 'no engine executable is configured';

#| The engine's go could not be started, with the end of what it printed.
sub engine-go-did-not-start(Str $tail --> Str) is export { "engine go did not start: $tail" }

#| The engine's go was still running when its time ran out.
sub engine-go-did-not-finish-within(Str $time, Str $tail --> Str) is export {
    "engine go did not finish within $time: $tail";
}

#| The engine's go ended with an exit code that says it failed.
sub engine-go-failed($code, Str $tail --> Str) is export { "engine go failed: exit $code: $tail" }

#| The engine's go exited 0 and its own words say the deploy did not succeed.
sub engine-go-did-not-succeed(Str $tail --> Str) is export { "engine go did not succeed: $tail" }

#| The engine's go ran and succeeded: what it deployed, and what it said.
sub engine-go-completed($service, $target, Str $said --> Str) is export {
    "engine go $service $target completed: $said";
}
