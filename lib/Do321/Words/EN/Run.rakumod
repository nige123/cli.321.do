# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Run;

# What 321 says under the key 'run.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== run.curate ====================

    # ---- a curation document that is not sound

    # The document does not carry the curation schema.
    'run.curate.the-curation-schema-must-be' =>
        'schema must be {schema}',

    # The document has no profiles at all.
    'run.curate.profiles-must-name-a-profile' =>
        'profiles must name at least one profile',

    # A profile is something other than an object.
    'run.curate.a-profile-must-be-an-object' =>
        'profiles.{name} must be an object',

    # A profile's tier is not a size class 321 knows: the ones it does.
    'run.curate.a-profiles-tier-must-be-one-of' =>
        'profiles.{name}.tier must be one of {tiers}',

    # A profile's effort is not one 321 knows: the ones it does.
    'run.curate.a-profiles-effort-must-be-one-of' =>
        'profiles.{name}.effort must be one of {efforts}',

    # A profile names a vendor's model, which would tie the agent to it.
    'run.curate.a-profile-names-a-model' =>
        'profiles.{name} names a model: a profile asks for a class, never a vendor\'s model',

    # The document does not say which profile is cheapest and which dearest.
    'run.curate.order-must-list-the-profiles' =>
        'order must list the profiles, least first',

    # The order names a profile the document does not have.
    'run.curate.the-order-names-no-such-profile' =>
        'order: no profile is called \'{profile}\'',

    # The default names a profile the document does not have.
    'run.curate.the-default-names-no-such-profile' =>
        'default: no profile is called \'{profile}\'',

    # A kind of work is something other than an object.
    'run.curate.a-task-must-be-an-object' =>
        'tasks[{i}] must be an object',

    # A kind of work has no name, or one that is not short and lower-case.
    'run.curate.a-tasks-type-must-be-a-short-name' =>
        'tasks[{i}].type must be a short lower-case name',

    # A kind of work asks for a profile the document does not have.
    'run.curate.a-task-names-no-such-profile' =>
        'tasks[{i}].profile: no profile is called \'{profile}\'',

    # A kind of work lists no words to know it by.
    'run.curate.a-task-must-list-its-words' =>
        'tasks[{i}].words must list the words that mark this kind of work',

    # The number of times a run may climb is not a whole number from 0 to 3.
    'run.curate.max-escalations-must-be-up-to-three' =>
        'maxEscalations must be 0, 1, 2 or 3',

    # A reason to climb is not one of the two a run can have.
    'run.curate.not-a-reason-to-escalate' =>
        'escalateOn: \'{reason}\' is not harness_failure or unmet_conditions',

    # The document tries to carry a grant or a limit, which curation never does.
    'run.curate.it-has-no-place-in-curation' =>
        '{key} has no place in curation: it grants nothing and moves no limit',

    # The text an agent's package ships as its curation cannot be used: why.
    'run.curate.the-curation-cannot-be-used' =>
        'curation: {why}',

    # The text an agent's package ships as its curation is JSON, and not an object.
    'run.curate.the-curation-must-be-a-json-object' =>
        'curation: must be a JSON object',

    # ---- what a person named, and the agent has not

    # A person stated a kind of work the agent does not tell apart: the kinds it does.
    'run.curate.no-such-kind-of-work-for-this-agent' =>
        'no kind of work is called \'{stated}\' for this agent (it tells apart: {kinds})',

    # A person named a profile the agent does not have: the ones it does.
    'run.curate.no-such-profile-for-this-agent' =>
        'no profile is called \'{profile}\' for this agent (it has: {profiles})',

    # A person named an effort 321 does not know: the ones it does.
    'run.curate.the-effort-must-be-one-of' =>
        '--effort must be one of {efforts}',

    # ---- where the choice starts

    # A person said what kind of work this is.
    'run.curate.you-said-what-work-this-is' =>
        'you said this is {type} work: {usual} is what the agent uses for it',

    # The kind of work was read from a word of the request.
    'run.curate.the-request-reads-as-such-work' =>
        'the request reads as {type} work (it says \'{word}\'): {usual} is what the agent uses for it',

    # No word of the request marks a kind of work the agent tells apart.
    'run.curate.the-request-names-no-kind-of-work' =>
        'the request names no kind of work the agent tells apart: its usual, {usual}, is used',

    # ---- what moved the choice

    # A person named the profile, so nothing else chose it.
    'run.curate.you-asked-for-the-profile' =>
        'you asked for {profile}',

    # The words a count of comparable runs on a profile is known by.  The
    # three sentences below that give such a count say them, and the choice
    # looks for them so the count is given once.
    'run.curate.comparable-runs-on-it-were' =>
        'comparable runs on {profile} were',

    # Most comparable runs on the profile in hand were not accepted: one step up.
    'run.curate.most-were-not-accepted-so-step-up' =>
        '{not-accepted} of {judged} comparable runs on {chosen} were not accepted: {up} is used',

    # Four in five comparable runs on the cheaper profile were accepted: one step down.
    'run.curate.the-cheaper-one-was-accepted-so-step-down' =>
        '{accepted} of {judged} comparable runs on {down} were accepted: the cheaper configuration is used',

    # ---- what the choice rests on

    # Enough comparable runs on the chosen profile had a word said of them.
    'run.curate.so-many-comparable-runs-were-accepted' =>
        '{accepted} of {judged} comparable runs on {chosen} were accepted',

    # No earlier run on the chosen profile is comparable.
    'run.curate.no-comparable-run-yet' =>
        'no comparable run on {chosen} yet',

    # ---- what makes an earlier run comparable

    # No kind of work was read from the request.
    'run.curate.no-earlier-run-is-comparable' =>
        'no kind of work was read, so no earlier run is comparable',

    # The basis of the evidence: the same agent doing the same kind of work.
    'run.curate.the-same-agent-on-such-work' =>
        'the same agent on {type} work',

    # Added to that basis when the run has a place: the place's own name.
    'run.curate.in-the-same-place' =>
        ' in {place}',

    # ---- what moved the choice

    # Comparable runs on the profile in hand cost more than the job may spend: one step down.
    'run.curate.it-costs-more-than-the-limit' =>
        'comparable runs on {chosen} cost about ${median-usd} and the limit is ${max-usd}: {down} is used',

    # ---- what the choice rests on

    # There are comparable runs on the chosen profile, with too little said of them.
    'run.curate.too-few-comparable-runs-to-weigh' =>
        '{runs} on {chosen}, {judged}: too few to weigh',

    # The comparable runs, and those a word was said of, each counted.
    'run.curate.too-few-comparable-runs-to-weigh.runs' => %(
        one   => '{n} comparable run',
        other => '{n} comparable runs',
    ),

    'run.curate.too-few-comparable-runs-to-weigh.judged' => %(
        one   => '{n} with a word said of it',
        other => '{n} with a word said of them',
    ),

    # ==================== run.dir ====================

    # ---- a directory that is not safe

    # The words a refusal of an unsafe directory is known by.  The refusal
    # below says them, and a launch that reads the refusal looks for them:
    # one that has them already says what to do, so it gets no preface.
    'run.dir.not-safe-to-use' =>
        'not safe to use',

    # A directory for control files is a symlink, someone else's or open to
    # others: why, and the remedy where there is one.
    'run.dir.the-directory-is-not-safe-to-use' =>
        '{dir} is not safe to use: {why}{remedy}',

    # The remedy, in one clause, for a directory others may write to.
    'run.dir.chmod-makes-it-yours-alone' =>
        '; chmod go-w {dir} makes it yours alone',

    # ---- a file that could not be written

    # The temporary copy of a file could not be put on disk.
    'run.dir.could-not-write-the-file' =>
        'could not write {file}',

    # The new copy of a file could not be renamed over the old one.
    'run.dir.could-not-replace-the-file' =>
        'could not replace {file}',

    # ---- a run named by a person

    # Something that is not a ULID was about to name a run's directory.
    'run.dir.not-a-run-id' =>
        '\'{id}\' is not a run id',

    # What a person typed for a run is neither an id nor the ending of one.
    'run.dir.not-a-run-id-or-the-end-of-one' =>
        '\'{name}\' is not a run id or the end of one',

    # No run under this home ends in the letters a person gave.
    'run.dir.no-run-here-ends-in' =>
        'no run here ends in {ending}',

    # More than one run ends in the letters a person gave: the ids to choose from.
    'run.dir.several-runs-end-in' =>
        '{runs} runs end in {ending}; give more of the id: {ids}',

    # ---- a request that cannot be sent

    # A client asked a run for something that is not one of the kinds an inbox takes.
    'run.dir.a-run-is-not-asked-to' =>
        'a run can be asked to {kinds}; not \'{kind}\'',

    # A steer or a clarify was sent with nothing said.
    'run.dir.the-request-needs-words' =>
        'a {kind} needs words',

    # The run's host has not made its inbox yet.
    'run.dir.the-run-has-no-inbox' =>
        'run {run-id} has no inbox; it has not started',

    # The same directive id was sent a second time.
    'run.dir.the-directive-was-already-sent' =>
        'directive {id} was already sent',

    # The directive was written and could not be moved into the run's inbox.
    'run.dir.could-not-deliver-the-directive' =>
        'could not deliver {id} to run {run-id}',

    # ---- a request the host does not believe

    # The file in the inbox is not a JSON object.
    'run.dir.the-request-is-not-a-json-object' =>
        'it is not a JSON object',

    # The request does not carry the directive schema.
    'run.dir.its-schema-is-not' =>
        'its schema is not {schema}',

    # The directive id inside the request is not the one its file is named for.
    'run.dir.its-id-does-not-match-its-file-name' =>
        'its id does not match its file name',

    # The request names another run, or none.
    'run.dir.it-is-addressed-to-another-run' =>
        'it is addressed to run {the-run-it-names}, not {this-run}',

    # The run it names, where it names none.
    'run.dir.it-is-addressed-to-another-run.none' =>
        'none',

    # The request asks for a kind of thing no inbox carries.
    'run.dir.a-run-is-not-asked-that-through-its-inbox' =>
        'a run cannot be asked to \'{kind}\' through its inbox',

    # A steer or a clarify arrived with nothing said.
    'run.dir.a-steer-needs-words' =>
        'a steer needs words',

    # ---- where a run stands, and why

    # It was launched moments ago and no host has said who it is.
    'run.dir.the-host-has-not-started-yet' =>
        'the host has not started yet',

    # It was launched long enough ago, and no host ever said who it is.
    'run.dir.no-host-ever-started-for-it' =>
        'no host ever started for it',

    # Its host is the very process it recorded, and the run waits behind others.
    'run.dir.the-host-is-alive-and-waits-its-turn' =>
        'host {pid} is alive and waits its turn',

    # Its host is the very process it recorded.
    'run.dir.the-host-is-alive' =>
        'host {pid} is alive',

    # The host it recorded belongs to an earlier boot of this machine.
    'run.dir.the-machine-restarted-since-it-began' =>
        'the machine restarted since it began',

    # The host it recorded is no longer a process.
    'run.dir.the-host-is-gone' =>
        'host {pid} is gone',

    # Why a run is lost: what became of its host, and that no receipt was left.
    'run.dir.and-left-no-receipt' =>
        '{what-became-of-the-host} and left no receipt',

    # How a run is known to have ended, when its receipt says so.
    'run.dir.known-by-the-receipt' =>
        'the receipt',

    # The same, where the host died before it could sweep up after the run.
    'run.dir.the-receipt-but-its-host-died-first' =>
        'the receipt; its host died before checking for anything left running',

    # ==================== run.directives ====================

    # ---- a directive that is not for this run

    # What arrived is no directive: what is wrong with it follows.
    'run.directives.it-is-no-directive' =>
        'invalid directive: {problems}',

    # The directive was written for another package.
    'run.directives.it-names-another-package' =>
        'directive names package {named} but this run is {this-package}',

    # The directive was written for another run of the package.
    'run.directives.it-names-another-run' =>
        'directive names run {named} but this run is {this-run}',

    # ---- one that changes nothing

    # A second stop, while the run is stopping on the first.
    'run.directives.already-stopping-on' =>
        'already stopping on {directive-id}',

    # A pause, to a run that is paused or about to be.
    'run.directives.it-is-already-paused' =>
        'already paused',

    # A resume, to a run that is not paused.
    'run.directives.it-is-not-paused' =>
        'not paused',

    # ---- one that came too late

    # A pause or a resume the harness had not taken up when its attempt ended.
    'run.directives.the-attempt-ended-first' =>
        'attempt ended before it could be applied',

    # A directive that waited for one before it in the order, which never came.
    'run.directives.the-one-before-never-arrived' =>
        'sequence {missing} never arrived, so seq {seq} was never applied',

    # An instruction or a pause still waiting when the run ended.
    'run.directives.the-run-ended-first' =>
        'the run ended before it could be applied',

    # A directive handed over after the run had ended.
    'run.directives.it-arrived-after-the-run-ended' =>
        'arrived after the run ended',

    # ---- why it stopped

    # The reason a stop is given on the receipt when its directive gave none.
    'run.directives.a-stop-that-gave-no-reason' =>
        'stop directive',

    # ==================== run.evidence ====================

    # ---- ASKED, and a run with no receipt

    # The request, or the time a run took, is not in any record kept.
    'run.evidence.not-recorded' =>
        'not recorded',

    # The run is still going, or ended without leaving a receipt to show.
    'run.evidence.no-receipt-yet-the-run-has-not-ended' =>
        'no receipt yet: the run has not ended',

    # ---- RAN

    # After the model's name, the effort it was asked for.
    'run.evidence.and-the-effort-asked-of-it' =>
        ', {effort} effort',

    # After the reason a harness was chosen, how many others were passed over.
    'run.evidence.and-so-many-passed-over' =>
        '; {harnesses} passed over',

    # The earlier runs the plan rested on, and what makes them comparable.
    'run.evidence.the-plan-rested-on-these-runs' =>
        '{comparable} comparable runs, {judged} judged, {accepted} accepted: {basis}',

    # ---- CHANGED

    # The files that changed in the workspace while the run was on: how many,
    # the first few by name, and how many more there are.
    'run.evidence.files-changed-while-it-ran' =>
        '{files} in its workspace while it ran: {the-first-few}{and-more}',

    # After the first few files, how many more changed.
    'run.evidence.and-so-many-more-files' =>
        ', and {files} more',

    # Nothing changed in the workspace while the run was on.
    'run.evidence.none-changed-in-its-workspace' =>
        'none in its workspace',

    # ---- CHECKED

    # No controller, bound check or condition says anything of this work.
    'run.evidence.nothing-checked-this-work' =>
        'nothing checked this work as it ran',

    # After a bound check's result, the condition the package tied it to.
    'run.evidence.it-decides-the-condition' =>
        ' (decides condition {condition})',

    # A condition the package did not keep the words of, by its number.
    'run.evidence.the-condition-numbered' =>
        'condition {number}',

    # After the agent's answer, where every check bound to the condition passed.
    'run.evidence.and-its-check-passed' =>
        '; its check passed',

    # After the agent's answer, where a check bound to the condition did not pass.
    'run.evidence.and-its-check-did-not-pass' =>
        '; its check did not pass',

    # ---- NOT ESTABLISHED

    # No person, agent or check has said what came of the run.
    'run.evidence.nobody-has-said-whether-it-did-it' =>
        'whether it did what was asked: nobody has said',

    # Nothing on the receipt is the result of a test.
    'run.evidence.no-test-result-is-recorded' =>
        'no test result is recorded in the receipt',

    # The conditions have answers, and no check of 321's decided any of them.
    'run.evidence.the-agents-answers-unchecked' =>
        'the agent\'s answers, which 321 did not check',

    # ---- AUTHORITY

    # The run was granted no capability.
    'run.evidence.nothing-was-granted' =>
        'nothing',

    # One limit the run was held to, and what held it there.
    'run.evidence.held-to-it-by' =>
        '{guarantee} by {holder}',

    # ---- TIME AND COST

    # The cost of a run that called no model.
    'run.evidence.no-cost-for-no-model-was-called' =>
        'none: no model was called',

    # The cost of a run whose harness gave no figure.
    'run.evidence.cost-not-reported-and-none-guessed' =>
        'not reported: the harness gave no figure, and none is guessed',

    # After the tokens used, how many turns they were used over.
    'run.evidence.over-so-many-turns' =>
        ' over {turns} turns',

    # ---- LESSONS

    # The lessons the run was told, as advice: how many, and which.
    'run.evidence.lessons-given-as-advice' =>
        '{lessons} as advice: {their-ids}',

    # ---- SAID SINCE

    # What a person said was behind the outcome.
    'run.evidence.the-cause-that-was-said' =>
        'the {cause}',

    # After a cause that is not the agent's doing.
    'run.evidence.it-teaches-the-agent-nothing' =>
        ': not the agent\'s, so it teaches the agent nothing',

    # The last row under what was said since: where it is kept.
    'run.evidence.kept-beside-the-receipt' =>
        'kept beside the receipt; the receipt is unchanged',

    # ---- SIGNATURE

    # The receipt's signature verifies under this machine's own key.
    'run.evidence.it-holds-under-this-key' =>
        'holds under this 321\'s key {key-id}',

    # The receipt was signed by a key this machine does not hold: how to check it.
    'run.evidence.signed-by-a-key-not-held-here' =>
        'by key {key-id}, not this 321\'s: 321 receipt verify FILE --key B64',

    # The signature is this machine's key's and does not verify: why.
    'run.evidence.the-signature-does-not-hold' =>
        'does not hold: {why}',

    # The receipt carries no signature: how later runs get one.
    'run.evidence.no-key-signed-it' =>
        'no key signed it: 321 key new makes one for later runs',

    # The last row of the view: what a signature does and does not say.
    'run.evidence.what-a-signature-says' =>
        'a signature says who recorded these claims and that they are unchanged, not that they are true',

    # ---- CHECKED

    # A condition and the agent's own answer to it.
    'run.evidence.the-agent-says-of-the-condition.met' =>
        'met, the agent says: {condition}',

    'run.evidence.the-agent-says-of-the-condition.not-met' =>
        'not met, the agent says: {condition}',

    # ---- TIME AND COST

    # The cost, where the harness gave a figure for it.
    'run.evidence.cost-as-the-harness-reported-it' =>
        '${usd}, as the harness reported it',

    # ---- SAID SINCE

    # The outcome said of the run, who said it, and what kind of judge they are.
    'run.evidence.the-outcome-and-who-said-it' =>
        '{outcome}, said by {by} ({judge-kind})',

    # What stands for the person where the outcome names none.
    'run.evidence.the-outcome-and-who-said-it.someone-unnamed' =>
        'someone unnamed',

    # ==================== run.fold ====================

    # ---- as the run begins

    # A run that continues an earlier run of the same request, which keeps its own receipt.
    'run.fold.a-new-run-of-the-request' =>
        'a new run of the request {earlier-run} ran; that run\'s receipt is unchanged',

    # A run that goes on from an earlier run's conversation, named by the end of its id.
    'run.fold.goes-on-from-its-conversation' =>
        'goes on from {earlier-run}\'s conversation (←→ to read it)',

    # A run that has to wait for another, and why.
    'run.fold.it-waits-its-turn' =>
        'waits its turn: {why}',

    # A run whose wait is over, and why it starts: its turn came, unless the host says otherwise.
    'run.fold.it-starts-now' =>
        'starts now: {why}',

    # Why it starts, where the event gives no reason.
    'run.fold.it-starts-now.its-turn' =>
        'its turn',

    # Every attempt after the first is announced by its number.
    'run.fold.this-is-attempt' =>
        'attempt {attempt}',

    # ---- what became of a thing you sent

    # Beside a steer the host has handed to the runtime, before the run says more of it.
    'run.fold.delivered-so-far' =>
        '· delivered',

    # Beside a steer the runtime has received and not yet applied.
    'run.fold.received-so-far' =>
        '· received',

    # Beside a steer the runtime applied: the agent has the words.  Taken, never obeyed.
    'run.fold.it-was-taken-at' =>
        '✓ taken {hhmm}',

    # Beside a steer that was refused or rejected.
    'run.fold.it-was-not-delivered' =>
        '✗ not delivered',

    # Beside a steer the run had heard already.
    'run.fold.it-was-already-sent' =>
        '· already sent',

    # The host could not hand a directive to the run, and why.
    'run.fold.not-delivered-because' =>
        'not delivered: {reason}',

    # The runtime took a directive and could not apply it, and why.
    'run.fold.could-not-apply-because' =>
        'could not apply: {reason}',

    # ---- while it works

    # Beside a tool result that failed: the exit code it gave.
    'run.fold.failed-with-exit' =>
        '✗ exit {code}',

    # The run was held at the end of a step.
    'run.fold.held-until-you-resume' =>
        'held: the current step ended; nothing runs until you resume',

    # A held run goes on.
    'run.fold.resumed-and-continuing' =>
        'resumed: the conversation continues',

    # The log reached its limit: from here the agent's words are dropped, and nothing else.
    'run.fold.the-log-reached-its-limit' =>
        'the log reached {megabytes} MB: the agent\'s words from here are not kept, everything else is',

    # ---- as it ends

    # The host stopped what the agent had left running when it ended.
    'run.fold.stopped-what-it-left-running' => %(
        one   => 'stopped {n} process the agent left running',
        other => 'stopped {n} processes the agent left running',
    ),

    # The runtime went away and left no receipt: the exit code is all there is.
    'run.fold.the-runtime-left-no-receipt' =>
        'the runtime exited {exit-code} without a receipt',

    # ---- its tokens, its model, its cost

    # The tokens, where the harness gave one figure for them all.
    'run.fold.tokens-in-all' =>
        '{count} tokens',

    # The tokens it was sent.
    'run.fold.tokens-sent-in' =>
        '{count} in',

    # The tokens it wrote.
    'run.fold.tokens-written-out' =>
        '{count} out',

    # The tokens it read from the harness's cache.
    'run.fold.tokens-read-from-cache' =>
        '{count} read from cache',

    # The tokens it wrote to the harness's cache.
    'run.fold.tokens-written-to-cache' =>
        '{count} written to cache',

    # The cost, while the harness has reported none.
    'run.fold.no-cost-yet' =>
        'none yet',

    # ---- as the run begins

    # Which harness it runs in, and on what where the runtime named a model or an effort.
    'run.fold.it-runs-in' =>
        'running in {harness}',

    # The same, with the model or the machine it ran on.
    'run.fold.it-runs-in.on' =>
        'running in {harness} on {ran-on}',

    # ---- while it works

    # A stop has reached the run, with the reason where one was given.
    'run.fold.it-is-stopping' =>
        'stopping',

    # The same, with why.
    'run.fold.it-is-stopping.because' =>
        'stopping: {reason}',

    # ---- as it ends

    # The words a refusal's remedy begins with.  The runner says them at the
    # head of the step that puts a refusal right, and the fold knows that
    # line by them, to show it last and in the colour of a thing to do.
    'run.fold.to-run-it-here' =>
        'to run it here',

    # ---- its tokens, its model, its cost

    # What it is running on: the model the runtime named, or the harness's own, and the effort.
    'run.fold.what-it-runs-on.effort' =>
        '{model}, {effort} effort',

    # What stands for the model where the run names none.
    'run.fold.what-it-runs-on.its-own-model' =>
        'its own model',

    # ==================== run.plan ====================

    # ---- why a harness cannot run it

    # A model was named, and this harness runs none.
    'run.plan.it-runs-no-model' =>
        'it runs no model, and \'{named}\' was asked for',

    # A model was named that this harness has no provider for.
    'run.plan.it-cannot-reach-the-model' =>
        'it cannot reach \'{named}\' (it reaches {providers})',

    # The harness takes no model for a single run: it uses its own.
    'run.plan.it-takes-no-model-for-one-run' =>
        'it cannot be given a model for one run',

    # A size class was asked for, and no model of any class is known for this harness.
    'run.plan.no-model-is-known-for-it' =>
        'no model is known for it',

    # ---- what had to give

    # No model of the class asked for is known for this harness: which one stands in.
    'run.plan.another-model-stands-in' =>
        'no {tier} model is known for {harness}; {model} ({its-tier}) stands in',

    # The effort asked for is not offered: the nearest below it is used.
    'run.plan.a-lower-effort-is-used' =>
        'effort {asked} is not offered there; {given} is used',

    # The harness takes no effort at all.
    'run.plan.effort-cannot-be-set-there' =>
        'effort cannot be set there; its own is used',

    # ---- a procedure's plan

    # The one reason on the plan of a run no model drives.
    'run.plan.a-procedure-uses-no-model' =>
        'a procedure of the package matched the request: no model is used',

    # ---- the configuration, for a person

    # The effort, said after the model.
    'run.plan.at-this-effort' =>
        '{effort} effort',

    # The configuration of a plan that names neither a model nor an effort.
    'run.plan.the-harness-own-model' =>
        'its own model',

    # A step climbed: the configuration before it, and after.
    'run.plan.from-one-to-the-next' =>
        '{from} to {to}',

    # ==================== run.resources ====================

    # ---- an address that cannot be kept

    # The address given runs over more than one line.
    'run.resources.an-address-is-one-line' =>
        'an address is one line',

    # The address has a user or a password before its host.
    'run.resources.the-address-carries-credentials' =>
        'the address carries credentials (the part before @); keep the address without them and let git'
            ~ ' find the credentials on this machine',

    # The address has a token, a key or a password in its query.
    'run.resources.the-address-carries-a-token' =>
        'the address carries a token in its query; keep the address without it',

    # ---- a resource that cannot be added

    # The name given for a resource has a character a name cannot have.
    'run.resources.not-a-name-a-resource-can-have' =>
        '\'{name}\' is not a name a resource can have: letters, digits, dot, dash and underscore',

    # Someone tried to call a resource 'workspace'.
    'run.resources.workspace-is-not-a-resources-name' =>
        '\'workspace\' is the run\'s own working area, and is not a resource\'s name',

    # The path given for a resource has no file or directory at it.
    'run.resources.nothing-is-at-the-path' =>
        'nothing is at {path}',

    # ---- a resource a package names

    # A resource this machine was told of is no longer where it was.
    'run.resources.the-resource-is-no-longer-there' =>
        'the resource \'{name}\' was at {path}, and nothing is there now',

    # ---- a worktree for one run

    # The checkout a worktree was asked of has never had a commit.
    'run.resources.nothing-to-make-a-worktree-of' =>
        '{checkout} has no commit yet, so there is nothing to make a worktree of',

    # git refused to add the worktree: its own last line of complaint.
    'run.resources.git-could-not-make-a-worktree' =>
        'git could not make a worktree: {what-git-said}',

    # What stands for git's complaint when it failed and printed none.
    'run.resources.git-said-nothing' =>
        'it said nothing',

    # ---- a commit of finished work

    # git, or a check it ran, refused a commit and printed nothing.
    'run.commit.git-said-nothing' =>
        'git refused it and said nothing',

    # A commit was asked for of work that changed no file.
    'run.commit.the-work-changed-no-file' =>
        'the work changed no file',

    # ---- a copy of a workspace for one run among several

    # git could not write down the workspace's files as they are now.
    'run.copy.cannot-say-how-it-stands' =>
        'git could not say how {workspace} stands now, so no copy of it was made',

    # The worktree was made, and its files could not be set to the workspace's.
    'run.copy.cannot-be-made-to-stand-as-it-does' =>
        'a copy of {workspace} could not be made to stand as it does now',

    # The run ended, and git could not compare its copy with how the copy began.
    'run.copy.cannot-say-what-it-changed' =>
        'git could not say what was changed in the copy',

    # What the run changed cannot go into the workspace: these files moved on meanwhile.
    'run.copy.it-no-longer-fits' =>
        'the workspace moved on meanwhile in what it changed ({files})',

    # ---- a resource a package names

    # A package names a resource this machine has not been told of: how to
    # say where it is, with the address the package knows it by.
    'run.resources.the-resource-is-not-known-here' =>
        'the resource \'{name}\' is not known on this machine; say where it is: 321 resources add {name}'
            ~ ' <path>',

    # The same, where the resource names a URL.
    'run.resources.the-resource-is-not-known-here.url' =>
        'the resource \'{name}\' is not known on this machine; say where it is: 321 resources add {name}'
            ~ ' <path> --url {url}',

    # Why no copy is made for work toward a target: git has no such commit there.
    'run.copy.no-such-commit-to-start-from' =>
        'the workspace {workspace} is not a git repository that holds the commit {commit}',

;

#| The English catalogue of the part 'run': each key, and its words.
sub run-in-english(--> Hash) is export { %in-english }
