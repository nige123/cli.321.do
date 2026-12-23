# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::GivenResources;

#| What a run is given besides its workspace.  A package says which
#| resources; this machine says where they are.  One that is not here is
#| a refusal, never a guess.  Each one's state is taken before the first
#| attempt, so the receipt can say where the work was done, and whether
#| one given only to read was changed.

use Do321::Protocol;
use Do321::Run::Resources;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::Grants;
use Do321::Words;

class GivenResources is export {
    has @.asked;            # the resources the package names
    has @.here;             # what this machine has, as the caller found it
    has @.problems;         # why some could not be found, where the caller knows
    has Grants $.grants;
    has @.found;            # each resource asked for, as found here
    has %!before;           # each one's state before the first attempt

    #| A caller may hand these over as one list inside another.
    my sub flat-of(@l) { @l.map({ $_ ~~ Positional ?? |@$_ !! $_ }).List }

    #| Find each resource the package names, or refuse.
    method find(--> Refusal) {
        return Refusal unless @!asked;
        my %here = flat-of(@!here).grep(Associative).map({ (.<name> // '').Str => $_ });
        my @absent = @!asked.grep({ !%here{.<name>} }).map({ phrase('runner.a-resource-was-not-found',
            name => .<name>) });
        my @why = flat-of(@!problems) || @absent.List;
        return Refusal.because(phrase('runner.a-resource-is-not-available-here'), @why) if @why or @absent;
        # to change a resource is to change files: the package must be
        # granted that, as for its own workspace
        my @unbacked = @!asked.grep({ (.<access> // '') eq 'write' }).map({ phrase('runner.a-resource-is-to-be-changed',
            name => .<name>) });
        return Refusal.because(phrase('runner.nothing-granted-changes-files'), @unbacked)
            if @unbacked and not $!grants.may-change-files;
        @!found = @!asked.map({ %here{.<name>} });
        %!before = %( @!found.map({ .<name> => resource-state($_) }) );
        Refusal;
    }

    #| Where the work was done: each resource as it is now, beside how it was.
    method evidence(--> List) {
        @!found.map({ resource-evidence($_, (%!before{.<name>} // {}).Hash) }).List;
    }
}
