# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a status of enforcement says, where saying it takes a choice: one of
# several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Harness.rakumod.
# lib/Do321/Harness/Enforcement.rakumod decides when each is said.
unit module Do321::Harness::Enforcement::Words;

use Do321::Words;

# ------------------------------------------------------------ the status, line by line

#| The first line where it does: whether 321 can drive the controller
#| here, and what it found.
sub the-project-has(Str $controller, $subject, :$driven --> Str) is export {
    return phrase('harness.enforcement.the-project-has.driven', :$controller, :$subject) if $driven;
    phrase('harness.enforcement.the-project-has.not-driven', :$controller, :$subject);
}

#| The harness the status is about, and whether it was found on this machine.
sub the-harness-is($harness, :$detected --> Str) is export {
    return phrase('harness.enforcement.the-harness-is', :$harness) if $detected;
    phrase('harness.enforcement.the-harness-is.not-detected', :$harness);
}

# ------------------------------------------------------------ what it adds up to

#| The headline, and the levels it is made of when any holds.
sub effective-enforcement($headline, @levels --> Str) is export {
    return phrase('harness.enforcement.effective-enforcement', :$headline) unless @levels;
    phrase('harness.enforcement.effective-enforcement.levels', :$headline, levels => @levels.join(', '));
}

# ------------------------------------------------------------ what an install came to

#| The controller cannot be driven, so install wrote nothing; whether
#| older hooks are still doing their work; and what to do.
sub nothing-was-wired(Str $controller, $reason, :$old-hooks-remain --> Str) is export {
    return phrase('harness.enforcement.nothing-was-wired', :$controller, :$reason) unless $old-hooks-remain;
    phrase('harness.enforcement.nothing-was-wired.old-hooks-remain', :$controller, :$reason);
}
