unit module Do321::CLI::Upgrade;

#| `321 upgrade`: put the latest released 321 where this one is.
#|
#| It is done only when a person types it: 321 never looks for a newer
#| version of itself on its own.  The file comes from the releases, is
#| compared with the sha256 published beside it, and is run once to say
#| which 321 it is, before it takes this one's place.  The one it
#| replaces is kept beside it, so going back is one command.
#|
#| What that establishes is that the download is whole and is the 321
#| it says it is.  It does not establish who built it: the digest comes
#| from the same place as the file.
#|
#| 321 has no HTTP client of its own: it calls curl, by name.

use Do321::Protocol;

constant RELEASES is export = 'https://github.com/nige123/cli.321.do/releases';

class X::Do321::CLI::Upgrade is Exception is export { has Str $.message }
my sub fail-with(Str $m) { X::Do321::CLI::Upgrade.new(message => $m).throw }

#| Where releases are read from: the public ones, or DO_321_RELEASES, a
#| URL or a directory laid out the same way (latest, download/vX/FILE).
sub releases-base(--> Str) is export { (%*ENV<DO_321_RELEASES> || RELEASES).subst(/ '/' $ /, '') }

#| The released file for a system, or '' where none is published.
sub asset-name(Str :$kernel = $*KERNEL.name, Str :$arch = $*KERNEL.arch --> Str) is export {
    given $kernel.lc {
        when 'linux'  { linux-asset-name($arch) }
        when 'darwin' { '321-macos-universal' }
        when / ^ 'win' | 'mingw' | 'mswin' / { '321-windows-x64.exe' }
        default { '' }
    }
}

#| The released Linux file for a processor, or '' where none is published.
my sub linux-asset-name(Str $arch --> Str) {
    given $arch {
        when 'x86_64' | 'amd64'  { '321-linux-x86_64' }
        when 'aarch64' | 'arm64' { '321-linux-aarch64' }
        default                  { '' }
    }
}

my sub parts(Str $v) { $v.subst(/^ 'v'/, '').split('.').map({ (.match(/^ \d+/) // 0).Int }).List }

#| Whether version $a is later than $b, part by part as numbers.
sub newer(Str $a, Str $b --> Bool) is export {
    my @a = parts($a);
    my @b = parts($b);
    for ^(@a.elems max @b.elems) -> $i {
        my ($x, $y) = (@a[$i] // 0), (@b[$i] // 0);
        return $x > $y if $x != $y;
    }
    False;
}

sub version-word(Str $v --> Bool) is export { so $v ~~ / ^ 'v'? \d+ [ '.' \d+ ] ** 1..3 $ / }

#| How this 321 is here.  kind is 'binary' (a released file: it can be
#| replaced), 'checkout' (built in its own repository: git and a build
#| bring that up to date) or 'source' (run through the interpreter).
#| command is what a person types to reach it; file is what that is.
sub installed(IO::Path :$exe = $*EXECUTABLE.IO --> Hash) is export {
    if $exe.basename eq 'rakupp' | 'raku' | 'rakudo' {
        return %(
            kind    => 'source',
            command => $*PROGRAM.absolute,
            file    => $*PROGRAM.absolute,
        );
    }
    my $self = '/proc/self/exe'.IO;
    my $file = $exe.Str.contains('/') ?? $exe.absolute.IO
            !! $self.e                ?? $self
            !!                           (on-path($exe.basename) // $exe.absolute.IO);
    $file = (try $file.resolve) // $file;
    my $typed = on-path('321');
    my $command = $typed.defined && ((try $typed.resolve) // $typed).Str eq $file.Str ?? $typed !! $file;
    my $root = $file.parent.parent;
    my $built-in-its-checkout = $file.parent.basename eq 'dist' && $root.add('bin/321').f && $root.add('lib/Do321').d;
    my $kind = $built-in-its-checkout ?? 'checkout' !! 'binary';
    %( :$kind, command => $command.Str, file => $file.Str );
}

my sub curl(*@args --> List) {
    my @curl = 'curl', '--silent', '--show-error', '--fail', '--location', '--proto', '=https', '--max-time', '300';
    my $p = try run |@curl, |@args, :out, :err;
    fail-with('curl is needed to fetch a release, and is not on this machine') without $p;
    my $out = $p.out.slurp(:close);
    my $err = $p.err.slurp(:close).trim;
    my $rc = $p.exitcode;
    fail-with('curl is needed to fetch a release, and is not on this machine') if $rc == 127;
    ($rc, $out, $err.subst(/^ 'curl: ' /, ''));
}

#| The latest released version, as a bare number.
sub latest-version(--> Str) is export {
    my $base = releases-base();
    unless $base ~~ / ^ 'https://' / {
        my $f = $base.IO.add('latest');
        fail-with("no latest release is named in $base") unless $f.f;
        return $f.slurp.trim.subst(/^ 'v'/, '');
    }
    my ($rc, $out, $err) = curl('--output', '/dev/null', '--write-out', '%{url_effective}', "$base/latest");
    fail-with("the releases could not be reached" ~ ($err ne '' ?? " ($err)" !! '')) if $rc != 0;
    fail-with("the releases did not name a latest version ($out)")
        unless $out ~~ / '/tag/v' $<v>=[ \d+ [ '.' \d+ ]+ ] $ /;
    ~$<v>;
}

#| One file of a release, written to $to.
sub fetch(Str $version, Str $name, IO::Path $to) is export {
    my $base = releases-base();
    unless $base ~~ / ^ 'https://' / {
        my $f = $base.IO.add("download/v$version/$name");
        fail-with("release $version has no $name in $base") unless $f.f;
        $f.copy($to);
        return;
    }
    my ($rc, $out, $err) = curl('--output', $to.Str, "$base/download/v$version/$name");
    fail-with("$name of release $version could not be fetched" ~ ($err ne '' ?? " ($err)" !! '')) if $rc != 0;
}

#| The sha256 of a file, by the system's own tool: a release is tens of
#| megabytes, which is its work and not the interpreter's.
sub file-sha256(IO::Path $f --> Str) is export {
    for ('sha256sum',), ('shasum', '-a', '256') -> @tool {
        my $p = try run |@tool, $f.Str, :out, :err;
        next without $p;
        my $out = $p.out.slurp(:close);
        $p.err.slurp(:close);
        return ~$0 if $p.exitcode == 0 && $out.lc ~~ / ^ (<[0..9a..f]> ** 64) /;
    }
    fail-with('sha256sum or shasum is needed to check a release, and neither is on this machine');
}

#| Put release $version where this 321 is.  Returns version, path (the
#| command, as before), file (what it now is) and kept (the one it
#| replaced, still there).  Nothing here is changed unless the new file
#| is whole and answers as that version.
sub upgrade-to(Str $version, Str $current, %inst --> Hash) is export {
    my $name = asset-name();
    fail-with("no 321 is published for this system ({$*KERNEL.name} {$*KERNEL.arch})") if $name eq '';
    my $command = %inst<command>.IO;
    my $file = %inst<file>.IO;
    my $dir = $file.parent;
    fail-with("321 is in $dir, which you cannot write to; run this as someone who can") unless $dir.w;
    my $tmp = $dir.add(".321-{$version}-{$*PID}.tmp");
    my $sum = $dir.add(".321-{$version}-{$*PID}.sha256");
    LEAVE { for $tmp, $sum { try .unlink if .e } }
    my $got = fetch-and-check($version, $name, $tmp, $sum);
    check-it-runs-as($version, $tmp);
    my ($now, $kept) = $command.l
        ?? move-the-link($tmp, :$version, :$current, :$command, :$file)
        !! take-the-place-of($file, $tmp, :$current);
    %(
        :$version,
        path   => $command.Str,
        file   => $now.Str,
        kept   => $kept.Str,
        sha256 => $got,
    );
}

#| Fetch the release's file and the sha256 published beside it, and say
#| the file's own sha256, which must be that one.
my sub fetch-and-check(Str $version, Str $name, IO::Path $tmp, IO::Path $sum --> Str) {
    fetch($version, $name, $tmp);
    fetch($version, "$name.sha256", $sum);
    my $said = ($sum.slurp.lc ~~ / (<[0..9a..f]> ** 64) /) ?? ~$0 !! '';
    fail-with("release $version publishes no sha256 for $name, so the file was not checked and nothing was changed")
        if $said eq '';
    my $got = file-sha256($tmp);
    fail-with("the file fetched is not the one release $version published (sha256 $got, not $said); "
        ~ 'nothing was changed') if $got ne $said;
    $got;
}

#| The file fetched must run here, and answer as the version asked for.
my sub check-it-runs-as(Str $version, IO::Path $tmp) {
    $tmp.chmod(0o755);
    my $p = try run $tmp.Str, 'version', :out, :err;
    my $answer = $p.defined ?? $p.out.slurp(:close).trim !! '';
    $p.err.slurp(:close) with $p;
    fail-with("the file fetched does not run here as 321 $version (it said '{$answer}'); nothing was changed")
        unless $answer eq "321 $version";
}

#| Versions side by side, the command a link to one: the new one stands
#| beside the old, and the link moves in one step.  Returns the file the
#| command now is, and the one it was.
my sub move-the-link(IO::Path $tmp, Str :$version, Str :$current, IO::Path :$command, IO::Path :$file --> List) {
    my $dir = $file.parent;
    my $now = $dir.add("321-$version");
    $tmp.rename($now);
    my $link = $command.parent.add(".321-link-{$*PID}.tmp");
    try $link.unlink;
    my $ln = run 'ln', '-s', ($command.parent.Str eq $dir.Str ?? $now.basename !! $now.Str), $link.Str, :err;
    $ln.err.slurp(:close);
    fail-with("the link $command could not be moved to $now; it still runs $current")
        unless $ln.exitcode == 0 && $link.rename($command);
    ($now, $file);
}

#| One file in place: a copy of it is kept, then the new one takes its
#| name.  Returns the file the command now is, and the copy kept.
my sub take-the-place-of(IO::Path $file, IO::Path $tmp, Str :$current --> List) {
    my $kept = $file.parent.add("321-$current");
    unless $kept.e { $file.copy($kept); $kept.chmod(0o755) }
    $tmp.rename($file);
    ($file, $kept);
}
