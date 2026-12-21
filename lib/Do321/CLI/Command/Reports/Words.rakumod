# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 reports' says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Reports.rakumod.
# lib/Do321/CLI/Command/Reports.rakumod decides when each is said.
unit module Do321::CLI::Command::Reports::Words;

use Do321::Screen::Look;
use Do321::Words;

# ------------------------------------------------------------ a sweep

#| An operation the sweep looked at and made nothing for.
sub nothing-new-to-sweep($operation, $why --> Str) is export {
    phrase('reports.nothing-new-to-sweep', mark => glyph('yes'), :$operation, :$why);
}

# ------------------------------------------------------------ leaving a report

#| The report is kept: its headline, said back.
sub left-a-report($headline --> Str) is export {
    phrase('reports.left-a-report', mark => glyph('yes'), :$headline);
}
