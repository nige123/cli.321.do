# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations link', 'links', 'unlink', 'suspend' and 'resume' say,
# where saying it takes a choice: one of several sentences, a count, or a mark
# that depends on the terminal.  Each routine is named for the moment it is
# said and asks the dictionary for its pieces by key.  The words themselves,
# with every sentence that needs no choosing, are in
# lib/Do321/Words/EN/Operations.rakumod.
# lib/Do321/CLI/Command/Operations/Links.rakumod decides when each is said.
unit module Do321::CLI::Command::Operations::Links::Words;

use Do321::Screen::Look;
use Do321::Words;

# ------------------------------------------------------------ the links here

#| The title of the list: how many links, or that this repository has none.
sub how-many-links-here($links, $place --> Str) is export {
    return phrase('operations.command.links.how-many-links-here.none', :$place) unless $links;
    phrase('operations.command.links.how-many-links-here', n => $links);
}

# ------------------------------------------------------------ making a link

#| The link is made, and what it does and does not do: two lines, as the
#| screen breaks them.  $for-whom is for-work-it-signs, or nothing.
sub now-linked($for-whom, $operation --> List) is export {
    phrases('operations.command.links.now-linked', mark => glyph('yes'), :$for-whom, :$operation);
}
