# Copyright Nige Ltd. Author: Nigel Hamilton.
# Why a run is refused before it starts, in 321's own words: what was typed
# after `321 AGENT` asks for something the package, the person or local
# policy does not allow.  The sentences live here, apart from the logic that
# chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Package.rakumod makes the work package and decides which one
# is said, and when.  A sentence with something in it is a sub named for the
# moment it is said; a sentence that never changes is a constant.
unit module Do321::CLI::Package::Words;

# --------------------------------------------------------------- the grants

#| What the package holds so far and what else it may be given, as a
#| refusal says it in brackets.
sub what-it-holds-and-may-be-given(@grants, @optional --> Str) is export {
    "required: {@grants.join(', ')}; optional: {@optional.join(', ')}";
}

#| --grant names a capability the package never asked for.
sub the-package-does-not-list-it-as-optional($c, Str $may-be-given --> Str) is export {
    "--grant $c: the package does not list it as optional ($may-be-given)";
}

#| A slash command needs a capability this agent may not have.
sub the-command-requires-what-it-may-not-be-given($c, $agent, Str $may-be-given --> Str) is export {
    "the command requires $c, which $agent may not be given ($may-be-given)";
}

#| A grant above the ceiling this machine's policy sets.
sub local-policy-does-not-allow($c, $trust-file --> Str) is export {
    "local policy does not allow $c (policy.capabilityCeiling in $trust-file)";
}

# --------------------------------------------------------------- the network

#| --network with a word that is not one of the three.
constant NETWORK-MUST-BE-ONE-OF-THREE is export = '--network must be none, provider_only or open';

# --------------------------------------------------------------- the resources

#| --with NAME:something, where something is neither read nor write.
sub a-resource-is-given-to-read-or-to-write($w, $name --> Str) is export {
    "--with {$w}: a resource is given to read or to write (--with $name or --with {$name}:write)";
}

#| --with names a resource this machine does not know.
sub no-resource-here-is-called($name --> Str) is export {
    "no resource here is called '$name'; say where it is: 321 resources add $name <path>";
}

#| --with NAME:write for an agent granted nothing that changes files.
sub it-is-granted-nothing-that-changes-files($name, $agent --> Str) is export {
    "--with {$name}:write: $agent is granted nothing that changes files, "
        ~ "so it is given '$name' to read: --with $name";
}

#| The same resource given twice.
sub the-resource-is-said-twice($name --> Str) is export { "--with $name is said twice" }

# --------------------------------------------------------------- the skills

#| After a skill refused for want of a grant: how it could be had.
constant AN-AGENT-THAT-LISTS-IT-TAKES-IT-WITH-GRANT is export
    = ' (an agent that lists it as optional takes it with --grant)';

# --------------------------------------------------------------- the step

#| --recall without the step whose reports it names.
constant RECALL-NEEDS-A-STEP is export = '--recall names reports for a step: give --step too';

#| --step in a run that works in no repository.
sub a-step-needs-a-repository($step --> Str) is export {
    "--step {$step}: an operation lives in a repository, and this run works in none";
}

# --------------------------------------------------------------- the output schema

#| --schema names one the package does not list; those it does follow.
sub it-names-no-such-output-schema($agent, $schema, @named --> Str) is export {
    "$agent names no output schema '$schema'"
        ~ (@named ?? "; it names {@named.join(', ')}" !! '');
}
