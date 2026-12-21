# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Loading;

# What 321 says under the key 'loading.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== loading ====================

    # ---- the grants

    # What the package holds so far and what else it may be given, as a
    # refusal says it in brackets.
    'loading.what-it-holds-and-may-be-given' =>
        'required: {grants}; optional: {optional}',

    # --grant names a capability the package never asked for.
    'loading.the-package-does-not-list-it-as-optional' =>
        '--grant {c}: the package does not list it as optional ({may-be-given})',

    # A slash command needs a capability this agent may not have.
    'loading.the-command-requires-what-it-may-not-be-given' =>
        'the command requires {c}, which {agent} may not be given ({may-be-given})',

    # A grant above the ceiling this machine's policy sets.
    'loading.local-policy-does-not-allow' =>
        'local policy does not allow {c} (policy.capabilityCeiling in {trust-file})',

    # ---- the network

    # --network with a word that is not one of the three.
    'loading.network-must-be-one-of-three' =>
        '--network must be none, provider_only or open',

    # ---- the resources

    # --with NAME:something, where something is neither read nor write.
    'loading.a-resource-is-given-to-read-or-to-write' =>
        '--with {w}: a resource is given to read or to write (--with {name} or --with {name}:write)',

    # --with names a resource this machine does not know.
    'loading.no-resource-here-is-called' =>
        'no resource here is called \'{name}\'; say where it is: 321 resources add {name} <path>',

    # --with NAME:write for an agent granted nothing that changes files.
    'loading.it-is-granted-nothing-that-changes-files' =>
        '--with {name}:write: {agent} is granted nothing that changes files, so it is given \'{name}\' to'
            ~ ' read: --with {name}',

    # The same resource given twice.
    'loading.the-resource-is-said-twice' =>
        '--with {name} is said twice',

    # ---- the step

    # --recall without the step whose reports it names.
    'loading.recall-needs-a-step' =>
        '--recall names reports for a step: give --step too',

    # --step in a run that works in no repository.
    'loading.a-step-needs-a-repository' =>
        '--step {step}: an operation lives in a repository, and this run works in none',

    # ---- the output schema

    # --schema names one the package does not list; those it does follow.
    'loading.it-names-no-such-output-schema' =>
        '{agent} names no output schema \'{schema}\'',

    # The same, with the schemas it does name.
    'loading.it-names-no-such-output-schema.named' =>
        '{agent} names no output schema \'{schema}\'; it names {named}',

    # ---- the skills

    # After a skill refused for want of a grant: how it could be had.
    'loading.an-agent-that-lists-it-takes-it-with-grant' =>
        ' (an agent that lists it as optional takes it with --grant)',
;

#| The English catalogue of the part 'loading': each key, and its words.
sub loading-in-english(--> Hash) is export { %in-english }
