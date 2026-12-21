# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Slash;

# What 321 says under the key 'slash.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== slash ====================

    # ---- a frontmatter that cannot be read

    # A line of the frontmatter is neither 'key: value' nor '- item'.
    'slash.this-line-is-not-key-value' =>
        'this line is not \'key: value\': {line}',

    # A '- item' line came before any key that starts a list.
    'slash.the-item-belongs-to-no-key' =>
        '\'- {item}\' belongs to no key',

    # The same key is written twice.
    'slash.the-key-is-given-twice' =>
        '\'{key}\' is given twice',

    # The frontmatter opens with --- and never closes.
    'slash.the-frontmatter-is-not-closed' =>
        'the frontmatter is not closed with ---',

    # ---- what is wrong with a command file

    # Keys that no command has, and the ones it may have.
    'slash.not-fields-of-a-command' =>
        '\'{extra}\' is not a field of a command; the fields are {fields}',

    # The name would not do as a word after '/'.
    'slash.the-name-is-not-a-command-name' =>
        'the name \'{name}\' is not lower-case letters, digits and hyphens, at most 32',

    # The file says nothing of what the command is for.
    'slash.it-has-no-description' =>
        'it has no description, so nobody would know what it does',

    # 'skills' or 'requires' was given one value where it takes several.
    'slash.the-field-is-a-list' =>
        '\'{key}\' is a list',

    # It requires a capability that is none of 321's, and those are named.
    'slash.not-a-capability-here' =>
        '\'{capability}\' is not a capability 321 knows; they are {capabilities}',

    # A skill it names is not written as its publisher and its name.
    'slash.the-skill-is-not-publisher-name' =>
        'the skill \'{skill}\' is not PUBLISHER/NAME',

    # 'invocation' is none of the three it may be.
    'slash.invocation-is-not' =>
        'invocation is user, agent or both, not \'{invocation}\'',

    # 'context' is neither of the two it may be.
    'slash.context-is-not' =>
        'context is current or isolated, not \'{context}\'',

    # 'agent' could not be the name of one.
    'slash.the-agent-is-not-a-name' =>
        'the agent \'{agent}\' is not a name',

    # There is nothing under the frontmatter.
    'slash.it-says-nothing-for-the-agent-to-do' =>
        'it says nothing for the agent to do',

    # The file itself could not be opened.
    'slash.cannot-read-the-command' =>
        'cannot read it: {why}',

    # ---- a skill, asked for by its own name

    # What the command is for, when the skill does not say.
    'slash.use-the-skill' =>
        'use the skill {id}',

    # What may be typed after it.
    'slash.what-to-do-with-the-skill' =>
        '[what to do with it]',

    # What the agent is told: the skill, and what was typed after its name.
    'slash.use-the-skill-for-this' =>
        'Use the skill {id} for this: $ARGUMENTS',

    # ---- what the agent is told

    # What stands where a command says $ARGUMENTS and the person typed nothing.
    'slash.what-is-in-front-of-you' =>
        'what is in front of you',

    # ---- no agent to carry it out

    # An agent command was asked for where no agent is trusted.
    'slash.no-agent-is-configured-here' =>
        'no agent is configured here; 321 trust adds one',

    # Several agents are here and none was named: how to name one, by the first.
    'slash.say-which-agent' =>
        'say which agent: /{command} @{agent} ...',
;

#| The English catalogue of the part 'slash': each key, and its words.
sub slash-in-english(--> Hash) is export { %in-english }
