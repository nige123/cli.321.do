# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Guard;

use Do321::Words;

#| Words that should not be written where other people read them.

#| Why these words should not go into a file other people read, or
#| nothing when no reason is seen: a path, an address or a secret in them
#| is somebody's machine or account showing through.  This is a guard for
#| an honest mistake, not a proof that the words are safe: a person still
#| reads them before they go anywhere.
sub private-in(Str $text --> List) is export {
    my @why;
    @why.push(phrase('learning.it-names-a-path-on-a-machine'))
        if $text ~~ / [ ^ | <[\s"'(=]> ] [ '/' | '~/' ] <[\w.-]>+ '/' <[\w.-]> /;
    @why.push(phrase('learning.it-carries-a-web-address')) if $text ~~ / <[a..z]>+ '://' /;
    @why.push(phrase('learning.it-carries-an-email-address')) if $text ~~ / <[\w.+-]>+ '@' <[\w-]>+ '.' <[\w]> /;
    @why.push(phrase('learning.it-carries-what-looks-a-secret')) if secret-in($text);
    @why.List;
}

#| Do these words carry what looks like a secret?  A lesson file is
#| committed with the repository, so one is never written into it.
sub secret-in(Str $text --> Bool) is export {
    # a key, by how it begins
    return True if $text ~~ / [ 'sk-' | 'ghp_' | 'xox' <[bpa]> '-' | 'AKIA' ] <[\w-]> ** 8..* /;
    # or a long run of the letters a key is made of
    so $text ~~ / <[A..Za..z0..9+/_-]> ** 32..* /;
}
