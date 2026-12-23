# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Place;

#| The place work is done in: the repository, which is the scope a
#| lesson is learnt in and kept in.

my sub git-says(Str $dir, *@ask --> Str) {
    my $p = try run 'git', '-C', $dir, 'rev-parse', |@ask, :out, :err;
    return '' without $p;
    my $o = $p.out.slurp(:close).trim;
    $p.err.slurp(:close);
    $p.exitcode == 0 ?? $o !! '';
}

#| The place a directory's work is done in: the repository it is in, or
#| '' when it is in none.  A worktree is its repository, not a place of
#| its own, so what is learnt in one is kept where the others find it.
sub place-of(Str $workspace --> Str) is export {
    return '' if $workspace eq '';
    return '' unless $workspace.IO.d;
    my $common = git-says($workspace, '--path-format=absolute', '--git-common-dir');
    return $common.IO.parent.Str if $common ne '' and $common.IO.basename eq '.git';
    git-says($workspace, '--show-toplevel');
}

#| What a place is called on a screen: its directory's name.
sub place-name(Str $place --> Str) is export { $place eq '' ?? '' !! $place.IO.basename }
