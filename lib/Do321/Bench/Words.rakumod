# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the benchmark says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Bench.rakumod.  lib/Do321/Bench.rakumod decides when
# each is said.
unit module Do321::Bench::Words;

use Do321::Words;

# ------------------------------------------------------------ the report: one line an arm

#| An arm's cost where only some of its runs said one: the sum, and how many said.
sub the-cost-of-those-that-said($usd, $runs --> Str) is export {
    phrase('bench.the-cost-of-those-that-said', usd => sprintf('%.2f', $usd), runs => sprintf('%d', $runs));
}

#| An arm and the models its runs named, in the line of them all.
sub an-arm-and-its-models($arm, $models --> Str) is export {
    phrase('bench.an-arm-and-its-models', :$arm, models => $models || phrase('bench.not-said'));
}

# ------------------------------------------------------------ the report: the same model, through 321 and directly

#| The head of a like-for-like pair: the harness, the model, the effort
#| where one was named, and how many tasks both arms ran.
sub same-model-both-sides($harness, $model, $effort, $tasks --> Str) is export {
    return phrase('bench.same-model-both-sides', :$harness, :$model, n => $tasks) if $effort eq '';
    phrase('bench.same-model-both-sides.with-effort', :$harness, :$model, :$effort, n => $tasks);
}

#| One side of the pair: its runs accepted, and its cost, tokens and time
#| where every run said them.
sub figures-of-a-side(%s --> Str) is export {
    my $cost = %s<usd>.defined
        ?? phrase('bench.figures-of-a-side.cost', usd => sprintf('%.3f', %s<usd>))
        !! phrase('bench.figures-of-a-side.cost-not-said');
    my $tokens = %s<tokens>.defined
        ?? phrase('bench.figures-of-a-side.tokens', tokens => %s<tokens>.round)
        !! phrase('bench.figures-of-a-side.tokens-not-said');
    my $time = %s<seconds>.defined
        ?? phrase('bench.figures-of-a-side.middle-run', seconds => %s<seconds>.round(0.1))
        !! '';
    phrase('bench.figures-of-a-side', accepted => %s<accepted>, runs => %s<runs>, :$cost, :$tokens, :$time);
}

#| What the difference in cost was, as a percentage more or less than the
#| direct side; on few runs it is said not to be evidence yet.
sub a-run-through-it-cost($percent, $enough-runs, :$on-few-runs --> Str) is export {
    my $how-much = how-much-more-or-less($percent);
    return phrase('bench.a-run-through-it-cost', :$how-much) unless $on-few-runs;
    phrase('bench.a-run-through-it-cost.on-few-runs', :$how-much, :$enough-runs);
}

my sub how-much-more-or-less($percent --> Str) {
    return phrase('bench.a-run-through-it-cost.the-same') if $percent == 0;
    return phrase('bench.a-run-through-it-cost.more', percent => abs($percent)) if $percent > 0;
    phrase('bench.a-run-through-it-cost.less', percent => abs($percent));
}

# ------------------------------------------------------------ the versions of a harness

#| One line for an arm on one version: how its runs went, over how many tasks.
sub accepted-on-a-version($arm, $version, $accepted, $runs, $tasks --> Str) is export {
    phrase('bench.accepted-on-a-version', arm => sprintf('%-28s', $arm), version => sprintf('%-28s', $version),
        accepted => sprintf('%s', $accepted), runs => sprintf('%s', $runs), tasks => sprintf('%d', $tasks));
}

#| One of them: the arm, the task, and how it did on each version.
sub it-did-worse(%worse --> Str) is export {
    phrase('bench.it-did-worse', arm => %worse<arm>, task => %worse<task>, was => %worse<was>,
        from => %worse<from>, now => %worse<now>, to => %worse<to>);
}
