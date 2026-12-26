# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Lessons;

# What 321 says under the key 'lessons.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== lessons ====================

    # ---- a word it does not know

    # The word after `321 lessons` is none of the things it can be asked.
    'lessons.not-a-lessons-word' =>
        'it is add, show, why, scope, keep, revert, restore, remove or review, not \'{word}\'',

    # ---- where there is no repository

    # Why nothing but the list can be asked outside a repository.
    'lessons.nowhere-to-keep-a-lesson' =>
        'there is nowhere to keep a lesson',

    # The title of the list outside a repository.
    'lessons.no-repository-here' =>
        'no repository here',

    # Under that title: where lessons live, and that this is not such a place.
    'lessons.where-a-lesson-is-kept' =>
        'A lesson is kept in the repository it was learnt in, as a file under .321/lessons, and is told'
            ~ ' to work there. This directory is in no repository.',

    # The next step then.
    'lessons.see-a-repositorys-lessons' =>
        'see a repository\'s lessons',

    # How the lessons of a repository are asked for from outside it.
    'lessons.lessons-of-a-named-repository' =>
        '321 --workspace <repo> lessons',

    # ---- the lessons here

    # The title of the list: how many lessons are this repository's own.
    'lessons.lessons-kept-in' => %(
        zero  => 'none yet in {place}',
        one   => '{n} lesson in {place}',
        other => '{n} lessons in {place}',
    ),

    # Added to that title when knowledge stores lend it more.
    'lessons.more-it-may-draw-on' =>
        ', {lessons} more it may draw on',

    # Before a lesson's scope in its line, when a knowledge store owns it.
    'lessons.of-its-owner' =>
        'of {owner}; ',

    # A lesson's line: what it applies to, and how many runs were given it.
    'lessons.applied-to-runs' => %(
        zero  => '{scope}; applied to 0 runs',
        one   => '{scope}; applied to {n} run here',
        other => '{scope}; applied to {n} runs here',
    ),

    # The row of a knowledge store this repository may draw on.
    'lessons.a-store-it-may-draw-on' =>
        'a knowledge store this repository may draw on, kept in {kept-in}',

    # The step offered when one agent has enough kept lessons here to make a skill.
    'lessons.enough-kept-to-make-a-skill' =>
        '{lessons} lessons {agent} learnt here are kept: make them a skill of yours, to use anywhere',

    # The next step under a list with lessons in it.
    'lessons.see-whether-one-helps' =>
        'see whether one helps: the runs with it against the runs without',

    # The next step under an empty list.
    'lessons.add-one-to-try' =>
        'add one; it is tried from the next run here that it applies to',

    # How one is added for an agent, with the agent and the words left blank.
    'lessons.how-to-add-one-for-an-agent' =>
        '321 lessons add --agent <agent> <what was learnt...>',

    # ---- letting the runs move them

    # The 'the runs:' row of a review that moved nothing.
    'lessons.no-lesson-has-enough-judged-runs' =>
        'no lesson on trial here has {min-sample} judged runs either way yet; a person\'s keep or revert'
            ~ ' is never moved',

    # The title of a review: how many lessons the runs moved.
    'lessons.how-many-lessons-moved' => %(
        zero  => 'nothing moved',
        one   => '{n} lesson moved',
        other => '{n} lessons moved',
    ),

    # The next step after a review, and after a keep or a revert.
    'lessons.see-them-all' =>
        'see them all',

    # ---- which work a lesson reaches: why, scope and restore

    'lessons.reach-does-not-take' =>
        'it takes --agent, --skill, --operation, --harness and --path, each with a value, not \'{option}\'',

    # The summary beside the title of `lessons why`.
    'lessons.told-of-in-reach' =>
        '{told} told of {in-reach} in reach',

    'lessons.the-work-asked-of' =>
        'the work:',

    'lessons.work-that-names-nothing' =>
        'any agent, and no file or operation in particular',

    'lessons.none-in-reach' =>
        'No lesson is kept here, or in a store this repository may draw on.',

    'lessons.is-told' =>
        'told',

    'lessons.is-left-out' =>
        'left out, {why}',

    # Why a lesson in reach is not told to a piece of work (LEFT-OUT-BECAUSE).
    'lessons.left-out.reverted' =>
        'a person or the runs reverted it',

    'lessons.left-out.expired' =>
        'its time ran out',

    'lessons.left-out.another-agent' =>
        'it is for another agent',

    'lessons.left-out.another-skill' =>
        'it is for a skill this work does not have',

    'lessons.left-out.another-operation' =>
        'it is for another operation',

    'lessons.left-out.other-files' =>
        'it is for files this work does not name',

    'lessons.left-out.over-the-cap' =>
        'it is for this work, and more are than one run is told',

    'lessons.learnt-on-another-harness' =>
        ' (learnt on {harness}: worth checking again here)',

    'lessons.say-what-a-lesson-is-for' =>
        'say what a lesson is for',

    'lessons.say-what-it-is-for' =>
        'say what it is for: --path, --operation, --agent or --skill, or --everywhere',

    'lessons.for-example' =>
        'for example',

    'lessons.see-which-work-is-told-it' =>
        'see which work is told it',

    'lessons.is-not-reverted' =>
        '{id} is {state}, not reverted: there is nothing to restore',

    'lessons.now-restored' =>
        '{state}, as it was before it was reverted, and told again to the work it is for',

    # ---- adding one

    # An option of `lessons add` was the last word, with nothing after it.
    'lessons.the-option-needs-a-value' =>
        '{option} needs a value',

    # A word beginning -- that `lessons add` does not take.
    'lessons.add-does-not-take' =>
        'add takes --agent, --skill, --path, --operation, --to, --expires, --from, --when and --because, '
        ~ 'not \'{option}\'',

    # `lessons add` was asked with no words to keep.
    'lessons.say-what-was-learnt' =>
        'say what was learnt: 321 lessons add [--agent NAME] <words...>',

    # --to named a knowledge store whose directory is gone.
    'lessons.the-directory-it-is-kept-in-is-missing' =>
        'the directory {store} is kept in is not there: {path}',

    # --to named a knowledge store that does not lend to this repository.
    'lessons.the-store-does-not-list-this-repository' =>
        '{store} does not list this repository among the places that may draw on it, so nothing learnt'
            ~ ' here is kept there',

    # --to named a knowledge store policy has never heard of.
    'lessons.policy-names-no-such-store' =>
        'policy names no knowledge store called \'{store}\'',

    # The next step when a knowledge store cannot be kept in.
    'lessons.see-what-it-may-draw-on' =>
        'see what this repository may draw on',

    # The words were refused, as when they hold a secret: why, to standard error.
    'lessons.nothing-was-kept' =>
        '321: nothing was kept: {why}',

    # The next step then.
    'lessons.say-it-again-without-the-secret' =>
        'say it again without the secret',

    # How a lesson is added, with its words left blank.
    'lessons.how-to-add-a-lesson' =>
        '321 lessons add [--agent NAME] <words...>',

    # Ends the 'applies to:' row of a lesson a knowledge store owns.
    'lessons.wherever-it-is-drawn-on' =>
        ', wherever {owner} is drawn on',

    # Ends the 'applies to:' row of a lesson that is this repository's own.
    'lessons.in-this-repository' =>
        ', in {place}',

    # Which runs a lesson on trial is given to, when a knowledge store owns it.
    'lessons.runs-that-may-draw-on-it' =>
        'that may draw on it',

    # Which runs a lesson on trial is given to, when it is this repository's own.
    'lessons.runs-here' =>
        'here',

    # The 'state:' row of a lesson just added.
    'lessons.on-trial-for-runs' =>
        'on trial: runs {which-runs} that it applies to are given it as advice, and record that they were',

    # The 'kept in:' row of a lesson added to a knowledge store.
    'lessons.kept-in-a-stores-own' =>
        '{file}, which is {owner}\'s own; 321 commits nothing',

    # The 'kept in:' row of a lesson added to this repository.
    'lessons.kept-in-this-repositorys-own' =>
        '{file}, this repository\'s own; it reaches the people who work here when it is committed, and'
            ~ ' 321 commits nothing',

    # The label of the row that says who a lesson may be told to.
    'lessons.who-may-be-told' =>
        'who may be told:',

    # The 'until:' row of a lesson added with --expires.
    'lessons.until-then-no-longer' =>
        '{expires}; after that no run is told it',

    # The next step after adding one.
    'lessons.after-a-few-runs-see-whether-it-helps' =>
        'after a few runs, see whether it helps',

    # ---- one lesson, by its id

    # Show, keep, revert and remove were asked without naming a lesson.
    'lessons.say-which-lesson-to' =>
        'say which lesson: 321 lessons {verb} ID',

    # No lesson within reach has that id: said to standard error.
    'lessons.no-lesson-is-called' =>
        '321: no lesson in {place}, or in a knowledge store it may draw on, is called \'{id}\'',

    # The next step then.
    'lessons.see-the-ones-there-are' =>
        'see the ones there are',

    # Ends the 'state:' row of a lesson that has an expiry still to come.
    'lessons.until-it-expires' =>
        ', until {expires}',

    # The 'state:' row of a lesson whose expiry has passed.
    'lessons.expired-and-told-to-no-run' =>
        '{state}, and expired on {expires}: no run is told it',

    # The 'owner:' row: who owns a lesson, and what kind of owner that is.
    'lessons.its-owner-in-words.a-knowledge-store' =>
        '{owner}, a knowledge store',

    # The 'owner:' row: who owns a lesson, and what kind of owner that is.
    'lessons.its-owner-in-words.not-a-knowledge-store' =>
        '{owner}, this repository',

    # The 'label:' row: a lesson is confidential, and so is what is made of it.
    'lessons.labelled-to-its-owner' =>
        '{label} to its owner; what is made from it stays so unless a person makes a shared skill of it',

    # The 'came from:' row of a lesson a person added from a run.
    'lessons.came-from-the-run' =>
        'run {run}',

    # The 'came from:' row of a lesson a person simply said.
    'lessons.came-from-a-person' =>
        'a person',

    # The 'came from:' row of a lesson made of a person's steer of a run.
    'lessons.what-a-person-had-to-tell-run' =>
        'what a person had to tell run {run}',

    # The 'came from:' row of a lesson made of the outcome a run was given.
    'lessons.what-was-said-of-run' =>
        'what was said of run {run}',

    # Added to those, where the run's harness is known.
    'lessons.run-on-the-harness' =>
        ', run on {harness}',

    # The 'evidence:' row while the runs are too few to compare.
    'lessons.too-few-runs-to-say' => %(
        one   => 'applied to {n} run; {min-sample} with it and {min-sample} comparable without are needed before'
            ~ ' anything can be said',
        other => 'applied to {n} runs; {min-sample} with it and {min-sample} comparable without are needed before'
            ~ ' anything can be said',
    ),

    # How many of a set of runs finished, within the 'evidence:' row.
    'lessons.percent-finished' =>
        '{percent}% finished',

    # What a set of runs cost at the median, within the 'evidence:' row.
    'lessons.median-cost' =>
        'median {money}',

    # The same, where no run reported a cost.
    'lessons.cost-unknown' =>
        'cost unknown',

    # The first half of the 'evidence:' row: the runs that were given the lesson.
    'lessons.runs-with-it' =>
        'with it: {runs} runs, {rate}, {cost}, median {median-time}.',

    # The second half: the comparable runs that were not.
    'lessons.runs-without-it' =>
        'Without: {runs} runs, {rate}, {cost}, median {median-time}.',

    # The label of the row that says what the judged runs make of a lesson.
    'lessons.the-runs-say' =>
        'the runs say:',

    # One decision in the 'decided:' row: what the lesson became, who said so, and when.
    'lessons.a-decision-in-words' =>
        '{state} by {by}, {at}',

    # Who decided, where the decision does not say.
    'lessons.a-decision-in-words.a-person' =>
        'a person',

    # The 'counted:' row: the runs a lesson was for, was told to, and what was said of them.
    'lessons.its-runs-counted-apart' =>
        'for {eligible} run(s), told to {told}, {judged} of those judged and {accepted} accepted; '
        ~ 'told is not followed, and only a paired comparison shows a benefit (321 bench compare)',

    # The 'mind:' row under the evidence: what the comparison cannot show.
    'lessons.not-a-controlled-trial' =>
        'the runs are not a controlled trial: other things may differ between them',

    # The next step under `321 lessons show`: the decision is a person's.
    'lessons.yours-to-say' =>
        'yours to say',

    # The two commands that decide it.
    'lessons.keep-it-or-revert-it' =>
        '321 lessons keep {id}    or    321 lessons revert {id}',

    # ---- keeping, reverting, removing

    # The 'now:' row after `321 lessons keep`.
    'lessons.now-kept-and-still-given' =>
        'kept: it goes on being given to the runs here that it applies to',

    # The 'now:' row after `321 lessons revert`.
    'lessons.now-reverted-and-on-record' =>
        'reverted: no run is given it; it stays on record, and keep puts it back',

    # The 'runs:' row after a removal: the record of past runs is not rewritten.
    'lessons.the-runs-given-it-still-say-so' =>
        'the runs that were given it still say so',

    # The 'mind:' row after a removal: Git remembers a committed file.
    'lessons.its-history-still-holds-it' =>
        'where its file was committed, the history of that repository still holds it',

    # The next step after a removal.
    'lessons.see-which-lessons-are-left' =>
        'see what is left',

    # ---- the lessons here

    # Added to that row when the store says which providers its lessons may reach.
    'lessons.placed-only-on' =>
        '; a run told its lessons is placed only on {providers}',

    # What stands for the providers where the store names none.
    'lessons.placed-only-on.no-provider' =>
        'no provider',
;

#| The English catalogue of the part 'lessons': each key, and its words.
sub lessons-in-english(--> Hash) is export { %in-english }
