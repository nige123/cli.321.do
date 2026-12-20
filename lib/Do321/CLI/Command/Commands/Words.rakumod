# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 commands' says, and what is said when a slash word typed at
# the shell cannot be carried out.  The sentences live here, apart from
# the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/CLI/Command/Commands.rakumod decides which one is
# said, and when.  A sentence with something in it is a sub named for the
# moment it is said; a sentence that never changes is a constant.  What is
# wrong with a command file is said by lib/Do321/CLI/Slash/Words.rakumod.
unit module Do321::CLI::Command::Commands::Words;

# ---------------------------------------------------------------- a slash word that could not be carried out

#| No command has the name that was typed after '/'.
sub no-command-is-called($name --> Str) is export { "no command is called /$name" }

#| After it, the nearest names there are.
sub did-you-mean-one-of(@near --> Str) is export { "; did you mean {@near.join(' or ')}?" }

#| The step offered when no command has that name.
constant SEE-THE-COMMANDS-HERE is export = 'see the commands here';

#| The word is one Mission Control's input line takes, and the shell has its own form of it.
sub it-is-a-word-of-mission-control(Str $name --> Str) is export {
    "/{$name} is a word of Mission Control; "
        ~ "on the command line it is 321 {$name}";
}

#| The command was asked to run on a harness that is not here.
sub no-harness-is-called($named --> Str) is export { "no harness is called '{$named}'" }

#| The step offered when no harness has that name.
constant SEE-THE-HARNESSES-HERE is export = 'see the harnesses here';

# ---------------------------------------------------------------- 321 commands

#| The word after 'commands' is none of its three.
sub it-is-list-show-or-check-not($word --> Str) is export { "it is list, show or check, not '$word'" }

#| The summary beside the list's title.
sub so-many-here-type-slash(Int $count --> Str) is export { "{$count} here; type / in Mission Control" }

#| The heading over the commands that come from one place.
sub where-these-commands-are-from(Str $scope) is export {
    my %where-from =
        native   => '321 itself, no model',
        project  => 'this repository (.321/commands)',
        personal => 'yours (~/.321/commands)',
        builtin  => 'agent commands 321 brings',
        skill    => 'installed skills, by name';
    %where-from{$scope};
}

#| After a command another of the same name stands in front of.
constant A-NEARER-ONE-HAS-THE-NAME is export = '  (a nearer one has the name)';

#| The list's one next step.
constant WRITE-ONE-FOR-THIS-REPOSITORY is export =
    'write one for this repository as a .md file in .321/commands, then check it';

# ---------------------------------------------------------------- 321 commands show

#| 'show' with no name after it.
constant SAY-WHICH-COMMAND-TO-SHOW is export = 'say which: 321 commands show NAME';

#| Beside 'does', for one of 321's own words.
sub these-words-with-no-model(@argv --> Str) is export { "321 {@argv.join(' ')}, with no model" }

#| Beside 'does', for a word only Mission Control's input line takes.
constant A-WORD-OF-MISSION-CONTROL is export = 'a word of Mission Control';

#| Beside 'agent', when the command names none.
constant THE-ONE-IN-FRONT-OF-YOU is export = 'the one in front of you, or @NAME';

#| Beside 'requires': what the run will ask for, and that the command itself grants nothing.
sub asked-for-as-grants(@requires --> Str) is export {
    @requires.join(', ') ~ '; asked for as grants, never given by the command';
}

#| Beside 'requires', for a command that asks for nothing.
constant NOTHING-BEYOND-THE-AGENTS-OWN is export = 'nothing beyond the agent\'s own';

#| The one next step under a command.
constant TRY-THE-COMMAND is export = 'try it';

# ---------------------------------------------------------------- 321 commands check

#| A check that named no file found none in either place.
constant NO-COMMAND-FILES-HERE is export =
    'no command files here: .321/commands in this repository, or ~/.321/commands';

#| A folder was named where a file is wanted.
constant IT-IS-A-FOLDER is export = 'it is a folder; name the files';

#| A good file whose name is one of 321's own words: said, and not counted as wrong.
sub the-name-is-one-of-its-own-words($name --> Str) is export {
    "/{$name} is 321's own; this is reached only as "
        ~ "/project:{$name} or /personal:{$name}";
}
