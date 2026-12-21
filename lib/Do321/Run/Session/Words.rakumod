# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run's session says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Session.rakumod.
unit module Do321::Run::Session::Words;

use Do321::Words;

# ------------------------------------------------------------ a limit that ended the run

#| The run has spent what the package let it spend.
sub the-spend-reached-its-limit($spent, $limit --> Str) is export {
    phrase('session.the-spend-reached-its-limit', spent => sprintf('%.2f', $spent), limit => sprintf('%.2f', $limit));
}
