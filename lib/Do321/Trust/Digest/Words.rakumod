# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the digest and signature checks say, in their own words: why a
# package's folder cannot be digested, why its DIGEST or its SIGNATURE does
# not hold, why a key cannot be read.  The sentences live here, apart from
# the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/Trust/Digest.rakumod decides which one is said, and
# when.  A sentence with something in it is a sub named for the moment it
# is said; a sentence that never changes is a constant.
#
# Tests that protect promises pin many of these word for word
# (t/02-digest.rakutest among them).
unit module Do321::Trust::Digest::Words;

# ------------------------------------------------------------ the package's folder

#| There is nothing where the package was said to be.
sub package-root-does-not-exist($root --> Str) is export {
    "package root \"$root\" does not exist";
}

#| The package's own folder is a link to somewhere else.
sub package-root-is-a-symlink($root --> Str) is export {
    "package root \"$root\" is a symlink";
}

#| What was named as a package is a file, not a folder.
sub package-root-is-not-a-directory($root --> Str) is export {
    "package root \"$root\" is not a directory";
}

# ------------------------------------------------------------ what a package may hold

#| A link inside the package: refused outright, never skipped.
sub packages-may-not-contain-symlinks($rel --> Str) is export {
    "\"$rel\" is a symlink; packages may not contain symlinks";
}

#| Something inside that is neither a file nor a folder.
sub not-a-regular-file-in-the-package($rel --> Str) is export {
    "\"$rel\" is not a regular file";
}

#| A file whose name holds a backslash or a NUL.
sub has-an-unsafe-path($rel --> Str) is export {
    "\"$rel\" has an unsafe path";
}

# ------------------------------------------------------------ the DIGEST and SIGNATURE files

#| The DIGEST or the SIGNATURE is not beside the package.
sub no-such-file-beside-the-package($file --> Str) is export {
    "$file: no such file";
}

#| DIGEST holds something other than one sha256 line.
constant DIGEST-FILE-IS-NOT-A-DIGEST-LINE is export = 'DIGEST file is not a sha256 digest line';

#| Whatever stopped the DIGEST being read, said as a digest failure.
sub about-the-digest($why --> Str) is export {
    "digest: " ~ $why;
}

#| The content was changed after its DIGEST was written.
sub digest-file-is-not-the-content($recorded, $computed --> Str) is export {
    "digest: DIGEST says $recorded but the content is $computed";
}

#| The content is not what the caller pinned.
sub pinned-digest-is-not-the-content($want, $computed --> Str) is export {
    "digest: pinned $want but the content is $computed";
}

# ------------------------------------------------------------ base64

#| Text that should be base64 and is not.
constant NOT-BASE64 is export = 'not base64';

# ------------------------------------------------------------ a signature over a digest

#| A signature made some way other than ed25519.
sub signature-algorithm-is-unsupported($algorithm --> Str) is export {
    "signature: unsupported algorithm \"$algorithm\"";
}

#| The signature names a key, and it is not the one it is checked with.
sub signature-names-another-key($key-id --> Str) is export {
    "signature: key id $key-id does not name this key";
}

#| The signature's value cannot be decoded.
constant SIGNATURE-VALUE-IS-NOT-BASE64 is export = 'signature: value is not base64';

#| The signature was checked and does not hold.
constant SIGNATURE-VERIFICATION-FAILED is export = 'signature: verification failed';

#| The SIGNATURE file would not parse.
sub signature-file-is-not-json($why --> Str) is export {
    "signature: SIGNATURE is not valid JSON: $why";
}

# ------------------------------------------------------------ a public key

#| A public key given as something other than base64.
constant PUBLIC-KEY-IS-NOT-BASE64 is export = 'public key is not base64';

#| A public key of the wrong length.
constant PUBLIC-KEY-IS-THE-WRONG-LENGTH is export = 'public key must be 32 bytes';
