# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 models`, `321 choose` and the `321 harness` notes, advice and
# versions say, where saying it takes a choice: one of several sentences, a
# count, or a mark that depends on the terminal.  Each routine is named for
# the moment it is said and asks the dictionary for its pieces by key.  The
# words themselves, with every sentence that needs no choosing, are in
# lib/Do321/Words/EN/Models.rakumod.  lib/Do321/CLI/Command/Models.rakumod
# decides when each is said.
unit module Do321::CLI::Command::Models::Words;

use Do321::Screen::Look;
use Do321::Words;

# --------------------------------------------------------------- 321 models

#| A model's list price, as its row says it.
sub list-price-per-million($in, $out --> Str) is export {
    phrase('models.command.list-price-per-million', in => sprintf('%.2f', $in), out => sprintf('%.2f', $out));
}

# --------------------------------------------------------------- 321 harness recommend

#| The grants or the policy rule out every harness here; the refusals follow.
sub no-harness-may-have-this-work(--> Str) is export {
    phrase('models.command.no-harness-may-have-this-work', mark => glyph('no'));
}

#| What this agent's runs on one harness came to: how many were judged, and how.
sub how-its-runs-were-judged(%e) is export {
    return phrase('models.command.how-its-runs-were-judged.no-runs') if %e<judged> == 0 and %e<runs> == 0;
    return phrase('models.command.how-its-runs-were-judged.none-judged', n => %e<runs>) if %e<judged> == 0;
    phrase('models.command.how-its-runs-were-judged', accepted => %e<accepted>, judged => %e<judged>,
        corrected  => how-many-were(%e<corrected>, 'corrected'),
        rejected   => how-many-were(%e<rejected>, 'rejected'),
        not-judged => how-many-were(%e<runs> > %e<judged> ?? %e<runs> - %e<judged> !! 0, 'not-judged'));
}

# One of the three additions, said only where there is something to say.
my sub how-many-were($how-many, Str $what --> Str) {
    return '' unless $how-many;
    given $what {
        when 'corrected' { phrase('models.command.how-its-runs-were-judged.corrected', corrected => $how-many) }
        when 'rejected'  { phrase('models.command.how-its-runs-were-judged.rejected', rejected => $how-many) }
        default          { phrase('models.command.how-its-runs-were-judged.not-judged', not-judged => $how-many) }
    }
}

#| Beside that: what a run there has cost, where its runs reported one.
sub about-so-much-a-run($usd --> Str) is export {
    phrase('models.command.about-so-much-a-run', usd => usd-words($usd));
}

# --------------------------------------------------------------- 321 choose

#| No harness and model here fit what was asked; the refusals follow.
sub nothing-here-can-run-this(--> Str) is export {
    phrase('models.command.nothing-here-can-run-this', mark => glyph('no'));
}

#| What earlier runs on this plan cost, where any reported a cost.
sub what-earlier-runs-cost($usd, Str $duration, $runs --> Str) is export {
    phrase('models.command.what-earlier-runs-cost', usd => usd-words($usd), :$duration, n => $runs);
}

#| What a run on this plan does when the work proves harder: where it
#| climbs to, what makes it, and how far it may go.
sub it-climbs-one-step($profile, $steps-at-most, Bool :$on-an-unmet-condition --> Str) is export {
    my $when = $on-an-unmet-condition
        ?? phrase('models.command.it-climbs-one-step.when-a-condition-is-unmet')
        !! phrase('models.command.it-climbs-one-step.when-the-harness-fails');
    my $how-far = phrase('models.command.it-climbs-one-step.how-far', n => $steps-at-most);
    phrase('models.command.it-climbs-one-step', :$profile, :$when, :$how-far);
}

# --------------------------------------------------------------- 321 harness check

#| The version promoted for a harness, whether 321 holds it, and the one before.
sub the-version-promoted(Str $promoted, Str $previous, Bool :$held, Bool :$is-installed --> Str) is export {
    my $which = $held         ?? phrase('models.command.the-version-promoted.held')
             !! $is-installed ?? ''
             !!                  phrase('models.command.the-version-promoted.not-installed');
    my $before = $previous ne '' ?? phrase('models.command.the-version-promoted.before', :$previous) !! '';
    phrase('models.command.the-version-promoted', :$promoted, :$which, :$before);
}

# --------------------------------------------------------------- 321 harness pin and rollback

#| A version asked for that is neither installed nor kept beside it.
sub that-version-is-not-on-this-machine($harness, $version, $installed, @kept --> Str) is export {
    return phrase('models.command.that-version-is-not-on-this-machine', :$harness, :$version, :$installed)
        unless @kept;
    phrase('models.command.that-version-is-not-on-this-machine.kept', :$harness, :$version, :$installed,
        kept => @kept.join(', '));
}
