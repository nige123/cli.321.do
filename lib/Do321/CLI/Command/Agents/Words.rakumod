# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 agents` and `321 whois` say, in their own words.  The sentences
# live here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/CLI/Command/Agents.rakumod loads the agent
# and decides which one is said, and when.  A sentence with something in it
# is a sub named for the moment it is said; a sentence that never changes is
# a constant.
#
# What an agent says of itself (its role, its skills, its byline) is the
# package's own words and is never here.  Nor are the files of the built-in
# prompt package: they are a package, written out word for word.
unit module Do321::CLI::Command::Agents::Words;

use Do321::Screen::Look;

# --------------------------------------------------------------- asked wrongly

#| `321 whois` alone.
constant SAY-WHICH-AGENT-OF-THOSE-LISTED is export = 'say which agent; 321 agents lists them';

#| `321 whois` with more than a name, or with a flag.
sub it-takes-one-agents-name-not(@words --> Str) is export {
    "it takes one agent's name, not '{@words.join(' ')}'";
}

#| `321 agents` with more than a name.
sub it-takes-one-agents-name-or-none-not(@words --> Str) is export {
    "it takes one agent's name or none, not '{@words.join(' ')}'";
}

#| The name is not an agent here: where to look, or how to begin.
constant SEE-WHO-IS-CONFIGURED-HERE is export = 'see who is configured here';
constant CONFIGURE-AN-AGENT-FIRST   is export = 'configure an agent first';

# --------------------------------------------------------------- 321 whois: its skills

#| Beside the skills label: how many, and whose description follows.
sub so-many-skills-as-the-package-describes(Int $skills --> Str) is export {
    "{many-of($skills, 'skill')}, as the package describes them";
}

# --------------------------------------------------------------- 321 whois: what it may do

#| Beside the may label, over the list of capabilities.
constant WHAT-IT-ASKS-AND-WHAT-IT-REFUSES is export
    = 'what it asks to be allowed, and what it refuses even if offered';

#| A capability the package would take, and does not require.
sub a-capability-if-you-grant-it(Str $capability --> Str) is export { "$capability, if you grant it" }

#| Under the list: a profile is what the package asks, not what a run gets.
constant A-RUN-GETS-THAT-INTERSECTED is export
    = "a run gets that, your grants and this machine's policy, intersected";

# --------------------------------------------------------------- 321 whois: what a harness here has for it

#| Beside the here label, over the means found.
constant WHAT-A-HARNESS-HERE-HAS-FOR-IT is export = 'what a harness on this machine has of its own for it';

#| One means of a harness's own: there to be used, or why not.
sub a-means-here-or-why-not(%m, Str $harness --> Str) is export {
    my $by = "{%m<capability>} by {%m<means>} on $harness";
    %m<here> ?? "{glyph('yes')} $by; a run needs the grant" !! "{glyph('no')} $by: not here: {%m<reason>}";
}

#| Why a harness cannot lend its means here.
sub the-harness-is-not-installed-here(Str $harness --> Str) is export { "$harness is not installed here" }

sub the-harness-cannot-enforce(Str $harness, @lacking --> Str) is export {
    "$harness cannot enforce {@lacking.join(', ')}, which the agent requires";
}

# --------------------------------------------------------------- 321 whois: what next

#| The step after meeting an agent.
constant ASK-IT-NOTHING-IS-COMMITTED is export
    = 'ask it; nothing is committed, so you read the change and commit it';

# --------------------------------------------------------------- 321 agents

#| No agent is configured yet: where one goes.
sub no-agents-are-configured-in($trust-file --> Str) is export { "No agents are configured in $trust-file" }

constant ADD-A-PACKAGE-OR-RUN-ONE-BY-PATH is export
    = 'Add a pinned publisher package or a local package there, '
    ~ 'or run an unsigned local package by path with --package-dir DIR.';

constant HOW-A-PACKAGE-IS-PINNED is export = 'how a package is pinned or a local one named';

#| Under the title of the list.
sub so-many-agents-configured(Int $agents --> Str) is export { "{many-of($agents, 'agent')} configured" }

#| The steps after the list: read about one, then ask one.
constant READ-WHAT-ONE-OF-THEM-IS-FOR is export = 'read what one of them is for';
constant THEN-ASK-ONE-OF-THEM         is export = "then:  ask one of them";

# --------------------------------------------------------------- the packages built in

#| A built-in package asked for by a name 321 does not carry.
sub no-built-in-package-named(Str $name --> Str) is export { "no built-in package named $name" }
