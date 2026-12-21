# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said about a person's own skills, where saying it takes a choice:
# one of several sentences, a count, or a mark that depends on the terminal.
# Each routine is named for the moment it is said and asks the dictionary for
# its pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Skills.rakumod.
# lib/Do321/Skill/Promote.rakumod decides when each is said.
#
# The text of a skill made of lessons is read by agents as well as people, and
# its digest is taken over it: a change to those words makes the next version
# of every such skill.  t/46-skills-from-lessons.rakutest and
# t/58-scoped-learning.rakutest pin many of these word for word.
unit module Do321::Skill::Promote::Words;

use Do321::Words;

# ------------------------------------------------------------ what a skill made of lessons says of itself

#| Who the skill is about: its lessons' agents by name, or no one in particular.
sub who-the-lessons-are-about(@agents --> Str) is export {
    return phrase('skills.promote.who-the-lessons-are-about.an-agent') unless @agents;
    @agents.map(*.uc).join(phrase('skills.promote.who-the-lessons-are-about.and'));
}

#| Its purpose, as the registry shows it.
sub made-from-lessons-kept-by-the-runs($lessons --> Str) is export {
    phrase('skills.promote.made-from-lessons-kept-by-the-runs', n => $lessons);
}
