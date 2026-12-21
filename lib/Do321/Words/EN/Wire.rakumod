# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Wire;

# What 321 says under the key 'wire.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== wire ====================

    # ---- a package that could not be taken

    # The first frame names another schema, or none.
    'wire.expected-a-work-package' =>
        'expected schema "{expected-schema}", got "{schema}"',

    # The package is well formed and names no packageId.
    'wire.the-package-has-no-id' =>
        'the work package has no packageId',

    # The package was to come on stdin, and stdin ended first.
    'wire.stdin-closed-before-a-package' =>
        'stdin closed before a work package arrived',

    # ---- a line that is not a directive

    # After the package, every frame is a directive; this one names another schema, or none.
    'wire.expected-a-directive' =>
        'expected "{expected-schema}" after the package, got "{schema}"',

    # ---- what a run rests on

    # The file given as what a linked package is told is not one.
    'wire.not-what-a-linked-package-is-told' =>
        '{path} is not what a linked package is told',

    # ---- a run refused before it began

    # The summary of the denial when the agent cannot be loaded.
    'wire.the-agent-could-not-be-loaded' =>
        'the agent package could not be loaded',

    # The reason beneath it when nothing says where the agent is.
    'wire.no-trust-and-no-package-dir' =>
        'no trust configuration and no --package-dir',

    # The summary of the denial when the run cannot be planned.
    'wire.the-run-could-not-be-planned' =>
        'the run could not be planned',

    # After what differs from the project's pins: the remedy.
    'wire.to-fix-pin-that-version' =>
        '. To fix: pin that version here, or change .321/pins.json with the team',

    # ---- said on stderr

    # The caller stopped reading stdout, so the receipt may be only in its file.
    'wire.stdout-did-not-drain' =>
        'stdout did not drain; the receipt was still written to --receipt if given',

    # The receipt could not be written where --receipt asked.
    'wire.the-receipt-file-was-not-written' =>
        'receipt file: {why}',
;

#| The English catalogue of the part 'wire': each key, and its words.
sub wire-in-english(--> Hash) is export { %in-english }
