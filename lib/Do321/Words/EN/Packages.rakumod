# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Packages;

#| What `321 packages` says, in English: verdicts, the files digested
#| and next steps.  lib/Do321/CLI/Command/Packages.rakumod decides which
#| is said, and when.  The line above each sentence says the moment it is
#| said in, for whoever rewrites or translates it.

sub packages-in-english(--> Hash) is export {
    %(
        # ---------------------------------------------------- asked wrongly

        # `321 packages` alone.
        'packages.say-what-to-do'        => 'say what to do',
        # `321 packages` and one word, where it takes two.
        'packages.needs-more'            => "'packages \{words\}' needs more",
        # A word after `321 packages` that it does not know.
        'packages.no-such-word'          => "there is no 'packages \{word\}'",

        # ---------------------------------------------------- 321 packages builtin

        # The step after a built-in package is written out.
        'packages.builtin.run-it'        => 'run it by path, no trust file needed',

        # ---------------------------------------------------- 321 packages validate

        # The verdict on a directory: a package 321 would load, or why not.
        'packages.validate.valid'        => '{mark} valid: {id} {version}',
        'packages.validate.invalid'      => '{mark} invalid: {why}',
        # The step after each verdict.
        'packages.validate.pin-it'       => 'pin it in the trust file so it can be asked by name',
        'packages.validate.fix-it'       => 'fix what it names, then validate again',

        # ---------------------------------------------------- 321 packages digest

        # How many files the digest covers.
        'packages.digest.files'          => %( one => '{n} file', other => '{n} files' ),
        # The same, once the digest was written down.
        'packages.digest.files-written'  => '{files}; written to DIGEST',
        # The step after a digest: write it down, or, once written, validate.
        'packages.digest.write-it'       => 'write it into the package as its DIGEST file',
        'packages.digest.validate-it'    => 'validate the package',

        # ---------------------------------------------------- 321 packages show

        # The step after reading what a package is.
        'packages.show.ask-it'           => 'ask it',
    );
}
