# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Models;

# What 321 says under the key 'models.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== models.command ====================

    # ---- 321 models

    # Under the title of `321 models`.
    'models.command.what-a-harness-can-be-asked-for' =>
        'what a harness here can be asked for',

    # Beside a harness that is known and not installed, with its own reason.
    'models.command.not-here-because' =>
        '   not here: {reason}',

    # A model row where the catalogue holds no price.
    'models.command.price-not-recorded' =>
        'price not recorded',

    # What a harness reports after a run: its cost, or only its tokens.
    'models.command.reports-what-a-run-cost' =>
        'what a run cost',

    'models.command.reports-tokens-and-no-cost' =>
        'tokens, and no cost: a run there is priced as unknown',

    # Said in place of the list when no adapter here names a provider.
    'models.command.no-harness-runs-a-model' =>
        'no harness that runs a model is known to this 321',

    # The step after reading the models: ask what one agent would run on.
    'models.command.see-what-an-agent-would-run-on' =>
        'see what an agent would run a request on',

    # A word after `321 models` that it does not know.
    'models.command.there-is-no-models-word' =>
        'there is no \'models {word}\'',

    # ---- 321 harness notes

    # Under the title: how many notes this release carries.
    'models.command.notes-in-this-release' => %(
        one   => '{n} note in 321 {version}',
        other => '{n} notes in 321 {version}',
    ),

    # A harness named that is not one of these.
    'models.command.there-is-no-such-harness' =>
        'there is no harness \'{name}\' ({known})',

    # One harness's row in the list of them all: how many notes, and how
    # many of each kind ('2 flag', '1 limit').
    'models.command.notes-by-kind' => %(
        one   => '{n} note: {kinds-counted}',
        other => '{n} notes: {kinds-counted}',
    ),

    # That row, for a harness nothing is noted about.
    'models.command.no-notes-yet' =>
        'none yet',

    # The step after the list of every harness.
    'models.command.read-one-harness-notes' =>
        'read one harness\'s notes',

    # One harness asked for, and this release notes nothing about it.
    'models.command.nothing-is-noted-about' =>
        'nothing is noted about {harness} in this release',

    # Under a note: where it came from, and what 321 does because of it.
    'models.command.noted-from' =>
        'from {source}',

    'models.command.so-it-acted' =>
        'so {acted}',

    # The step after one harness's notes, or after none.
    'models.command.see-what-it-can-enforce' =>
        'see what it can enforce',

    # ---- 321 harness recommend

    # No agent was named.
    'models.command.name-an-agent-to-recommend-for' =>
        'name an agent: 321 harness recommend b1ll',

    # Under the title: this is advice, and whose evidence it rests on.
    'models.command.advice-from-your-own-runs' =>
        'advice from your own judged runs; nothing is chosen for you',

    # The step after that refusal.
    'models.command.see-what-each-harness-can-hold' =>
        'see what each harness can hold',

    # The label of the row that names the harness advised.
    'models.command.run-it-on' =>
        'run it on:',

    # It has runs, and none of them said what it cost.
    'models.command.cost-not-reported' =>
        'cost not reported',

    # The step that takes the advice.
    'models.command.run-it-there' =>
        'run it there',

    # ---- 321 choose

    # The step after that refusal.
    'models.command.see-what-each-harness-can-be-asked-for' =>
        'see what each harness here can be asked for',

    # Under the title of a choice: it is a plan, and nothing has happened.
    'models.command.nothing-was-run' =>
        'nothing was run',

    # The labels of the rows that say where the run would go, and what the
    # person set by hand.
    'models.command.would-run-on' =>
        'would run on:',

    'models.command.set-by-you' =>
        'set by you:',

    # The plan stays where it was put: there is no ladder, or no step allowed.
    'models.command.it-does-not-climb' =>
        'it does not climb: the choice was made by hand',

    # The step that runs what was chosen.
    'models.command.run-it' =>
        'run it',

    # ---- 321 harness check

    # A harness named that this machine's adapters do not know.
    'models.command.there-is-no-harness-here' =>
        'there is no harness \'{name}\' here',

    # Under the title of the check.
    'models.command.harnesses-against-what-is-asked' =>
        'the harnesses here against what 321 asks of them',

    # How many of the flags 321 passes a harness still names in its help.
    'models.command.flags-in-its-help' =>
        '{documented} of {passed} flags 321 passes are in its help',

    # Its help gave nothing to read.
    'models.command.its-help-could-not-be-read' =>
        'its help could not be read',

    # Flags its help has stopped naming since the promotion: worth a look,
    # not a failure.
    'models.command.not-in-its-help' =>
        'not in its help: {flags} (a run may still take it; try one before promoting)',

    # Nothing has been promoted for this harness.
    'models.command.none-promoted-yet' =>
        'none yet',

    # The versions of a harness kept side by side on this machine.
    'models.command.kept-on-disk' =>
        'kept on disk: {versions}',

    # The step after the check: promote what fits, or look at the models.
    'models.command.promote-it-after-an-accepted-run' =>
        'after a run on it that you accepted, promote it',

    'models.command.see-what-each-can-be-asked-for' =>
        'see what each can be asked for',

    # ---- 321 harness pin and rollback

    # pin or rollback, and no harness named.
    'models.command.name-the-harness-to' =>
        'name the harness: 321 harness {pin-or-rollback} claude_code',

    # The harness is not installed, so nothing can be promoted.
    'models.command.not-here-so-no-version-to-promote' =>
        '{harness} is not here, so there is no version to promote',

    # The version that now stands promoted.
    'models.command.promoted-now.rolled-back' =>
        '{version}, the one promoted before',

    # The version that now stands promoted.
    'models.command.promoted-now.not-rolled-back' =>
        '{version}',

    # What a run goes to from now on: the binary 321 holds, or, for a harness
    # that keeps one version at a time, whatever is installed.
    'models.command.runs-the-version-held' =>
        'that version, from {binary}, whatever the command on PATH moves to',

    'models.command.runs-whatever-is-installed' =>
        'whatever version is installed: this harness keeps one version at a time, so 321 records'
            ~ ' {version} and cannot hold it. To have it, install that version',

    # The step after a promotion: the way back, or the check.
    'models.command.go-back-if-this-one-disappoints' =>
        'go back to the one before, if this one disappoints',

    'models.command.see-it-against-what-is-asked' =>
        'see it against what 321 asks of it',

    # ---- 321 models

    # A model's list price, as its row says it.
    'models.command.list-price-per-million' =>
        '${in} in, ${out} out per million tokens',

    # ---- 321 harness recommend

    # The grants or the policy rule out every harness here; the refusals follow.
    'models.command.no-harness-may-have-this-work' =>
        '{mark} no harness here may have this work',

    # What this agent's runs on one harness came to: how many were judged, and how.
    'models.command.how-its-runs-were-judged' =>
        '{accepted} of {judged} judged accepted{corrected}{rejected}{not-judged}',

    # Added where a person corrected some, rejected some, or some were never judged.
    'models.command.how-its-runs-were-judged.corrected' =>
        ', {corrected} corrected',

    'models.command.how-its-runs-were-judged.rejected' =>
        ', {rejected} rejected',

    'models.command.how-its-runs-were-judged.not-judged' =>
        '; {not-judged} not judged',

    # The agent has never run on this harness.
    'models.command.how-its-runs-were-judged.no-runs' =>
        'no runs of this agent',

    # It has run, and nobody said how the runs went.
    'models.command.how-its-runs-were-judged.none-judged' => %(
        one   => '{n} run, none judged',
        other => '{n} runs, none judged',
    ),

    # Beside that: what a run there has cost, where its runs reported one.
    'models.command.about-so-much-a-run' =>
        'about {usd} a run',

    # ---- 321 choose

    # No harness and model here fit what was asked; the refusals follow.
    'models.command.nothing-here-can-run-this' =>
        '{mark} nothing here can run this as asked',

    # What earlier runs on this plan cost, where any reported a cost.
    'models.command.what-earlier-runs-cost' => %(
        one   => 'about {usd} and {duration} a run, over {n} comparable run that reported a cost',
        other => 'about {usd} and {duration} a run, over {n} comparable runs that reported a cost',
    ),

    # What a run on this plan does when the work proves harder: where it
    # climbs to, what makes it, and how far it may go.
    'models.command.it-climbs-one-step' =>
        'one step up to {profile}, when {when}; {how-far}, and never past the budget',

    # What makes it climb.
    'models.command.it-climbs-one-step.when-the-harness-fails' =>
        'the harness fails',

    'models.command.it-climbs-one-step.when-a-condition-is-unmet' =>
        'the harness fails or a done condition is unmet',

    # How far it may climb.
    'models.command.it-climbs-one-step.how-far' => %(
        one   => 'then it stops',
        other => '{n} steps at most',
    ),

    # ---- 321 harness check

    # The version promoted for a harness, whether 321 holds it, and the one before.
    'models.command.the-version-promoted' =>
        '{promoted}{which}{before}',

    # Which it is: the one 321 holds, or one that is not installed now.
    'models.command.the-version-promoted.held' =>
        ', and 321 runs that one',

    'models.command.the-version-promoted.not-installed' =>
        ', which is not what is installed now',

    # The version promoted before it, where there was one.
    'models.command.the-version-promoted.before' =>
        '; before it {previous}',

    # ---- 321 harness pin and rollback

    # A version asked for that is neither installed nor kept beside it.
    'models.command.that-version-is-not-on-this-machine' =>
        '{harness} {version} is not on this machine; installed is {installed}',

    # The same, where other versions are kept beside it.
    'models.command.that-version-is-not-on-this-machine.kept' =>
        '{harness} {version} is not on this machine; installed is {installed}, kept: {kept}',

    # ---- 321 models

    # The row that keeps a list price from being read as a bill.
    'models.command.prices-are-list-rates' =>
        'list rates, for estimates only. What a run cost is on its receipt, as its harness reported it.',

    # ---- 321 harness notes

    # Where every note comes from, so nobody wonders whether their work was read.
    'models.command.where-the-notes-come-from' =>
        'harness documentation, the real harness asked made-up questions, and the benchmark. Never from a'
            ~ ' run of anyone\'s work.',

    # ---- 321 harness recommend

    # And the one after it, which is what makes the next advice better.
    'models.command.then-say-what-came-of-a-run' =>
        'then:  say what came of a run, so the next advice has more to go on: 321 outcome <run>'
            ~ ' accepted|rejected|corrected',

    # ---- 321 choose

    # The agent or the request is missing.
    'models.command.name-an-agent-and-say-the-request' =>
        'name an agent and say the request: 321 choose b1ll fix the failing test',

    # Said after it when the person set nothing: they can.
    'models.command.then-set-it-yourself' =>
        'then:  set it yourself with --profile, --model or --effort before the agent name',

    # ==================== models ====================

    # ---- the connector itself

    # The document does not name the schema this runtime reads.
    'models.schema-must-be' =>
        'schema must be {schema}',

    # The provider is missing, or is not a short lower-case name.
    'models.provider-must-be-a-lower-case-name' =>
        'provider must be a lower-case name',

    # The access is neither of the two kinds.
    'models.access-must-be-harness-or-runtime' =>
        'access must be harness or runtime',

    # The document does not say how the provider is signed in to.
    'models.auth-kind-must-be-stated' =>
        'auth.kind must be stated',

    # The document lists no models.
    'models.models-must-list-one' =>
        'models must list at least one model',

    # A secret was found under auth: a connector says where a credential is.
    'models.a-connector-holds-no-credential' =>
        'a connector names where a credential is kept and never holds one',

    # ---- one model of its list

    # The entry at this place of the list is not an object.
    'models.a-model-must-be-an-object' =>
        'models[{place}] must be an object',

    # Its size class is none of the classes there are.
    'models.its-tier-must-be-one-of' =>
        'models[{place}].tier must be one of {tiers}',

    # It has neither an id nor an alias to be asked for by.
    'models.a-model-needs-an-id-or-an-alias' =>
        'models[{place}] needs an id or an alias',

    # One of its efforts is no effort setting.
    'models.is-not-an-effort-setting' =>
        'models[{place}].efforts: \'{effort}\' is not an effort setting',

    # Its price is given and lacks one of the two rates.
    'models.its-price-needs-input-and-output' =>
        'models[{place}].price needs input and output',

    # A secret was found on the model.
    'models.a-model-must-not-carry-a-key' =>
        'models[{place}] must not carry a key',

    # ---- a file left out of the catalogue

    # A file in the models directory that is not a JSON object at all.
    'models.is-not-a-json-object' =>
        '{file}: not a JSON object',
;

#| The English catalogue of the part 'models': each key, and its words.
sub models-in-english(--> Hash) is export { %in-english }
