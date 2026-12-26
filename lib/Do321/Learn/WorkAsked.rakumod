# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::WorkAsked;

#| A piece of work as a lesson asks of it: who is to do it and with which
#| skills, the operation it belongs to and the files it names; and the
#| harness it runs on, which no lesson is scoped to and a person may
#| want to know when a lesson was learnt on another.  Whatever nothing says is
#| left empty, and a lesson that asks for it is then not for this work:
#| a lesson reaches the work it was learnt for, not everything near it.

class WorkAsked is export {
    has Str $.agent = '';
    has @.skills;
    has Str $.operation = '';
    has Str $.harness = '';
    has @.paths;

    #| An agent is named in full (publisher/name) or by its name alone.
    method is-done-by(Str $agent --> Bool) {
        return True if $agent eq $!agent;
        $!agent.ends-with('/' ~ $agent);
    }

    method has-the-skill(Str $skill --> Bool) { @!skills.first({ $_ eq $skill }).defined }

    #| Does it name a file one of these patterns covers?  A pattern is a
    #| file, a directory (everything under it), or a path with * for part
    #| of a name and ** for any run of directories.
    method names-a-file-among(@patterns --> Bool) {
        @!paths.first(-> $path { @patterns.first({ covers($_.Str, $path.Str) }).defined }).defined;
    }
}

my sub covers(Str $pattern, Str $path --> Bool) {
    return True if $pattern eq $path;
    return $path.starts-with($pattern.subst(/ '/' $ /, '') ~ '/') unless $pattern.contains('*');
    the-parts-match($pattern.split('/').List, $path.split('/').List);
}

#| A path matched a directory at a time: ** stands for none or many.
my sub the-parts-match(@pattern, @path --> Bool) {
    return @path.elems == 0 if @pattern.elems == 0;
    my @rest = @pattern[1 .. *];
    return any-run-of-directories-fits(@rest, @path) if @pattern[0] eq '**';
    return False if @path.elems == 0;
    return False unless the-name-matches(@pattern[0], @path[0]);
    the-parts-match(@rest, @path[1 .. *].List);
}

my sub any-run-of-directories-fits(@rest, @path --> Bool) {
    return True if @rest.elems == 0;
    (0 .. @path.elems).first({ the-parts-match(@rest, @path[$_ .. *].List) }).defined;
}

#| One name against one part of a pattern: each * stands for any letters.
my sub the-name-matches(Str $pattern, Str $name --> Bool) {
    return $pattern eq $name unless $pattern.contains('*');
    my @pieces = $pattern.split('*');
    return False unless $name.starts-with(@pieces[0]);
    return False unless $name.ends-with(@pieces[*-1]);
    my $from = 0;
    for @pieces -> $piece {
        my $found = $name.index($piece, $from) // return False;
        $from = $found + $piece.chars;
    }
    True;
}

#| The files a request names: each word of it that is a file or a
#| directory of the workspace, as the workspace knows it.  A request that
#| names none is about no file in particular.
sub paths-named-in(Str $request, Str $workspace --> List) is export {
    return () if $workspace eq '';
    my @words = $request.words.map({ .subst(/^ <[`'"(\[]>+ /, '').subst(/ <[`'"),.;:!?\]]>+ $/, '') });
    my @named = @words.grep({ looks-like-a-path($_) and $workspace.IO.add($_).e });
    @named.map({ .subst(/^ './' /, '').subst(/ '/' $ /, '') }).unique.List;
}

my sub looks-like-a-path(Str $word --> Bool) {
    return False if $word eq '' or $word.starts-with('/') or $word.contains('..');
    $word.contains('/') or $word.contains('.');
}
