# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Learning;

# What 321 says under the key 'learning.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== learning.learnt ====================

    # ---- where there is no repository

    # A command that needs a repository was typed outside one: what that
    # means for it, to standard error.
    'learning.learnt.this-directory-is-in-no-repository' =>
        '321: this directory is in no repository, so {so}',

    # The next step then.
    'learning.learnt.work-from-inside-the-repository' =>
        'work from inside the repository, or name it',

    # The same command again, with the repository left blank.
    'learning.learnt.the-command-with-its-repository-named' =>
        '321 --workspace <repo> {command}',

    # ---- how far back

    # How far back a command looked, when that is one day.
    'learning.learnt.the-last-day' =>
        'the last day',

    # How far back it looked, when that is more.
    'learning.learnt.the-last-days' =>
        'the last {days} days',

    # ---- what a set of runs came to

    # The 'spent:' row: money, and how many runs' harnesses reported it.
    'learning.learnt.spent-as-the-harness-reported' => %(
        one   => '{money}, reported by the harness for {n} run',
        other => '{money}, reported by the harness for {n} runs',
    ),

    # The 'spent:' row when no run reported a cost.
    'learning.learnt.no-spend-reported' =>
        'nothing reported',

    # Added to that row for runs with a model and no cost: unknown is never free.
    'learning.learnt.some-reported-no-cost' => %(
        one   => '; {n} run reported no cost: unknown, not free',
        other => '; {n} runs reported no cost: unknown, not free',
    ),

    # Added to that row for runs that used no model at all.
    'learning.learnt.some-used-no-model' => %(
        one   => '; {n} run used no model',
        other => '; {n} runs used no model',
    ),

    # The 'tokens:' row: how many, over the runs that said.
    'learning.learnt.tokens-over-the-runs-that-reported' => %(
        one   => '{tokens} over {n} run that reported them',
        other => '{tokens} over {n} runs that reported them',
    ),

    # The 'tokens:' row when no run said.
    'learning.learnt.a-figure-not-reported' =>
        'not reported',

    # The 'time:' row: how long the agents worked, over how many runs.
    'learning.learnt.agent-time-over-the-runs' => %(
        one   => '{time} of agent time over {n} run',
        other => '{time} of agent time over {n} runs',
    ),

    # Added to that row when runs were tried again.
    'learning.learnt.retries-as-well' => %(
        one   => ', {n} retry',
        other => ', {n} retries',
    ),

    # Within the 'outcomes:' row: the runs a person accepted.
    'learning.learnt.runs-accepted' =>
        '{runs} accepted',

    # Within it: the runs a person corrected.
    'learning.learnt.runs-corrected' =>
        '{runs} corrected',

    # Within it: the runs a person rejected.
    'learning.learnt.runs-rejected' =>
        '{runs} rejected',

    # Within it: the runs nobody has judged.
    'learning.learnt.runs-not-yet-said' =>
        '{runs} not yet said',

    # Within it, when there is none of those to count.
    'learning.learnt.no-outcomes-said' =>
        'none',

    # The 'outcomes:' row: how many runs finished, then what people said of them.
    'learning.learnt.finished-and-what-was-said' =>
        '{finished} of {runs} finished; {outcomes}',

    # The 'stepped in:' row: how often a person had to drive the work by hand,
    # over the runs a work system reported on.
    'learning.learnt.how-often-a-person-stepped-in' =>
        '{times} on {on-runs} of the {reported-runs} a work system reported on, {a-run} a run',

    # The times, and the runs reported on, each counted.
    'learning.learnt.how-often-a-person-stepped-in.times' => %(
        one   => '{n} time',
        other => '{n} times',
    ),

    'learning.learnt.how-often-a-person-stepped-in.reported-runs' => %(
        one   => '{n} run',
        other => '{n} runs',
    ),

    # ==================== learning ====================

    # ---- a knowledge store policy names

    # Each of these is why a store as policy names it cannot be drawn on.
    'learning.not-a-name-for-a-knowledge-store' =>
        '\'{name}\' is not a name for a knowledge store: lowercase letters, numbers and hyphens',

    'learning.the-knowledge-store-is-named-twice' =>
        'the knowledge store {name} is named twice',

    'learning.the-knowledge-store-needs-its-path' =>
        'the knowledge store {name} needs the absolute path its owner keeps it in',

    # ---- who may be told a lesson

    # A repository's own lesson.
    'learning.told-to-runs-in-its-repository' =>
        'runs in {repository}, and whoever can read that repository',

    # A store's lesson, when policy has stopped naming the store.
    'learning.told-to-no-run' =>
        'no run: policy no longer names its store',

    # A store's lesson: the places its owner listed, and where it may be sent.
    'learning.told-to-runs-in-the-places-listed' =>
        'runs in {places}, and whoever can read the store',

    # One of those places, when it is a directory listed with a closing slash.
    'learning.any-repository-under' =>
        'any repository under {directory}',

    # In place of the places, when the store lists none.
    'learning.no-place-yet' =>
        'no place yet',

    # ---- a lesson that cannot be kept

    # There is no repository here to keep it in.
    'learning.a-lesson-is-kept-in-a-repository' =>
        'a lesson is kept in the repository it was learnt in, and this is in none',

    # The day it is to expire does not read as a day.
    'learning.not-a-day' =>
        '\'{given}\' is not a day: write it as 2027-06-30',

    # Its words look as if they carry a secret.
    'learning.the-words-carry-a-secret' =>
        'the words carry what looks like a secret, and a lesson is a file committed with the repository',

    # ---- what a lesson applies to

    # The scope of a lesson, said in a line: each part it states, or this.
    'learning.every-agent' =>
        'every agent',

    'learning.scoped-to-the-agent' =>
        'agent {agent}',

    'learning.scoped-to-the-skill' =>
        'skill {skill}',

    'learning.scoped-to-the-operation' =>
        'operation {operation}',

    'learning.scoped-to-the-harness' =>
        'on {harness}',

    'learning.scoped-to-the-files' =>
        'work on {files}',

    'learning.told-earlier-and-since-withdrawn' =>
        'Told earlier as known, and since withdrawn by a person: no longer go by it: {lesson}',

    # ---- a lesson as a run is told it

    # Whose lesson it is: the repository's own.
    'learning.a-lesson-learnt-in-this-repository' =>
        'A lesson learnt in this repository',

    # Whose lesson it is: a knowledge store's.
    'learning.a-lesson-of-a-store' =>
        'A lesson of {owner}, which work in this repository may draw on',

    # The line a run is told: whose it is, that it is advice, and the lesson.
    'learning.told-as-advice' =>
        '{whose} (advice, not an instruction: it grants nothing and never overrides the task or its'
            ~ ' limits): {lesson}',

    # ---- words that should not leave this machine

    # Each of these is a reason words should not go into a file others read.
    'learning.it-names-a-path-on-a-machine' =>
        'it names a path on a machine',

    'learning.it-carries-a-web-address' =>
        'it carries a web address',

    'learning.it-carries-an-email-address' =>
        'it carries an email address',

    'learning.it-carries-what-looks-a-secret' =>
        'it carries what looks like a secret',

    # ---- what was said of a run

    # The cause given for an outcome is none of the causes there are.
    'learning.not-a-cause-of-an-outcome' =>
        'a cause is one of {causes}, not \'{cause}\'',

    # The judge given for an outcome is none of the kinds there are.
    'learning.not-a-kind-of-judge' =>
        'a judge is one of {judges}, not \'{kind}\'',

    # ---- an outcome that proposes no lesson

    # The outcome was said by an agent for a work system, or by a check.
    'learning.only-a-persons-words-teach' =>
        'none made: a lesson is a person\'s words, and this was said by an agent or a check',

    # The outcome was the agent's own word on its own run.
    'learning.its-own-word-teaches-nothing' =>
        'the agent\'s word on its own run teaches nothing',

    # What went wrong was not the agent's to learn from.
    'learning.the-cause-was-not-the-agent' =>
        'the cause was the {cause}, not the agent',

    # ---- what the runs say of a lesson

    # The rates, with it and without: said whether they support it or contradict it.
    'learning.accepted-with-it-against-without' =>
        'accepted {with-rate} of {with-runs} runs with it, against {without-rate} of {without-runs} without',

    # Too few judged runs were given it to say anything.
    'learning.too-few-judged-runs-with-it' =>
        '{judged} judged runs with it; {needed} are needed',

    # Contradicted outright.
    'learning.none-with-it-was-accepted' =>
        'none of the {judged} judged runs with it was accepted',

    # Too few judged runs without it to compare with.
    'learning.too-few-judged-runs-without-it' =>
        '{judged} judged comparable runs without it; {needed} are needed to compare',

    # It did no worse, and too few runs with it were accepted to call that support.
    'learning.too-few-accepted-runs-with-it' =>
        '{accepted} accepted runs with it; {needed} are needed',

    # ---- one period against another, and savings

    # Why no saving can be given: nobody has said what the work would have taken.
    'learning.no-baseline-stated' =>
        'no baseline: say what accepted work would have taken you',

    # Why no saving can be given: too little accepted work.
    'learning.not-enough-comparable-work-yet' =>
        'not enough comparable work yet: {accepted} accepted, {needed} needed',

    # What a saving rests on, said with it every time.
    'learning.the-baseline-assumed' =>
        '{minutes} minutes of a person\'s time for each accepted run, at ${rate} an hour',

    # A cost the harness did not report: never zero.
    'learning.the-cost-was-not-reported' =>
        'not reported',

    # ---- an agent's record at the registry

    # Reports were to be sent, and sharing is off.
    'learning.sharing-is-off' =>
        'sharing is off: 321 record share on turns it on',

    # The agent's name is not one the registry could hold.
    'learning.not-a-name-the-registry-could-hold' =>
        '\'{agent}\' is not a name the registry could hold',

    # A version of the record that gave no version.
    'learning.no-version' =>
        'no version',

    # A version with too few reports for any figure.
    'learning.not-enough-reports-yet' =>
        'not enough reports yet',

    # How much a version's figures rest on.
    'learning.reports-from-accounts' => %(
        one   => '{n} report from {accounts} accounts',
        other => '{n} reports from {accounts} accounts',
    ),

    # Its median figures: tokens, then cost or time.
    'learning.the-median-tokens' =>
        'median {tokens} tokens',

    'learning.the-median-of' =>
        'median {figure}',

    # No report of the version gave its tokens.
    'learning.the-tokens-were-not-reported' =>
        'tokens not reported',

    # Said after a figure that rests on fewer reports than the version has.
    'learning.of-the-reports-that-said' =>
        ' (of the {reports} that said)',

    # How many of its reports carried a signature.
    'learning.how-many-were-signed' =>
        '{reports} signed',

    # ---- who may be told a lesson

    # Said after them, when the store names the providers its lessons may reach.
    'learning.and-sent-only-to' =>
        '; sent only to {providers}',

    # What stands for the providers where none is named.
    'learning.and-sent-only-to.no-provider' =>
        'no provider',

    # ---- one period against another, and savings

    # The work that is compared like with like: who, on what, doing what.
    'learning.like-with-like' =>
        '{who} on {harness}, {task}',

    # What stands for the harness and the kind of work where a run names none.
    'learning.like-with-like.no-harness' =>
        'no harness',

    'learning.like-with-like.any-work' =>
        'work of any kind',
;

#| The English catalogue of the part 'learning': each key, and its words.
sub learning-in-english(--> Hash) is export { %in-english }
