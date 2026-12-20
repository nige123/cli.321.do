# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations dossier' says, in its own words.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/CLI/Command/Operations/Dossier.rakumod
# decides which one is said, and when.  A sentence with something in it is
# a sub named for the moment it is said; a sentence that never changes is a
# constant.  The commands a person is shown to type stay beside the logic
# that knows them.
unit module Do321::CLI::Command::Operations::Dossier::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ which step

#| 'dossier' was typed with no step after it, and none is in use.
constant SAY-WHICH-STEP is export = 'say which step';

# ------------------------------------------------------------ what the step would be told

#| One report the dossier keeps: at what level, how large, and why.
#| $always is ALWAYS-KEPT for a report that is never left out, or nothing.
sub kept-in-the-dossier($address, $level, $tokens, $why, $always --> Str) is export {
    "  DONE  $address  $level, $tokens tokens: $why" ~ $always;
}

#| Said after a report the dossier may never leave out.
constant ALWAYS-KEPT is export = ', always kept';

#| No earlier report bears on the step.
constant NOTHING-EARLIER-BEARS-ON-IT-YET is export = '  DONE  nothing earlier work left bears on it yet';

#| How many other actions are under way in this place.
sub in-flight-here($actions --> Str) is export { "  NOW   {many-of($actions, 'other action')} in flight here" }

#| How many things the step is told of that are not its to do.
sub to-be-aware-of($things --> Str) is export { "  NEXT  {many-of($things, 'thing')} to be aware of, not to do" }

# ------------------------------------------------------------ what the dossier weighed

#| The dossier's size against its budget, and how many reports it weighed.
sub its-size-against-its-budget($tokens, $budget, $basis, $considered --> Str) is export {
    "about $tokens tokens of a budget of $budget ($basis), "
        ~ "from {many-of($considered, 'report')} considered";
}

#| What a dossier is never the one to tell.
constant TOLD-WHOLE-BY-THE-RUNTIME is export
    = 'the project\'s IZ4, the done conditions and the authority are told whole by the runtime, '
        ~ 'never by this';

#| The next step under the dossier.
constant RUN-IT-ON-THIS-STEP is export = 'run it on this step';
