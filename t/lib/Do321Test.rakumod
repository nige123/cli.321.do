# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321Test;

#| Helpers the test suite shares: temp dirs, fixture copies, and one seam
#| through which every CLI test runs the runtime, so DO_321_TEST_BIN can
#| point the suite at a compiled 321 (a Raku++ binary) and CI tests the
#| executable it ships, not the source it came from.

# the suite's own commands are not a person typing: nothing is kept of
# them unless a test asks (DO_321_INTERACTIONS=1 in its own environment)
%*ENV<DO_321_INTERACTIONS> //= '0';

my @cleanup;
END { for @cleanup -> $d { try rm-rf($d) } }

sub rm-rf(IO::Path $p) {
    return unless $p.e || $p.l;
    if $p.d && !$p.l {
        rm-rf($_) for $p.dir;
        $p.rmdir;
    }
    else { $p.unlink }
}

sub temp-dir(--> IO::Path) is export {
    my $dir = $*TMPDIR.add("x321-test-{$*PID}-{(^1_000_000).pick}");
    $dir.mkdir;
    @cleanup.push($dir);
    $dir;
}

sub repo-root(--> IO::Path) is export { $?FILE.IO.resolve.parent(3) }

#| Every module of the library, in whatever subdirectory it lives, in
#| path order: for a test that reads the whole source.
sub library-modules(--> List) is export {
    my @found;
    my @to-visit = repo-root().add('lib').add('Do321');
    while @to-visit {
        for @to-visit.shift.dir -> $entry {
            @to-visit.push($entry) if $entry.d;
            @found.push($entry) if $entry.f && $entry.extension eq 'rakumod';
        }
    }
    @found.sort(*.Str).List;
}

#| A module's path as the repo names it: lib/Do321/Deck/Crew.rakumod.
sub in-the-repo(IO::Path $f --> Str) is export { $f.relative(repo-root()) }

sub fixture(Str $rel --> IO::Path) is export { repo-root().add('testdata/packages').add($rel) }

sub fake-claude(--> IO::Path) is export { repo-root().add('testdata/fakeclaude/claude') }
sub fake-engine(--> IO::Path) is export { repo-root().add('testdata/fakeengine/dp') }

#| A writable copy of a fixture package.
sub copy-fixture(Str $rel --> IO::Path) is export {
    my $src = fixture($rel);
    my $dst = temp-dir();
    copy-tree($src, $dst);
    $dst;
}

sub copy-tree(IO::Path $src, IO::Path $dst) is export {
    # the order a directory lists in is the filesystem's: do not rely on a
    # subdirectory coming first to make the destination
    $dst.mkdir unless $dst.d;
    for $src.dir -> $e {
        my $t = $dst.add($e.basename);
        if $e.d { $t.mkdir; copy-tree($e, $t) }
        else { $t.spurt($e.slurp(:bin)); $t.chmod($e.mode) }
    }
}

sub read-lines(IO::Path $f --> List) is export {
    $f.f ?? $f.slurp.trim.lines.map(*.trim).List !! ();
}

#| The command that runs the runtime: the compiled binary named by
#| DO_321_TEST_BIN, else the source through rakupp (or raku).
sub runtime-command(--> List) is export {
    return (%*ENV<DO_321_TEST_BIN>,) if %*ENV<DO_321_TEST_BIN>;
    my $root = repo-root();
    ($*EXECUTABLE, '-I', $root.add('lib').Str, $root.add('bin/321').Str);
}

#| Run the CLI with arguments and optional stdin; returns (exit code,
#| stdout, stderr).  The environment is the current one plus %env.
sub x321(*@args, Str :$in = '', :%env, IO::Path :$cwd --> List) is export {
    # The suite runs inside a repository that keeps an IZ4, with a real iz4
    # on PATH.  Unless a test supplies one, there is no iz4, so no run
    # here is put to the developer's own.
    # Likewise the deploy binding: a developer's shell may export DP_BIN and
    # DP_EXECUTE, and a test that meant the fake engine must not reach the
    # real one.  Only what a test passes in %env binds anything.
    # And the harnesses: one installed and signed in on the developer's
    # machine would be given real work by a test that meant none.  Claude
    # Code is left as it was: tests that use it name the fake.
    my %e = %*ENV, DO_321_IZ4 => '/nonexistent/iz4', DP_BIN => '', DP_EXECUTE => '',
        DO_321_CLAUDE_SANDBOX => 'off', DO_321_CODEX_BINARY => '/nonexistent/codex', DO_321_GEMINI_BINARY => '/nonexistent/gemini', DO_321_OPENCODE_BINARY => '/nonexistent/opencode', DO_321_PI_BINARY => '/nonexistent/pi', %env;
    my $proc = run |runtime-command(), |@args, :in, :out, :err, :env(%e), |($cwd ?? (:cwd($cwd.Str)) !! ());
    $proc.in.print($in);
    # Raku++ 5.1 returns the Proc from closing stdin; a child that exited
    # non-zero would then throw when that value is sunk. Its exit code is
    # read below instead.
    try { $proc.in.close; Nil };
    my $out = $proc.out.slurp(:close);
    my $err = $proc.err.slurp(:close);
    ($proc.exitcode, $out, $err);
}
