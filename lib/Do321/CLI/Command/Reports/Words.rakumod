# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 reports' says, in its own words.  The sentences live here, apart
# from the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/CLI/Command/Reports.rakumod decides which one is said,
# and when.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  The commands a
# person is shown to type stay beside the logic that knows them.
unit module Do321::CLI::Command::Reports::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ which command, and where

#| The word after 'reports' is none of the seven.
sub not-a-reports-command($word --> Str) is export {
    "it is show, record, add, find, related, check or sweep, not '$word'";
}

#| Reports are asked for outside any repository.
constant NO-REPOSITORY-TO-KEEP-A-REPORT is export = 'a report is kept in a repository, and this directory is in none';

# ------------------------------------------------------------ the remedies said in more than one place

# ------------------------------------------------------------ showing a report

#| 'show' or 'related' was typed with no address after it.
constant SAY-WHICH-REPORT is export = 'say which report';

#| The address is an operation or a step, where a report was asked for.
sub it-is-not-a-report($address, $kind --> Str) is export { "$address is a $kind, not a report" }

#| The advice that goes with it: the operations command shows such a thing.
constant SEE-IT-AS-WHAT-IT-IS is export = 'see it';

#| Who wrote a report, when the report does not say.
constant ITS-WRITER-DID-NOT-SAY is export = 'whoever wrote it did not say';

#| The run a report came from, and the receipt that proves it.
sub the-run-and-its-receipt($run-id, $receipt --> Str) is export { "$run-id, receipt $receipt" }

#| A lesson a report or a digest suggests: only a person makes it one.
sub only-a-suggestion($lesson --> Str) is export { "$lesson (a suggestion; a person makes it a lesson)" }

#| Said under every report, so nobody takes its words for authority.
constant A-REPORT-IS-ITS-WRITERS-WORD is export
    = 'what a report says is its writer\'s word, kept as written; it grants nothing';

#| The next step under a report: its parts can be read alone.
constant READ-ONE-PART-OF-IT is export = 'read one part, as little as you need';

#| A part was asked for that this report does not have.
sub it-has-no-such-part($address, $part --> Str) is export { "$address has no $part" }

# ------------------------------------------------------------ showing a digest

#| How many reports a digest covers, and between which times.
sub what-the-digest-covers($reports, $from, $to --> Str) is export {
    "{many-of($reports, 'report')}, $from to $to";
}

#| Under the first six items of a long part: how many more, and the
#| command that shows them all.
sub more-of-this-part($more, $digest, $part --> Str) is export {
    "$more more: 321 reports show $digest#$part";
}

#| One report that says the opposite of another.
sub one-contradicts-another($report, $other --> Str) is export { "$report contradicts $other" }

#| One report, and the later ones that took its place.
sub one-superseded-by-others($report, $later --> Str) is export { "$report by $later" }

#| Said under every digest: it is the runtime's reading, never a rewrite.
constant A-DIGEST-NAMES-ITS-REPORTS is export
    = 'the runtime\'s word about what the reports say, each item naming its reports; they stay as written';

#| The next step under a digest: the report an item names.
constant SEE-THE-EVIDENCE-FOR-AN-ITEM is export = 'see the evidence for an item';

# ------------------------------------------------------------ a sweep

#| An operation the sweep looked at and made nothing for.
sub nothing-new-to-sweep($operation, $why --> Str) is export {
    "  {glyph('yes')} $operation: nothing new, $why";
}

#| How long the sweep took: it is the runtime's own work, no model's.
sub the-sweep-took($ms --> Str) is export { "$ms ms, no model" }

#| Said under a sweep, for the same reason as under a digest.
constant A-DIGEST-IS-THE-RUNTIMES-WORD is export
    = 'a digest is the runtime\'s word about what the reports say; every report stays as written';

#| The next step when a sweep made a digest, or a report has others related to it.
constant READ-ONE-OF-THEM is export = 'read one';

#| The next step when a sweep made nothing.
constant SEE-THE-OPERATIONS is export = 'see the operations';

# ------------------------------------------------------------ leaving a report

#| A report was sent to an operation or a report, not to a step.
sub a-report-goes-on-a-step($address, $kind --> Str) is export {
    "$address is a $kind; a report goes on a step";
}

#| The advice that goes with it.
constant NAME-THE-STEP is export = 'name the step';

#| The report is kept: its headline, said back.
sub left-a-report($headline --> Str) is export { "{glyph('yes')} Left a report: $headline" }

#| The next step once a report is left.
constant READ-THE-NEW-REPORT is export = 'read it';

#| 'record' was typed with no run after it.
constant SAY-WHICH-RUN is export = 'say which run';

#| 'record' or 'add' was given no --step, and no step is in use.
constant SAY-WHICH-STEP-IT-GOES-ON is export = 'say which step the report goes on';

#| The advice that goes with it, over the command with --step.
constant NAME-THE-STEP-IT-GOES-ON is export = 'name it';

#| The advice when the run named cannot be found.
constant SEE-THE-RUNS-THERE-ARE is export = 'see the runs there are';

#| The advice when the run has no report to give yet.
constant SEE-WHERE-THE-RUN-IS is export = 'see where it is';

#| 'add' was typed with no file after it.
constant GIVE-THE-REPORT-AS-JSON is export = 'give the report as a JSON file, or - to read it';

#| The file named for 'add' is not there.
sub there-is-no-such-file($file --> Str) is export { "no file $file" }

#| What 'add' reads was not a JSON object: the shape a report takes.
constant THE-SHAPE-OF-A-REPORT is export
    = 'a report is a JSON object: headline, summary, findings, decisions, unresolved, next, links';

# ------------------------------------------------------------ finding reports

#| 'find' was typed with no words after it.
constant SAY-WHAT-TO-LOOK-FOR is export = 'say what to look for';

#| The title of what was found: how many reports say the words, or none.
sub how-many-say-it($found, $words --> Str) is export {
    $found ?? many-of($found, 'report') ~ " say \"$words\"" !! "none say \"$words\"";
}

#| How much was searched, where, and how long it took.
sub what-was-searched($reports, $place, $ms --> Str) is export {
    "{many-of($reports, 'report')} in $place, {$ms}ms";
}

#| The next step when reports were found.
constant READ-THE-FIRST-FOUND is export = 'read the first';

#| The next step when none was found.
constant TRY-FEWER-WORDS is export = 'try fewer words';

# ------------------------------------------------------------ what a report is related to

#| Nothing links to the report, and it links to nothing.
constant NO-REPORT-LINKS-EITHER-WAY is export = '  no report links to it, and it links to none';

#| A report this one links to, and how; the headline is REPORT-NOT-HERE
#| where the report it names is not kept here.
sub it-links-to-another($rel, $address, $headline --> Str) is export { "  it $rel  $address  $headline" }

#| The headline of a report that is linked to and is not kept here.
constant REPORT-NOT-HERE is export = '(not here)';

#| A report that links to this one, and how.
sub another-links-to-it($address, $rel, $headline --> Str) is export { "  $address $rel it  $headline" }

# ------------------------------------------------------------ the check

#| Said under what the check found: it reports, and changes nothing.
constant NOTHING-WAS-CHANGED-BY-THE-CHECK is export
    = 'nothing was changed: a report is never rewritten, and what to do with these is yours to decide';

#| What held, when the check found nothing wrong.
sub every-report-is-where-it-says($reports --> Str) is export {
    "{many-of($reports, 'report')}, each where its address says, every link and dossier as written.";
}
