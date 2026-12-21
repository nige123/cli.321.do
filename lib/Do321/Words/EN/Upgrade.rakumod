# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Upgrade;

# What 321 says under the key 'upgrade.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== upgrade.command ====================

    # ---- a word it could not take

    # The word after 'upgrade' is none of its three forms.
    'upgrade.command.not-a-form-of-upgrade' =>
        'it is 321 upgrade, 321 upgrade check or 321 upgrade to VERSION, not \'{word}\'',

    # 'upgrade to' with no version after it, or something that is not one.
    'upgrade.command.say-which-version' =>
        'say which version: 321 upgrade to 0.9.0',

    # More was typed after 'upgrade' or 'upgrade check' than either takes.
    'upgrade.command.no-more-words-after' =>
        'it takes no more words after \'{word}\'',

    # ---- the releases could not be asked

    # The step offered when the latest version could not be looked up.
    'upgrade.command.try-again-when-the-releases-can-be-reached' =>
        'this 321 goes on working; try again when the releases can be reached',

    # ---- where this 321 stands

    # The summary beside the title: a newer release is out, or there is none.
    'upgrade.command.the-release-is-out' =>
        '{want} is out',

    # The summary beside the title when this 321 is the latest, or the one asked for.
    'upgrade.command.nothing-to-do' =>
        'nothing to do',

    # Beside 'this is:', 'now:' and 'kept:': a 321 by its version, and where its file is.
    'upgrade.command.this-version-at' =>
        '321 {version}, at {path}',

    # Beside 'latest:': the one asked for by name, or the latest beside this one.
    'upgrade.command.not-looked-up-you-asked-for' =>
        'not looked up: you asked for {want}, which this is',

    # Beside 'latest:', when a newer release is out.
    'upgrade.command.the-latest-is-newer' =>
        '321 {want}',

    # Beside 'latest:', when this 321 is newer than anything released.
    'upgrade.command.the-latest-is-behind-this' =>
        '321 {want}, which this is ahead of',

    # Beside 'latest:', when this 321 is the latest release.
    'upgrade.command.the-latest-is-this' =>
        '321 {want}, which this is',

    # The one next step when a newer release is out.
    'upgrade.command.put-it-where-this-one-is' =>
        'put it where this one is; this one is kept beside it',

    # ---- a 321 no release can replace

    # This 321 was built in a checkout of its own repository.
    'upgrade.command.built-in-its-own-repository' =>
        'this 321 is built in its own repository ({file}), so a release does not replace it',

    # The step offered to a 321 built in its own repository.
    'upgrade.command.bring-the-repository-up-to-date' =>
        'bring the repository up to date and build it there',

    # This 321 runs from its source, with no built file at all.
    'upgrade.command.it-runs-from-source' =>
        'this 321 runs from source, so there is no file for a release to replace',

    # The step offered to a 321 run from source.
    'upgrade.command.bring-the-source-up-to-date' =>
        'bring the source up to date',

    # Windows will not let a running program be written over.
    'upgrade.command.windows-cannot-replace-itself' =>
        'on Windows a running program cannot be replaced by itself: download the new file and put it in'
            ~ ' place of this one',

    # The step offered on Windows, above the address of the releases.
    'upgrade.command.the-releases-have-it' =>
        'the releases have it',

    # ---- the upgrade itself

    # The live line while the release comes down.
    'upgrade.command.fetching-the-release' =>
        'fetching 321 {want} ...',

    # The step offered when the upgrade was refused: nothing here has changed.
    'upgrade.command.this-one-is-as-it-was' =>
        'this 321 is as it was',

    # The summary beside the title once it is done.
    'upgrade.command.from-this-version-to' =>
        '{version} to {want}',

    # Beside 'checked:' and 'not checked:': what was established about the file, and what was not.
    'upgrade.command.the-file-is-the-one-published' =>
        'the file is the one release {want} published (sha256), and it answers as 321 {want}',

    # Beside 'not checked:': what the sha256 cannot establish.
    'upgrade.command.who-built-it-is-not-checked' =>
        'who built it: the sha256 comes from the same place as the file',

    # Beside 'runs:': what becomes of runs that are going now.
    'upgrade.command.runs-in-flight-go-on' =>
        'any in flight go on as they are; the next one starts on the new 321',

    # The step that undoes the upgrade.
    'upgrade.command.to-go-back' =>
        'to go back',

    # ---- 321 completion

    # No shell was named.
    'upgrade.command.say-which-shell' =>
        'say which shell: bash, zsh or fish',

    # A shell was named that 321 writes no completion for.
    'upgrade.command.no-completion-for' =>
        'there is no completion for \'{shell}\'; it is bash, zsh or fish',

    # ---- where this 321 stands

    # Said last when there is nothing newer.
    'upgrade.command.this-is-the-latest' =>
        '{mark} 321 {version} is the latest: nothing to do.',

    # ---- the upgrade itself

    # Said last, and the step that undoes it.
    'upgrade.command.you-are-on' =>
        '{mark} You are on 321 {want}.',

    # ==================== upgrade ====================

    # ---- the tools it calls by name

    # 321 has no HTTP client of its own, and curl did not start.
    'upgrade.curl-is-needed' =>
        'curl is needed to fetch a release, and is not on this machine',

    # Neither of the system's sha256 tools is here.
    'upgrade.a-sha256-tool-is-needed' =>
        'sha256sum or shasum is needed to check a release, and neither is on this machine',

    # ---- finding the latest release

    # The releases are a directory, and it has no 'latest' file.
    'upgrade.no-latest-release-is-named' =>
        'no latest release is named in {base}',

    # They answered, with an address that names no version.
    'upgrade.the-releases-named-no-latest-version' =>
        'the releases did not name a latest version ({address})',

    # ---- fetching a release's file

    # No file is published for this kind of machine.
    'upgrade.nothing-is-published-for-this-system' =>
        'no 321 is published for this system ({kernel} {arch})',

    # The releases are a directory, and the file is not in it.
    'upgrade.the-release-has-no-such-file' =>
        'release {version} has no {name} in {base}',

    # ---- checking what came

    # The release publishes no sha256 beside the file.
    'upgrade.the-release-publishes-no-sha256' =>
        'release {version} publishes no sha256 for {name}, so the file was not checked and nothing was changed',

    # The file's own sha256 is not the one its release published.
    'upgrade.the-file-is-not-the-one-published' =>
        'the file fetched is not the one release {version} published (sha256 {got}, not {said}); nothing'
            ~ ' was changed',

    # The file was run once and did not answer as the version asked for.
    'upgrade.the-file-does-not-run-as' =>
        'the file fetched does not run here as 321 {version} (it said \'{answer}\'); nothing was changed',

    # ---- putting it in place

    # The directory this 321 is in cannot be written by whoever typed the command.
    'upgrade.you-cannot-write-where-it-is' =>
        '321 is in {dir}, which you cannot write to; run this as someone who can',

    # The command is a link, and it could not be pointed at the new file.
    'upgrade.the-link-could-not-be-moved' =>
        'the link {command} could not be moved to {now}; it still runs {current}',

    # ---- finding the latest release

    # The releases did not answer; what curl said of it follows in brackets.
    'upgrade.the-releases-could-not-be-reached' =>
        'the releases could not be reached',

    # The same, with what curl said of it.
    'upgrade.the-releases-could-not-be-reached.curl-said' =>
        'the releases could not be reached ({curl-said})',

    # ---- fetching a release's file

    # The file did not come down; what curl said of it follows in brackets.
    'upgrade.the-file-could-not-be-fetched' =>
        '{name} of release {version} could not be fetched',

    # The same, with what curl said of it.
    'upgrade.the-file-could-not-be-fetched.curl-said' =>
        '{name} of release {version} could not be fetched ({curl-said})',
;

#| The English catalogue of the part 'upgrade': each key, and its words.
sub upgrade-in-english(--> Hash) is export { %in-english }
