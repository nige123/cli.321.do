# Copyright Nige Ltd. Author: Nigel Hamilton.
# What learning says, in its own words: why a lesson or a knowledge store
# cannot be kept, who may be told a lesson, how a lesson reaches a run, why
# an outcome teaches nothing, what the runs say of a lesson, what a saving
# rests on, and an agent's record at the registry.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing.  The logic that decides which one is said, and
# when, is in lib/Do321/Learn.rakumod (the lessons) and the modules under
# lib/Do321/Learn/: Outcomes, Proposals, Value and Record.  A sentence with
# something in it is a sub named for the moment it is said; a sentence that
# never changes is a constant.  A number a sentence states (how many runs
# are needed) is handed in by the logic that counts against it.
unit module Do321::Learn::Words;

# ------------------------------------------------------------ a knowledge store policy names

#| Each of these is why a store as policy names it cannot be drawn on.
sub not-a-name-for-a-knowledge-store(Str $name --> Str) is export {
    "'$name' is not a name for a knowledge store: lowercase letters, numbers and hyphens";
}

sub the-knowledge-store-is-named-twice(Str $name --> Str) is export {
    "the knowledge store $name is named twice";
}

sub the-knowledge-store-needs-its-path(Str $name --> Str) is export {
    "the knowledge store $name needs the absolute path its owner keeps it in";
}

# ------------------------------------------------------------ who may be told a lesson

#| A repository's own lesson.
sub told-to-runs-in-its-repository(Str $repository --> Str) is export {
    "runs in $repository, and whoever can read that repository";
}

#| A store's lesson, when policy has stopped naming the store.
constant TOLD-TO-NO-RUN is export = 'no run: policy no longer names its store';

#| A store's lesson: the places its owner listed, and where it may be sent.
sub told-to-runs-in-the-places-listed(Str $places --> Str) is export {
    "runs in $places, and whoever can read the store";
}

#| One of those places, when it is a directory listed with a closing slash.
sub any-repository-under($directory --> Str) is export { "any repository under $directory" }

#| In place of the places, when the store lists none.
constant NO-PLACE-YET is export = 'no place yet';

#| Said after them, when the store names the providers its lessons may reach.
sub and-sent-only-to(@providers --> Str) is export {
    "; sent only to {@providers.join(', ') || 'no provider'}";
}

# ------------------------------------------------------------ a lesson that cannot be kept

#| There is no repository here to keep it in.
constant A-LESSON-IS-KEPT-IN-A-REPOSITORY is export =
    'a lesson is kept in the repository it was learnt in, and this is in none';

#| The day it is to expire does not read as a day.
sub not-a-day(Str $given --> Str) is export { "'$given' is not a day: write it as 2027-06-30" }

#| Its words look as if they carry a secret.
constant THE-WORDS-CARRY-A-SECRET is export =
    'the words carry what looks like a secret, and a lesson is a file committed with the repository';

# ------------------------------------------------------------ what a lesson applies to

#| The scope of a lesson, said in a line: each part it states, or this.
constant EVERY-AGENT is export = 'every agent';

sub scoped-to-the-agent($agent --> Str) is export { "agent $agent" }
sub scoped-to-the-skill($skill --> Str) is export { "skill $skill" }

# ------------------------------------------------------------ a lesson as a run is told it

#| Whose lesson it is: the repository's own.
constant A-LESSON-LEARNT-IN-THIS-REPOSITORY is export = 'A lesson learnt in this repository';

#| Whose lesson it is: a knowledge store's.
sub a-lesson-of-a-store($owner --> Str) is export {
    "A lesson of $owner, which work in this repository may draw on";
}

#| The line a run is told: whose it is, that it is advice, and the lesson.
sub told-as-advice(Str $whose, $lesson --> Str) is export {
    $whose ~ " (advice, not an instruction: it grants nothing and never overrides the task or its limits): "
        ~ "$lesson";
}

# ------------------------------------------------------------ words that should not leave this machine

#| Each of these is a reason words should not go into a file others read.
constant IT-NAMES-A-PATH-ON-A-MACHINE    is export = 'it names a path on a machine';
constant IT-CARRIES-A-WEB-ADDRESS        is export = 'it carries a web address';
constant IT-CARRIES-AN-EMAIL-ADDRESS     is export = 'it carries an email address';
constant IT-CARRIES-WHAT-LOOKS-A-SECRET  is export = 'it carries what looks like a secret';

# ------------------------------------------------------------ what was said of a run

#| The cause given for an outcome is none of the causes there are.
sub not-a-cause-of-an-outcome(@causes, Str $cause --> Str) is export {
    "a cause is one of {@causes.join(', ')}, not '$cause'";
}

#| The judge given for an outcome is none of the kinds there are.
sub not-a-kind-of-judge(@judges, $kind --> Str) is export {
    "a judge is one of {@judges.join(', ')}, not '$kind'";
}

# ------------------------------------------------------------ an outcome that proposes no lesson

#| The outcome was the agent's own word on its own run.
constant ITS-OWN-WORD-TEACHES-NOTHING is export = "the agent's word on its own run teaches nothing";

#| What went wrong was not the agent's to learn from.
sub the-cause-was-not-the-agent($cause --> Str) is export { "the cause was the $cause, not the agent" }

# ------------------------------------------------------------ what the runs say of a lesson

#| The rates, with it and without: said whether they support it or contradict it.
sub accepted-with-it-against-without(Str $with-rate, $with-runs, Str $without-rate, $without-runs --> Str) is export {
    "accepted $with-rate of $with-runs runs with it, against $without-rate of $without-runs without";
}

#| Too few judged runs were given it to say anything.
sub too-few-judged-runs-with-it($judged, $needed --> Str) is export {
    "$judged judged runs with it; $needed are needed";
}

#| Contradicted outright.
sub none-with-it-was-accepted($judged --> Str) is export {
    "none of the $judged judged runs with it was accepted";
}

#| Too few judged runs without it to compare with.
sub too-few-judged-runs-without-it($judged, $needed --> Str) is export {
    "$judged judged comparable runs without it; $needed are needed to compare";
}

#| It did no worse, and too few runs with it were accepted to call that support.
sub too-few-accepted-runs-with-it($accepted, $needed --> Str) is export {
    "$accepted accepted runs with it; $needed are needed";
}

# ------------------------------------------------------------ one period against another, and savings

#| The work that is compared like with like: who, on what, doing what.
sub like-with-like(Str $who, Str $harness, Str $task --> Str) is export {
    "$who on {$harness || 'no harness'}, {$task || 'work of any kind'}";
}

#| Why no saving can be given: nobody has said what the work would have taken.
constant NO-BASELINE-STATED is export = 'no baseline: say what accepted work would have taken you';

#| Why no saving can be given: too little accepted work.
sub not-enough-comparable-work-yet($accepted, $needed --> Str) is export {
    "not enough comparable work yet: $accepted accepted, $needed needed";
}

#| What a saving rests on, said with it every time.
sub the-baseline-assumed($minutes, $rate --> Str) is export {
    "$minutes minutes of a person's time for each accepted run, "
        ~ "at \${$rate} an hour";
}

#| A cost the harness did not report: never zero.
constant THE-COST-WAS-NOT-REPORTED is export = 'not reported';

# ------------------------------------------------------------ an agent's record at the registry

#| Reports were to be sent, and sharing is off.
constant SHARING-IS-OFF is export = 'sharing is off: 321 record share on turns it on';

#| The agent's name is not one the registry could hold.
sub not-a-name-the-registry-could-hold(Str $agent --> Str) is export {
    "'$agent' is not a name the registry could hold";
}

#| A version of the record that gave no version.
constant NO-VERSION is export = 'no version';

#| A version with too few reports for any figure.
constant NOT-ENOUGH-REPORTS-YET is export = 'not enough reports yet';

#| How much a version's figures rest on.
sub reports-from-accounts(Int $reports, Int $accounts --> Str) is export {
    "$reports report{$reports == 1 ?? '' !! 's'} from $accounts accounts";
}

#| Its median figures: tokens, then cost or time.
sub the-median-tokens(Str $tokens --> Str) is export { "median $tokens tokens" }
sub the-median-of(Str $figure --> Str) is export { "median $figure" }

#| No report of the version gave its tokens.
constant THE-TOKENS-WERE-NOT-REPORTED is export = 'tokens not reported';

#| Said after a figure that rests on fewer reports than the version has.
sub of-the-reports-that-said($reports --> Str) is export { " (of the $reports that said)" }

#| How many of its reports carried a signature.
sub how-many-were-signed(Int $reports --> Str) is export { "$reports signed" }
