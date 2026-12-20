# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 trust` says, in its own words: the trust file, a project's pins,
# the check that every agent loads, the network and how many runs work at
# once, and the standing policy.  The sentences live here, apart from the
# logic that chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Command/Trust.rakumod reads and writes the trust file and
# decides which sentence is said, and when.  A sentence with something in it
# is a sub named for the moment it is said; a sentence that never changes is
# a constant.
unit module Do321::CLI::Command::Trust::Words;

use Do321::Screen::Look;

# ---- trust: a word it could not read

#| A word after `321 trust` that is none of its own.
sub there-is-no-such-trust-word($sub --> Str) is export { "there is no 'trust $sub'" }

# ---- trust show: what the trust file pins

#| A publisher's heading line: its domain and how many keys it has.
sub a-publisher-and-its-keys($domain, $keys --> Str) is export { "publisher $domain: $keys key(s)" }

#| The next step under the trust file.
constant CHECK-EVERY-AGENT-NAMED-LOADS is export = 'check that every agent named here loads';

# ---- trust project: what this project pins, beside what is here

#| `321 trust project` typed outside any project.
constant NOT-INSIDE-A-PROJECT is export =
    '321: this is not inside a project: there is no directory to keep pins in';

#| `321 trust project pin` with no agent after it.
constant NAME-THE-AGENT-TO-PIN is export = 'name the agent to pin: 321 trust project pin b1ll';

#| A word after `project` that is not `pin`.
sub it-is-project-or-project-pin($word --> Str) is export {
    "it is project, or project pin AGENT, not 'project $word'";
}

#| The whole list, while the project pins nothing.
constant NOTHING-IS-PINNED-YET is export = '  nothing is pinned for this project yet';

#| A pin whose copy here has the pinned content.
constant THE-PIN-IS-THE-SAME-HERE is export = 'the same here';

#| A pin for something that is not installed here at all.
constant THE-PINNED-THING-IS-NOT-HERE is export = 'not here';

#| A pin whose copy here is another version, with other content.
sub here-it-is-other-content($version-here --> Str) is export {
    "here it is $version-here, with other content";
}

#| The next step while nothing is pinned.
constant PIN-THE-AGENT-OF-THIS-PROJECT is export = 'pin the agent this project is worked on with';

#| The next step when a pin differs from what is here.
constant GET-THE-PINNED-VERSION-OR-CHANGE-THE-PIN is export =
    'get the pinned version here, or change the pin with the team: runs with it are refused until they agree';

#| Said last, when every pin matches what is here.
sub all-the-pins-match(Int $pins --> Str) is export {
    all-well('pinned',
        "{many-of($pins, 'pin')} in .321/pins.json match what is here; commit the file to share them.");
}

# ---- trust check: whether every agent named loads as pinned

#| An agent's row when it loaded.
constant IT-LOADS-AS-PINNED is export = 'loads as pinned';

#| An agent's row when it did not, with what the loader said.
sub it-did-not-load($why --> Str) is export { "did not load: $why" }

#| The fix for an agent that did not load: where its pin is, and what usually moved.
sub fix-the-pin-for($agent, $trust-file --> Str) is export {
    "fix the pin for $agent in $trust-file; the digest or path is what usually moved";
}

#| The next step when every agent loaded.
constant SEE-THE-AGENTS-AS-A-LIST is export = 'see them as a list';

#| Said last, when every agent named in the trust file loaded.
sub all-the-agents-load(Int $agents --> Str) is export {
    all-well('loaded', "$agents of {many-of($agents, 'agent')} named here load as pinned.");
}

# ---- trust network: the network a run started here gets

#| The network nobody has set, said with that fact.
sub the-network-by-default(Str $network --> Str) is export { $network ~ ' (the default)' }

#| What an open network means for an agent.
constant THE-NETWORK-IS-OPEN is export = 'an agent may use the network as it works';

#| What no network means: not even the model provider.
constant THE-NETWORK-IS-NONE is export = 'an agent reaches nothing, its model provider included';

#| What the provider-only network means, and where it cannot be enforced.
constant THE-NETWORK-IS-PROVIDER-ONLY is export =
    'an agent reaches only its model provider; a shell it is granted cannot be kept off the network, '
    ~ 'so a run with shell.run needs a harness that can, or --network open';

#| A word after `network` that is none of the three.
sub not-a-network($want --> Str) is export { "network is none, provider_only or open, not '$want'" }

#| The title when a standing was changed: what it is now, and what it was.
sub the-standing-and-what-it-was($now, $was --> Str) is export { "$now, was $was" }

#| The title when it was set to what it already is: nothing was written.
sub the-standing-already($standing --> Str) is export { "$standing already" }

#| Under a network just set: which runs take it, and which carry their own.
constant EVERY-RUN-STARTED-HERE-TAKES-IT is export =
    'Every run started here takes it: at the shell, with 321 start, and from Mission Control. '
    ~ 'One run is still narrowed with --network before the agent\'s name. '
    ~ 'A package another system issues carries its own.';

#| The next step once the network is set.
constant ASK-AN-AGENT-AND-IT-HAS-THE-NETWORK is export = 'ask an agent, and it has the network';

#| The next step under the network as it stands.
constant WIDEN-OR-NARROW-THE-NETWORK is export = 'widen it for every run started here, or narrow it';

# ---- trust now: how many runs of one agent work at once

#| A limit somebody set.
sub this-many-at-once($runs --> Str) is export { "$runs at once" }

#| No limit, which is how it starts.
constant NO-LIMIT-BY-DEFAULT is export = 'no limit (the default)';

#| What no limit means for an agent given several runs.
constant AN-AGENT-STARTS-EVERY-RUN-AT-ONCE is export =
    'an agent starts every run it is given at once; only two runs writing in one workspace wait for each other';

#| What a limit means: the rest wait their turn, and nothing is refused.
sub an-agent-works-on-this-many(Int $runs --> Str) is export {
    "an agent works on $runs thing{$runs == 1 ?? '' !! 's'} at once here; "
        ~ 'a run started past that waits its turn, oldest first';
}

#| A word after `now` that is neither a number of runs nor `none`.
sub not-a-number-of-runs($want --> Str) is export {
    "now is a number of runs, 1 or more, or none; not '$want'";
}

#| Under a limit just set: which runs it holds for, and which it leaves alone.
constant IT-HOLDS-FOR-RUNS-STARTED-FROM-NOW-ON is export =
    'It holds for runs started here from now on: with 321 start and from Mission Control. '
    ~ 'A run already going is not touched, and a package another system issues is hosted as it stands.';

#| The next step once a limit is set.
constant SEE-WHO-IS-WORKING-AND-WHO-WAITS is export = 'see who is working and who waits';

#| The next step under the limit as it stands.
constant FINISH-ONE-THING-BEFORE-THE-NEXT is export = 'have each agent finish one thing before the next';

# ---- the standing policy, in words

#| One standing approval: the action, what it may act on, and who approved it.
sub it-stands-approved($action, @targets, $approved-by --> Str) is export {
    "$action to {@targets.join(', ')} stands approved by $approved-by";
}

#| The policy approves nothing in advance.
constant NO-STANDING-APPROVALS is export = 'no standing approvals';

#| The limits the policy sets, each already said as its name and value.
sub the-limits-that-are-set(@limits --> Str) is export { "limits: {@limits.join(', ')}" }

#| The policy sets no limit.
constant NO-LIMITS-SET is export = 'no limits set';

#| The adapters the policy carries settings for.
sub adapter-settings-for(@adapters --> Str) is export { "adapter settings for {@adapters.join(', ')}" }

#| One knowledge store, and how many places may draw on it.
sub a-store-for-its-places($name, Int $places --> Str) is export { "$name for {many-of($places, 'place')}" }

#| The knowledge stores the policy names.
sub the-knowledge-stores(@stores --> Str) is export { "knowledge: " ~ @stores.join(', ') }

#| The knowledge stores it names that could not be read, and why.
sub knowledge-not-read(@why --> Str) is export { "knowledge not read: {@why.join('; ')}" }
