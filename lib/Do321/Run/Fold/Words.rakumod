# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run's conversation says of the run itself, in its own words: the
# notes between what you said and what the agent said, the mark beside a
# thing you sent, and the few words for its tokens, its model and its cost.
# The sentences live here, apart from the logic that chooses them, so they
# can be read and rewritten as writing: the fold in
# lib/Do321/Run/Fold.rakumod decides which is said, from which event.  A
# sentence with something in it is a sub named for the moment it is said; a
# sentence that never changes is a constant.
#
# The words for a run's phase, outcome and activity are not here: programs
# read those from the status file, and they stay beside the fold.
unit module Do321::Run::Fold::Words;

# ------------------------------------------------------------ as the run begins

#| A run that continues an earlier run of the same request, which keeps its own receipt.
sub a-new-run-of-the-request($earlier-run --> Str) is export {
    "a new run of the request $earlier-run ran; that run's receipt is unchanged";
}

#| A run that goes on from an earlier run's conversation, named by the end of its id.
sub goes-on-from-its-conversation($earlier-run --> Str) is export {
    "goes on from {$earlier-run}'s conversation (←→ to read it)";
}

#| A run that has to wait for another, and why.
sub it-waits-its-turn($why --> Str) is export { "waits its turn: $why" }

#| A run whose wait is over, and why it starts: its turn came, unless the host says otherwise.
sub it-starts-now($why --> Str) is export { "starts now: {$why // 'its turn'}" }

#| Which harness it runs in, and on what where the runtime named a model or an effort.
sub it-runs-in($harness, Str $ran-on --> Str) is export {
    "running in $harness" ~ ($ran-on ne '' ?? " on $ran-on" !! '');
}

#| Every attempt after the first is announced by its number.
sub this-is-attempt(Int $attempt --> Str) is export { "attempt $attempt" }

# ------------------------------------------------------------ what became of a thing you sent

#| Beside a steer the host has handed to the runtime, before the run says more of it.
constant DELIVERED-SO-FAR is export = '· delivered';

#| Beside a steer the runtime has received and not yet applied.
constant RECEIVED-SO-FAR is export = '· received';

#| Beside a steer the runtime applied: the agent has the words.  Taken, never obeyed.
sub it-was-taken-at(Str $hhmm --> Str) is export { "✓ taken $hhmm" }

#| Beside a steer that was refused or rejected.
constant IT-WAS-NOT-DELIVERED is export = '✗ not delivered';

#| Beside a steer the run had heard already.
constant IT-WAS-ALREADY-SENT is export = '· already sent';

#| The host could not hand a directive to the run, and why.
sub not-delivered-because($reason --> Str) is export { "not delivered: $reason" }

#| The runtime took a directive and could not apply it, and why.
sub could-not-apply-because($reason --> Str) is export { "could not apply: $reason" }

# ------------------------------------------------------------ while it works

#| Beside a tool result that failed: the exit code it gave.
sub failed-with-exit($code --> Str) is export { "✗ exit $code" }

#| The run was held at the end of a step.
constant HELD-UNTIL-YOU-RESUME is export = 'held: the current step ended; nothing runs until you resume';

#| A held run goes on.
constant RESUMED-AND-CONTINUING is export = 'resumed: the conversation continues';

#| A stop has reached the run, with the reason where one was given.
sub it-is-stopping($reason --> Str) is export { 'stopping' ~ ($reason ne '' ?? ': ' ~ $reason !! '') }

#| The log reached its limit: from here the agent's words are dropped, and nothing else.
sub the-log-reached-its-limit($megabytes --> Str) is export {
    "the log reached $megabytes MB: "
        ~ "the agent's words from here are not kept, everything else is";
}

# ------------------------------------------------------------ as it ends

#| The words a refusal's remedy begins with.  The runner says them at the
#| head of the step that puts a refusal right, and the fold knows that
#| line by them, to show it last and in the colour of a thing to do.
constant TO-RUN-IT-HERE is export = 'to run it here';

#| The host stopped what the agent had left running when it ended.
sub stopped-what-it-left-running(Int $processes --> Str) is export {
    "stopped $processes process{$processes == 1 ?? '' !! 'es'} the agent left running";
}

#| The runtime went away and left no receipt: the exit code is all there is.
sub the-runtime-left-no-receipt($exit-code --> Str) is export {
    "the runtime exited $exit-code without a receipt";
}

# ------------------------------------------------------------ its tokens, its model, its cost

#| The tokens, where the harness gave one figure for them all.
sub tokens-in-all(Str $count --> Str) is export { $count ~ ' tokens' }

#| The tokens it was sent.
sub tokens-sent-in(Str $count --> Str) is export { $count ~ ' in' }

#| The tokens it wrote.
sub tokens-written-out(Str $count --> Str) is export { $count ~ ' out' }

#| The tokens it read from the harness's cache.
sub tokens-read-from-cache(Str $count --> Str) is export { $count ~ ' read from cache' }

#| The tokens it wrote to the harness's cache.
sub tokens-written-to-cache(Str $count --> Str) is export { $count ~ ' written to cache' }

#| What it is running on: the model the runtime named, or the harness's own, and the effort.
sub what-it-runs-on(Str $model, Str $effort --> Str) is export {
    ($model ne '' ?? $model !! 'its own model') ~ ($effort ne '' ?? ", $effort effort" !! '');
}

#| The cost, while the harness has reported none.
constant NO-COST-YET is export = 'none yet';
