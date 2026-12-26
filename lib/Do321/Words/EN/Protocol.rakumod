# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Protocol;

# What 321 says under the key 'protocol.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== protocol ====================

    # ---- an agent's identity

    # An agent id with no slash in it, or nothing on one side of it.
    'protocol.agent-id-must-be-domain-and-name' =>
        'agent id "{id}" must be <publisher-domain>/<name>',

    # The name part of an agent id is not a short plain name.
    'protocol.agent-name-must-be-short-and-plain' =>
        'agent name "{name}" must be 2 to 32 lowercase letters or digits',

    # The publisher part of an agent id is neither 'local' nor a domain.
    'protocol.the-publisher-is-no-domain-name' =>
        'publisher "{publisher}" is not a domain name',

    # ---- a time, a duration

    # A timestamp was asked to be parsed and there was nothing in it.
    'protocol.empty-timestamp' =>
        'empty timestamp',

    # A timestamp that is not RFC 3339: thrown by the parser, and the finding
    # on a field that holds one.
    'protocol.must-be-an-rfc3339-timestamp' =>
        'must be an RFC 3339 timestamp',

    # A duration that is not one of Go's ("30m", "1h30m"), the empty one included.
    'protocol.invalid-duration' =>
        'invalid duration "{duration}"',

    # ---- any field

    # A field that must be there is missing or empty.
    'protocol.is-required' =>
        'is required',

    # A field that must be words arrived as something else.
    'protocol.must-be-a-string' =>
        'must be a string',

    # A document's schema field names another schema than the one expected.
    'protocol.must-be-the-schema' =>
        'must be "{want}" (got "{got}")',

    # One value in a list is outside the vocabulary the list is drawn from.
    'protocol.unknown-value' =>
        'unknown value "{value}"',

    # A field holds a word that is none of the few it may be.
    'protocol.must-be-one-of' =>
        'must be one of {allowed} (got "{value}")',

    # A field that names a package, a proposal or what a package supersedes.
    'protocol.must-be-a-ulid' =>
        'must be a ULID',

    # A field that holds a digest.
    'protocol.must-be-a-sha256-digest' =>
        'must be sha256:<hex>',

    # A version, of an agent package or of the agent a work package asks for.
    'protocol.must-be-a-semantic-version' =>
        'must be a semantic version',

    # A path a manifest names: a prompt, a skill, an overlay, an output schema.
    'protocol.must-be-a-safe-relative-path' =>
        'must be a safe relative path',

    # A step's sleep, or a package's timeout.
    'protocol.must-be-a-go-duration' =>
        'must be a Go duration',

    # A limit or a count of retries below nought.
    'protocol.must-not-be-negative' =>
        'must not be negative',

    # The sequence number of a directive or an event.
    'protocol.must-be-a-positive-integer' =>
        'must be a positive integer',

    # A list that must be given, even when there is nothing to put in it.
    'protocol.is-required-though-it-may-be-empty' =>
        'is required (an empty list is allowed)',

    # ---- an agent package's manifest

    # The manifest's name is not a short plain name.
    'protocol.must-be-a-short-plain-name' =>
        'must be 2 to 32 lowercase letters or digits',

    # The manifest's name is not the name its id ends with.
    'protocol.must-equal-the-name-in-the-id' =>
        'must equal the name part of id ("{name}")',

    # The manifest's licence gives neither an SPDX name nor an address.
    'protocol.needs-spdx-or-url' =>
        'needs spdx or url',

    # A package under 'local/' names a publisher domain all the same.
    'protocol.a-local-package-claims-no-publisher' =>
        'a local package must not claim a publisher domain',

    # The manifest's publisher is not the domain its id begins with.
    'protocol.must-equal-the-publisher-in-the-id' =>
        'must equal the publisher part of id ("{domain}")',

    # The manifest names no prompt file.
    'protocol.at-least-one-prompt-file' =>
        'at least one prompt file is required',

    # A capability the manifest both requires and denies.
    'protocol.both-required-and-denied' =>
        '"{capability}" is both required and denied',

    # How many units an agent that delegates may propose, or run at once.
    'protocol.must-be-at-least-one' =>
        'must be at least 1',

    # The manifest allows no placement.
    'protocol.at-least-one-placement' =>
        'at least one placement is required',

    # Two procedures of one manifest share a name.
    'protocol.duplicate-procedure-name' =>
        'duplicate procedure name "{name}"',

    # A procedure says nothing of the objectives it matches.
    'protocol.objective-regex-is-required' =>
        'objectiveRegex is required',

    # A procedure's pattern is no regular expression.
    'protocol.does-not-compile' =>
        'does not compile',

    # A procedure has no steps.
    'protocol.at-least-one-step' =>
        'at least one step is required',

    # A write step's path leaves the workspace.
    'protocol.must-be-a-safe-path-in-the-workspace' =>
        'must be a safe relative path inside the workspace',

    # An assert step names a done condition below the first.
    'protocol.must-be-a-condition-index-from-one' =>
        'must be a 1-based condition index',

    # ---- a work package

    # A git workspace is asked for and no path is given.
    'protocol.is-required-for-a-git-workspace' =>
        'is required for a git workspace',

    # A resource's name has something other than plain characters in it.
    'protocol.must-be-a-plain-resource-name' =>
        'must be letters, digits, dot, dash or underscore',

    # Two resources of one package share a name.
    'protocol.is-named-twice' =>
        'is named twice',

    # A resource's address has a name, password, token or key in it.
    'protocol.must-not-carry-credentials' =>
        'must not carry credentials',

    # ---- an approval

    # The hash an approval carries is not the hash of the parameters beside it.
    'protocol.not-the-hash-of-its-params' =>
        'does not match the canonical hash of approval.params',

    # The proposal an approval carries is not the one its parameters name.
    'protocol.not-the-digest-the-approval-names' =>
        'is not the digest the approval\'s params name',

    # ---- a directive

    # A directive's digest is not the digest of what it says.
    'protocol.not-the-digest-of-the-directive' =>
        'does not match the directive\'s content',

    # ---- a receipt

    # A receipt leaves out one of the three lists that say what became of its directives.
    'protocol.the-three-directive-lists-are-required' =>
        'received, applied and rejected lists are required',

    # A receipt says the run was denied and does not say why.
    'protocol.is-required-when-denied' =>
        'is required when status is denied',

    # A receipt says the run was stopped and does not say by whom.
    'protocol.is-required-when-stopped' =>
        'is required when status is stopped',

    # A receipt's digest is not the digest of what it says.
    'protocol.not-the-digest-of-the-receipt' =>
        'does not match the receipt\'s content',

    # The effort a receipt's plan names is none of the five.
    'protocol.must-be-an-effort' =>
        'must be low, medium, high, xhigh or max',

    # The tier a receipt's plan names is none of the three.
    'protocol.must-be-a-tier' =>
        'must be small, medium or large',

    # A receipt's signature names an algorithm that is not ed25519.
    'protocol.must-be-ed25519' =>
        'must be ed25519',

    # ---- a deployment proposal

    # A planned proposal names no exact revision.
    'protocol.a-planned-proposal-binds-a-revision' =>
        'a planned proposal binds an exact revision',

    # A planned proposal gives no digest of the manifest it read.
    'protocol.a-planned-proposal-binds-the-manifest' =>
        'a planned proposal binds the manifest digest',

    # A proposal leaves out the list of checks it did not perform.
    'protocol.is-required-empty-when-all-was-checked' =>
        'is required (an empty list means every check was performed)',

    # A proposal's digest is not the digest of what it says.
    'protocol.not-the-digest-of-the-proposal' =>
        'does not match the proposal\'s content',

    # ---- a document of no known kind

    # A document names a schema that 321 has no validator for.
    'protocol.unknown-schema' =>
        'unknown schema "{schema}"',

    # ---- a shape: the field tables

    # Code asked for a shape that no table defines.
    'protocol.no-shape-named' =>
        'no shape named {type}',

    # A document, or one nested in it, arrived as something that is no object.
    # The words are Go's encoding/json's, which the shapes stand in for.
    'protocol.cannot-unmarshal-into' =>
        'cannot unmarshal {found} into {where}',

    # A field arrived as another kind of value than its table says: what was
    # found, where, and the Go type that was wanted there.
    'protocol.cannot-unmarshal-as' =>
        'cannot unmarshal {found} into {where} of type {go-type}',

    # A field table spells a kind of field the loader does not know: a
    # mistake in the tables, never in a document.
    'protocol.bad-spec-for' =>
        'bad spec {spec} for {where}',

    # ---- an agent package's manifest

    # A tool step gives a parameter that is not words.
    'protocol.tool-parameters-are-strings' =>
        'tool parameters are strings (a literal, or a {capture} from the objective)',

    # A target names the check that takes its measurement, and the package binds none by that name with a command.
    'protocol.must-name-a-check-with-a-command' =>
        'must name one of completion.checks that has a command to run',

;

#| The English catalogue of the part 'protocol': each key, and its words.
sub protocol-in-english(--> Hash) is export { %in-english }
