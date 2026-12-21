# Copyright Nige Ltd. Author: Nigel Hamilton.
# What hosting a run says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Host.rakumod.  lib/Do321/Run/Host.rakumod decides when
# each is said.
unit module Do321::Run::Host::Words;

use Do321::Words;

# ------------------------------------------------------------ a run that waits its turn

#| It waits for something it leases, which the runs ahead of it hold.
sub they-hold-what-it-needs(Str $names, Int $runs, Str $leases --> Str) is export {
    phrase('host.they-hold-what-it-needs', :$names, :$leases, n => $runs);
}

#| It waits for its workspace, where the runs ahead of it are at work.
sub they-are-ahead-of-it-in(Str $names, Int $runs, Str $workspace --> Str) is export {
    phrase('host.they-are-ahead-of-it-in', :$names, :$workspace, n => $runs);
}

#| It waits for a place: its agent has as many runs going as policy lets it.
sub the-agent-works-on-so-many-at-once($agent, $limit, Str $names, Int $runs --> Str) is export {
    phrase('host.the-agent-works-on-so-many-at-once', :$agent, :$limit, :$names, n => $runs);
}

# ------------------------------------------------------------ a restart

#| What a person is asked before an ended run's request is run again: what
#| the old run did, and that the new one starts from nothing.
sub run-its-request-again(Str $who, Str $where, Str $also, $files, $tools --> Str) is export {
    phrase('host.run-its-request-again', :$who, :$where, :$also,
        files => phrase('host.run-its-request-again.files', n => $files),
        tools => phrase('host.run-its-request-again.tools', n => $tools));
}
