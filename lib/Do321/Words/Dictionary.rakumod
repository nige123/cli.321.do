# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::Dictionary;

#| The dictionary: every sentence 321 says to a person, found by a dotted
#| key and said in their language.
#|
#|     $dictionary.phrase('packages.no-such-word', %( word => 'frob' ))
#|
#| The first part of a key names the part of 321 that speaks
#| ('packages'), and its words are kept together in a catalogue: a hash
#| of key to template.  A catalogue is read the first time its part
#| speaks.  What a catalogue holds for a key is one of three things:
#|
#|   a template                       one sentence, with named slots
#|   one => ..., other => ...         a counted sentence; :n chooses
#|   a list of templates              lines said together
#|
#| The dictionary is given its catalogues as a routine, so a test hands
#| it a few sentences of its own and reads exactly what would be said.

use Do321::Words::Template;
use Do321::Words::Locale;

#| A key no catalogue has, in any language the person is spoken to in.
class X::Do321::Words::Missing is Exception {
    has Str $.key;
    method message(--> Str) { "321 has no words for '$!key'" }
}

class Dictionary is export {
    #| The locale it speaks in: 'en', 'en-gb', 'fr'.
    has Str $.locale = THE-LANGUAGE-OF-EVERY-SENTENCE;

    #| The catalogue of a part in a language: (language, part) to a hash,
    #| empty where nobody has written one.
    has &.catalogue is required;

    #| The catalogues read so far, by language and part.
    has %!read;
    has %!found;

    #| The sentence at a key, with its slots filled.
    method phrase(Str $key, %with = %() --> Str) {
        my $entry = self!entry-at($key);
        return fill(self!form-for($entry, %with, $key), %with, :$key) if $entry ~~ Associative;
        fill($entry.Str, %with, :$key);
    }

    #| The lines at a key, each with its slots filled.
    method phrases(Str $key, %with = %() --> List) {
        self!entry-at($key).map({ fill($_, %with, :$key) }).List;
    }

    #| Whether a key has words, in this locale or one it falls back to.
    method knows(Str $key --> Bool) { self!found-at($key).defined }

    #| The names of the slots the words at a key take.
    method slots-at(Str $key --> List) {
        my $entry = self!entry-at($key);
        my @templates = $entry ~~ Associative ?? $entry.values !! $entry.list;
        @templates.map({ |slots-of($_) }).unique.sort.List;
    }

    # A key is looked up once: Mission Control asks for the same words
    # many times a second.
    method !entry-at(Str $key) {
        %!found{$key} //= self!found-at($key) // X::Do321::Words::Missing.new(:$key).throw;
    }

    # The nearest language that has the key: the place's own variant
    # first, then the language, then English.
    method !found-at(Str $key) {
        my $part = $key.split('.').head;
        for looked-up-in($!locale) -> $language {
            my %words = self!words-of($language, $part);
            return %words{$key} if %words{$key}:exists;
        }
        Nil;
    }

    method !words-of(Str $language, Str $part --> Hash) {
        %!read{"$language/$part"} //= &!catalogue($language, $part);
    }

    # A counted sentence says its number: the form is chosen by :n as
    # the locale counts, and 'other' is said where a form is not given.
    # A 'zero' form, where a sentence has one, is what is said of none.
    method !form-for(%forms, %with, Str $key --> Str) {
        X::Do321::Words::Unfilled.new(:$key, slot => 'n').throw unless %with<n>:exists;
        return %forms<zero>.Str if %with<n> == 0 and (%forms<zero>:exists);
        (%forms{counted-as($!locale, %with<n>)} // %forms<other>).Str;
    }
}
