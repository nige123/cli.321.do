# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Harness;

# What 321 says under the key 'harness.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== harness.enforcement ====================

    # ---- the status, line by line

    # The first line where the project keeps nothing for this controller.
    'harness.enforcement.no-controller-in-this-project' =>
        'Project: no {controller} here',

    # All there is to say where there is nothing to enforce.
    'harness.enforcement.nothing-to-enforce' =>
        'Nothing to enforce.',

    # ---- one control's line

    # The control holds here.
    'harness.enforcement.it-holds-here' =>
        'yes',

    # It holds here, and all it can do in this harness is advise.
    'harness.enforcement.it-only-advises-here' =>
        'yes (advises only)',

    # The context is delivered: that is telling, and it is never called more.
    'harness.enforcement.the-agent-is-told' =>
        'yes (told to the agent; nothing is refused)',

    # Asking a person: a guard is installed that asks through the harness.
    'harness.enforcement.a-guard-asks-the-person' =>
        'yes (a guard asks the person at the session)',

    # The harness cannot hold this control at all.
    'harness.enforcement.it-cannot-hold-here' =>
        'no',

    # The harness could hold it, and the controller does not ask for it.
    'harness.enforcement.available-and-not-used' =>
        'available, not used',

    # The controller's own older hook command is still what is wired.
    'harness.enforcement.old-wiring-still-active' =>
        'old wiring, still active',

    # It could be wired here and is not.
    'harness.enforcement.it-is-not-installed' =>
        'not installed',

    # ---- what it adds up to

    # What the hooks really did here, as Do321::Controller::Exercised words it.
    'harness.enforcement.checks-run' =>
        'Checks run: {what-they-did}',

    # Who keeps the wiring, where 321 does.
    'harness.enforcement.managed-by-this-runtime' =>
        'Managed by: 321',

    # Who keeps the wiring, where the controller's own older commands do.
    'harness.enforcement.managed-by-legacy-wiring' =>
        'Managed by: legacy {controller} wiring (its own hook commands in {wiring}; still active, left as'
            ~ ' it is)',

    # How strong that older wiring is, and what each part of it does.
    'harness.enforcement.what-the-legacy-wiring-does' =>
        'Legacy wiring: {mode} ({what-it-does})',

    # How to move from the older wiring to 321's.
    'harness.enforcement.how-to-adopt-the-legacy-wiring' =>
        'Migration: 321 {controller} install adopts it: each old command is replaced by 321\'s, once',

    # ---- what old wiring does, control by control

    # At the context: the one thing old wiring does that counts.
    'harness.enforcement.it-delivers-the-context' =>
        'it delivers the context at session start',

    # At an edit: it refuses one, and that is not a check of any action.
    'harness.enforcement.it-refuses-one-early-edit' =>
        'it refuses one edit made before the context was delivered, and checks no action',

    # At the end of a turn: it wants a report, and that is not a check of the change.
    'harness.enforcement.it-refuses-one-unreported-turn-end' =>
        'it refuses one turn end that changed files without a report, and checks no change',

    # At any other control.
    'harness.enforcement.it-is-not-driven-by-this-runtime' =>
        'it is not driven by 321',

    # ---- warnings

    # The controller is in the project and 321 cannot drive it.
    'harness.enforcement.cannot-be-driven-here' =>
        '{controller} cannot be driven here: {reason}',

    # The harness is not on this machine; the wiring is written all the same.
    'harness.enforcement.was-not-detected-here' =>
        '{harness} was not detected here ({reason}); the wiring is written for when it is.',

    # A control this harness has no way to intercept.
    'harness.enforcement.is-not-available-in' =>
        '{control} is not available in {harness}: this harness cannot intercept it.',

    # A control still wired by the controller's own hook command, what that
    # command does, and that install would adopt it.
    'harness.enforcement.is-wired-the-old-way' =>
        '{control} is wired the old way (the controller\'s own hook command): {what-it-does}. It is still'
            ~ ' active and is left exactly as it is; install to route it through 321.',

    # A guard or an end check that can only advise in this harness.
    'harness.enforcement.only-advises-in' =>
        '{control} only advises in {harness}: text reaches the model, nothing is refused.',

    # Hook calls that could not reach the controller since it last answered:
    # the one thing among what the hooks did that a person can act on.
    'harness.enforcement.hook-calls-could-not-reach' => %(
        one   => '{n} hook call since {controller} last answered could not reach it, and the harness stopped those'
            ~ ' actions; 321 doctor says whether {controller} can be driven here.',
        other => '{n} hook calls since {controller} last answered could not reach it, and the harness stopped'
            ~ ' those actions; 321 doctor says whether {controller} can be driven here.',
    ),

    # ---- the note under a status

    # What a status holds, and what only a run's receipt does.
    'harness.enforcement.what-a-status-holds' =>
        'what is wired, and (exercised) what the hooks really did here; a run\'s receipt records the'
            ~ ' checks of one run and whether its result was verified',

    # ---- what an install came to

    # The install ran, and reading the wiring back found controls missing.
    'harness.enforcement.still-not-wired-after-installing' =>
        'after installing, these are still not wired: {controls}',

    # ---- the verdict, in one row

    # There is no IZ4 in the project.
    'harness.enforcement.no-iz4-nothing-to-enforce' =>
        'no IZ4 here: nothing to enforce',

    # How the row begins where the IZ4 is there and cannot be driven.
    'harness.enforcement.none-iz4-not-driven' =>
        'none, IZ4 not driven',

    # Added to the level where the controller's own older commands hold it.
    'harness.enforcement.by-old-wiring' =>
        ' by old wiring',

    # The context reaches the agent, by 321's wiring or the old.
    'harness.enforcement.context-delivered' =>
        'context delivered',

    # Nothing delivers the context.
    'harness.enforcement.no-context' =>
        'no context',

    # Both guards are installed and this harness enforces them.
    'harness.enforcement.edits-and-shell-held' =>
        'edits and shell held',

    # Only the guard on edits is.
    'harness.enforcement.edits-held-shell-not' =>
        'edits held, shell not',

    # Only the guard on shell commands is.
    'harness.enforcement.shell-held-edits-not' =>
        'shell held, edits not',

    # Neither is, and old wiring still refuses its one early edit.
    'harness.enforcement.one-edit-held-no-action-checked' =>
        'one edit held, no action checked',

    # Nothing stands before an action at all.
    'harness.enforcement.no-action-checked' =>
        'no action checked',

    # The end of a turn is put to the controller.
    'harness.enforcement.the-turn-end-checked' =>
        'the turn end checked',

    # Old wiring asks for a report there, and checks nothing.
    'harness.enforcement.a-report-demanded-at-turn-end' =>
        'a report demanded at turn end',

    # Nothing happens at the end of a turn.
    'harness.enforcement.the-turn-end-unchecked' =>
        'the turn end unchecked',

    # At the end of the row, where the harness is not on this machine.
    'harness.enforcement.harness-not-detected-here' =>
        '; harness not detected here',

    # At the end of the row, where there are warnings to read.
    'harness.enforcement.warnings-to-read' => %(
        one   => ' ({n} warning: --verbose)',
        other => ' ({n} warnings: --verbose)',
    ),

    # ---- the status, line by line

    # The first line where it does: whether 321 can drive the controller
    # here, and what it found.
    'harness.enforcement.the-project-has.driven' =>
        'Project: {controller} enabled ({subject})',

    'harness.enforcement.the-project-has.not-driven' =>
        'Project: {controller} present, not driven ({subject})',

    # The harness the status is about, and whether it was found on this machine.
    'harness.enforcement.the-harness-is' =>
        'Harness: {harness}',

    'harness.enforcement.the-harness-is.not-detected' =>
        'Harness: {harness} (not detected)',

    # ---- what it adds up to

    # The headline, and the levels it is made of when any holds.
    'harness.enforcement.effective-enforcement' =>
        'Effective enforcement: {headline}',

    # The same, with the level each control holds at.
    'harness.enforcement.effective-enforcement.levels' =>
        'Effective enforcement: {headline} ({levels})',

    # ---- what an install came to

    # The controller cannot be driven, so install wrote nothing; whether
    # older hooks are still doing their work; and what to do.
    'harness.enforcement.nothing-was-wired' =>
        '{controller} cannot be driven here ({reason}), so nothing was wired and nothing was changed.'
            ~ ' Make {controller} drivable, then install again.',

    # The same, where hooks an earlier version wrote are still there.
    'harness.enforcement.nothing-was-wired.old-hooks-remain' =>
        '{controller} cannot be driven here ({reason}), so nothing was wired and nothing was changed. The'
            ~ ' hooks an earlier {controller} wrote are untouched and still active. Make {controller} drivable,'
            ~ ' then install again.',

    # ==================== harness.names ====================

    # ---- what policy held a run's harness to

    # The harness could reach its workspace and no more of the machine.
    'harness.names.its-workspace-and-nothing-else' =>
        'its workspace, and nothing else of this machine',

    # The harness kept no session and no state of the work.
    'harness.names.keeping-nothing-of-the-work' =>
        'keeping nothing of the work',

    # ---- a steer, to the person who sent it

    # The harness is not one this build knows: all that can be promised.
    'harness.names.sent-taken-when-it-can' =>
        'sent; the run takes it when it can',

    # The harness hands a steer to the agent while it works.
    'harness.names.sent-and-handed-over-now' =>
        'sent; {harness} hands it to the agent now',

    # The harness cannot: the agent sees the steer between steps.
    'harness.names.sent-and-taken-when-the-step-ends' =>
        'sent; on {harness} the agent takes it when its current step ends',

    # ---- what a harness has of its own

    # Why nothing of a native capability was found: the harness itself is
    # missing.  Names puts 'not found: ' before it, which the code reads.
    'harness.names.the-harness-is-not-installed-here' =>
        'the harness is not installed here',

    # The capability can be used here now.
    'harness.names.it-is-here' =>
        'here',

    # Something of it was found, and it cannot be used: why.
    'harness.names.found-and-not-usable' =>
        'found, not usable: {reason}',

    # Nothing of it was found: why.
    'harness.names.not-here-because' =>
        'not here: {reason}',

    # A run through 321 used it on the real harness, at this version.
    'harness.names.used-through-this-runtime-on' =>
        'used through 321 on {version}',

    # No run through 321 has used it yet.
    'harness.names.not-yet-used-through-this-runtime' =>
        'not yet used through 321',

    # The whole line for one native capability: by what means, whether it is
    # here, how far it has been proved, and the grant a run needs for it.
    'harness.names.a-native-capability' =>
        '{capability} by {means}: {state}; {proof}; a run needs the grant {capability}',

    # ---- a harness that cannot be asked for

    # The name is no harness this build knows.
    'harness.names.no-harness-is-called' =>
        'no harness is called \'{name}\'; 321 harness can lists them',

    # It is known and cannot run on this machine: why.
    'harness.names.is-not-available-here' =>
        '{harness} is not available here: {reason}',

    # It is installed, and the runtime has no adapter that drives it.
    'harness.names.is-installed-and-not-driven-yet' =>
        '{harness} is installed, and this 321 does not drive it yet',

    # ---- the compatibility matrix

    # How a harness is driven when it is not through the Agent Client Protocol.
    'harness.names.its-own-interface' =>
        'its own interface',

    # A figure (cost, tokens) the harness may give and the adapter does not promise.
    'harness.names.not-promised' =>
        'not promised',

    # A feature held for the harness by 321 itself.
    'harness.names.yes-by-this-runtime' =>
        'yes, by 321',

    # Added to a cell when the feature was seen to hold on the harness itself.
    'harness.names.seen-on-version' =>
        ', seen on {version}',

    # ==================== harness.recommend ====================

    # ---- nothing to choose between

    # No harness may have the work at all.
    'harness.recommend.no-harness-may-have-this-work' =>
        'no harness here may have this work',

    # One harness may have it, and it has too few judged runs to say more.
    'harness.recommend.the-only-harness-that-may' =>
        'it is the only harness here that may have this work',

    # ---- the order is all there is

    # Several may have it and none has enough judged runs.
    'harness.recommend.nothing-to-tell-them-apart-yet' =>
        'no harness has {enough-runs} judged runs of this agent yet, so there is nothing to tell them'
            ~ ' apart; this is the order 321 takes them in',

    # ---- two or more with enough judged runs

    # The best of them are level: their records, and that the order stands.
    'harness.recommend.nothing-between-them' =>
        'nothing between them on what was said: {their-records}; this is the order 321 takes them in',

    # ---- nothing to choose between

    # One harness may have it, and it has enough judged runs to give its record.
    'harness.recommend.the-only-harness-and-its-record' =>
        'it is the only harness here that may have this work; {accepted} of {judged} judged runs on it'
            ~ ' were accepted',

    # ---- the order is all there is

    # Several may have it and only one has enough judged runs: no comparison.
    'harness.recommend.only-one-has-enough-judged-runs' =>
        'only {harness} has enough judged runs to say anything ({accepted} of {judged} accepted), and one'
            ~ ' harness alone is not a comparison; this is the order 321 takes them in',

    # ---- two or more with enough judged runs

    # One harness's record, as the list of those level with each other gives it.
    'harness.recommend.its-runs-accepted' =>
        '{harness} {accepted} of {judged} accepted',

    # One harness's record, as the list of those the pick is set against gives it.
    'harness.recommend.its-runs-against' =>
        '{harness} {accepted} of {judged}',

    # One harness is ahead: its record against the others', and a caution
    # where any of them has few runs.
    'harness.recommend.ahead-on-judged-runs' =>
        '{harness} {accepted} of {judged} judged runs accepted, against {against}',

    # The same, on too few runs to be a finding.
    'harness.recommend.ahead-on-judged-runs.few-runs' =>
        '{harness} {accepted} of {judged} judged runs accepted, against {against}; few runs, so a lean'
            ~ ' and not a finding',

    # ==================== harness ====================

    # ---- what a harness is, in a line

    # A harness driven through the Agent Client Protocol that says nothing
    # more of itself: whether its own configuration holds it to a list of tools.
    'harness.through-the-agent-client-protocol.held' =>
        'through the Agent Client Protocol; held to a list of tools by its own configuration, with no sandbox',

    # A harness driven through the Agent Client Protocol that says nothing
    # more of itself: whether its own configuration holds it to a list of tools.
    'harness.through-the-agent-client-protocol.not-held' =>
        'through the Agent Client Protocol; it shows its tools, and nothing holds it to a list of them',

    # GitHub Copilot CLI, which is held by its flags rather than a configuration.
    'harness.what-copilot-is' =>
        'GitHub Copilot CLI, through the Agent Client Protocol; held to a list of tools by the flags it'
            ~ ' is started with, with no sandbox asked of it',

    # Codex.
    'harness.what-codex-is' =>
        'OpenAI Codex; held by a permission profile, with no network to grant',

    # Pi.
    'harness.what-pi-is' =>
        'the Pi coding agent; held to a list of tools, with no sandbox',

    # ---- installed, and still it cannot run

    # Codex is here and nobody has logged it in: every turn would fail at the provider.
    'harness.not-logged-in' =>
        'not logged in',

    # OpenCode reaches no provider anyone signed it in to, and how to sign it in.
    'harness.opencode-is-not-signed-in' =>
        'not signed in to any provider (run opencode auth login)',

    # Pi lists no models, and how to sign it in.
    'harness.pi-is-not-signed-in' =>
        'not signed in to any provider (run pi, then /login)',

    # ---- why it cannot hold a set of grants

    # A grant the harness has no tool for, so it cannot be held to the grants.
    'harness.it-has-no-tool-for' =>
        'it has no tool for {capability}',

    # A grant Codex's profile knows nothing of.
    'harness.it-has-no-way-to-hold' =>
        'it has no way to hold {capability}',

    # net.fetch is granted, and Codex's sandbox has no network to give.
    'harness.its-sandbox-has-no-network' =>
        'its sandbox has no network to grant, and net.fetch is granted',

    # Files are granted without a shell, and Codex reads files only through one.
    'harness.it-reads-only-through-its-shell' =>
        'it reads files only through its shell, and shell.run is not granted',

    # Why Gemini CLI's own means would not hold on this machine: the machine
    # has a policy directory that replaces the one 321 names.
    'harness.the-machine-has-policies-of-its-own' =>
        '{directory} holds policies of the machine\'s own, which replace the ones 321 would give a run',

    # What Gemini CLI tells the agent when it reaches for a tool outside the
    # list: the denial 321 writes into its policy file.
    'harness.no-such-tool-for-this-run' =>
        '321 gave this run no such tool',

    # ---- an adapter that leaves something unsaid

    # A new adapter left out one of the things only its author knows (its
    # name, its command, its arguments).
    'harness.an-adapter-must-say-its' =>
        'a harness adapter must say its {what}',

    # ---- a conversation through the protocol

    # How an agent is spoken of when the conversation was given no name for it.
    'harness.an-agent-with-no-name' =>
        'the agent',

    # The first request: that the agent say which protocol it speaks.
    'harness.asked-to-initialize' =>
        'initialize',

    # The second: a session to work in.
    'harness.asked-for-a-new-session' =>
        'a new session',

    # The third, and any asking again: the prompt itself.
    'harness.asked-the-prompt' =>
        'the prompt',

    # An agent's error that carried no words of its own.
    'harness.an-error-with-no-message' =>
        'an error with no message',

    # The agent refused because nobody has signed it in, and what to do.
    'harness.is-not-signed-in' =>
        '{label} is not signed in ({said}); sign in with {label} itself, then run this again',

    # The agent refused something 321 asked, for any other reason.
    'harness.refused-what-was-asked' =>
        '{label} refused {what}: {said}',

    # The agent speaks a version of the protocol this 321 does not.
    'harness.speaks-another-version' =>
        '{label} speaks version {theirs} of the protocol and this 321 speaks {ours}',

    # The agent answered a request for a session without naming one.
    'harness.opened-no-session' =>
        '{label} opened no session',

    # The agent asked 321 for a service (a file, a terminal) 321 never offered:
    # the error it is sent back.
    'harness.does-not-provide' =>
        '321 does not provide {method}',

    # Why a tool the agent asked permission for was refused: on the denied event.
    'harness.no-grant-covers-it' =>
        'no grant covers it',

    # A tool the grants do cover, where the agent offered no once-only yes to pick.
    'harness.offered-no-way-to-allow-it-once' =>
        '{kind}: {title} (it offered no way to allow it once)',

    # ---- the result document, asked for once more

    # The notice a person sees when the last message was not the document.
    'harness.not-the-document-asking-once-more' =>
        'the result was not the document asked for ({problem}); asking once more',

    # What the agent is told then, in the same conversation: what was wrong,
    # and the shape to reply in.
    'harness.reply-with-the-document-alone' =>
        'Your last message was not the result document: {problem}. Reply with the JSON document alone,'
            ~ " nothing before or after it, in this shape:\n\{schema\}",

    # ---- an attempt that never began

    # What holds the harness to its grants could not be written, so the
    # harness was not started unheld.  $why is the error's own words, or
    # undefined when there were none.
    'harness.its-configuration-could-not-be-written' =>
        '{harness}: its configuration for this run could not be written',

    # The same, with the reason where there is one.
    'harness.its-configuration-could-not-be-written.why' =>
        '{harness}: its configuration for this run could not be written: {why}',

    # The harness's process could not be started.
    'harness.process-did-not-start' =>
        '{harness}: process did not start: {why}',

    # ---- how an attempt ended

    # The summary of a run stopped before the agent gave one.
    'harness.stopped-before-the-harness-finished' =>
        'stopped before the harness finished',

    # A harness said it failed and gave no reason.
    'harness.the-harness-reported-a-failure' =>
        'the harness reported a failure',

    # Codex said a turn failed and gave no reason.
    'harness.the-turn-failed' =>
        'the turn failed',

    # Pi said the model call failed and gave no reason.
    'harness.the-model-call-failed' =>
        'the model call failed',

    # The agent was seen using a tool outside its grants, and the attempt was ended for it.
    'harness.used-a-tool-no-grant-covers' =>
        '{harness}: the agent used a tool no grant covers ({tool}); the attempt was ended',

    # The harness's process ended badly: its exit code and the end of what it
    # wrote to standard error.
    'harness.exited-with' =>
        'exit {exit}: {its-last-words}',

    # An agent on the protocol went away, exit 0, with its turn unfinished.
    'harness.left-before-finishing-its-turn' =>
        'the harness left before finishing its turn',

    # A command exited 0 and never said its turn was over.
    'harness.exited-without-finishing-its-turn' =>
        'the harness exited without finishing its turn',

    # The last message was still not the result document.
    'harness.no-result-document.asked-twice' =>
        '{harness}: no result document: {problem}, asked for twice',

    # The last message was still not the result document.
    'harness.no-result-document.not-asked-twice' =>
        '{harness}: no result document: {problem}',

    # The agent's turn ended for a reason other than being finished.
    'harness.the-turn-ended-otherwise' =>
        '{harness}: the turn ended as \'{stop-reason}\', not as finished',

    # What stands for the reason where the harness gave none.
    'harness.the-turn-ended-otherwise.nothing' =>
        'nothing',
;

#| The English catalogue of the part 'harness': each key, and its words.
sub harness-in-english(--> Hash) is export { %in-english }
