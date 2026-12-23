# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Mission;

#| Whether a person wants the full screen, and opening Mission Control,
#| which the entry (bin/321) hands in.

use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::CLI::Env;

#| Mission Control's words go to Mission Control.  The entry that carries
#| it (bin/321) hands it in: it drives this runtime, so the runtime cannot
#| name it.  A build without it says so.
my &MISSION;
sub hand-runs-to(&mission) is export { &MISSION = &mission }

#| Whether a person at a terminal is asking for a screen: both ends are a
#| terminal, nothing asked for a record or the plain form, and Mission
#| Control is in this build.
sub screen-wanted(Env $env, Global $g --> Bool) is export {
    return False without &MISSION;
    return False unless $*KERNEL.name eq 'linux';   # no screen there yet: the help instead
    return False if $g.json-out or $g.brief or brief-on() or is-in('--plain', $env.args);
    my $term = %*ENV<TERM> // '';
    return False if $term eq '' or $term eq 'dumb';
    so $*IN.t && (try $env.stdout.t);
}

sub cmd-mission(Env $env, Global $g, @words --> Int) is export {
    without &MISSION {
        $env.stderr.say("321: '{@words[0]}' needs Mission Control, and this build has none");
        return EXIT-USAGE;
    }
    my @argv = |($g.trust-path ne '' ?? ('--trust', $g.trust-path) !! ()),
               |($g.workspace ne '' ?? ('--workspace', $g.workspace) !! ()),
               |($g.step ne '' ?? ('--step', $g.step) !! ()),
               |($g.brief ?? ('--brief',) !! ()), |($g.json-out ?? ('--json',) !! ()), |@words;
    MISSION(@argv);
}
