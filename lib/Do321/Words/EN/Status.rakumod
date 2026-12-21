# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Status;

# What 321 says under the key 'status.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== status ====================

    # `--runs` followed by something that is no number.
    'status.runs-takes-a-number-of-runs' =>
        '--runs takes a number of runs, not \'{said}\'',

    # A word after `321 status` that is none of its own.
    'status.status-does-not-take' =>
        'it takes --runs N, --json and --brief, not \'{word}\'',

    # Under a minute.
    'status.just-now' =>
        'just now',

    # Under an hour.
    'status.minutes-ago' => %(
        one   => '{n} min ago',
        other => '{n} mins ago',
    ),

    # Under a day.
    'status.hours-ago' => %(
        one   => '{n} hour ago',
        other => '{n} hours ago',
    ),

    # The day before today, whatever the hour.
    'status.yesterday' =>
        'yesterday',

    # Under a week.
    'status.days-ago' =>
        '{days} days ago',

    # Beyond a week it is the date: the months, as the date says them.
    'status.the-months-in-short' => (
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
    ),

    # Typed outside any git repository.
    'status.no-workspace-here' =>
        'no workspace (not inside a git repository)',

    # The workspace keeps no IZ4.
    'status.and-no-iz4' =>
        ', no IZ4',

    # It keeps one, and no harness here says how it holds it.
    'status.and-an-iz4-is-present' =>
        ', IZ4 present',

    # The agents the trust file names, and where that file is.
    'status.agents-configured' =>
        '{how-many} configured ({names}); trust: {trust-file}',

    # A trust file that names no agent.
    'status.no-agent-configured-in' =>
        'none configured in {trust-file}',

    # No trust file at all.
    'status.no-trust-file-yet' =>
        'none; no trust file yet',

    # The deploy engine is bound, and to which binary.
    'status.dp-is-bound' =>
        'dp bound ({binary})',

    # The deploy engine is not bound.
    'status.dp-is-not-bound' =>
        'dp not bound (DP_BIN unset)',

    # Where a deploy may really be carried out.
    'status.execute-is-enabled-for' =>
        'enabled for {targets}',

    # Nowhere: a deploy here is only a plan.
    'status.execute-is-not-enabled-here' =>
        'not enabled here (DP_EXECUTE unset)',

    # The deploy row: the binding, then whether a deploy may be carried out.
    'status.the-deploy-binding' =>
        '{bound}; execute {execute}',

    # Receipts are signed, and with which key.
    'status.signed-with-key' =>
        'signed with key {key-id}',

    # Receipts are not signed, and the command that changes that.
    'status.unsigned-no-key' =>
        'unsigned (no key; 321 key new makes one)',

    # No run has been made here.
    'status.no-runs-to-list-yet' =>
        'none yet',

    # How many runs are shown of how many there are, and how many completed;
    # the hint below follows when there are more.
    'status.the-last-runs-in-words' =>
        '{shown} of {total}, {done} completed{more}',

    # The hint that there are more runs than the screen shows.
    'status.runs-n-for-more' =>
        ' (321 status --runs N for more)',

    # Under the runs, so nobody reads a receipt as a verdict on the work.
    'status.a-receipt-never-says-the-work-is-right' =>
        '  a receipt says what ran and what changed, never that the work is right',

    # A run ended blocked on a question: the question itself.
    'status.a-run-is-waiting-on-an-answer' =>
        'a run is waiting on an answer: {question}',

    # A run with a package and no receipt.
    'status.a-run-has-not-ended' =>
        'a run has not ended; its directory has the package but no receipt yet',

    # The newest run failed.
    'status.the-last-run-failed' =>
        'the last run failed; its receipt names the cause. Fix that, then ask again',

    # The trust file names no agent.
    'status.no-agent-is-configured-yet' =>
        'no agent is configured yet; set one up',

    # There are agents and no run yet.
    'status.make-a-first-run' =>
        'make a first run',

    # Nothing waits on anyone.
    'status.ask-the-next-thing' =>
        'ask the next thing',

    # Said last, only when every run shown completed and nothing waits on the person.
    'status.all-clear-nothing-is-waiting' => %(
        one   => 'All clear: the last {n} run completed and nothing is waiting on you.',
        other => 'All clear: the last {n} runs completed and nothing is waiting on you.',
    ),

    # It keeps one, and each harness here says how it holds it, in the
    # controller's own headline.
    'status.and-how-its-iz4-is-held' =>
        ', IZ4 {held}',

    # One harness's part of that: the controller's headline, and the harness.
    'status.and-how-its-iz4-is-held.in-a-harness' =>
        '{headline} in {harness}',
;

#| The English catalogue of the part 'status': each key, and its words.
sub status-in-english(--> Hash) is export { %in-english }
