# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Deck;

# What 321 says under the key 'deck.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== deck ====================

    # ---- the header: how the crew stands (Deck/Frame)

    # The header begins with how many runs are going.
    'deck.so-many-active' =>
        '{active} active',

    # Runs that ended asking the person something.  The header and the lens
    # on an agent both say it.
    'deck.so-many-wait-on-you' => %(
        one   => '{n} waits on you',
        other => '{n} wait on you',
    ),

    # Runs that were lost or failed.
    'deck.so-many-need-a-look' => %(
        one   => '{n} needs a look',
        other => '{n} need a look',
    ),

    'deck.so-many-done' =>
        '{done} done',

    # Said in the header, and of a set of runs, when not one reported a cost.
    'deck.no-cost-reported' =>
        'no cost reported',

    # The view in force, when it is not every run.
    'deck.showing-only' =>
        'showing {view}',

    # The header ends on this when no run waits and none went wrong.
    'deck.nothing-waits-on-you' =>
        'nothing waits on you',

    # ---- where the runs would be (Deck/Frame)

    # There are runs, and the view in force hides them all.
    'deck.none-of-these-right-now' =>
        'No {view} right now.  /view all shows every run.',

    # No run has been started on this machine yet.
    'deck.no-runs-yet' =>
        'No runs yet.  /start <agent> <request...> begins one; it keeps going when you close this screen.',

    # The same, on a screen too small for more.
    'deck.no-runs-yet-on-the-strip' =>
        'No runs yet.  /start begins one.',

    # ---- a run's own line (Deck/Frame, Deck/Detail)

    # Where a run's work came from, when another system issued it.
    'deck.from-where' =>
        'from {origin}',

    # The harness a run is on, by the name people know it by.
    'deck.on-the-harness' =>
        'on {harness}',

    # ---- the lens on a harness (Deck/Detail)

    # Beside a harness's name: whether it is installed on this machine.
    'deck.harness-is-here' =>
        '  · here',

    'deck.harness-is-not-here' =>
        '  · not here',

    # ---- the lens on an agent (Deck/Detail)

    'deck.so-many-next' =>
        '{next} next',

    # How often a person corrected or rejected its work, of the runs judged.
    'deck.stepped-in-on' =>
        'on {stepped-in} of the {judged} runs an outcome counted',

    # One measure of its last 30 days against the 30 before: which way it
    # went, the two figures, and how many runs each stands on.
    'deck.measured-against-before' =>
        '{measure} {arrow} {before} to {now} ({runs-before} and {runs-now} runs), {group}',

    # One harness an agent has run on: how many runs, and how many finished.
    'deck.harness-tally' =>
        '{harness} {runs}, {finished} finished',

    # ---- a set of runs, summed in a line (Deck/Evidence)

    'deck.so-many-runs' => %(
        one   => '{n} run',
        other => '{n} runs',
    ),

    'deck.so-many-finished' =>
        '{finished} finished',

    'deck.the-median-time' =>
        'median {time}',

    # The cost reported, and on how many of the runs it was.
    'deck.cost-reported-on' =>
        '{money} reported on {priced-runs}',

    # What people said of the runs, each kind with its count.
    'deck.so-many-accepted' =>
        '{runs} accepted',

    'deck.so-many-corrected' =>
        '{runs} corrected',

    'deck.so-many-rejected' =>
        '{runs} rejected',

    # The runs nobody has said anything of.
    'deck.so-many-not-said' =>
        '{runs} not said',

    # An agent has worked in places, and no lesson there is for it.
    'deck.no-lessons-yet-there' =>
        'none yet, in the places it worked',

    # An agent's lessons by where each stands, and in how many places.
    'deck.lessons-kept' =>
        '{lessons} kept',

    'deck.lessons-on-trial' =>
        '{lessons} on trial',

    'deck.lessons-reverted' =>
        '{lessons} reverted',

    'deck.in-so-many-places' => %(
        one   => 'in {n} place',
        other => 'in {n} places',
    ),

    # ---- how a run ended (Deck/Evidence)

    # A run that ended with a question for the person says so first.
    'deck.it-needs-you' =>
        '◧ NEEDS YOU',

    'deck.nothing-goes-on-until-you-answer' =>
        'nothing goes on until you answer; [1] answers it',

    # A finished run: what its receipt is.
    'deck.receipt-signed' =>
        '✓ receipt, signed',

    'deck.receipt-unsigned' =>
        '· receipt, unsigned',

    # What the agent said of its own work: its word, never proof.
    'deck.the-agent-said-of-it' =>
        '  {agent} said: {said}',

    # Under a receipt too long for the window: where all of it is.
    'deck.all-of-the-receipt' =>
        'all of it: 321 receipt show {short}  ·  e puts it away',

    # ---- a run's evidence, row by row (Deck/Evidence)

    'deck.evidence-heading' =>
        'EVIDENCE',

    'deck.harness-not-chosen-yet' =>
        'not chosen yet',

    'deck.held-to-by-policy' =>
        '{held}, by policy',

    'deck.so-many-tool-calls' => %(
        one   => '{n} call',
        other => '{n} calls',
    ),

    # A cost is always said with whose word it is.
    'deck.cost-as-the-harness-reported' =>
        '{cost}, as the harness reported it',

    'deck.no-cost-reported-yet' =>
        'none reported yet',

    'deck.not-reported' =>
        'not reported',

    # The lessons a run was started with: advice, and no more than that.
    'deck.lessons-given-as-advice' =>
        '{lessons}, given as advice',

    # What a person said of a run that ended, and who said it.
    'deck.outcome-said-by' =>
        '{outcome}, said by {by}',

    # Nobody has said yet: the command that says it.
    'deck.outcome-not-yet-said' =>
        'not yet said: 321 outcome {short} accepted',

    # The processes below a run's host.
    'deck.so-many-processes' => %(
        one   => '{n} process',
        other => '{n} processes',
    ),

    'deck.no-control-open' =>
        'none open',

    # A run's receipt: written, or why there is none.
    'deck.receipt-written-by-the-runtime' =>
        'written by the runtime',

    'deck.no-receipt-but-ended-json' =>
        'none; ended.json has the basis',

    'deck.no-receipt-yet' =>
        'not yet',

    # ---- the terrain: operations and steps (Deck/Terrain)

    # With no operation in sight, the view says what a step is and how to
    # begin one.
    'deck.no-operations-here-yet' =>
        'No operations here yet.  A step is where agents leave what they found, for the next to build on:',

    'deck.how-to-begin-an-operation' =>
        '321 operations new NAME   then   321 operations step NAME "what it is for"',

    'deck.how-to-run-on-a-step' =>
        '321 --step NAME/1 <agent> <request...>   runs on it, told its dossier',

    # At a glance, over the list: what is done, in hand and next, and what
    # needs the person.
    'deck.glance-done' =>
        '■ {steps} done',

    'deck.glance-in-hand' =>
        '▣ {steps} in hand',

    'deck.glance-next' =>
        '□ {steps} next',

    'deck.glance-needs-you' => %(
        zero  => 'nothing needs you',
        one   => '◧ {n} needs you',
        other => '◧ {n} need you',
    ),

    # The last row of a list longer than its room.
    'deck.more-rows-below' =>
        '↓ {rows} more',

    # Beside an operation's name, when it is an agent's own.
    'deck.a-personal-operation' =>
        'personal',

    'deck.an-agents-own' =>
        '{agent}\'s own',

    # ---- the dossier of the step under the lens (Deck/Terrain)

    'deck.dossier-could-not-be-read' =>
        'its dossier could not be read',

    # Beside IZ4, at the centre: what the step's run is told of the promises.
    'deck.iz4-promises-told-whole' =>
        'the project\'s promises, told whole on every run',

    'deck.no-iz4-foundation-alone' =>
        'no IZ4 in this place: the foundation alone',

    # What the step is for, and the operation it is a step of.
    'deck.the-step-is-for' =>
        'for   {objective}',

    # Under a list that shows only its first few.
    'deck.and-so-many-more' =>
        '  … {more} more',

    'deck.nothing-earlier-bears-on-it' =>
        '  nothing earlier bears on it',

    'deck.now-heading' =>
        'NOW',

    # What a step that needs the person last said: its question, or its words.
    'deck.the-step-asks' =>
        '    asks: {said}',

    'deck.the-step-said' =>
        '    said: {said}',

    'deck.o-opens-its-report' =>
        '    o opens {address}',

    'deck.also-in-flight-here' =>
        '  also in flight here: {steps}',

    'deck.nothing-waits-on-it' =>
        '  nothing waits on it',

    # How much was left out of the dossier, counted by why.
    'deck.left-out-of-the-dossier' =>
        'left out {left-out}: {by-why}',

    'deck.left-out-in-a-digest' =>
        'in a digest',

    'deck.left-out-superseded' =>
        'superseded',

    'deck.left-out-over-the-budget' =>
        'over the budget',

    # ---- the 3 2 1: what is offered (Deck/Choices)

    # With no run under the lens there is one thing to do.
    'deck.start-an-agent-on-something' =>
        'Start an agent on something',

    # In the flow, with the lens on an agent.
    'deck.every-agents-runs' =>
        'Every agent\'s runs',

    'deck.only-their-runs' =>
        'Only {agent}\'s runs',

    'deck.start-them-on-something' =>
        'Start {agent} on something',

    # For the run under the lens, by how it stands.
    'deck.back-to-every-line' =>
        'Back to every line',

    'deck.put-the-evidence-away' =>
        'Put the evidence away',

    'deck.see-the-evidence' =>
        'See the evidence',

    'deck.hold-it' =>
        'Hold it',

    'deck.carry-on' =>
        'Carry on',

    'deck.start-it-now' =>
        'Start it now',

    'deck.stop-it' =>
        'Stop it',

    'deck.run-it-again' =>
        'Run it again',

    'deck.force-stop-it' =>
        'Force stop it',

    'deck.watch-them-alone' =>
        'Watch {agent} alone',

    'deck.start-them-on-something-new' =>
        'Start {agent} on something new',

    'deck.answer-them' =>
        'Answer {agent}',

    'deck.ask-them-for-more' =>
        'Ask {agent} for more',

    # A run that said what it needs: again, with that and nothing else.
    'deck.run-it-again-with' =>
        'Run it again with {more}',

    # ---- the 3 2 1: what is said back (Deck/Choices)

    # A choice that begins a line for the person to finish.
    'deck.say-it-to' =>
        'say it to {agent}; Enter sends',

    'deck.say-what-it-should-do' =>
        'say what it should do; Enter starts it',

    'deck.their-runs-alone' =>
        '{agent}\'s runs alone   [esc] every agent\'s',

    'deck.every-agents-runs-again' =>
        'every agent\'s runs',

    # ---- the slash palette and its hint (Deck/Slash)

    # The palette, when nothing matches what was typed after the slash.
    'deck.no-command-is-like' =>
        'no command here is like \'{typed}\'; /help lists them',

    # The hint under it, for the same.
    'deck.nothing-is-like' =>
        'nothing here is like \'/{word}\'; Esc closes   /help lists every word',

    # The keys of the palette, after the command the lens is on.
    'deck.palette-keys' =>
        '   [↑↓] choose   [tab] complete   [enter] do it   [esc] close',

    # What a key will do next, at the end of a hint.
    'deck.tab-completes' =>
        'Tab completes',

    'deck.enter-does-it' =>
        'Enter does it',

    # An agent being named: nobody here begins that way.
    'deck.no-agent-begins' =>
        'no agent here begins \'{typed}\'; 321 agents lists them',

    # The name is whole: what to type after it.
    'deck.then-what-it-should-do' =>
        'then what it should do',

    'deck.no-word-starts' =>
        'no word starts \'/{word}\'; /help lists them',

    # ---- a slash command, run (Deck/Slash)

    # A native command's answer is being read, or a step's report or dossier.
    'deck.reading-it' =>
        'reading {title}…',

    # The sheet's two titles in the operations view.
    'deck.its-report-title' =>
        'its report',

    'deck.why-title' =>
        'why',

    # Asked for a step's report or its why, where there is none to show.
    'deck.no-report-from-this-step' =>
        'this step has left no report yet',

    'deck.the-lens-is-on-no-step' =>
        'the lens is on no step',

    # On the sheet, in place of an answer that never came.
    'deck.it-did-not-finish' =>
        'it did not finish: {why}',

    # The foot of the sheet, and where the rest is when it was cut.
    'deck.any-key-closes-this' =>
        'Any key closes this.',

    'deck.all-of-it-at-the-shell' =>
        '   all of it: 321 {words}',

    # An agent command: a run of the agent is being started, then has been.
    'deck.starting-on-the-command' =>
        'starting {agent} on /{command}…',

    # ---- the field and the foot (Deck/Frame)

    # An empty prompt says what it is for.
    'deck.what-it-should-do-here' =>
        'what {agent} {short} should do, or / for a word',

    # Rows of a long draft scrolled out of sight are counted.
    'deck.so-many-rows-above' =>
        ' +{rows} above ',

    # The keys, while an agent is being named.
    'deck.keys-while-naming-an-agent' =>
        '[tab] completes the name   [enter] send',

    # ---- the actions on a run, as they are offered (Deck/Actions)

    # Each action: what it is called, then what choosing it does.
    'deck.action-new-run' => (
        'New run',
        'start an agent on something; it keeps going when you leave',
    ),

    'deck.action-follow-live' => (
        'Follow live',
        'scroll to the newest line and stay there',
    ),

    'deck.action-leave' => (
        'Leave',
        'close Mission Control; every run keeps going',
    ),

    'deck.action-hold' => (
        'Hold',
        'ends the current step now and waits; Resume continues the conversation',
    ),

    'deck.action-stop' => (
        'Stop',
        'ends this run; the others keep running',
    ),

    'deck.action-resume' => (
        'Resume',
        'continues the conversation where it was held',
    ),

    'deck.action-go-now' => (
        'Go now',
        'starts it now, ahead of its turn',
    ),

    'deck.action-stop-queued' => (
        'Stop',
        'ends it before it starts; nothing will have run',
    ),

    'deck.action-run-again' => (
        'Run again',
        'a new run of this request, with its own budget; this one stays as it ended',
    ),

    'deck.action-force-stop' => (
        'Force stop',
        'stops its host and everything below it, checked by process identity',
    ),

    # ---- a control sent to a run (Deck/Actions, Deck/Line)

    # The reason a control carries, so the run's record says where it came from.
    'deck.asked-from-mission-control' =>
        '{kind} from Mission Control',

    # A control or a steer that could not be written to the run.
    'deck.not-sent' =>
        'not sent: {why}',

    'deck.force-stopped' =>
        'force stopped {short}: {signalled} processes signalled',

    'deck.force-not-needed' =>
        'not needed: {why}',

    # A run that cannot be run again just now, and why.
    'deck.not-now' =>
        'not now: {why}',

    # A run that could not be started, and why.
    'deck.not-started' =>
        'not started: {why}',

    # The run again has begun: a new run, on the harness named if one was.
    'deck.started-again' =>
        'started {new-short}, again of {short}; it has its own budget',

    # The same, where a harness was picked for it.
    'deck.started-again.on-a-harness' =>
        'started {new-short}, again of {short} on {harness}; it has its own budget',

    # ---- a typed line (Deck/Line)

    'deck.no-run-is-selected' =>
        'no run is selected',

    'deck.no-run-is-selected-start-one' =>
        'no run is selected; /start begins one',

    # Words for a run still waiting its turn.
    'deck.kept-for-its-turn' =>
        'kept; it gets your words when its turn comes',

    'deck.starting-the-agent' =>
        'starting {agent}…',

    'deck.started-the-agent' =>
        'started {agent} {short}; it keeps going when you leave',

    'deck.asking-the-agent' =>
        'asking {agent}…',

    'deck.not-asked' =>
        'not asked: {why}',

    'deck.goes-on-from' =>
        '{agent} {new-short} goes on from {short}; it answers here',

    # ---- the view, said back (Deck/Actions, Deck/Line)

    'deck.evidence-is-shown' =>
        'the evidence for the job under the cursor',

    'deck.evidence-is-put-away' =>
        'the evidence is put away',

    # The runs a view shows, of all there are.
    'deck.showing-so-many' =>
        'showing {view}: {shown} of {of}',

    # ---- finding a line, and a run (Deck/Actions)

    'deck.type-what-to-look-for' =>
        'type what to look for',

    # Which match the lens is on, and when that line was said.
    'deck.match-found' =>
        'match {nth} of {of}, {at}',

    # Past the oldest match, the find starts again.
    'deck.back-to-the-newest' =>
        '; back to the newest',

    'deck.no-run-ends-in' =>
        'no run here ends in \'{ref}\'',

    # ---- a draft written in an editor (Deck)

    'deck.editor-did-not-finish' =>
        'the editor did not finish: {why}',

    # Why, when the editor itself ended badly.
    'deck.editor-ended-with' =>
        '{editor} ended {exit-code}',

    'deck.nothing-was-written' =>
        'nothing was written',

    'deck.written-enter-sends-it' =>
        'written; Enter sends it',

    # ---- a please-fix-this note (Deck)

    # A note is said noted only once it is written down.
    'deck.noted-for-fixing' =>
        'noted for fixing · {file}',

    'deck.note-could-not-be-written' =>
        'the note could not be written to {file}: {why}',

    # In the note, where the person said pft and nothing else.
    'deck.nothing-more-said' =>
        '(nothing more)',

    # ---- when something goes wrong (Deck)

    'deck.that-went-wrong' =>
        'that went wrong: {why}; {log} has the detail',

    'deck.screen-could-not-be-drawn' =>
        'the screen could not be drawn: {why}; {log} has the detail',

    # ---- leaving (Deck)

    # The next step, when runs are still going.
    'deck.come-back-to-them' =>
        'come back to them',

    # The demo's first line where it stands in for a run: someone asked for
    # Hal, and no agent of that name is set up here.
    'deck.the-demo-stands-in-for-hal' =>
        'No agent called hal is set up here, so this is the demo: no agent runs. Hal goes out on your words.',

    # ---- the screen's own log (Deck and its modules)

    'deck.log-welcome-ended-by-a-key' =>
        'welcome ended by a key at {ms}ms',

    'deck.log-welcome-played-out' =>
        'welcome played to its end',

    # A key, and what the person saw change, where anything did.
    'deck.log-key' =>
        'key {name}',

    # The same, where the key changed what is shown.
    'deck.log-key.now-seen' =>
        'key {name} → {now-seen}',

    # A paste is named by its length alone.
    'deck.a-paste-of' =>
        'paste of {characters} characters',

    'deck.log-error-after-key' =>
        "error after key \{name\}: \{message\}\n\{backtrace\}",

    'deck.log-error-drawing' =>
        "error drawing \{cols\}x\{rows\}: \{message\}\n\{backtrace\}",

    'deck.log-line-word' =>
        'line: {word}',

    'deck.log-line-length' =>
        'line: {characters} characters',

    'deck.log-choice' =>
        'choice {n}: {label}',

    'deck.log-sheet' =>
        'sheet {title}',

    'deck.log-help-shown' =>
        'help shown',

    'deck.log-pft-noted' =>
        'pft noted',

    'deck.log-editor' =>
        'editor: {editor}',

    'deck.log-resized' =>
        'resize {cols}x{rows}',

    'deck.log-left' =>
        'leave, {still-going} still going',

    'deck.log-left-the-demo' =>
        'leave the demo',

    # ---- the header: how the crew stands (Deck/Frame)

    # What every run here reported it cost, added up; never an estimate.
    'deck.cost-reported-in-all' =>
        '${usd} reported',

    # ---- the lens on a harness (Deck/Detail)

    # How many runs a harness has at work, and how many it has had today.
    'deck.runs-at-work-on-it' => %(
        one   => '{n} run at work',
        other => '{n} runs at work',
    ),

    # The same, with how many ran on it today.
    'deck.runs-at-work-on-it.today' => %(
        one   => '{n} run at work · {today} today',
        other => '{n} runs at work · {today} today',
    ),

    # The last row: the command that says what the harness can and cannot do.
    'deck.more-on-the-harness' =>
        'more: 321 harness can {adapter}',

    # ---- the lens on an agent (Deck/Detail)

    'deck.so-many-at-work' =>
        '{at-work} at work',

    'deck.so-many-at-work.nothing' =>
        'nothing at work',

    # ---- a run's evidence, row by row (Deck/Evidence)

    # A run's harness; asked for, until the run itself has said which it got.
    'deck.the-harness-it-is-on.asked-for' =>
        '{harness}, asked for',

    # A run's host: its process, and how long since it was last heard from.
    'deck.the-host-in-words' =>
        'pid {pid}',

    # The same, with how long ago its heart last beat.
    'deck.the-host-in-words.heartbeat' =>
        'pid {pid}, heartbeat {heartbeat-age}s ago',

    # The run has no host yet.
    'deck.the-host-in-words.not-started' =>
        'not started yet',

    # Where the work came from, when no other system issued it.
    'deck.started-here' =>
        'started here',

    'deck.started-here.in-mission-control' =>
        'started here, in Mission Control',

    # How much a run has said, and how much of it is only in its events.
    'deck.so-many-log-lines' => %(
        one   => '{n} line',
        other => '{n} lines',
    ),

    # The same, where some lines are only in the run's events.
    'deck.so-many-log-lines.dropped' => %(
        one   => '{n} line, {dropped} only in events.jsonl',
        other => '{n} lines, {dropped} only in events.jsonl',
    ),

    # ---- the terrain: operations and steps (Deck/Terrain)

    # Where a step stands, in a word or two, at the right of its row.  A step
    # that failed, or whose report says something else, says its status.
    'deck.step-stands.open' =>
        'no report yet',

    'deck.step-stands.in-hand' =>
        'in hand',

    'deck.step-stands.due' =>
        'due',

    'deck.step-stands.scheduled' =>
        'scheduled',

    'deck.step-stands.blocked' =>
        'waits on a step',

    'deck.step-stands.held' =>
        'held',

    'deck.step-stands.done' =>
        'done',

    'deck.step-stands.no-change' =>
        'no change',

    'deck.step-stands.waits' =>
        'waits on you',

    'deck.step-stands.stopped' =>
        'stopped',

    # ---- the dossier of the step under the lens (Deck/Terrain)

    'deck.the-step-is-on' =>
        'on    {operation}',

    # The same, where the operation has a title.
    'deck.the-step-is-on.title' =>
        'on    {operation} · {title}',

    # DONE: how much of what was done the step takes in.  The tokens are an
    # estimate, and the heading says so.
    'deck.what-was-taken-in' =>
        'DONE  {reports} of {considered} reports{digests} · {tokens} tokens, an estimate',

    # Added where digests were taken in too.
    'deck.what-was-taken-in.digests' => %(
        one   => ' and a digest',
        other => ' and {n} digests',
    ),

    # NOW: the run that has the step, and the harness it is on.
    'deck.a-run-has-it-in-hand' =>
        '  ▣ {who} {short}, in hand',

    # The same, with the harness it runs on.
    'deck.a-run-has-it-in-hand.on-a-harness' =>
        '  ▣ {who} {short} on {harness}, in hand',

    # What stands for the agent where the run names none.
    'deck.a-run-has-it-in-hand.a-run' =>
        'a run',

    # NEXT: what waits on the step.  Care is not authority, so the heading
    # says what the list is for.
    'deck.what-comes-next-heading' =>
        'NEXT',

    'deck.what-comes-next-heading.something-waits' =>
        'NEXT   to understand, not to do unless asked',

    # ---- the 3 2 1: what is said back (Deck/Choices)

    'deck.watching-it-alone' =>
        '{run} alone   Esc for every line',

    # ---- a slash command, run (Deck/Slash)

    'deck.started-on-the-command' =>
        'started {agent} {short} on /{command}; it keeps going when you leave',

    # The same, with what the command asks to be granted.
    'deck.started-on-the-command.asking' =>
        'started {agent} {short} on /{command}, asking for {requires}; it keeps going when you leave',

    # ---- the actions on a run, as they are offered (Deck/Actions)

    # The action that goes on to the next view, and the view in force now.
    'deck.action-show-view' => (
        'Show {next-view}',
        'the deck shows {view-now} now',
    ),

    # ---- a control sent to a run (Deck/Actions, Deck/Line)

    # A control is requested, never said done: the run's own evidence says that.
    'deck.control-requested' =>
        '{kind} requested for {run}',

    # The same thing said at the shell, for a person learning the words.
    'deck.the-same-at-the-shell' =>
        ' · CLI: 321 {verb} {short}',

    # The same, with the rest of what was typed.
    'deck.the-same-at-the-shell.rest' =>
        ' · CLI: 321 {verb} {short} {rest}',

    # A stop is asked about first, and the question says who keeps running.
    'deck.stop-it-question' =>
        'Stop {run}?',

    # The same, naming the runs that carry on.
    'deck.stop-it-question.others' => %(
        one   => 'Stop {run}? {who} keeps running.',
        other => 'Stop {run}? {who} keep running.',
    ),

    # Where more than three carry on, the first three and the rest.
    'deck.stop-it-question.and-others' =>
        '{who} and others',

    'deck.force-stop-question' =>
        'Force stop {run}? Its processes are killed, checked by identity.',

    'deck.force-stop-in-progress' =>
        'force stop of {run} in progress',

    # ---- a typed line (Deck/Line)

    'deck.now-on-the-run' =>
        'on {run}',

    'deck.run-has-been-lost' =>
        '{run} has been lost; /restart runs its request again',

    # A control said of a run it does not fit: nothing is sent.
    'deck.nothing-to-hold' =>
        '{run} is not running; nothing to hold',

    'deck.run-is-not-held' =>
        '{run} is not held',

    'deck.run-has-already-ended' =>
        '{run} has already ended',

    # Words to an agent whose run has ended begin its next run.
    'deck.run-names-no-agent' =>
        '{run} has ended; its run names no agent to ask',

    # ---- the view, said back (Deck/Actions, Deck/Line)

    # What a layout shows and the keys that walk it, said as it is chosen.
    'deck.what-the-view-shows.flow' =>
        'the flow: agents, harnesses at work, done   the arrows walk it all',

    'deck.what-the-view-shows.lines' =>
        'a line for each agent: done, now, next   ←→ through time   ↑↓ between agents   /view flow, /view'
            ~ ' table',

    'deck.what-the-view-shows.terrain' =>
        'operations and steps, and the dossier of the step under the lens   [enter] why   [o] its report'
            ~ '   /view flow',

    'deck.what-the-view-shows.table' =>
        'a row for each run   /view flow, /view lines',

    # ---- finding a line, and a run (Deck/Actions)

    'deck.no-line-says' =>
        'no line of {run} says \'{words}\'',

    # ---- leaving (Deck)

    # Said at the shell once the screen is given back.
    'deck.left-mission-control' => %(
        one   => '{icon} 321 tui: left Mission Control; {n} run still going',
        other => '{icon} 321 tui: left Mission Control; {n} runs still going',
    ),

    # The same, where nothing is running.
    'deck.left-mission-control.nothing' =>
        '{icon} 321 tui: left Mission Control; nothing is running',

    # The demo, as it ends: the last words are its story's own.
    'deck.the-demo-is-over' =>
        '{icon} 321 tui demo: {when-it-ends}',

    # ---- the screen's own log (Deck and its modules)

    # What Mission Control writes in its log of a session, a line a moment.
    # What a person typed is never in it: only a word, or how long it was.
    'deck.log-opened' =>
        'open {cols}x{rows}, {runs} runs',

    # The same, with the run the lens is on.
    'deck.log-opened.focus' =>
        'open {cols}x{rows}, {runs} runs, on {focus}',

    'deck.log-welcome' =>
        'welcome',

    'deck.log-welcome.still' =>
        'welcome, still',
;

#| The English catalogue of the part 'deck': each key, and its words.
sub deck-in-english(--> Hash) is export { %in-english }
