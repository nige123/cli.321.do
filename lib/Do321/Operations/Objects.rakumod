# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Objects;

use Data::Native;
use Do321::Protocol;

#| What a place keeps by digest, under .321/objects: a resolved dossier,
#| a manifest.  The same bytes are kept once, and are given back only
#| while they still hash to the digest they were kept under.
class ObjectShelf is export {
    has Str $.place;

    method dir(--> IO::Path) { $!place.IO.add('.321').add('objects').add('sha256') }

    method !file-of(Str $hex --> IO::Path) { self.dir.add($hex.substr(0, 2)).add($hex.substr(2)) }

    #| Keep a blob, and give the digest it is kept under.
    method put(Blob $blob --> Str) {
        my $hex = sha256-hex($blob);
        my $file = self!file-of($hex);
        return "sha256:$hex" if $file.e;
        $file.parent.mkdir unless $file.parent.d;
        my $tmp = $file.parent.add('.tmp-' ~ new-ulid());
        $tmp.spurt($blob);
        try $tmp.link($file.Str);
        $tmp.unlink;
        "sha256:$hex";
    }

    #| A blob by its digest, only when its bytes still hash to it.
    method get(Str $ref --> Blob) {
        return Blob without $ref;
        my $hex = $ref.subst(/^ 'sha256:' /, '');
        return Blob unless $hex ~~ /^ <[0..9a..f]> ** 64 $/;
        my $file = self!file-of($hex);
        return Blob unless $file.e;
        my $blob = $file.slurp(:bin);
        sha256-hex($blob) eq $hex ?? $blob !! Blob;
    }
}

sub objects-kept-in(Str $place --> ObjectShelf) is export { ObjectShelf.new(:$place) }

sub objects-dir(Str $place --> IO::Path) is export { objects-kept-in($place).dir }
sub put-object(Str $place, Blob $blob --> Str) is export { objects-kept-in($place).put($blob) }
sub get-object(Str $place, Str $ref --> Blob) is export { objects-kept-in($place).get($ref) }
