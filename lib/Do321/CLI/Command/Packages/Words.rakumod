# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 packages` says, in its own words.  The sentences live here,
# apart from the logic that chooses them, so they can be read and rewritten
# as writing: lib/Do321/CLI/Command/Packages.rakumod writes out, validates,
# digests or shows the package and decides which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said; a
# sentence that never changes is a constant.
unit module Do321::CLI::Command::Packages::Words;

use Do321::Screen::Look;

# --------------------------------------------------------------- asked wrongly

#| `321 packages` alone.
constant SAY-WHAT-TO-DO-WITH-PACKAGES is export = 'say what to do';

#| `321 packages` and one word, where it takes two.
sub packages-needs-more(@words --> Str) is export { "'packages {@words.join(' ')}' needs more" }

#| A word after `321 packages` that it does not know.
sub there-is-no-packages-word($word --> Str) is export { "there is no 'packages $word'" }

# --------------------------------------------------------------- 321 packages builtin

#| The step after a built-in package is written out.
constant RUN-IT-BY-PATH is export = 'run it by path, no trust file needed';

# --------------------------------------------------------------- 321 packages validate

#| The verdict on a directory: a package 321 would load, or why not.
sub the-package-is-valid($id, $version --> Str) is export { "{glyph('yes')} valid: $id $version" }
sub the-package-is-invalid($why --> Str)        is export { "{glyph('no')} invalid: $why" }

#| The step after each verdict.
constant PIN-IT-IN-THE-TRUST-FILE     is export = 'pin it in the trust file so it can be asked by name';
constant FIX-WHAT-IT-NAMES-AND-REPEAT is export = 'fix what it names, then validate again';

# --------------------------------------------------------------- 321 packages digest

#| How many files the digest covers, and whether it was written down.
sub so-many-files-digested(Int $files, Bool :$written --> Str) is export {
    many-of($files, 'file') ~ ($written ?? '; written to DIGEST' !! '');
}

#| The step after a digest: write it down, or, once written, validate.
constant WRITE-IT-AS-THE-DIGEST-FILE is export = 'write it into the package as its DIGEST file';
constant VALIDATE-THE-PACKAGE        is export = 'validate the package';

# --------------------------------------------------------------- 321 packages show

#| The step after reading what a package is.
constant ASK-THE-PACKAGE-SHOWN is export = 'ask it';
