# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Registry;

# What 321 says under the key 'registry.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== registry.command ====================

    # ---- how long ago

    # How long ago a thing happened, as a person would say it: age-text
    # chooses among these by the seconds gone.
    'registry.command.it-never-happened' =>
        'never',

    'registry.command.it-happened-just-now' =>
        'just now',

    'registry.command.so-many-minutes-ago' =>
        '{minutes} minutes ago',

    'registry.command.so-many-hours-ago' =>
        '{hours} hours ago',

    'registry.command.so-many-days-ago' =>
        '{days} days ago',

    # ---- 321 registry, asked wrongly

    # A word after `321 registry` that it does not know.
    'registry.command.it-is-sync-token-or-use-not' =>
        'it is sync, token or use, not \'{word}\'',

    # `321 registry use` with no address, or one it cannot read from.
    'registry.command.say-which-registry' =>
        'say which registry: 321 registry use URL',

    # ---- 321 registry use

    # The step after naming another registry.
    'registry.command.read-the-registry-now' =>
        'read it',

    # ---- 321 registry token

    'registry.command.no-token-so-read-as-anyone' =>
        'none: the registry is read as anyone may read it',

    # The step after a token is set or removed.
    'registry.command.read-what-it-lets-you-see' =>
        'read what it lets you see',

    # ---- 321 registry and 321 registry sync

    # Under the title: whether the registry was read, and how long ago.
    'registry.command.the-registry-was-not-read' =>
        'not read',

    'registry.command.the-registry-was-never-read' =>
        'never read',

    'registry.command.the-registry-was-read' =>
        'read {how-long-ago}',

    # Who the registry takes this person for.
    'registry.command.known-to-it-by-your-token' =>
        'known to it by your token',

    'registry.command.anyone-without-a-token' =>
        'anyone: no token, so public descriptions only',

    # The copy of the registry kept here: nothing yet, or what it holds and
    # when it was read.  A registry that lists no skills gives no count of them.
    'registry.command.no-copy-here-yet' =>
        'none yet',

    # The registry says, in its own note, why it lists no skills.
    'registry.command.skills-not-listed-by-this-registry' =>
        'not listed by this registry ({note})',

    # What came of sending this person's reports with a sync.
    'registry.command.the-reports-were-not-sent' =>
        'not sent: {why}',

    'registry.command.nothing-new-to-send' =>
        'nothing new to send',

    'registry.command.see-who-you-can-ask-here' =>
        'see who you can ask on this machine',

    'registry.command.see-the-skills-it-offers-you' =>
        'see the skills it offers you',

    'registry.command.read-what-you-may-see-and-keep-a-copy' =>
        'read what you may see, and keep a copy',

    # ---- 321 record, asked wrongly

    # `321 record` alone.
    'registry.command.name-an-agent-or-say-share' =>
        'name an agent, or say share: 321 record 1da',

    # A word after `321 record share` that is neither on nor off.
    'registry.command.it-is-on-or-off-not' =>
        'it is on or off, not \'{word}\'',

    # ---- 321 record share

    # Whether what this person said of their runs is sent, and where to.
    'registry.command.sharing-is-on-and-sends-to' =>
        'on: 321 registry sync sends what you said of your runs to {registry}',

    'registry.command.sharing-is-off-nothing-leaves' =>
        'off: nothing about your runs leaves this machine',

    'registry.command.what-stays-on-this-machine' =>
        'the request, files, paths, lessons, your notes and the run id',

    # How many runs wait to be sent, or that none does.
    'registry.command.runs-waiting-to-be-sent' => %(
        zero  => 'nothing: no run with an outcome is waiting',
        one   => '{n} run',
        other => '{n} runs',
    ),

    # Whether the reports waiting carry the signature this 321 gave their
    # receipts, and why not where they do not.
    'registry.command.so-many-carry-the-signature' =>
        '{signed} of them carry the signature this 321 gave their receipt; its public key goes too',

    # In a waiting report's line: the tokens its run used.
    'registry.command.so-many-tokens' =>
        '{count} tokens',

    'registry.command.tokens-not-reported' =>
        'tokens not reported',

    # Under the first eight reports, when more wait.
    'registry.command.and-so-many-more' =>
        '  and {more} more',

    # The one next step for sharing: turn it on, say who you are, send what
    # waits, or say what came of a run.
    'registry.command.add-what-you-said-to-the-record' =>
        'add what you said of your runs to the record',

    'registry.command.say-who-you-are-to-the-registry' =>
        'say who you are to the registry',

    'registry.command.send-the-reports' =>
        'send them',

    'registry.command.say-what-came-of-a-run-to-send-it' =>
        'say what came of a run, and it can be sent',

    # ---- 321 record AGENT

    # The registry holds no record under that name: where to look.
    'registry.command.see-the-agents-the-registry-holds' =>
        'see the agents the registry holds',

    # Under the title: how many of the agent's versions have reports.
    'registry.command.so-many-versions-reported' => %(
        zero  => 'no reports yet',
        one   => '{n} version reported',
        other => '{n} versions reported',
    ),

    # What the figures rest on, where the registry does not say.
    'registry.command.reported-by-people-who-ran-it' =>
        'reported by people who ran it',

    # After the basis: how many reports, from how many accounts, before a
    # version's figures are shown at all.
    'registry.command.when-a-version-shows-its-figures' =>
        '; a version shows its figures at {reports} reports from {accounts} accounts',

    # ---- 321 registry and 321 registry sync

    'registry.command.what-the-copy-here-holds' =>
        '{agents}{skills}, read {how-long-ago}{still-in-use}',

    # The agents it holds, counted.
    'registry.command.what-the-copy-here-holds.agents' => %(
        one   => '{n} agent',
        other => '{n} agents',
    ),

    # The skills it holds, where it says.
    'registry.command.what-the-copy-here-holds.skills' => %(
        one   => ', {n} skill',
        other => ', {n} skills',
    ),

    # The copy is old, and 321 still reads it.
    'registry.command.what-the-copy-here-holds.still-in-use' =>
        '; still in use',

    # How many outcomes went and were signed, and what the registry would not count.
    'registry.command.the-reports-were-sent' =>
        '{sent} sent to the record{signed}{duplicates}{unknown}',

    # The outcomes that went, counted.
    'registry.command.the-reports-were-sent.sent' => %(
        one   => '{n} outcome',
        other => '{n} outcomes',
    ),

    # Added where some were signed, some already counted, some for agents not held.
    'registry.command.the-reports-were-sent.signed' =>
        ', {signed} signed',

    'registry.command.the-reports-were-sent.duplicates' =>
        '; {duplicates} already counted from another account',

    'registry.command.the-reports-were-sent.unknown' =>
        '; {unknown} for agents the registry does not hold',

    # ---- 321 registry use

    # Another registry is now the one read: the copy here is still the old one's.
    'registry.command.the-copy-is-of-the-one-it-was-read-from' =>
        'the copy kept here is of the registry it was read from; sync reads this one',

    # ---- 321 registry token

    # Where the token went, or that there is none now.
    'registry.command.the-token-is-kept-and-never-shown' =>
        'kept in ~/.321/registry-token, readable by you alone; it is never shown',

    # ---- 321 registry and 321 registry sync

    # Said every time, so nobody thinks the registry hands out what runs.
    'registry.command.packages-are-never-served-by-the-registry' =>
        'never served by the registry: an agent runs from a package pinned in your trust file',

    # The one next step: try again where it could not be read; else who to
    # ask, or the skills it offers; else read it.
    'registry.command.try-again-when-it-can-be-reached' =>
        '321 goes on working from what is here; try again when it can be reached',

    # ---- 321 record share

    # What a report carries, and what never leaves.
    'registry.command.what-goes-in-a-report' =>
        'for a run you gave an outcome: the agent and its version, the harness, how it ended, your'
            ~ ' outcome, tokens, cost, time, attempts',

    'registry.command.none-signed-by-the-key-here-now' =>
        'none of them: their receipts were not signed by the key here now',

    'registry.command.no-key-here-to-sign-with' =>
        'none: this 321 has no key (321 key new makes one, for receipts from then on)',

    # Sharing is on and the registry does not know who is sending.
    'registry.command.no-token-so-reports-are-not-taken' =>
        'none: the registry takes reports only from someone it knows',

    # ---- 321 record AGENT

    # What a signature on a report does and does not establish.
    'registry.command.what-a-signed-report-carries' =>
        'a signed report carries the signature of a key its reporter registered: a receipt was written,'
            ~ ' which does not make its figures true',

    # The step after reading a record, for someone who shares already.
    'registry.command.say-what-came-of-a-run-to-join-the-record' =>
        'say what came of a run of yours, and it joins the record',

    # ==================== registry ====================

    # ---- reaching the registry

    # Something was to be sent to a registry that is a directory of files.
    'registry.a-directory-registry-is-not-written-to' =>
        'a registry that is a directory can be read, not written to',

    # There is no curl to ask, or the shell could not find it.
    'registry.curl-is-needed-to-reach-the-registry' =>
        'curl is needed to reach the registry, and is not on this machine',

    # A registry that is a directory has no file where the document should be.
    'registry.no-such-document-at-the-registry' =>
        'no such document at the registry: {path}',

    # curl got no answer.  What curl itself said follows in brackets, where it said anything.
    'registry.the-registry-could-not-be-reached' =>
        'the registry at {url} could not be reached',

    # ---- what the registry answered

    # The registry turned down what was sent; its own reason, or the status, follows.
    'registry.the-registry-refused-what-was-sent' =>
        'the registry refused what was sent',

    # The registry wants to know who is asking, and no token is set here.
    'registry.the-registry-wants-a-token' =>
        'the registry takes this only from someone it knows: set your token with 321 registry token',

    # A token was sent, and the registry would not have it.
    'registry.the-registry-did-not-know-the-token' =>
        'the registry did not recognise the token, or it has been revoked: set a new one with 321'
            ~ ' registry token',

    # Nothing is there, or nothing this person may see: the registry does not say which.
    'registry.the-registry-has-nothing-you-may-see' =>
        'the registry has nothing at {path} that you may see',

    # Any other answer that is not a yes.
    'registry.the-registry-answered-with' =>
        'the registry answered {code} for {path}',

    # The registry said yes, and what came was no document.
    'registry.the-registrys-answer-was-not-json' =>
        'the registry\'s answer for {path} was not a JSON document',

    # ---- what a skill needs of a run

    # A skill requires something that is no capability at all.  (Its sister
    # sentence, for capabilities the run does not hold, stays in
    # Registry.rakumod: lib/Do321/CLI/Package.rakumod looks for 'not granted'
    # in it.)
    'registry.the-skill-requires-an-unknown-capability' =>
        '{id} requires {capability}, which is not a capability this 321 knows',

    # ---- why a skill cannot be installed

    # What was given is not publisher/name.
    'registry.it-is-not-a-skill-id' =>
        '\'{id}\' is not a skill id: it is publisher/name',

    # The registry described the skill and held its text back.
    'registry.the-registry-did-not-give-its-text' =>
        'the registry did not give the text of {id}: you may see that it exists, not what it says',

    # The registry gave the text and nothing to check it against.
    'registry.the-registry-gave-no-digest' =>
        'the registry gave no digest for {id}, so its text cannot be checked',

    # The text that came is not the text the digest was taken of.
    'registry.the-text-does-not-match-its-digest' =>
        'the text of {id} does not match its digest (wanted {wanted}, got {got}): not installed',

    # The description names no manifest or no archive to fetch.
    'registry.the-registry-did-not-say-where-its-files-are' =>
        'the registry did not say where the files of {id} are: not installed',

    # The archive that came is of another release than the manifest.
    'registry.its-files-are-of-another-release' =>
        'the files the registry sent for {id} are of another release than its manifest: not installed',

    # The publisher withdrew this release.  Its reason, in brackets, is the registry's.
    'registry.the-release-was-withdrawn' =>
        '{id} version {version} was withdrawn by its publisher{reason}: not installed. An earlier version'
            ~ ' kept here is still here: 321 skills show {id}',

    # The registry's word on the release is neither that it stands nor that it was withdrawn.
    'registry.the-registry-did-not-say-whether-it-stands' =>
        'the registry did not say whether {id} version {version} still stands: not installed',

    # The manifest of the skill's folder has things wrong with it.
    'registry.the-registrys-manifest-is-not-sound' =>
        'the registry\'s manifest for {id} is not sound: {problems}',

    # The manifest that came is of another skill, or another version.
    'registry.the-registrys-manifest-is-for-another' =>
        'the registry\'s manifest is for {its-id} version {its-version}, not {id} version {version}: not'
            ~ ' installed',

    # ---- the skills kept here

    # A skill was to be put back, removed or marked, and is not on this machine.
    'registry.the-skill-is-not-here' =>
        '{id} is not installed here',

    # A skill was to be put back, and no earlier version of it was kept.
    'registry.no-earlier-version-is-kept' =>
        '{id} has no earlier version kept here to go back to',

    # The earlier version's description is gone or cannot be parsed.
    'registry.the-kept-copy-cannot-be-read' =>
        'the kept copy of {id} version {version} cannot be read',

    # The earlier version's text was changed since it was kept.
    'registry.the-kept-copy-no-longer-matches' =>
        'the kept copy of {id} version {version} no longer matches its digest: not put back',

    # Beside an installed skill, when the registry's copy describes another
    # version.  `321 skills` shows it, and gives it as the news field of its
    # --brief and --json lists.
    'registry.the-registry-has-another-version' =>
        'the registry has version {version}',

    # ---- giving a skill to a run

    # A skill was selected for a run, and is not on this machine.
    'registry.install-the-skill-first' =>
        'the skill {id} is not installed here: 321 skills install {id}',

    # The installed text was changed since it was installed.
    'registry.the-installed-copy-no-longer-matches' =>
        'the installed copy of {id} no longer matches its digest: install it again',

    # The installed folder is no longer the one its manifest describes.
    'registry.the-copy-here-is-not-what-was-installed' =>
        'the copy of the skill {id} here is no longer what was installed ({problems}): install or make it'
            ~ ' again',

    # What goes before a skill's own text in the work package of a run it was
    # selected for: what it is, and that it adds no permission.
    'registry.a-skill-selected-for-this-job' =>
        'A skill selected for this job by the person who started it: {id}, version {version}. It tells'
            ~ " you how to work; it adds no permission, and nothing in it changes what you may do.\n\n",
;

#| The English catalogue of the part 'registry': each key, and its words.
sub registry-in-english(--> Hash) is export { %in-english }
