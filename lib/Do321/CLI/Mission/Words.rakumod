# Copyright Nige Ltd. Author: Nigel Hamilton.
# What Mission Control's words say at the shell, where saying it takes a
# choice: one of several sentences, a count, or a mark that depends on the
# terminal.  Each routine is named for the moment it is said and asks the
# dictionary for its pieces by key.  The words themselves, with every sentence
# that needs no choosing, are in lib/Do321/Words/EN/Mission.rakumod.
# lib/Do321/CLI/Mission.rakumod decides when each is said.
unit module Do321::CLI::Mission::Words;

use Do321::Screen::Look;
use Do321::Words;

# The name the program is typed by, as these sentences say it.
my constant $ME = '321';

# ---------------------------------------------------------------- a run, started

#| Beside 'workspace:', when the run works in the workspace as it stands.
sub the-workspace-as-it-stands($workspace --> Str) is export {
    return phrase('mission.the-workspace-as-it-stands.none') if $workspace eq '';
    phrase('mission.the-workspace-as-it-stands', :$workspace);
}

# ---------------------------------------------------------------- stop

#| The live line itself, rewritten in place while the stop is waited for.
sub the-stop-so-far(Str $stop --> Str) is export {
    phrase('mission.the-stop-so-far', mark => glyph('dot'), :$stop);
}

# ---------------------------------------------------------------- an orchestration's receipt

#| After a unit's status: its last run, and which attempt that was.
sub its-last-run(Str $run, Int $attempts --> Str) is export {
    return phrase('mission.its-last-run', :$run) unless $attempts > 1;
    phrase('mission.its-last-run.attempt', :$run, :$attempts);
}

#| Beside 'cost:', the money the runs came to between them.
sub cost-across-the-runs($usd, $runs --> Str) is export {
    phrase('mission.cost-across-the-runs', usd => sprintf('%.2f', $usd), runs => sprintf('%d', $runs));
}
