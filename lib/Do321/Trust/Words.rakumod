# Copyright Nige Ltd. Author: Nigel Hamilton.
# What trust says, in its own words: why a trust file, a name, a package
# or a key is refused, and what a loaded package is labelled.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing.  lib/Do321/Trust.rakumod decides which
# one is said, and when; the small modules beside it share this one:
# lib/Do321/Trust/Keys.rakumod (the runtime's own key and a receipt's
# signature) and lib/Do321/Trust/Ed25519.rakumod (the signing itself).  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.
#
# Many of these are pinned word for word by tests that protect promises
# (t/03-trust.rakutest and t/10-cli.rakutest among them): a change here is
# a change to what a person is told when 321 refuses to load something.
unit module Do321::Trust::Words;

# ------------------------------------------------------------ the trust file

#| Whatever is wrong with a trust file, said with the file it is in.
sub in-the-trust-file($path, $why --> Str) is export {
    "trust: $path: $why";
}

#| The file is not the schema this 321 reads.
sub trust-schema-must-be($schema --> Str) is export {
    "schema must be \"$schema\"";
}

# ------------------------------------------------------------ a publisher and what it pins

#| A publisher is named by its domain, and this is not one.
sub publisher-is-not-a-domain($dom --> Str) is export {
    "publisher \"$dom\" is not a domain";
}

#| One of a publisher's keys lacks its id or its public half.
sub publisher-key-needs-its-parts($dom, $i --> Str) is export {
    "publisher $dom key[$i] needs keyId and publicKey";
}

#| A package a publisher pins has a name that cannot be an agent's.
sub pinned-package-is-not-an-agent-name($dom, $name --> Str) is export {
    "publisher $dom package \"$name\" is not an agent name";
}

#| A pin is whole or it is not a pin.
sub pinned-package-needs-its-parts($dom, $name --> Str) is export {
    "publisher $dom package $name needs path, version and digest";
}

#| The digest a pin gives is not written as one.
sub pinned-digest-must-be-sha256($dom, $name --> Str) is export {
    "publisher $dom package $name digest must be sha256:<hex>";
}

#| A pin names a trust level that is neither of the two a publisher's
#| package can hold.
sub pinned-trust-must-be-a-level($dom, $name --> Str) is export {
    "publisher $dom package $name trust must be verified or development";
}

#| A package pinned as verified, under a publisher with no key to verify it.
sub verified-pin-needs-publisher-keys($dom, $name --> Str) is export {
    "publisher $dom package $name is pinned as verified but the publisher has no keys";
}

# ------------------------------------------------------------ a local package

#| A local package has a name that cannot be an agent's.
sub local-package-is-not-an-agent-name($name --> Str) is export {
    "local package \"$name\" is not an agent name";
}

#| A local package is pinned by its path, and this one gives none.
sub local-package-needs-a-path($name --> Str) is export {
    "local package $name needs a path";
}

# ------------------------------------------------------------ a standing approval

#| A standing approval is for a deploy and nothing else.
sub standing-approval-must-be-a-deploy($i --> Str) is export {
    "policy.standingApprovals[$i]: action must be \"deploy\"";
}

#| A standing approval says who approves.
sub standing-approval-names-its-person($i --> Str) is export {
    "policy.standingApprovals[$i]: approvedBy names the person approving";
}

#| A standing approval says what it covers.
sub standing-approval-lists-its-targets($i --> Str) is export {
    "policy.standingApprovals[$i]: targets must list at least one service\@target";
}

#| One of its targets is not written service@target.
sub standing-approval-target-is-misshapen($i, $t --> Str) is export {
    "policy.standingApprovals[$i]: \"$t\" is not service\@target (either side may be *)";
}

# ------------------------------------------------------------ an alias

#| An alias has to be a name a person could type for an agent.
sub alias-is-not-an-agent-name($alias --> Str) is export {
    "alias \"$alias\" is not an agent name";
}

#| An alias may never take the place of one of 321's own commands.
sub alias-shadows-a-reserved-command($alias --> Str) is export {
    "alias \"$alias\" shadows a reserved command";
}

#| An alias points at something that is not configured: which, and why.
sub alias-leads-nowhere($alias, $target, $why --> Str) is export {
    "alias $alias -> $target: $why";
}

# ------------------------------------------------------------ a name a person typed

#| What was typed is neither a bare agent name nor publisher/name.
sub not-an-agent-name-or-canonical-id($name --> Str) is export {
    "\"$name\" is not an agent name or canonical id";
}

#| Nothing configured answers to the name: how to say which package is meant.
sub no-agent-of-that-name-is-configured($name, $trust-file --> Str) is export {
    "no agent \"$name\" is configured; use a canonical id such as <publisher>/$name "
        ~ "or add an alias to $trust-file";
}

#| One publisher's package has that name, but nobody made the name an alias.
sub name-is-not-an-alias($name, $candidate --> Str) is export {
    "\"$name\" is not an alias; $candidate is configured, "
        ~ "so use that canonical id or add the alias explicitly";
}

#| More than one configured package has that name.
sub name-is-ambiguous($name, @candidates --> Str) is export {
    "\"$name\" is ambiguous between {@candidates.join(', ')}; use a canonical id";
}

#| A local/<name> id that no local package answers to.
sub no-such-local-package($name --> Str) is export {
    "no local package \"$name\" is configured";
}

#| A canonical id under a publisher the trust file does not have.
sub publisher-is-not-configured($domain --> Str) is export {
    "publisher \"$domain\" is not configured";
}

#| The publisher is configured, the package is not.
sub publisher-has-no-such-package($domain, $name --> Str) is export {
    "publisher $domain has no package \"$name\" configured";
}

# ------------------------------------------------------------ a package's files

#| There is no agent.json where the package should be.
sub no-manifest-file-at($file --> Str) is export {
    "$file: no such file";
}

#| The manifest names a file by a path that could leave the package.
sub not-a-safe-relative-path($rel --> Str) is export {
    "package: \"$rel\" is not a safe relative path";
}

#| A file the manifest names is not in the package.
sub package-file-is-missing($rel --> Str) is export {
    "package: $rel: no such file";
}

#| A file of the package could not be followed to where it really is.
sub package-file-would-not-resolve($rel, $why --> Str) is export {
    "package: $rel: $why";
}

#| A file that, followed through its links, lands outside the package.
sub package-file-escapes-the-root($rel --> Str) is export {
    "package: \"$rel\" escapes the package root";
}

#| Something the manifest names that is a link, a folder or a device.
sub package-file-is-not-regular($rel --> Str) is export {
    "package: \"$rel\" is not a regular file";
}

#| A schema asked for by its file that the package's manifest does not list.
sub not-an-output-schema-it-lists($rel, $id --> Str) is export {
    "$rel is not an output schema $id lists";
}

# ------------------------------------------------------------ loading a pinned package

#| Whatever is wrong with a package's own content, said with where it is.
sub pinned-package-is-unsound($id, $path, $why --> Str) is export {
    "package $id at $path: $why";
}

#| Whatever is wrong with a package's signature, said with whose it is.
sub about-the-package($id, $why --> Str) is export {
    "package $id: $why";
}

#| A manifest that claims a publisher, pinned as a local package: where it
#| belongs instead.
sub declares-a-publisher-but-is-pinned-local($path, $declared, $id --> Str) is export {
    "package at $path declares id \"$declared\" but is configured as the local package $id; "
        ~ "pin it under publishers.{$declared.split('/', 2)[0]} instead (as development if it is unsigned)";
}

#| A manifest whose id is not the one it is configured under.
sub declares-another-id($path, $declared, $id --> Str) is export {
    "package at $path declares id \"$declared\" but is configured as $id";
}

#| The content is not what was pinned.
sub content-is-not-the-pinned-digest($id, $pinned, $computed --> Str) is export {
    "package $id: pinned digest $pinned but the content is $computed";
}

#| The manifest's version is not the one pinned.
sub manifest-is-not-the-pinned-version($id, $pinned, $says --> Str) is export {
    "package $id: pinned version $pinned but the manifest says $says";
}

#| Pinned as verified, and nothing signed it.
sub verified-pin-has-no-signature($id --> Str) is export {
    "package $id is pinned as verified but has no SIGNATURE; pin it as development or sign it";
}

#| A key the trust file pins for the publisher cannot be read as a key.
sub pinned-key-is-unusable($key-id, $why --> Str) is export {
    "pinned key $key-id: $why";
}

#| The signature is by a key the publisher was never pinned with.
sub signed-by-a-key-not-pinned($key-id --> Str) is export {
    "signature key $key-id is not a pinned key for this publisher";
}

#| A trust level this 321 does not know.
sub unknown-trust-level($id, $level --> Str) is export {
    "package $id: unknown trust level \"$level\"";
}

# ------------------------------------------------------------ what a loaded package is labelled

#| The label of a local package pinned in the trust file.
constant LOCAL-UNSIGNED-NOT-PUBLISHED is export = 'local package, unsigned, not published';

#| The label of a package loaded straight from a directory.
constant LOCAL-BY-PATH-UNSIGNED-NOT-PUBLISHED is export = 'local package by path, unsigned, not published';

#| The label of a development pin: never to be read as verified.
sub unsigned-development-package($domain --> Str) is export {
    "$domain: unsigned, administrator-pinned development package "
        ~ "(not cryptographically verified)";
}

#| The warning every development pin carries.
constant DEVELOPMENT-PIN-PROVES-NOTHING is export =
    'development pin: publisher identity is asserted by the administrator, '
        ~ 'not proven by a signature';

#| The label of a package whose signature verified: under which key.
sub verified-against-pinned-key($domain, $key-id --> Str) is export {
    "$domain: verified against pinned key $key-id";
}

# ------------------------------------------------------------ a package named by its path

#| Whatever is wrong with a package loaded by path, said with the path.
sub package-by-path-is-unsound($root, $why --> Str) is export {
    "package at $root: $why";
}

#| A path may load only a local package; this one claims a publisher.
sub path-may-only-load-a-local-package($root, $domain --> Str) is export {
    "package at $root declares publisher $domain; "
        ~ "a path reference may only load a local/<name> package. "
        ~ "Pin it in trust configuration to load it under that identity";
}

# ------------------------------------------------------------ the runtime's own key

#| `321 key new` where a key already is: it is never replaced by accident.
sub a-key-already-exists-at($file --> Str) is export {
    "a key already exists at $file; remove it yourself if you mean to replace it";
}

#| key.json would not parse.
sub not-a-key-file-because($file, $why --> Str) is export {
    "$file: not a key file: $why";
}

#| key.json parsed, and lacks what a key has.
sub not-a-key-file($file --> Str) is export {
    "$file: not a key file";
}

#| A key of an algorithm this 321 does not sign with.
sub key-algorithm-is-unsupported($file, $algorithm --> Str) is export {
    "$file: unsupported algorithm $algorithm";
}

# ------------------------------------------------------------ a receipt's signature

#| A receipt is signed over its digest, and this one has none.
constant RECEIPT-HAS-NO-DIGEST-TO-SIGN is export = 'the receipt has no receiptDigest to sign';

#| Asked to verify a receipt nobody signed.
constant RECEIPT-CARRIES-NO-SIGNATURE is export = 'the receipt carries no signature';

#| The receipt was changed after its digest was taken.
constant RECEIPT-DIGEST-DOES-NOT-MATCH is export = "the receipt's digest does not match its content";

# ------------------------------------------------------------ ed25519 itself

#| Bytes that decode to no point of the curve: not a key, not a signature.
constant POINT-IS-NOT-ON-THE-CURVE is export = 'point is not on the curve';

#| A point is written in 32 bytes.
constant POINT-ENCODING-IS-THE-WRONG-LENGTH is export = 'point encoding must be 32 bytes';

#| A key pair is made from a 32-byte seed.
constant SEED-IS-THE-WRONG-LENGTH is export = 'seed must be 32 bytes';

#| A private key is its seed followed by its public key.
constant PRIVATE-KEY-IS-THE-WRONG-LENGTH is export = 'private key must be 64 bytes';
