# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run says on a person's screen: a line for each thing the runtime
# did as it goes, and the receipt's rows when it ends.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/CLI/Render.rakumod decides which one is
# said, and when, and gives each its mark and its indent.  A sentence with
# something in it is a sub named for the moment it is said; a sentence
# that never changes is a constant.  The receipt's own words (its status,
# its summary, its conditions) are the receipt's and are not here.
unit module Do321::CLI::Render::Words;

use Do321::Screen::Look;

# ---------------------------------------------------------------- the run, as it goes

#| The harness the run was given to.
sub running-in-the-harness($adapter --> Str) is export { "running in {$adapter}" }

#| A deterministic procedure took it, so no model is asked anything.
sub a-procedure-with-no-model($procedure --> Str) is export { "procedure {$procedure} (no model)" }

#| A second attempt or a later one begins; the first is not announced.
sub attempt-number($attempt --> Str) is export { "attempt {$attempt}" }

#| Something a person said while it ran: taken, or not, and why not.
sub applied-the-directive($directive-id --> Str) is export { "applied {$directive-id}" }

#| Something a person said while it ran was refused, and why.
sub could-not-apply-the-directive($directive-id, $reason --> Str) is export {
    "could not apply {$directive-id}: {$reason}";
}

#| The run was held.
constant THE-RUN-PAUSED      is export = 'paused';
#| The run carries on.
constant THE-RUN-RESUMED     is export = 'resumed';
#| The run has a stop and is ending.
constant THE-RUN-IS-STOPPING is export = 'stopping';

#| An instruction given mid-run reached the agent; its words follow.
sub instruction-applied($instruction --> Str) is export { "instruction applied: " ~ $instruction }

# ---------------------------------------------------------------- the profile a plan ran on

#| After the model's name, when the person named it by hand.
constant THE-MODEL-YOU-NAMED is export = ' (the model you named)';

#| Inside the brackets after a profile: the kind of work it was chosen for.
sub for-that-kind-of-work($task --> Str) is export { " for {$task} work" }

# ---------------------------------------------------------------- the receipt: what changed

#| Beside a resource's name: what the run did with what it was given, then where that is.
sub given-to-read-and-changed(@files --> Str) is export { "given to read, and changed: {@files.join(', ')}" }

#| Beside a resource given to write: the files the run changed there.
sub changed-these-files(@files --> Str) is export { "changed {@files.join(', ')}" }

#| Beside a resource given to write that the run left as it was.
constant NOTHING-CHANGED-THERE is export = 'nothing changed';
#| Beside a resource given to read.
constant IT-WAS-ONLY-READ      is export = 'read';

#| Where a resource is, when the run had a worktree of it.
sub a-worktree-of-it-in($of, $path --> Str) is export { "a worktree of {$of} in {$path}" }

#| Beside 'tool:', for a call the runtime did not make.
constant NOT-PERFORMED is export = 'not performed';

# ---------------------------------------------------------------- the receipt: a proposal

#| Under 'proposal:', for a plan nobody has run: what it would do, and the steps left undone.
sub planned-and-not-run($service, $target, $sha, @unperformed --> Str) is export {
    "{$service} -> {$target} at $sha; not run: {@unperformed.join(', ')}";
}

#| Where the proposal is written, and what became of it.
sub written-to-and-what-came-of-it($path, Str $note --> Str) is export { "written to {$path}; $note" }

#| What came of a proposal that was approved and run, and failed.
constant APPROVED-EXECUTED-AND-FAILED is export =
    "the plan that was approved, executed, and failed (see the receipt's externalAction)";
#| What came of a proposal that was approved and run.
constant APPROVED-AND-EXECUTED is export =
    "the plan that was approved and executed (see the receipt's externalAction)";
#| What came of a proposal nobody has approved.
constant A-PLAN-NOT-AN-APPROVAL is export = 'it is a plan, not an approval, and nothing was deployed';

# ---------------------------------------------------------------- the receipt: what it ran on

#| Under 'ran on:', for each time the run climbed to a stronger model.
sub then-it-climbed-to($to, $attempt, $why --> Str) is export {
    "then {$to}, from attempt {$attempt}: {$why}";
}

# ---------------------------------------------------------------- the receipt: what it cost

#| What was spent: the money, the turns and the attempts.
sub spent-over-turns-and-attempts(Str $usd, Int $turns, Int $attempts --> Str) is export {
    $usd ~ ', '
        ~ many-of($turns, 'turn') ~ ', '
        ~ many-of($attempts, 'attempt');
}

#| Beside 'cost:', by where the figure comes from.  A cost nobody reported is unknown, never free.
constant NONE-FOR-NO-MODEL-WAS-USED is export = 'none (no model was used)';

#| Beside 'cost:', when the harness said what it spent.
sub as-the-harness-reported(Str $spent --> Str) is export { "$spent, as the harness reported" }

#| Beside 'cost:', when a harness ran and said nothing of cost.
sub unknown-the-harness-reported-none(Int $attempts --> Str) is export {
    "unknown (a harness ran and reported none), {many-of($attempts, 'attempt')}";
}

#| Beside 'cost:', when the receipt does not say where the figure came from.
sub no-basis-was-recorded(Str $spent --> Str) is export {
    "$spent; no basis was recorded, so this is unknown, not free";
}

# ---------------------------------------------------------------- the next step

#| Under the next step: the same request again, with every event and tool call shown.
sub then-the-whole-transcript(Str $verbose-invocation --> Str) is export {
    "then:  $verbose-invocation   (every event and tool call)";
}
