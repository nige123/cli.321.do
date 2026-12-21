# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Agents;

# What 321 says under the key 'agents.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== agents ====================

    # ---- asked wrongly

    # `321 whois` alone.
    'agents.say-which-agent-of-those-listed' =>
        'say which agent; 321 agents lists them',

    # `321 whois` with more than a name, or with a flag.
    'agents.it-takes-one-agents-name-not' =>
        'it takes one agent\'s name, not \'{words}\'',

    # `321 agents` with more than a name.
    'agents.it-takes-one-agents-name-or-none-not' =>
        'it takes one agent\'s name or none, not \'{words}\'',

    # The name is not an agent here: where to look, or how to begin.
    'agents.see-who-is-configured-here' =>
        'see who is configured here',

    'agents.configure-an-agent-first' =>
        'configure an agent first',

    # ---- 321 whois: its skills

    # Beside the skills label: how many, and whose description follows.
    'agents.so-many-skills-as-the-package-describes' => %(
        one   => '{n} skill, as the package describes them',
        other => '{n} skills, as the package describes them',
    ),

    # ---- 321 whois: what it may do

    # A capability the package would take, and does not require.
    'agents.a-capability-if-you-grant-it' =>
        '{capability}, if you grant it',

    # ---- 321 whois: what a harness here has for it

    # Beside the here label, over the means found.
    'agents.what-a-harness-here-has-for-it' =>
        'what a harness on this machine has of its own for it',

    # Why a harness cannot lend its means here.
    'agents.the-harness-is-not-installed-here' =>
        '{harness} is not installed here',

    'agents.the-harness-cannot-enforce' =>
        '{harness} cannot enforce {lacking}, which the agent requires',

    # ---- 321 agents

    # No agent is configured yet: where one goes.
    'agents.no-agents-are-configured-in' =>
        'No agents are configured in {trust-file}',

    'agents.how-a-package-is-pinned' =>
        'how a package is pinned or a local one named',

    # Under the title of the list.
    'agents.so-many-agents-configured' => %(
        one   => '{n} agent configured',
        other => '{n} agents configured',
    ),

    # The steps after the list: read about one, then ask one.
    'agents.read-what-one-of-them-is-for' =>
        'read what one of them is for',

    'agents.then-ask-one-of-them' =>
        'then:  ask one of them',

    # ---- the packages built in

    # A built-in package asked for by a name 321 does not carry.
    'agents.no-built-in-package-named' =>
        'no built-in package named {name}',

    # ---- 321 whois: what a harness here has for it

    # One means of a harness's own: there to be used, or why not.
    'agents.a-means-here-or-why-not.here' =>
        '{mark} {capability} by {means} on {harness}; a run needs the grant',

    # The same means, where it is not on this machine, and why.
    'agents.a-means-here-or-why-not.not-here' =>
        '{mark} {capability} by {means} on {harness}: not here: {reason}',

    # ---- 321 whois: what it may do

    # Beside the may label, over the list of capabilities.
    'agents.what-it-asks-and-what-it-refuses' =>
        'what it asks to be allowed, and what it refuses even if offered',

    # Under the list: a profile is what the package asks, not what a run gets.
    'agents.a-run-gets-that-intersected' =>
        'a run gets that, your grants and this machine\'s policy, intersected',

    # ---- 321 whois: what next

    # The step after meeting an agent.
    'agents.ask-it-nothing-is-committed' =>
        'ask it; nothing is committed, so you read the change and commit it',

    # ---- 321 agents

    'agents.add-a-package-or-run-one-by-path' =>
        'Add a pinned publisher package or a local package there, or run an unsigned local package by'
            ~ ' path with --package-dir DIR.',
;

#| The English catalogue of the part 'agents': each key, and its words.
sub agents-in-english(--> Hash) is export { %in-english }
