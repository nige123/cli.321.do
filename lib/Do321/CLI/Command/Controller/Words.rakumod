# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 <controller> install|status|remove` says, where saying it takes a
# choice: one of several sentences, a count, or a mark that depends on the
# terminal.  Each routine is named for the moment it is said and asks the
# dictionary for its pieces by key.  The words themselves, with every sentence
# that needs no choosing, are in lib/Do321/Words/EN/Controller.rakumod.
# lib/Do321/CLI/Command/Controller.rakumod decides when each is said.
unit module Do321::CLI::Command::Controller::Words;

use Do321::Words;

# ---- a word it could not read

# ---- a harness's row

#| Under a harness whose wiring an earlier version of the controller wrote
#| itself: 321 took it over, and which controls.
sub adopted-the-earlier-wiring($name, $controls --> Str) is export {
    phrase('controller.command.adopted-the-earlier-wiring',
        name => sprintf('%s', $name), controls => sprintf('%s', $controls));
}

# ---- the one next step

# ---- all is well

#| Said last, when every harness here is guarded; when it last checked work
#| follows only where the hooks' own records say so.
sub all-wired-and-guarded(Str $name, Str $harnesses, Str $last-checked? --> Str) is export {
    return phrase('controller.command.all-wired-and-guarded', name => $name.uc, :$harnesses)
        unless $last-checked.defined;
    phrase('controller.command.all-wired-and-guarded.last-checked', name => $name.uc, :$harnesses, :$last-checked);
}
