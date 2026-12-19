unit module Do321::Harness::Recommend;

use Do321::Learn;

#| Which harness to run an agent on, as advice.
#|
#| It is advice and never a choice made for anyone: 321 goes on taking
#| the harnesses in the order policy and the registry give, and a person
#| who wants another names it (--harness).  Nothing here routes work.
#|
#| It is asked only about harnesses that may have the work.  Whether a
#| harness holds the package to its grants, and whether policy lets the
#| work go to it (its provider, what it keeps, what it can reach), is
#| settled before this is called, and nothing recorded here can bring a
#| harness back that was refused there.
#|
#| It reads what this machine recorded of its own runs of this agent,
#| and what a person or a work system said came of them.  Nothing is
#| read from anywhere else and nothing is sent.  A finished run nobody
#| judged says nothing about how good a harness is, and fewer judged
#| runs than MIN-SAMPLE on a harness is not evidence.

constant SCHEMA-RECOMMENDATION is export = 'harness-recommendation.v1';

my sub median(@n) {
    return Any unless @n;
    my @s = @n.sort;
    @s.elems %% 2 ?? (@s[@s.elems div 2 - 1] + @s[@s.elems div 2]) / 2 !! @s[@s.elems div 2];
}

#| One harness's runs of the agent, summed.
sub harness-evidence(Str $harness, @work --> Hash) is export {
    my @w = @work.grep({ .harness eq $harness });
    # a run that went wrong for its request, what it was given to know or
    # the authority it held says nothing of the harness it ran on
    my @judged = @w.grep({ .outcome ne '' && !(.cause eq 'request' | 'context' | 'authority') });
    my @priced = @w.grep({ .usd.defined });
    my @driven = @w.grep({ .driven.defined });
    %(
        :$harness,
        runs          => @w.elems,
        judged        => @judged.elems,
        accepted      => @judged.grep({ .outcome eq 'accepted' }).elems,
        corrected     => @judged.grep({ .outcome eq 'corrected' }).elems,
        rejected      => @judged.grep({ .outcome eq 'rejected' }).elems,
        steppedIn     => @driven.grep({ .driven > 0 }).elems,
        drivenRuns    => @driven.elems,
        medianUsd     => median(@priced.map(*.usd)),
        pricedRuns    => @priced.elems,
        medianSeconds => median(@w.map(*.seconds)),
        enough        => @judged.elems >= MIN-SAMPLE,
    );
}

#| The advice.  @may is the harnesses that may have this work, in the
#| order 321 would take them; @work is the agent's recorded runs.
#|   basis  'evidence'  judged runs set one harness ahead
#|          'level'     enough on two or more, and nothing between them
#|          'one'       only one has enough judged runs: nothing to compare
#|          'order'     not enough anywhere: the order is all there is
#|          'none'      no harness may have this work
sub recommend-harness(@may, @work --> Hash) is export {
    my @rows = @may.map({ harness-evidence($_, @work) });
    my %r =
        schema    => SCHEMA-RECOMMENDATION,
        harnesses => @rows,
        minSample => MIN-SAMPLE,
        pick      => '',
        basis     => 'none',
        why       => '';
    return %( |%r, why => 'no harness here may have this work' ) unless @may;
    my $first = @may[0];
    my @enough = @rows.grep(*<enough>);
    return %( |%r, pick => $first, basis => 'order', why => why-in-order(@may) ) if @enough.elems == 0;
    return %( |%r, pick => $first, basis => 'one', why => why-only-one(@may, @enough[0]) ) if @enough.elems == 1;
    %( |%r, |weighed($first, @enough) );
}

#| Why the order is the advice when no harness has enough judged runs.
my sub why-in-order(@may --> Str) {
    @may.elems == 1
        ?? 'it is the only harness here that may have this work'
        !! "no harness has {MIN-SAMPLE} judged runs of this agent yet, so there is nothing to tell them apart; "
           ~ "this is the order 321 takes them in";
}

#| Why the order is the advice when only one harness has enough judged
#| runs: one alone is not a comparison.
my sub why-only-one(@may, %e --> Str) {
    @may.elems == 1
        ?? "it is the only harness here that may have this work; "
           ~ "%e<accepted> of %e<judged> judged runs on it were accepted"
        !! "only %e<harness> has enough judged runs to say anything (%e<accepted> of %e<judged> accepted), "
           ~ "and one harness alone is not a comparison; this is the order 321 takes them in";
}

#| Two or more have enough judged runs: the pick, the basis and why.
#| The share accepted as it stood; then fewer runs a person had to step
#| in on.  Cost never outranks either.
my sub weighed($first, @enough --> Hash) {
    my sub share(%e) { %e<accepted> / %e<judged> }
    my @best = @enough.sort({ -share($_) });
    my ($a, $b) = @best[0], @best[1];
    if share($a) == share($b) {
        my $said = @enough.map({ "{.<harness>} {.<accepted>} of {.<judged>} accepted" }).join(', ');
        my $why = "nothing between them on what was said: " ~ $said ~ '; this is the order 321 takes them in';
        return %( pick => $first, basis => 'level', :$why );
    }
    my $thin = @enough.map(*<judged>).min < 10;
    my $against = @best[1 .. *].map({ "{.<harness>} {.<accepted>} of {.<judged>}" }).join(', ');
    my $why = "{$a<harness>} {$a<accepted>} of {$a<judged>} judged runs accepted, against " ~ $against
        ~ ($thin ?? '; few runs, so a lean and not a finding' !! '');
    %( pick => $a<harness>, basis => 'evidence', :$why );
}
