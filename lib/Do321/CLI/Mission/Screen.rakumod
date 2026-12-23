# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Screen;

#| The full screen: whether it may open, and opening it.

use Do321::Deck::Terminal;
use Do321::CLI::Mission::Saying;

#| Whether the full screen may open: a person at a terminal on both ends,
#| who did not ask for a record (--json, --brief, DO_321_BRIEF=1) and
#| whose terminal can draw one (not TERM=dumb).  NO_COLOR is about colour
#| and does not stop it.
sub screen-allowed(@args --> Bool) is export {
    return False unless screen-supported();
    return False if @args.first('--json' | '--brief' | '--plain').defined;
    return False if records-asked();
    return False if (%*ENV<TERM> // '') eq 'dumb' or (%*ENV<TERM> // '') eq '';
    $*IN.t && $*OUT.t;
}

#| The screen itself, read now that a person has asked for it: every other
#| word of Mission Control answers without it.
sub open-the-screen(
    Str :$focus = '', Bool :$welcome = False, Bool :$demo = False, Str :$story = '', Str :$hal = '' --> Int
) is export {
    require Do321::Deck <&run-deck>;
    run-deck(:$focus, :$welcome, :$demo, :$story, :$hal);
}
