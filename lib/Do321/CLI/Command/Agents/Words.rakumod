# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 agents` and `321 whois` say, where saying it takes a choice: one
# of several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Agents.rakumod.
# lib/Do321/CLI/Command/Agents.rakumod decides when each is said.
#
# What an agent says of itself (its role, its skills, its byline) is the
# package's own words and is never here.  Nor are the files of the built-in
# prompt package: they are a package, written out word for word.
unit module Do321::CLI::Command::Agents::Words;

use Do321::Screen::Look;
use Do321::Words;

# --------------------------------------------------------------- 321 whois: what a harness here has for it

#| One means of a harness's own: there to be used, or why not.
sub a-means-here-or-why-not(%m, Str $harness --> Str) is export {
    return phrase('agents.a-means-here-or-why-not.here', mark => glyph('yes'),
        capability => %m<capability>, means => %m<means>, :$harness) if %m<here>;
    phrase('agents.a-means-here-or-why-not.not-here', mark => glyph('no'),
        capability => %m<capability>, means => %m<means>, :$harness, reason => %m<reason>);
}
