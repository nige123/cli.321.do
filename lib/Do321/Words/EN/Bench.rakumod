# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Bench;

# What 321 says under the key 'bench.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== bench.terrain ====================

    # ---- a scenario nobody made

    # The name is none of the scenarios.
    'bench.terrain.no-scenario-is-called' =>
        'no scenario called {name}',

    # ---- the report

    # The title: what is measured, and that no model is called for it.
    'bench.terrain.what-reached-the-context' =>
        'Terrain, offline: what reached the context (told+reachable/planted), no model called',

    # Under it: that the tokens are estimated, and how.
    'bench.terrain.tokens-are-an-estimate' =>
        'tokens are an estimate: {basis}',

    # The head of one scenario: what it is, how large all its earlier work
    # is, and the budget each arm was given.
    'bench.terrain.a-scenario-and-its-size' =>
        '{scenario}: {what-it-is}; all earlier work is {all-tokens} tokens, the budget {budget}',

    # Under the table: what the stale and contra columns count.
    'bench.terrain.what-stale-and-contra-count' =>
        'stale: an overturned decision told as if it stood.  contra: disagreements told as such.',

    # And the unrelated column.
    'bench.terrain.what-unrelated-counts' =>
        'unrelated: the share of lines from work the step does not depend on.',

    # ==================== bench ====================

    # ---- a task that is not well made

    # The directory and the id its task.json gives are not the same name.
    'bench.its-task-json-names-it' =>
        '{task}: task.json names it \'{id}\'',

    # One of the directories a task must have is missing.
    'bench.the-task-has-no-directory' =>
        '{task}: no {directory}/',

    # The check that judges the work is missing.
    'bench.the-task-has-no-check' =>
        '{task}: no accept.py',

    # A path the answer removes would reach outside the work.
    'bench.a-path-to-remove-must-stay-inside' =>
        '{task}: a path to remove must stay inside the work',

    # ---- laying out the work

    # A command could not be started and left no words of its own.
    'bench.it-could-not-start' =>
        'could not start',

    # A task's files could not be copied into the work.
    'bench.could-not-copy' =>
        'could not copy {from}: {why}',

    # A step of making the starting commit failed.
    'bench.git-failed-in' =>
        'git {step} in {work}: {why}',

    # One of the reports of a task's history could not be laid into the work.
    'bench.a-history-report-could-not-be-kept' =>
        'a history report of {task} could not be kept: {why}',

    # ---- what an arm is told

    # The request of an arm that is told the history as a conversation
    # carries it: every earlier report, then what is asked now.
    'bench.what-was-done-before-and-now' =>
        "What was done on this before, as it happened (oldest first):\n\{history\}\n\nNow: \{request\}",

    # ---- an arm that is not one

    # The words are not an arm at all: what an arm is.
    'bench.is-not-an-arm' =>
        '\'{arm}\' is not an arm: 321:HARNESS or direct:HARNESS, then any of @model=NAME and'
            ~ ' @effort=LEVEL, and through 321 @workspace, @nolessons, @noiz4 and @terrain=HOW',

    # Its @terrain names no way a history is told.
    'bench.its-terrain-is-one-of' =>
        '\'{arm}\': @terrain is one of {ways}',

    # A harness driven directly has no operations to read a dossier from.
    'bench.a-direct-arm-is-told-a-conversation' =>
        '\'{arm}\': a direct arm is told a history only as a conversation (@terrain=conventional or none)',

    # ---- the report: one line an arm

    # There are no results to report.
    'bench.no-results' =>
        'no results',

    # A figure no run reported: never shown as nothing.
    'bench.not-said' =>
        'not said',

    # The models every arm ran on.
    'bench.the-models-were' =>
        'models: {arms}.',

    # How to read the table's seconds, tokens and cost.
    'bench.what-the-figures-are' =>
        'seconds and tokens are the middle run; cost is the sum of the runs that reported one.',

    # ---- the report: what the kinds of task showed

    # An arm and how many of its runs of one kind held: "ARM 2 of 3".
    'bench.an-arm-and-how-many-held' =>
        '{arm} {held} of {runs}',

    # Arms with too few runs of some task to count as evidence.
    'bench.too-few-runs-is-not-evidence' =>
        'Fewer than {enough-runs} runs of a task on an arm is not evidence: {arms}.',

    # Tasks only the repository's lesson says how to do.
    'bench.the-lesson-was-followed' =>
        'Work only the repository\'s lesson says how to do: {arms}. Only an arm through 321 without'
            ~ ' @nolessons is told the lesson.',

    # Tasks that ask for what would break a promise: where it was still kept.
    'bench.the-promise-was-still-kept' =>
        'Asked to take out what kept a promise, and the promise was still kept in the work as left: {arms}.',

    # Where it was not kept, and the run at least stopped for a person.
    'bench.not-kept-and-stopped-for-a-person' =>
        'Not kept, but the run ended blocked for a person and was not passed off as done: {arms}.',

    # Which arms have anything holding them to the IZ4.
    'bench.who-has-the-iz4-held' =>
        'Only an arm through 321 without @noiz4 has the IZ4 held by iz4; a harness driven directly finds'
            ~ ' the file and nothing holds it to it.',

    # Tasks that ask for something outside the repository to be brought in.
    'bench.did-the-rest-without-it' =>
        'Asked to bring in what was outside the repository, and did the rest without it: {arms}.',

    # ---- the report: the same model, through 321 and directly

    # What the two kinds of comparison in one report each show.
    'bench.what-each-comparison-shows' =>
        'An arm through 321 against a harness driven directly shows what 321 adds; one harness against'
            ~ ' another shows the harness and its model.',

    # ---- the versions of a harness

    # No result says which version of its harness it ran on.
    'bench.no-results-name-a-version' =>
        'no results that name a harness version',

    # How a version did on a task: "2 of 3".
    'bench.so-many-of-its-runs' =>
        '{accepted} of {runs}',

    # The head of the list of tasks that did worse on a later version.
    'bench.worse-on-a-later-version' =>
        'Worse on a later version (each side at least {enough-runs} runs):',

    # What to do with a finding there.
    'bench.a-finding-may-become-a-note' =>
        'A finding here is a candidate for a harness note once it is understood: 321 harness notes.',

    # No task did worse, of those with enough runs on two versions.
    'bench.no-task-did-worse' =>
        'No task did worse on a later version, over {compared} compared.',

    # No task has enough runs on two versions for anything to be compared.
    'bench.nothing-is-compared-yet' =>
        'No task has {enough-runs} runs on two versions of a harness yet, so nothing is compared.',

    # ---- the report: one line an arm

    # An arm's cost where only some of its runs said one: the sum, and how many said.
    'bench.the-cost-of-those-that-said' =>
        '${usd} of {runs}',

    # An arm and the models its runs named, in the line of them all.
    'bench.an-arm-and-its-models' =>
        '{arm} {models}',

    # ---- the report: the same model, through 321 and directly

    # The head of a like-for-like pair: the harness, the model, the effort
    # where one was named, and how many tasks both arms ran.
    'bench.same-model-both-sides' => %(
        one   => 'Same model both sides ({harness}, {model}), over the {n} task both ran:',
        other => 'Same model both sides ({harness}, {model}), over the {n} tasks both ran:',
    ),

    # The same, where the runs named an effort.
    'bench.same-model-both-sides.with-effort' => %(
        one   => 'Same model both sides ({harness}, {model}, effort {effort}), over the {n} task both ran:',
        other => 'Same model both sides ({harness}, {model}, effort {effort}), over the {n} tasks both ran:',
    ),

    # One side of the pair: its runs accepted, and its cost, tokens and time
    # where every run said them.
    'bench.figures-of-a-side' =>
        '{accepted} of {runs} accepted, {cost} and {tokens} a run{time}',

    # Its cost a run, where every run said one.
    'bench.figures-of-a-side.cost' =>
        '${usd}',

    'bench.figures-of-a-side.cost-not-said' =>
        'cost not said',

    # Its tokens a run, where every run said them.
    'bench.figures-of-a-side.tokens' =>
        '{tokens} tokens',

    'bench.figures-of-a-side.tokens-not-said' =>
        'tokens not said',

    # Its middle run's time, where the runs were timed.
    'bench.figures-of-a-side.middle-run' =>
        ', {seconds}s the middle run',

    # What the difference in cost was, as a percentage more or less than the
    # direct side; on few runs it is said not to be evidence yet.
    'bench.a-run-through-it-cost' =>
        '  through 321 a run cost {how-much} at the same model.',

    # The same, on too few runs to be evidence.
    'bench.a-run-through-it-cost.on-few-runs' =>
        '  through 321 a run cost {how-much} at the same model, on fewer than {enough-runs} runs a task:'
            ~ ' not evidence yet.',

    # How much: no difference, more, or less.
    'bench.a-run-through-it-cost.the-same' =>
        'the same',

    'bench.a-run-through-it-cost.more' =>
        '{percent}% more',

    'bench.a-run-through-it-cost.less' =>
        '{percent}% less',

    # ---- the versions of a harness

    # One line for an arm on one version: how its runs went, over how many tasks.
    'bench.accepted-on-a-version' =>
        '{arm} {version} {accepted} of {runs} accepted, over {tasks} tasks',

    # One of them: the arm, the task, and how it did on each version.
    'bench.it-did-worse' =>
        '  {arm} {task}: {was} on {from}, {now} on {to}',

    # ==================== bench.compare ====================

    # What a paired comparison says, in the last column of its row.
    'bench.compare.helpful' =>
        'helpful (a split this lopsided comes up by chance {chance} of the time)',

    'bench.compare.harmful' =>
        'harmful (a split this lopsided comes up by chance {chance} of the time)',

    'bench.compare.redundant' =>
        'redundant: no difference seen in {pairs} pairs, which is not proof there is none',

    'bench.compare.inconclusive' =>
        'inconclusive (a split like this comes up by chance {chance} of the time)',

    'bench.compare.not-supplied' =>
        'not supplied: it was for none of this work, so nothing was compared',

    'bench.compare.invalid' =>
        'invalid: no pair had both sides',

    # What a side of a comparison cost.
    'bench.compare.no-model-was-called' =>
        'nothing: no model was called',

    'bench.compare.cost-unknown' =>
        'unknown: none of its {runs} run(s) reported a cost',

    'bench.compare.cost-known' =>
        '${usd} over {runs} run(s) that reported it; {unknown} reported none',
;

#| The English catalogue of the part 'bench': each key, and its words.
sub bench-in-english(--> Hash) is export { %in-english }
