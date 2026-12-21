# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::Template;

#| A template is a sentence with named slots in it, as a catalogue holds
#| it: 'there is no "packages {word}"'.  Filling it puts a value in each
#| slot.  The slots are named so a translation can say them in its own
#| order, and can leave one out.
#|
#| A slot is a lower-case name in braces: {word}, {run-id}.  A value is
#| put in as it is and never read for slots of its own, so what a person
#| typed cannot ask for another value.

#| A slot nobody gave a value for.  A sentence with a hole in it is a
#| mistake in the code that asked for it, so it is said plainly.
class X::Do321::Words::Unfilled is Exception {
    has Str $.key;
    has Str $.slot;
    method message(--> Str) { "the words '$!key' have a slot \{$!slot\} that was given no value" }
}

my regex slot { '{' ( <[a..z]> <[a..z 0..9 \-]>* ) '}' }

#| The names of a template's slots, in the order it says them.
sub slots-of(Str $template --> List) is export {
    $template.match(/<slot>/, :g).map({ ~.<slot>[0] }).unique.List;
}

#| The template with each slot filled from %with.
sub fill(Str $template, %with, Str :$key = '' --> Str) is export {
    return $template unless $template.contains('{');   # most sentences have no slot
    $template.subst(/<slot>/, -> $found { value-of(~$found<slot>[0], %with, $key) }, :g);
}

my sub value-of(Str $slot, %with, Str $key --> Str) {
    X::Do321::Words::Unfilled.new(:$key, :$slot).throw unless %with{$slot}:exists;
    %with{$slot}.Str;
}
