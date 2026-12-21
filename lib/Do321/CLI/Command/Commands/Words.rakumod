# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 commands' says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Commands.rakumod.
# lib/Do321/CLI/Command/Commands.rakumod decides when each is said.
unit module Do321::CLI::Command::Commands::Words;

use Do321::Words;

# ---------------------------------------------------------------- 321 commands

#| The heading over the commands that come from one place.
sub where-these-commands-are-from(Str $scope) is export {
    given $scope {
        when 'native'   { phrase('commands.where-these-commands-are-from.native')   }
        when 'project'  { phrase('commands.where-these-commands-are-from.project')  }
        when 'personal' { phrase('commands.where-these-commands-are-from.personal') }
        when 'builtin'  { phrase('commands.where-these-commands-are-from.builtin')  }
        when 'skill'    { phrase('commands.where-these-commands-are-from.skill')    }
        default         { Any }
    }
}
