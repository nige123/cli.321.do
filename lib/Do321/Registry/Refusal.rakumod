# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Registry::Refusal;

#| What cannot be done with the registry, or with a skill kept from it:
#| said in words a person can act on, and thrown.

class X::Do321::Registry is Exception is export {
    has Str $.message;
}

sub refuse-because(Str $why) is export { X::Do321::Registry.new(message => $why).throw }
