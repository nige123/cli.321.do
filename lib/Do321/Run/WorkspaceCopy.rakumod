# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::WorkspaceCopy;

use Do321::Run::Resources;
use Do321::Words;

# A copy of a workspace for one run to write in while other runs write in
# theirs.  It is a git worktree that starts as the workspace stands, work
# nobody has committed included.  When the run ends, what it changed is
# brought into the workspace as edits nobody has committed: exactly what
# would be there had the run worked in the workspace itself.
#
# Nothing is committed here, in the copy or in the workspace, and the
# workspace's own index is never touched: whoever brings the work in
# decides what becomes of it.  Git keeps the trees that are compared;
# they are named by no branch and it clears them away in time.

#| Run git in a directory.  Returns (whether it succeeded, what it printed).
my sub git(Str $dir, *@args, :%with --> List) {
    my %env = |environment-for-git(), |%with;
    my $p = try run 'git', '-C', $dir, |@args, :out, :err, :env(%env);
    return (False, '') if $! or not $p.defined;
    my $printed = $p.out.slurp(:close);
    $p.err.slurp(:close);
    ($p.exitcode == 0, $printed.trim);
}

#| An index of its own beside a checkout's index, begun as a copy of it
#| so that git need not read every file again.
my sub index-of-its-own(Str $dir --> IO::Path) {
    my ($found, $where) = git($dir, 'rev-parse', '--git-path', 'index');
    return IO::Path unless $found and $where ne '';
    my $real = $where.IO.is-absolute ?? $where.IO !! $dir.IO.add($where);
    my $own = $real.sibling('index.321.' ~ $*PID ~ '.' ~ (^1_000_000_000).pick);
    try $real.copy($own) if $real.e;
    $own;
}

#| The tree of a checkout as it stands: its files as they are now, the
#| ones nobody has added included and the ignored ones left out.  It is
#| written through an index of its own, so the checkout's index is left
#| as it was.  '' where git cannot say.
sub tree-as-it-stands(Str $dir --> Str) is export {
    my $index = index-of-its-own($dir);
    return '' without $index;
    LEAVE { try $index.unlink }
    my %with = GIT_INDEX_FILE => $index.Str;
    my ($added, $) = git($dir, 'add', '-A', :%with);
    return '' unless $added;
    my ($written, $tree) = git($dir, 'write-tree', :%with);
    $written ?? $tree !! '';
}

class WorkspaceCopy is export {
    has Str $.of;           #= the workspace it is a copy of
    has Str $.path;         #= where the copy is
    has Str $.base;         #= the commit the workspace stood on
    has Str $.began-as;     #= the tree the copy began as
    has @.files-brought-in; #= the files whose changes went into the workspace

    #| A copy of a workspace as it stands now.  Returns (the copy,
    #| nothing) or (nothing, why none could be made).
    method made-of(Str $workspace, IO::Path $home --> List) {
        my $began-as = tree-as-it-stands($workspace);
        return (WorkspaceCopy, phrase('run.copy.cannot-say-how-it-stands', :$workspace)) if $began-as eq '';
        my ($path, $base, $why) = make-worktree($workspace, $home);
        return (WorkspaceCopy, $why) with $why;
        my $copy = WorkspaceCopy.new(of => $workspace, :$path, :$base, :$began-as);
        return ($copy, Str) if $copy!is-made-to-stand-as-the-workspace-does;
        $copy.drop;
        (WorkspaceCopy, phrase('run.copy.cannot-be-made-to-stand-as-it-does', :$workspace));
    }

    #| A copy of a workspace as it stood at a commit, whatever has been
    #| done in the workspace since.  Returns (the copy, nothing) or
    #| (nothing, why none could be made).
    method made-at(Str $workspace, Str $commit, IO::Path $home --> List) {
        my ($path, $base, $why) = make-worktree($workspace, $home, at => $commit);
        return (WorkspaceCopy, phrase('run.copy.no-such-commit-to-start-from', :$workspace, :$commit)) with $why;
        my ($found, $began-as) = git($path, 'rev-parse', 'HEAD^{tree}');
        my $copy = WorkspaceCopy.new(of => $workspace, :$path, :$base, :$began-as);
        return ($copy, Str) if $found;
        $copy.drop;
        (WorkspaceCopy, phrase('run.copy.cannot-say-how-it-stands', :$workspace));
    }

    #| The tree of the copy as it stands now; '' where git cannot say.
    method stands-as(--> Str) { tree-as-it-stands($!path) }

    #| Make the copy's files stand as a tree git keeps: every file of the
    #| tree as the tree has it, and no other file but those git ignores.
    #| Its index goes back to the commit, so git shows the tree as work
    #| nobody has committed.
    method stand-as(Str $tree --> Bool) {
        my ($every-file-is-known, $) = git($!path, 'add', '-A');
        return False unless $every-file-is-known;
        my ($files-are-there, $) = git($!path, 'read-tree', '-u', '--reset', $tree);
        return False unless $files-are-there;
        my ($index-is-back, $) = git($!path, 'read-tree', 'HEAD');
        $index-is-back;
    }

    #| The copy a run's record names, or none where it names no copy.
    method named-in(%record --> WorkspaceCopy) {
        return WorkspaceCopy if (%record<beganAs> // '') eq '';
        WorkspaceCopy.new(
            of       => ~%record<of>,
            path     => ~%record<path>,
            base     => ~(%record<base> // ''),
            began-as => ~%record<beganAs>,
        );
    }

    #| The copy as a run's record keeps it.
    method as-a-record(--> Hash) {
        %(
            kind    => 'git-worktree',
            of      => $!of,
            path    => $!path,
            base    => $!base,
            beganAs => $!began-as,
        );
    }

    #| The worktree is made at the last commit: its files become the
    #| workspace's as they stand, and its index goes back to the commit,
    #| so git shows the same work in progress in both.
    method !is-made-to-stand-as-the-workspace-does(--> Bool) {
        my ($files-are-there, $) = git($!path, 'read-tree', '-u', '--reset', $!began-as);
        return False unless $files-are-there;
        my ($index-is-back, $) = git($!path, 'read-tree', 'HEAD');
        $index-is-back;
    }

    #| Bring what was changed in the copy into the workspace.  Returns ''
    #| once it is there (or nothing was changed), or why it no longer
    #| fits; the workspace is then exactly as it was.
    method bring-in(--> Str) {
        my $patch = ($!path ~ '.patch').IO;
        LEAVE { try $patch.unlink }
        my $ended-as = tree-as-it-stands($!path);
        return phrase('run.copy.cannot-say-what-it-changed') if $ended-as eq '';
        return '' if $ended-as eq $!began-as;
        my ($compared, $) = git($!of, 'diff', '--binary', '--full-index', '--no-renames', "--output=$patch",
            $!began-as, $ended-as);
        return phrase('run.copy.cannot-say-what-it-changed') unless $compared;
        return '' if $patch.s == 0;
        my ($fits, $) = git($!of, 'apply', '--check', '--whitespace=nowarn', $patch.Str);
        return self!why-it-no-longer-fits($patch) unless $fits;
        my @files = self!files-in($patch);
        my ($applied, $) = git($!of, 'apply', '--whitespace=nowarn', $patch.Str);
        return self!why-it-no-longer-fits($patch) unless $applied;
        @!files-brought-in = @files;
        '';
    }

    #| Why a patch cannot go in: the files it touches that have moved on.
    method !why-it-no-longer-fits(IO::Path $patch --> Str) {
        phrase('run.copy.it-no-longer-fits', files => self!files-in($patch).head(8).join(', '));
    }

    #| The files a patch touches, as git names them.
    method !files-in(IO::Path $patch --> List) {
        my ($listed, $names) = git($!of, 'apply', '--numstat', '-z', $patch.Str);
        return () unless $listed;
        $names.split("\0").map({ .split("\t")[2] // '' }).grep(* ne '').List;
    }

    #| Remove the copy.  What was changed in it and not brought in goes with it.
    method drop() { drop-worktree(%( of => $!of, path => $!path )) }
}
