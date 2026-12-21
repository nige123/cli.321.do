# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a run is told before it starts, where saying it takes a choice: one of
# several sentences, a count, or a mark that depends on the terminal.  Each
# routine is named for the moment it is said and asks the dictionary for its
# pieces by key.  The words themselves, with every sentence that needs no
# choosing, are in lib/Do321/Words/EN/Prompt.rakumod.
#
# Every one is read by a model, and several by the tests that protect a
# promise: a word changed here changes what every run is told.  None of it is
# authority.  The grants are, and they were settled before any of this is
# said.
unit module Do321::Run::Prompt::Words;

use Do321::Words;

# ------------------------------------------------------------ its authority for this task

#| One thing the task says it may do, with its scope where it has one.
sub the-task-may($capability, $scope --> Str) is export {
    return phrase('prompt.the-task-may', :$capability) if $scope eq '';
    phrase('prompt.the-task-may.scoped', :$capability, :$scope);
}

#| The one action a person has approved, and on what where it names a target.
sub one-action-is-approved($action, $target --> Str) is export {
    return phrase('prompt.one-action-is-approved', :$action) if $target eq '';
    phrase('prompt.one-action-is-approved.on-a-target', :$action, :$target);
}

# ------------------------------------------------------------ what it is given

#| One resource: its name, what kind of thing it is, where it is, and
#| whether it may be changed or only read.
sub a-resource-you-are-given($name, $kind, $path, Bool :$may-change --> Str) is export {
    my $what = what-kind-of-resource($kind);
    return phrase('prompt.a-resource-you-are-given.may-change', :$name, :$what, :$path) if $may-change;
    phrase('prompt.a-resource-you-are-given.read-only', :$name, :$what, :$path);
}

my sub what-kind-of-resource($kind --> Str) {
    given $kind {
        when 'git'  { phrase('prompt.a-resource-you-are-given.git')   }
        when 'dir'  { phrase('prompt.a-resource-you-are-given.dir')   }
        when 'file' { phrase('prompt.a-resource-you-are-given.file')  }
        default     { phrase('prompt.a-resource-you-are-given.other') }
    }
}

# ------------------------------------------------------------ who it may hand work to

#| One agent of the team: its name, its role and what it needs.
sub one-you-may-hand-work-to($agent, Str $role, @needs --> Str) is export {
    phrase('prompt.one-you-may-hand-work-to', :$agent,
        role  => $role ne '' ?? phrase('prompt.one-you-may-hand-work-to.role', :$role) !! '',
        needs => @needs ?? phrase('prompt.one-you-may-hand-work-to.needs', needs => @needs.join(', ')) !! '');
}

#| What the team may be given between them, and that it is the limit.
sub what-they-may-be-given(@delegable --> Str) is export {
    phrase('prompt.what-they-may-be-given',
        delegable => @delegable.join(', ') || phrase('prompt.what-they-may-be-given.nothing'));
}
