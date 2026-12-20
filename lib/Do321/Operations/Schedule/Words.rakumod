# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a schedule says, in its own words: why a time or a zone was not
# taken, where a step set to run stands and why, and what the crontab
# said.  The sentences live here, apart from the logic that chooses them,
# so they can be read and rewritten as writing:
# lib/Do321/Operations/Schedule.rakumod decides which one is said, and
# when.  A sentence with something in it is a sub named for the moment it
# is said; a sentence that never changes is a constant.
#
# The states themselves (held, waiting, claimed, blocked, running, due) are
# words a program reads and stay with the logic; these are the reasons that
# go with them, for a person.
unit module Do321::Operations::Schedule::Words;

# ------------------------------------------------------------ a schedule as a person gives it

#| Both --at and --every were given.
constant AT-OR-EVERY-NOT-BOTH is export = 'give --at or --every, not both';

#| --at was given something that does not read as a time with its zone.
sub give-the-time-with-its-zone(Str $at --> Str) is export {
    "--at $at: give the time with its zone, "
        ~ "as 2026-12-14T02:00:00Z or 2026-12-14T02:00:00+01:00";
}

#| --every was given something other than day.
sub every-is-day-for-now(Str $every --> Str) is export { "--every is day, for now; not '$every'" }

#| --time was given something other than hours and minutes.
sub time-is-hours-and-minutes(Str $time --> Str) is export { "--time is HH:MM, not '$time'" }

#| --tz named a zone the system's zone files do not have.
sub not-a-zone-this-system-knows(Str $zone --> Str) is export {
    "the zone '$zone' is not one this system knows";
}

#| The system could not turn a wall-clock time in a zone into a moment.
sub the-time-could-not-be-read(Str $date, Str $time, Str $zone --> Str) is export {
    "the time $date $time could not be read in the zone $zone";
}

# ------------------------------------------------------------ where a step stands, and why

#| Unscheduled: the step names no agent to run it.
constant NO-ONE-IS-SET-TO-RUN-IT is export = 'no one is set to run it';

#| Held: and the command that lets it go.
sub a-person-held-it(Str $step --> Str) is export { "a person held it: 321 operations release $step" }

#| Waiting: when its time comes.
sub its-time-is(Str $when --> Str) is export { "its time is $when" }

#| Blocked: a step it waits on has not completed.
sub it-waits-on-a-step-not-completed(Str $step --> Str) is export {
    "it waits on $step, which has no completed report yet";
}

#| Running.
constant AN-ACTION-ON-IT-IS-IN-FLIGHT is export = 'an action on it is in flight';

#| Done: a step set to run once that someone has done since.
sub done-since-it-was-set-to-run($report --> Str) is export { "done since it was set to run: $report" }

#| Due.
constant DUE-NOW is export = 'due now';

# ------------------------------------------------------------ an occurrence already claimed

#| Claimed: which occurrence, what came of the claim, and when the next falls.
sub the-occurrence-is-claimed($slot, Str $how-it-went, Str $and-then --> Str) is export {
    "the $slot occurrence is claimed: $how-it-went$and-then";
}

#| Said after it, where another occurrence is to come.
sub and-the-next-is(Str $when --> Str) is export { "; next $when" }

#| What came of the claim: the waker stopped before any run was recorded.
constant CLAIMED-AND-NO-RUN-RECORDED is export = 'claimed, and no run was recorded: the waker may have stopped';

#| What came of the claim: its run could not start, and how to try again.
sub its-run-could-not-start($why, Str $step --> Str) is export {
    "it could not start: $why; 321 operations release $step lets the next wake try again";
}

#| What came of the claim: the step was a sweep, and this is its report.
sub it-was-swept($report --> Str) is export { "swept, $report" }

#| What came of the claim: the run it started.
sub the-run-it-started($run-id --> Str) is export { "run $run-id" }

# ------------------------------------------------------------ the crontab

#| crontab would not take the new table, and said nothing of why.
constant CRONTAB-REFUSED-IT is export = 'crontab refused it';

#| There is no crontab to read or write here.
constant NO-CRONTAB-ON-THIS-MACHINE is export = 'there is no crontab on this machine';
