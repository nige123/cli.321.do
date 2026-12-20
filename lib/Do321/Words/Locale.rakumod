# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::Locale;

#| Which language 321 speaks to the person at the terminal.  A locale is
#| a language and, where it matters, a place: 'en', 'en-gb', 'fr-ca'.
#| The words are looked up in the place's own variant first, then in the
#| language, then in English, which has every sentence.

#| The language every sentence is written in first.
constant THE-LANGUAGE-OF-EVERY-SENTENCE is export = 'en';

#| The locale a person asked for: DO_321_LANG where they set it, else
#| what their terminal says (LC_ALL, LC_MESSAGES, LANG).
sub locale-of(%env --> Str) is export {
    my $asked = %env<DO_321_LANG> || %env<LC_ALL> || %env<LC_MESSAGES> || %env<LANG> || '';
    as-a-locale($asked);
}

#| 'en_GB.UTF-8' as 321 names it: 'en-gb'.  A terminal that names no
#| language (C, POSIX, nothing) is spoken to in English.
sub as-a-locale(Str $name --> Str) is export {
    my $plain = $name.subst(/ <[.@]> .* /, '').lc.subst('_', '-', :g);
    return THE-LANGUAGE-OF-EVERY-SENTENCE if $plain eq '' | 'c' | 'posix';
    $plain;
}

#| Where a locale's words are looked for, nearest first: 'fr-ca' is
#| looked up as fr-ca, then fr, then English.
sub looked-up-in(Str $locale --> List) is export {
    my $language = $locale.split('-').head;
    ($locale, $language, THE-LANGUAGE-OF-EVERY-SENTENCE).unique.List;
}

#| Which form of a counted sentence a number takes in a language: 'one'
#| or 'other'.  English says one file and two files; French says zero
#| and one alike.  A language with more forms than these two names them
#| here, and its catalogue gives a sentence for each.
sub counted-as(Str $locale, $n --> Str) is export {
    given $locale.split('-').head {
        when 'fr' { $n < 2  ?? 'one' !! 'other' }
        default   { $n == 1 ?? 'one' !! 'other' }
    }
}
