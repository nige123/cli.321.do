# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::CommitOfWork;

use Do321::Protocol;
use Do321::Run::Resources;
use Do321::Settings;
use Do321::Words;

# One commit of finished work in a caller's workspace: the files that
# work changed, and nothing else that is there.  It is an ordinary commit
# on the branch that is checked out, in the caller's own name, so the
# caller can undo it as they would their own.
#
# The repository's own checks on a commit run, and their answer stands:
# where they refuse it, or it cannot be made, the work is left in the
# files as it was and the index is put back.  Nothing is ever pushed,
# and no commit that was already there is changed.

#| Run git in a workspace, with nothing to ask a person and no terminal
#| to ask at.  Returns (whether it succeeded, what it printed, what it
#| complained of).
my sub git(Str $workspace, *@args, Int :$seconds = 60 --> List) {
    my %env = |environment-for-git(), GIT_TERMINAL_PROMPT => '0';
    my $p = try run |time-limited($seconds), 'git', '-C', $workspace, |@args, :in, :out, :err, :env(%env);
    return (False, '', ($!.message.lines.head // '')) if $! or not $p.defined;
    try { $p.in.close; Nil };
    my $printed = $p.out.slurp(:close);
    my $complaint = $p.err.slurp(:close);
    ($p.exitcode == 0, $printed.trim, $complaint.trim);
}

#| The last thing git or a check it ran had to say, as the reason.
my sub last-word-of(Str $complaint --> Str) {
    $complaint.lines.grep(*.trim ne '').tail // phrase('run.commit.git-said-nothing');
}

class CommitOfWork is export {
    has Str $.workspace;
    has @.files;            #= the files the work changed, as git names them
    has Str $.subject;
    has Str $.body = '';

    #| Make the commit.  Returns (its id, nothing), or (nothing, why none
    #| was made) with the files and the index as they were.
    method make(--> List) {
        return (Str, phrase('run.commit.the-work-changed-no-file')) unless @!files;
        my ($added, $, $why-not-added) = git($!workspace, 'add', '-A', '--', |@!files);
        return (Str, last-word-of($why-not-added)) unless $added;
        my ($committed, $, $why-not-committed) = git($!workspace, 'commit', '--quiet', |self!its-words, '--', |@!files,
            seconds => MOST-SECONDS-FOR-A-COMMIT);
        return self!is-not-made(last-word-of($why-not-committed)) unless $committed;
        my ($named, $id, $) = git($!workspace, 'rev-parse', 'HEAD');
        ($named ?? $id !! '', Str);
    }

    #| The message as git takes it: the subject, then the body where there is one.
    method !its-words(--> List) {
        $!body eq '' ?? ('-m', $!subject) !! ('-m', $!subject, '-m', $!body);
    }

    #| The commit was refused or could not be made: the files are taken
    #| out of the index again, and the work stays in them.
    method !is-not-made(Str $why --> List) {
        git($!workspace, 'reset', '--quiet', '--', |@!files);
        (Str, $why);
    }
}
