# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Reading;

#| Reading what a harness says.  Every adapter reads lines it did not
#| write, so each is careful in the same two ways.

#| A field as text: itself when it is text, and empty when the harness
#| sent a number, a list or nothing there.
sub str-of($v --> Str) is export { $v ~~ Str ?? $v !! '' }

#| The first line of what was said, cut to $max characters with an
#| ellipsis: enough for one row of a screen or one event.
sub first-line(Str $s, Int $max --> Str) is export {
    my $l = $s.contains("\n") ?? $s.substr(0, $s.index("\n")) !! $s;
    $l.chars > $max ?? $l.substr(0, $max) ~ '…' !! $l;
}
