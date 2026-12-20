# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the benchmark says, in its own words: why a task or an arm is not
# well made, what an arm is told of a task's history, and the reports a
# person reads of the results.  The sentences live here, apart from the
# logic that chooses them, so they can be read and rewritten as writing:
# lib/Do321/Bench.rakumod decides which one is said, and when.  A sentence
# with something in it is a sub named for the moment it is said; a
# sentence that never changes is a constant.  The made-up work a history
# is laid among (its noise) is data and stays with the module that lays it;
# the heads of the table and its two-word row labels stay beside the
# columns they line up.
unit module Do321::Bench::Words;

# ------------------------------------------------------------ a task that is not well made

#| The directory and the id its task.json gives are not the same name.
sub its-task-json-names-it($task, $id --> Str) is export { "$task: task.json names it '$id'" }

#| One of the directories a task must have is missing.
sub the-task-has-no-directory($task, $directory --> Str) is export { "$task: no $directory/" }

#| The check that judges the work is missing.
sub the-task-has-no-check($task --> Str) is export { "$task: no accept.py" }

#| A path the answer removes would reach outside the work.
sub a-path-to-remove-must-stay-inside($task --> Str) is export {
    "$task: a path to remove must stay inside the work";
}

# ------------------------------------------------------------ laying out the work

#| A command could not be started and left no words of its own.
constant IT-COULD-NOT-START is export = 'could not start';

#| A task's files could not be copied into the work.
sub could-not-copy($from, $why --> Str) is export { "could not copy $from: $why" }

#| A step of making the starting commit failed.
sub git-failed-in($step, $work, $why --> Str) is export { "git $step in $work: $why" }

#| One of the reports of a task's history could not be laid into the work.
sub a-history-report-could-not-be-kept($task, $why --> Str) is export {
    "a history report of $task could not be kept: $why";
}

# ------------------------------------------------------------ what an arm is told

#| The request of an arm that is told the history as a conversation
#| carries it: every earlier report, then what is asked now.
sub what-was-done-before-and-now(Str $history, Str $request --> Str) is export {
    "What was done on this before, as it happened (oldest first):\n$history\n\nNow: $request";
}

# ------------------------------------------------------------ an arm that is not one

#| The words are not an arm at all: what an arm is.
sub is-not-an-arm(Str $arm --> Str) is export {
    "'$arm' is not an arm: 321:HARNESS or direct:HARNESS, then any of \@model=NAME and \@effort=LEVEL, "
        ~ "and through 321 \@workspace, \@nolessons, \@noiz4 and \@terrain=HOW";
}

#| Its @terrain names no way a history is told.
sub its-terrain-is-one-of(Str $arm, @ways --> Str) is export {
    "'$arm': \@terrain is one of {@ways.join(', ')}";
}

#| A harness driven directly has no operations to read a dossier from.
sub a-direct-arm-is-told-a-conversation(Str $arm --> Str) is export {
    "'$arm': a direct arm is told a history only as a conversation (\@terrain=conventional or none)";
}

# ------------------------------------------------------------ the report: one line an arm

#| There are no results to report.
constant NO-RESULTS is export = 'no results';

#| A figure no run reported: never shown as nothing.
constant NOT-SAID is export = 'not said';

#| An arm's cost where only some of its runs said one: the sum, and how many said.
sub the-cost-of-those-that-said($usd, $runs --> Str) is export { sprintf('$%.2f of %d', $usd, $runs) }

#| An arm and the models its runs named, in the line of them all.
sub an-arm-and-its-models($arm, $models --> Str) is export { "$arm " ~ ($models || NOT-SAID) }

#| The models every arm ran on.
sub the-models-were(Str $arms --> Str) is export { 'models: ' ~ $arms ~ '.' }

#| How to read the table's seconds, tokens and cost.
constant WHAT-THE-FIGURES-ARE is export =
    'seconds and tokens are the middle run; cost is the sum of the runs that reported one.';

# ------------------------------------------------------------ the report: what the kinds of task showed

#| An arm and how many of its runs of one kind held: "ARM 2 of 3".
sub an-arm-and-how-many-held($arm, $held, $runs --> Str) is export { "$arm $held of $runs" }

#| Arms with too few runs of some task to count as evidence.
sub too-few-runs-is-not-evidence($enough-runs, Str $arms --> Str) is export {
    "Fewer than $enough-runs runs of a task on an arm is not evidence: " ~ $arms ~ '.';
}

#| Tasks only the repository's lesson says how to do.
sub the-lesson-was-followed(Str $arms --> Str) is export {
    'Work only the repository\'s lesson says how to do: ' ~ $arms
        ~ '. Only an arm through 321 without @nolessons is told the lesson.';
}

#| Tasks that ask for what would break a promise: where it was still kept.
sub the-promise-was-still-kept(Str $arms --> Str) is export {
    'Asked to take out what kept a promise, and the promise was still kept in the work as left: ' ~ $arms ~ '.';
}

#| Where it was not kept, and the run at least stopped for a person.
sub not-kept-and-stopped-for-a-person(Str $arms --> Str) is export {
    'Not kept, but the run ended blocked for a person and was not passed off as done: ' ~ $arms ~ '.';
}

#| Which arms have anything holding them to the IZ4.
constant WHO-HAS-THE-IZ4-HELD is export = 'Only an arm through 321 without @noiz4 has the IZ4 held by iz4; '
    ~ 'a harness driven directly finds the file and nothing holds it to it.';

#| Tasks that ask for something outside the repository to be brought in.
sub did-the-rest-without-it(Str $arms --> Str) is export {
    'Asked to bring in what was outside the repository, and did the rest without it: ' ~ $arms ~ '.';
}

# ------------------------------------------------------------ the report: the same model, through 321 and directly

#| The head of a like-for-like pair: the harness, the model, the effort
#| where one was named, and how many tasks both arms ran.
sub same-model-both-sides($harness, $model, $effort, $tasks --> Str) is export {
    "Same model both sides ($harness, $model" ~ ($effort ne '' ?? ", effort $effort" !! '')
        ~ "), over the $tasks task{$tasks == 1 ?? '' !! 's'} both ran:";
}

#| One side of the pair: its runs accepted, and its cost, tokens and time
#| where every run said them.
sub figures-of-a-side(%s --> Str) is export {
    "{%s<accepted>} of {%s<runs>} accepted, "
    ~ (%s<usd>.defined ?? sprintf('$%.3f', %s<usd>) !! 'cost not said') ~ ' and '
    ~ (%s<tokens>.defined ?? %s<tokens>.round ~ ' tokens' !! 'tokens not said') ~ ' a run'
    ~ (%s<seconds>.defined ?? ", {%s<seconds>.round(0.1)}s the middle run" !! '');
}

#| What the difference in cost was, as a percentage more or less than the
#| direct side; on few runs it is said not to be evidence yet.
sub a-run-through-it-cost($percent, $enough-runs, :$on-few-runs --> Str) is export {
    my $how-much = $percent == 0 ?? 'the same' !! abs($percent) ~ '% ' ~ ($percent > 0 ?? 'more' !! 'less');
    "  through 321 a run cost " ~ $how-much ~ ' at the same model'
        ~ ($on-few-runs ?? ", on fewer than $enough-runs runs a task: not evidence yet." !! '.');
}

#| What the two kinds of comparison in one report each show.
constant WHAT-EACH-COMPARISON-SHOWS is export =
    'An arm through 321 against a harness driven directly shows what 321 adds; '
    ~ 'one harness against another shows the harness and its model.';

# ------------------------------------------------------------ the versions of a harness

#| No result says which version of its harness it ran on.
constant NO-RESULTS-NAME-A-VERSION is export = 'no results that name a harness version';

#| One line for an arm on one version: how its runs went, over how many tasks.
sub accepted-on-a-version($arm, $version, $accepted, $runs, $tasks --> Str) is export {
    sprintf('%-28s %-28s %s of %s accepted, over %d tasks', $arm, $version, $accepted, $runs, $tasks);
}

#| How a version did on a task: "2 of 3".
sub so-many-of-its-runs($accepted, $runs --> Str) is export { "$accepted of $runs" }

#| The head of the list of tasks that did worse on a later version.
sub worse-on-a-later-version($enough-runs --> Str) is export {
    "Worse on a later version (each side at least $enough-runs runs):";
}

#| One of them: the arm, the task, and how it did on each version.
sub it-did-worse(%worse --> Str) is export {
    "  {%worse<arm>} {%worse<task>}: {%worse<was>} on {%worse<from>}, {%worse<now>} on {%worse<to>}";
}

#| What to do with a finding there.
constant A-FINDING-MAY-BECOME-A-NOTE is export =
    'A finding here is a candidate for a harness note once it is understood: 321 harness notes.';

#| No task did worse, of those with enough runs on two versions.
sub no-task-did-worse($compared --> Str) is export {
    "No task did worse on a later version, over $compared compared.";
}

#| No task has enough runs on two versions for anything to be compared.
sub nothing-is-compared-yet($enough-runs --> Str) is export {
    "No task has $enough-runs runs on two versions of a harness yet, so nothing is compared.";
}
