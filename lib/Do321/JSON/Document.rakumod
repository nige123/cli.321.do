# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::JSON::Document;

use Do321::JSON;

#| A JSON document kept in a file of its own.

#| The document a file holds, or Nil where there is no file or it does
#| not read as one.
sub document-kept-at(IO::Path $file) is export {
    return Nil unless $file.e;
    my $document = try parse-json($file.slurp);
    $document ~~ Associative ?? $document !! Nil;
}
