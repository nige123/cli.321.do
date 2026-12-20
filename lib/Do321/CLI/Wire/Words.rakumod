# Copyright Nige Ltd. Author: Nigel Hamilton.
# The few things the machine-facing invocation says in prose.  A work
# system reads this module's frames by their fields (a protocol error by
# its code, a receipt by its status), and those are not here.  What is
# here is what a person reads when they look: the message beside an error
# code, the summary and detail of a run that was refused before it began,
# and the two lines that go to stderr.  The sentences live apart from the
# logic that chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Wire.rakumod decides which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.
unit module Do321::CLI::Wire::Words;

# ---------------------------------------------------------------- a package that could not be taken

#| The first frame names another schema, or none.
sub expected-a-work-package(Str $expected-schema, Str $schema --> Str) is export {
    "expected schema \"{$expected-schema}\", got \"$schema\"";
}

#| The package is well formed and names no packageId.
constant THE-PACKAGE-HAS-NO-ID is export = 'the work package has no packageId';

#| The package was to come on stdin, and stdin ended first.
constant STDIN-CLOSED-BEFORE-A-PACKAGE is export = 'stdin closed before a work package arrived';

# ---------------------------------------------------------------- a line that is not a directive

#| After the package, every frame is a directive; this one names another schema, or none.
sub expected-a-directive(Str $expected-schema, Str $schema --> Str) is export {
    "expected \"{$expected-schema}\" after the package, got \"$schema\"";
}

# ---------------------------------------------------------------- what a run rests on

#| The file given as what a linked package is told is not one.
sub not-what-a-linked-package-is-told(Str $path --> Str) is export {
    "{$path} is not what a linked package is told";
}

# ---------------------------------------------------------------- a run refused before it began

#| The summary of the denial when the agent cannot be loaded.
constant THE-AGENT-COULD-NOT-BE-LOADED is export = 'the agent package could not be loaded';

#| The reason beneath it when nothing says where the agent is.
constant NO-TRUST-AND-NO-PACKAGE-DIR is export = 'no trust configuration and no --package-dir';

#| The summary of the denial when the run cannot be planned.
constant THE-RUN-COULD-NOT-BE-PLANNED is export = 'the run could not be planned';

#| After what differs from the project's pins: the remedy.
constant TO-FIX-PIN-THAT-VERSION is export =
    '. To fix: pin that version here, or change .321/pins.json with the team';

# ---------------------------------------------------------------- said on stderr

#| The caller stopped reading stdout, so the receipt may be only in its file.
constant STDOUT-DID-NOT-DRAIN is export =
    'stdout did not drain; the receipt was still written to --receipt if given';

#| The receipt could not be written where --receipt asked.
sub the-receipt-file-was-not-written(Str $why --> Str) is export { "receipt file: {$why}" }
