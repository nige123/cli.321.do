# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Target;

#| The target a package sets for a measure of its work: a number, the
#| line it is to cross, and how the number is taken.  "The median render
#| time, under 1500 ms" is a target; so is "coverage, at least 80".
#|
#| Here is the target's own arithmetic and nothing else: whether a
#| measurement meets it, which of two is the better, how much better,
#| and how several samples become the one figure.  It runs nothing and
#| keeps no state, so every answer is the same each time it is asked.

use Do321::Settings;

constant MINIMISE is export = 'minimise';
constant MAXIMISE is export = 'maximise';

class Target is export {
    has Str $.metric;               # what is measured, by name
    has Str $.unit = '';            # what it is counted in, for a person
    has Str $.direction;            # minimise or maximise
    has Str $.operator;             # lt, le, gt or ge
    has $.value;                    # the line to cross
    has Int $.condition = 0;        # the done condition it decides, from 1; 0 where it decides none
    has Str $.revision;             # the commit the work starts from, and the baseline is measured at
    has $.expected = 0;             # what the baseline was expected to measure; 0 where nobody said
    has $.tolerance = 0;            # how far from that it may be, as a share of it
    has Str $.check;                # the package's check that prints the measurement
    has Str $.statistic = 'median'; # how its samples become one figure
    has Int $.warmups = 0;          # runs made and thrown away first
    has Int $.samples = 1;          # runs that count
    has Int $.max-attempts;         # the most attempts the agent is given
    has Int $.stalled-after = 0;    # this many attempts in a row without progress end it; 0 where no number does
    has $.minimum-improvement = 0;  # the least gain that counts as progress

    #| The target of a package's completion, or none where it sets none.
    method of(%completion --> Target) {
        my $t = %completion<target>;
        return Target unless $t ~~ Associative and $t;
        Target.new(
            metric              => ~$t<metric>,
            unit                => ~($t<unit> // ''),
            direction           => ~$t<direction>,
            operator            => ~$t<operator>,
            value               => $t<value>,
            condition           => ($t<condition> // 0).Int,
            revision            => ~$t<baseline><revision>,
            expected            => $t<baseline><expected> // 0,
            tolerance           => $t<baseline><tolerance> || BASELINE-TOLERANCE,
            check               => ~$t<measure><check>,
            statistic           => ~($t<measure><statistic> || 'median'),
            warmups             => ($t<measure><warmups> // 0).Int,
            samples             => (($t<measure><samples> // 0) || 1).Int,
            max-attempts        => $t<stop><maxAttempts>.Int,
            stalled-after       => ($t<stop><attemptsWithoutProgress> // 0).Int,
            minimum-improvement => $t<stop><minimumImprovement> // 0,
        );
    }

    #| True where a measurement crosses the line.  The line is tested as
    #| written: under 1500 is not met by 1500 itself.
    method is-met($measured --> Bool) {
        given $!operator {
            when 'lt' { $measured <  $!value }
            when 'le' { $measured <= $!value }
            when 'gt' { $measured >  $!value }
            default   { $measured >= $!value }
        }
    }

    #| How much better one measurement is than another, in the unit:
    #| above zero where it is better, below where it is worse.
    method gain($from, $to) { $!direction eq MINIMISE ?? $from - $to !! $to - $from }

    #| True where one measurement is better than another by any amount.
    method is-better($this, $than --> Bool) { self.gain($than, $this) > 0 }

    #| True where the gain is enough to count as progress.
    method is-progress($from, $to --> Bool) {
        my $gain = self.gain($from, $to);
        $gain > 0 and $gain >= $!minimum-improvement;
    }

    #| The gain as a share of where it started: 0.42 is 42% better.
    method share-gained($from, $to) {
        return 0 if $from == 0;
        self.gain($from, $to) / $from.abs;
    }

    #| True where a baseline is what the package expected, near enough.
    method is-as-expected($measured --> Bool) {
        return True if $!expected == 0;
        ($measured - $!expected).abs <= $!expected.abs * $!tolerance;
    }

    #| Several samples as the one figure the target is held to.
    method figure-of(@samples) {
        my @sorted = @samples.sort;
        given $!statistic {
            when 'mean' { @sorted.sum / @sorted.elems }
            when 'min'  { @sorted.head }
            when 'max'  { @sorted.tail }
            default     { the-median-of(@sorted) }
        }
    }

    #| A measurement as a person reads it: "1390 ms".
    method said($measured --> Str) { plainly($measured) ~ ($!unit eq '' ?? '' !! " $!unit") }

    #| The line as a person reads it: "under 1500 ms".
    method line(--> Str) {
        my $words = do given $!operator {
            when 'lt' { 'under' }
            when 'le' { 'at most' }
            when 'gt' { 'over' }
            default   { 'at least' }
        }
        $words ~ ' ' ~ self.said($!value);
    }
}

#| The middle of sorted numbers: the middle one, or the mean of the two in the middle.
my sub the-median-of(@sorted) {
    my $middle = @sorted.elems div 2;
    return @sorted[$middle] unless @sorted.elems %% 2;
    (@sorted[$middle - 1] + @sorted[$middle]) / 2;
}

#| A number without a tail it does not need: 1390, 0.5, 2.25.
sub plainly($n --> Str) is export {
    return $n.Int.Str if $n == $n.Int;
    $n.round(0.001).Str;
}
