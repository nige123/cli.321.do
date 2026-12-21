# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 value` and `321 outcome` say, where saying it takes a choice: one
# of several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Value.rakumod.
# lib/Do321/CLI/Command/Value.rakumod decides when each is said.
unit module Do321::CLI::Command::Value::Words;

use Do321::Words;

# ---- value: a word it could not read

# ---- value baseline: a person's own estimate

# ---- value: the title, and a period with nothing in it

#| The title's summary: the period, then whose runs and where, when asked.
sub the-runs-added-up(Str $since, Str $agent, Str $place-name, Bool :$here --> Str) is export {
    phrase('value.the-runs-added-up', :$since,
        agent => $agent ne '' ?? phrase('value.the-runs-added-up.agent', :$agent) !! '',
        place => $here ?? phrase('value.the-runs-added-up.place', :$place-name) !! '');
}

# ---- value: the totals

# ---- value: what was saved

#| The estimate, with every figure it is made of, so it can be checked.
#| The figures arrive already said as money and as time.
sub about-this-much-saved(Str $net, $accepted, Str $time, Str $worth, Str $spend, $spend-is-a-floor --> Str) is export {
    return phrase('value.about-this-much-saved', :$net, :$accepted, :$time, :$worth, :$spend)
        unless $spend-is-a-floor;
    phrase('value.about-this-much-saved.at-least', :$net, :$accepted, :$time, :$worth, :$spend);
}

# ---- value: this period against the one before

#| One measure, before and now.  The arrow, the change and the figures
#| arrive already worked out; the verdict is one of the two below, or ''.
sub a-measure-before-and-now(
    $measure, $arrow, $by, $before, $runs-before, $now, $runs-now, $verdict --> Str
) is export {
    phrase('value.a-measure-before-and-now', measure => sprintf('%-12s', $measure),
        arrow => sprintf('%s', $arrow), by => sprintf('%s', $by), before => sprintf('%s', $before),
        runs-before => sprintf('%d', $runs-before), now => sprintf('%s', $now),
        runs-now => sprintf('%d', $runs-now), verdict => sprintf('%s', $verdict));
}

# ---- value: the runs by agent, harness or place

# ---- value: the one next step

# ---- outcome: a word it could not read

# ---- outcome: what was said, and where it is kept

#| The kind of judge, and the conditions it found not met.
sub the-judge-and-what-was-not-met($kind, @unmet --> Str) is export {
    return "$kind" unless @unmet;
    phrase('value.the-judge-and-what-was-not-met.not-met', :$kind, unmet => @unmet.join('; '));
}

# ---- outcome: what it taught

#| How often a person had to step in while it ran.
sub a-person-stepped-in($steers, $answers --> Str) is export {
    phrase('value.a-person-stepped-in',
        steers  => phrase('value.a-person-stepped-in.steers', n => $steers),
        answers => phrase('value.a-person-stepped-in.answers', n => $answers));
}

# ---- outcome: the one next step
