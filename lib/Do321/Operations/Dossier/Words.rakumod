# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a step's dossier says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Operations.rakumod.
# lib/Do321/Operations/Dossier.rakumod decides when each is said.
#
# The lines are read by an agent as it starts work, so each says whose word it
# carries and that it is no instruction.  A change here changes what every
# action on a step is told.
unit module Do321::Operations::Dossier::Words;

use Do321::Operations;
use Do321::Words;

# ------------------------------------------------------------ the dossier, a line a thing

#| The first line: where the work sits, and that what follows grants nothing.
sub where-this-work-sits(%core --> Str) is export {
    return phrase('operations.dossier.where-this-work-sits', step => %core<step>,
        operation => %core<operation>, objective => %core<objective>) if %core<title> eq '';
    phrase('operations.dossier.where-this-work-sits.titled', step => %core<step>,
        operation => %core<operation>, title => %core<title>, objective => %core<objective>);
}

#| One thing earlier work left, with the reason it was taken.  A digest
#| told whole runs over several lines, each under its own.
sub what-earlier-work-left(%done, $reason --> Str) is export {
    my $address = short-address(%done<address>);
    my $text    = %done<text>.subst("\n", "\n    ", :g);
    return phrase('operations.dossier.what-earlier-work-left', :$address, :$reason, :$text)
        unless %done<contradictedBy>;
    phrase('operations.dossier.what-earlier-work-left.contradicted', :$address, :$reason, :$text,
        by => %done<contradictedBy>.map(&short-address).join(', '));
}

#| Another action compiled for a step here that has not ended.
sub also-in-flight-here(%action --> Str) is export {
    phrase('operations.dossier.also-in-flight-here', step => short-address(%action<step>), since => %action<since>);
}

#| A question earlier work left open: it may be this action's to settle.
sub left-open-by-earlier-work(%question --> Str) is export {
    phrase('operations.dossier.left-open-by-earlier-work',
        address => short-address(%question<address>), text => %question<text>);
}

#| What comes after this step: to be understood, not done.
sub what-comes-after-for-awareness(%later --> Str) is export {
    phrase('operations.dossier.what-comes-after-for-awareness',
        address => short-address(%later<address>), text => %later<text>);
}

# ------------------------------------------------------------ the closing instruction

#| What the action is asked to leave behind: its report, in a block 321 can read.
sub end-with-a-report-block($step --> Str) is export {
    phrase('operations.dossier.end-with-a-report-block', :$step);
}
