# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 lessons` says, in its own words.  The sentences live here, apart
# from the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/CLI/Command/Lessons.rakumod decides which one is said,
# and when.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  A command a
# person can type as it stands ('321 lessons') stays beside the logic it
# leads to; one with a blank to fill in is here.
unit module Do321::CLI::Command::Lessons::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ a word it does not know

#| The word after `321 lessons` is none of the things it can be asked.
sub not-a-lessons-word(Str $word --> Str) is export {
    "it is add, show, keep, revert, remove or review, not '$word'";
}

# ------------------------------------------------------------ where there is no repository

#| Why nothing but the list can be asked outside a repository.
constant NOWHERE-TO-KEEP-A-LESSON is export = 'there is nowhere to keep a lesson';

#| The title of the list outside a repository.
constant NO-REPOSITORY-HERE is export = 'no repository here';

#| Under that title: where lessons live, and that this is not such a place.
constant WHERE-A-LESSON-IS-KEPT is export =
    'A lesson is kept in the repository it was learnt in, as a file under .321/lessons, '
        ~ 'and is told to work there. This directory is in no repository.';

#| The next step then.
constant SEE-A-REPOSITORYS-LESSONS is export = 'see a repository\'s lessons';

#| How the lessons of a repository are asked for from outside it.
constant LESSONS-OF-A-NAMED-REPOSITORY is export = '321 --workspace <repo> lessons';

# ------------------------------------------------------------ the lessons here

#| The title of the list: how many lessons are this repository's own.
sub lessons-kept-in(Int $lessons, Str $place --> Str) is export {
    ($lessons ?? many-of($lessons, 'lesson') !! 'none yet') ~ " in $place";
}

#| Added to that title when knowledge stores lend it more.
sub more-it-may-draw-on(Int $lessons --> Str) is export { ", $lessons more it may draw on" }

#| Before a lesson's scope in its line, when a knowledge store owns it.
sub of-its-owner($owner --> Str) is export { "of {$owner}; " }

#| A lesson's line: what it applies to, and how many runs were given it.
sub applied-to-runs(Str $scope, Int $runs --> Str) is export {
    "$scope; applied to {many-of($runs, 'run')}" ~ ($runs ?? ' here' !! '');
}

#| The row of a knowledge store this repository may draw on.
sub a-store-it-may-draw-on(Str $kept-in --> Str) is export {
    "a knowledge store this repository may draw on, kept in {$kept-in}";
}

#| Added to that row when the store says which providers its lessons may reach.
sub placed-only-on(@providers --> Str) is export {
    "; a run told its lessons is placed only on {@providers.join(', ') || 'no provider'}";
}

#| The step offered when one agent has enough kept lessons here to make a skill.
sub enough-kept-to-make-a-skill(Int $lessons, Str $agent --> Str) is export {
    "$lessons lessons $agent learnt here are kept: "
        ~ 'make them a skill of yours, to use anywhere';
}

#| The next step under a list with lessons in it.
constant SEE-WHETHER-ONE-HELPS is export = 'see whether one helps: the runs with it against the runs without';

#| The next step under an empty list.
constant ADD-ONE-TO-TRY is export = 'add one; it is tried from the next run here that it applies to';

#| How one is added for an agent, with the agent and the words left blank.
constant HOW-TO-ADD-ONE-FOR-AN-AGENT is export = '321 lessons add --agent <agent> <what was learnt...>';

# ------------------------------------------------------------ letting the runs move them

#| The 'the runs:' row of a review that moved nothing.
sub no-lesson-has-enough-judged-runs(Int $min-sample --> Str) is export {
    "no lesson on trial here has $min-sample judged runs either way yet; "
        ~ "a person's keep or revert is never moved";
}

#| The title of a review: how many lessons the runs moved.
sub how-many-lessons-moved(Int $lessons --> Str) is export {
    $lessons ?? many-of($lessons, 'lesson') ~ ' moved' !! 'nothing moved';
}

#| The next step after a review, and after a keep or a revert.
constant SEE-THEM-ALL is export = 'see them all';

# ------------------------------------------------------------ adding one

#| An option of `lessons add` was the last word, with nothing after it.
sub the-option-needs-a-value($option --> Str) is export { "$option needs a value" }

#| A word beginning -- that `lessons add` does not take.
sub add-does-not-take($option --> Str) is export {
    "add takes --agent, --skill, --to, --expires, --from, --when and --because, not '$option'";
}

#| `lessons add` was asked with no words to keep.
constant SAY-WHAT-WAS-LEARNT is export = 'say what was learnt: 321 lessons add [--agent NAME] <words...>';

#| --to named a knowledge store whose directory is gone.
sub the-directory-it-is-kept-in-is-missing(Str $store, $path --> Str) is export {
    "the directory $store is kept in is not there: {$path}";
}

#| --to named a knowledge store that does not lend to this repository.
sub the-store-does-not-list-this-repository(Str $store --> Str) is export {
    "$store does not list this repository among the places that may draw on it, "
        ~ "so nothing learnt here is kept there";
}

#| --to named a knowledge store policy has never heard of.
sub policy-names-no-such-store(Str $store --> Str) is export { "policy names no knowledge store called '$store'" }

#| The next step when a knowledge store cannot be kept in.
constant SEE-WHAT-IT-MAY-DRAW-ON is export = 'see what this repository may draw on';

#| The words were refused, as when they hold a secret: why, to standard error.
sub nothing-was-kept($why --> Str) is export { "321: nothing was kept: $why" }

#| The next step then.
constant SAY-IT-AGAIN-WITHOUT-THE-SECRET is export = 'say it again without the secret';

#| How a lesson is added, with its words left blank.
constant HOW-TO-ADD-A-LESSON is export = '321 lessons add [--agent NAME] <words...>';

#| Ends the 'applies to:' row of a lesson a knowledge store owns.
sub wherever-it-is-drawn-on($owner --> Str) is export { ", wherever $owner is drawn on" }

#| Ends the 'applies to:' row of a lesson that is this repository's own.
sub in-this-repository(Str $place --> Str) is export { ", in $place" }

#| Which runs a lesson on trial is given to, when a knowledge store owns it.
constant RUNS-THAT-MAY-DRAW-ON-IT is export = 'that may draw on it';

#| Which runs a lesson on trial is given to, when it is this repository's own.
constant RUNS-HERE is export = 'here';

#| The 'state:' row of a lesson just added.
sub on-trial-for-runs(Str $which-runs --> Str) is export {
    'on trial: runs ' ~ $which-runs
        ~ ' that it applies to are given it as advice, and record that they were';
}

#| The 'kept in:' row of a lesson added to a knowledge store.
sub kept-in-a-stores-own(Str $file, $owner --> Str) is export {
    "$file, which is {$owner}'s own; 321 commits nothing";
}

#| The 'kept in:' row of a lesson added to this repository.
sub kept-in-this-repositorys-own(Str $file --> Str) is export {
    "$file, this repository's own; it reaches the people who work here "
        ~ "when it is committed, and 321 commits nothing";
}

#| The label of the row that says who a lesson may be told to.
constant WHO-MAY-BE-TOLD is export = 'who may be told:';

#| The 'until:' row of a lesson added with --expires.
sub until-then-no-longer($expires --> Str) is export { "$expires; after that no run is told it" }

#| The next step after adding one.
constant AFTER-A-FEW-RUNS-SEE-WHETHER-IT-HELPS is export = 'after a few runs, see whether it helps';

# ------------------------------------------------------------ one lesson, by its id

#| Show, keep, revert and remove were asked without naming a lesson.
sub say-which-lesson-to(Str $verb --> Str) is export { "say which lesson: 321 lessons $verb ID" }

#| No lesson within reach has that id: said to standard error.
sub no-lesson-is-called(Str $place, Str $id --> Str) is export {
    "321: no lesson in $place, "
        ~ "or in a knowledge store it may draw on, is called '$id'";
}

#| The next step then.
constant SEE-THE-ONES-THERE-ARE is export = 'see the ones there are';

#| Ends the 'state:' row of a lesson that has an expiry still to come.
sub until-it-expires($expires --> Str) is export { ", until $expires" }

#| The 'state:' row of a lesson whose expiry has passed.
sub expired-and-told-to-no-run($state, $expires --> Str) is export {
    "$state, and expired on {$expires}: no run is told it";
}

#| The 'owner:' row: who owns a lesson, and what kind of owner that is.
sub its-owner-in-words(Str $owner, Bool :$a-knowledge-store --> Str) is export {
    $owner ~ ($a-knowledge-store ?? ', a knowledge store' !! ', this repository');
}

#| The 'label:' row: a lesson is confidential, and so is what is made of it.
sub labelled-to-its-owner(Str $label --> Str) is export {
    $label ~ ' to its owner; '
        ~ 'what is made from it stays so unless a person makes a shared skill of it';
}

#| The 'came from:' row of a lesson a person added from a run.
sub came-from-the-run($run --> Str) is export { "run $run" }

#| The 'came from:' row of a lesson a person simply said.
constant CAME-FROM-A-PERSON is export = 'a person';

#| The 'came from:' row of a lesson made of a person's steer of a run.
sub what-a-person-had-to-tell-run($run --> Str) is export { "what a person had to tell run $run" }

#| The 'came from:' row of a lesson made of the outcome a run was given.
sub what-was-said-of-run($run --> Str) is export { "what was said of run $run" }

#| Added to those, where the run's harness is known.
sub run-on-the-harness($harness --> Str) is export { ", run on $harness" }

#| The 'evidence:' row while the runs are too few to compare.
sub too-few-runs-to-say($runs, Int $min-sample --> Str) is export {
    "applied to {many-of($runs, 'run')}; $min-sample with it and $min-sample comparable "
        ~ "without are needed before anything can be said";
}

#| How many of a set of runs finished, within the 'evidence:' row.
sub percent-finished($percent --> Str) is export { $percent ~ '% finished' }

#| What a set of runs cost at the median, within the 'evidence:' row.
sub median-cost(Str $money --> Str) is export { 'median ' ~ $money }

#| The same, where no run reported a cost.
constant COST-UNKNOWN is export = 'cost unknown';

#| The first half of the 'evidence:' row: the runs that were given the lesson.
sub runs-with-it($runs, Str $rate, Str $cost, Str $median-time --> Str) is export {
    "with it: $runs runs, $rate, $cost, median {$median-time}.";
}

#| The second half: the comparable runs that were not.
sub runs-without-it($runs, Str $rate, Str $cost, Str $median-time --> Str) is export {
    "Without: $runs runs, $rate, $cost, median {$median-time}.";
}

#| The label of the row that says what the judged runs make of a lesson.
constant THE-RUNS-SAY is export = 'the runs say:';

#| One decision in the 'decided:' row: what the lesson became, who said so, and when.
sub a-decision-in-words($state, $by, $at --> Str) is export { "$state by {$by // 'a person'}, $at" }

#| The 'mind:' row under the evidence: what the comparison cannot show.
constant NOT-A-CONTROLLED-TRIAL is export =
    'the runs are not a controlled trial: other things may differ between them';

#| The next step under `321 lessons show`: the decision is a person's.
constant YOURS-TO-SAY is export = 'yours to say';

#| The two commands that decide it.
sub keep-it-or-revert-it($id --> Str) is export { "321 lessons keep $id    or    321 lessons revert $id" }

# ------------------------------------------------------------ keeping, reverting, removing

#| The 'now:' row after `321 lessons keep`.
constant NOW-KEPT-AND-STILL-GIVEN is export = 'kept: it goes on being given to the runs here that it applies to';

#| The 'now:' row after `321 lessons revert`.
constant NOW-REVERTED-AND-ON-RECORD is export =
    'reverted: no run is given it; it stays on record, and keep puts it back';

#| The 'runs:' row after a removal: the record of past runs is not rewritten.
constant THE-RUNS-GIVEN-IT-STILL-SAY-SO is export = 'the runs that were given it still say so';

#| The 'mind:' row after a removal: Git remembers a committed file.
constant ITS-HISTORY-STILL-HOLDS-IT is export =
    'where its file was committed, the history of that repository still holds it';

#| The next step after a removal.
constant SEE-WHICH-LESSONS-ARE-LEFT is export = 'see what is left';
