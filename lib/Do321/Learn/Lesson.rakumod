# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Lesson;

use Do321::Clock;
use Do321::Words;
use Do321::Learn::Terms;
use Do321::Learn::Files;
use Do321::Learn::Place;
use Do321::Learn::WorkAsked;

#| One lesson: what work in a place taught, kept in that place for life.
#| It reaches an agent as what is already known.  It is advice, never an
#| instruction: it grants nothing.

class Lesson is export {
    #| What is written of it, with where it was read from: its place,
    #| its file, and the name of its store where it came from one.
    has %.as-read;

    method id(--> Str) { %!as-read<id>.Str }
    method text(--> Str) { (%!as-read<text> // '').Str }

    #| The knowledge store it was read from, '' for a repository's own.
    method store(--> Str) { (%!as-read<owner> // '').Str }
    method is-of-a-store(--> Bool) { self.store ne '' }

    #| Whose it is: the store's name, or the repository's.
    method owner(--> Str) {
        return self.store if self.is-of-a-store;
        place-name((%!as-read<place> // '').Str);
    }

    #| Its label: confidential to its scope, whatever is written on it.
    method label(--> Str) { LABEL-CONFIDENTIAL }

    method is-kept(--> Bool) { (%!as-read<state> // '') eq 'kept' }
    method is-reverted(--> Bool) { (%!as-read<state> // '') eq 'reverted' }

    #| Has its time run out?  One with no end has not.
    method has-expired(Str :$today = Date.today.Str --> Bool) {
        my $last-day = (%!as-read<expires> // '').Str;
        return False if $last-day eq '';
        $last-day lt $today;
    }

    #| When it was learnt, '' where nothing says.
    method learnt-at(--> Str) { ((%!as-read<provenance> // {})<at> // '').Str }

    #| The scope it states: any of an agent, a skill, an operation and
    #| the files it is about.  Anything else written there is not asked.
    method scope(--> Hash) { %!as-read<scope> ~~ Associative ?? %!as-read<scope>.Hash !! {} }

    #| One word of its scope, '' where it does not state it.
    method !asks-for(Str $what --> Str) { (self.scope{$what} // '').Str }

    #| The files it is about, none where it does not say.
    method paths(--> List) { @(self.scope<paths> // []).map(*.Str).List }

    #| Does it apply to this piece of work in its place?
    method applies-to(Str :$agent = '', :@skills, Str :$operation = '', :@paths --> Bool) {
        my $work = WorkAsked.new(:$agent, :@skills, :$operation, :@paths);
        self.why-it-is-left-out-of($work) eq '';
    }

    #| Why this work is not told it, '' when it is for this work.  Every
    #| scope it states must match; a scope it does not state is not
    #| asked.  A reverted lesson is for no work, and nor is an expired
    #| one.  The answer is one of LEFT-OUT-BECAUSE, for a person to read.
    method why-it-is-left-out-of(WorkAsked $work --> Str) {
        return 'reverted' if self.is-reverted;
        return 'expired' if self.has-expired;
        return 'another-agent' unless self!is-not-asked-or('agent', { $work.is-done-by($_) });
        return 'another-skill' unless self!is-not-asked-or('skill', { $work.has-the-skill($_) });
        return 'another-operation' unless self!is-not-asked-or('operation', { $_ eq $work.operation });
        return 'other-files' unless self!is-about-its-files($work);
        '';
    }

    #| A scope it does not state always holds; one it states is tested.
    method !is-not-asked-or(Str $what, &holds --> Bool) {
        my $wanted = self!asks-for($what);
        return True if $wanted eq '';
        so holds($wanted);
    }

    method !is-about-its-files(WorkAsked $work --> Bool) {
        return True unless self.paths;
        $work.names-a-file-among(self.paths);
    }

    method scope-in-words(--> Str) {
        my ($agent, $skill, $operation) = <agent skill operation>.map({ self!asks-for($_) });
        my @said;
        @said.push(phrase('learning.scoped-to-the-agent', :$agent)) if $agent ne '';
        @said.push(phrase('learning.scoped-to-the-skill', :$skill)) if $skill ne '';
        @said.push(phrase('learning.scoped-to-the-operation', :$operation)) if $operation ne '';
        @said.push(phrase('learning.scoped-to-the-files', files => self.paths.join(', '))) if self.paths;
        @said ?? @said.join(', ') !! phrase('learning.every-agent');
    }

    #| As a run is told it: whose it is, and that it is advice.
    method as-a-run-is-told(--> Str) {
        my $whose = self.is-of-a-store
            ?? phrase('learning.a-lesson-of-a-store', owner => %!as-read<owner>)
            !! phrase('learning.a-lesson-learnt-in-this-repository');
        phrase('learning.told-as-advice', :$whose, lesson => %!as-read<text>);
    }

    #| What is written in its file: all of it but where it was read from.
    method as-written(--> Hash) { %( %!as-read.grep({ .key eq none(<place file owner>) }) ) }

    #| What is written, read again from where this one was.
    method !read-as(%written --> Hash) {
        %(
            |%written,
            place => %!as-read<place>,
            file  => %!as-read<file>,
            |(self.is-of-a-store ?? (owner => %!as-read<owner>) !! ()),
        );
    }

    #| A change of state, with who made it: a person by name, or
    #| EVIDENCE when the runs made it (review-lessons).  Gives the lesson
    #| as it now reads.
    method move-to(Str $state, Str $why = '', Str :$by = '', :%figures --> Hash) {
        my %written = self.as-written;
        %written<state> = $state;
        my @history = @(%written<history> // []);
        @history.push(%(
            state => $state,
            at    => now-to-the-second(),
            why   => $why,
            |($by ne '' ?? (by => $by) !! ()),
            |(%figures ?? (figures => %figures) !! ()),
        ));
        %written<history> = @history;
        write-doc(%!as-read<file>.IO, %written);
        self!read-as(%written);
    }

    #| Its scope as a person now says it: what it was is kept beside what
    #| it became, with who said so and when.  Its state does not move.
    method scoped-to(%scope, Str :$by = '' --> Hash) {
        my %written = self.as-written;
        my @scoped = @(%written<scoped> // []);
        @scoped.push(%(
            was => self.scope,
            now => %scope,
            at  => now-to-the-second(),
            |($by ne '' ?? (by => $by) !! ()),
        ));
        %written<scope> = %scope;
        %written<scoped> = @scoped;
        write-doc(%!as-read<file>.IO, %written);
        self!read-as(%written);
    }

    #| What it was before it was last reverted: on trial, where nothing says.
    method state-before-it-was-reverted(--> Str) {
        my @states = @(%!as-read<history> // []).map({ ($_<state> // '').Str });
        my $before = @states.reverse.first({ $_ ne 'reverted' });
        $before // 'trial';
    }

    #| It went into a skill, and says which: it is still told as before.
    method went-into(Str $skill) {
        my %written = self.as-written;
        %written<skills> = [ |@(%!as-read<skills> // []).grep(* ne $skill), $skill ];
        write-doc(%!as-read<file>.IO, %written);
    }

    method forget() { %!as-read<file>.IO.unlink }
}

# The same, asked of a lesson as it was read: what callers have always said.

sub lesson-label(%l --> Str) is export { Lesson.new(as-read => %l).label }
sub lesson-owner(%l --> Str) is export { Lesson.new(as-read => %l).owner }

sub lesson-expired(%l, Str :$today = Date.today.Str --> Bool) is export {
    Lesson.new(as-read => %l).has-expired(:$today);
}

sub lesson-applies(%l, Str :$agent = '', :@skills) is export {
    Lesson.new(as-read => %l).applies-to(:$agent, :@skills);
}

sub rescope-lesson(%l, %scope, Str :$by = '' --> Hash) is export {
    Lesson.new(as-read => %l).scoped-to(%scope, :$by);
}

#| A reverted lesson put back as it was before, by a person.
sub restore-lesson(%l, Str $why = '', Str :$by = '' --> Hash) is export {
    my $lesson = Lesson.new(as-read => %l);
    $lesson.move-to($lesson.state-before-it-was-reverted, $why, :$by);
}

sub scope-text(%l --> Str) is export { Lesson.new(as-read => %l).scope-in-words }

sub set-lesson-state(%l, Str $state, Str $why = '', Str :$by = '', :%figures) is export {
    Lesson.new(as-read => %l).move-to($state, $why, :$by, :%figures);
}

sub remove-lesson(%l) is export { Lesson.new(as-read => %l).forget }
sub mark-in-skill(%l, Str $skill) is export { Lesson.new(as-read => %l).went-into($skill) }
