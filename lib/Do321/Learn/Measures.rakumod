unit module Do321::Learn::Measures;

#| The work done here, read from the runs' receipts and summed: what it
#| cost, how long it took, how often a person had to steer.

use Do321::Learn :DEFAULT, :parts;
use Do321::Learn::Outcomes;

#| The runs of the last days, newest first, each joined to what it was
#| started with and what was said of it.
sub read-work(IO::Path $home, Int :$days = 30, Int :$cap = 2000, DateTime :$now = DateTime.now --> List) is export {
    my $dir = $home.add('runs');
    return () unless $dir.d;
    my %ap = runs-applied($home);
    my %oc = judged-outcomes($home);
    my $floor = $now.earlier(:$days);
    my @out;
    for $dir.dir.grep(*.d).map(*.basename).sort.reverse -> $id {
        last if @out.elems >= $cap;
        my $doc = read-doc($dir.add($id).add('receipt.json')) // next;
        my $started = (try DateTime.new(($doc<startedAt> // '').Str)) // DateTime.new(0);
        last if $started < $floor;
        @out.push(work-of-receipt($id, $doc, $started, %ap{$id} // {}, %oc{$id} // {}));
    }
    @out.List;
}

#| One run as Work: what its receipt says, joined to what it was started
#| with (%applied) and what was said of it (%outcome).
my sub work-of-receipt(Str $id, $doc, DateTime $started, %applied, %outcome --> Work) {
    my $ended = (try DateTime.new(($doc<endedAt> // '').Str)) // $started;
    my %cost = $doc<cost> ~~ Associative ?? $doc<cost>.Hash !! {};
    my $basis = (%cost<basis> // '').Str;
    my $reported = $basis eq 'harness' | 'mixed';
    my $tokens = (%cost<tokens> // 0).Int;
    Work.new(
        :$id,
        agent          => (($doc<agent> // {})<id> // '').Str,
        harness        => (($doc<harness> // {})<adapter> // '').Str,
        status         => ($doc<status> // '').Str,
        :$basis,
        :$started,
        usd            => ($reported ?? (%cost<usd> // 0) !! Any),
        tokens         => ($tokens > 0 ?? $tokens !! Any),
        seconds        => ($ended > $started ?? ($ended - $started) !! 0),
        attempts       => @($doc<attempts> // []).elems,
        version        => (($doc<agent> // {})<version> // '').Str,
        digest         => (($doc<agent> // {})<digest> // '').Str,
        ended          => ($doc<endedAt> // '').Str,
        receipt-digest => ($doc<receiptDigest> // '').Str,
        signature      => (($doc<signature> // {})<value> // '').Str,
        signed-by      => (($doc<signature> // {})<keyId> // '').Str,
        place          => (%applied<place> // '').Str,
        lessons        => @(%applied<lessons> // []),
        task           => (($doc<plan> // {})<task> // '').Str,
        profile        => (($doc<plan> // {})<profile> // '').Str,
        model          => (($doc<plan> // {})<modelName> // '').Str,
        effort         => (($doc<plan> // {})<effort> // '').Str,
        outcome        => (%outcome<outcome> // '').Str,
        cause          => (%outcome<cause> // '').Str,
        driven         => driven-of(%outcome),
    );
}

#| How many times a person stepped in on a run, as its outcome says:
#| each steer and each answer.  Undefined when the outcome said nothing of it.
sub driven-of(%o) is export {
    return Any unless (%o<steers>:exists) || (%o<answered>:exists);
    steers-of(%o) + (%o<answered> // 0).Int;
}

#| How many times a person steered a run: the steers given in words and
#| those reported as a count.
sub steers-of(%o --> Int) is export { @(%o<steers> // []).elems + (%o<steered> // 0).Int }

my sub median(@n) {
    return Any unless @n;
    my @s = @n.sort;
    @s.elems %% 2 ?? (@s[@s.elems div 2 - 1] + @s[@s.elems div 2]) / 2 !! @s[@s.elems div 2];
}

#| What a set of runs adds up to.  Every figure says how many runs it
#| rests on; a run that reported no cost is counted as unknown.
sub sums(@work --> Hash) is export {
    my @priced = @work.grep({ .usd.defined });
    my @counted = @work.grep({ .tokens.defined });
    my @known = @work.grep({ .outcome ne '' });
    %(
        runs => @work.elems,
        finished => @work.grep(*.finished).elems,
        usd => ([+] @priced.map(*.usd)) // 0,
        priced-runs => @priced.elems,
        unpriced-runs => @work.grep({ !.usd.defined && .basis ne 'none' }).elems,
        modelless-runs => @work.grep({ .basis eq 'none' }).elems,
        tokens => ([+] @counted.map(*.tokens)) // 0,
        token-runs => @counted.elems,
        seconds => ([+] @work.map(*.seconds)) // 0,
        retries => ([+] @work.map({ (.attempts - 1) max 0 })) // 0,
        accepted => @work.grep({ .outcome eq 'accepted' }).elems,
        rejected => @work.grep({ .outcome eq 'rejected' }).elems,
        corrected => @work.grep({ .outcome eq 'corrected' }).elems,
        unknown => @work.elems - @known.elems,
        median-usd => median(@priced.map(*.usd)),
        median-seconds => median(@work.map(*.seconds)),
        driven => ([+] @work.grep({ .driven.defined }).map(*.driven)) // 0,
        driven-runs => @work.grep({ .driven.defined }).elems,
        stepped-in-runs => @work.grep({ .driven.defined && .driven > 0 }).elems,
    );
}
