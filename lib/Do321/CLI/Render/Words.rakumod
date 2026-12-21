# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run says on a person's screen, where saying it takes a choice: one of
# several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Render.rakumod.
# lib/Do321/CLI/Render.rakumod decides when each is said.
unit module Do321::CLI::Render::Words;

use Do321::Words;

# ---------------------------------------------------------------- the receipt: what it cost

#| What was spent: the money, the turns and the attempts.
sub spent-over-turns-and-attempts(Str $usd, Int $turns, Int $attempts --> Str) is export {
    phrase('render.spent-over-turns-and-attempts', :$usd,
        turns    => phrase('render.spent-over-turns-and-attempts.turns', n => $turns),
        attempts => phrase('render.spent-over-turns-and-attempts.attempts', n => $attempts));
}
