# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Value;

# What 321 says under the key 'value.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== value ====================

    # `--days` with nothing after it, or with something that is no number.
    'value.days-takes-a-number-of-days' =>
        '--days takes a number of days',

    # `--minutes` with nothing after it, or with something that is no number.
    'value.minutes-takes-a-number' =>
        '--minutes takes a number',

    # `--rate` with nothing after it, or with something that is no number.
    'value.rate-takes-dollars-an-hour' =>
        '--rate takes dollars an hour, as a number',

    # `--agent` with no name after it.
    'value.say-which-agent' =>
        'say which agent',

    # A word `321 value` does not know, said back with the ones it does.
    'value.value-does-not-take' =>
        'it takes --days N, --agent NAME, --here, --json and --brief, not \'{word}\'',

    # `--here` typed where there is no repository to add the runs of.
    'value.no-runs-here-to-add-up' =>
        'there are no runs here to add up',

    # `321 value baseline` without both of its figures.
    'value.what-a-baseline-takes' =>
        'a baseline is --minutes N (a person\'s time for one accepted run) and --rate DOLLARS (an hour of it)',

    # The title's word once the baseline is kept.
    'value.the-baseline-is-set' =>
        'set',

    # The baseline just set, read back to the person who set it.
    'value.the-baseline-in-words' =>
        '{minutes} minutes of a person\'s time for each accepted run, at ${rate} an hour',

    # Whose figure the baseline is: said so nobody takes it for a measurement.
    'value.the-baseline-is-your-own-estimate' =>
        'your own estimate; every savings figure says it rests on it',

    # The next step once a baseline is set.
    'value.see-what-the-work-cost-and-saved' =>
        'see what the work has cost and saved',

    # The whole screen when no run of the period left a receipt.
    'value.no-runs-with-a-receipt' =>
        'No runs with a receipt in that time.',

    # The next step when there is nothing to add up yet.
    'value.ask-an-agent-for-something' =>
        'ask an agent for something',

    # How many of the finished runs got there in one attempt.
    'value.needed-one-attempt' =>
        '{first-try} of {finished} finished runs needed one attempt',

    # How many runs were told a lesson learnt where they worked.
    'value.runs-given-lessons' => %(
        zero  => 'no run was given a lesson yet',
        one   => '{n} run were given lessons learnt where they worked',
        other => '{n} runs were given lessons learnt where they worked',
    ),

    # What the estimate rests on: the person's own baseline, and how it is counted.
    'value.what-the-saving-rests-on' =>
        '{assumption}; only accepted work is counted, and everything spent is set against it',

    # No estimate is made, and why: never a figure nobody can stand behind.
    'value.no-saving-estimated' =>
        'none estimated: {why}',

    # The heading over the comparison.
    'value.compared-with-the-days-before' =>
        'compared with the {days} days before',

    # Neither period has enough like work to compare; said with what it needs.
    'value.nothing-comparable-yet' =>
        '  nothing comparable yet: that needs {minimum-sample} finished runs of one agent, harness and'
            ~ ' kind of work in each period',

    # Said only of acceptance and stepping in: shorter and cheaper are not better.
    'value.and-that-is-better' =>
        ', better',

    # The same, the other way.
    'value.and-that-is-worse' =>
        ', worse',

    # The line under the comparison, so nobody reads speed as quality.
    'value.time-and-cost-say-nothing' =>
        '  time and cost say nothing of whether the work was right; acceptance does',

    # A group whose runs used a model and none reported what it cost.
    'value.the-cost-is-unknown' =>
        'cost unknown',

    # A group whose runs used no model, so there was nothing to cost.
    'value.no-model-was-used' =>
        'no model',

    # How many of the runs somebody gave an outcome were accepted.
    'value.accepted-of-those-said' =>
        '{accepted} accepted of {said} said',

    # A group nobody has said an outcome for.
    'value.outcomes-not-said' =>
        'outcomes not said',

    # First, while no baseline is set: savings have nothing to rest on.
    'value.say-what-accepted-work-would-have-taken' =>
        'say what accepted work would have taken you, and savings can be estimated',

    # Then, while some run has no outcome said of it.
    'value.say-what-came-of-a-run' =>
        'say what came of a run, so it can be counted',

    # Last, when there is nothing left to say: the figures behind the screen.
    'value.the-whole-calculation-for-a-program' =>
        'the whole calculation, for a program',

    # An option of `321 outcome` with nothing after it.
    'value.takes-as-one-value' =>
        '{flag} takes {what}, as one value',

    # An option that counts, with something after it that is no whole number.
    'value.takes-a-whole-number' =>
        '{flag} takes {what}, a whole number',

    # What `--met` takes, as the sentences above say it.
    'value.a-condition-that-held' =>
        'a condition that held',

    # What `--unmet` takes.
    'value.a-condition-that-did-not' =>
        'a condition that did not',

    # What `--rework` takes.
    'value.what-is-still-to-do' =>
        'what is still to do',

    # What `--steer` takes.
    'value.what-the-person-told-the-run' =>
        'what the person told the run',

    # What `--steered` takes.
    'value.how-many-times-a-person-steered-it' =>
        'how many times a person steered it',

    # What `--answered` takes.
    'value.how-many-questions-a-person-answered' =>
        'how many questions a person answered',

    # `321 outcome` without a run and a verdict.
    'value.say-which-run-and-what-came-of-it' =>
        'say which run and what came of it: accepted, rejected or corrected',

    # A verdict that is none of the three.
    'value.not-an-outcome' =>
        'an outcome is accepted, rejected or corrected, not \'{word}\'',

    # A cause that is not one 321 knows, said with the ones it does.
    'value.a-cause-is-one-of' =>
        'a cause is one of {causes}',

    # A kind of judge that is not one 321 knows.
    'value.a-judge-is-one-of' =>
        'a judge is one of {judges}',

    # What was typed for the run fits several of them.
    'value.several-runs-end-in' =>
        '321: {how-many} runs end in {ref}; give more of the id',

    # What was typed for the run fits none.
    'value.no-run-is-called' =>
        '321: no run here is called {ref}',

    # The next step after either: where the ids are.
    'value.see-your-runs-and-their-ids' =>
        'see your runs and their ids',

    # The verdict and who gave it; the note follows, already led by its colon.
    'value.said-by-whom' =>
        '{word}, by {by}{note}',

    # The run has a receipt, and an outcome never changes it.
    'value.the-receipt-is-unchanged' =>
        'unchanged; the outcome is kept beside it',

    # The run has no receipt yet: the outcome waits for it.
    'value.no-receipt-yet-for-an-outcome' =>
        'none yet; the outcome is kept for when there is',

    # Why no lesson is made here, where something was said that could have
    # been: a work system issued the run, so the lessons are its to keep.
    'value.the-work-system-keeps-its-lessons' =>
        'none made here: the work system that issued this run keeps its place\'s lessons',

    # The same, where nothing says who issued the run.
    'value.nothing-says-who-issued-the-run' =>
        'none made: nothing here says who issued this run or where it worked',

    # The same, where the run was built here and worked in no repository.
    'value.no-lesson-made-with-nowhere-to-keep-one' =>
        'none made: the run worked in no repository, so there is nowhere to keep one',

    # What was said made no lesson, and the reason the lessons gave.
    'value.no-lesson-from-what-was-said' =>
        'none made from what was said: {why}',

    # The lesson made of what was said was learnt from this run before.
    'value.already-learnt-from-this-run' =>
        'already learnt from this run as {id} ({state})',

    # A new lesson, on trial: where, and who is told it from now on.
    'value.the-lesson-is-on-trial' =>
        '{id}, on trial in {place-name}: {who-is-told} is given what you said as advice from its next run'
            ~ ' there, on any model or harness',

    # Something the person told the run that was a lesson already.
    'value.the-steer-is-already-a-lesson' =>
        'already a lesson as {id} ({state}): {text}',

    # Something the person told the run that became a lesson now.
    'value.the-steer-is-on-trial' =>
        '{id}, on trial, so it need not be said again: {text}',

    # When no new lesson was made: back to the totals.
    'value.see-what-the-work-has-come-to' =>
        'see what the work has come to',

    # When a new lesson is on trial: the person who said it can still stop it.
    'value.see-it-and-stop-it-if-wrong' =>
        'see it, and stop it if it is wrong',

    # The title's summary: the period, then whose runs and where, when asked.
    'value.the-runs-added-up' =>
        '{since}{agent}{place}',

    # Added where one agent's runs were asked for, and where one place's.
    'value.the-runs-added-up.agent' =>
        ', {agent}',

    'value.the-runs-added-up.place' =>
        ', in {place-name}',

    # The estimate, with every figure it is made of, so it can be checked.
    # The figures arrive already said as money and as time.
    'value.about-this-much-saved' =>
        'about {net}, an estimate: {accepted} accepted runs at your baseline is {time} of a person\'s'
            ~ ' time, worth {worth}, less the {spend} spent',

    # The same, where some runs reported no cost, so the spend is a floor.
    'value.about-this-much-saved.at-least' =>
        'about {net}, an estimate: {accepted} accepted runs at your baseline is {time} of a person\'s'
            ~ ' time, worth {worth}, less the {spend} spent (at least: some runs reported no cost)',

    # One measure, before and now.  The arrow, the change and the figures
    # arrive already worked out; the verdict is one of the two below, or ''.
    'value.a-measure-before-and-now' =>
        '    {measure} {arrow}{by}: {before} over {runs-before} runs, now {now} over {runs-now}{verdict}',

    # The kind of judge, and the conditions it found not met.
    'value.the-judge-and-what-was-not-met.not-met' =>
        '{kind}; not met: {unmet}',

    # How often a person had to step in while it ran.
    'value.a-person-stepped-in' =>
        '{steers} and {answers} from a person while it ran',

    # The steers and the answers, each counted.
    'value.a-person-stepped-in.steers' => %(
        one   => '{n} steer',
        other => '{n} steers',
    ),

    'value.a-person-stepped-in.answers' => %(
        one   => '{n} answer',
        other => '{n} answers',
    ),

    # ==================== value.repeats ====================

    # The summary beside the title of `value repeats`.
    'value.repeats.so-many-keep-being-done-again' => %(
        one   => '{n} thing keeps being done again in {place}',
        other => '{n} things keep being done again in {place}',
    ),

    # The 'seen:' row: the runs the figures rest on.
    'value.repeats.what-was-seen' =>
        'runs: {runs}, pieces of work: {pieces}, over {days} days; runs that showed their tool calls: {showing}',

    # The 'not seen:' row: runs of a harness that showed no tool calls.
    'value.repeats.runs-showed-no-tools' =>
        '{harness} showed no tool calls (runs: {runs}), so what was looked up there is unknown',

    # The end of the 'not seen:' row: what no run records at all.
    'value.repeats.what-no-run-records' =>
        'no run records compaction, or a file handed from one agent to another',

    # The 'mind:' row: how much a repeat is.
    'value.repeats.a-heuristic' =>
        'a heuristic: a thing repeats when it was seen in {at-least} pieces of work (--at-least N says another)',

    # One thing that repeats, in a line: what, how widely, and what to try.
    'value.repeats.one-in-a-line' =>
        '{signal}: {what}, in {pieces} of {of} pieces of work. Try: {try}',

    'value.repeats.looked-up-again' =>
        'looked up again',

    'value.repeats.asked-again' =>
        'asked again',

    'value.repeats.corrected-again' =>
        'corrected again',

    # What to try for each: an experiment for a person to choose, never a change made.
    'value.repeats.try.name-it-in-the-dossier' =>
        'name it where the work starts (a report the step\'s dossier recalls), and compare',

    'value.repeats.try.keep-the-decision-where-it-is-found' =>
        'record the decision in the operation, where need to know finds it, and see if it is asked again',

    'value.repeats.try.offer-it-as-a-lesson' =>
        'say it once as a lesson for the work it is for (321 lessons add --path FILES), and compare',

    'value.repeats.nothing-repeats' =>
        'Nothing was seen in {at-least} pieces of work or more.',

    'value.repeats.see-what-the-work-cost' =>
        'see what the work here cost',

    'value.repeats.see-the-runs-behind-one' =>
        'see the runs behind one',

    # `value repeats show`: how widely it was seen.
    'value.repeats.seen-in' =>
        '{pieces} of {of} pieces of work (runs: {runs})',

    'value.repeats.nothing-is-changed' =>
        'this is a suggestion: no lesson, grant or tool was added, and no run is told anything new',

    'value.repeats.read-one-of-the-runs' =>
        'read one of the runs',

    'value.repeats.see-what-repeats' =>
        'see what repeats',

    'value.repeats.not-a-repeats-word' =>
        'repeats takes show ID or dismiss ID, not \'{word}\'',

    'value.repeats.say-which-one' =>
        'say which one, by its id',

    'value.repeats.none-is-called' =>
        'nothing that repeats here is called {id}',

    'value.repeats.it-is-of-a-repository' =>
        'What repeats is asked of a repository\'s runs',

    'value.repeats.takes-a-number' =>
        '--days and --at-least each take a number',
;

#| The English catalogue of the part 'value': each key, and its words.
sub value-in-english(--> Hash) is export { %in-english }
