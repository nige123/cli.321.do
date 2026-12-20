# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the protocol says of a document that is not sound, in its own words.
# The sentences live here, apart from the logic that chooses them, so they
# can be read and rewritten as writing: lib/Do321/Protocol.rakumod (the
# validators, identities, times) and lib/Do321/Protocol/Shape.rakumod (the
# field tables) decide which one is said, and when.  A sentence with
# something in it is a sub named for the moment it is said; a sentence that
# never changes is a constant.
#
# Most of these are the second half of a finding: the validators put the
# field's path in front ("packageId: must be a ULID").  Tests that protect
# promises pin them word for word, so a change here is a change to what
# callers are told.
#
# This module uses nothing, and above all not Do321::Protocol: almost every
# module reads that one, and it reads this.
unit module Do321::Protocol::Words;

# ------------------------------------------------------------ an agent's identity

#| An agent id with no slash in it, or nothing on one side of it.
sub agent-id-must-be-domain-and-name(Str $id --> Str) is export {
    "agent id \"$id\" must be <publisher-domain>/<name>";
}

#| The name part of an agent id is not a short plain name.
sub agent-name-must-be-short-and-plain(Str $name --> Str) is export {
    "agent name \"$name\" must be 2 to 32 lowercase letters or digits";
}

#| The publisher part of an agent id is neither 'local' nor a domain.
sub the-publisher-is-no-domain-name(Str $publisher --> Str) is export {
    "publisher \"$publisher\" is not a domain name";
}

# ------------------------------------------------------------ a time, a duration

#| A timestamp was asked to be parsed and there was nothing in it.
constant EMPTY-TIMESTAMP is export = 'empty timestamp';

#| A timestamp that is not RFC 3339: thrown by the parser, and the finding
#| on a field that holds one.
constant MUST-BE-AN-RFC3339-TIMESTAMP is export = 'must be an RFC 3339 timestamp';

#| A duration that is not one of Go's ("30m", "1h30m"), the empty one included.
sub invalid-duration(Str $duration --> Str) is export { "invalid duration \"$duration\"" }

# ------------------------------------------------------------ any field

#| A field that must be there is missing or empty.
constant IS-REQUIRED is export = 'is required';

#| A field that must be words arrived as something else.
constant MUST-BE-A-STRING is export = 'must be a string';

#| A document's schema field names another schema than the one expected.
sub must-be-the-schema(Str $want, Str $got --> Str) is export { "must be \"$want\" (got \"$got\")" }

#| One value in a list is outside the vocabulary the list is drawn from.
sub unknown-value($value --> Str) is export { "unknown value \"$value\"" }

#| A field holds a word that is none of the few it may be.
sub must-be-one-of(@allowed, Str $value --> Str) is export {
    "must be one of {@allowed.join(', ')} (got \"$value\")";
}

#| A field that names a package, a proposal or what a package supersedes.
constant MUST-BE-A-ULID is export = 'must be a ULID';

#| A field that holds a digest.
constant MUST-BE-A-SHA256-DIGEST is export = 'must be sha256:<hex>';

#| A version, of an agent package or of the agent a work package asks for.
constant MUST-BE-A-SEMANTIC-VERSION is export = 'must be a semantic version';

#| A path a manifest names: a prompt, a skill, an overlay, an output schema.
constant MUST-BE-A-SAFE-RELATIVE-PATH is export = 'must be a safe relative path';

#| A step's sleep, or a package's timeout.
constant MUST-BE-A-GO-DURATION is export = 'must be a Go duration';

#| A limit or a count of retries below nought.
constant MUST-NOT-BE-NEGATIVE is export = 'must not be negative';

#| The sequence number of a directive or an event.
constant MUST-BE-A-POSITIVE-INTEGER is export = 'must be a positive integer';

#| A list that must be given, even when there is nothing to put in it.
constant IS-REQUIRED-THOUGH-IT-MAY-BE-EMPTY is export = 'is required (an empty list is allowed)';

# ------------------------------------------------------------ an agent package's manifest

#| The manifest's name is not a short plain name.
constant MUST-BE-A-SHORT-PLAIN-NAME is export = 'must be 2 to 32 lowercase letters or digits';

#| The manifest's name is not the name its id ends with.
sub must-equal-the-name-in-the-id(Str $name --> Str) is export {
    "must equal the name part of id (\"$name\")";
}

#| The manifest's licence gives neither an SPDX name nor an address.
constant NEEDS-SPDX-OR-URL is export = 'needs spdx or url';

#| A package under 'local/' names a publisher domain all the same.
constant A-LOCAL-PACKAGE-CLAIMS-NO-PUBLISHER is export = 'a local package must not claim a publisher domain';

#| The manifest's publisher is not the domain its id begins with.
sub must-equal-the-publisher-in-the-id(Str $domain --> Str) is export {
    "must equal the publisher part of id (\"$domain\")";
}

#| The manifest names no prompt file.
constant AT-LEAST-ONE-PROMPT-FILE is export = 'at least one prompt file is required';

#| A capability the manifest both requires and denies.
sub both-required-and-denied($capability --> Str) is export { "\"$capability\" is both required and denied" }

#| How many units an agent that delegates may propose, or run at once.
constant MUST-BE-AT-LEAST-ONE is export = 'must be at least 1';

#| The manifest allows no placement.
constant AT-LEAST-ONE-PLACEMENT is export = 'at least one placement is required';

#| Two procedures of one manifest share a name.
sub duplicate-procedure-name($name --> Str) is export { "duplicate procedure name \"$name\"" }

#| A procedure says nothing of the objectives it matches.
constant OBJECTIVE-REGEX-IS-REQUIRED is export = 'objectiveRegex is required';

#| A procedure's pattern is no regular expression.
constant DOES-NOT-COMPILE is export = 'does not compile';

#| A procedure has no steps.
constant AT-LEAST-ONE-STEP is export = 'at least one step is required';

#| A write step's path leaves the workspace.
constant MUST-BE-A-SAFE-PATH-IN-THE-WORKSPACE is export = 'must be a safe relative path inside the workspace';

#| An assert step names a done condition below the first.
constant MUST-BE-A-CONDITION-INDEX-FROM-ONE is export = 'must be a 1-based condition index';

#| A tool step gives a parameter that is not words.
constant TOOL-PARAMETERS-ARE-STRINGS is export =
    'tool parameters are strings (a literal, or a {{capture}} from the objective)';

# ------------------------------------------------------------ a work package

#| A git workspace is asked for and no path is given.
constant IS-REQUIRED-FOR-A-GIT-WORKSPACE is export = 'is required for a git workspace';

#| A resource's name has something other than plain characters in it.
constant MUST-BE-A-PLAIN-RESOURCE-NAME is export = 'must be letters, digits, dot, dash or underscore';

#| Two resources of one package share a name.
constant IS-NAMED-TWICE is export = 'is named twice';

#| A resource's address has a name, password, token or key in it.
constant MUST-NOT-CARRY-CREDENTIALS is export = 'must not carry credentials';

# ------------------------------------------------------------ an approval

#| The hash an approval carries is not the hash of the parameters beside it.
constant NOT-THE-HASH-OF-ITS-PARAMS is export = 'does not match the canonical hash of approval.params';

#| The proposal an approval carries is not the one its parameters name.
constant NOT-THE-DIGEST-THE-APPROVAL-NAMES is export = "is not the digest the approval's params name";

# ------------------------------------------------------------ a directive

#| A directive's digest is not the digest of what it says.
constant NOT-THE-DIGEST-OF-THE-DIRECTIVE is export = "does not match the directive's content";

# ------------------------------------------------------------ a receipt

#| A receipt leaves out one of the three lists that say what became of its directives.
constant THE-THREE-DIRECTIVE-LISTS-ARE-REQUIRED is export = 'received, applied and rejected lists are required';

#| A receipt says the run was denied and does not say why.
constant IS-REQUIRED-WHEN-DENIED is export = 'is required when status is denied';

#| A receipt says the run was stopped and does not say by whom.
constant IS-REQUIRED-WHEN-STOPPED is export = 'is required when status is stopped';

#| A receipt's digest is not the digest of what it says.
constant NOT-THE-DIGEST-OF-THE-RECEIPT is export = "does not match the receipt's content";

#| The effort a receipt's plan names is none of the five.
constant MUST-BE-AN-EFFORT is export = 'must be low, medium, high, xhigh or max';

#| The tier a receipt's plan names is none of the three.
constant MUST-BE-A-TIER is export = 'must be small, medium or large';

#| A receipt's signature names an algorithm that is not ed25519.
constant MUST-BE-ED25519 is export = 'must be ed25519';

# ------------------------------------------------------------ a deployment proposal

#| A planned proposal names no exact revision.
constant A-PLANNED-PROPOSAL-BINDS-A-REVISION is export = 'a planned proposal binds an exact revision';

#| A planned proposal gives no digest of the manifest it read.
constant A-PLANNED-PROPOSAL-BINDS-THE-MANIFEST is export = 'a planned proposal binds the manifest digest';

#| A proposal leaves out the list of checks it did not perform.
constant IS-REQUIRED-EMPTY-WHEN-ALL-WAS-CHECKED is export =
    'is required (an empty list means every check was performed)';

#| A proposal's digest is not the digest of what it says.
constant NOT-THE-DIGEST-OF-THE-PROPOSAL is export = "does not match the proposal's content";

# ------------------------------------------------------------ a document of no known kind

#| A document names a schema that 321 has no validator for.
sub unknown-schema($schema --> Str) is export { "unknown schema \"$schema\"" }

# ------------------------------------------------------------ a shape: the field tables

#| Code asked for a shape that no table defines.
sub no-shape-named(Str $type --> Str) is export { "no shape named $type" }

#| A document, or one nested in it, arrived as something that is no object.
#| The words are Go's encoding/json's, which the shapes stand in for.
sub cannot-unmarshal-into(Str $found, Str $where --> Str) is export { "cannot unmarshal $found into $where" }

#| A field arrived as another kind of value than its table says: what was
#| found, where, and the Go type that was wanted there.
sub cannot-unmarshal-as(Str $found, Str $where, Str $go-type --> Str) is export {
    "cannot unmarshal $found into $where of type $go-type";
}

#| A field table spells a kind of field the loader does not know: a
#| mistake in the tables, never in a document.
sub bad-spec-for(Str $spec, Str $where --> Str) is export { "bad spec $spec for $where" }
