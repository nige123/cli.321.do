# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Commands;

# What 321 says under the key 'commands.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== commands ====================

    # ---- a slash word that could not be carried out

    # No command has the name that was typed after '/'.
    'commands.no-command-is-called' =>
        'no command is called /{name}',

    # After it, the nearest names there are.
    'commands.did-you-mean-one-of' =>
        '; did you mean {near}?',

    # The step offered when no command has that name.
    'commands.see-the-commands-here' =>
        'see the commands here',

    # The word is one Mission Control's input line takes, and the shell has its own form of it.
    'commands.it-is-a-word-of-mission-control' =>
        '/{name} is a word of Mission Control; on the command line it is 321 {name}',

    # The command was asked to run on a harness that is not here.
    'commands.no-harness-is-called' =>
        'no harness is called \'{named}\'',

    # The step offered when no harness has that name.
    'commands.see-the-harnesses-here' =>
        'see the harnesses here',

    # ---- 321 commands

    # The word after 'commands' is none of its three.
    'commands.it-is-list-show-or-check-not' =>
        'it is list, show or check, not \'{word}\'',

    # The summary beside the list's title.
    'commands.so-many-here-type-slash' =>
        '{count} here; type / in Mission Control',

    # After a command another of the same name stands in front of.
    'commands.a-nearer-one-has-the-name' =>
        '  (a nearer one has the name)',

    # The list's one next step.
    'commands.write-one-for-this-repository' =>
        'write one for this repository as a .md file in .321/commands, then check it',

    # ---- 321 commands show

    # 'show' with no name after it.
    'commands.say-which-command-to-show' =>
        'say which: 321 commands show NAME',

    # Beside 'does', for one of 321's own words.
    'commands.these-words-with-no-model' =>
        '321 {argv}, with no model',

    # Beside 'does', for a word only Mission Control's input line takes.
    'commands.a-word-of-mission-control' =>
        'a word of Mission Control',

    # Beside 'agent', when the command names none.
    'commands.the-one-in-front-of-you' =>
        'the one in front of you, or @NAME',

    # Beside 'requires': what the run will ask for, and that the command itself grants nothing.
    'commands.asked-for-as-grants' =>
        '{requires}; asked for as grants, never given by the command',

    # Beside 'requires', for a command that asks for nothing.
    'commands.nothing-beyond-the-agents-own' =>
        'nothing beyond the agent\'s own',

    # The one next step under a command.
    'commands.try-the-command' =>
        'try it',

    # ---- 321 commands check

    # A check that named no file found none in either place.
    'commands.no-command-files-here' =>
        'no command files here: .321/commands in this repository, or ~/.321/commands',

    # A folder was named where a file is wanted.
    'commands.it-is-a-folder' =>
        'it is a folder; name the files',

    # A good file whose name is one of 321's own words: said, and not counted as wrong.
    'commands.the-name-is-one-of-its-own-words' =>
        '/{name} is 321\'s own; this is reached only as /project:{name} or /personal:{name}',

    # ---- 321 commands

    # The heading over the commands that come from one place.
    'commands.where-these-commands-are-from.native' =>
        '321 itself, no model',

    'commands.where-these-commands-are-from.project' =>
        'this repository (.321/commands)',

    'commands.where-these-commands-are-from.personal' =>
        'yours (~/.321/commands)',

    'commands.where-these-commands-are-from.builtin' =>
        'agent commands 321 brings',

    'commands.where-these-commands-are-from.skill' =>
        'installed skills, by name',
;

#| The English catalogue of the part 'commands': each key, and its words.
sub commands-in-english(--> Hash) is export { %in-english }
