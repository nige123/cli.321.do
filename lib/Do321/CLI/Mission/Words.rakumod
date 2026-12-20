# Copyright Nige Ltd. Author: Nigel Hamilton.
# What Mission Control's words say at the shell: '321 tui', start, stop,
# restart, hold, resume, steer, harness can and orchestration.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing: lib/Do321/CLI/Mission.rakumod decides
# which one is said, and when.  A sentence with something in it is a sub
# named for the moment it is said; a sentence that never changes is a
# constant.  The words a program reads (a result, a phase, a record) are
# not here: they stay beside the code that a caller depends on.
unit module Do321::CLI::Mission::Words;

use Do321::Screen::Look;

# The name the program is typed by, as these sentences say it.
my constant $ME = '321';

# ---------------------------------------------------------------- a word it could not take

#| The step offered under every usage error.
constant SEE-WHAT-MISSION-CONTROL-CAN-DO is export = 'see what Mission Control can do';

#| Both pipe forms were asked for at once.
constant JSON-AND-BRIEF-ARE-TWO-FORMS is export = '--json and --brief are two forms; ask for one';

#| --trust was the last thing on the line; each option that takes a value says what it needs.
constant TRUST-NEEDS-A-FILE          is export = '--trust needs a file';
#| --workspace was the last thing on the line.
constant WORKSPACE-NEEDS-A-DIRECTORY is export = '--workspace needs a directory';
#| --harness was the last thing on the line.
constant HARNESS-NEEDS-A-NAME        is export = '--harness needs a name; 321 harness can lists them';
#| --step was the last thing on the line.
constant STEP-NEEDS-A-STEP           is export = '--step needs a step: OPERATION/STEP';

#| The first word is none of Mission Control's.
sub not-a-mission-control-word($word --> Str) is export {
    "'{$word}' is not a Mission Control word";
}

#| A hosted run was asked for where this build cannot host one.
constant HOSTED-RUNS-ARE-ON-LINUX-FOR-NOW is export =
    'Mission Control runs on Linux for now; a run in this terminal is: 321 <agent> <request>';

#| 'host' is the word a run's own host is started with: it takes the run's directory and nothing else.
constant HOST-TAKES-ONE-RUN-DIRECTORY is export = 'host takes one run directory';

# ---------------------------------------------------------------- the help

#| The summary beside the help's title.
constant RUNS-THAT-OUTLIVE-THE-TERMINAL is export = 'runs that outlive the terminal';

#| The body of '321 help tui': each word and what it does, under the title.
constant THE-HELP-LINES is export = (
    "  $ME tui                  open Mission Control (on a terminal)",
    "  $ME attach <run>         open it on one run",
    "  $ME tui --brief          every run, one record per line",
    "  $ME harness can          the harnesses an agent can run on, and what each can do",
    '',
    "  $ME start <agent> <request...>   start a run that keeps going when you leave; --harness, --isolate",
    "  $ME stop <run>           ask a run to stop; --force when its host is not answering",
    "  $ME restart <run>        run an ended run's request again, with its own budget; --harness",
    '',
    '  a run is named by its id or the last three characters of it',
    "  --brief or --json alone: the runs as records   --trust FILE: as for 321",
);

#| The help's one next step.
constant START-ONE-AND-WATCH-IT is export = 'start one and watch it';
#| Under it, a run worth typing to try that.
constant A-RUN-TO-TRY           is export = "$ME start helper tidy the README";

# ---------------------------------------------------------------- the screen that could not open

#| '321 tui' was followed by a word that is not one of its forms.
sub not-a-form-of-tui($word --> Str) is export {
    "'321 tui {$word}' is not a form of it: 321 tui, 321 tui welcome or 321 tui demo";
}

#| '321 tui demo' was followed by a word that is not one of its stories.
sub not-a-story-of-the-demo($word --> Str) is export {
    "'321 tui demo {$word}' is not a story of it: 321 tui demo, 321 tui demo christmas, "
        ~ "321 tui demo launch or 321 tui demo hal <request...>";
}

#| The full screen was asked for where this build cannot draw it.
constant THE-SCREEN-RUNS-ON-LINUX-FOR-NOW is export =
    'Mission Control runs on Linux for now; 321 tui --brief lists the runs';

#| The full screen was asked for in a pipe.
constant THE-SCREEN-NEEDS-A-TERMINAL is export =
    'Mission Control needs a terminal on both ends; in a pipe, 321 tui --brief lists the runs';

# ---------------------------------------------------------------- a run, started

#| Beside 'again of:', when the run repeats an earlier one's request.
sub again-of-the-run($run-id --> Str) is export { "{$run-id}, whose receipt is unchanged" }

#| Beside 'run:' and 'orchestration:': its id, and that it outlives the terminal.
sub keeps-going-when-you-leave(Str $id --> Str) is export {
    "{$id}, keeps going when you close this terminal";
}

#| Beside 'harness:', when the person named none.
constant THE-FIRST-HARNESS-ABLE is export = 'the first one able to enforce what the agent needs';

#| Beside 'waits:', when other runs are ahead of it in the same workspace.
sub it-waits-its-turn(Str $reason --> Str) is export { "its turn; $reason" }

#| Under 'waits:': the two ways not to wait.
sub resume-starts-it-now(Str $short --> Str) is export {
    "$ME resume {$short} starts it now; --isolate gives a run a worktree of its own";
}

#| The one next step after a run starts.
constant WATCH-IT-STEER-IT-OR-STOP-IT is export = 'watch it, steer it or stop it';

#| Beside 'workspace:', when the run works in the workspace as it stands.
sub the-workspace-as-it-stands($workspace --> Str) is export {
    $workspace ne '' ?? "{$workspace}; you commit, the agent only edits" !! 'none';
}

#| Beside 'workspace:', when the run has a worktree of its own.
sub a-worktree-of-its-own($of, $base, $path --> Str) is export {
    "a worktree of {$of} at {$base}, in {$path}";
}

#| Under it: what a worktree does not carry, and that the run never commits.
constant UNCOMMITTED-CHANGES-ARE-NOT-IN-IT is export =
    'changes not yet committed there are not in it; the run never commits';

# ---------------------------------------------------------------- restart

#| The step offered when a run that is still going is asked to run again.
constant STOP-IT-FIRST is export = 'stop it';

#| In a pipe nobody can answer the question, so the flag that answers it is named.
sub add-yes-to-start-it(Str $question --> Str) is export { "$question Add --yes to start it" }

#| The question, as it is asked at a terminal.
sub asked-yes-or-no(Str $question --> Str) is export { "$question  y/N " }

#| The person did not say yes.
constant NOTHING-WAS-STARTED is export = 'nothing was started';

# ---------------------------------------------------------------- stop

#| The reason a stop carries into the run's log.
constant STOPPED-WITH-THE-STOP-WORD is export = "stopped with $ME stop";

#| The live line while a stop is on its way and the run has not answered.
constant STOP-REQUESTED    is export = 'requested';
#| The live line once the run has said it has the stop.
constant STOP-ACKNOWLEDGED is export = 'acknowledged, the run is ending';

#| The live line itself, rewritten in place while the stop is waited for.
sub the-stop-so-far(Str $stop --> Str) is export { "  {glyph('dot')} stop $stop" }

#| The run did not say it had the stop.
constant NO-ANSWER-IN-FIVE-SECONDS is export = 'no answer from the run in 5 seconds; it may still stop';

#| The run has the stop and is still ending.
constant NOT-FINISHED-AFTER-FORTY-FIVE-SECONDS is export = 'acknowledged, not finished after 45 seconds';

#| The step offered when a stop is not answered or not finished.
constant STOP-IT-WITHOUT-ITS-HOST is export = 'stop it without its host';

#| After a stop by force: how many processes were signalled.
sub processes-signalled(Int $n --> Str) is export { "{$n} process{$n == 1 ?? '' !! 'es'} signalled" }

#| After a stop by force, for a run that had finished on its own.
constant IT-HAD-WRITTEN-ITS-RECEIPT is export = 'it had already written its receipt';
#| After a stop by force, for a run that left no receipt.
constant RECORDED-AS-LOST           is export = 'recorded as lost in ended.json, with what was signalled';

# ---------------------------------------------------------------- hold, resume, steer

#| The reason a hold, a resume or a steer carries into the run's log.
sub sent-with-the-word(Str $kind --> Str) is export { "$kind with $ME $kind" }

#| The run is over, so there is nobody to say it to.
sub it-is-gone-so-nothing-was-sent(Bool $lost --> Str) is export {
    "it has {$lost ?? 'been lost' !! 'ended'}; nothing was sent";
}

#| The directive could not be written to the run's inbox.
sub it-was-not-sent(Str $why --> Str) is export { "not sent: $why" }

#| A run waiting its turn keeps what is said to it.
constant IT-GETS-THIS-WHEN-IT-STARTS is export = 'it is waiting its turn, and gets this when it starts';

#| The run did not take the directive while we watched.
constant NOT-TAKEN-IN-FIVE-SECONDS is export = 'not taken in 5 seconds; it waits in the inbox';

#| A hold delivered to a run.
constant ITS-STEP-ENDS-AND-IT-WAITS  is export = 'its current step ends now, and it waits; resume carries on';
#| A resume delivered to a run that was waiting its turn.
constant IT-STARTS-AHEAD-OF-ITS-TURN is export = 'it starts now, ahead of its turn';
#| A resume delivered to a run that was held.
constant IT-CARRIES-ON-WHERE-IT-WAS-HELD is export = 'it carries on where it was held';

# ---------------------------------------------------------------- harness can

#| The summary beside the title: how many of the harnesses can be run on now.
sub harnesses-ready(Int $ready, Int $all --> Str) is export { "{$ready} of {$all} ready" }

#| A harness that is installed and driven, and its version.
sub ready-at-version($version --> Str) is export { "ready, {$version}" }

#| A harness that is installed, and that this 321 has no adapter for.
sub installed-but-not-driven($version --> Str) is export {
    "installed ({$version}); this 321 does not drive it yet";
}

#| A harness that is not installed, and why 321 says so.
sub not-here-because($reason --> Str) is export { "not here: {$reason}" }

#| Beside 'cannot:', for a harness that enforces all it is asked to.
constant NOTHING-IT-IS-ASKED-FOR is export = 'nothing it is asked for';

#| The one next step under the harnesses.
constant RUN-AN-AGENT-ON-ONE is export = 'run an agent on one';

#| How a run is started on the first harness that is ready.
sub start-on-the-harness($name --> Str) is export { "$ME start --harness $name <agent> <request...>" }

# ---------------------------------------------------------------- an orchestration, started and followed

#| An agent that delegates was named with no objective after it.
sub what-should-it-see-done(Str $agent --> Str) is export {
    "what should $agent see done? Give it after the name";
}

#| Beside 'stop it:': the word that stops it, and what that stops.
sub stop-stops-every-agent-under-it(Str $short --> Str) is export {
    "$ME orchestration stop {$short}, which stops every agent under it";
}

#| The plan's heading, once the agent has made it.
sub the-plan-has(Int $units --> Str) is export { "  plan: {$units} unit{$units == 1 ?? '' !! 's'}" }

#| After a unit of the plan: the units it waits for.
sub after-the-units(@waits-for --> Str) is export { "  after {@waits-for.join(', ')}" }

#| Among what a unit waits for: the unit it reviews.
sub it-reviews($unit --> Str) is export { "reviews {$unit}" }

#| The host of an orchestration being followed has gone.
sub its-host-is-gone-resume-starts-it(Str $short --> Str) is export {
    "its host is gone; $ME orchestration resume {$short} starts it again";
}

# ---------------------------------------------------------------- an orchestration's receipt

#| After a unit's status: its last run, and which attempt that was.
sub its-last-run(Str $run, Int $attempts --> Str) is export {
    "  run $run" ~ ($attempts > 1 ?? ", attempt $attempts" !! '');
}

#| After that: why the unit ended as it did.
sub why-in-brackets($why --> Str) is export { "  ({$why})" }

#| Beside 'cost:': what the runs cost, as far as their harnesses said.
constant NOT-REPORTED-BY-ANY-HARNESS is export = 'not reported by any harness';

#| Beside 'cost:', the money the runs came to between them.
sub cost-across-the-runs($usd, $runs --> Str) is export { sprintf('$%.2f across %d runs', $usd, $runs) }

#| After the cost, when some harnesses reported none.
sub some-runs-not-reported($unreported --> Str) is export { ", {$unreported} not reported" }

# ---------------------------------------------------------------- 321 orchestration

#| The word after 'orchestration' is none of its own.
sub not-an-orchestration-word($word --> Str) is export {
    "'{$word}' is not a word of $ME orchestration: list, show, follow, stop, resume";
}

#| 'orchestration host' is how an orchestration's own host is started.
constant ORCHESTRATION-HOST-TAKES-ONE-DIRECTORY is export = 'orchestration host takes one directory';

#| A word that names one orchestration was given none, or more than one.
sub takes-one-orchestration(Str $verb --> Str) is export { "$ME orchestration $verb takes one orchestration" }

#| The summary beside the list's title.
sub orchestrations-here(Int $count --> Str) is export { $count ?? "{$count} here" !! 'none yet' }

#| The list's one next step when there is one to read.
constant READ-ONE                               is export = 'read one';
#| The list's one next step when there is no orchestration yet.
constant START-ONE-WITH-AN-AGENT-THAT-DELEGATES is export = 'start one with an agent that delegates';
#| Under it, how one is started.
constant AN-ORCHESTRATION-TO-TRY                is export = "$ME n1on <what should be done>";

#| The summary beside the title when one is stopped.
sub it-stops-and-every-agent-under-it(Str $short --> Str) is export {
    "{$short} stops, and every agent under it";
}

#| The summary beside the title when one is carried on.
sub it-carries-on-where-it-was(Str $short --> Str) is export { "{$short} carries on where it was" }

#| Beside 'now:', for an orchestration whose host has gone.
sub its-host-is-gone-resume-it(Str $short --> Str) is export {
    "its host is gone; $ME orchestration resume {$short}";
}
