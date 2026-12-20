# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::Catalogues;

#| Where each part's words are kept, by language.  A catalogue is a
#| module of its own, lib/Do321/Words/<LANGUAGE>/<Part>.rakumod, and is
#| read the first time its part speaks and not before, so 321 starts by
#| reading the words of the one command it was asked.
#|
#| A new part, or a part in a new language, is a new module and one line
#| here.  The module is named in full on its line: the compiled 321
#| carries only the modules it can see named.

#| The words of a part in a language; nothing where nobody has written them.
sub catalogue-for(Str $language, Str $part --> Hash) is export {
    given "$language/$part" {
        when 'en/packages' { require Do321::Words::EN::Packages <&packages-in-english>; packages-in-english() }
        default            { %() }
    }
}
