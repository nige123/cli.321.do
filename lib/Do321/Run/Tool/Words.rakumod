# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a bound tool says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Tool.rakumod.  lib/Do321/Run/Tool.rakumod decides when
# each is said.
#
# Most of these are the message of a refusal: they reach a person on the
# receipt of the run whose procedure made the call.
unit module Do321::Run::Tool::Words;

use Do321::Words;

# ------------------------------------------------------------ a status, in a line

#| Every service a status names, each with its state.
sub the-services-in-a-line(@services --> Str) is export {
    phrase('tool.the-services-in-a-line', count => @services.elems, services => @services.join('; '));
}

#| A service whose process is up and whose port answers.
sub the-service-is-running($pid --> Str) is export {
    return phrase('tool.the-service-is-running') unless $pid;
    phrase('tool.the-service-is-running.pid', :$pid);
}
