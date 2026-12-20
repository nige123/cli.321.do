# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a status of enforcement says, in its own words: the lines of
# `321 <controller> status`, the one-row verdict, the warnings, and what an
# install came to.  The sentences live here, apart from the logic that
# chooses them, so they can be read and rewritten as writing:
# lib/Do321/Harness/Enforcement.rakumod decides which one is said, and
# when.  A sentence with something in it is a sub named for the moment it
# is said; a sentence that never changes is a constant.  The state of a
# control ('installed', 'legacy', 'through the guards') stays beside the
# logic: it is a field of the status document, and the code reads it back.
unit module Do321::Harness::Enforcement::Words;

# ------------------------------------------------------------ the status, line by line

#| The first line where the project keeps nothing for this controller.
sub no-controller-in-this-project(Str $controller --> Str) is export { "Project: no $controller here" }

#| The first line where it does: whether 321 can drive the controller
#| here, and what it found.
sub the-project-has(Str $controller, $subject, :$driven --> Str) is export {
    "Project: $controller " ~ ($driven ?? 'enabled' !! 'present, not driven') ~ " ($subject)";
}

#| The harness the status is about, and whether it was found on this machine.
sub the-harness-is($harness, :$detected --> Str) is export {
    "Harness: $harness" ~ ($detected ?? '' !! ' (not detected)');
}

#| All there is to say where there is nothing to enforce.
constant NOTHING-TO-ENFORCE is export = 'Nothing to enforce.';

# ------------------------------------------------------------ one control's line

#| The control holds here.
constant IT-HOLDS-HERE is export = 'yes';

#| It holds here, and all it can do in this harness is advise.
constant IT-ONLY-ADVISES-HERE is export = 'yes (advises only)';

#| The context is delivered: that is telling, and it is never called more.
constant THE-AGENT-IS-TOLD is export = 'yes (told to the agent; nothing is refused)';

#| Asking a person: a guard is installed that asks through the harness.
constant A-GUARD-ASKS-THE-PERSON is export = 'yes (a guard asks the person at the session)';

#| The harness cannot hold this control at all.
constant IT-CANNOT-HOLD-HERE is export = 'no';

#| The harness could hold it, and the controller does not ask for it.
constant AVAILABLE-AND-NOT-USED is export = 'available, not used';

#| The controller's own older hook command is still what is wired.
constant OLD-WIRING-STILL-ACTIVE is export = 'old wiring, still active';

#| It could be wired here and is not.
constant IT-IS-NOT-INSTALLED is export = 'not installed';

# ------------------------------------------------------------ what it adds up to

#| The headline, and the levels it is made of when any holds.
sub effective-enforcement($headline, @levels --> Str) is export {
    "Effective enforcement: $headline" ~ (@levels ?? " ({@levels.join(', ')})" !! '');
}

#| What the hooks really did here, as Do321::Controller::Exercised words it.
sub checks-run(Str $what-they-did --> Str) is export { "Checks run: $what-they-did" }

#| Who keeps the wiring, where 321 does.
constant MANAGED-BY-THIS-RUNTIME is export = 'Managed by: 321';

#| Who keeps the wiring, where the controller's own older commands do.
sub managed-by-legacy-wiring(Str $controller, $wiring --> Str) is export {
    "Managed by: legacy $controller wiring "
        ~ "(its own hook commands in $wiring; still active, left as it is)";
}

#| How strong that older wiring is, and what each part of it does.
sub what-the-legacy-wiring-does($mode, Str $what-it-does --> Str) is export {
    "Legacy wiring: $mode (" ~ $what-it-does ~ ')';
}

#| How to move from the older wiring to 321's.
sub how-to-adopt-the-legacy-wiring($controller --> Str) is export {
    "Migration: 321 $controller install adopts it: each old command is replaced by 321's, once";
}

# ------------------------------------------------------------ what old wiring does, control by control

#| At the context: the one thing old wiring does that counts.
constant IT-DELIVERS-THE-CONTEXT is export = 'it delivers the context at session start';

#| At an edit: it refuses one, and that is not a check of any action.
constant IT-REFUSES-ONE-EARLY-EDIT is export =
    'it refuses one edit made before the context was delivered, and checks no action';

#| At the end of a turn: it wants a report, and that is not a check of the change.
constant IT-REFUSES-ONE-UNREPORTED-TURN-END is export =
    'it refuses one turn end that changed files without a report, and checks no change';

#| At any other control.
constant IT-IS-NOT-DRIVEN-BY-THIS-RUNTIME is export = 'it is not driven by 321';

# ------------------------------------------------------------ warnings

#| The controller is in the project and 321 cannot drive it.
sub cannot-be-driven-here(Str $controller, $reason --> Str) is export {
    "$controller cannot be driven here: $reason";
}

#| The harness is not on this machine; the wiring is written all the same.
sub was-not-detected-here(Str $harness, $reason --> Str) is export {
    "$harness was not detected here ($reason); the wiring is written for when it is.";
}

#| A control this harness has no way to intercept.
sub is-not-available-in(Str $control, Str $harness --> Str) is export {
    "$control is not available in $harness: this harness cannot intercept it.";
}

#| A control still wired by the controller's own hook command, what that
#| command does, and that install would adopt it.
sub is-wired-the-old-way(Str $control, Str $what-it-does --> Str) is export {
    "$control is wired the old way (the controller's own hook command): $what-it-does. "
        ~ "It is still active and is left exactly as it is; install to route it through 321.";
}

#| A guard or an end check that can only advise in this harness.
sub only-advises-in(Str $control, Str $harness --> Str) is export {
    "$control only advises in $harness: text reaches the model, nothing is refused.";
}

#| Hook calls that could not reach the controller since it last answered:
#| the one thing among what the hooks did that a person can act on.
sub hook-calls-could-not-reach($calls, $controller --> Str) is export {
    "$calls hook call{$calls == 1 ?? '' !! 's'} since $controller last answered could not reach it, "
        ~ "and the harness stopped those actions; 321 doctor says whether $controller can be driven here.";
}

# ------------------------------------------------------------ the note under a status

#| What a status holds, and what only a run's receipt does.
constant WHAT-A-STATUS-HOLDS is export = 'what is wired, and (exercised) what the hooks really did here; '
    ~ 'a run\'s receipt records the checks of one run and whether its result was verified';

# ------------------------------------------------------------ what an install came to

#| The controller cannot be driven, so install wrote nothing; whether
#| older hooks are still doing their work; and what to do.
sub nothing-was-wired(Str $controller, $reason, :$old-hooks-remain --> Str) is export {
    "$controller cannot be driven here ($reason), "
        ~ "so nothing was wired and nothing was changed."
        ~ ($old-hooks-remain ?? " The hooks an earlier $controller wrote are untouched and still active." !! '')
        ~ " Make $controller drivable, then install again.";
}

#| The install ran, and reading the wiring back found controls missing.
sub still-not-wired-after-installing(@controls --> Str) is export {
    "after installing, these are still not wired: {@controls.join(', ')}";
}

# ------------------------------------------------------------ the verdict, in one row

#| There is no IZ4 in the project.
constant NO-IZ4-NOTHING-TO-ENFORCE is export = 'no IZ4 here: nothing to enforce';

#| How the row begins where the IZ4 is there and cannot be driven.
constant NONE-IZ4-NOT-DRIVEN is export = 'none, IZ4 not driven';

#| Added to the level where the controller's own older commands hold it.
constant BY-OLD-WIRING is export = ' by old wiring';

#| The context reaches the agent, by 321's wiring or the old.
constant CONTEXT-DELIVERED is export = 'context delivered';

#| Nothing delivers the context.
constant NO-CONTEXT is export = 'no context';

#| Both guards are installed and this harness enforces them.
constant EDITS-AND-SHELL-HELD is export = 'edits and shell held';

#| Only the guard on edits is.
constant EDITS-HELD-SHELL-NOT is export = 'edits held, shell not';

#| Only the guard on shell commands is.
constant SHELL-HELD-EDITS-NOT is export = 'shell held, edits not';

#| Neither is, and old wiring still refuses its one early edit.
constant ONE-EDIT-HELD-NO-ACTION-CHECKED is export = 'one edit held, no action checked';

#| Nothing stands before an action at all.
constant NO-ACTION-CHECKED is export = 'no action checked';

#| The end of a turn is put to the controller.
constant THE-TURN-END-CHECKED is export = 'the turn end checked';

#| Old wiring asks for a report there, and checks nothing.
constant A-REPORT-DEMANDED-AT-TURN-END is export = 'a report demanded at turn end';

#| Nothing happens at the end of a turn.
constant THE-TURN-END-UNCHECKED is export = 'the turn end unchecked';

#| At the end of the row, where the harness is not on this machine.
constant HARNESS-NOT-DETECTED-HERE is export = '; harness not detected here';

#| At the end of the row, where there are warnings to read.
sub warnings-to-read($count --> Str) is export { " ($count warning{$count == 1 ?? '' !! 's'}: --verbose)" }
