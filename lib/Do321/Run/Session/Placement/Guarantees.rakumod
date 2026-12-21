# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Placement::Guarantees;

#| What a receipt says of each thing a run had to be held to: who holds
#| it and how far that claim has been taken, or that no harness here
#| could; and why the harness that runs it was the one chosen.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Words;

#| Whether a harness that was passed over said it could not hold this requirement.
my sub could-not-hold($rejection, $requirement --> Bool) {
    so $rejection.missing.first(*.starts-with($requirement.feature ~ ' '));
}

#| The requirements no harness here could hold, of those asked.
sub what-nobody-could-hold(@requirements, @rejections --> List) is export {
    @requirements.grep(-> $r { @rejections.first({ could-not-hold($_, $r) }) }).List;
}

#| The guarantee for one thing no harness here could hold, naming
#| the harnesses that said so.
sub unheld-guarantee($requirement, @rejections --> Hash) is export {
    my $who = @rejections.grep({ could-not-hold($_, $requirement) }).map(*.adapter).join(', ');
    doc('Guarantee',
        name   => $requirement.feature,
        why    => $requirement.reason,
        status => GUARANTEE-UNAVAILABLE,
        detail => phrase('runner.they-could-not-hold-it', harnesses => $who)
    );
}

#| The guarantee for one thing the chosen harness holds, and how far
#| that claim has been taken.
sub held-guarantee($requirement, %by, %seen --> Hash) is export {
    my @grants = @($requirement.grants);
    doc('Guarantee',
        name     => $requirement.feature,
        why      => $requirement.reason,
        status   => GUARANTEE-ENFORCED,
        by       => (%by{$requirement.feature} // 'harness').Str,
        evidence => (%seen{$requirement.feature} ?? 'seen_on_harness' !! 'declared'),
        |(@grants ?? (detail => phrase('runner.it-is-held-to', grants => @grants.join(', '))) !! ())
    );
}

#| Why this harness was chosen: by name, by the order policy prefers,
#| or by the order harnesses are tried here.
sub why-this-harness(Str $harness, Str $asked-for, %policy --> Str) is export {
    return phrase('runner.it-was-asked-for-by-name') if $asked-for ne '';
    return phrase('runner.first-that-policy-prefers') if is-in($harness, @(%policy<preferred> // []));
    phrase('runner.first-in-the-order-tried-here');
}
