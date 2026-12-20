# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said of a harness where one is named and shown: what policy held
# it to, what a steer does on it, what it has of its own, why it cannot be
# asked for, and the cells of the compatibility matrix.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/Harness/Names.rakumod decides which one
# is said, and when.  A sentence with something in it is a sub named for
# the moment it is said; a sentence that never changes is a constant.  The
# matrix's row labels and its plain yes and no stay beside the table they
# lay out.
unit module Do321::Harness::Names::Words;

# ------------------------------------------------------------ what policy held a run's harness to

#| The harness could reach its workspace and no more of the machine.
constant ITS-WORKSPACE-AND-NOTHING-ELSE is export = 'its workspace, and nothing else of this machine';

#| The harness kept no session and no state of the work.
constant KEEPING-NOTHING-OF-THE-WORK is export = 'keeping nothing of the work';

# ------------------------------------------------------------ a steer, to the person who sent it

#| The harness is not one this build knows: all that can be promised.
constant SENT-TAKEN-WHEN-IT-CAN is export = 'sent; the run takes it when it can';

#| The harness hands a steer to the agent while it works.
sub sent-and-handed-over-now(Str $harness --> Str) is export { "sent; $harness hands it to the agent now" }

#| The harness cannot: the agent sees the steer between steps.
sub sent-and-taken-when-the-step-ends(Str $harness --> Str) is export {
    "sent; on $harness the agent takes it when its current step ends";
}

# ------------------------------------------------------------ what a harness has of its own

#| Why nothing of a native capability was found: the harness itself is
#| missing.  Names puts 'not found: ' before it, which the code reads.
constant THE-HARNESS-IS-NOT-INSTALLED-HERE is export = 'the harness is not installed here';

#| The capability can be used here now.
constant IT-IS-HERE is export = 'here';

#| Something of it was found, and it cannot be used: why.
sub found-and-not-usable($reason --> Str) is export { "found, not usable: $reason" }

#| Nothing of it was found: why.
sub not-here-because($reason --> Str) is export { "not here: $reason" }

#| A run through 321 used it on the real harness, at this version.
sub used-through-this-runtime-on($version --> Str) is export { "used through 321 on $version" }

#| No run through 321 has used it yet.
constant NOT-YET-USED-THROUGH-THIS-RUNTIME is export = 'not yet used through 321';

#| The whole line for one native capability: by what means, whether it is
#| here, how far it has been proved, and the grant a run needs for it.
sub a-native-capability(Str $capability, $means, Str $state, Str $proof --> Str) is export {
    "$capability by $means: $state; $proof; a run needs the grant $capability";
}

# ------------------------------------------------------------ a harness that cannot be asked for

#| The name is no harness this build knows.
sub no-harness-is-called(Str $name --> Str) is export {
    "no harness is called '$name'; 321 harness can lists them";
}

#| It is known and cannot run on this machine: why.
sub is-not-available-here(Str $harness, $reason --> Str) is export { "$harness is not available here: $reason" }

#| It is installed, and the runtime has no adapter that drives it.
sub is-installed-and-not-driven-yet(Str $harness --> Str) is export {
    "$harness is installed, and this 321 does not drive it yet";
}

# ------------------------------------------------------------ the compatibility matrix

#| How a harness is driven when it is not through the Agent Client Protocol.
constant ITS-OWN-INTERFACE is export = 'its own interface';

#| A figure (cost, tokens) the harness may give and the adapter does not promise.
constant NOT-PROMISED is export = 'not promised';

#| A feature held for the harness by 321 itself.
constant YES-BY-THIS-RUNTIME is export = 'yes, by 321';

#| Added to a cell when the feature was seen to hold on the harness itself.
sub seen-on-version($version --> Str) is export { ', seen on ' ~ $version }
