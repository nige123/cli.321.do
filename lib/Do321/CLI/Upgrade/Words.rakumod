# Copyright Nige Ltd. Author: Nigel Hamilton.
# Why an upgrade was refused, in its own words.  Each of these is the
# message of the exception an upgrade stops with, and '321 upgrade' says
# it after its own name.  The sentences live here, apart from the logic
# that chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Upgrade.rakumod decides which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.  Every one that follows a
# fetch ends by saying nothing was changed, because nothing was.
unit module Do321::CLI::Upgrade::Words;

# ---------------------------------------------------------------- the tools it calls by name

#| 321 has no HTTP client of its own, and curl did not start.
constant CURL-IS-NEEDED is export = 'curl is needed to fetch a release, and is not on this machine';

#| Neither of the system's sha256 tools is here.
constant A-SHA256-TOOL-IS-NEEDED is export =
    'sha256sum or shasum is needed to check a release, and neither is on this machine';

# ---------------------------------------------------------------- finding the latest release

#| The releases are a directory, and it has no 'latest' file.
sub no-latest-release-is-named(Str $base --> Str) is export { "no latest release is named in $base" }

#| The releases did not answer; what curl said of it follows in brackets.
sub the-releases-could-not-be-reached(Str $curl-said --> Str) is export {
    "the releases could not be reached" ~ ($curl-said ne '' ?? " ($curl-said)" !! '');
}

#| They answered, with an address that names no version.
sub the-releases-named-no-latest-version($address --> Str) is export {
    "the releases did not name a latest version ($address)";
}

# ---------------------------------------------------------------- fetching a release's file

#| No file is published for this kind of machine.
sub nothing-is-published-for-this-system($kernel, $arch --> Str) is export {
    "no 321 is published for this system ({$kernel} {$arch})";
}

#| The releases are a directory, and the file is not in it.
sub the-release-has-no-such-file(Str $version, Str $name, Str $base --> Str) is export {
    "release $version has no $name in $base";
}

#| The file did not come down; what curl said of it follows in brackets.
sub the-file-could-not-be-fetched(Str $name, Str $version, Str $curl-said --> Str) is export {
    "$name of release $version could not be fetched" ~ ($curl-said ne '' ?? " ($curl-said)" !! '');
}

# ---------------------------------------------------------------- checking what came

#| The release publishes no sha256 beside the file.
sub the-release-publishes-no-sha256(Str $version, Str $name --> Str) is export {
    "release $version publishes no sha256 for $name, so the file was not checked and nothing was changed";
}

#| The file's own sha256 is not the one its release published.
sub the-file-is-not-the-one-published(Str $version, Str $got, Str $said --> Str) is export {
    "the file fetched is not the one release $version published (sha256 $got, not $said); "
        ~ 'nothing was changed';
}

#| The file was run once and did not answer as the version asked for.
sub the-file-does-not-run-as(Str $version, Str $answer --> Str) is export {
    "the file fetched does not run here as 321 $version (it said '{$answer}'); nothing was changed";
}

# ---------------------------------------------------------------- putting it in place

#| The directory this 321 is in cannot be written by whoever typed the command.
sub you-cannot-write-where-it-is($dir --> Str) is export {
    "321 is in $dir, which you cannot write to; run this as someone who can";
}

#| The command is a link, and it could not be pointed at the new file.
sub the-link-could-not-be-moved($command, $now, Str $current --> Str) is export {
    "the link $command could not be moved to $now; it still runs $current";
}
