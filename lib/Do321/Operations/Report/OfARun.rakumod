# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Report::OfARun;

use Do321::JSON;
use Do321::Run::Dir;
use Do321::Words;
use Do321::Operations::Folder;

#| The report a run leaves on its step, made from its receipt.

#| A report from what a run left: its receipt says what happened, and the
#| package what was asked.  The receipt is referred to by digest, never
#| copied: it stays where runs are kept.  Where the agent ended its
#| summary with a ```report block, as a compiled dossier asks, the report is
#| the agent's word and its block gives the headline and digest;
#| otherwise the summary is the receipt's, and the report the runtime's.
sub report-from-receipt(%rc, %wp = %(), Str :$run-id = '' --> Hash) is export {
    my $summary = clean(~(%rc<summary> // ''));
    my $block = report-block($summary);
    my %block = $block.defined ?? %$block !! %();
    $summary = $summary.subst(/ \s* '```report' .*? '```' \s* /, "\n").trim if $block.defined;
    my $agent = ~(%rc<agent><id> // %rc<agent><name> // '');
    my %in =
        headline  => (%block<headline>
                      // $summary.lines.first(*.trim ne '')
                      // phrase('operations.the-run-and-how-it-ended',
                          run-id => $run-id || %rc<runId> // '', status => %rc<status> // 'ended')),
        summary   => $summary,
        status    => ~(%rc<status> // 'ended'),
        by        => whose-word(%block, $agent),
        agent     => $agent,
        run       => %(
            runId         => $run-id || ~(%rc<runId> // ''),
            receiptId     => %rc<receiptId> // '',
            receiptDigest => %rc<receiptDigest> // '',
            packageId     => %rc<packageId> // '',
        ),
        intention => %(
            objective => clean(~(%wp<objective> // '')).substr(0, 400),
            packageId => %rc<packageId> // '',
        ),
        |(%rc<correlation> ?? (correlation => %rc<correlation>) !! ());
    %in{$_} = %block{$_} for <findings decisions unresolved affects next suggestedLessons>.grep({ %block{$_}:exists });
    %in;
}

#| The ```report block an agent ended its summary with, where it wrote
#| one that reads as a JSON object; Nil where it did not.
my sub report-block(Str $summary) {
    return Nil unless $summary ~~ / '```report' \h* \n $<json>=[.*?] \n? '```' /;
    my $doc = try parse-json(~$<json>);
    $doc ~~ Associative ?? $doc !! Nil;
}

#| Whose word a report left by a run is: the agent's where it wrote a
#| report block, the runtime's where it did not.
my sub whose-word(%block, Str $agent --> Hash) {
    return %( kind => 'agent', name => $agent ) if %block;
    %( kind => 'runtime', name => '321' );
}

sub report-from-run(RunDir $r, %extra = %() --> Hash) is export {
    my %rc = $r.receipt;
    return %( error => phrase('operations.the-run-has-no-receipt-yet', run-id => $r.id) ) unless %rc;
    my %wp = (try document-at($r.dir.add('work-package.json'))) // %();
    %( |report-from-receipt(%rc, %wp, :run-id($r.id)), |%extra );
}
