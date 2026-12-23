# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Files;

use Do321::JSON;
use Do321::Run::Dir;

#| How what is learnt is read and written: a document in a file of its
#| own, or a line added to a file that only grows.

#| The document a file holds, or Nil where there is no file or it does
#| not read as one.
sub read-doc(IO::Path $f) is export {
    return Nil unless $f.e;
    my $d = try parse-json($f.slurp);
    $d ~~ Associative ?? $d !! Nil;
}

sub write-doc(IO::Path $f, %doc) is export {
    $f.parent.mkdir unless $f.parent.d;
    write-atomic($f, encode-json(%doc) ~ "\n");
}

sub append-line(IO::Path $f, %doc) is export {
    $f.parent.mkdir unless $f.parent.d;
    my $h = $f.open(:a);
    $h.say(encode-json(%doc));
    $h.close;
}

#| Every line of a file that reads as a document, in order.
sub read-lines(IO::Path $f --> List) is export {
    return () unless $f.e;
    $f.lines.map({ try parse-json($_) }).grep(Associative).List;
}
