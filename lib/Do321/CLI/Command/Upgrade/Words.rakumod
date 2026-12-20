# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 upgrade' and '321 completion' say, in their own words.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing: lib/Do321/CLI/Command/Upgrade.rakumod
# decides which one is said, and when.  A sentence with something in it is
# a sub named for the moment it is said; a sentence that never changes is
# a constant.  What the upgrade itself refuses (a file that does not match
# its sha256, a release that cannot be reached) is said by
# lib/Do321/CLI/Upgrade/Words.rakumod.
unit module Do321::CLI::Command::Upgrade::Words;

use Do321::Screen::Look;

# ---------------------------------------------------------------- a word it could not take

#| The word after 'upgrade' is none of its three forms.
sub not-a-form-of-upgrade(Str $word --> Str) is export {
    "it is 321 upgrade, 321 upgrade check or 321 upgrade to VERSION, not '$word'";
}

#| 'upgrade to' with no version after it, or something that is not one.
constant SAY-WHICH-VERSION is export = 'say which version: 321 upgrade to 0.9.0';

#| More was typed after 'upgrade' or 'upgrade check' than either takes.
sub no-more-words-after(Str $word --> Str) is export { "it takes no more words after '$word'" }

# ---------------------------------------------------------------- the releases could not be asked

#| The step offered when the latest version could not be looked up.
constant TRY-AGAIN-WHEN-THE-RELEASES-CAN-BE-REACHED is export =
    'this 321 goes on working; try again when the releases can be reached';

# ---------------------------------------------------------------- where this 321 stands

#| The summary beside the title: a newer release is out, or there is none.
sub the-release-is-out(Str $want --> Str) is export { "$want is out" }

#| The summary beside the title when this 321 is the latest, or the one asked for.
constant NOTHING-TO-DO is export = "nothing to do";

#| Beside 'this is:', 'now:' and 'kept:': a 321 by its version, and where its file is.
sub this-version-at($version, $path --> Str) is export { "321 {$version}, at {$path}" }

#| Beside 'latest:': the one asked for by name, or the latest beside this one.
sub not-looked-up-you-asked-for(Str $want --> Str) is export {
    "not looked up: you asked for {$want}, which this is";
}

#| Beside 'latest:', when a newer release is out.
sub the-latest-is-newer(Str $want --> Str) is export { "321 $want" }

#| Beside 'latest:', when this 321 is newer than anything released.
sub the-latest-is-behind-this(Str $want --> Str) is export { "321 $want, which this is ahead of" }

#| Beside 'latest:', when this 321 is the latest release.
sub the-latest-is-this(Str $want --> Str) is export { "321 $want, which this is" }

#| The one next step when a newer release is out.
constant PUT-IT-WHERE-THIS-ONE-IS is export = 'put it where this one is; this one is kept beside it';

#| Said last when there is nothing newer.
sub this-is-the-latest($version --> Str) is export {
    "{glyph('yes')} 321 {$version} is the latest: nothing to do.";
}

# ---------------------------------------------------------------- a 321 no release can replace

#| This 321 was built in a checkout of its own repository.
sub built-in-its-own-repository($file --> Str) is export {
    "this 321 is built in its own repository ({$file}), so a release does not replace it";
}

#| The step offered to a 321 built in its own repository.
constant BRING-THE-REPOSITORY-UP-TO-DATE is export = 'bring the repository up to date and build it there';

#| This 321 runs from its source, with no built file at all.
constant IT-RUNS-FROM-SOURCE is export = 'this 321 runs from source, so there is no file for a release to replace';

#| The step offered to a 321 run from source.
constant BRING-THE-SOURCE-UP-TO-DATE is export = 'bring the source up to date';

#| Windows will not let a running program be written over.
constant WINDOWS-CANNOT-REPLACE-ITSELF is export =
    'on Windows a running program cannot be replaced by itself: '
        ~ 'download the new file and put it in place of this one';

#| The step offered on Windows, above the address of the releases.
constant THE-RELEASES-HAVE-IT is export = 'the releases have it';

# ---------------------------------------------------------------- the upgrade itself

#| The live line while the release comes down.
sub fetching-the-release(Str $want --> Str) is export { "fetching 321 $want ..." }

#| The step offered when the upgrade was refused: nothing here has changed.
constant THIS-ONE-IS-AS-IT-WAS is export = 'this 321 is as it was';

#| The summary beside the title once it is done.
sub from-this-version-to($version, Str $want --> Str) is export { "{$version} to $want" }

#| Beside 'checked:' and 'not checked:': what was established about the file, and what was not.
sub the-file-is-the-one-published(Str $want --> Str) is export {
    "the file is the one release $want published (sha256), and it answers as 321 $want";
}

#| Beside 'not checked:': what the sha256 cannot establish.
constant WHO-BUILT-IT-IS-NOT-CHECKED is export = 'who built it: the sha256 comes from the same place as the file';

#| Beside 'runs:': what becomes of runs that are going now.
constant RUNS-IN-FLIGHT-GO-ON is export = 'any in flight go on as they are; the next one starts on the new 321';

#| Said last, and the step that undoes it.
sub you-are-on(Str $want --> Str) is export { "{glyph('yes')} You are on 321 $want." }

#| The step that undoes the upgrade.
constant TO-GO-BACK is export = 'to go back';

# ---------------------------------------------------------------- 321 completion

#| No shell was named.
constant SAY-WHICH-SHELL is export = 'say which shell: bash, zsh or fish';

#| A shell was named that 321 writes no completion for.
sub no-completion-for($shell --> Str) is export {
    "there is no completion for '$shell'; it is bash, zsh or fish";
}
