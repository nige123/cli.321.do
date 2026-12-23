# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Cost;

#| What a run cost, as a receipt says it.  A cost carries its basis: none
#| when no model was used, harness when the harness reported it, unreported
#| when a harness ran and reported nothing, mixed once attempts differ.
#| A zero without a basis is unknown, not free.

use Do321::Protocol::Shape;
use Do321::Protocol;

#| A cost as a receipt shows it: money nobody reported is null, never
#| a zero that reads as free.  A figure that was given stands.  Turns
#| and tokens stay as counted.
sub priced(%c --> Hash) is export {
    return %c unless (%c<basis> // '') eq COST-UNREPORTED;
    return %c if (%c<usd> // 0);
    my %p = %c;
    %p<usd> = Nil;
    %p;
}

#| Two costs as one: the money, turns and tokens added, on the basis the
#| later one stands on, or mixed where the two differ.
sub add-cost(%a, %b --> Hash) is export {
    my $basis = %b<basis> // '';
    $basis = COST-UNREPORTED if $basis eq '';
    if (%a<basis> // '') ne '' and %a<basis> ne $basis { $basis = COST-MIXED }
    doc('Cost',
        usd    => (%a<usd> // 0) + (%b<usd> // 0),
        turns  => (%a<turns> // 0) + (%b<turns> // 0),
        tokens => (%a<tokens> // 0) + (%b<tokens> // 0),
        basis  => $basis
    );
}
