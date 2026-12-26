# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Address;

#| How an operation, a step and a report are named.  An address is
#| place/kind/name with a path under the name, as decision 0003 extends
#| it: local/operation/paydance, local/operation/paydance/7,
#| local/operation/paydance/7/42 and local/operation/paydance/7/42#summary.
#| It is for life: an operation's name never changes; its title may.

#| The parts of a report an address can name, from least to most.
constant PARTS        is export = <headline summary digest findings decisions unresolved next links
                                   dossier manifest receipt>;
#| The parts of a sweep's digest an address can name (Do321::Operations::Sweep).
constant DIGEST-PARTS is export = <headline summary steps decisions findings open contradictions
                                   superseded suggested covers>;

my constant NAME-RX = rx/ ^ <[a..z]> <[a..z0..9-]> ** 1..47 $ /;

sub valid-operation-name(Str $n --> Bool) is export { so $n ~~ NAME-RX }

sub operation-address(Str $name --> Str) is export { "local/operation/$name" }
sub step-address(Str $name, Int $n --> Str) is export { "local/operation/$name/$n" }
sub report-address(Str $name, Int $n, Int $m --> Str) is export { "local/operation/$name/$n/$m" }

#| The operation an address is under, '' where it names none in full.
sub operation-of-a-step(Str $address --> Str) is export {
    my @words = short-address($address).split('/');
    return '' if @words.elems < 2;
    @words[0];
}

#| An address as a person says it: without the local/operation/ every one begins with.
sub short-address(Str $address --> Str) is export { $address.subst(/^ 'local/operation/' /, '') }
