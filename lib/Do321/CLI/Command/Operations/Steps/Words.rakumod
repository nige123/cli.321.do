# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations step' says, in its own words.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/CLI/Command/Operations/Steps.rakumod
# decides which one is said, and when.  A sentence with something in it is
# a sub named for the moment it is said; a sentence that never changes is a
# constant.  The commands a person is shown to type stay beside the logic
# that knows them.
unit module Do321::CLI::Command::Operations::Steps::Words;

# ------------------------------------------------------------ what a new step needs

#| Both --sweep and --agent were given.
constant A-SWEEP-RUNS-NO-AGENT is export = '--sweep runs no agent: give one or the other';

#| A time was given, and nobody to run the step at it.
constant A-TIME-NEEDS-SOMEONE-TO-RUN-IT is export
    = 'a time to run needs someone to run it: give --agent, or --sweep';

#| 'step' was typed with no operation after it.
constant SAY-WHICH-OPERATION-AND-WHAT-FOR is export = 'say which operation, and what the step is for';

#| A step or a report was named, where a step is added to an operation.
sub a-step-is-added-to-an-operation($address, $kind --> Str) is export {
    "$address is a $kind; a step is added to an operation";
}

# ------------------------------------------------------------ the step just added

#| The step is set to run once, at a time.
sub it-runs-once-at($agent, $when --> Str) is export { "$agent runs it at $when" }

#| The step is set to run every day.
sub it-runs-every-day-at($agent, $time, $tz --> Str) is export { "$agent runs it every day at $time $tz" }

#| The step has someone to run it, and no time of its own.
sub it-runs-at-the-next-wake($agent --> Str) is export { "$agent runs it at the next wake" }

#| Said after the step's objective: when it runs, and what it waits on.
sub then-once-what-it-waits-on-is-done($when --> Str) is export {
    ". $when, once what it waits on is done.";
}

# ------------------------------------------------------------ what to do next

#| The next step when nothing is set to run the step.
constant RUN-IT-TOLD-ITS-DOSSIER is export = 'run it, told its dossier';

#| The next step when this machine wakes 321.
constant SEE-WHAT-IS-DUE is export = 'see what is due';

#| The step is set to run, and nothing on this machine will start it.
constant NOTHING-WAKES-IT-YET is export
    = 'nothing on this machine wakes 321 yet: it starts when 321 operations wake is run';

#| The next step under it.
constant LET-THIS-MACHINE-WAKE-IT-EVERY-FIVE-MINUTES is export = 'let this machine wake it every five minutes';
