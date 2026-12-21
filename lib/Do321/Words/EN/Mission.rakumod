# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Mission;

# What 321 says under the key 'mission.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== mission ====================

    # ---- a word it could not take

    # The step offered under every usage error.
    'mission.see-what-mission-control-can-do' =>
        'see what Mission Control can do',

    # Both pipe forms were asked for at once.
    'mission.json-and-brief-are-two-forms' =>
        '--json and --brief are two forms; ask for one',

    # --trust was the last thing on the line; each option that takes a value says what it needs.
    'mission.trust-needs-a-file' =>
        '--trust needs a file',

    # --workspace was the last thing on the line.
    'mission.workspace-needs-a-directory' =>
        '--workspace needs a directory',

    # --harness was the last thing on the line.
    'mission.harness-needs-a-name' =>
        '--harness needs a name; 321 harness can lists them',

    # --step was the last thing on the line.
    'mission.step-needs-a-step' =>
        '--step needs a step: OPERATION/STEP',

    # The first word is none of Mission Control's.
    'mission.not-a-mission-control-word' =>
        '\'{word}\' is not a Mission Control word',

    # A hosted run was asked for where this build cannot host one.
    'mission.hosted-runs-are-on-linux-for-now' =>
        'Mission Control runs on Linux for now; a run in this terminal is: 321 <agent> <request>',

    # 'host' is the word a run's own host is started with: it takes the run's directory and nothing else.
    'mission.host-takes-one-run-directory' =>
        'host takes one run directory',

    # ---- the help

    # The summary beside the help's title.
    'mission.runs-that-outlive-the-terminal' =>
        'runs that outlive the terminal',

    # The body of '321 help tui': each word and what it does, under the title.
    'mission.the-help-lines' => (
        '  321 tui                  open Mission Control (on a terminal)',
        '  321 attach <run>         open it on one run',
        '  321 tui --brief          every run, one record per line',
        '  321 harness can          the harnesses an agent can run on, and what each can do',
        '',
        '  321 start <agent> <request...>   start a run that keeps going when you leave; --harness, --isolate',
        '  321 stop <run>           ask a run to stop; --force when its host is not answering',
        '  321 restart <run>        run an ended run\'s request again, with its own budget; --harness',
        '',
        '  a run is named by its id or the last three characters of it',
        '  --brief or --json alone: the runs as records   --trust FILE: as for 321',
    ),

    # The help's one next step.
    'mission.start-one-and-watch-it' =>
        'start one and watch it',

    # Under it, a run worth typing to try that.
    'mission.a-run-to-try' =>
        '321 start helper tidy the README',

    # ---- the screen that could not open

    # '321 tui' was followed by a word that is not one of its forms.
    'mission.not-a-form-of-tui' =>
        '\'321 tui {word}\' is not a form of it: 321 tui, 321 tui welcome or 321 tui demo',

    # '321 tui demo' was followed by a word that is not one of its stories.
    'mission.not-a-story-of-the-demo' =>
        '\'321 tui demo {word}\' is not a story of it: 321 tui demo, 321 tui demo christmas, 321 tui demo'
            ~ ' launch or 321 tui demo hal <request...>',

    # The full screen was asked for where this build cannot draw it.
    'mission.the-screen-runs-on-linux-for-now' =>
        'Mission Control runs on Linux for now; 321 tui --brief lists the runs',

    # The full screen was asked for in a pipe.
    'mission.the-screen-needs-a-terminal' =>
        'Mission Control needs a terminal on both ends; in a pipe, 321 tui --brief lists the runs',

    # ---- a run, started

    # Beside 'again of:', when the run repeats an earlier one's request.
    'mission.again-of-the-run' =>
        '{run-id}, whose receipt is unchanged',

    # Beside 'run:' and 'orchestration:': its id, and that it outlives the terminal.
    'mission.keeps-going-when-you-leave' =>
        '{id}, keeps going when you close this terminal',

    # Beside 'harness:', when the person named none.
    'mission.the-first-harness-able' =>
        'the first one able to enforce what the agent needs',

    # Beside 'waits:', when other runs are ahead of it in the same workspace.
    'mission.it-waits-its-turn' =>
        'its turn; {reason}',

    # Under 'waits:': the two ways not to wait.
    'mission.resume-starts-it-now' =>
        '321 resume {short} starts it now; --isolate gives a run a worktree of its own',

    # The one next step after a run starts.
    'mission.watch-it-steer-it-or-stop-it' =>
        'watch it, steer it or stop it',

    # Beside 'workspace:', when the run has a worktree of its own.
    'mission.a-worktree-of-its-own' =>
        'a worktree of {of} at {base}, in {path}',

    # Under it: what a worktree does not carry, and that the run never commits.
    'mission.uncommitted-changes-are-not-in-it' =>
        'changes not yet committed there are not in it; the run never commits',

    # ---- restart

    # The step offered when a run that is still going is asked to run again.
    'mission.stop-it-first' =>
        'stop it',

    # In a pipe nobody can answer the question, so the flag that answers it is named.
    'mission.add-yes-to-start-it' =>
        '{question} Add --yes to start it',

    # The question, as it is asked at a terminal.
    'mission.asked-yes-or-no' =>
        '{question}  y/N ',

    # The person did not say yes.
    'mission.nothing-was-started' =>
        'nothing was started',

    # ---- stop

    # The reason a stop carries into the run's log.
    'mission.stopped-with-the-stop-word' =>
        'stopped with 321 stop',

    # The live line while a stop is on its way and the run has not answered.
    'mission.stop-requested' =>
        'requested',

    # The live line once the run has said it has the stop.
    'mission.stop-acknowledged' =>
        'acknowledged, the run is ending',

    # The run did not say it had the stop.
    'mission.no-answer-in-five-seconds' =>
        'no answer from the run in 5 seconds; it may still stop',

    # The run has the stop and is still ending.
    'mission.not-finished-after-forty-five-seconds' =>
        'acknowledged, not finished after 45 seconds',

    # The step offered when a stop is not answered or not finished.
    'mission.stop-it-without-its-host' =>
        'stop it without its host',

    # After a stop by force: how many processes were signalled.
    'mission.processes-signalled' => %(
        one   => '{n} process signalled',
        other => '{n} processes signalled',
    ),

    # After a stop by force, for a run that had finished on its own.
    'mission.it-had-written-its-receipt' =>
        'it had already written its receipt',

    # After a stop by force, for a run that left no receipt.
    'mission.recorded-as-lost' =>
        'recorded as lost in ended.json, with what was signalled',

    # ---- hold, resume, steer

    # The reason a hold, a resume or a steer carries into the run's log.
    'mission.sent-with-the-word' =>
        '{kind} with 321 {kind}',

    # The run is over, so there is nobody to say it to.
    'mission.it-is-gone-so-nothing-was-sent.lost' =>
        'it has been lost; nothing was sent',

    # The run is over, so there is nobody to say it to.
    'mission.it-is-gone-so-nothing-was-sent.not-lost' =>
        'it has ended; nothing was sent',

    # The directive could not be written to the run's inbox.
    'mission.it-was-not-sent' =>
        'not sent: {why}',

    # A run waiting its turn keeps what is said to it.
    'mission.it-gets-this-when-it-starts' =>
        'it is waiting its turn, and gets this when it starts',

    # The run did not take the directive while we watched.
    'mission.not-taken-in-five-seconds' =>
        'not taken in 5 seconds; it waits in the inbox',

    # A hold delivered to a run.
    'mission.its-step-ends-and-it-waits' =>
        'its current step ends now, and it waits; resume carries on',

    # A resume delivered to a run that was waiting its turn.
    'mission.it-starts-ahead-of-its-turn' =>
        'it starts now, ahead of its turn',

    # A resume delivered to a run that was held.
    'mission.it-carries-on-where-it-was-held' =>
        'it carries on where it was held',

    # ---- harness can

    # The summary beside the title: how many of the harnesses can be run on now.
    'mission.harnesses-ready' =>
        '{ready} of {all} ready',

    # A harness that is installed and driven, and its version.
    'mission.ready-at-version' =>
        'ready, {version}',

    # A harness that is installed, and that this 321 has no adapter for.
    'mission.installed-but-not-driven' =>
        'installed ({version}); this 321 does not drive it yet',

    # A harness that is not installed, and why 321 says so.
    'mission.not-here-because' =>
        'not here: {reason}',

    # Beside 'cannot:', for a harness that enforces all it is asked to.
    'mission.nothing-it-is-asked-for' =>
        'nothing it is asked for',

    # The one next step under the harnesses.
    'mission.run-an-agent-on-one' =>
        'run an agent on one',

    # How a run is started on the first harness that is ready.
    'mission.start-on-the-harness' =>
        '321 start --harness {name} <agent> <request...>',

    # ---- an orchestration, started and followed

    # An agent that delegates was named with no objective after it.
    'mission.what-should-it-see-done' =>
        'what should {agent} see done? Give it after the name',

    # Beside 'stop it:': the word that stops it, and what that stops.
    'mission.stop-stops-every-agent-under-it' =>
        '321 orchestration stop {short}, which stops every agent under it',

    # The plan's heading, once the agent has made it.
    'mission.the-plan-has' => %(
        one   => '  plan: {n} unit',
        other => '  plan: {n} units',
    ),

    # After a unit of the plan: the units it waits for.
    'mission.after-the-units' =>
        '  after {waits-for}',

    # Among what a unit waits for: the unit it reviews.
    'mission.it-reviews' =>
        'reviews {unit}',

    # The host of an orchestration being followed has gone.
    'mission.its-host-is-gone-resume-starts-it' =>
        'its host is gone; 321 orchestration resume {short} starts it again',

    # ---- an orchestration's receipt

    # After that: why the unit ended as it did.
    'mission.why-in-brackets' =>
        '  ({why})',

    # Beside 'cost:': what the runs cost, as far as their harnesses said.
    'mission.not-reported-by-any-harness' =>
        'not reported by any harness',

    # After the cost, when some harnesses reported none.
    'mission.some-runs-not-reported' =>
        ', {unreported} not reported',

    # ---- 321 orchestration

    # The word after 'orchestration' is none of its own.
    'mission.not-an-orchestration-word' =>
        '\'{word}\' is not a word of 321 orchestration: list, show, follow, stop, resume',

    # 'orchestration host' is how an orchestration's own host is started.
    'mission.orchestration-host-takes-one-directory' =>
        'orchestration host takes one directory',

    # A word that names one orchestration was given none, or more than one.
    'mission.takes-one-orchestration' =>
        '321 orchestration {verb} takes one orchestration',

    # The summary beside the list's title.
    'mission.orchestrations-here' => %(
        zero  => 'none yet',
        other => '{n} here',
    ),

    # The list's one next step when there is one to read.
    'mission.read-one' =>
        'read one',

    # The list's one next step when there is no orchestration yet.
    'mission.start-one-with-an-agent-that-delegates' =>
        'start one with an agent that delegates',

    # Under it, how one is started.
    'mission.an-orchestration-to-try' =>
        '321 n1on <what should be done>',

    # The summary beside the title when one is stopped.
    'mission.it-stops-and-every-agent-under-it' =>
        '{short} stops, and every agent under it',

    # The summary beside the title when one is carried on.
    'mission.it-carries-on-where-it-was' =>
        '{short} carries on where it was',

    # Beside 'now:', for an orchestration whose host has gone.
    'mission.its-host-is-gone-resume-it' =>
        'its host is gone; 321 orchestration resume {short}',

    # ---- a run, started

    # Beside 'workspace:', when the run works in the workspace as it stands.
    'mission.the-workspace-as-it-stands' =>
        '{workspace}; you commit, the agent only edits',

    # The run has no workspace.
    'mission.the-workspace-as-it-stands.none' =>
        'none',

    # ---- stop

    # The live line itself, rewritten in place while the stop is waited for.
    'mission.the-stop-so-far' =>
        '  {mark} stop {stop}',

    # ---- an orchestration's receipt

    # After a unit's status: its last run, and which attempt that was.
    'mission.its-last-run' =>
        '  run {run}',

    # The same, where it took more than one attempt.
    'mission.its-last-run.attempt' =>
        '  run {run}, attempt {attempts}',

    # Beside 'cost:', the money the runs came to between them.
    'mission.cost-across-the-runs' =>
        '${usd} across {runs} runs',
;

#| The English catalogue of the part 'mission': each key, and its words.
sub mission-in-english(--> Hash) is export { %in-english }
