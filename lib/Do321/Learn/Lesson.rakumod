# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Lesson;

use Do321::Clock;
use Do321::Words;
use Do321::Learn::Terms;
use Do321::Learn::Files;
use Do321::Learn::Place;

#| One lesson: what work in a place taught, kept in that place for life.
#| It reaches an agent as what is already known.  It is advice, never an
#| instruction: it grants nothing.

class Lesson is export {
    #| What is written of it, with where it was read from: its place,
    #| its file, and the name of its store where it came from one.
    has %.as-read;

    method id(--> Str) { %!as-read<id>.Str }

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

    #| The scope it states: an agent, a skill, both or neither.
    method scope(--> Hash) { %!as-read<scope> ~~ Associative ?? %!as-read<scope>.Hash !! {} }

    #| Does it apply to this piece of work in its place?  Every scope it
    #| states must match; a scope it does not state is not asked.  A
    #| reverted lesson applies to nothing, and nor does an expired one.
    method applies-to(Str :$agent = '', :@skills --> Bool) {
        return False if self.is-reverted;
        return False if self.has-expired;
        return False unless self!is-for-the-agent($agent);
        self!is-for-one-of(@skills);
    }

    #| An agent is named in full (publisher/name) or by its name alone.
    method !is-for-the-agent(Str $agent --> Bool) {
        my $wanted = self.scope<agent> // '';
        return True if $wanted eq '';
        return True if $wanted eq $agent;
        $agent.ends-with('/' ~ $wanted);
    }

    method !is-for-one-of(@skills --> Bool) {
        my $wanted = self.scope<skill> // '';
        return True if $wanted eq '';
        @skills.first({ $_ eq $wanted }).defined;
    }

    method scope-in-words(--> Str) {
        my %scope = self.scope;
        my @said;
        @said.push(phrase('learning.scoped-to-the-agent', agent => %scope<agent>)) if (%scope<agent> // '') ne '';
        @said.push(phrase('learning.scoped-to-the-skill', skill => %scope<skill>)) if (%scope<skill> // '') ne '';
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

sub scope-text(%l --> Str) is export { Lesson.new(as-read => %l).scope-in-words }

sub set-lesson-state(%l, Str $state, Str $why = '', Str :$by = '', :%figures) is export {
    Lesson.new(as-read => %l).move-to($state, $why, :$by, :%figures);
}

sub remove-lesson(%l) is export { Lesson.new(as-read => %l).forget }
sub mark-in-skill(%l, Str $skill) is export { Lesson.new(as-read => %l).went-into($skill) }
