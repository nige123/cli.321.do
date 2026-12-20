# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 registry` and `321 record` say, in their own words.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing: lib/Do321/CLI/Command/Registry.rakumod
# reads the registry and the record and decides which one is said, and when.
# A sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.
unit module Do321::CLI::Command::Registry::Words;

use Do321::Screen::Look;

# --------------------------------------------------------------- how long ago

#| How long ago a thing happened, as a person would say it: age-text
#| chooses among these by the seconds gone.
constant IT-NEVER-HAPPENED    is export = 'never';
constant IT-HAPPENED-JUST-NOW is export = 'just now';

sub so-many-minutes-ago(Int $minutes --> Str) is export { "$minutes minutes ago" }
sub so-many-hours-ago(Int $hours --> Str)     is export { "$hours hours ago" }
sub so-many-days-ago(Int $days --> Str)       is export { "$days days ago" }

# --------------------------------------------------------------- 321 registry, asked wrongly

#| A word after `321 registry` that it does not know.
sub it-is-sync-token-or-use-not($word --> Str) is export { "it is sync, token or use, not '$word'" }

#| `321 registry use` with no address, or one it cannot read from.
constant SAY-WHICH-REGISTRY is export = 'say which registry: 321 registry use URL';

# --------------------------------------------------------------- 321 registry use

#| Another registry is now the one read: the copy here is still the old one's.
constant THE-COPY-IS-OF-THE-ONE-IT-WAS-READ-FROM is export
    = 'the copy kept here is of the registry it was read from; sync reads this one';

#| The step after naming another registry.
constant READ-THE-REGISTRY-NOW is export = 'read it';

# --------------------------------------------------------------- 321 registry token

#| Where the token went, or that there is none now.
constant THE-TOKEN-IS-KEPT-AND-NEVER-SHOWN is export
    = 'kept in ~/.321/registry-token, readable by you alone; it is never shown';
constant NO-TOKEN-SO-READ-AS-ANYONE is export = 'none: the registry is read as anyone may read it';

#| The step after a token is set or removed.
constant READ-WHAT-IT-LETS-YOU-SEE is export = 'read what it lets you see';

# --------------------------------------------------------------- 321 registry and 321 registry sync

#| Under the title: whether the registry was read, and how long ago.
constant THE-REGISTRY-WAS-NOT-READ   is export = 'not read';
constant THE-REGISTRY-WAS-NEVER-READ is export = 'never read';

sub the-registry-was-read(Str $how-long-ago --> Str) is export { "read $how-long-ago" }

#| Who the registry takes this person for.
constant KNOWN-TO-IT-BY-YOUR-TOKEN is export = 'known to it by your token';
constant ANYONE-WITHOUT-A-TOKEN    is export = 'anyone: no token, so public descriptions only';

#| The copy of the registry kept here: nothing yet, or what it holds and
#| when it was read.  A registry that lists no skills gives no count of them.
constant NO-COPY-HERE-YET is export = 'none yet';

sub what-the-copy-here-holds(Int $agents, Str $how-long-ago, :$skills, Bool :$still-in-use --> Str) is export {
    "{many-of($agents, 'agent')}"
        ~ ($skills.defined ?? ", {many-of($skills, 'skill')}" !! '')
        ~ ", read $how-long-ago"
        ~ ($still-in-use ?? '; still in use' !! '');
}

#| The registry says, in its own note, why it lists no skills.
sub skills-not-listed-by-this-registry($note --> Str) is export { "not listed by this registry ($note)" }

#| What came of sending this person's reports with a sync.
sub the-reports-were-not-sent($why --> Str) is export { "not sent: $why" }

constant NOTHING-NEW-TO-SEND is export = 'nothing new to send';

#| How many outcomes went and were signed, and what the registry would not count.
sub the-reports-were-sent(%r --> Str) is export {
    "{many-of(%r<sent>, 'outcome')} sent to the record"
        ~ (%r<signed> ?? ", {%r<signed>} signed" !! '')
        ~ (%r<duplicateReceipt> ?? "; {%r<duplicateReceipt>} already counted from another account" !! '')
        ~ (%r<unknownAgent> ?? "; {%r<unknownAgent>} for agents the registry does not hold" !! '');
}

#| Said every time, so nobody thinks the registry hands out what runs.
constant PACKAGES-ARE-NEVER-SERVED-BY-THE-REGISTRY is export
    = 'never served by the registry: an agent runs from a package pinned in your trust file';

#| The one next step: try again where it could not be read; else who to
#| ask, or the skills it offers; else read it.
constant TRY-AGAIN-WHEN-IT-CAN-BE-REACHED is export
    = '321 goes on working from what is here; try again when it can be reached';
constant SEE-WHO-YOU-CAN-ASK-HERE         is export = 'see who you can ask on this machine';
constant SEE-THE-SKILLS-IT-OFFERS-YOU     is export = 'see the skills it offers you';
constant READ-WHAT-YOU-MAY-SEE-AND-KEEP-A-COPY            is export = 'read what you may see, and keep a copy';

# --------------------------------------------------------------- 321 record, asked wrongly

#| `321 record` alone.
constant NAME-AN-AGENT-OR-SAY-SHARE is export = 'name an agent, or say share: 321 record 1da';

#| A word after `321 record share` that is neither on nor off.
sub it-is-on-or-off-not($word --> Str) is export { "it is on or off, not '$word'" }

# --------------------------------------------------------------- 321 record share

#| Whether what this person said of their runs is sent, and where to.
sub sharing-is-on-and-sends-to($registry --> Str) is export {
    "on: 321 registry sync sends what you said of your runs to $registry";
}

constant SHARING-IS-OFF-NOTHING-LEAVES is export = 'off: nothing about your runs leaves this machine';

#| What a report carries, and what never leaves.
constant WHAT-GOES-IN-A-REPORT is export
    = 'for a run you gave an outcome: the agent and its version, the harness, '
    ~ 'how it ended, your outcome, tokens, cost, time, attempts';
constant WHAT-STAYS-ON-THIS-MACHINE is export = 'the request, files, paths, lessons, your notes and the run id';

#| How many runs wait to be sent, or that none does.
sub runs-waiting-to-be-sent(Int $runs --> Str) is export {
    $runs ?? many-of($runs, 'run') !! 'nothing: no run with an outcome is waiting';
}

#| Whether the reports waiting carry the signature this 321 gave their
#| receipts, and why not where they do not.
sub so-many-carry-the-signature($signed --> Str) is export {
    "$signed of them carry the signature this 321 gave their receipt; its public key goes too";
}

constant NONE-SIGNED-BY-THE-KEY-HERE-NOW is export
    = 'none of them: their receipts were not signed by the key here now';
constant NO-KEY-HERE-TO-SIGN-WITH is export
    = 'none: this 321 has no key (321 key new makes one, for receipts from then on)';

#| Sharing is on and the registry does not know who is sending.
constant NO-TOKEN-SO-REPORTS-ARE-NOT-TAKEN is export
    = 'none: the registry takes reports only from someone it knows';

#| In a waiting report's line: the tokens its run used.
sub so-many-tokens(Str $count --> Str) is export { $count ~ ' tokens' }

constant TOKENS-NOT-REPORTED is export = 'tokens not reported';

#| Under the first eight reports, when more wait.
sub and-so-many-more(Int $more --> Str) is export { "  and $more more" }

#| The one next step for sharing: turn it on, say who you are, send what
#| waits, or say what came of a run.
constant ADD-WHAT-YOU-SAID-TO-THE-RECORD   is export = 'add what you said of your runs to the record';
constant SAY-WHO-YOU-ARE-TO-THE-REGISTRY   is export = 'say who you are to the registry';
constant SEND-THE-REPORTS                  is export = 'send them';
constant SAY-WHAT-CAME-OF-A-RUN-TO-SEND-IT is export = 'say what came of a run, and it can be sent';

# --------------------------------------------------------------- 321 record AGENT

#| The registry holds no record under that name: where to look.
constant SEE-THE-AGENTS-THE-REGISTRY-HOLDS is export = 'see the agents the registry holds';

#| Under the title: how many of the agent's versions have reports.
sub so-many-versions-reported(Int $versions --> Str) is export {
    $versions ?? many-of($versions, 'version') ~ ' reported' !! 'no reports yet';
}

#| What the figures rest on, where the registry does not say.
constant REPORTED-BY-PEOPLE-WHO-RAN-IT is export = 'reported by people who ran it';

#| After the basis: how many reports, from how many accounts, before a
#| version's figures are shown at all.
sub when-a-version-shows-its-figures($reports, $accounts --> Str) is export {
    "; a version shows its figures at $reports reports from $accounts accounts";
}

#| What a signature on a report does and does not establish.
constant WHAT-A-SIGNED-REPORT-CARRIES is export
    = 'a signed report carries the signature of a key its reporter registered: '
    ~ 'a receipt was written, which does not make its figures true';

#| The step after reading a record, for someone who shares already.
constant SAY-WHAT-CAME-OF-A-RUN-TO-JOIN-THE-RECORD is export
    = 'say what came of a run of yours, and it joins the record';
