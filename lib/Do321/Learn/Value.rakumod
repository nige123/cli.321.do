# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Value;

#| What the work was worth: one period compared with another, the baseline
#| a person states, and savings said only with their basis.

use Do321::Run::Dir;
use Do321::Learn;
use Do321::Learn::Files;
use Do321::Learn::Words;
use Do321::Clock;
use Do321::Words;

sub value-baseline-file(IO::Path $home --> IO::Path) is export { $home.add('learn').add('baseline.json') }

#| This period's runs against the period before, like with like: the
#| same agent on the same harness doing the same kind of work.  A group
#| is compared only where each period has MIN-SAMPLE finished runs of it,
#| and each measure only where both sides have MIN-SAMPLE runs that
#| recorded it; nothing else is said.  Each comparison carries both
#| figures and how many runs each rests on.  Lower is better for time,
#| cost and stepping in; higher for acceptance.
sub compare-periods(@now, @before --> List) is export {
    my sub key($w) { like-with-like($w.who, $w.harness, $w.task) }
    my %n = @now.grep(*.finished).classify(&key);
    my %b = @before.grep(*.finished).classify(&key);
    my @out;
    for %n.keys.sort -> $k {
        my @a = @(%b{$k} // []);
        my @c = @(%n{$k});
        next unless @a >= MIN-SAMPLE;
        next unless @c >= MIN-SAMPLE;
        my sub med(@x) { my @s = @x.sort; @s ?? (@s %% 2 ?? (@s[@s/2 - 1] + @s[@s/2]) / 2 !! @s[@s div 2]) !! Any }
        my sub mean(@x) { @x ?? ([+] @x) / @x !! Any }
        my sub measure(Str $what, &pick, Str $better, Bool :$rate = False) {
            my @x = @a.map(&pick).grep(*.defined);
            my @y = @c.map(&pick).grep(*.defined);
            return unless @x >= MIN-SAMPLE;
            return unless @y >= MIN-SAMPLE;
            my ($was, $is) = $rate ?? (mean(@x), mean(@y)) !! (med(@x), med(@y));
            return unless $was.defined;
            return unless $is.defined;
            @out.push(%(
                group      => $k,
                measure    => $what,
                before     => $was,
                now        => $is,
                runsBefore => @x.elems,
                runsNow    => @y.elems,
                :$rate,
                change     => ($was == 0 ?? Any !! ($is - $was) / $was),
                better     => $better,
            ));
        }
        measure('median time', { .seconds > 0 ?? .seconds !! Any }, 'lower');
        measure('median cost', { .usd }, 'lower');
        measure('stepped in', { .driven.defined ?? (.driven > 0 ?? 1 !! 0) !! Any }, 'lower', :rate);
        measure('accepted', { accepted-as-a-number($_) }, 'higher', :rate);
    }
    @out.List;
}

#| 1 for a run a person accepted and 0 for one they judged otherwise; Any
#| where nobody judged it, or it went wrong for a reason not the agent's.
my sub accepted-as-a-number($w) {
    return Any if $w.outcome eq '' or ($w.cause (elem) NOT-THE-AGENT);
    $w.outcome eq 'accepted' ?? 1 !! 0;
}

sub baseline(IO::Path $home) is export { read-doc(value-baseline-file($home)) }

#| A person's own estimate of what an accepted piece of work would have
#| taken them: minutes each, and what an hour of theirs is worth.
sub set-baseline(IO::Path $home, Numeric $minutes, Numeric $rate, Str :$note = '' --> Hash) is export {
    private-dir($home);
    private-dir($home.add('learn'));
    my %b =
        minutes  => $minutes,
        rate     => $rate,
        currency => 'USD',
        note     => $note,
        setAt    => now-to-the-second();
    write-doc(value-baseline-file($home), %b);
    %b;
}

#| An estimate of what was saved, or why none can be given.  It counts
#| only work a person accepted, sets the whole spend against it (failed
#| runs and retries included), and says its assumptions.
sub savings(%sum, $base --> Hash) is export {
    return %( known => False, why => phrase('learning.no-baseline-stated') )
        unless $base ~~ Associative;
    return %(
        known => False,
        why   => phrase('learning.not-enough-comparable-work-yet',
            accepted => %sum<accepted>, needed => MIN-SAMPLE),
    ) if %sum<accepted> < MIN-SAMPLE;
    my $minutes = %sum<accepted> * $base<minutes>;
    my $worth = $minutes / 60 * $base<rate>;
    %(
        known          => True,
        accepted       => %sum<accepted>,
        minutes        => $minutes,
        worth          => $worth,
        spend          => %sum<usd>,
        net            => $worth - %sum<usd>,
        spend-is-floor => (%sum<unpriced-runs> > 0),
        assumption     => phrase('learning.the-baseline-assumed',
            minutes => $base<minutes>, rate => $base<rate>),
    );
}

sub money($n --> Str) is export { $n.defined ?? sprintf('$%.2f', $n) !! phrase('learning.the-cost-was-not-reported') }

sub duration(Numeric $s --> Str) is export {
    my $t = $s.Int;
    return sprintf('%dh %02dm', $t div 3600, ($t div 60) % 60) if $t >= 3600;
    return sprintf('%dm %02ds', $t div 60, $t % 60) if $t >= 60;
    "{$t}s";
}

sub count-text(Int $n --> Str) is export {
    $n >= 1_000_000 ?? sprintf('%.1fM', $n / 1_000_000) !! $n >= 10_000 ?? sprintf('%.0fk', $n / 1000) !! $n.Str;
}
