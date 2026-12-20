# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 value` and `321 outcome` say, in their own words.  The sentences
# live here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/CLI/Command/Value.rakumod adds the runs up,
# records what a person said of one, and decides which sentence is said, and
# when.  A sentence with something in it is a sub named for the moment it is
# said; a sentence that never changes is a constant.
unit module Do321::CLI::Command::Value::Words;

use Do321::Screen::Look;

# ---- value: a word it could not read

#| `--days` with nothing after it, or with something that is no number.
constant DAYS-TAKES-A-NUMBER-OF-DAYS is export = '--days takes a number of days';

#| `--minutes` with nothing after it, or with something that is no number.
constant MINUTES-TAKES-A-NUMBER is export = '--minutes takes a number';

#| `--rate` with nothing after it, or with something that is no number.
constant RATE-TAKES-DOLLARS-AN-HOUR is export = '--rate takes dollars an hour, as a number';

#| `--agent` with no name after it.
constant SAY-WHICH-AGENT is export = 'say which agent';

#| A word `321 value` does not know, said back with the ones it does.
sub value-does-not-take($word --> Str) is export {
    "it takes --days N, --agent NAME, --here, --json and --brief, not '$word'";
}

#| `--here` typed where there is no repository to add the runs of.
constant NO-RUNS-HERE-TO-ADD-UP is export = 'there are no runs here to add up';

# ---- value baseline: a person's own estimate

#| `321 value baseline` without both of its figures.
constant WHAT-A-BASELINE-TAKES is export =
    'a baseline is --minutes N (a person\'s time for one accepted run) and --rate DOLLARS (an hour of it)';

#| The title's word once the baseline is kept.
constant THE-BASELINE-IS-SET is export = 'set';

#| The baseline just set, read back to the person who set it.
sub the-baseline-in-words($minutes, $rate --> Str) is export {
    "$minutes minutes of a person's time for each accepted run, at \$$rate an hour";
}

#| Whose figure the baseline is: said so nobody takes it for a measurement.
constant THE-BASELINE-IS-YOUR-OWN-ESTIMATE is export =
    'your own estimate; every savings figure says it rests on it';

#| The next step once a baseline is set.
constant SEE-WHAT-THE-WORK-COST-AND-SAVED is export = 'see what the work has cost and saved';

# ---- value: the title, and a period with nothing in it

#| The title's summary: the period, then whose runs and where, when asked.
sub the-runs-added-up(Str $since, Str $agent, Str $place-name, Bool :$here --> Str) is export {
    $since
        ~ ($agent ne '' ?? ", $agent" !! '')
        ~ ($here ?? ", in $place-name" !! '');
}

#| The whole screen when no run of the period left a receipt.
constant NO-RUNS-WITH-A-RECEIPT is export = 'No runs with a receipt in that time.';

#| The next step when there is nothing to add up yet.
constant ASK-AN-AGENT-FOR-SOMETHING is export = 'ask an agent for something';

# ---- value: the totals

#| How many of the finished runs got there in one attempt.
sub needed-one-attempt($first-try, $finished --> Str) is export {
    "$first-try of $finished finished runs needed one attempt";
}

#| How many runs were told a lesson learnt where they worked.
sub runs-given-lessons(Int $taught --> Str) is export {
    $taught
        ?? "{many-of($taught, 'run')} were given lessons learnt where they worked"
        !! 'no run was given a lesson yet';
}

# ---- value: what was saved

#| The estimate, with every figure it is made of, so it can be checked.
#| The figures arrive already said as money and as time.
sub about-this-much-saved(Str $net, $accepted, Str $time, Str $worth, Str $spend, $spend-is-a-floor --> Str) is export {
    "about $net, an estimate: $accepted accepted runs "
        ~ "at your baseline is $time of a person's time, "
        ~ "worth $worth, less the $spend spent"
        ~ ($spend-is-a-floor ?? ' (at least: some runs reported no cost)' !! '');
}

#| What the estimate rests on: the person's own baseline, and how it is counted.
sub what-the-saving-rests-on($assumption --> Str) is export {
    $assumption ~ '; only accepted work is counted, and everything spent is set against it';
}

#| No estimate is made, and why: never a figure nobody can stand behind.
sub no-saving-estimated($why --> Str) is export { "none estimated: $why" }

# ---- value: this period against the one before

#| The heading over the comparison.
sub compared-with-the-days-before($days --> Str) is export { "compared with the $days days before" }

#| Neither period has enough like work to compare; said with what it needs.
sub nothing-comparable-yet($minimum-sample --> Str) is export {
    "  nothing comparable yet: that needs $minimum-sample finished runs of one agent, "
        ~ "harness and kind of work in each period";
}

#| One measure, before and now.  The arrow, the change and the figures
#| arrive already worked out; the verdict is one of the two below, or ''.
sub a-measure-before-and-now(
    $measure, $arrow, $by, $before, $runs-before, $now, $runs-now, $verdict --> Str
) is export {
    sprintf('    %-12s %s%s: %s over %d runs, now %s over %d%s',
        $measure, $arrow, $by, $before, $runs-before, $now, $runs-now, $verdict);
}

#| Said only of acceptance and stepping in: shorter and cheaper are not better.
constant AND-THAT-IS-BETTER is export = ', better';
#| The same, the other way.
constant AND-THAT-IS-WORSE  is export = ', worse';

#| The line under the comparison, so nobody reads speed as quality.
constant TIME-AND-COST-SAY-NOTHING is export =
    '  time and cost say nothing of whether the work was right; acceptance does';

# ---- value: the runs by agent, harness or place

#| A group whose runs used a model and none reported what it cost.
constant THE-COST-IS-UNKNOWN is export = 'cost unknown';

#| A group whose runs used no model, so there was nothing to cost.
constant NO-MODEL-WAS-USED is export = 'no model';

#| How many of the runs somebody gave an outcome were accepted.
sub accepted-of-those-said($accepted, $said --> Str) is export { "$accepted accepted of $said said" }

#| A group nobody has said an outcome for.
constant OUTCOMES-NOT-SAID is export = 'outcomes not said';

# ---- value: the one next step

#| First, while no baseline is set: savings have nothing to rest on.
constant SAY-WHAT-ACCEPTED-WORK-WOULD-HAVE-TAKEN is export =
    'say what accepted work would have taken you, and savings can be estimated';

#| Then, while some run has no outcome said of it.
constant SAY-WHAT-CAME-OF-A-RUN is export = 'say what came of a run, so it can be counted';

#| Last, when there is nothing left to say: the figures behind the screen.
constant THE-WHOLE-CALCULATION-FOR-A-PROGRAM is export = 'the whole calculation, for a program';

# ---- outcome: a word it could not read

#| An option of `321 outcome` with nothing after it.
sub takes-as-one-value($flag, $what --> Str) is export { "$flag takes $what, as one value" }

#| An option that counts, with something after it that is no whole number.
sub takes-a-whole-number($flag, $what --> Str) is export { "$flag takes $what, a whole number" }

#| What `--met` takes, as the sentences above say it.
constant A-CONDITION-THAT-HELD                is export = 'a condition that held';
#| What `--unmet` takes.
constant A-CONDITION-THAT-DID-NOT             is export = 'a condition that did not';
#| What `--rework` takes.
constant WHAT-IS-STILL-TO-DO                  is export = 'what is still to do';
#| What `--steer` takes.
constant WHAT-THE-PERSON-TOLD-THE-RUN         is export = 'what the person told the run';
#| What `--steered` takes.
constant HOW-MANY-TIMES-A-PERSON-STEERED-IT   is export = 'how many times a person steered it';
#| What `--answered` takes.
constant HOW-MANY-QUESTIONS-A-PERSON-ANSWERED is export = 'how many questions a person answered';

#| `321 outcome` without a run and a verdict.
constant SAY-WHICH-RUN-AND-WHAT-CAME-OF-IT is export =
    'say which run and what came of it: accepted, rejected or corrected';

#| A verdict that is none of the three.
sub not-an-outcome($word --> Str) is export { "an outcome is accepted, rejected or corrected, not '$word'" }

#| A cause that is not one 321 knows, said with the ones it does.
sub a-cause-is-one-of(@causes --> Str) is export { "a cause is one of {@causes.join(', ')}" }

#| A kind of judge that is not one 321 knows.
sub a-judge-is-one-of(@judges --> Str) is export { "a judge is one of {@judges.join(', ')}" }

#| What was typed for the run fits several of them.
sub several-runs-end-in($how-many, $ref --> Str) is export { "321: $how-many runs end in $ref; give more of the id" }

#| What was typed for the run fits none.
sub no-run-is-called($ref --> Str) is export { "321: no run here is called $ref" }

#| The next step after either: where the ids are.
constant SEE-YOUR-RUNS-AND-THEIR-IDS is export = 'see your runs and their ids';

# ---- outcome: what was said, and where it is kept

#| The verdict and who gave it; the note follows, already led by its colon.
sub said-by-whom($word, $by, $note --> Str) is export { "$word, by $by" ~ $note }

#| The run has a receipt, and an outcome never changes it.
constant THE-RECEIPT-IS-UNCHANGED is export = 'unchanged; the outcome is kept beside it';

#| The run has no receipt yet: the outcome waits for it.
constant NO-RECEIPT-YET-FOR-AN-OUTCOME           is export = 'none yet; the outcome is kept for when there is';

#| Why no lesson is made here, where something was said that could have
#| been: a work system issued the run, so the lessons are its to keep.
constant THE-WORK-SYSTEM-KEEPS-ITS-LESSONS is export =
    'none made here: the work system that issued this run keeps its place\'s lessons';

#| The same, where nothing says who issued the run.
constant NOTHING-SAYS-WHO-ISSUED-THE-RUN is export =
    'none made: nothing here says who issued this run or where it worked';

#| The same, where the run was built here and worked in no repository.
constant NO-LESSON-MADE-WITH-NOWHERE-TO-KEEP-ONE is export =
    'none made: the run worked in no repository, so there is nowhere to keep one';

#| What was said made no lesson, and the reason the lessons gave.
sub no-lesson-from-what-was-said($why --> Str) is export { "none made from what was said: $why" }

#| The kind of judge, and the conditions it found not met.
sub the-judge-and-what-was-not-met($kind, @unmet --> Str) is export {
    "$kind" ~ (@unmet ?? "; not met: {@unmet.join('; ')}" !! '');
}

# ---- outcome: what it taught

#| The lesson made of what was said was learnt from this run before.
sub already-learnt-from-this-run($id, $state --> Str) is export {
    "already learnt from this run as $id ($state)";
}

#| A new lesson, on trial: where, and who is told it from now on.
sub the-lesson-is-on-trial($id, Str $place-name, Str $who-is-told --> Str) is export {
    "$id, on trial in $place-name: "
        ~ "$who-is-told is given what you said as advice from its next run there, "
        ~ "on any model or harness";
}

#| How often a person had to step in while it ran.
sub a-person-stepped-in($steers, $answers --> Str) is export {
    "{many-of($steers, 'steer')} and "
        ~ "{many-of($answers, 'answer')} from a person while it ran";
}

#| Something the person told the run that was a lesson already.
sub the-steer-is-already-a-lesson($id, $state, $text --> Str) is export {
    "already a lesson as $id ($state): $text";
}

#| Something the person told the run that became a lesson now.
sub the-steer-is-on-trial($id, $text --> Str) is export {
    "$id, on trial, so it need not be said again: $text";
}

# ---- outcome: the one next step

#| When no new lesson was made: back to the totals.
constant SEE-WHAT-THE-WORK-HAS-COME-TO is export = 'see what the work has come to';

#| When a new lesson is on trial: the person who said it can still stop it.
constant SEE-IT-AND-STOP-IT-IF-WRONG   is export = 'see it, and stop it if it is wrong';
