# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 hook` says, in its own words.  `321 hook` is a seam: a harness
# calls it and reads its answer, so nearly everything it prints is the
# adapter's or the controller's, in the harness's own terms, and none of
# that is here.  These are the few sentences that are 321's own: the reason
# kept with a verdict, which a person reads in the hook log and on a
# receipt, and what it says on stderr when work went unchecked.  They live
# apart from the logic that chooses them, so they can be read and rewritten
# as writing: lib/Do321/CLI/Command/Hook.rakumod decides which is said, and
# when.  A sentence with something in it is a sub named for the moment it is
# said; a sentence that never changes is a constant.
unit module Do321::CLI::Command::Hook::Words;

# ---- a call it could not read

#| `321 hook` typed with other than its three words: it is not for people.
constant A-HOOK-IS-CALLED-BY-A-HARNESS is export =
    'it takes a harness, a controller and a control, and is called by a harness';

#| The first word is no harness 321 knows.
sub the-hook-knows-no-harness($harness --> Str) is export { "321 hook: no harness \"$harness\"" }

#| The second is no controller.
sub the-hook-knows-no-controller($name --> Str) is export { "321 hook: no controller \"$name\"" }

#| The third is no control.
sub the-hook-knows-no-control($control --> Str) is export { "321 hook: no control \"$control\"" }

# ---- why a verdict is what it is

#| The controller is not here, or would not answer, and its own reason.
sub the-controller-cannot-be-driven-here($name, $why --> Str) is export {
    "{$name} cannot be driven here: {$why}";
}

#| A session began and the context could not be given to it.
sub the-context-could-not-be-read($why --> Str) is export { "the context could not be read: $why" }

#| A session began and the context reached it.
constant THE-CONTEXT-WAS-DELIVERED is export = 'the context was delivered';

#| A turn ended having used nothing that writes: nothing was owed, so
#| nothing was asked.
constant NOT-ASKED-NOTHING-COULD-CHANGE-FILES is export =
    'not asked: this turn used no tool that can change files';

#| A turn end the harness had refused once already: it ends this time
#| whatever is said, so an agent is never trapped.
constant LET-THROUGH-ALREADY-REFUSED-ONCE is export =
    'let through: this turn end was already refused once (the harness\'s loop guard)';

#| The harness's event translated to no action the controller could be asked about.
sub the-harness-gave-no-action($harness, $control --> Str) is export {
    "{$harness} gave no action for $control";
}

# ---- work that went unchecked is never silent

#| A control that can stop the work, and the controller could not be
#| asked: the work is stopped, and this is why.  The line ends itself.
sub enforcement-could-not-be-performed($controller, $why --> Str) is export {
    "321: {$controller} enforcement could not be performed: {$why}\n";
}

#| A control that cannot stop the work: it went through, and this says so
#| where the person will see it.  The line ends itself.
sub it-did-not-check-this($controller, $why --> Str) is export {
    "321: {$controller} did NOT check this: {$why}. The work was let through unchecked.\n";
}
