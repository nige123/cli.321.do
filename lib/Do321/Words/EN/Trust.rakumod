# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Trust;

# What 321 says under the key 'trust.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== trust.command ====================

    # A word after `321 trust` that is none of its own.
    'trust.command.there-is-no-such-trust-word' =>
        'there is no \'trust {sub}\'',

    # A publisher's heading line: its domain and how many keys it has.
    'trust.command.a-publisher-and-its-keys' =>
        'publisher {domain}: {keys} key(s)',

    # The next step under the trust file.
    'trust.command.check-every-agent-named-loads' =>
        'check that every agent named here loads',

    # `321 trust project` typed outside any project.
    'trust.command.not-inside-a-project' =>
        '321: this is not inside a project: there is no directory to keep pins in',

    # `321 trust project pin` with no agent after it.
    'trust.command.name-the-agent-to-pin' =>
        'name the agent to pin: 321 trust project pin b1ll',

    # A word after `project` that is not `pin`.
    'trust.command.it-is-project-or-project-pin' =>
        'it is project, or project pin AGENT, not \'project {word}\'',

    # The whole list, while the project pins nothing.
    'trust.command.nothing-is-pinned-yet' =>
        '  nothing is pinned for this project yet',

    # A pin whose copy here has the pinned content.
    'trust.command.the-pin-is-the-same-here' =>
        'the same here',

    # A pin for something that is not installed here at all.
    'trust.command.the-pinned-thing-is-not-here' =>
        'not here',

    # A pin whose copy here is another version, with other content.
    'trust.command.here-it-is-other-content' =>
        'here it is {version-here}, with other content',

    # The next step while nothing is pinned.
    'trust.command.pin-the-agent-of-this-project' =>
        'pin the agent this project is worked on with',

    # The next step when a pin differs from what is here.
    'trust.command.get-the-pinned-version-or-change-the-pin' =>
        'get the pinned version here, or change the pin with the team: runs with it are refused until'
            ~ ' they agree',

    # Said last, when every pin matches what is here.
    'trust.command.all-the-pins-match' => %(
        one   => 'All pinned: {n} pin in .321/pins.json match what is here; commit the file to share them.',
        other => 'All pinned: {n} pins in .321/pins.json match what is here; commit the file to share them.',
    ),

    # An agent's row when it loaded.
    'trust.command.it-loads-as-pinned' =>
        'loads as pinned',

    # An agent's row when it did not, with what the loader said.
    'trust.command.it-did-not-load' =>
        'did not load: {why}',

    # The fix for an agent that did not load: where its pin is, and what usually moved.
    'trust.command.fix-the-pin-for' =>
        'fix the pin for {agent} in {trust-file}; the digest or path is what usually moved',

    # The next step when every agent loaded.
    'trust.command.see-the-agents-as-a-list' =>
        'see them as a list',

    # The network nobody has set, said with that fact.
    'trust.command.the-network-by-default' =>
        '{network} (the default)',

    # What an open network means for an agent.
    'trust.command.the-network-is-open' =>
        'an agent may use the network as it works',

    # What no network means: not even the model provider.
    'trust.command.the-network-is-none' =>
        'an agent reaches nothing, its model provider included',

    # What the provider-only network means, and where it cannot be enforced.
    'trust.command.the-network-is-provider-only' =>
        'an agent reaches only its model provider; a shell it is granted cannot be kept off the network,'
            ~ ' so a run with shell.run needs a harness that can, or --network open',

    # A word after `network` that is none of the three.
    'trust.command.not-a-network' =>
        'network is none, provider_only or open, not \'{want}\'',

    # The title when a standing was changed: what it is now, and what it was.
    'trust.command.the-standing-and-what-it-was' =>
        '{now}, was {was}',

    # The title when it was set to what it already is: nothing was written.
    'trust.command.the-standing-already' =>
        '{standing} already',

    # Under a network just set: which runs take it, and which carry their own.
    'trust.command.every-run-started-here-takes-it' =>
        'Every run started here takes it: at the shell, with 321 start, and from Mission Control. One run'
            ~ ' is still narrowed with --network before the agent\'s name. A package another system issues'
            ~ ' carries its own.',

    # The next step once the network is set.
    'trust.command.ask-an-agent-and-it-has-the-network' =>
        'ask an agent, and it has the network',

    # The next step under the network as it stands.
    'trust.command.widen-or-narrow-the-network' =>
        'widen it for every run started here, or narrow it',

    # A limit somebody set.
    'trust.command.this-many-at-once' =>
        '{runs} at once',

    # No limit, which is how it starts.
    'trust.command.no-limit-by-default' =>
        'no limit (the default)',

    # What no limit means for an agent given several runs.
    'trust.command.an-agent-starts-every-run-at-once' =>
        'an agent starts every run it is given at once; only two runs writing in one workspace wait for'
            ~ ' each other',

    # What a limit means: the rest wait their turn, and nothing is refused.
    'trust.command.an-agent-works-on-this-many' => %(
        one   => 'an agent works on {n} thing at once here; a run started past that waits its turn, oldest first',
        other => 'an agent works on {n} things at once here; a run started past that waits its turn, oldest first',
    ),

    # A word after `now` that is neither a number of runs nor `none`.
    'trust.command.not-a-number-of-runs' =>
        'now is a number of runs, 1 or more, or none; not \'{want}\'',

    # Under a limit just set: which runs it holds for, and which it leaves alone.
    'trust.command.it-holds-for-runs-started-from-now-on' =>
        'It holds for runs started here from now on: with 321 start and from Mission Control. A run'
            ~ ' already going is not touched, and a package another system issues is hosted as it stands.',

    # The next step once a limit is set.
    'trust.command.see-who-is-working-and-who-waits' =>
        'see who is working and who waits',

    # The next step under the limit as it stands.
    'trust.command.finish-one-thing-before-the-next' =>
        'have each agent finish one thing before the next',

    # One standing approval: the action, what it may act on, and who approved it.
    'trust.command.it-stands-approved' =>
        '{action} to {targets} stands approved by {approved-by}',

    # The policy approves nothing in advance.
    'trust.command.no-standing-approvals' =>
        'no standing approvals',

    # The limits the policy sets, each already said as its name and value.
    'trust.command.the-limits-that-are-set' =>
        'limits: {limits}',

    # The policy sets no limit.
    'trust.command.no-limits-set' =>
        'no limits set',

    # The adapters the policy carries settings for.
    'trust.command.adapter-settings-for' =>
        'adapter settings for {adapters}',

    # One knowledge store, and how many places may draw on it.
    'trust.command.a-store-for-its-places' => %(
        one   => '{name} for {n} place',
        other => '{name} for {n} places',
    ),

    # The knowledge stores the policy names.
    'trust.command.the-knowledge-stores' =>
        'knowledge: {stores}',

    # The knowledge stores it names that could not be read, and why.
    'trust.command.knowledge-not-read' =>
        'knowledge not read: {why}',

    # Said last, when every agent named in the trust file loaded.
    'trust.command.all-the-agents-load' => %(
        one   => 'All loaded: {n} of {n} agent named here load as pinned.',
        other => 'All loaded: {n} of {n} agents named here load as pinned.',
    ),

    # ==================== trust.digest ====================

    # ---- the package's folder

    # There is nothing where the package was said to be.
    'trust.digest.package-root-does-not-exist' =>
        'package root "{root}" does not exist',

    # The package's own folder is a link to somewhere else.
    'trust.digest.package-root-is-a-symlink' =>
        'package root "{root}" is a symlink',

    # What was named as a package is a file, not a folder.
    'trust.digest.package-root-is-not-a-directory' =>
        'package root "{root}" is not a directory',

    # ---- what a package may hold

    # A link inside the package: refused outright, never skipped.
    'trust.digest.packages-may-not-contain-symlinks' =>
        '"{rel}" is a symlink; packages may not contain symlinks',

    # Something inside that is neither a file nor a folder.
    'trust.digest.not-a-regular-file-in-the-package' =>
        '"{rel}" is not a regular file',

    # A file whose name holds a backslash or a NUL.
    'trust.digest.has-an-unsafe-path' =>
        '"{rel}" has an unsafe path',

    # ---- the DIGEST and SIGNATURE files

    # The DIGEST or the SIGNATURE is not beside the package.
    'trust.digest.no-such-file-beside-the-package' =>
        '{file}: no such file',

    # DIGEST holds something other than one sha256 line.
    'trust.digest.digest-file-is-not-a-digest-line' =>
        'DIGEST file is not a sha256 digest line',

    # Whatever stopped the DIGEST being read, said as a digest failure.
    'trust.digest.about-the-digest' =>
        'digest: {why}',

    # The content was changed after its DIGEST was written.
    'trust.digest.digest-file-is-not-the-content' =>
        'digest: DIGEST says {recorded} but the content is {computed}',

    # The content is not what the caller pinned.
    'trust.digest.pinned-digest-is-not-the-content' =>
        'digest: pinned {want} but the content is {computed}',

    # ---- base64

    # Text that should be base64 and is not.
    'trust.digest.not-base64' =>
        'not base64',

    # ---- a signature over a digest

    # A signature made some way other than ed25519.
    'trust.digest.signature-algorithm-is-unsupported' =>
        'signature: unsupported algorithm "{algorithm}"',

    # The signature names a key, and it is not the one it is checked with.
    'trust.digest.signature-names-another-key' =>
        'signature: key id {key-id} does not name this key',

    # The signature's value cannot be decoded.
    'trust.digest.signature-value-is-not-base64' =>
        'signature: value is not base64',

    # The signature was checked and does not hold.
    'trust.digest.signature-verification-failed' =>
        'signature: verification failed',

    # The SIGNATURE file would not parse.
    'trust.digest.signature-file-is-not-json' =>
        'signature: SIGNATURE is not valid JSON: {why}',

    # ---- a public key

    # A public key given as something other than base64.
    'trust.digest.public-key-is-not-base64' =>
        'public key is not base64',

    # A public key of the wrong length.
    'trust.digest.public-key-is-the-wrong-length' =>
        'public key must be 32 bytes',

    # ==================== trust ====================

    # ---- the trust file

    # Whatever is wrong with a trust file, said with the file it is in.
    'trust.in-the-trust-file' =>
        'trust: {path}: {why}',

    # The file is not the schema this 321 reads.
    'trust.trust-schema-must-be' =>
        'schema must be "{schema}"',

    # ---- a publisher and what it pins

    # A publisher is named by its domain, and this is not one.
    'trust.publisher-is-not-a-domain' =>
        'publisher "{dom}" is not a domain',

    # One of a publisher's keys lacks its id or its public half.
    'trust.publisher-key-needs-its-parts' =>
        'publisher {dom} key[{i}] needs keyId and publicKey',

    # A package a publisher pins has a name that cannot be an agent's.
    'trust.pinned-package-is-not-an-agent-name' =>
        'publisher {dom} package "{name}" is not an agent name',

    # A pin is whole or it is not a pin.
    'trust.pinned-package-needs-its-parts' =>
        'publisher {dom} package {name} needs path, version and digest',

    # The digest a pin gives is not written as one.
    'trust.pinned-digest-must-be-sha256' =>
        'publisher {dom} package {name} digest must be sha256:<hex>',

    # A pin names a trust level that is neither of the two a publisher's
    # package can hold.
    'trust.pinned-trust-must-be-a-level' =>
        'publisher {dom} package {name} trust must be verified or development',

    # A package pinned as verified, under a publisher with no key to verify it.
    'trust.verified-pin-needs-publisher-keys' =>
        'publisher {dom} package {name} is pinned as verified but the publisher has no keys',

    # ---- a local package

    # A local package has a name that cannot be an agent's.
    'trust.local-package-is-not-an-agent-name' =>
        'local package "{name}" is not an agent name',

    # A local package is pinned by its path, and this one gives none.
    'trust.local-package-needs-a-path' =>
        'local package {name} needs a path',

    # ---- a standing approval

    # A standing approval is for a deploy and nothing else.
    'trust.standing-approval-must-be-a-deploy' =>
        'policy.standingApprovals[{i}]: action must be "deploy"',

    # A standing approval says who approves.
    'trust.standing-approval-names-its-person' =>
        'policy.standingApprovals[{i}]: approvedBy names the person approving',

    # A standing approval says what it covers.
    'trust.standing-approval-lists-its-targets' =>
        'policy.standingApprovals[{i}]: targets must list at least one service@target',

    # One of its targets is not written service@target.
    'trust.standing-approval-target-is-misshapen' =>
        'policy.standingApprovals[{i}]: "{t}" is not service@target (either side may be *)',

    # ---- an alias

    # An alias has to be a name a person could type for an agent.
    'trust.alias-is-not-an-agent-name' =>
        'alias "{alias}" is not an agent name',

    # An alias may never take the place of one of 321's own commands.
    'trust.alias-shadows-a-reserved-command' =>
        'alias "{alias}" shadows a reserved command',

    # An alias points at something that is not configured: which, and why.
    'trust.alias-leads-nowhere' =>
        'alias {alias} -> {target}: {why}',

    # ---- a name a person typed

    # What was typed is neither a bare agent name nor publisher/name.
    'trust.not-an-agent-name-or-canonical-id' =>
        '"{name}" is not an agent name or canonical id',

    # Nothing configured answers to the name: how to say which package is meant.
    'trust.no-agent-of-that-name-is-configured' =>
        'no agent "{name}" is configured; use a canonical id such as <publisher>/{name} or add an alias'
            ~ ' to {trust-file}',

    # One publisher's package has that name, but nobody made the name an alias.
    'trust.name-is-not-an-alias' =>
        '"{name}" is not an alias; {candidate} is configured, so use that canonical id or add the alias'
            ~ ' explicitly',

    # More than one configured package has that name.
    'trust.name-is-ambiguous' =>
        '"{name}" is ambiguous between {candidates}; use a canonical id',

    # A local/<name> id that no local package answers to.
    'trust.no-such-local-package' =>
        'no local package "{name}" is configured',

    # A canonical id under a publisher the trust file does not have.
    'trust.publisher-is-not-configured' =>
        'publisher "{domain}" is not configured',

    # The publisher is configured, the package is not.
    'trust.publisher-has-no-such-package' =>
        'publisher {domain} has no package "{name}" configured',

    # ---- a package's files

    # There is no agent.json where the package should be.
    'trust.no-manifest-file-at' =>
        '{file}: no such file',

    # The manifest names a file by a path that could leave the package.
    'trust.not-a-safe-relative-path' =>
        'package: "{rel}" is not a safe relative path',

    # A file the manifest names is not in the package.
    'trust.package-file-is-missing' =>
        'package: {rel}: no such file',

    # A file of the package could not be followed to where it really is.
    'trust.package-file-would-not-resolve' =>
        'package: {rel}: {why}',

    # A file that, followed through its links, lands outside the package.
    'trust.package-file-escapes-the-root' =>
        'package: "{rel}" escapes the package root',

    # Something the manifest names that is a link, a folder or a device.
    'trust.package-file-is-not-regular' =>
        'package: "{rel}" is not a regular file',

    # A schema asked for by its file that the package's manifest does not list.
    'trust.not-an-output-schema-it-lists' =>
        '{rel} is not an output schema {id} lists',

    # ---- loading a pinned package

    # Whatever is wrong with a package's own content, said with where it is.
    'trust.pinned-package-is-unsound' =>
        'package {id} at {path}: {why}',

    # Whatever is wrong with a package's signature, said with whose it is.
    'trust.about-the-package' =>
        'package {id}: {why}',

    # A manifest whose id is not the one it is configured under.
    'trust.declares-another-id' =>
        'package at {path} declares id "{declared}" but is configured as {id}',

    # The content is not what was pinned.
    'trust.content-is-not-the-pinned-digest' =>
        'package {id}: pinned digest {pinned} but the content is {computed}',

    # The manifest's version is not the one pinned.
    'trust.manifest-is-not-the-pinned-version' =>
        'package {id}: pinned version {pinned} but the manifest says {says}',

    # Pinned as verified, and nothing signed it.
    'trust.verified-pin-has-no-signature' =>
        'package {id} is pinned as verified but has no SIGNATURE; pin it as development or sign it',

    # A key the trust file pins for the publisher cannot be read as a key.
    'trust.pinned-key-is-unusable' =>
        'pinned key {key-id}: {why}',

    # The signature is by a key the publisher was never pinned with.
    'trust.signed-by-a-key-not-pinned' =>
        'signature key {key-id} is not a pinned key for this publisher',

    # A trust level this 321 does not know.
    'trust.unknown-trust-level' =>
        'package {id}: unknown trust level "{level}"',

    # ---- what a loaded package is labelled

    # The label of a local package pinned in the trust file.
    'trust.local-unsigned-not-published' =>
        'local package, unsigned, not published',

    # The label of a package loaded straight from a directory.
    'trust.local-by-path-unsigned-not-published' =>
        'local package by path, unsigned, not published',

    # The label of a development pin: never to be read as verified.
    'trust.unsigned-development-package' =>
        '{domain}: unsigned, administrator-pinned development package (not cryptographically verified)',

    # The warning every development pin carries.
    'trust.development-pin-proves-nothing' =>
        'development pin: publisher identity is asserted by the administrator, not proven by a signature',

    # The label of a package whose signature verified: under which key.
    'trust.verified-against-pinned-key' =>
        '{domain}: verified against pinned key {key-id}',

    # ---- a package named by its path

    # Whatever is wrong with a package loaded by path, said with the path.
    'trust.package-by-path-is-unsound' =>
        'package at {root}: {why}',

    # A path may load only a local package; this one claims a publisher.
    'trust.path-may-only-load-a-local-package' =>
        'package at {root} declares publisher {domain}; a path reference may only load a local/<name>'
            ~ ' package. Pin it in trust configuration to load it under that identity',

    # ---- the runtime's own key

    # `321 key new` where a key already is: it is never replaced by accident.
    'trust.a-key-already-exists-at' =>
        'a key already exists at {file}; remove it yourself if you mean to replace it',

    # key.json would not parse.
    'trust.not-a-key-file-because' =>
        '{file}: not a key file: {why}',

    # key.json parsed, and lacks what a key has.
    'trust.not-a-key-file' =>
        '{file}: not a key file',

    # A key of an algorithm this 321 does not sign with.
    'trust.key-algorithm-is-unsupported' =>
        '{file}: unsupported algorithm {algorithm}',

    # ---- a receipt's signature

    # A receipt is signed over its digest, and this one has none.
    'trust.receipt-has-no-digest-to-sign' =>
        'the receipt has no receiptDigest to sign',

    # Asked to verify a receipt nobody signed.
    'trust.receipt-carries-no-signature' =>
        'the receipt carries no signature',

    # The receipt was changed after its digest was taken.
    'trust.receipt-digest-does-not-match' =>
        'the receipt\'s digest does not match its content',

    # ---- ed25519 itself

    # Bytes that decode to no point of the curve: not a key, not a signature.
    'trust.point-is-not-on-the-curve' =>
        'point is not on the curve',

    # A point is written in 32 bytes.
    'trust.point-encoding-is-the-wrong-length' =>
        'point encoding must be 32 bytes',

    # A key pair is made from a 32-byte seed.
    'trust.seed-is-the-wrong-length' =>
        'seed must be 32 bytes',

    # A private key is its seed followed by its public key.
    'trust.private-key-is-the-wrong-length' =>
        'private key must be 64 bytes',

    # ---- loading a pinned package

    # A manifest that claims a publisher, pinned as a local package: where it
    # belongs instead.
    'trust.declares-a-publisher-but-is-pinned-local' =>
        'package at {path} declares id "{declared}" but is configured as the local package {id}; pin it'
            ~ ' under publishers.{publisher} instead (as development if it is unsigned)',
;

#| The English catalogue of the part 'trust': each key, and its words.
sub trust-in-english(--> Hash) is export { %in-english }
