unit module Do321::SkillBundle;

use Data::Native;
use Do321::JSON;
use Do321::RunDir;
use Do321::Digest;
use Do321::SkillFormat;

#| A skill as a whole folder: SKILL.md and whatever stands beside it
#| (scripts/, references/, assets/, evals/), as the open Agent Skills
#| format lays it out.  A release of one is described by a manifest,
#| skill-bundle.v1: its id and version, every file with its digest, where
#| it came from, what it needs of a run, and how it may be started.  A
#| release never changes; what does change about it (whether it is
#| withdrawn, who used it) is kept elsewhere.
#|
#| The bundle digest is sha256 over this text, UTF-8, each line ending in
#| one newline, in this order:
#|
#|   skill-bundle.v1
#|   id <publisher/name>
#|   version <version>
#|   file <sha256:hex> <size> <x|-> <path>      one a file, sorted by the bytes of path
#|   requires <names, sorted, joined by commas>
#|   prefers <names, sorted, joined by commas>
#|   invocation <explicit|model|both>
#|   provenance <key>=<value>                   one a key that has a value, sorted by key
#|
#| In a provenance value a backslash is written \\ and a newline \n; true
#| and false are written as those words.  The registry computes the
#| manifest and the digest from the files it was sent; 321 computes them
#| again from the files it received.  A digest shows the files are the
#| ones the manifest names.  It says nothing about whether to trust them.
#|
#| Three rules hold here:
#|   - file bytes are kept exactly, and a folder written out again is the
#|     folder that was published, with nothing of 321's added;
#|   - a link, a device, an absolute path, a path that climbs, two paths
#|     that differ only by case, and a bundle past the limits are refused;
#|   - nothing in a bundle is ever run by reading, installing, checking or
#|     writing it out.

constant SCHEMA-SKILL-BUNDLE is export = 'skill-bundle.v1';
constant SCHEMA-SKILL-ARCHIVE is export = 'skill-bundle-archive.v1';
constant BUNDLE-MAX-FILES is export = 256;
constant BUNDLE-MAX-FILE-BYTES is export = 1048576;
constant BUNDLE-MAX-BYTES is export = 8388608;
constant BUNDLE-MAX-PATH is export = 255;
constant BUNDLE-MAX-DEPTH is export = 8;
constant INVOCATION-EXPLICIT is export = 'explicit';
constant INVOCATION-MODEL is export = 'model';
constant INVOCATION-BOTH is export = 'both';
constant INVOCATIONS is export = (INVOCATION-EXPLICIT, INVOCATION-MODEL, INVOCATION-BOTH);
constant PROVENANCE-KEYS is export = <publisher sourceUrl sourceCommit sourcePath license modifiedFromSource importedBy importedAt>;

class X::Do321::SkillBundle is Exception is export {
    has Str $.message;
}
my sub fail-with(Str $m) { X::Do321::SkillBundle.new(message => $m).throw }

sub blob-digest(Blob $b --> Str) is export { 'sha256:' ~ sha256-hex($b) }

#| Why a path may not be in a bundle, or ''.
sub bundle-path-problem(Str $p --> Str) is export {
    return 'a path is empty' if $p eq '';
    return "'$p' is longer than {BUNDLE-MAX-PATH} bytes" if $p.encode('utf-8').elems > BUNDLE-MAX-PATH;
    return "'$p' is an absolute path" if $p.starts-with('/') || $p ~~ / ^ <[A..Za..z]> ':' /;
    return "'$p' has a backslash or a control character" if $p.contains('\\') || $p ~~ / <[\x00..\x1f\x7f]> /;
    my @seg = $p.split('/');
    return "'$p' is more than {BUNDLE-MAX-DEPTH} folders deep" if @seg > BUNDLE-MAX-DEPTH;
    for @seg -> $s {
        return "'$p' climbs out of the skill's folder" if $s eq '..';
        return "'$p' has an empty or dot segment" if $s eq '' || $s eq '.';
        return "'$p' has a name outside letters, digits, dot, underscore and hyphen" unless $s ~~ / ^ <[A..Za..z0..9._-]>+ $ /;
    }
    '';
}

#| What a file is in a skill, read off where it stands.
sub file-role(Str $path --> Str) is export {
    return 'instructions' if $path eq 'SKILL.md';
    given $path.split('/')[0] {
        when 'scripts'    { 'script' }
        when 'references' { 'reference' }
        when 'assets'     { 'asset' }
        when 'evals'      { 'eval' }
        default           { 'other' }
    }
}

my constant %MEDIA = md => 'text/markdown', txt => 'text/plain', json => 'application/json', yaml => 'application/yaml', yml => 'application/yaml',
    py => 'text/x-python', sh => 'application/x-sh', js => 'text/javascript', ts => 'text/typescript', raku => 'text/x-raku', pl => 'text/x-perl',
    html => 'text/html', css => 'text/css', csv => 'text/csv', svg => 'image/svg+xml', png => 'image/png', jpg => 'image/jpeg', pdf => 'application/pdf';

sub media-type(Str $path --> Str) is export {
    my $base = $path.split('/').tail;
    my $ext = $base.contains('.') ?? $base.split('.').tail.lc !! '';
    %MEDIA{$ext} // 'application/octet-stream';
}

my sub names($v --> List) { ($v ~~ Positional ?? @$v !! ()).map(*.Str.trim).grep(* ne '').unique.sort.List }
my sub by-bytes(@files --> List) { @files.sort({ $^a<path>.Str.encode('utf-8') cmp $^b<path>.Str.encode('utf-8') }).List }
my sub prov-text($v --> Str) {
    ($v ~~ Bool ?? ($v ?? 'true' !! 'false') !! $v.Str).subst('\\', '\\\\', :g).subst("\n", '\\n', :g);
}

#| The text a bundle digest is taken over.
sub bundle-canonical-text(%m --> Str) is export {
    my @l = SCHEMA-SKILL-BUNDLE, "id {%m<id>}", "version {%m<version>}";
    for by-bytes(@(%m<files> // [])) -> $f {
        @l.push("file {$f<digest>} {$f<size>} {$f<executable> ?? 'x' !! '-'} {$f<path>}");
    }
    my %needs = %m<needs> ~~ Associative ?? %m<needs>.Hash !! %();
    @l.push('requires ' ~ names(%needs<requires>).join(','));
    @l.push('prefers ' ~ names(%needs<prefers>).join(','));
    @l.push('invocation ' ~ ((%m<invocation> // {})<default> // INVOCATION-BOTH));
    my %p = %m<provenance> ~~ Associative ?? %m<provenance>.Hash !! %();
    for %p.keys.sort -> $k {
        my $v = %p{$k};
        next if !$v.defined || ($v ~~ Str && $v eq '');
        @l.push("provenance $k=" ~ prov-text($v));
    }
    @l.join("\n") ~ "\n";
}

sub bundle-digest(%m --> Str) is export { blob-digest(bundle-canonical-text(%m).encode('utf-8')) }

#| What is wrong with a set of files as a bundle: paths, limits, the
#| instructions.  `@files` are (path, bytes, executable).  Empty when sound.
sub bundle-file-problems(@files, Str :$name = '' --> List) is export {
    my @e;
    @e.push("a bundle holds at most {BUNDLE-MAX-FILES} files, and this has {@files.elems}") if @files > BUNDLE-MAX-FILES;
    my %seen;
    my $total = 0;
    for @files -> $f {
        my $p = ($f<path> // '').Str;
        with bundle-path-problem($p) -> $why { if $why ne '' { @e.push($why); next } }
        my $fold = $p.lc;
        @e.push("'$p' and '{%seen{$fold}}' are the same path but for case") if %seen{$fold}:exists;
        %seen{$fold} = $p;
        my $n = $f<bytes> ~~ Blob ?? $f<bytes>.elems !! ($f<size> // 0).Int;
        @e.push("'$p' is $n bytes, past the {BUNDLE-MAX-FILE-BYTES} a file may be") if $n > BUNDLE-MAX-FILE-BYTES;
        $total += $n;
    }
    @e.push("the bundle is $total bytes, past the {BUNDLE-MAX-BYTES} one may be") if $total > BUNDLE-MAX-BYTES;
    my $md = @files.first({ ($_<path> // '') eq 'SKILL.md' });
    if !$md.defined { @e.push('Missing required file: SKILL.md') }
    elsif $md<bytes> ~~ Blob {
        my $text = try $md<bytes>.decode('utf-8');
        if $! || !$text.defined { @e.push('SKILL.md is not UTF-8 text') }
        else { @e.append(skill-problems($text, |($name ne '' ?? (folder => $name) !! ()))) }
    }
    @e.List;
}

#| The manifest of a release, from its files as (path, bytes, executable).
sub build-manifest(Str :$id!, Str :$version!, :@files!, :%provenance, :%needs, Str :$invocation = INVOCATION-BOTH, Str :$legacy-digest = '' --> Hash) is export {
    fail-with("a skill may be started as explicit, model or both, not '$invocation'") unless $invocation eq any(INVOCATIONS);
    my @f = by-bytes(@files).map(-> $f {
        %( path => $f<path>.Str, role => file-role($f<path>.Str), digest => blob-digest($f<bytes>), size => $f<bytes>.elems,
           mediaType => media-type($f<path>.Str), executable => so($f<executable>) )
    });
    my %m = schema => SCHEMA-SKILL-BUNDLE, :$id, :$version, files => [ |@f ],
        skillMdDigest => (@f.first({ .<path> eq 'SKILL.md' }) // {})<digest> // '',
        provenance => %( %provenance.grep({ .value.defined && !(.value ~~ Str && .value eq '') }) ),
        needs => %( requires => [ |names(%needs<requires>) ], prefers => [ |names(%needs<prefers>) ] ),
        invocation => %( default => $invocation, explicitOnly => $invocation eq INVOCATION-EXPLICIT );
    %m<legacyDigest> = $legacy-digest if $legacy-digest ne '';
    %m<bundleDigest> = bundle-digest(%m);
    %m;
}

#| What is wrong with a manifest as a document.  Empty when it is sound
#| and its digest is the one its own lines give.
sub manifest-problems($doc --> List) is export {
    return ('the manifest is not a JSON object',) unless $doc ~~ Associative;
    my %m = $doc.Hash;
    my @e;
    @e.push("the manifest's schema is '{%m<schema> // ''}', not {SCHEMA-SKILL-BUNDLE}") unless (%m<schema> // '') eq SCHEMA-SKILL-BUNDLE;
    @e.push('the manifest names no id') unless (%m<id> // '') ~~ Str && (%m<id> // '') ne '';
    @e.push('the manifest names no version') unless (%m<version> // '').Str ne '';
    my @files = @(%m<files> // []).grep(Associative);
    @e.push('the manifest lists no files') unless @files;
    for @files -> $f {
        @e.push("'{$f<path> // ''}' has no sha256 digest") unless ($f<digest> // '') ~~ / ^ 'sha256:' <[0..9a..f]> ** 64 $ /;
        @e.push("'{$f<path> // ''}' has no size") unless $f<size> ~~ Int && $f<size> >= 0;
    }
    @e.append(bundle-file-problems(@files));
    my $inv = ((%m<invocation> // {})<default> // '').Str;
    @e.push("the manifest's invocation is '$inv', not explicit, model or both") unless $inv eq any(INVOCATIONS);
    return @e.List if @e;
    my $want = (%m<bundleDigest> // '').Str;
    my $got = bundle-digest(%m);
    @e.push("the manifest's digest is not the one its own lines give (it says $want, they give $got)") unless $want eq $got;
    @e.List;
}

#| Read a folder as a bundle's files: (files, problems).  A link, a
#| device or anything else that is not a plain file or folder is a
#| problem, never skipped.  `.git` is left out, as is 321's own marker.
sub read-bundle-folder(IO::Path $dir --> List) is export {
    return ((), ("Path does not exist: $dir",)) unless $dir.e;
    return ((), ("$dir is a link: a skill's folder may not be one",)) if $dir.l;
    return ((), ("Not a directory: $dir",)) unless $dir.d;
    my (@files, @e);
    my $total = 0;
    my sub walk(IO::Path $d, Str $rel-dir) {
        for $d.dir.sort({ .basename }) -> $e {
            my $rel = $rel-dir eq '' ?? $e.basename !! "$rel-dir/{$e.basename}";
            if $e.l { @e.push("'$rel' is a link: a bundle holds files, not links"); next }
            if $e.d { next if $e.basename eq '.git'; walk($e, $rel); next }
            unless $e.f { @e.push("'$rel' is not a regular file"); next }
            next if $rel eq '.321-skill';
            if @files >= BUNDLE-MAX-FILES { @e.push("a bundle holds at most {BUNDLE-MAX-FILES} files") if @files == BUNDLE-MAX-FILES; @files.push(%( path => $rel, bytes => Blob.new )); next }
            my $size = $e.s;
            if $size > BUNDLE-MAX-FILE-BYTES || $total + $size > BUNDLE-MAX-BYTES {
                # past the limits it is counted and never read
                @files.push(%( path => $rel, size => $size, executable => False ));
                $total += $size;
                next;
            }
            $total += $size;
            @files.push(%( path => $rel, bytes => $e.slurp(:bin), executable => so($e.x) ));
        }
    }
    walk($dir.absolute.IO, '');
    @e.append(bundle-file-problems(@files, name => $dir.basename));
    (@files.List, @e.unique.List);
}

# ------------------------------------------------------------- the copies kept

#| Where the whole bundle of one version of a skill is kept on this
#| machine: the manifest, and the files in a folder named for the skill, exactly as published.
sub bundle-dir(IO::Path $home, Str $id, Str $version --> IO::Path) is export {
    my ($pub, $name) = $id.split('/', 2);
    fail-with("'$version' cannot name a kept version") unless $version ~~ / ^ <[A..Za..z0..9._-]>+ $ / && $version ne '.' | '..';
    $home.add('skills').add($pub).add($name).add('bundles').add($version);
}

#| The folder itself, named for the skill as the open format asks, so a
#| harness shown it is shown a standard skill folder.
sub bundle-tree(IO::Path $home, Str $id, Str $version --> IO::Path) is export {
    bundle-dir($home, $id, $version).add($id.split('/', 2)[1]);
}

my sub rm-tree(IO::Path $p) { return unless $p.e || $p.l; if $p.d && !$p.l { rm-tree($_) for $p.dir; $p.rmdir } else { $p.unlink } }
my sub write-tree(IO::Path $root, @files) {
    for @files -> $f {
        my $to = $root.add($f<path>);
        $to.parent.mkdir unless $to.parent.d;
        $to.spurt($f<bytes>, :bin);
        # the bytes are kept; the mark that lets a file be run is not
        # carried onto this machine by keeping a copy
        $to.chmod(0o444);
    }
}

#| Keep a bundle: every file is checked against the manifest before
#| anything is written, the copy is built beside its place and moved in
#| whole, and a copy already there with the same digest is left alone.
#| `%contents` is path => bytes.  Returns 'installed' | 'unchanged'.
sub install-bundle(IO::Path $home, %manifest, %contents --> Str) is export {
    with manifest-problems(%manifest) -> @p { fail-with("the bundle's manifest is not sound: {@p.join('; ')}") if @p }
    my @files;
    for @(%manifest<files>) -> $f {
        my $b = %contents{$f<path>};
        fail-with("the file {$f<path>} named in the manifest was not sent") unless $b ~~ Blob;
        fail-with("{$f<path>} is {$b.elems} bytes, and the manifest says {$f<size>}: not installed") unless $b.elems == $f<size>;
        my $got = blob-digest($b);
        fail-with("{$f<path>} does not match its digest (wanted {$f<digest>}, got $got): not installed") unless $got eq $f<digest>;
        @files.push(%( path => $f<path>.Str, bytes => $b ));
    }
    if %contents.keys.first({ $_ ∉ @files.map(*<path>) }) -> $extra { fail-with("the file $extra was sent and is not in the manifest: not installed") }
    my $dir = bundle-dir($home, %manifest<id>.Str, %manifest<version>.Str);
    if $dir.add('manifest.json').e {
        my $was = try parse-json($dir.add('manifest.json').slurp);
        if $was ~~ Associative && ($was<bundleDigest> // '') eq %manifest<bundleDigest> { return 'unchanged' unless installed-bundle-problems($home, %manifest<id>.Str, %manifest<version>.Str) }
        elsif $was ~~ Associative { fail-with("{%manifest<id>} version {%manifest<version>} is kept here with another digest ({$was<bundleDigest> // 'none'}): a release never changes, so this is not it") }
    }
    private-dir($home);
    private-dir($home.add('skills'));
    $dir.parent.mkdir unless $dir.parent.d || mkdir-all($dir.parent);
    my $tmp = $dir.parent.add(".{$dir.basename}.{$*PID}.tmp");
    rm-tree($tmp);
    $tmp.mkdir;
    write-tree($tmp.add(%manifest<id>.Str.split('/', 2)[1]), @files);
    $tmp.add('manifest.json').spurt(encode-json(%manifest) ~ "\n");
    rm-tree($dir);
    fail-with("could not put the bundle in place at $dir") unless $tmp.rename($dir);
    'installed';
}
my sub mkdir-all(IO::Path $d --> Bool) { $d.parent.d || mkdir-all($d.parent); $d.mkdir; $d.d }

#| The manifest of a kept bundle, or Nil.
sub installed-manifest(IO::Path $home, Str $id, Str $version) is export {
    my $f = (try bundle-dir($home, $id, $version)) // return Nil;
    return Nil unless $f.add('manifest.json').f;
    my $m = try parse-json($f.add('manifest.json').slurp);
    $m ~~ Associative ?? $m !! Nil;
}

#| What is wrong with the copy kept here: a file changed, gone, added, or
#| replaced by a link.  Empty when the copy is exactly the release.
sub installed-bundle-problems(IO::Path $home, Str $id, Str $version --> List) is export {
    my $m = installed-manifest($home, $id, $version);
    return ("no bundle of $id version $version is kept here",) without $m;
    with manifest-problems($m) -> @p { return @p.map({ "the kept manifest: $_" }).List if @p }
    my $tree = bundle-tree($home, $id, $version);
    my @e;
    my %want = @($m<files>).map({ .<path> => $_ });
    for %want.sort(*.key) -> $kv {
        my $f = $tree.add($kv.key);
        if $f.l { @e.push("{$kv.key} was replaced by a link"); next }
        unless $f.f { @e.push("{$kv.key} is gone"); next }
        @e.push("{$kv.key} no longer matches its digest") unless blob-digest($f.slurp(:bin)) eq $kv.value<digest>;
    }
    my sub walk(IO::Path $d, Str $rel-dir) {
        return unless $d.d;
        for $d.dir -> $e {
            my $rel = $rel-dir eq '' ?? $e.basename !! "$rel-dir/{$e.basename}";
            if $e.d && !$e.l { walk($e, $rel) }
            elsif %want{$rel}:!exists { @e.push("$rel was added and is in no manifest") }
        }
    }
    walk($tree, '');
    @e.sort.List;
}

#| One file of a kept bundle, by the path its manifest gives, checked
#| against its digest as it is read.  A path the manifest does not list
#| is refused whatever is on disk.
sub bundle-file(IO::Path $home, Str $id, Str $version, Str $path --> Blob) is export {
    my $m = installed-manifest($home, $id, $version);
    fail-with("no bundle of $id version $version is kept here") without $m;
    my $f = @($m<files>).first({ .<path> eq $path });
    fail-with("$path is not a file of $id version $version") without $f;
    my $at = bundle-tree($home, $id, $version).add($path);
    fail-with("the kept copy of $path is not a plain file") if $at.l || !$at.f;
    my $b = $at.slurp(:bin);
    fail-with("the kept copy of $path no longer matches its digest") unless blob-digest($b) eq $f<digest>;
    $b;
}

#| Write a kept bundle out as the folder that was published, DIR/NAME/...,
#| with nothing added.  Refused when the copy here is not exactly the
#| release, and when a different folder of that name is already there.
sub export-bundle(IO::Path $home, Str $id, Str $version, IO::Path $to --> IO::Path) is export {
    with installed-bundle-problems($home, $id, $version) -> @p { fail-with("the copy of $id version $version here is not the release: {@p.join('; ')}") if @p }
    fail-with("there is no folder at $to") unless $to.d;
    my $m = installed-manifest($home, $id, $version);
    my $dir = $to.add($id.split('/')[1]);
    if $dir.e || $dir.l {
        # the same folder written before is left as it is; anything else is not replaced
        my %want = @($m<files>).map({ .<path> => .<digest> });
        my %have;
        my sub walk(IO::Path $d, Str $rel-dir) {
            for $d.dir -> $e {
                my $rel = $rel-dir eq '' ?? $e.basename !! "$rel-dir/{$e.basename}";
                if $e.d && !$e.l { walk($e, $rel) } else { %have{$rel} = $e.l ?? 'link' !! blob-digest($e.slurp(:bin)) }
            }
        }
        walk($dir, '') if $dir.d && !$dir.l;
        %have<.321-skill>:delete;
        return $dir if $dir.d && !$dir.l && %have.keys.sort eqv %want.keys.sort && !%want.keys.first({ %have{$_} ne %want{$_} });
        fail-with("$dir is already there and is not this release: move it away, or write the skill somewhere else");
    }
    my $tmp = $to.add(".{$dir.basename}.{$*PID}.tmp");
    rm-tree($tmp);
    $tmp.mkdir;
    for @($m<files>) -> $f {
        my $out = $tmp.add($f<path>);
        mkdir-all($out.parent) unless $out.parent.d;
        $out.spurt(bundle-file($home, $id, $version, $f<path>.Str), :bin);
        $out.chmod($f<executable> ?? 0o755 !! 0o644);
    }
    fail-with("could not write $dir") unless $tmp.rename($dir);
    $dir;
}

#| An archive as the registry sends one, taken apart: (manifest, contents
#| as path => bytes).  Nothing is checked here but its shape.
sub read-archive($doc --> List) is export {
    fail-with('what the registry sent is not a skill bundle archive') unless $doc ~~ Associative && ($doc<schema> // '') eq SCHEMA-SKILL-ARCHIVE && $doc<manifest> ~~ Associative;
    my %c;
    for @($doc<files> // []).grep(Associative) -> $f {
        my $p = ($f<path> // '').Str;
        with bundle-path-problem($p) -> $why { fail-with("the archive holds a path a bundle may not: $why") if $why ne '' }
        fail-with("the archive holds $p twice") if %c{$p}:exists;
        my $b = try base64-decode(($f<content> // '').Str);
        fail-with("the archive's copy of $p is not base64") if $! || $b !~~ Blob;
        %c{$p} = $b;
    }
    ($doc<manifest>.Hash, %c);
}

#| A bundle as an archive document, to send.
sub write-archive(%manifest, %contents --> Hash) is export {
    %( schema => SCHEMA-SKILL-ARCHIVE, manifest => %manifest,
       files => [ @(%manifest<files>).map({ %( path => .<path>, content => base64-encode(%contents{.<path>}), executable => so(.<executable>) ) }) ] );
}
