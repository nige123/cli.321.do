# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 <controller> install|status|remove` says, in its own words (the
# controller today is iz4).  The sentences live here, apart from the logic
# that chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Command/Controller.rakumod wires the controller into each
# harness, or looks, and decides which sentence is said, and when.  (A
# harness's verdict and its detail are Do321::Harness::Enforcement's.)  A
# sentence with something in it is a sub named for the moment it is said; a
# sentence that never changes is a constant.
unit module Do321::CLI::Command::Controller::Words;

use Do321::Screen::Look;

# ---- a word it could not read

#| The controller's name with nothing after it.
constant SAY-WHAT-TO-DO-WITH-IT is export = 'say what to do';

#| A word after the controller's name that is not install, status or remove.
sub no-such-controller-word($name, $word --> Str) is export { "there is no '$name $word'" }

#| The name is no controller 321 knows.
sub no-controller-is-called($name --> Str) is export { "321: no controller \"$name\"" }

#| `--harness` named one 321 does not know.
sub no-harness-is-called($name, $harness --> Str) is export {
    "321 $name: no harness \"$harness\" (321 harness detect lists them)";
}

#| There is no harness at all to wire a controller into.
sub no-harness-to-wire-into($name --> Str) is export {
    "321 $name: this 321 knows no harness it can wire a controller into";
}

# ---- a harness's row

#| Under a harness whose wiring an earlier version of the controller wrote
#| itself: 321 took it over, and which controls.
sub adopted-the-earlier-wiring($name, $controls --> Str) is export {
    sprintf('adopted the wiring an earlier %s wrote (%s): its commands are replaced by 321\'s', $name, $controls);
}

# ---- the one next step

#| Nothing governs this workspace: there is no IZ4 to hold anything to.
constant AN-IZ4-HERE-WOULD-SAY-WHAT-IT-IS-FOR is export =
    'an IZ4 here would say what the software is for; iz4 init starts one';

#| The controller is not installed, or could not be driven.
sub make-it-drivable-then-install-again($name --> Str) is export {
    "{$name} cannot be driven here; make it so, then install again";
}

#| A harness still carries wiring an earlier version of the controller wrote.
sub adopt-the-earlier-wiring($name --> Str) is export {
    "adopt the wiring an earlier {$name} wrote, so 321 drives it";
}

#| Some calls from a harness never reached the controller.
sub some-checks-could-not-reach($name --> Str) is export {
    "some checks could not reach {$name}; doctor says whether it can be driven here";
}

#| A harness is wired less strongly than it could be.
constant WIRE-IT-AS-STRONGLY-AS-ALLOWED is export = 'wire it as strongly as the harness allows';

#| After a remove.
constant WIRE-IT-AGAIN-WHEN-WANTED is export = 'wire it again when wanted';

# ---- all is well

#| Said last, when every harness here is guarded; when it last checked work
#| follows only where the hooks' own records say so.
sub all-wired-and-guarded(Str $name, Str $harnesses, Str $last-checked? --> Str) is export {
    all-well('wired', "{$name.uc} is guarded in {$harnesses}"
        ~ ($last-checked.defined ?? ", and it last checked work {$last-checked}" !! '') ~ '.');
}
