# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Improvement;

#| A run toward a target: the work is tried, measured and tried again
#| until a measure of it crosses the line the package set, or a bound the
#| package set says stop.
#|
#| The agent works in a copy of the workspace made at the commit the
#| package names, so nothing here touches a person's own files.  After
#| each attempt 321 runs the package's checks on what stands in the copy
#| and takes the measurement itself, with the check the package pinned
#| for it.  A candidate that fails a check is put aside however good its
#| figure, and so is one no better than the best so far; the copy then
#| stands again as the best that passed, and the next attempt starts
#| from there.  What is kept in the end is the best candidate that
#| passed every check, named by the tree git keeps it as.
#|
#| Every figure here is 321's own observation.  What the agent says of
#| its work decides nothing, and running out of attempts is never a
#| success.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Run::Dir;
use Do321::Harness::Adapter;
use Do321::Run::WorkspaceCopy;
use Do321::Run::Session::Target;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::CompletionChecks;
use Do321::Run::Session::Telling;
use Do321::Words;

# what became of one candidate
my constant KEPT = 'kept';
my constant PUT-ASIDE = 'put_aside';
my constant NOT-MEASURED = 'not_measured';

# why the attempts stop, where the target itself or its bounds say so
my constant TARGET-MET = 'target_met';
my constant ALREADY-MET = 'already_met';
my constant ATTEMPTS-USED = 'attempts_used';
my constant NO-PROGRESS = 'no_progress';
my constant CANNOT-MEASURE = 'cannot_measure';
my constant SPEND-UNKNOWN = 'spend_unknown';

#| The number a measuring check printed: the last line that is a number
#| and nothing else.  Nothing where it printed none.
my sub number-printed(Str $output) {
    my $line = $output.lines.reverse.first({ $_ ~~ / ^ \s* '-'? \d+ [ '.' \d+ ]? \s* $ / });
    $line.defined ?? $line.trim.Numeric !! Nil;
}

class Improvement is export {
    has Target $.target;
    has WorkspaceCopy $.copy;           # where the work is tried; none where no copy could be made
    has Str $.why-no-copy = '';
    has CompletionChecks $!checks;      # the package's checks, run on what stands in the copy
    has Telling $!telling;
    has %!baseline;                     # the commit the work starts from, as measured
    has @!tried;                        # each attempt's candidate, as measured
    has %!best;                         # the best candidate that passed every check; empty where none has
    has Int $!stalled = 0;              # attempts in a row that made no progress
    has Str $!stop = '';                # why the attempts stop; '' while they go on

    #| The improvement a package asks for, with the copy its work is
    #| tried in; nothing where the package sets no target.
    method toward(%wp --> Improvement) {
        my $target = Target.of((%wp<completion> // {}).Hash);
        return Improvement without $target;
        my $workspace = ((%wp<workspace> // {})<path> // '').Str;
        return Improvement.new(:$target, why-no-copy => phrase('session.target.it-needs-a-workspace'))
            if $workspace eq '';
        my ($copy, $why) = WorkspaceCopy.made-at($workspace, $target.revision, home-dir());
        Improvement.new(:$target, :$copy, why-no-copy => $why // '');
    }

    #| The package as the run works with it: in the copy, where one was made.
    method package-where-it-works(%wp --> Hash) {
        return %wp without $!copy;
        my %placed = %wp;
        %placed<workspace> = %( |%wp<workspace>, path => $!copy.path );
        %placed;
    }

    #| The checks it runs and whoever it tells, once the run has them.
    method works-with(CompletionChecks :$checks!, Telling :$telling!) {
        $!checks = $checks;
        $!telling = $telling;
    }

    # ----------------------------------------------- before anything is tried

    #| Why the work cannot start: there is no copy to try it in, the
    #| commit it starts from cannot be measured, or it does not measure
    #| as the package expected.  Nothing where it can.
    method refusal(--> Refusal) {
        my $cannot = phrase('session.target.the-work-cannot-start');
        return Refusal.because($cannot, [ $!why-no-copy, ]) without $!copy;
        %!baseline = |self!what-stands-comes-to, revision => $!copy.base;
        return Refusal.because($cannot, [ phrase('session.target.the-baseline-cannot-be-measured',
            why => %!baseline<reason>), ]) without %!baseline<measured>;
        return Refusal unless self!the-baseline-is-not-as-expected;
        Refusal.because($cannot, [ phrase('session.target.the-baseline-is-not-as-expected',
            measured  => $!target.said(%!baseline<measured>),
            expected  => $!target.said($!target.expected),
            tolerance => plainly($!target.tolerance * 100)), ]);
    }

    method !the-baseline-is-not-as-expected(--> Bool) { not $!target.is-as-expected(%!baseline<measured>) }

    #| Take the copy away: the package was refused, and nothing was tried in it.
    method drop-its-copy() { .drop with $!copy }

    #| True where the commit the work starts from already meets the
    #| target and passes every check: there is nothing for an agent to do.
    method needs-no-work(--> Bool) {
        return False if %!baseline<failed>;
        $!target.is-met(%!baseline<measured>);
    }

    #| The answer of a run that needed no work, as an attempt would give
    #| it: nothing changed, and no model was used.
    method as-the-answer(--> Outcome) {
        $!stop = ALREADY-MET;
        my $summary = phrase('session.target.it-is-already-met',
            metric   => $!target.metric,
            measured => $!target.said(%!baseline<measured>),
            line     => $!target.line);
        $!telling.progress($summary);
        Outcome.new(status => STATUS-NO-CHANGE.Str, end-reason => STATUS-NO-CHANGE.Str, :$summary,
            cost => load('Cost', { basis => COST-NONE }));
    }

    # ------------------------------------------------- after each attempt

    #| What an attempt left is checked and measured, kept or put aside,
    #| and the copy stands again as the best that passed.
    method take-in(Int $attempt, Outcome $outcome, Bool :$spend-is-unknown = False) {
        my %tried = :$attempt, |self!what-the-attempt-left($outcome);
        self!judge(%tried);
        @!tried.push(%tried);
        self.leave-the-best-standing unless %tried<verdict> eq KEPT;
        $!telling.progress(phrase('session.target.an-attempt-came-to', :$attempt, came-to => %tried<reason>));
        $!stop = self!why-stop-after(%tried, :$spend-is-unknown);
    }

    #| What stands in the copy after an attempt; an agent that did not
    #| say it was done left nothing to measure.
    method !what-the-attempt-left(Outcome $outcome --> Hash) {
        return self!what-stands-comes-to if is-in($outcome.status, [STATUS-COMPLETED, STATUS-NO-CHANGE]);
        %( revision => $!copy.stands-as, verdict => NOT-MEASURED,
           reason => phrase('session.target.the-agent-did-not-finish', status => $outcome.status) );
    }

    #| What stands in the copy now: the tree git keeps it as, what each
    #| check came to, and its measurement.
    method !what-stands-comes-to(--> Hash) {
        my @results = $!checks.run-all-but($!target.check);
        my @failed = @results.grep({ not .<observe> and .<result> ne CHECK-PASSED }).map(*<name>);
        my ($measured, $samples, $why, $never-ran) = self!measure;
        my @checks = @results.map({ %( name => .<name>, result => .<result> ) });
        my %found = revision => $!copy.stands-as, :@checks, :$samples;
        %found<failed> = @failed.join(', ') if @failed;
        %found<measured> = $measured with $measured;
        %found<reason> = $why if $why ne '';
        %found<never-ran> = True if $never-ran;
        %found;
    }

    #| The measurement: the check that prints it, run for the warm-ups
    #| that are thrown away and then the samples that count.  Returns
    #| (the figure, the samples, why there is none, whether it never ran).
    method !measure(--> List) {
        my @samples;
        for ^($!target.warmups + $!target.samples) -> $run {
            my %result = $!checks.run-named($!target.check);
            return (Nil, @samples, self!why-it-did-not-pass(%result), %result<result> eq CHECK-NOT-RUN)
                unless %result<result> eq CHECK-PASSED;
            my $number = number-printed((%result<output> // '').Str);
            return (Nil, @samples, phrase('session.target.the-measurement-printed-no-number',
                check => $!target.check), False) without $number;
            @samples.push($number) if $run >= $!target.warmups;
        }
        ($!target.figure-of(@samples), @samples, '', False);
    }

    #| Why a run of the measuring check gives no figure, in a sentence.
    method !why-it-did-not-pass(%result --> Str) {
        phrase('session.target.the-measurement-did-not-pass',
            check  => $!target.check,
            result => %result<result>,
            why    => %result<reason>);
    }

    #| Keep the candidate or put it aside, and count whether it was progress.
    method !judge(%tried) {
        my $to-beat = self!the-figure-to-beat;
        my $why-not = self!why-it-is-put-aside(%tried, $to-beat);
        if $why-not ne '' {
            %tried<verdict> //= PUT-ASIDE;
            %tried<reason> = $why-not;
            $!stalled++;
            return;
        }
        %tried<verdict> = KEPT;
        %tried<reason> = phrase('session.target.it-is-kept', measured => $!target.said(%tried<measured>));
        my $is-progress = (not $to-beat.defined) || $!target.is-progress($to-beat, %tried<measured>);
        $!stalled = $is-progress ?? 0 !! $!stalled + 1;
        %!best = %tried;
    }

    #| The figure a candidate has to beat: the best so far, else the
    #| baseline where the baseline passed its checks, else none.
    method !the-figure-to-beat() {
        return %!best<measured> if %!best;
        return Nil if %!baseline<failed>;
        %!baseline<measured>;
    }

    #| Why a candidate is put aside; '' where it is the best so far.
    method !why-it-is-put-aside(%tried, $to-beat --> Str) {
        return %tried<reason> if (%tried<verdict> // '') eq NOT-MEASURED;
        return phrase('session.target.it-is-put-aside-for-its-checks',
            measured => self!said-or-not(%tried), failed => %tried<failed>) if %tried<failed>;
        return %tried<reason> without %tried<measured>;
        return '' without $to-beat;
        return '' if $!target.is-better(%tried<measured>, $to-beat);
        phrase('session.target.it-is-no-better',
            measured => $!target.said(%tried<measured>), to-beat => $!target.said($to-beat));
    }

    method !said-or-not(%found --> Str) {
        %found<measured>.defined ?? $!target.said(%found<measured>) !! phrase('session.target.not-measured');
    }

    #| Why no attempt follows this one; '' where one does.
    method !why-stop-after(%tried, Bool :$spend-is-unknown --> Str) {
        return TARGET-MET if self!is-met;
        return CANNOT-MEASURE if %tried<never-ran>;
        return SPEND-UNKNOWN if $spend-is-unknown;
        return ATTEMPTS-USED if @!tried.elems >= $!target.max-attempts;
        return NO-PROGRESS if $!target.stalled-after > 0 and $!stalled >= $!target.stalled-after;
        '';
    }

    #| True once the best candidate that passed every check meets the target.
    method !is-met(--> Bool) { so %!best and $!target.is-met(%!best<measured>) }

    method has-stopped(--> Bool) { $!stop ne '' }

    #| The copy stands as the best candidate that passed, or as the
    #| commit the work started from where none has.
    method leave-the-best-standing() {
        $!copy.stand-as(%!best ?? %!best<revision> !! $!copy.began-as);
    }

    #| The best that passed goes into the workspace the package named,
    #| as edits nobody has committed, and the copy is taken away: what a
    #| completed run leaves.  Answers '' once it is there, or why it is
    #| not; the workspace is then as it was and the copy keeps the work.
    method bring-the-best-into-the-workspace(--> Str) {
        return '' without $!copy;
        my $why-not = $!copy.bring-in;
        return phrase('session.target.the-best-stays-in-the-copy', why => $why-not, copy => $!copy.path)
            if $why-not ne '';
        $!copy.drop;
        '';
    }

    # ------------------------------------------------- what is said of it

    #| What the agent is told before an attempt: the target, where the
    #| work stands, and what became of its last try.
    method what-the-agent-is-told(--> Str) {
        my $standing = %!best ?? %!best<measured> !! %!baseline<measured>;
        my $told = phrase('prompt.the-work-is-measured-toward-a-target',
            metric   => $!target.metric,
            line     => $!target.line,
            check    => $!target.check,
            standing => $!target.said($standing),
            left     => $!target.max-attempts - @!tried.elems);
        return $told unless @!tried;
        $told ~ ' ' ~ phrase('prompt.what-became-of-the-last-attempt', came-to => @!tried.tail<reason>);
    }

    #| The target as one more check of the finished work: passed where
    #| the figure that stands meets it.  It decides the done condition the
    #| package bound it to, as any check does.
    method as-a-check(--> Hash) {
        my $met = self!is-met || $!stop eq ALREADY-MET;
        my %bound = $!target.condition > 0 ?? (condition => $!target.condition) !! ();
        doc('CheckResult',
            name   => 'target',
            by     => 'runtime',
            result => $met ?? CHECK-PASSED !! CHECK-FAILED,
            reason => self!how-it-stands,
            |%bound);
    }

    #| Where the measure stands against the line, in a sentence.
    method !how-it-stands(--> Str) {
        my $standing = %!best ?? %!best<measured> !! %!baseline<measured>;
        my $is-met = $!target.is-met($standing) && (%!best || not %!baseline<failed>);
        phrase($is-met ?? 'session.target.it-meets-the-line' !! 'session.target.it-does-not-meet-the-line',
            metric   => $!target.metric,
            measured => $!target.said($standing),
            line     => $!target.line);
    }

    #| What 321 measured, for the receipt.  $otherwise is why the run
    #| ended where neither the target nor its bounds ended it: a budget, a
    #| time limit, a person's stop.
    method on-the-receipt(Str :$otherwise = '' --> Hash) {
        my %kept = %!best ?? self!the-best-and-what-it-gained !! ();
        doc('TargetEvidence',
            by         => 'runtime',
            metric     => $!target.metric,
            unit       => $!target.unit,
            direction  => $!target.direction,
            operator   => $!target.operator,
            value      => $!target.value,
            check      => $!target.check,
            statistic  => $!target.statistic,
            warmups    => $!target.warmups,
            samples    => $!target.samples,
            baseline   => as-measured(%!baseline),
            attempts   => @!tried.map({ as-measured($_) }).Array,
            outcome    => self!outcome,
            stopReason => $!stop ne '' ?? $!stop !! $otherwise,
            |%kept);
    }

    #| The best candidate, and its gain on where the work started as a share of that.
    method !the-best-and-what-it-gained(--> Hash) {
        my $gained = $!target.share-gained(%!baseline<measured>, %!best<measured>);
        %( best => as-measured(%!best), gained => $gained.round(0.0001) );
    }

    #| The strongest thing the measurements support, in a word.
    method !outcome(--> Str) {
        return 'achieved' if self!is-met or $!stop eq ALREADY-MET;
        return 'improved' if %!best;
        return 'inconclusive' if $!stop eq CANNOT-MEASURE;
        'no_improvement';
    }

    #| The line for a person once the run has ended: from where to where,
    #| and whether that is the target.
    method in-a-line(--> Str) {
        my $from = $!target.said(%!baseline<measured>);
        return phrase('session.target.no-candidate-passed', metric => $!target.metric, :$from, line => $!target.line)
            unless %!best;
        phrase(self!is-met ?? 'session.target.in-a-line.met' !! 'session.target.in-a-line.not-met',
            metric  => $!target.metric,
            from    => $from,
            to      => $!target.said(%!best<measured>),
            percent => plainly(($!target.share-gained(%!baseline<measured>, %!best<measured>) * 100).round),
            line    => $!target.line);
    }
}

#| One measurement as the receipt keeps it.
my sub as-measured(%found --> Hash) {
    my %kept = <revision attempt measured samples checks verdict reason>
        .grep({ %found{$_}.defined })
        .map({ $_ => %found{$_} });
    doc('TargetMeasurement', |%kept);
}
