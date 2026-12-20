# Copyright Nige Ltd. Author: Nigel Hamilton.
# What Mission Control says, in its own words.  The sentences of the whole
# screen live here, apart from the logic that chooses them, so they can be
# read and rewritten as writing.  The modules under lib/Do321/Deck/ and the
# loop in lib/Do321/Deck.rakumod decide which one is said, and when: each
# heading below names the part of the screen that speaks, and the module
# that chooses.  A sentence with something in it is a sub named for the
# moment it is said; a sentence that never changes is a constant.
#
# The help's words are the table in lib/Do321/Deck/Help.rakumod, and the
# welcome's are the constants at the head of lib/Do321/Deck/Welcome.rakumod.
#
# This module uses no Deck module, so every one of them may use it.  A run
# is handed over as Mission Control holds it (its .name and its .short are
# read), and anything else as the finished piece.
unit module Do321::Deck::Words;

use Do321::Screen::Look;

#| A run as every sentence names it: its agent, then the end of its id.
my sub the-run($run --> Str) { "{$run.name} {$run.short}" }

# ------------------------------------------------------------ the header: how the crew stands (Deck/Frame)

#| The header begins with how many runs are going.
sub so-many-active($active --> Str) is export { "$active active" }

#| Runs that ended asking the person something.  The header and the lens
#| on an agent both say it.
sub so-many-wait-on-you($waiting --> Str) is export { "$waiting wait{$waiting == 1 ?? 's' !! ''} on you" }

#| Runs that were lost or failed.
sub so-many-need-a-look($bad --> Str) is export { "$bad need{$bad == 1 ?? 's' !! ''} a look" }

sub so-many-done($done --> Str) is export { "$done done" }

#| What every run here reported it cost, added up; never an estimate.
sub cost-reported-in-all($usd --> Str) is export { sprintf('$%.2f reported', $usd) }

#| Said in the header, and of a set of runs, when not one reported a cost.
constant NO-COST-REPORTED is export = 'no cost reported';

#| The view in force, when it is not every run.
sub showing-only(Str $view --> Str) is export { "showing $view" }

#| The header ends on this when no run waits and none went wrong.
constant NOTHING-WAITS-ON-YOU is export = 'nothing waits on you';

# ------------------------------------------------------------ where the runs would be (Deck/Frame)

#| There are runs, and the view in force hides them all.
sub none-of-these-right-now(Str $view --> Str) is export { "No $view right now.  /view all shows every run." }

#| No run has been started on this machine yet.
constant NO-RUNS-YET is export =
    'No runs yet.  /start <agent> <request...> begins one; it keeps going when you close this screen.';

#| The same, on a screen too small for more.
constant NO-RUNS-YET-ON-THE-STRIP is export = 'No runs yet.  /start begins one.';

# ------------------------------------------------------------ a run's own line (Deck/Frame, Deck/Detail)

#| Where a run's work came from, when another system issued it.
sub from-where($origin --> Str) is export { "from $origin" }

#| The harness a run is on, by the name people know it by.
sub on-the-harness($harness --> Str) is export { "on $harness" }

# ------------------------------------------------------------ the lens on a harness (Deck/Detail)

#| Beside a harness's name: whether it is installed on this machine.
constant HARNESS-IS-HERE     is export = '  · here';
constant HARNESS-IS-NOT-HERE is export = '  · not here';

#| How many runs a harness has at work, and how many it has had today.
sub runs-at-work-on-it($at-work, $today --> Str) is export {
    "$at-work run{$at-work == 1 ?? '' !! 's'} at work" ~ ($today ?? " · $today today" !! '');
}

#| The last row: the command that says what the harness can and cannot do.
sub more-on-the-harness($adapter --> Str) is export { "more: 321 harness can $adapter".trim }

# ------------------------------------------------------------ the lens on an agent (Deck/Detail)

sub so-many-at-work($at-work --> Str) is export { $at-work ?? "$at-work at work" !! 'nothing at work' }

sub so-many-next($next --> Str) is export { "$next next" }

#| How often a person corrected or rejected its work, of the runs judged.
sub stepped-in-on($stepped-in, $judged --> Str) is export {
    "on $stepped-in of the $judged runs an outcome counted";
}

#| One measure of its last 30 days against the 30 before: which way it
#| went, the two figures, and how many runs each stands on.
sub measured-against-before($measure, $arrow, $before, $now, $runs-before, $runs-now, $group --> Str) is export {
    "$measure $arrow $before to $now ($runs-before and $runs-now runs), $group";
}

#| One harness an agent has run on: how many runs, and how many finished.
sub harness-tally($harness, $runs, $finished --> Str) is export { "$harness $runs, $finished finished" }

# ------------------------------------------------------------ a set of runs, summed in a line (Deck/Evidence)

sub so-many-runs($runs --> Str) is export { "$runs run{$runs == 1 ?? '' !! 's'}" }

sub so-many-finished($finished --> Str) is export { "$finished finished" }

sub the-median-time($time --> Str) is export { "median $time" }

#| The cost reported, and on how many of the runs it was.
sub cost-reported-on($money, $priced-runs --> Str) is export { "$money reported on $priced-runs" }

#| What people said of the runs, each kind with its count.
sub so-many-accepted($runs --> Str)  is export { "$runs accepted" }
sub so-many-corrected($runs --> Str) is export { "$runs corrected" }
sub so-many-rejected($runs --> Str)  is export { "$runs rejected" }

#| The runs nobody has said anything of.
sub so-many-not-said($runs --> Str) is export { "$runs not said" }

#| An agent has worked in places, and no lesson there is for it.
constant NO-LESSONS-YET-THERE is export = 'none yet, in the places it worked';

#| An agent's lessons by where each stands, and in how many places.
sub lessons-kept($lessons --> Str)     is export { "$lessons kept" }
sub lessons-on-trial($lessons --> Str) is export { "$lessons on trial" }
sub lessons-reverted($lessons --> Str) is export { "$lessons reverted" }

sub in-so-many-places($places --> Str) is export { "in $places place{$places == 1 ?? '' !! 's'}" }

# ------------------------------------------------------------ how a run ended (Deck/Evidence)

#| A run that ended with a question for the person says so first.
constant IT-NEEDS-YOU                     is export = '◧ NEEDS YOU';
constant NOTHING-GOES-ON-UNTIL-YOU-ANSWER is export = 'nothing goes on until you answer; [1] answers it';

#| A finished run: what its receipt is.
constant RECEIPT-SIGNED   is export = '✓ receipt, signed';
constant RECEIPT-UNSIGNED is export = '· receipt, unsigned';

#| What the agent said of its own work: its word, never proof.
sub the-agent-said-of-it($agent, $said --> Str) is export { "  $agent said: $said" }

#| Under a receipt too long for the window: where all of it is.
sub all-of-the-receipt($short --> Str) is export { "all of it: 321 receipt show $short  ·  e puts it away" }

# ------------------------------------------------------------ a run's evidence, row by row (Deck/Evidence)

constant EVIDENCE-HEADING is export = 'EVIDENCE';

#| A run's harness; asked for, until the run itself has said which it got.
sub the-harness-it-is-on($harness, :$asked-for --> Str) is export {
    $harness ~ ($asked-for ?? ', asked for' !! '');
}

constant HARNESS-NOT-CHOSEN-YET is export = 'not chosen yet';

sub held-to-by-policy($held --> Str) is export { $held ~ ', by policy' }

sub so-many-tool-calls($calls --> Str) is export { many-of($calls, 'call') }

#| A cost is always said with whose word it is.
sub cost-as-the-harness-reported($cost --> Str) is export { "$cost, as the harness reported it" }

constant NO-COST-REPORTED-YET is export = 'none reported yet';
constant NOT-REPORTED         is export = 'not reported';

#| The lessons a run was started with: advice, and no more than that.
sub lessons-given-as-advice(@lessons --> Str) is export { @lessons.join(', ') ~ ', given as advice' }

#| What a person said of a run that ended, and who said it.
sub outcome-said-by($outcome, $by --> Str) is export { "$outcome, said by $by" }

#| Nobody has said yet: the command that says it.
sub outcome-not-yet-said($short --> Str) is export { 'not yet said: 321 outcome ' ~ $short ~ ' accepted' }

#| A run's host: its process, and how long since it was last heard from.
sub the-host-in-words($pid, $heartbeat-age --> Str) is export {
    return 'not started yet' unless $pid;
    "pid $pid" ~ ($heartbeat-age >= 0 ?? ", heartbeat {$heartbeat-age}s ago" !! '');
}

#| The processes below a run's host.
sub so-many-processes($processes --> Str) is export { "$processes process{$processes == 1 ?? '' !! 'es'}" }

#| Where the work came from, when no other system issued it.
sub started-here($in-mission-control --> Str) is export {
    'started here' ~ ($in-mission-control ?? ', in Mission Control' !! '');
}

constant NO-CONTROL-OPEN is export = 'none open';

#| A run's receipt: written, or why there is none.
constant RECEIPT-WRITTEN-BY-THE-RUNTIME is export = 'written by the runtime';
constant NO-RECEIPT-BUT-ENDED-JSON      is export = 'none; ended.json has the basis';
constant NO-RECEIPT-YET                 is export = 'not yet';

#| How much a run has said, and how much of it is only in its events.
sub so-many-log-lines($lines, $dropped --> Str) is export {
    many-of($lines, 'line') ~ ($dropped ?? ", $dropped only in events.jsonl" !! '');
}

# ------------------------------------------------------------ the terrain: operations and steps (Deck/Terrain)

#| Where a step stands, in a word or two, at the right of its row.  A step
#| that failed, or whose report says something else, says its status.
constant STEP-STANDS is export = %(
    open      => 'no report yet',
    in-hand   => 'in hand',
    due       => 'due',
    scheduled => 'scheduled',
    blocked   => 'waits on a step',
    held      => 'held',
    done      => 'done',
    no-change => 'no change',
    waits     => 'waits on you',
    stopped   => 'stopped',
);

#| With no operation in sight, the view says what a step is and how to
#| begin one.
constant NO-OPERATIONS-HERE-YET is export =
    'No operations here yet.  A step is where agents leave what they found, for the next to build on:';
constant HOW-TO-BEGIN-AN-OPERATION is export =
    '321 operations new NAME   then   321 operations step NAME "what it is for"';
constant HOW-TO-RUN-ON-A-STEP is export =
    '321 --step NAME/1 <agent> <request...>   runs on it, told its dossier';

#| At a glance, over the list: what is done, in hand and next, and what
#| needs the person.
sub glance-done($steps --> Str)    is export { "■ $steps done" }
sub glance-in-hand($steps --> Str) is export { "▣ $steps in hand" }
sub glance-next($steps --> Str)    is export { "□ $steps next" }

sub glance-needs-you($steps --> Str) is export {
    $steps ?? "◧ $steps {$steps == 1 ?? 'needs' !! 'need'} you" !! 'nothing needs you';
}

#| The last row of a list longer than its room.
sub more-rows-below($rows --> Str) is export { "↓ $rows more" }

#| Beside an operation's name, when it is an agent's own.
constant A-PERSONAL-OPERATION is export = 'personal';

sub an-agents-own($agent --> Str) is export { "{$agent}'s own" }

# ------------------------------------------------------------ the dossier of the step under the lens (Deck/Terrain)

constant DOSSIER-COULD-NOT-BE-READ is export = 'its dossier could not be read';

#| Beside IZ4, at the centre: what the step's run is told of the promises.
constant IZ4-PROMISES-TOLD-WHOLE is export = 'the project\'s promises, told whole on every run';
constant NO-IZ4-FOUNDATION-ALONE is export = 'no IZ4 in this place: the foundation alone';

#| What the step is for, and the operation it is a step of.
sub the-step-is-for($objective --> Str) is export { "for   $objective" }

sub the-step-is-on($operation, $title --> Str) is export {
    "on    $operation" ~ ($title ne '' ?? " · $title" !! '');
}

#| DONE: how much of what was done the step takes in.  The tokens are an
#| estimate, and the heading says so.
sub what-was-taken-in($reports, $considered, $digests, $tokens --> Str) is export {
    "DONE  $reports of $considered reports"
        ~ ($digests ?? " and {$digests == 1 ?? 'a digest' !! "$digests digests"}" !! '')
        ~ " · $tokens tokens, an estimate";
}

#| Under a list that shows only its first few.
sub and-so-many-more($more --> Str) is export { "  … $more more" }

constant NOTHING-EARLIER-BEARS-ON-IT is export = '  nothing earlier bears on it';

constant NOW-HEADING is export = 'NOW';

#| NOW: the run that has the step, and the harness it is on.
sub a-run-has-it-in-hand($who, $short, $harness --> Str) is export {
    "  ▣ {$who || 'a run'} $short" ~ ($harness ?? " on $harness" !! '') ~ ', in hand';
}

#| What a step that needs the person last said: its question, or its words.
sub the-step-asks($said --> Str) is export { "    asks: $said" }
sub the-step-said($said --> Str) is export { "    said: $said" }

sub o-opens-its-report($address --> Str) is export { "    o opens $address" }

sub also-in-flight-here(@steps --> Str) is export { "  also in flight here: {@steps.join(', ')}" }

#| NEXT: what waits on the step.  Care is not authority, so the heading
#| says what the list is for.
sub what-comes-next-heading($something-waits --> Str) is export {
    'NEXT' ~ ($something-waits ?? '   to understand, not to do unless asked' !! '');
}

constant NOTHING-WAITS-ON-IT is export = '  nothing waits on it';

#| How much was left out of the dossier, counted by why.
sub left-out-of-the-dossier($left-out, $by-why --> Str) is export { "left out $left-out: $by-why" }

constant LEFT-OUT-IN-A-DIGEST    is export = 'in a digest';
constant LEFT-OUT-SUPERSEDED     is export = 'superseded';
constant LEFT-OUT-OVER-THE-BUDGET is export = 'over the budget';

# ------------------------------------------------------------ the 3 2 1: what is offered (Deck/Choices)

#| With no run under the lens there is one thing to do.
constant START-AN-AGENT-ON-SOMETHING is export = 'Start an agent on something';

#| In the flow, with the lens on an agent.
constant EVERY-AGENTS-RUNS is export = "Every agent's runs";

sub only-their-runs($agent --> Str) is export { "Only {$agent}'s runs" }

sub start-them-on-something($agent --> Str) is export { "Start $agent on something" }

#| For the run under the lens, by how it stands.
constant BACK-TO-EVERY-LINE    is export = 'Back to every line';
constant PUT-THE-EVIDENCE-AWAY is export = 'Put the evidence away';
constant SEE-THE-EVIDENCE      is export = 'See the evidence';
constant HOLD-IT               is export = 'Hold it';
constant CARRY-ON              is export = 'Carry on';
constant START-IT-NOW          is export = 'Start it now';
constant STOP-IT               is export = 'Stop it';
constant RUN-IT-AGAIN          is export = 'Run it again';
constant FORCE-STOP-IT         is export = 'Force stop it';

sub watch-them-alone($agent --> Str) is export { "Watch $agent alone" }

sub start-them-on-something-new($agent --> Str) is export { "Start $agent on something new" }

sub answer-them($agent --> Str) is export { "Answer $agent" }

sub ask-them-for-more($agent --> Str) is export { "Ask $agent for more" }

#| A run that said what it needs: again, with that and nothing else.
sub run-it-again-with(@more --> Str) is export { "Run it again with {@more.join(', ')}" }

# ------------------------------------------------------------ the 3 2 1: what is said back (Deck/Choices)

#| A choice that begins a line for the person to finish.
sub say-it-to($agent --> Str) is export { "say it to $agent; Enter sends" }

constant SAY-WHAT-IT-SHOULD-DO is export = 'say what it should do; Enter starts it';

sub watching-it-alone($run --> Str) is export { "{the-run($run)} alone   Esc for every line" }

sub their-runs-alone($agent --> Str) is export { "{$agent}'s runs alone   [esc] every agent's" }

constant EVERY-AGENTS-RUNS-AGAIN is export = "every agent's runs";

# ------------------------------------------------------------ the slash palette and its hint (Deck/Slash)

#| The palette, when nothing matches what was typed after the slash.
sub no-command-is-like($typed --> Str) is export { "no command here is like '{$typed}'; /help lists them" }

#| The hint under it, for the same.
sub nothing-is-like($word --> Str) is export {
    "nothing here is like '/{$word}'; Esc closes   /help lists every word";
}

#| The keys of the palette, after the command the lens is on.
constant PALETTE-KEYS is export = '   [↑↓] choose   [tab] complete   [enter] do it   [esc] close';

#| What a key will do next, at the end of a hint.
constant TAB-COMPLETES is export = 'Tab completes';
constant ENTER-DOES-IT is export = 'Enter does it';

#| An agent being named: nobody here begins that way.
sub no-agent-begins($typed --> Str) is export { "no agent here begins '{$typed}'; 321 agents lists them" }

#| The name is whole: what to type after it.
constant THEN-WHAT-IT-SHOULD-DO is export = 'then what it should do';

sub no-word-starts($word --> Str) is export { "no word starts '/{$word}'; /help lists them" }

# ------------------------------------------------------------ a slash command, run (Deck/Slash)

#| A native command's answer is being read, or a step's report or dossier.
sub reading-it($title --> Str) is export { "reading {$title}…" }

#| The sheet's two titles in the operations view.
constant ITS-REPORT-TITLE is export = 'its report';
constant WHY-TITLE        is export = 'why';

#| Asked for a step's report or its why, where there is none to show.
constant NO-REPORT-FROM-THIS-STEP is export = 'this step has left no report yet';
constant THE-LENS-IS-ON-NO-STEP   is export = 'the lens is on no step';

#| On the sheet, in place of an answer that never came.
sub it-did-not-finish($why --> Str) is export { "it did not finish: $why" }

#| The foot of the sheet, and where the rest is when it was cut.
constant ANY-KEY-CLOSES-THIS is export = 'Any key closes this.';

sub all-of-it-at-the-shell($words --> Str) is export { "   all of it: 321 $words" }

#| An agent command: a run of the agent is being started, then has been.
sub starting-on-the-command($agent, $command --> Str) is export { "starting $agent on /{$command}…" }

sub started-on-the-command($agent, $short, $command, $requires --> Str) is export {
    "started $agent $short on /{$command}"
        ~ ($requires ?? ", asking for {$requires.join(', ')}" !! '')
        ~ '; it keeps going when you leave';
}

# ------------------------------------------------------------ the field and the foot (Deck/Frame)

#| An empty prompt says what it is for.
sub what-it-should-do-here($agent, $short --> Str) is export {
    "what $agent $short should do, or / for a word";
}

#| Rows of a long draft scrolled out of sight are counted.
sub so-many-rows-above($rows --> Str) is export { " +$rows above " }

#| The keys, while an agent is being named.
constant KEYS-WHILE-NAMING-AN-AGENT is export = '[tab] completes the name   [enter] send';

# ------------------------------------------------------------ the actions on a run, as they are offered (Deck/Actions)

#| Each action: what it is called, then what choosing it does.
constant ACTION-NEW-RUN     is export = ('New run', 'start an agent on something; it keeps going when you leave');
constant ACTION-FOLLOW-LIVE is export = ('Follow live', 'scroll to the newest line and stay there');
constant ACTION-LEAVE       is export = ('Leave', 'close Mission Control; every run keeps going');
constant ACTION-HOLD        is export =
    ('Hold', 'ends the current step now and waits; Resume continues the conversation');
constant ACTION-STOP        is export = ('Stop', 'ends this run; the others keep running');
constant ACTION-RESUME      is export = ('Resume', 'continues the conversation where it was held');
constant ACTION-GO-NOW      is export = ('Go now', 'starts it now, ahead of its turn');
constant ACTION-STOP-QUEUED is export = ('Stop', 'ends it before it starts; nothing will have run');
constant ACTION-RUN-AGAIN   is export =
    ('Run again', 'a new run of this request, with its own budget; this one stays as it ended');
constant ACTION-FORCE-STOP  is export =
    ('Force stop', 'stops its host and everything below it, checked by process identity');

#| The action that goes on to the next view, and the view in force now.
sub action-show-view($next-view, $view-now --> List) is export {
    ("Show $next-view", "the deck shows $view-now now");
}

# ------------------------------------------------------------ a control sent to a run (Deck/Actions, Deck/Line)

#| The reason a control carries, so the run's record says where it came from.
sub asked-from-mission-control($kind --> Str) is export { "$kind from Mission Control" }

#| A control or a steer that could not be written to the run.
sub not-sent($why --> Str) is export { "not sent: $why" }

#| A control is requested, never said done: the run's own evidence says that.
sub control-requested($kind, $run --> Str) is export { "$kind requested for {the-run($run)}" }

#| The same thing said at the shell, for a person learning the words.
sub the-same-at-the-shell($verb, $short, $rest --> Str) is export {
    " · CLI: 321 $verb $short" ~ ($rest ne '' ?? " $rest" !! '');
}

#| A stop is asked about first, and the question says who keeps running.
sub stop-it-question($run, @others --> Str) is export {
    my $who  = @others.head(3).join(', ') ~ (@others > 3 ?? ' and others' !! '');
    my $rest = @others ?? " $who keep{@others == 1 ?? 's' !! ''} running." !! '';
    "Stop {the-run($run)}?$rest";
}

sub force-stop-question($run --> Str) is export {
    "Force stop {the-run($run)}? Its processes are killed, checked by identity.";
}

sub force-stop-in-progress($run --> Str) is export { "force stop of {the-run($run)} in progress" }

sub force-stopped($short, $signalled --> Str) is export {
    "force stopped $short: $signalled processes signalled";
}

sub force-not-needed($why --> Str) is export { "not needed: $why" }

#| A run that cannot be run again just now, and why.
sub not-now($why --> Str) is export { "not now: $why" }

#| A run that could not be started, and why.
sub not-started($why --> Str) is export { "not started: $why" }

#| The run again has begun: a new run, on the harness named if one was.
sub started-again($new-short, $short, $harness --> Str) is export {
    "started $new-short, again of $short" ~ ($harness.defined ?? " on $harness" !! '') ~ '; it has its own budget';
}

# ------------------------------------------------------------ a typed line (Deck/Line)

sub now-on-the-run($run --> Str) is export { "on {the-run($run)}" }

constant NO-RUN-IS-SELECTED           is export = 'no run is selected';
constant NO-RUN-IS-SELECTED-START-ONE is export = 'no run is selected; /start begins one';

sub run-has-been-lost($run --> Str) is export {
    "{the-run($run)} has been lost; /restart runs its request again";
}

#| Words for a run still waiting its turn.
constant KEPT-FOR-ITS-TURN is export = 'kept; it gets your words when its turn comes';

sub starting-the-agent($agent --> Str) is export { "starting {$agent}…" }

sub started-the-agent($agent, $short --> Str) is export {
    "started $agent $short; it keeps going when you leave";
}

#| A control said of a run it does not fit: nothing is sent.
sub nothing-to-hold($run --> Str)       is export { "{the-run($run)} is not running; nothing to hold" }
sub run-is-not-held($run --> Str)       is export { "{the-run($run)} is not held" }
sub run-has-already-ended($run --> Str) is export { "{the-run($run)} has already ended" }

#| Words to an agent whose run has ended begin its next run.
sub run-names-no-agent($run --> Str) is export { "{the-run($run)} has ended; its run names no agent to ask" }

sub asking-the-agent($agent --> Str) is export { "asking {$agent}…" }

sub not-asked($why --> Str) is export { "not asked: $why" }

sub goes-on-from($agent, $new-short, $short --> Str) is export {
    "$agent $new-short goes on from $short; it answers here";
}

# ------------------------------------------------------------ the view, said back (Deck/Actions, Deck/Line)

#| What a layout shows and the keys that walk it, said as it is chosen.
sub what-the-view-shows($layout --> Str) is export {
    given $layout {
        when 'flow'    { 'the flow: agents, harnesses at work, done   the arrows walk it all' }
        when 'lines'   {
            'a line for each agent: done, now, next   ←→ through time   ↑↓ between agents   /view flow, /view table'
        }
        when 'terrain' {
            'operations and steps, and the dossier of the step under the lens'
                ~ '   [enter] why   [o] its report   /view flow'
        }
        default        { 'a row for each run   /view flow, /view lines' }
    }
}

constant EVIDENCE-IS-SHOWN    is export = 'the evidence for the job under the cursor';
constant EVIDENCE-IS-PUT-AWAY is export = 'the evidence is put away';

#| The runs a view shows, of all there are.
sub showing-so-many($view, $shown, $of --> Str) is export { "showing {$view}: $shown of $of" }

# ------------------------------------------------------------ finding a line, and a run (Deck/Actions)

constant TYPE-WHAT-TO-LOOK-FOR is export = 'type what to look for';

sub no-line-says($run, $words --> Str) is export { "no line of {the-run($run)} says '{$words}'" }

#| Which match the lens is on, and when that line was said.
sub match-found($nth, $of, $at --> Str) is export { "match $nth of $of, $at" }

#| Past the oldest match, the find starts again.
constant BACK-TO-THE-NEWEST is export = '; back to the newest';

sub no-run-ends-in($ref --> Str) is export { "no run here ends in '{$ref}'" }

# ------------------------------------------------------------ a draft written in an editor (Deck)

sub editor-did-not-finish($why --> Str) is export { "the editor did not finish: $why" }

#| Why, when the editor itself ended badly.
sub editor-ended-with($editor, $exit-code --> Str) is export { "$editor ended $exit-code" }

constant NOTHING-WAS-WRITTEN     is export = 'nothing was written';
constant WRITTEN-ENTER-SENDS-IT  is export = 'written; Enter sends it';

# ------------------------------------------------------------ a please-fix-this note (Deck)

#| A note is said noted only once it is written down.
sub noted-for-fixing($file --> Str) is export { "noted for fixing · $file" }

sub note-could-not-be-written($file, $why --> Str) is export {
    "the note could not be written to {$file}: $why";
}

#| In the note, where the person said pft and nothing else.
constant NOTHING-MORE-SAID is export = '(nothing more)';

# ------------------------------------------------------------ when something goes wrong (Deck)

sub that-went-wrong($why, $log --> Str) is export { "that went wrong: {$why}; $log has the detail" }

sub screen-could-not-be-drawn($why, $log --> Str) is export {
    "the screen could not be drawn: {$why}; $log has the detail";
}

# ------------------------------------------------------------ leaving (Deck)

#| Said at the shell once the screen is given back.
sub left-mission-control($still-going --> Str) is export {
    "{icon()} 321 tui: left Mission Control; "
        ~ ($still-going ?? "{many-of($still-going, 'run')} still going" !! 'nothing is running');
}

#| The next step, when runs are still going.
constant COME-BACK-TO-THEM is export = 'come back to them';

#| The demo's first line where it stands in for a run: someone asked for
#| Hal, and no agent of that name is set up here.
constant THE-DEMO-STANDS-IN-FOR-HAL is export =
    'No agent called hal is set up here, so this is the demo: no agent runs. Hal goes out on your words.';

#| The demo, as it ends: the last words are its story's own.
sub the-demo-is-over(Str $when-it-ends --> Str) is export {
    "{icon()} 321 tui demo: $when-it-ends";
}

# ------------------------------------------------------------ the screen's own log (Deck and its modules)

#| What Mission Control writes in its log of a session, a line a moment.
#| What a person typed is never in it: only a word, or how long it was.
sub log-opened($cols, $rows, $runs, $focus --> Str) is export {
    "open {$cols}x{$rows}, $runs runs{$focus ne '' ?? ', on ' ~ $focus !! ''}";
}

sub log-welcome($still --> Str) is export { 'welcome' ~ ($still ?? ', still' !! '') }

sub log-welcome-ended-by-a-key($ms --> Str) is export { "welcome ended by a key at {$ms}ms" }

constant LOG-WELCOME-PLAYED-OUT is export = 'welcome played to its end';

#| A key, and what the person saw change, where anything did.
sub log-key($name, $now-seen --> Str) is export {
    "key $name" ~ ($now-seen.defined ?? " → $now-seen" !! '');
}

#| A paste is named by its length alone.
sub a-paste-of($characters --> Str) is export { "paste of $characters characters" }

sub log-error-after-key($name, $message, $backtrace --> Str) is export {
    "error after key $name: $message\n$backtrace";
}

sub log-error-drawing($cols, $rows, $message, $backtrace --> Str) is export {
    "error drawing {$cols}x{$rows}: $message\n$backtrace";
}

sub log-line-word($word --> Str) is export { "line: $word" }

sub log-line-length($characters --> Str) is export { "line: $characters characters" }

sub log-choice($n, $label --> Str) is export { "choice $n: $label" }

sub log-sheet($title --> Str) is export { "sheet $title" }

constant LOG-HELP-SHOWN is export = 'help shown';
constant LOG-PFT-NOTED  is export = 'pft noted';

sub log-editor($editor --> Str) is export { "editor: $editor" }

sub log-resized($cols, $rows --> Str) is export { "resize {$cols}x{$rows}" }

sub log-left($still-going --> Str) is export { "leave, $still-going still going" }

constant LOG-LEFT-THE-DEMO is export = 'leave the demo';
