# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Trust::Digest;

#| The canonical content digest of a package directory, and ed25519
#| signatures over it.
#|
#| The digest is sha256 over a canonical file listing: every regular file
#| under the root except DIGEST, SIGNATURE and anything under .git, with
#| paths in forward-slash form, sorted bytewise, each contributing
#| "<path>\x00<sha256 of bytes>\n".  Symlinks, absolute paths and any path
#| that resolves outside the root are refused outright rather than
#| skipped, because a package that contains one is not a package the
#| runtime should load.

use Data::Native;
use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Trust::Ed25519;
use Do321::Words;

constant DIGEST-FILE    is export = 'DIGEST';
constant SIGNATURE-FILE is export = 'SIGNATURE';
constant ALGORITHM-ED25519 is export = 'ed25519';

class X::Do321::Trust::Digest is Exception is export {
    has Str $.message;
}

sub digest-error(Str $m) { X::Do321::Trust::Digest.new(message => $m).throw }

#| One file's contribution to the digest.
class Entry is export {
    has Str $.path;
    has Str $.sha256;
    has Int $.size;
}

#| Walk root and return (digest string, listing).  Fails on any symlink,
#| on any path with a backslash or NUL, and on a root that is not a
#| directory.
sub compute(IO() $root --> List) is export {
    digest-error(phrase('trust.digest.package-root-does-not-exist', :$root)) unless $root.e;
    digest-error(phrase('trust.digest.package-root-is-a-symlink', :$root)) if $root.l;
    digest-error(phrase('trust.digest.package-root-is-not-a-directory', :$root)) unless $root.d;
    my $abs = $root.absolute.IO;
    my @entries;
    walk-the-package($abs, '', @entries);
    @entries = @entries.sort({ $^a.path.encode('utf-8') cmp $^b.path.encode('utf-8') });
    my $listing = Buf.new;
    for @entries -> $e {
        $listing.append($e.path.encode('utf-8'));
        $listing.append(0);
        $listing.append($e.sha256.encode('utf-8'));
        $listing.append(10);
    }
    ('sha256:' ~ sha256-hex(Blob.new($listing.list)), @entries);
}

#| Every file under a folder of the package, into @entries, in name order.
my sub walk-the-package(IO::Path $dir, Str $rel-dir, @entries) {
    for $dir.dir.sort({ .basename }) -> $e {
        my $rel = $rel-dir eq '' ?? $e.basename !! "$rel-dir/{$e.basename}";
        take-one-path($e, $rel, @entries);
    }
}

#| One path in the package: a symlink or anything not a plain file or
#| folder is refused; a folder is walked (but never .git); DIGEST and
#| SIGNATURE are left out, since they speak about the rest.
my sub take-one-path(IO::Path $e, Str $rel, @entries) {
    digest-error(phrase('trust.digest.packages-may-not-contain-symlinks', :$rel)) if $e.l;
    if $e.d {
        walk-the-package($e, $rel, @entries) unless $e.basename eq '.git';
        return;
    }
    digest-error(phrase('trust.digest.not-a-regular-file-in-the-package', :$rel)) unless $e.f;
    return if $rel eq DIGEST-FILE or $rel eq SIGNATURE-FILE;
    digest-error(phrase('trust.digest.has-an-unsafe-path', :$rel)) if $rel.contains('\\') or $rel.contains("\0");
    my $bytes = $e.slurp(:bin);
    @entries.push(Entry.new(:path($rel), :sha256(sha256-hex($bytes)), :size($bytes.elems)));
}

#| Read the DIGEST file: one line, "sha256:<hex>".
sub read-digest-file(IO() $root --> Str) is export {
    my $f = $root.add(DIGEST-FILE);
    digest-error(phrase('trust.digest.no-such-file-beside-the-package', file => $f.Str)) unless $f.f;
    my $s = $f.slurp.trim;
    my $is-a-digest-line = $s.starts-with('sha256:') && $s.chars == 7 + 64;
    digest-error(phrase('trust.digest.digest-file-is-not-a-digest-line')) unless $is-a-digest-line;
    $s;
}

#| Record the computed digest beside the package.
sub write-digest-file(IO() $root, Str $digest) is export {
    $root.add(DIGEST-FILE).spurt($digest ~ "\n");
}

#| Recompute the digest and compare it with the DIGEST file and, when
#| want is given, with the caller's pinned digest.  Returns the computed
#| digest; throws with it in the message otherwise.
sub verify-digest(IO() $root, Str $want = '' --> Str) is export {
    my ($computed, $) = compute($root);
    my $recorded = try read-digest-file($root);
    digest-error(phrase('trust.digest.about-the-digest', why => $!.message)) if $!;
    digest-error(phrase('trust.digest.digest-file-is-not-the-content', :$recorded, :$computed))
        if $recorded ne $computed;
    digest-error(phrase('trust.digest.pinned-digest-is-not-the-content', :$want, :$computed))
        if $want ne '' and $want ne $computed;
    $computed;
}

# ---------------------------------------------------------------- base64

my constant B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';

sub base64-encode(Blob $b --> Str) is export {
    my $out = '';
    my @bytes = $b.list;
    loop (my $i = 0; $i < @bytes; $i += 3) {
        my $n = (@bytes[$i] +< 16) +| ((@bytes[$i + 1] // 0) +< 8) +| (@bytes[$i + 2] // 0);
        my $chunk = @bytes.elems - $i;
        $out ~= B64.substr(($n +> 18) +& 63, 1) ~ B64.substr(($n +> 12) +& 63, 1);
        $out ~= $chunk > 1 ?? B64.substr(($n +> 6) +& 63, 1) !! '=';
        $out ~= $chunk > 2 ?? B64.substr($n +& 63, 1) !! '=';
    }
    $out;
}

#| Standard base64 with padding; throws X::Do321::Trust::Digest on anything else.
sub base64-decode(Str $s --> Blob) is export {
    my $is-base64 = $s ~~ m:P5/^[A-Za-z0-9+\/]*={0,2}$/ && $s.chars %% 4;
    digest-error(phrase('trust.digest.not-base64')) unless $is-base64;
    my @out;
    my $stripped = $s.subst(/'='+$/, '');
    my $pad = $s.chars - $stripped.chars;
    loop (my $i = 0; $i < $stripped.chars; $i += 4) {
        my @c = $stripped.substr($i, 4).comb.map({ B64.index($_) });
        my $n = 0;
        $n = ($n +< 6) +| ($_ // 0) for @c[0..3];
        @out.push(($n +> 16) +& 0xff);
        @out.push(($n +> 8) +& 0xff) if @c.elems > 2;
        @out.push($n +& 0xff) if @c.elems > 3;
    }
    Blob.new(@out);
}

# ------------------------------------------------------------ signatures

#| A stable identifier for a public key: the first sixteen hex characters
#| of its sha256.
sub key-id(Blob $pub --> Str) is export { sha256-hex($pub).substr(0, 16) }

#| Sign a digest string.  The private key never leaves the caller.
#| Returns a Signature document.
sub sign-digest(Str $digest, Blob $priv --> Hash) is export {
    my $pub = public-key($priv);
    doc('Signature', keyId => key-id($pub), algorithm => ALGORITHM-ED25519,
        value => base64-encode(sign($priv, $digest.encode('utf-8'))));
}

#| Check a signature document over a digest with a public key; throws
#| with the reason when it does not hold.
sub verify-signature(Str $digest, %sig, Blob $pub) is export {
    digest-error(phrase('trust.digest.signature-algorithm-is-unsupported', algorithm => %sig<algorithm>))
        unless %sig<algorithm> eq ALGORITHM-ED25519;
    digest-error(phrase('trust.digest.signature-names-another-key', key-id => %sig<keyId>))
        unless %sig<keyId> eq key-id($pub);
    my $raw = try base64-decode(%sig<value>);
    digest-error(phrase('trust.digest.signature-value-is-not-base64')) if $!;
    digest-error(phrase('trust.digest.signature-verification-failed'))
        unless verify($pub, $digest.encode('utf-8'), $raw);
    True;
}

#| Read the SIGNATURE file, a JSON Signature.
sub read-signature-file(IO() $root --> Hash) is export {
    my $f = $root.add(SIGNATURE-FILE);
    digest-error(phrase('trust.digest.no-such-file-beside-the-package', file => $f.Str)) unless $f.f;
    my $data = try parse-json($f.slurp);
    digest-error(phrase('trust.digest.signature-file-is-not-json', why => $!.message)) if $!;
    load('Signature', $data);
}

#| Record a signature beside the package.
sub write-signature-file(IO() $root, %sig) is export {
    $root.add(SIGNATURE-FILE).spurt(to-pretty('Signature', %sig) ~ "\n");
}

#| Decode a base64 ed25519 public key.
sub parse-public-key(Str $b64 --> Blob) is export {
    my $raw = try base64-decode($b64);
    digest-error(phrase('trust.digest.public-key-is-not-base64')) if $!;
    digest-error(phrase('trust.digest.public-key-is-the-wrong-length')) unless $raw.elems == 32;
    $raw;
}

#| Render a public key as base64 for trust configuration.
sub encode-public-key(Blob $pub --> Str) is export { base64-encode($pub) }
