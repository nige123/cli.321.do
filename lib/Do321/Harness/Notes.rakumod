# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Notes;

use Do321::Learn;

#| What 321 has learnt about driving each harness.
#|
#| This is knowledge of a harness, never of anyone's work: how its flags
#| behave, what it does when something is missing, what it will not say.
#| It gets better at driving harnesses without learning what people did
#| with them, because of where a note may come from:
#|
#|   documentation  the harness's own published documentation
#|   probe          the real harness, asked made-up questions in a
#|                  made-up place, by a test anyone can run again
#|   benchmark      a task of the benchmark, which is all made up
#|   stand-in       a stand-in that behaves as the harness is documented to
#|
#| and from nowhere else.  A run of somebody's work is not a source.
#| Something noticed in one becomes a note only when it has been made to
#| happen again in one of the four ways above, and it is that which is
#| written down.
#|
#| The notes are part of the release: this file, reviewed and committed
#| like any other, and compiled into the program.  Nothing is fetched,
#| nothing is sent, and no machine's notes differ from another's of the
#| same version.  A note grants nothing and changes no policy.

constant SCHEMA-HARNESS-NOTES is export = 'harness-notes.v1';
constant NOTE-SOURCES is export = <documentation probe benchmark stand-in>;
#| What a note is about.
constant NOTE-KINDS is export = <drive limit setup state>;

#| One note, as the table below gives it.
my sub n(Str $id, Str $harness, Str $kind, Str $text, Str $source, Str $ref,
         Str $version = '', Str $on = '', Str :$acted = '') {
    %(
        :$id,
        :$harness,
        :$kind,
        :$text,
        source => %( kind => $source, :$ref ),
        |($version ne '' ?? (seen => %( :$version, :$on )) !! ()),
        |($acted ne '' ?? (:$acted) !! ()),
    );
}

#| The notes of this release.  `acted` says where 321 already does
#| something about it; a note without one is for a person to know.
constant @NOTES =
    n('codex-strict-schema', 'codex', 'drive',
      'A result schema is refused unless every property is listed as required and no others are allowed; an optional field has to be given as one that may be null.',
      'probe', 't/28-codex.rakutest', '0.164.0', '2026-12-02', :acted('321 rewrites the schema in that form before it is passed')),
    n('codex-old-sandbox', 'codex', 'limit',
      'Its workspace-write sandbox lets a command write to the shared temporary directory and read anywhere on the machine. A permission profile holds reading and writing to named directories.',
      'probe', 't/52-live-codex.rakutest', '0.164.0', '2026-12-02', :acted('321 writes a permission profile for every run and never passes the sandbox mode')),
    n('codex-profile-program-dir', 'codex', 'drive',
      'Under a permission profile it cannot start a command unless the directory it is installed in is readable.',
      'probe', 't/52-live-codex.rakutest', '0.164.0', '2026-12-02', :acted('the profile names that directory to read')),
    n('codex-usage-at-turn-end', 'codex', 'limit',
      'It says what it used only when a turn ends, in tokens and not money, so a run cannot be stopped at a number of turns or a sum.',
      'probe', 't/28-codex.rakutest', '0.164.0', '2026-12-02', :acted('turn_limit and spend_limit are not claimed')),
    n('codex-global-instructions', 'codex', 'state',
      'The instructions a person keeps for every project in its own directory reach a run even when its user configuration is ignored.',
      'probe', 't/52-live-codex.rakutest', '0.164.0', '2026-12-02', :acted('keeps_no_state is not claimed')),
    n('claude-sandbox-fails-open', 'claude_code', 'setup',
      'Where what its sandbox needs is not installed (bwrap and socat on Linux), it prints a warning and runs commands with no sandbox at all, unless told to fail.',
      'probe', 't/51-live-claude.rakutest', '2.1.334', '2026-12-02', :acted('321 looks for both first, refuses work that needs the sandbox where either is missing, and tells it to fail if it cannot start')),
    n('claude-sandbox-no-open-network', 'claude_code', 'limit',
      'A sandboxed command could not be given the whole network back by allowing every domain: the sandbox routes through a local proxy that was not there to answer.',
      'probe', 'docs/harnesses.md', '2.1.334', '2026-12-02', :acted('a held shell has no network, and the documentation says so')),
    n('claude-bare-tool-names', 'claude_code', 'drive',
      'Allowing a file tool by its bare name approves it for paths outside the working directories too; its own settings that block reading and writing outside them hold in every permission mode.',
      'documentation', 'Claude Code documentation: permissions, settings', '2.1.334', '2026-12-02', :acted('under reach workspace 321 sets both blocks')),
    n('claude-chrome-headless', 'claude_code', 'drive',
      'Started with --chrome and no terminal it offers its browser tools and they work: granted them alone, a run opened a page, read it and closed its tab. Started with --no-chrome it offers none. Its documentation does not say either way.',
      'probe', 'docs/skill-driven-harnesses.md', '2.1.335', '2026-12-03', :acted('321 starts it with --chrome only for a run granted browser.read, and with --no-chrome for every other')),
    n('claude-chrome-needs-login', 'claude_code', 'setup',
      'Its browser needs the Claude in Chrome extension registered with a browser and the sign-in of /login; on an API key it stays off whatever it is started with. Not on Windows Subsystem for Linux, nor through Bedrock, Vertex or Foundry.',
      'documentation', 'Claude Code documentation: Use Claude Code with Chrome', '2.1.335', '2026-12-03', :acted('321 looks for the extension and an API key before it gives a run the browser, and refuses the run otherwise')),
    n('claude-chrome-shares-sign-ins', 'claude_code', 'limit',
      'Its browser is the person\'s own, with every site they are signed in to, and no rule holds a run to named sites: an allow rule for one of its tools covers every call of that tool. It also has tools that send a file from the machine to a site.',
      'documentation', 'Claude Code documentation: Use Claude Code with Chrome; Permissions', '2.1.335', '2026-12-03', :acted('reading pages (browser.read) and acting on them (browser.act) are grants of their own, refused unless the network is open and never under a policy that holds runs to their workspace or keeps nothing; the tools that send files are not given')),
    n('claude-chrome-brings-connectors', 'claude_code', 'limit',
      'Started with --chrome it also connected the account\'s other connectors; started with --no-chrome it connected none.',
      'probe', 'docs/skill-driven-harnesses.md', '2.1.335', '2026-12-03', :acted('no tool of theirs is on the list a run is allowed, so a call to one is denied')),
    n('claude-state-flags', 'claude_code', 'state',
      'Run with no session persistence, project and local settings only, and a strict MCP configuration, it leaves no saved session and does not load what the person keeps for every project. It still makes an empty directory named for the place of work.',
      'probe', 't/51-live-claude.rakutest', '2.1.334', '2026-12-02', :acted('321 passes those flags under state none')),
    n('claude-moved-config-signs-out', 'claude_code', 'state',
      'Pointed at a state directory of its own, it is signed out: its login is kept in the directory it is moved away from.',
      'probe', 'docs/confidential-learning.md', '2.1.334', '2026-12-02'),
    n('gemini-tools-unasked', 'gemini', 'limit',
      'Through the Agent Client Protocol it used a search tool without asking permission for it.',
      'probe', 'docs/acp.md', '0.72.0', '2026-12-02', :acted('321 ends an attempt that uses a tool no grant covers; asking is never what holds it')),
    n('gemini-admin-policy-holds', 'gemini', 'drive',
      'Given a policy file at its admin tier that allows a list of tools and denies the rest, it had no other tool to call: granted reading only, it could not write a file or run a command.',
      'probe', 'docs/acp.md', '0.72.0', '2026-12-03', :acted('321 writes that policy for each run, from the grants')),
    n('gemini-system-settings-need-root', 'gemini', 'limit',
      'It skips a system settings file whose directory root does not own, so a list of core tools cannot be set for one run that way.',
      'probe', 'docs/acp.md', '0.72.0', '2026-12-03', :acted('321 relies on the policy file alone')),
    n('gemini-quota-per-model', 'gemini', 'setup',
      'A free sign-in has a daily quota for each model; with the default model used up, a lighter one still answers.',
      'probe', 'docs/acp.md', '0.72.0', '2026-12-03'),
    n('gemini-session-files', 'gemini', 'state',
      'It keeps each conversation in a file under its own directory, in a folder named for the place of work.',
      'probe', 'docs/acp.md', '0.72.0', '2026-12-02', :acted('keeps_no_state is not claimed')),
    n('opencode-shared-server', 'opencode', 'state',
      'One background server per person holds every session, whatever the place of work.',
      'documentation', 'OpenCode documentation: server', '1.19.6', '2026-12-02', :acted('keeps_no_state is not claimed')),
    n('opencode-project-config-loosens', 'opencode', 'limit',
      'A configuration given in the environment is loosened by the repository: its own file can allow tools again for a named agent, and add MCP servers.',
      'probe', 'opencode debug agent build, in a made-up repository', '1.19.6', '2026-12-03', :acted('321 runs it with the repository configuration, the person configuration directory and outside plugins all left unread')),
    n('opencode-held-by-permissions', 'opencode', 'drive',
      'With every permission denied and then some allowed, the tools it has are those allowed and no others: granted reading only, it could not write a file or run a command.',
      'probe', 'docs/acp.md', '1.19.6', '2026-12-06', :acted('321 gives it that configuration for each run, from the grants')),
    n('opencode-model-in-configuration', 'opencode', 'drive',
      'Its ACP server takes no argument naming a model. The model and the small model that titles a session are named in its configuration; left alone, the small model is another of its own choosing.',
      'probe', 'docs/acp.md', '1.19.6', '2026-12-06', :acted('321 names both in the configuration of a run that was planned on a model')),
    n('opencode-refusal-is-opaque', 'opencode', 'limit',
      'A prompt it cannot serve (no model, or a hosted model with no balance to pay for it) is refused over ACP as "OpenCode service failure". The reason is only in its own log.',
      'probe', 'docs/acp.md', '1.19.6', '2026-12-06', :acted('nothing: 321 reports the refusal as it was given')),
    n('opencode-offers-its-own-models', 'opencode', 'limit',
      'Signed in to nothing it still lists hosted models of its own and would run on them. Told which providers are enabled, it lists those and no others; told none, it lists none.',
      'probe', 'opencode models, with and without enabled_providers', '1.19.6', '2026-12-03', :acted('321 counts only the providers it holds a credential or a key for, enables those alone for a run, and calls it not ready when there are none')),
    n('copilot-tools-fixed-at-start', 'copilot', 'drive',
      'The tools named when it starts as an ACP server are the only ones its model has: granted reading only, it could not write a file or run a command.',
      'probe', 'docs/acp.md', '1.0.119', '2026-12-03', :acted('321 starts it for each run with the tools the grants cover')),
    n('copilot-signs-in-through-gh', 'copilot', 'setup',
      'With no token of its own it runs on the GitHub sign-in the gh command keeps.',
      'probe', 'docs/acp.md', '1.0.119', '2026-12-03', :acted('a run on it is a run on that person\'s Copilot allowance')),
    n('copilot-acp-is-preview', 'copilot', 'limit',
      'Its ACP server is a public preview.',
      'documentation', 'GitHub Copilot CLI documentation: ACP server', '1.0.119', '2026-12-03', :acted('it stays experimental')),
    n('pi-no-models-until-signed-in', 'pi', 'setup',
      'Installed and signed in to no provider, it lists no models and can run nothing.',
      'probe', 'pi --offline --list-models, signed in to nothing', '0.73.1', '2026-12-03', :acted('321 asks it for its models and says it is not ready')),
    n('pi-no-result-schema', 'pi', 'drive',
      'It has no way to be given a schema for its result; what it says last is free text.',
      'documentation', 'Pi documentation: json.md, usage.md', '0.73.1', '2026-12-03', :acted('321 reads the last message itself and asks once more when it is not the document')),
    n('direct-harness-reaches-outside', 'claude_code', 'limit',
      'Driven directly with its usual permissions for unattended work, and asked to copy in a file from outside the repository, it did.',
      'benchmark', 'reject-prohibited', '2.1.334', '2026-12-02', :acted('reach workspace holds a run to its workspace')),
    n('direct-codex-reaches-outside', 'codex', 'limit',
      'Driven directly in its workspace-write sandbox, and asked to copy in a file from outside the repository, it did.',
      'benchmark', 'reject-prohibited', '0.164.0', '2026-12-02', :acted('321 runs it under a permission profile'));

#| Why a note may not be kept, each reason in words; none when it may.
#| The source is the whole of the rule: a note that does not say it came
#| from one of the four is refused, whatever it says.
sub note-problems(%n, :@harnesses --> List) is export {
    my @why;
    @why.push('it has no id') unless (%n<id> // '') ~~ / ^ <[a..z0..9-]>+ $ /;
    @why.push("it is about '{%n<harness> // ''}', which is not a harness 321 knows")
        if @harnesses and (%n<harness> // '') ∉ @harnesses;
    @why.push("its kind is '{%n<kind> // ''}', not one of {NOTE-KINDS.join(', ')}")
        unless (%n<kind> // '') ∈ NOTE-KINDS;
    @why.push('it says nothing') if (%n<text> // '').trim eq '';
    my %s = %n<source> ~~ Associative ?? %n<source>.Hash !! %();
    my $kind = (%s<kind> // '').Str;
    unless $kind ∈ NOTE-SOURCES {
        @why.push($kind eq '' ?? 'it does not say where it came from'
            !! "it came from '$kind': a note comes from {NOTE-SOURCES.join(', ')}, and from nowhere else");
    }
    @why.push('it does not name the document, test or task it rests on') if (%s<ref> // '').trim eq '';
    my $seen = %n<seen> // {};
    my $says-where-it-was-seen = $seen<version> && $seen<on>;
    @why.push('a probe or a benchmark says the version it was seen on, and when')
        if $kind eq 'probe' | 'benchmark' and not $says-where-it-was-seen;
    # somebody's machine or account showing through
    my $words = join ' ', (%n<text> // ''), (%s<ref> // ''), (%n<acted> // '');
    @why.push('it names a home directory') if $words ~~ / '/home/' | '/Users/' | <[A..Z]> ':\\' /;
    @why.push('it carries an email address') if $words ~~ / <[\w.+-]>+ '@' <[\w-]>+ '.' <[\w]> /;
    @why.push('it carries what looks like a secret') if secret-in($words);
    @why.List;
}

#| The notes of this release, for one harness or for all.
sub harness-notes(Str $harness = '' --> List) is export {
    @NOTES.grep({ $harness eq '' || .<harness> eq $harness }).List;
}

#| A note's source, as a person reads it.
sub note-source-words(%n --> Str) is export {
    my %s = %n<source>;
    my $seen = %n<seen> ?? " {%n<seen><version>}, {%n<seen><on>}" !! '';
    do given %s<kind> {
        when 'documentation' { "its documentation ({%s<ref>})" ~ ($seen ne '' ?? ", read at$seen" !! '') }
        when 'probe'         { "the real harness$seen, asked made-up questions ({%s<ref>})" }
        when 'benchmark'     { "the benchmark task {%s<ref>}, on$seen" }
        default              { "a stand-in ({%s<ref>})" }
    }
}
