# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Figures;

#| The sums 321 does on a list of figures.  There is one: the middle
#| figure, which a single slow or dear run cannot drag about the way it
#| drags an average.

#| The middle of the figures: the mean of the middle two when there is
#| an even number of them, and nothing at all when there are none.
sub median(@n) is export {
    return Any unless @n;
    my @s = @n.sort;
    @s.elems %% 2 ?? (@s[@s.elems div 2 - 1] + @s[@s.elems div 2]) / 2 !! @s[@s.elems div 2];
}
