# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Bench::Compare;

use Do321::Figures;
use Do321::Settings;
use Do321::Words;

#| One optional thing, taken away: the same tasks from the same start,
#| done with it and without it, set side by side a pair at a time.
#|
#| A pair is one task done both ways.  The side whose work the task's
#| own check accepts, where the other's is not, wins the pair; both or
#| neither is a tie; a pair with a side missing, or a side that could
#| not be held to the same rules, is invalid and counts for nothing.
#| Work a check refused never wins, whatever it cost.
#|
#| What is said of the pairs is one of COMPARISON-SAYS.  It is said with
#| how many pairs there were and how likely a split that lopsided is by
#| chance: a few pairs that all went one way are a few pairs, and no
#| difference seen is not proof there is none.  The lines drawn are
#| heuristics (COMPARE-MOST-CHANCE, COMPARE-FEWEST-PAIRS).
#|
#| Nothing here runs anything.  It reads results: tools/bench makes them.

constant SCHEMA-BENCH-COMPARISON is export = '321.bench-comparison.v1';
constant COMPARISON-SAYS is export = <helpful harmful redundant inconclusive not-supplied invalid>;

#| One side of the pairs: its runs as they were found.
class ComparedSide is export {
    has Str $.arm;
    has @.runs;

    method accepted(--> Int) { @!runs.grep({ so .<accepted> }).elems }
    method refused(--> Int) { @!runs.elems - self.accepted }

    #| What it is known to have cost, and of how many runs: a run whose
    #| cost nobody reported is counted apart and never as nothing.
    method runs-with-a-known-cost(--> List) { @!runs.grep({ .<usd>.defined }).List }
    method runs-with-no-known-cost(--> Int) { @!runs.elems - self.runs-with-a-known-cost.elems }
    method known-cost { self.runs-with-a-known-cost ?? [+] self.runs-with-a-known-cost.map(*<usd>) !! Any }

    #| Cost for each piece of accepted work, only where every run said
    #| its cost and something was accepted.
    method cost-per-accepted {
        return Any if self.runs-with-no-known-cost > 0 or self.accepted == 0;
        self.known-cost / self.accepted;
    }

    method median-seconds { median(@!runs.grep({ .<seconds>.defined }).map(*<seconds>)) }
    method median-told { median(@!runs.grep({ .<toldTokens>.defined }).map(*<toldTokens>)) }

    #| Which checks did not hold, and in how many of its runs.
    method failures-by-check(--> Hash) {
        my %failed;
        for @!runs.grep({ .<checks> ~~ Associative }) -> %run {
            %failed{.key}++ for %run<checks>.grep({ not so .value });
        }
        %failed;
    }

    #| What it ran on, as its runs say: each distinct model, harness and version.
    method ran-on(--> Hash) {
        %( <model harness harnessVersion>.map(-> $what {
            $what => @!runs.map({ (.{$what} // '').Str }).grep(* ne '').unique.sort.List
        }) );
    }

    method as-a-document(--> Hash) {
        %(
            arm                => $!arm,
            runs               => @!runs.elems,
            accepted           => self.accepted,
            refused            => self.refused,
            failuresByCheck    => self.failures-by-check,
            knownCostUsd       => self.known-cost,
            runsWithKnownCost  => self.runs-with-a-known-cost.elems,
            runsWithNoKnownCost => self.runs-with-no-known-cost,
            costPerAcceptedUsd => self.cost-per-accepted,
            medianSeconds      => self.median-seconds,
            medianToldTokens   => self.median-told,
            ranOn              => self.ran-on,
        );
    }
}

#| The pairs of one comparison, and what they say.
class PairedComparison is export {
    has Str $.with;
    has Str $.without;
    has @.pairs;        # each: %( task, pair, with => a run or Nil, without => a run or Nil )

    #| The same tasks under two arms, paired: the first run of a task
    #| with it beside the first without, the second beside the second.
    method of-results(@results, Str :$with!, Str :$without! --> PairedComparison) {
        my %runs = @results.grep({ (.<arm> // '') eq $with | $without }).classify({ (.<task> // '').Str });
        my @pairs = %runs.keys.sort.map({ |the-pairs-of-a-task($_, %runs{$_}, $with, $without) });
        self.new(:$with, :$without, :@pairs);
    }

    #| One task's runs under the two arms, paired in the order they were made.
    my sub the-pairs-of-a-task(Str $task, @runs, Str $with, Str $without --> List) {
        my @a = @runs.grep({ .<arm> eq $with });
        my @b = @runs.grep({ .<arm> eq $without });
        (^(@a.elems max @b.elems)).map(-> $pair { %( :$task, :$pair, with => @a[$pair], without => @b[$pair] ) }).List;
    }

    my sub is-usable($run --> Bool) { $run.defined and not so $run<invalid> }
    my sub is-whole(%pair --> Bool) { is-usable(%pair<with>) and is-usable(%pair<without>) }
    my sub accepted($run --> Bool) { so $run<accepted> }

    method valid(--> List) { @!pairs.grep({ is-whole($_) }).List }
    method invalid(--> Int) { @!pairs.elems - self.valid.elems }
    method wins(--> Int) { self.valid.grep({ accepted(.<with>) and not accepted(.<without>) }).elems }
    method losses(--> Int) { self.valid.grep({ accepted(.<without>) and not accepted(.<with>) }).elems }
    method ties(--> Int) { self.valid.elems - self.wins - self.losses }
    method ties-both-accepted(--> Int) { self.valid.grep({ accepted(.<with>) and accepted(.<without>) }).elems }

    method side(Str $which --> ComparedSide) {
        ComparedSide.new(arm => ($which eq 'with' ?? $!with !! $!without), runs => self.valid.map({ .{$which} }));
    }

    #| In how many valid pairs the thing compared was really supplied,
    #| where the runs say; undefined where they do not.
    method supplied {
        my @said = self.valid.map({ .<with><supplied> }).grep(*.defined);
        return Any unless @said;
        @said.grep({ so $_ }).elems;
    }

    #| How likely a split at least this lopsided is, if the thing made
    #| no difference: the sign test over the pairs that went one way or
    #| the other.  1 where none did.
    method chance(--> Numeric) {
        my $decided = self.wins + self.losses;
        return 1 if $decided == 0;
        my $fewer = self.wins min self.losses;
        my $tail = [+] (0 .. $fewer).map({ ways-to-choose($decided, $_) });
        (2 * $tail / 2 ** $decided) min 1;
    }

    #| What the pairs say: one of COMPARISON-SAYS.
    method says(--> Str) {
        return 'invalid' unless self.valid;
        return 'not-supplied' if self.supplied.defined and self.supplied == 0;
        return self!says-of-no-difference if self.wins + self.losses == 0;
        return 'inconclusive' if self.chance > COMPARE-MOST-CHANCE;
        self.wins > self.losses ?? 'helpful' !! 'harmful';
    }

    #| No pair went either way: redundant only where the work was
    #| accepted both ways in enough pairs to be worth saying.
    method !says-of-no-difference(--> Str) {
        return 'inconclusive' if self.ties-both-accepted < self.valid.elems;
        self.valid.elems >= COMPARE-FEWEST-PAIRS ?? 'redundant' !! 'inconclusive';
    }

    method as-a-document(--> Hash) {
        %(
            schema   => SCHEMA-BENCH-COMPARISON,
            with     => self.side('with').as-a-document,
            without  => self.side('without').as-a-document,
            pairs    => @!pairs.elems,
            valid    => self.valid.elems,
            invalid  => self.invalid,
            wins     => self.wins,
            losses   => self.losses,
            ties     => self.ties,
            supplied => self.supplied,
            chance   => self.chance.round(0.0001),
            says     => self.says,
            heuristics => %(
                mostChance  => COMPARE-MOST-CHANCE,
                fewestPairs => COMPARE-FEWEST-PAIRS,
            ),
        );
    }

    #| The pairs in one line, as a table gives them.
    method in-a-row(Str $name --> Str) {
        sprintf('%-30s %5d %5d %6d %5d %7d   %s',
            $name, self.valid.elems, self.wins, self.losses, self.ties, self.invalid, self.says-in-words);
    }

    method says-in-words(--> Str) {
        my $chance = (self.chance * 100).round ~ '%';
        given self.says {
            when 'helpful'      { phrase('bench.compare.helpful', :$chance) }
            when 'harmful'      { phrase('bench.compare.harmful', :$chance) }
            when 'redundant'    { phrase('bench.compare.redundant', pairs => self.valid.elems) }
            when 'not-supplied' { phrase('bench.compare.not-supplied') }
            when 'invalid'      { phrase('bench.compare.invalid') }
            default             { phrase('bench.compare.inconclusive', :$chance) }
        }
    }

    #| What each side cost, said only as far as it is known.
    method cost-in-words(Str $which --> Str) {
        my $side = self.side($which);
        my @bases = $side.runs.map({ (.<costBasis> // '').Str }).unique;
        return phrase('bench.compare.no-model-was-called') if @bases.elems == 1 and @bases[0] eq 'none';
        my $unknown = $side.runs-with-no-known-cost;
        my $none-is-known = $side.runs-with-a-known-cost.elems == 0;
        return phrase('bench.compare.cost-unknown', runs => $side.runs.elems) if $none-is-known;
        phrase('bench.compare.cost-known',
            usd     => $side.known-cost.round(0.0001),
            runs    => $side.runs-with-a-known-cost.elems,
            unknown => $unknown,
        );
    }
}

#| How many ways there are to choose k of n.
my sub ways-to-choose(Int $n, Int $k --> Int) {
    return 1 if $k == 0;
    ([*] ($n - $k + 1 .. $n)) div ([*] 1 .. $k);
}

sub comparison-header(--> Str) is export {
    sprintf('%-30s %5s %5s %6s %5s %7s   %s', 'set', 'pairs', 'wins', 'losses', 'ties', 'invalid', 'says');
}
