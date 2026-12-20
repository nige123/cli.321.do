# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said of a resource, in its own words: why an address cannot be
# kept, why a resource cannot be added or found on this machine, and why a
# worktree could not be made of one.  The sentences live here, apart from
# the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/Run/Resources.rakumod decides which one is said, and
# when.  A sentence with something in it is a sub named for the moment it
# is said; a sentence that never changes is a constant.
unit module Do321::Run::Resources::Words;

# ------------------------------------------------------------ an address that cannot be kept

#| The address given runs over more than one line.
constant AN-ADDRESS-IS-ONE-LINE is export = 'an address is one line';

#| The address has a user or a password before its host.
constant THE-ADDRESS-CARRIES-CREDENTIALS is export =
    'the address carries credentials (the part before @); keep the address without them '
        ~ 'and let git find the credentials on this machine';

#| The address has a token, a key or a password in its query.
constant THE-ADDRESS-CARRIES-A-TOKEN is export =
    'the address carries a token in its query; keep the address without it';

# ------------------------------------------------------------ a resource that cannot be added

#| The name given for a resource has a character a name cannot have.
sub not-a-name-a-resource-can-have(Str $name --> Str) is export {
    "'$name' is not a name a resource can have: letters, digits, dot, dash and underscore";
}

#| Someone tried to call a resource 'workspace'.
constant WORKSPACE-IS-NOT-A-RESOURCES-NAME is export =
    "'workspace' is the run's own working area, and is not a resource's name";

#| The path given for a resource has no file or directory at it.
sub nothing-is-at-the-path(Str $path --> Str) is export { "nothing is at $path" }

# ------------------------------------------------------------ a resource a package names

#| A package names a resource this machine has not been told of: how to
#| say where it is, with the address the package knows it by.
sub the-resource-is-not-known-here(Str $name, Str $url --> Str) is export {
    "the resource '$name' is not known on this machine; say where it is: 321 resources add $name <path>"
        ~ ($url ne '' ?? " --url $url" !! '');
}

#| A resource this machine was told of is no longer where it was.
sub the-resource-is-no-longer-there(Str $name, Str $path --> Str) is export {
    "the resource '$name' was at $path, and nothing is there now";
}

# ------------------------------------------------------------ a worktree for one run

#| The checkout a worktree was asked of has never had a commit.
sub nothing-to-make-a-worktree-of(Str $checkout --> Str) is export {
    "$checkout has no commit yet, so there is nothing to make a worktree of";
}

#| git refused to add the worktree: its own last line of complaint.
sub git-could-not-make-a-worktree($what-git-said --> Str) is export {
    "git could not make a worktree: {$what-git-said}";
}

#| What stands for git's complaint when it failed and printed none.
constant GIT-SAID-NOTHING is export = 'it said nothing';
