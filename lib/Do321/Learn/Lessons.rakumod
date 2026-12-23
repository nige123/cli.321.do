# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Lessons;

use Do321::Clock;
use Do321::Words;
use Do321::Learn::Terms;
use Do321::Learn::Files;
use Do321::Learn::Guard;

#| Where a place keeps its lessons: <place>/.321/lessons, a file for
#| each.  A knowledge store keeps its lessons the same way, and each
#| lesson read from one says whose it is.

my sub short-id(--> Str) { ('a'..'z', '2'..'9').flat.roll(6).join }

my sub is-a-day(Str $day --> Bool) { (try Date.new($day)).defined }

class LessonFolder is export {
    has Str $.place;
    has Str $.owner = '';    # the store's name, where the place is a knowledge store

    method dir(--> IO::Path) { $!place.IO.add('.321').add('lessons') }

    #| The lessons kept here, each with the file it is kept in.  No
    #| place, no lessons.
    method all(--> List) {
        return () if $!place eq '';
        return () unless self.dir.d;
        my @lessons;
        for self.dir.dir(test => / '.json' $ /).sort -> $file {
            my $written = read-doc($file) // next;
            @lessons.push(self!read-as($written, $file));
        }
        @lessons.List;
    }

    method one(Str $id) { self.all.first({ (.<id> // '') eq $id }) }

    #| What is written of a lesson, with where it was read from.
    method !read-as($written, IO::Path $file --> Hash) {
        %(
            |$written,
            place => $!place,
            file  => $file.Str,
            |($!owner ne '' ?? (owner => $!owner) !! ()),
        );
    }

    #| A new lesson, on trial: it is tried from the next run here that it
    #| applies to.  The scope says when it applies; the provenance, where
    #| it came from.  When it holds and why may be said too.
    method add(Str $text, %scope, %provenance, Str :$when = '', Str :$because = '', Str :$expires = '' --> Hash) {
        die phrase('learning.a-lesson-is-kept-in-a-repository') if $!place eq '';
        die phrase('learning.not-a-day', given => $expires) if $expires ne '' and not is-a-day($expires);
        die phrase('learning.the-words-carry-a-secret')
            if secret-in("$text $when $because");
        my $dir = self.dir;
        $dir.parent.mkdir unless $dir.parent.d;
        $dir.mkdir unless $dir.d;
        my %lesson =
            schema          => SCHEMA-LESSON,
            id              => short-id(),
            text            => $text,
            scope           => %scope,
            state           => 'trial',
            confidentiality => LABEL-CONFIDENTIAL,
            provenance      => %( |%provenance, at => now-to-the-second() );
        %lesson<when> = $when if $when ne '';
        %lesson<because> = $because if $because ne '';
        %lesson<expires> = $expires if $expires ne '';
        my $file = $dir.add("{%lesson<id>}.json");
        write-doc($file, %lesson);
        self!read-as(%lesson, $file);
    }
}

# The same, asked by the place: what callers have always said.

sub lessons-dir(Str $place --> IO::Path) is export { LessonFolder.new(:$place).dir }

sub lessons(Str $place, Str :$owner = '' --> List) is export { LessonFolder.new(:$place, :$owner).all }
sub lesson(Str $place, Str $id) is export { LessonFolder.new(:$place).one($id) }

sub add-lesson(Str $place, Str $text, %scope, %provenance, Str :$when = '', Str :$because = '',
               Str :$expires = '', Str :$owner = '' --> Hash) is export {
    LessonFolder.new(:$place, :$owner).add($text, %scope, %provenance, :$when, :$because, :$expires);
}
