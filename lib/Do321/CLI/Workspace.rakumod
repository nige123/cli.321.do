# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Workspace;

#| Where a command works: whether it touches a workspace, and which one.

use Do321::Protocol;

#| Whether a package could read or write files at all: only then does
#| the enclosing repository become its workspace.
sub touches-workspace(%m --> Bool) is export {
    for |@(%m<capabilities><required> // []), |@(%m<capabilities><optional> // []) -> $c {
        return True if is-in($c, [CAP-REPO-READ, CAP-REPO-WRITE, CAP-FILES-READ, CAP-FILES-WRITE, CAP-SHELL-RUN]);
    }
    False;
}

#| The git repository enclosing dir, or none.  Returns (path, kind).
sub resolve-workspace(Str $flag --> List) is export {
    my $dir = $flag ne '' ?? $flag.IO !! $*CWD;
    my $abs = try $dir.absolute.IO;
    return ('', 'none') without $abs;
    my $p = $abs;
    loop {
        my $git = $p.add('.git');
        return ($p.Str, 'git') if $git.d or $git.f;
        last if $p.parent.Str eq $p.Str;
        $p = $p.parent;
    }
    $flag ne '' ?? ($abs.Str, 'none') !! ('', 'none');
}
