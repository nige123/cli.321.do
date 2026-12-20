# Copyright Nige Ltd. Author: Nigel Hamilton.
# What an orchestration says, in its own words: why a plan is refused, the
# notes its host keeps as the units go, what a unit's agent is told of the
# work before it, and what the receipt says was established and was not.
# The sentences live here, apart from the logic that chooses them, so they
# can be read and rewritten as writing: lib/Do321/Orchestrate.rakumod
# decides which one is said, and when.  A sentence with something in it is
# a sub named for the moment it is said; a sentence that never changes is a
# constant.
#
# The words for a unit's standing ('waiting', 'done') and for how the whole
# ended ('completed', 'denied') are read by programs, and stay beside the
# logic.
unit module Do321::Orchestrate::Words;

# ------------------------------------------------------------ an orchestration named by a person

#| Nothing under the home has that id, or ends with it.
sub no-orchestration-is-called(Str $name --> Str) is export {
    "no orchestration is called '$name'; 321 orchestration lists them";
}

#| The ending a person gave fits more than one.
sub names-several-orchestrations(Str $name, $how-many --> Str) is export {
    "'$name' names {$how-many} orchestrations; give more of it";
}

# ------------------------------------------------------------ why a plan cannot be run as proposed

#| The agent that delegates proposed nothing.
constant THE-PLAN-HAS-NO-UNITS is export = 'the plan has no units';

#| The plan proposes more units than its agent may.
sub the-plan-has-too-many-units($units, $it-may-have --> Str) is export {
    "the plan has {$units} units, and may have {$it-may-have}";
}

#| A unit's id is empty, long, or has more than letters, digits, '_' and '-' in it.
sub a-units-id-is-no-short-name(Str $id --> Str) is export { "a unit's id '$id' is not a short name" }

#| Two units of one plan share an id.
sub two-units-are-called(Str $id --> Str) is export { "two units are called '$id'" }

#| Followed round, the units' waiting comes back to where it began.
constant THE-UNITS-WAIT-IN-A-CIRCLE is export = 'the units wait for each other in a circle';

#| A unit's request is empty.
sub the-unit-says-nothing-to-do(Str $id --> Str) is export { "'$id' says nothing to do" }

#| A unit waits for one the plan does not have.
sub waits-for-one-not-in-the-plan(Str $id, $other --> Str) is export {
    "'$id' waits for '$other', which is not in the plan";
}

#| A unit names itself among those it waits for.
sub the-unit-waits-for-itself(Str $id --> Str) is export { "'$id' waits for itself" }

#| A unit reviews one the plan does not have.
sub reviews-one-not-in-the-plan(Str $id, $other --> Str) is export {
    "'$id' reviews '$other', which is not in the plan";
}

#| A unit is its own review.
sub the-unit-reviews-itself(Str $id --> Str) is export { "'$id' reviews itself" }

#| A unit is for an agent the package did not put on the team.
sub is-for-one-not-on-the-team(Str $id, Str $agent --> Str) is export {
    "'$id' is for '$agent', who is not on the team";
}

#| A unit's agent needs capabilities that the run may not hand on.
sub its-agent-needs-what-may-not-be-handed-on(Str $id, Str $agent, @needs --> Str) is export {
    "'$id' is for $agent, who needs {@needs.join(', ')}, which may not be handed on";
}

# ------------------------------------------------------------ starting one

#| An orchestration was asked for with no objective and no package.
constant SAY-WHAT-SHOULD-BE-DONE is export = 'say what should be done';

#| --step names something that cannot be found: the reason is the resolver's.
sub the-step-cannot-be-worked-on(Str $step, $why --> Str) is export { "--step $step: $why" }

#| --step names an operation or a report, say, and not a step.
sub it-is-not-a-step(Str $step, $address, $kind --> Str) is export {
    "--step $step: $address is a $kind, not a step";
}

#| The home is on nfs, smb or fuse, where the renames an orchestration's files rely on are not to be trusted.
sub orchestrations-need-a-local-filesystem($root, $filesystem --> Str) is export {
    "{$root} is on $filesystem, and orchestrations need a local filesystem; "
        ~ "set DO_321_HOME to a local directory";
}

#| The record is written, and the host that would carry it out did not start.
sub the-orchestrations-host-did-not-start($why --> Str) is export {
    "the orchestration's host did not start: $why";
}

#| The host is started in a session of its own, and there is no setsid to make one.
constant THERE-IS-NO-SETSID is export = 'setsid is not installed';

#| setsid is there and could not be run.
sub setsid-could-not-be-run($why --> Str) is export { "could not run setsid: $why" }

#| setsid ran and did not start the host.
sub setsid-did-not-start-the-host($code --> Str) is export { "setsid exited $code" }

# ------------------------------------------------------------ stopping, and starting again

#| The reason kept with a stop when the person who asked gave none.
constant AN-ORCHESTRATION-STOPPED-BY-A-PERSON is export = 'stopped by a person';

#| A stop was asked of an orchestration that has its receipt already.
sub the-orchestration-has-already-ended($status --> Str) is export { "it has already ended: $status" }

#| Why an orchestration is not started again: it is over.
constant THE-ORCHESTRATION-HAS-ENDED is export = 'it has ended';

#| Why an orchestration is not started again: its host never died.
constant THE-ORCHESTRATIONS-HOST-IS-RUNNING is export = 'its host is running';

# ------------------------------------------------------------ the plan, as its host goes

#| The run that would make the plan was refused or could not be launched.
sub the-plan-could-not-be-asked-for($why --> Str) is export { "the plan could not be asked for: $why" }

#| The run making the plan died without a receipt.
constant THE-PLAN-WAS-NEVER-MADE is export = 'the plan was never made: its run was lost';

#| The reason given to the run making the plan when a person stops the whole.
constant THE-ORCHESTRATION-WAS-STOPPED is export = 'the orchestration was stopped';

#| The plan's run ended without completing, and left no words of its own for why.
constant THE-PLAN-WAS-NOT-MADE is export = 'the plan was not made';

#| The plan asks for more than may be handed on: every reason, in one line.
sub the-plan-was-refused(@why --> Str) is export {
    'the plan was refused before anything started: ' ~ @why.join('; ');
}

# ------------------------------------------------------------ the units as steps of an operation

#| The title of the step made for one unit: whose it is, and what it is asked.
sub a-unit-as-a-step($id, $agent, Str $request --> Str) is export { "$id for $agent: $request" }

#| A note: a step could not be made for a unit, so the units after it have none.
sub the-units-could-not-be-made-steps($step, $why --> Str) is export {
    "the units could not be made steps of {$step}: $why";
}

#| A note: every unit now has a step of its own on the operation.
sub each-unit-is-a-step($step, Str $unit-steps --> Str) is export {
    "each unit is a step of {$step}'s operation: $unit-steps";
}

# ------------------------------------------------------------ the notes, as the units go

#| A note: a unit's run was launched.
sub the-unit-started($id, $agent --> Str) is export { "{$id} started ({$agent})" }

#| A note: a unit's run was refused or could not be launched.
sub the-unit-could-not-start($id, $why --> Str) is export { "{$id} could not start: $why" }

#| A note: a unit's run completed, or found nothing to change.
sub the-unit-is-done($id, $agent, Str $it-said --> Str) is export { "{$id} done ({$agent}): {$it-said}" }

#| A note: a unit's run failed, and there is a try left.
sub the-unit-is-tried-again($id, Str $it-said --> Str) is export {
    "{$id} failed and is tried again: {$it-said}";
}

#| A note: a unit's run ended some other way, and that is its answer.
sub the-unit-ended($id, $how, Str $it-said --> Str) is export { "{$id} ended {$how}: {$it-said}" }

#| Why a unit is skipped: one it waited for failed, was skipped or never started.
sub what-it-waited-for-did-not-get-done($unit --> Str) is export { "'$unit' did not get done" }

# ------------------------------------------------------------ why the work stops

#| The package's timeout has passed since the orchestration began.
constant THE-TIME-ALLOWED-RAN-OUT is export = 'the time allowed ran out';

#| The runs have reported spending all the package allowed.
sub the-budget-is-spent($max-usd --> Str) is export { "the budget of \${$max-usd} is spent" }

#| The reason given to each unit still running when the whole is stopping.
sub the-orchestration-is-stopping($why --> Str) is export { "the orchestration: $why" }

# ------------------------------------------------------------ what a unit's agent is told

#| Added to a unit's request when it follows others and each is a step:
#| their reports are in its dossier already.
sub it-follows-work-it-already-knows(Str $units --> Str) is export {
    "\n\nThis follows other agents' work ({$units}): what each left is among what you "
        ~ "already know, as its report. Check what matters; do not take it on trust.";
}

#| Added to a unit's request when it follows others and there are no
#| steps: what each reported comes next, a line a unit.
constant IT-FOLLOWS-WORK-REPORTED-HERE is export =
    "\n\nThis follows other agents' work. What each reported, in its own words "
        ~ "(check what matters; do not take it on trust):";

#| One of those lines: a unit before this one, whose it was and what it said.
sub what-a-unit-before-it-reported($id, $agent, Str $it-said --> Str) is export {
    "\n- $id, by {$agent}: {$it-said}";
}

#| In that line's place of a summary, where the unit left none.
constant IT-LEFT-NO-SUMMARY is export = 'no summary';

#| Ends such a line where the unit's receipt names files it changed.
sub the-files-it-changed(Str $files --> Str) is export { " Files changed: {$files}." }

#| What a unit that reviews another is told of its part.
sub you-are-the-review-of($unit --> Str) is export {
    "\n\nYou are the independent review of '$unit'. Judge the work itself, not its report of it; "
        ~ "say what is wrong and what you could not check.";
}

# ------------------------------------------------------------ the receipt

#| The receipt's summary where nothing else explains the end: how far it got.
sub how-many-units-are-done($done, $units --> Str) is export {
    "{$done} of {$units} unit{$units == 1 ?? '' !! 's'} done";
}

#| Established: a unit is done, on the word of its own run's receipt.
sub completed-by-its-own-receipt($id, $agent --> Str) is export {
    "'{$id}' ({$agent}) completed, by its own receipt";
}

#| Added to that where 321 ran checks on the unit's work and all passed.
constant AND-EVERY-CHECK-ON-IT-PASSED is export = ', and every check 321 ran on it passed';

#| Not established: a unit is done and no check of 321's said so.
sub whether-it-did-what-it-was-asked($id --> Str) is export {
    "whether '{$id}' did what it was asked: its done conditions are the agent's word, "
        ~ "and no check of 321's decided them";
}

#| Not established: what the runs cost, where some harness reported nothing.
sub what-some-runs-cost($unreported, $runs --> Str) is export {
    "what $unreported of $runs runs cost: their harness did not report it, "
        ~ "so the budget held only what was reported";
}

#| Not established: several units completed, and nobody judged them together.
constant WHETHER-THE-UNITS-WORK-FITS-TOGETHER is export =
    'that the units\' work fits together: each was judged alone';

# ------------------------------------------------------------ the report left on a step

#| The headline of the report an orchestration leaves on the step it worked on.
sub the-orchestration-came-to($status, $summary --> Str) is export { "orchestration $status: $summary" }
