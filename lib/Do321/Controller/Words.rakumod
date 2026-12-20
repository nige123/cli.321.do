# Copyright Nige Ltd. Author: Nigel Hamilton.
# What 321 says of a controller (iz4, say) and for one, in its own words:
# why a question could not be put to it, what a person is asked to agree
# to, what a hook tells the agent and the person at the session, and what
# the hooks' own records come to.  The sentences live here, apart from the
# logic that chooses them, so they can be read and rewritten as writing.
# Four modules decide which one is said, and when, and share this one:
#
#     lib/Do321/Controller.rakumod              the controller and its answers
#     lib/Do321/Controller/ClaudeHooks.rakumod  an answer in Claude Code's terms
#     lib/Do321/Controller/Exercised.rakumod    what the hooks really did
#     lib/Do321/Controller/Hooks.rakumod        the older direct wiring
#
# A sentence with something in it is a sub named for the moment it is
# said; a sentence that never changes is a constant.
#
# A controller's own words (iz4's reason, its last line) are passed
# through as given and are not here.  Neither is 'the IZ4 is invalid: ':
# the checks before a run look for it at the start of a reason
# (lib/Do321/Run/Session/ChecksBeforeItStarts.rakumod), so it stays in
# Controller.rakumod, beside the reason it begins.
#
# This module uses nothing: a hook runs on every tool call and a status
# line every two seconds, and each reads it.
unit module Do321::Controller::Words;

# ------------------------------------------------------------ who is asked

#| How a controller is spoken of where nobody said which one it is.
constant THE-CONTROLLER-UNNAMED is export = 'the controller';

# ------------------------------------------------------------ a question it has no answer for

#| A controller that checks no single action was asked about one.
sub offers-no-action-check(Str $controller --> Str) is export { "{$controller} offers no action check" }

#| A controller that checks no change was asked about one.
sub offers-no-change-check(Str $controller --> Str) is export { "{$controller} offers no change check" }

#| A controller that verifies no finished run was asked to.
sub offers-no-verification(Str $controller --> Str) is export { "{$controller} offers no verification" }

# ------------------------------------------------------------ iz4 could not be asked

#| There is no iz4 on PATH, and none was named.
constant IZ4-IS-NOT-INSTALLED is export = 'iz4 is not installed';

#| A command could not be started at all: the system's reason, a line of it.
sub the-command-could-not-start($why --> Str) is export { "could not start: $why" }

#| A command could not be started: the shell found nothing of that name.
constant THE-COMMAND-WAS-NOT-FOUND is export = 'could not start: not found';

#| A command ran past the time it was given.
sub the-command-timed-out($seconds --> Str) is export { "timed out after {$seconds}s" }

#| A command was ended by a signal.
sub the-command-was-killed($signal --> Str) is export { "was killed by signal $signal" }

#| `iz4 discover` did not run to its own end: how it did not.
sub iz4-discover-did-not-run($how --> Str) is export { "iz4 discover $how" }

#| `iz4 discover` ran and did not answer with its document: this iz4 is too old.
sub this-iz4-offers-no-machine-interface($it-said --> Str) is export {
    "this iz4 offers no machine interface (iz4 discover: {$it-said}); "
        ~ "iz4 0.15.0 or later has it";
}

#| `iz4 context` did not run to its own end: how it did not.
sub iz4-context-did-not-run($how --> Str) is export { "iz4 context $how" }

#| `iz4 context` ran, gave no text, and said nothing of why.
sub iz4-context-exited-with($code --> Str) is export { "iz4 context exited $code" }

# ------------------------------------------------------------ a check that gave no verdict

#| iz4 itself said the check could not run (exit 1): its first line of why.
sub the-check-could-not-run(Str $command, $it-said --> Str) is export {
    "$command could not run (exit 1): {$it-said}";
}

#| In that line's place of a reason, where iz4 gave none.
constant NO-REASON-WAS-GIVEN is export = 'no reason given';

#| What came back is no iz4-check document: the exit code, and what iz4 said instead.
sub the-check-gave-no-result(Str $command, $code, $it-said --> Str) is export {
    "$command (exit $code): {$it-said}";
}

#| In that line's place of what iz4 said, where it said nothing.
constant NO-RESULT-DOCUMENT-CAME is export = 'no result document';

#| The document says one thing and the exit code another, so neither is believed.
sub the-result-and-exit-do-not-agree(Str $command, Str $result, $code --> Str) is export {
    "$command answered \"{$result}\" with exit $code, which do not agree; treated as not run";
}

#| The document's result is a word outside the four a controller may answer with.
sub iz4-answered-an-unknown-result(Str $result --> Str) is export {
    "iz4 answered an unknown result \"$result\"";
}

# ------------------------------------------------------------ what iz4 said, on a receipt

#| A line of the agent's own report of what may be broken, as the
#| receipt's uncertain list carries it.
sub iz4-was-told($line --> Str) is export { "IZ4 $line" }

#| iz4's reason, named as iz4's: on the uncertain list after a warning or
#| a block, and as the first line of what a person is asked to agree to.
sub iz4-gives-as-its-reason(Str $reason --> Str) is export { "IZ4: $reason" }

#| An invariant as a person is shown it, from a document that still gives a number.
sub an-invariant-by-its-number(Str $number --> Str) is export { "Invariant {$number}" }

# ------------------------------------------------------------ what a person is asked to agree to

#| Under a proposed change to what is promised: the command that agrees to it.
sub to-agree-a-person-runs($command --> Str) is export { '  to agree, a person runs: ' ~ $command }

#| Under that: the digest of the proposal, so the yes is to exactly this.
sub the-digest-of-the-proposal($digest --> Str) is export { '  proposal digest: ' ~ $digest }

# ------------------------------------------------------------ iz4's last line

#| iz4's own last line with a notice beside it, never in it: results nobody has seen yet.
sub with-results-nobody-has-seen(Str $line, Str $unseen --> Str) is export { "$line · $unseen unseen" }

# ------------------------------------------------------------ a project's settings that cannot be read

#| Installing or removing hooks found a settings file that is not a JSON object.
sub the-settings-are-not-a-json-object(Str $file --> Str) is export {
    "{$file} is not a JSON object; fix it, then install again\n";
}

#| Removing the older direct wiring found a settings file that does not parse.
sub the-settings-are-not-valid-json(Str $file --> Str) is export {
    "{$file} is not valid JSON; fix it by hand, nothing was changed";
}

# ------------------------------------------------------------ a hook's answer, at the session

#| After the fact nothing can be stopped: what the controller found, shown to the person.
sub what-the-controller-found(Str $who, Str $reason --> Str) is export { "321: $who: {$reason}" }

#| A warning lets the work through: what the controller warns of, shown to the person.
sub the-controller-warns(Str $who, Str $reason --> Str) is export { "321: $who warns: {$reason}" }

#| The controller could not be asked, and this control can only advise:
#| the work goes through, and the person is told nobody checked it.
sub it-was-let-through-unchecked(Str $who, Str $reason --> Str) is export {
    "321: $who did NOT check this: {$reason}. The work was let through unchecked.";
}

#| The controller could not be asked, and this control enforces: the
#| action or the end of the turn is refused.  First what could not be done
#| and why, then what the agent is to do about it, then what a person can.
sub it-was-stopped-unchecked(Str $who, Str $reason, Str $what-to-do, Str $controller --> Str) is export {
    "321: $who enforcement could not be performed: {$reason}\n$what-to-do\n"
        ~ "A person can put it right (restore {$controller}) or take the wiring out: 321 {$controller} remove\n";
}

#| What the agent is to do when the check at the end of a turn did not run.
sub the-turn-may-not-end-unchecked(Str $who --> Str) is export {
    "The finished work was not checked, so this turn was not allowed to end as if it had been. "
        ~ "Say plainly to the person that $who could not check the work, and why.";
}

#| What the agent is to do when the guard before a tool call did not run.
constant THE-ACTION-WAS-STOPPED-UNCHECKED is export =
    "This action was stopped because the check that guards it did not run; "
        ~ "that is not a finding about the action. Do not work around it: tell the person.";

#| A person's yes is needed and the run is headless: said to the agent
#| after what is proposed.
constant NOBODY-CAN-BE-ASKED-FROM-HERE is export =
    'Nobody can be asked from here. Stop this part of the work and put the proposal to a person.';

# ------------------------------------------------------------ what the hooks really did

#| Less than a minute since.
constant ONLY-JUST-NOW is export = 'just now';

#| Minutes, hours or days since, in whole ones.
sub so-long-ago($n, Str $unit --> Str) is export { "$n {$unit}{$n == 1 ?? '' !! 's'} ago" }

#| Added to a status row: calls since the last answer that could not reach the controller.
sub but-checks-could-not-reach($checks, Str $controller --> Str) is export {
    ", but $checks check{$checks == 1 ?? '' !! 's'} could not reach $controller";
}

#| Added to a status row: when the controller last answered.
sub last-checked-so-long-ago(Str $ago --> Str) is export { ", last checked {$ago}" }

#| In the row of counts: the calls the controller answered and let go on.
sub so-many-checked($n --> Str) is export { "{$n} checked" }

#| In the row of counts: the calls where it kept the work back.
sub so-many-kept-back($n --> Str) is export { "{$n} kept back" }

#| In the row of counts: the calls that could not reach it.
sub so-many-unanswered($n --> Str) is export { "{$n} unanswered" }

#| The row of counts itself, over the days the records are kept for.
sub counted-in-the-last-days(Str $counts, $days --> Str) is export { "{$counts} in the last {$days} days" }

#| Ends that row: when the newest record was written.
sub the-latest-was(Str $ago --> Str) is export { "; latest {$ago}" }

# ------------------------------------------------------------ the older direct wiring

#| The note on each harness's record: what a wired hook can and cannot do.
constant A-HOOK-IS-AS-STRONG-AS-ITS-HARNESS is export =
    'a wired hook is only as strong as the harness: pre-edit and stop can refuse, '
        ~ 'session-start can only inject';
