# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is wrong with a skill against the open Agent Skills format, where
# saying it takes a choice: one of several sentences, a count, or a mark that
# depends on the terminal.  Each routine is named for the moment it is said
# and asks the dictionary for its pieces by key.  The words themselves, with
# every sentence that needs no choosing, are in
# lib/Do321/Words/EN/Skills.rakumod.  lib/Do321/Skill/Format.rakumod decides
# when each is said.
#
# These are skills-ref's words: rewrite one only to follow skills-ref.
# t/47-skill-format.rakutest pins them.
unit module Do321::Skill::Format::Words;

use Do321::Words;

# ------------------------------------------------------------ the frontmatter

#| The frontmatter has fields the format does not know: which, and the ones it does.
sub unexpected-frontmatter-fields(@extra, @allowed --> Str) is export {
    phrase('skills.format.unexpected-frontmatter-fields', extra => @extra.join(', '),
        allowed => @allowed.sort.map({ "'$_'" }).join(', '));
}
