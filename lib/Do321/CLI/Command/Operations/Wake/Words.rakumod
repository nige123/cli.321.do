# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations due', 'hold', 'release' and 'wake' say, in their own
# words.  The sentences live here, apart from the logic that chooses them,
# so they can be read and rewritten as writing:
# lib/Do321/CLI/Command/Operations/Wake.rakumod decides which one is said,
# and when.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  The commands a
# person is shown to type stay beside the logic that knows them.
unit module Do321::CLI::Command::Operations::Wake::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ what is due

#| When a step runs that has no time of its own.
constant RUNS-AT-THE-NEXT-WAKE is export = 'at the next wake';

#| When a step runs that is set for one time.
sub runs-once-at($when --> Str) is export { "once at $when" }

#| When a step runs that is set for every day.
sub runs-daily-at($time, $tz --> Str) is export { "daily $time $tz" }

#| The title of what is due: how many of the scheduled steps, or that
#| nothing is scheduled.
sub how-many-are-due-now($due, $scheduled --> Str) is export {
    $scheduled ?? "$due of $scheduled due now" !! 'nothing scheduled here';
}

#| What wakes 321 on this machine, as the row under the steps says it.
constant WOKEN-EVERY-FIVE-MINUTES is export = 'every five minutes, by a line in your crontab';

#| The same row when nothing wakes 321 here.
constant NOTHING-WAKES-WHAT-IS-DUE is export
    = 'nothing wakes 321 on this machine: what is due starts when 321 operations wake is run';

#| The next step when something is due.
constant START-WHAT-IS-DUE is export = 'start what is due';

#| The next step when nothing is due and this machine wakes 321.
constant SEE-A-STEP is export = 'see a step';

#| The next step when nothing is due and nothing wakes 321 here.
constant LET-THIS-MACHINE-WAKE-IT is export = 'let this machine wake it';

# ------------------------------------------------------------ holding a step, and releasing it

#| 'hold' or 'release' was typed with no step after it.
constant SAY-WHICH-STEP-TO-HOLD is export = 'say which step';

#| An operation or a report was named, where a step is held.
sub only-a-step-is-held($address, $kind --> Str) is export { "$address is a $kind; a step is held" }

#| The step is held: what that stops, and what it does not.
constant NOW-HELD is export
    = 'Held. Nothing on it starts until you release it; what is running is not stopped (321 stop does that).';

#| Said inside the release when a start that failed was holding the step.
constant THE-FAILED-START-IS-LET-GO is export = ', and the start that failed is let go';

#| The step is released; $let-go is THE-FAILED-START-IS-LET-GO, or nothing.
sub now-released($let-go --> Str) is export { "Released$let-go. It starts at the next wake once it is due." }

# ------------------------------------------------------------ the wake

#| The word after 'wake' is none of the three.
sub not-a-wake-command($word --> Str) is export {
    "it is wake, wake status, wake install or wake remove, not '$word'";
}

#| The title of what a wake did: how many steps it started, or that
#| nothing was due.
sub how-many-steps-started($started --> Str) is export {
    $started ?? "{many-of($started, 'step')} started" !! 'nothing is due';
}

#| A step the wake could not start, and why.
sub it-could-not-start($address, $error --> Str) is export {
    "  {glyph('no')} $address: it could not start: $error";
}

#| A step the wake started: which occurrence, and the run it started.
sub started-its-occurrence($address, $slot, $run-id --> Str) is export {
    "  {glyph('yes')} $address, the $slot occurrence: run $run-id";
}

#| Said after a started step when earlier occurrences went by unrun.
sub earlier-ones-went-by($missed --> Str) is export {
    "; $missed earlier ones went by and are not made up";
}

#| Why a run could not start, when it said nothing itself.
sub it-exited-with($code --> Str) is export { "exit $code" }

#| The next step under what a wake did.
constant WATCH-THEM is export = 'watch them';

# ------------------------------------------------------------ a sweep run as a step

#| Why a sweep's step is marked failed: the sweep ran and kept no report.
constant THE-SWEEP-LEFT-NO-REPORT is export = 'the sweep left no report';

#| The headline of the report a sweep leaves on its step.
sub what-the-sweep-made($digests --> Str) is export {
    $digests ?? "swept: {many-of($digests, 'digest')} made" !! 'swept: nothing new';
}

#| A line of that report's summary: the operations with nothing new.
sub had-nothing-new-to-consolidate($operations --> Str) is export {
    "{many-of($operations, 'operation')} had nothing new to consolidate";
}

# ------------------------------------------------------------ whether this machine wakes 321

#| The title of the wake's status when a line in the crontab wakes 321.
constant THIS-MACHINE-WAKES is export = 'this machine wakes 321 every five minutes';

#| The title of the wake's status when nothing does.
constant NOTHING-WAKES-HERE is export = 'nothing wakes 321 on this machine';

#| Said for the places, when none has a scheduled step.
constant NO-PLACE-HAS-ANYTHING-SCHEDULED is export = 'none has anything scheduled';

#| The next step when this machine wakes 321.
constant STOP-THE-WAKE is export = 'stop it';

#| The next step when nothing does.
constant LET-IT-WAKE is export = 'let it';

# ------------------------------------------------------------ the line in the crontab

#| The title: the crontab is the person's own, and they are shown the
#| change before it is made.
constant YOUR-CRONTAB is export = 'your crontab';

#| Said over the line 'wake install' would add, before it is added.
constant THIS-ADDS-A-LINE is export
    = "This adds one line to your crontab, so this machine starts what is due every five minutes:";

#| Said over 'wake remove', before the line is taken out.
constant THIS-TAKES-THE-LINE-OUT is export = 'This takes the line 321 added out of your crontab.';

#| The next step under it: the same command with --yes.
constant DO-IT is export = 'do it';

#| The line is added.
constant THIS-MACHINE-NOW-WAKES is export
    = 'This machine now starts what is due every five minutes. 321 operations wake remove stops it.';

#| The line is taken out.
constant NOTHING-WAKES-NOW is export = 'Nothing on this machine wakes 321 now.';
