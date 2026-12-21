# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Reports;

# What 321 says under the key 'reports.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== reports ====================

    # ---- which command, and where

    # The word after 'reports' is none of the seven.
    'reports.not-a-reports-command' =>
        'it is show, record, add, find, related, check or sweep, not \'{word}\'',

    # Reports are asked for outside any repository.
    'reports.no-repository-to-keep-a-report' =>
        'a report is kept in a repository, and this directory is in none',

    # ---- showing a report

    # 'show' or 'related' was typed with no address after it.
    'reports.say-which-report' =>
        'say which report',

    # The address is an operation or a step, where a report was asked for.
    'reports.it-is-not-a-report' =>
        '{address} is a {kind}, not a report',

    # The advice that goes with it: the operations command shows such a thing.
    'reports.see-it-as-what-it-is' =>
        'see it',

    # Who wrote a report, when the report does not say.
    'reports.its-writer-did-not-say' =>
        'whoever wrote it did not say',

    # The run a report came from, and the receipt that proves it.
    'reports.the-run-and-its-receipt' =>
        '{run-id}, receipt {receipt}',

    # A lesson a report or a digest suggests: only a person makes it one.
    'reports.only-a-suggestion' =>
        '{lesson} (a suggestion; a person makes it a lesson)',

    # The next step under a report: its parts can be read alone.
    'reports.read-one-part-of-it' =>
        'read one part, as little as you need',

    # A part was asked for that this report does not have.
    'reports.it-has-no-such-part' =>
        '{address} has no {part}',

    # ---- showing a digest

    # How many reports a digest covers, and between which times.
    'reports.what-the-digest-covers' => %(
        one   => '{n} report, {from} to {to}',
        other => '{n} reports, {from} to {to}',
    ),

    # Under the first six items of a long part: how many more, and the
    # command that shows them all.
    'reports.more-of-this-part' =>
        '{more} more: 321 reports show {digest}#{part}',

    # One report that says the opposite of another.
    'reports.one-contradicts-another' =>
        '{report} contradicts {other}',

    # One report, and the later ones that took its place.
    'reports.one-superseded-by-others' =>
        '{report} by {later}',

    # The next step under a digest: the report an item names.
    'reports.see-the-evidence-for-an-item' =>
        'see the evidence for an item',

    # ---- a sweep

    # How long the sweep took: it is the runtime's own work, no model's.
    'reports.the-sweep-took' =>
        '{ms} ms, no model',

    # The next step when a sweep made a digest, or a report has others related to it.
    'reports.read-one-of-them' =>
        'read one',

    # The next step when a sweep made nothing.
    'reports.see-the-operations' =>
        'see the operations',

    # ---- leaving a report

    # A report was sent to an operation or a report, not to a step.
    'reports.a-report-goes-on-a-step' =>
        '{address} is a {kind}; a report goes on a step',

    # The advice that goes with it.
    'reports.name-the-step' =>
        'name the step',

    # The next step once a report is left.
    'reports.read-the-new-report' =>
        'read it',

    # 'record' was typed with no run after it.
    'reports.say-which-run' =>
        'say which run',

    # 'record' or 'add' was given no --step, and no step is in use.
    'reports.say-which-step-it-goes-on' =>
        'say which step the report goes on',

    # The advice that goes with it, over the command with --step.
    'reports.name-the-step-it-goes-on' =>
        'name it',

    # The advice when the run named cannot be found.
    'reports.see-the-runs-there-are' =>
        'see the runs there are',

    # The advice when the run has no report to give yet.
    'reports.see-where-the-run-is' =>
        'see where it is',

    # 'add' was typed with no file after it.
    'reports.give-the-report-as-json' =>
        'give the report as a JSON file, or - to read it',

    # The file named for 'add' is not there.
    'reports.there-is-no-such-file' =>
        'no file {file}',

    # ---- finding reports

    # 'find' was typed with no words after it.
    'reports.say-what-to-look-for' =>
        'say what to look for',

    # The title of what was found: how many reports say the words, or none.
    'reports.how-many-say-it' => %(
        zero  => 'none say "{words}"',
        one   => '{n} report say "{words}"',
        other => '{n} reports say "{words}"',
    ),

    # How much was searched, where, and how long it took.
    'reports.what-was-searched' => %(
        one   => '{n} report in {place}, {ms}ms',
        other => '{n} reports in {place}, {ms}ms',
    ),

    # The next step when reports were found.
    'reports.read-the-first-found' =>
        'read the first',

    # The next step when none was found.
    'reports.try-fewer-words' =>
        'try fewer words',

    # ---- what a report is related to

    # Nothing links to the report, and it links to nothing.
    'reports.no-report-links-either-way' =>
        '  no report links to it, and it links to none',

    # A report this one links to, and how; the headline is REPORT-NOT-HERE
    # where the report it names is not kept here.
    'reports.it-links-to-another' =>
        '  it {rel}  {address}  {headline}',

    # The headline of a report that is linked to and is not kept here.
    'reports.report-not-here' =>
        '(not here)',

    # A report that links to this one, and how.
    'reports.another-links-to-it' =>
        '  {address} {rel} it  {headline}',

    # ---- the check

    # What held, when the check found nothing wrong.
    'reports.every-report-is-where-it-says' => %(
        one   => '{n} report, each where its address says, every link and dossier as written.',
        other => '{n} reports, each where its address says, every link and dossier as written.',
    ),

    # ---- a sweep

    # An operation the sweep looked at and made nothing for.
    'reports.nothing-new-to-sweep' =>
        '  {mark} {operation}: nothing new, {why}',

    # ---- leaving a report

    # The report is kept: its headline, said back.
    'reports.left-a-report' =>
        '{mark} Left a report: {headline}',

    # ---- showing a report

    # Said under every report, so nobody takes its words for authority.
    'reports.a-report-is-its-writers-word' =>
        'what a report says is its writer\'s word, kept as written; it grants nothing',

    # ---- showing a digest

    # Said under every digest: it is the runtime's reading, never a rewrite.
    'reports.a-digest-names-its-reports' =>
        'the runtime\'s word about what the reports say, each item naming its reports; they stay as written',

    # ---- a sweep

    # Said under a sweep, for the same reason as under a digest.
    'reports.a-digest-is-the-runtimes-word' =>
        'a digest is the runtime\'s word about what the reports say; every report stays as written',

    # ---- leaving a report

    # What 'add' reads was not a JSON object: the shape a report takes.
    'reports.the-shape-of-a-report' =>
        'a report is a JSON object: headline, summary, findings, decisions, unresolved, next, links',

    # ---- the check

    # Said under what the check found: it reports, and changes nothing.
    'reports.nothing-was-changed-by-the-check' =>
        'nothing was changed: a report is never rewritten, and what to do with these is yours to decide',
;

#| The English catalogue of the part 'reports': each key, and its words.
sub reports-in-english(--> Hash) is export { %in-english }
