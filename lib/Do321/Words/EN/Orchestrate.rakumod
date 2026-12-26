# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Orchestrate;

# What 321 says under the key 'orchestrate.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== orchestrate ====================

    # ---- an orchestration named by a person

    # Nothing under the home has that id, or ends with it.
    'orchestrate.no-orchestration-is-called' =>
        'no orchestration is called \'{name}\'; 321 orchestration lists them',

    # The ending a person gave fits more than one.
    'orchestrate.names-several-orchestrations' =>
        '\'{name}\' names {how-many} orchestrations; give more of it',

    # ---- why a plan cannot be run as proposed

    # The agent that delegates proposed nothing.
    'orchestrate.the-plan-has-no-units' =>
        'the plan has no units',

    # The plan proposes more units than its agent may.
    'orchestrate.the-plan-has-too-many-units' =>
        'the plan has {units} units, and may have {it-may-have}',

    # A unit's id is empty, long, or has more than letters, digits, '_' and '-' in it.
    'orchestrate.a-units-id-is-no-short-name' =>
        'a unit\'s id \'{id}\' is not a short name',

    # Two units of one plan share an id.
    'orchestrate.two-units-are-called' =>
        'two units are called \'{id}\'',

    # Followed round, the units' waiting comes back to where it began.
    'orchestrate.the-units-wait-in-a-circle' =>
        'the units wait for each other in a circle',

    # A unit's request is empty.
    'orchestrate.the-unit-says-nothing-to-do' =>
        '\'{id}\' says nothing to do',

    # A unit waits for one the plan does not have.
    'orchestrate.waits-for-one-not-in-the-plan' =>
        '\'{id}\' waits for \'{other}\', which is not in the plan',

    # A unit names itself among those it waits for.
    'orchestrate.the-unit-waits-for-itself' =>
        '\'{id}\' waits for itself',

    # A unit reviews one the plan does not have.
    'orchestrate.reviews-one-not-in-the-plan' =>
        '\'{id}\' reviews \'{other}\', which is not in the plan',

    # A unit is its own review.
    'orchestrate.the-unit-reviews-itself' =>
        '\'{id}\' reviews itself',

    # A unit is for an agent the package did not put on the team.
    'orchestrate.is-for-one-not-on-the-team' =>
        '\'{id}\' is for \'{agent}\', who is not on the team',

    # A unit's agent needs capabilities that the run may not hand on.
    'orchestrate.its-agent-needs-what-may-not-be-handed-on' =>
        '\'{id}\' is for {agent}, who needs {needs}, which may not be handed on',

    # ---- starting one

    # An orchestration was asked for with no objective and no package.
    'orchestrate.say-what-should-be-done' =>
        'say what should be done',

    # --step names something that cannot be found: the reason is the resolver's.
    'orchestrate.the-step-cannot-be-worked-on' =>
        '--step {step}: {why}',

    # --step names an operation or a report, say, and not a step.
    'orchestrate.it-is-not-a-step' =>
        '--step {step}: {address} is a {kind}, not a step',

    # The home is on nfs, smb or fuse, where the renames an orchestration's files rely on are not to be trusted.
    'orchestrate.orchestrations-need-a-local-filesystem' =>
        '{root} is on {filesystem}, and orchestrations need a local filesystem; set DO_321_HOME to a'
            ~ ' local directory',

    # The record is written, and the host that would carry it out did not start.
    'orchestrate.the-orchestrations-host-did-not-start' =>
        'the orchestration\'s host did not start: {why}',

    # The host is started in a session of its own, and there is no setsid to make one.
    'orchestrate.there-is-no-setsid' =>
        'setsid is not installed',

    # setsid is there and could not be run.
    'orchestrate.setsid-could-not-be-run' =>
        'could not run setsid: {why}',

    # setsid ran and did not start the host.
    'orchestrate.setsid-did-not-start-the-host' =>
        'setsid exited {code}',

    # ---- stopping, and starting again

    # The reason kept with a stop when the person who asked gave none.
    'orchestrate.an-orchestration-stopped-by-a-person' =>
        'stopped by a person',

    # A stop was asked of an orchestration that has its receipt already.
    'orchestrate.the-orchestration-has-already-ended' =>
        'it has already ended: {status}',

    # Why an orchestration is not started again: it is over.
    'orchestrate.the-orchestration-has-ended' =>
        'it has ended',

    # Why an orchestration is not started again: its host never died.
    'orchestrate.the-orchestrations-host-is-running' =>
        'its host is running',

    # ---- the plan, as its host goes

    # The run that would make the plan was refused or could not be launched.
    'orchestrate.the-plan-could-not-be-asked-for' =>
        'the plan could not be asked for: {why}',

    # The run making the plan died without a receipt.
    'orchestrate.the-plan-was-never-made' =>
        'the plan was never made: its run was lost',

    # The reason given to the run making the plan when a person stops the whole.
    'orchestrate.the-orchestration-was-stopped' =>
        'the orchestration was stopped',

    # The plan's run ended without completing, and left no words of its own for why.
    'orchestrate.the-plan-was-not-made' =>
        'the plan was not made',

    # The plan asks for more than may be handed on: every reason, in one line.
    'orchestrate.the-plan-was-refused' =>
        'the plan was refused before anything started: {why}',

    # ---- the units as steps of an operation

    # The title of the step made for one unit: whose it is, and what it is asked.
    'orchestrate.a-unit-as-a-step' =>
        '{id} for {agent}: {request}',

    # A note: a step could not be made for a unit, so the units after it have none.
    'orchestrate.the-units-could-not-be-made-steps' =>
        'the units could not be made steps of {step}: {why}',

    # A note: every unit now has a step of its own on the operation.
    'orchestrate.each-unit-is-a-step' =>
        'each unit is a step of {step}\'s operation: {unit-steps}',

    # ---- the notes, as the units go

    # A note: a unit's run was launched.
    'orchestrate.the-unit-started' =>
        '{id} started ({agent})',

    # A note: a unit's run was refused or could not be launched.
    'orchestrate.the-unit-could-not-start' =>
        '{id} could not start: {why}',

    # A note: a unit's run completed, or found nothing to change.
    'orchestrate.the-unit-is-done' =>
        '{id} done ({agent}): {it-said}',

    # A note: a unit's run failed, and there is a try left.
    'orchestrate.the-unit-is-tried-again' =>
        '{id} failed and is tried again: {it-said}',

    # A note: a unit's run ended some other way, and that is its answer.
    'orchestrate.the-unit-ended' =>
        '{id} ended {how}: {it-said}',

    # A note: what a unit changed in its copy of the workspace cannot go into the workspace.
    'orchestrate.the-work-of-a-unit-does-not-fit' =>
        '{id}: what it changed beside the others does not fit the workspace now: {why}',

    # A note: such a unit, which had done its work, does it again with the workspace to itself.
    'orchestrate.the-unit-is-done-again-alone' =>
        '{id} is done again alone, in the workspace itself, on what is there now',

    # A note: the finished work of a unit was committed in the workspace.
    'orchestrate.the-work-of-a-unit-is-committed' =>
        '{id}: its work is commit {commit}',

    # A note: the finished work of a unit is in the files and no commit was made of it.
    'orchestrate.the-work-of-a-unit-is-left-uncommitted' =>
        '{id}: its work is in the files and not committed: {why}',

    # Why no commit was made: a commit of those files would take a person's own work with it.
    'orchestrate.it-changed-files-that-held-work' =>
        'it changed files that already held work nobody had committed ({files})',

    # The body of a unit's commit: which unit it was, and the receipt that describes the run.
    'orchestrate.where-a-commit-came-from' =>
        "\{agent\}: unit \{id\} of a 321 orchestration.\nReceipt: \{receipt\}",

    # Why a unit failed, where what it changed could not be brought in: where that work is.
    'orchestrate.what-it-changed-is-kept-in' =>
        'what it changed is kept in {copy}, not in the workspace: {why}',

    # Why a unit is skipped: one it waited for failed, was skipped or never started.
    'orchestrate.what-it-waited-for-did-not-get-done' =>
        '\'{unit}\' did not get done',

    # ---- why the work stops

    # The package's timeout has passed since the orchestration began.
    'orchestrate.the-time-allowed-ran-out' =>
        'the time allowed ran out',

    # The runs have reported spending all the package allowed.
    'orchestrate.the-budget-is-spent' =>
        'the budget of ${max-usd} is spent',

    # The reason given to each unit still running when the whole is stopping.
    'orchestrate.the-orchestration-is-stopping' =>
        'the orchestration: {why}',

    # ---- what a unit's agent is told

    # Added to a unit's request when it follows others and each is a step:
    # their reports are in its dossier already.
    'orchestrate.it-follows-work-it-already-knows' =>
        "\n\nThis follows other agents' work (\{units\}): what each left is among what you already know,"
            ~ ' as its report. Check what matters; do not take it on trust.',

    # Added to a unit's request when it follows others and there are no
    # steps: what each reported comes next, a line a unit.
    'orchestrate.it-follows-work-reported-here' =>
        "\n\nThis follows other agents' work. What each reported, in its own words (check what matters;"
            ~ ' do not take it on trust):',

    # One of those lines: a unit before this one, whose it was and what it said.
    'orchestrate.what-a-unit-before-it-reported' =>
        "\n- \{id\}, by \{agent\}: \{it-said\}",

    # In that line's place of a summary, where the unit left none.
    'orchestrate.it-left-no-summary' =>
        'no summary',

    # Ends such a line where the unit's receipt names files it changed.
    'orchestrate.the-files-it-changed' =>
        ' Files changed: {files}.',

    # What a unit that reviews another is told of its part.
    'orchestrate.you-are-the-review-of' =>
        "\n\nYou are the independent review of '\{unit\}'. Judge the work itself, not its report of it;"
            ~ ' say what is wrong and what you could not check.',

    # ---- the receipt

    # The receipt's summary where nothing else explains the end: how far it got.
    'orchestrate.how-many-units-are-done' => %(
        one   => '{done} of {n} unit done',
        other => '{done} of {n} units done',
    ),

    # Established: a unit is done, on the word of its own run's receipt.
    'orchestrate.completed-by-its-own-receipt' =>
        '\'{id}\' ({agent}) completed, by its own receipt',

    # Added to that where 321 ran checks on the unit's work and all passed.
    'orchestrate.and-every-check-on-it-passed' =>
        ', and every check 321 ran on it passed',

    # Not established: a unit is done and no check of 321's said so.
    'orchestrate.whether-it-did-what-it-was-asked' =>
        'whether \'{id}\' did what it was asked: its done conditions are the agent\'s word, and no check'
            ~ ' of 321\'s decided them',

    # Not established: what the runs cost, where some harness reported nothing.
    'orchestrate.what-some-runs-cost' =>
        'what {unreported} of {runs} runs cost: their harness did not report it, so the budget held only'
            ~ ' what was reported',

    # Not established: several units completed, and nobody judged them together.
    'orchestrate.whether-the-units-work-fits-together' =>
        'that the units\' work fits together: each was judged alone',

    # ---- the report left on a step

    # The headline of the report an orchestration leaves on the step it worked on.
    'orchestrate.the-orchestration-came-to' =>
        'orchestration {status}: {summary}',
;

#| The English catalogue of the part 'orchestrate': each key, and its words.
sub orchestrate-in-english(--> Hash) is export { %in-english }
