# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Render;

# What 321 says under the key 'render.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== render ====================

    # ---- the run, as it goes

    # The harness the run was given to.
    'render.running-in-the-harness' =>
        'running in {adapter}',

    # A deterministic procedure took it, so no model is asked anything.
    'render.a-procedure-with-no-model' =>
        'procedure {procedure} (no model)',

    # A second attempt or a later one begins; the first is not announced.
    'render.attempt-number' =>
        'attempt {attempt}',

    # Something a person said while it ran: taken, or not, and why not.
    'render.applied-the-directive' =>
        'applied {directive-id}',

    # Something a person said while it ran was refused, and why.
    'render.could-not-apply-the-directive' =>
        'could not apply {directive-id}: {reason}',

    # The run was held.
    'render.the-run-paused' =>
        'paused',

    # The run carries on.
    'render.the-run-resumed' =>
        'resumed',

    # The run has a stop and is ending.
    'render.the-run-is-stopping' =>
        'stopping',

    # An instruction given mid-run reached the agent; its words follow.
    'render.instruction-applied' =>
        'instruction applied: {instruction}',

    # ---- the profile a plan ran on

    # After the model's name, when the person named it by hand.
    'render.the-model-you-named' =>
        ' (the model you named)',

    # Inside the brackets after a profile: the kind of work it was chosen for.
    'render.for-that-kind-of-work' =>
        ' for {task} work',

    # ---- the receipt: what changed

    # Beside a resource's name: what the run did with what it was given, then where that is.
    'render.given-to-read-and-changed' =>
        'given to read, and changed: {files}',

    # Beside a resource given to write: the files the run changed there.
    'render.changed-these-files' =>
        'changed {files}',

    # Beside a resource given to write that the run left as it was.
    'render.nothing-changed-there' =>
        'nothing changed',

    # Beside a resource given to read.
    'render.it-was-only-read' =>
        'read',

    # Where a resource is, when the run had a worktree of it.
    'render.a-worktree-of-it-in' =>
        'a worktree of {of} in {path}',

    # Beside 'tool:', for a call the runtime did not make.
    'render.not-performed' =>
        'not performed',

    # ---- the receipt: a proposal

    # Under 'proposal:', for a plan nobody has run: what it would do, and the steps left undone.
    'render.planned-and-not-run' =>
        '{service} -> {target} at {sha}; not run: {unperformed}',

    # Where the proposal is written, and what became of it.
    'render.written-to-and-what-came-of-it' =>
        'written to {path}; {note}',

    # What came of a proposal that was approved and run, and failed.
    'render.approved-executed-and-failed' =>
        'the plan that was approved, executed, and failed (see the receipt\'s externalAction)',

    # What came of a proposal that was approved and run.
    'render.approved-and-executed' =>
        'the plan that was approved and executed (see the receipt\'s externalAction)',

    # What came of a proposal nobody has approved.
    'render.a-plan-not-an-approval' =>
        'it is a plan, not an approval, and nothing was deployed',

    # ---- the receipt: what it ran on

    # Under 'ran on:', for each time the run climbed to a stronger model.
    'render.then-it-climbed-to' =>
        'then {to}, from attempt {attempt}: {why}',

    # ---- the receipt: what it cost

    # Beside 'cost:', by where the figure comes from.  A cost nobody reported is unknown, never free.
    'render.none-for-no-model-was-used' =>
        'none (no model was used)',

    # Beside 'cost:', when the harness said what it spent.
    'render.as-the-harness-reported' =>
        '{spent}, as the harness reported',

    # Beside 'cost:', when a harness ran and said nothing of cost.
    'render.unknown-the-harness-reported-none' => %(
        one   => 'unknown (a harness ran and reported none), {n} attempt',
        other => 'unknown (a harness ran and reported none), {n} attempts',
    ),

    # Beside 'cost:', when the receipt does not say where the figure came from.
    'render.no-basis-was-recorded' =>
        '{spent}; no basis was recorded, so this is unknown, not free',

    # ---- the next step

    # Under the next step: the same request again, with every event and tool call shown.
    'render.then-the-whole-transcript' =>
        'then:  {verbose-invocation}   (every event and tool call)',

    # ---- the receipt: what it cost

    # What was spent: the money, the turns and the attempts.
    'render.spent-over-turns-and-attempts' =>
        '{usd}, {turns}, {attempts}',

    # The turns and the attempts, each counted.
    'render.spent-over-turns-and-attempts.turns' => %(
        one   => '{n} turn',
        other => '{n} turns',
    ),

    'render.spent-over-turns-and-attempts.attempts' => %(
        one   => '{n} attempt',
        other => '{n} attempts',
    ),
;

#| The English catalogue of the part 'render': each key, and its words.
sub render-in-english(--> Hash) is export { %in-english }
