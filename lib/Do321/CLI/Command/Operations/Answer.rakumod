# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Operations::Answer;

#| How a Terrain command takes its options and says its answer: the one
#| Out each writes through, the option takers, and the exit codes.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Operations;

constant EXIT-USAGE = 64;

constant EXIT-FOUND is export = 1;

class Out is export {
    has $.w;
    has $.e;
    has Bool $.json;
    has Bool $.brief;
    method say(*@l) { $!w.say($_) for @l }
    method doc(%d) { $!w.say(encode-json-pretty(%d)) }
    method fail(Str $cmd, Str $m, Str $advice = '', Str $example = '' --> Int) {
        $!e.say("321 $cmd: $m");
        $!e.say(next-text($advice, $example)) if $advice ne '' and not $!brief;
        EXIT-USAGE;
    }
}

#| Pull `--name VALUE` out of the words; the rest stay in order.
sub take-opt(@a, Str $flag --> Str) is export {
    my $i = @a.first(* eq $flag, :k) // return Str;
    my $v = @a[$i + 1] // '';
    @a.splice($i, 2);
    $v;
}

#| Pull every `--name VALUE` out of the words, in the order they came.
sub take-every(@a, Str $flag --> List) is export {
    my @values;
    while (my $v = take-opt(@a, $flag)).defined { @values.push($v) }
    @values.List;
}

#| An address as a person types it: without the 'local/operation/' every
#| local one begins with.
sub as-typed($address) is export { $address.subst('local/operation/', '') }
