# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 registry` and `321 record` say, where saying it takes a choice:
# one of several sentences, a count, or a mark that depends on the terminal.
# Each routine is named for the moment it is said and asks the dictionary for
# its pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Registry.rakumod.
# lib/Do321/CLI/Command/Registry.rakumod decides when each is said.
unit module Do321::CLI::Command::Registry::Words;

use Do321::Words;

# --------------------------------------------------------------- 321 registry and 321 registry sync

sub what-the-copy-here-holds(Int $agents, Str $how-long-ago, :$skills, Bool :$still-in-use --> Str) is export {
    phrase('registry.command.what-the-copy-here-holds', :$how-long-ago,
        agents       => phrase('registry.command.what-the-copy-here-holds.agents', n => $agents),
        skills       => $skills.defined
            ?? phrase('registry.command.what-the-copy-here-holds.skills', n => $skills)
            !! '',
        still-in-use => $still-in-use ?? phrase('registry.command.what-the-copy-here-holds.still-in-use') !! '');
}

#| How many outcomes went and were signed, and what the registry would not count.
sub the-reports-were-sent(%r --> Str) is export {
    my $signed     = %r<signed>;
    my $duplicates = %r<duplicateReceipt>;
    my $unknown    = %r<unknownAgent>;
    phrase('registry.command.the-reports-were-sent',
        sent       => phrase('registry.command.the-reports-were-sent.sent', n => %r<sent>),
        signed     => $signed     ?? phrase('registry.command.the-reports-were-sent.signed', :$signed) !! '',
        duplicates => $duplicates ?? phrase('registry.command.the-reports-were-sent.duplicates', :$duplicates) !! '',
        unknown    => $unknown    ?? phrase('registry.command.the-reports-were-sent.unknown', :$unknown) !! '');
}
