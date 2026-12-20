# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said about a slash command: what is wrong with a command file,
# what an agent is told when a command gives it nothing else to go on, and
# why no agent could be chosen to carry one out.  The sentences live here,
# apart from the logic that chooses them, so they can be read and rewritten
# as writing: lib/Do321/CLI/Slash.rakumod decides which one is said, and
# when.  A sentence with something in it is a sub named for the moment it
# is said; a sentence that never changes is a constant.  The commands 321
# brings (NATIVE and BUILTIN, with what each is for and what it asks) are a
# table of their own in that module.
unit module Do321::CLI::Slash::Words;

# ---------------------------------------------------------------- a frontmatter that cannot be read

#| A line of the frontmatter is neither 'key: value' nor '- item'.
sub this-line-is-not-key-value(Str $line --> Str) is export { "this line is not 'key: value': {$line}" }

#| A '- item' line came before any key that starts a list.
sub the-item-belongs-to-no-key(Str $item --> Str) is export { "'- $item' belongs to no key" }

#| The same key is written twice.
sub the-key-is-given-twice(Str $key --> Str) is export { "'$key' is given twice" }

#| The frontmatter opens with --- and never closes.
constant THE-FRONTMATTER-IS-NOT-CLOSED is export = 'the frontmatter is not closed with ---';

# ---------------------------------------------------------------- what is wrong with a command file

#| Keys that no command has, and the ones it may have.
sub not-fields-of-a-command(@extra, @fields --> Str) is export {
    "'{@extra.join("', '")}' is not a field of a command; the fields are {@fields.join(', ')}";
}

#| The name would not do as a word after '/'.
sub the-name-is-not-a-command-name(Str $name --> Str) is export {
    "the name '$name' is not lower-case letters, digits and hyphens, at most 32";
}

#| The file says nothing of what the command is for.
constant IT-HAS-NO-DESCRIPTION is export = 'it has no description, so nobody would know what it does';

#| 'skills' or 'requires' was given one value where it takes several.
sub the-field-is-a-list(Str $key --> Str) is export { "'$key' is a list" }

#| It requires a capability that is none of 321's, and those are named.
sub not-a-capability-here($capability, @capabilities --> Str) is export {
    "'$capability' is not a capability 321 knows; they are {@capabilities.join(', ')}";
}

#| A skill it names is not written as its publisher and its name.
sub the-skill-is-not-publisher-name($skill --> Str) is export { "the skill '$skill' is not PUBLISHER/NAME" }

#| 'invocation' is none of the three it may be.
sub invocation-is-not($invocation --> Str) is export { "invocation is user, agent or both, not '$invocation'" }

#| 'context' is neither of the two it may be.
sub context-is-not($context --> Str) is export { "context is current or isolated, not '$context'" }

#| 'agent' could not be the name of one.
sub the-agent-is-not-a-name($agent --> Str) is export { "the agent '$agent' is not a name" }

#| There is nothing under the frontmatter.
constant IT-SAYS-NOTHING-FOR-THE-AGENT-TO-DO is export = 'it says nothing for the agent to do';

#| The file itself could not be opened.
sub cannot-read-the-command(Str $why --> Str) is export { "cannot read it: {$why}" }

# ---------------------------------------------------------------- a skill, asked for by its own name

#| What the command is for, when the skill does not say.
sub use-the-skill(Str $id --> Str) is export { "use the skill $id" }

#| What may be typed after it.
constant WHAT-TO-DO-WITH-THE-SKILL is export = '[what to do with it]';

#| What the agent is told: the skill, and what was typed after its name.
sub use-the-skill-for-this(Str $id --> Str) is export { "Use the skill $id for this: \$ARGUMENTS" }

# ---------------------------------------------------------------- what the agent is told

#| What stands where a command says $ARGUMENTS and the person typed nothing.
constant WHAT-IS-IN-FRONT-OF-YOU is export = 'what is in front of you';

# ---------------------------------------------------------------- no agent to carry it out

#| An agent command was asked for where no agent is trusted.
constant NO-AGENT-IS-CONFIGURED-HERE is export = "no agent is configured here; 321 trust adds one";

#| Several agents are here and none was named: how to name one, by the first.
sub say-which-agent(Str $command, $agent --> Str) is export {
    "say which agent: /{$command} " ~ "@" ~ $agent ~ " ...";
}
