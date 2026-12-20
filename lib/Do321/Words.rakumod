# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words;

#| What 321 says to a person, by dotted key:
#|
#|     phrase('packages.no-such-word', word => 'frob')
#|     phrase('packages.digest.files', n => 3)
#|     phrases('mission.help.lines')
#|
#| The sentences are in catalogues under lib/Do321/Words/, one for each
#| part of 321 in each language; the code says which sentence, and with
#| what in it.  The language is the person's (DO_321_LANG, or what their
#| terminal says), falling back to English.
#|
#| The words a program reads (a status, a record of --brief, a field of
#| --json) are not here and are never translated: they stay beside the
#| code a caller depends on.

use Do321::Words::Dictionary;
use Do321::Words::Locale;
use Do321::Words::Catalogues;

# The dictionary this process speaks from, made when it first speaks.
my $spoken;

#| The dictionary 321 speaks from here: the person's language, and the
#| catalogues 321 carries.
sub the-dictionary() is export {
    $spoken //= Do321::Words::Dictionary::Dictionary.new(locale => locale-of(%*ENV), catalogue => &catalogue-for);
}

#| Speak from another dictionary: a test's own, or one in a language
#| the test names.
sub speak-from($dictionary) is export { $spoken = $dictionary }

#| The sentence at a key, with its slots filled from what is named.
sub phrase(Str $key, *%with --> Str) is export { the-dictionary().phrase($key, %with) }

#| The lines at a key, each with its slots filled.
sub phrases(Str $key, *%with --> List) is export { the-dictionary().phrases($key, %with) }
