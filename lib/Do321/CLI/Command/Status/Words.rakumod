# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 status` says, in its own words.  The sentences live here, apart
# from the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/CLI/Command/Status.rakumod finds out where this 321
# stands and decides which sentence is said, and when.  A sentence with
# something in it is a sub named for the moment it is said; a sentence that
# never changes is a constant.
unit module Do321::CLI::Command::Status::Words;

use Do321::Screen::Look;

# ---- status: a word it could not read

#| `--runs` followed by something that is no number.
sub runs-takes-a-number-of-runs($said --> Str) is export { "--runs takes a number of runs, not '$said'" }

#| A word after `321 status` that is none of its own.
sub status-does-not-take($word --> Str) is export { "it takes --runs N, --json and --brief, not '$word'" }

# ---- how long ago, as a person says it

#| Under a minute.
constant JUST-NOW is export = 'just now';

#| Under an hour.
sub minutes-ago(Int $minutes --> Str) is export { "$minutes min{$minutes == 1 ?? '' !! 's'} ago" }

#| Under a day.
sub hours-ago(Int $hours --> Str) is export { "$hours hour{$hours == 1 ?? '' !! 's'} ago" }

#| The day before today, whatever the hour.
constant YESTERDAY is export = 'yesterday';

#| Under a week.
sub days-ago($days --> Str) is export { "$days days ago" }

#| Beyond a week it is the date: the months, as the date says them.
constant THE-MONTHS-IN-SHORT is export = <Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec>;

# ---- here: the workspace and its IZ4

#| Typed outside any git repository.
constant NO-WORKSPACE-HERE is export = 'no workspace (not inside a git repository)';

#| The workspace keeps no IZ4.
constant AND-NO-IZ4 is export = ', no IZ4';

#| It keeps one, and no harness here says how it holds it.
constant AND-AN-IZ4-IS-PRESENT is export = ', IZ4 present';

#| It keeps one, and each harness here says how it holds it, in the
#| controller's own headline.
sub and-how-its-iz4-is-held(@harnesses --> Str) is export {
    ', IZ4 ' ~ @harnesses.map({ "{.<headline>.lc} in {.<harness>}" }).join('; ');
}

# ---- agents, deploy and receipts

#| The agents the trust file names, and where that file is.
sub agents-configured($how-many, Str $names, $trust-file --> Str) is export {
    "$how-many configured ($names); trust: $trust-file";
}

#| A trust file that names no agent.
sub no-agent-configured-in($trust-file --> Str) is export { "none configured in $trust-file" }

#| No trust file at all.
constant NO-TRUST-FILE-YET is export = 'none; no trust file yet';

#| The deploy engine is bound, and to which binary.
sub dp-is-bound($binary --> Str) is export { "dp bound ($binary)" }

#| The deploy engine is not bound.
constant DP-IS-NOT-BOUND is export = 'dp not bound (DP_BIN unset)';

#| Where a deploy may really be carried out.
sub execute-is-enabled-for($targets --> Str) is export { "enabled for $targets" }

#| Nowhere: a deploy here is only a plan.
constant EXECUTE-IS-NOT-ENABLED-HERE is export = 'not enabled here (DP_EXECUTE unset)';

#| The deploy row: the binding, then whether a deploy may be carried out.
sub the-deploy-binding(Str $bound, Str $execute --> Str) is export { $bound ~ '; execute ' ~ $execute }

#| Receipts are signed, and with which key.
sub signed-with-key($key-id --> Str) is export { "signed with key $key-id" }

#| Receipts are not signed, and the command that changes that.
constant UNSIGNED-NO-KEY is export = 'unsigned (no key; 321 key new makes one)';

# ---- the last runs

#| No run has been made here.
constant NO-RUNS-TO-LIST-YET is export = 'none yet';

#| How many runs are shown of how many there are, and how many completed;
#| the hint below follows when there are more.
sub the-last-runs-in-words($shown, $total, $done, Str $more --> Str) is export {
    "$shown of $total, " ~ "$done completed" ~ $more;
}

#| The hint that there are more runs than the screen shows.
constant RUNS-N-FOR-MORE is export = ' (321 status --runs N for more)';

#| Under the runs, so nobody reads a receipt as a verdict on the work.
constant A-RECEIPT-NEVER-SAYS-THE-WORK-IS-RIGHT is export =
    '  a receipt says what ran and what changed, never that the work is right';

# ---- the one next step

#| A run ended blocked on a question: the question itself.
sub a-run-is-waiting-on-an-answer($question --> Str) is export { "a run is waiting on an answer: $question" }

#| A run with a package and no receipt.
constant A-RUN-HAS-NOT-ENDED is export =
    'a run has not ended; its directory has the package but no receipt yet';

#| The newest run failed.
constant THE-LAST-RUN-FAILED is export =
    'the last run failed; its receipt names the cause. Fix that, then ask again';

#| The trust file names no agent.
constant NO-AGENT-IS-CONFIGURED-YET is export = 'no agent is configured yet; set one up';

#| There are agents and no run yet.
constant MAKE-A-FIRST-RUN is export = 'make a first run';

#| Nothing waits on anyone.
constant ASK-THE-NEXT-THING is export = 'ask the next thing';

#| Said last, only when every run shown completed and nothing waits on the person.
sub all-clear-nothing-is-waiting(Int $runs --> Str) is export {
    all-well('clear',
        "the last {many-of($runs, 'run')} completed and nothing is waiting on you.");
}
