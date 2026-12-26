# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Told;

use Do321::Words;
use Do321::Learn::Terms;
use Do321::Learn::Lesson;
use Do321::Learn::Lessons;
use Do321::Learn::WorkAsked;
use Do321::Learn::KnowledgeStore;

#| What a run is told of what is already known.

my sub newest-first(@lessons) { @lessons.sort(*.learnt-at).reverse }

#| The lessons in reach of one piece of work in a place, and which of
#| them it is told.  In reach are the lessons learnt in the place and,
#| with a policy, those of the stores that name it; never a lesson of
#| any other place.  It is told those that are for this work: kept ones
#| before those on trial, the newest first, LESSONS-CAP at most.  This is
#| the one place that is decided, whatever the work runs on and however
#| often it is asked, so a lesson a person reverted is told to nothing
#| that starts after.
class LessonsForWork is export {
    has Str $.place;
    has WorkAsked $.work = WorkAsked.new;
    has %.policy;
    has @!in-reach;
    has %!store;
    has Bool $!gathered = False;

    #| Every lesson in reach, as read.
    method in-reach(--> List) {
        self!gather unless $!gathered;
        @!in-reach.List;
    }

    method !gather {
        $!gathered = True;
        my @all = lessons($!place);
        my %have = @all.map({ (.<id> // '').Str => True });
        for stores-serving(%!policy, $!place) -> $store {
            next if $store.is-kept-in($!place);
            %!store{$store.name} = $store;
            @all.append($store.lessons-not-among(%have));
        }
        @!in-reach = @all.map({ Lesson.new(as-read => $_) });
    }

    #| The lessons that are for this work, in the order they are told.
    method for-this-work(--> List) {
        my @mine = self.in-reach.grep({ .why-it-is-left-out-of($!work) eq '' });
        my @kept = newest-first(@mine.grep({ .is-kept }));
        my @on-trial = newest-first(@mine.grep({ not .is-kept }));
        (|@kept, |@on-trial).List;
    }

    method told(--> List) { self.for-this-work.head(LESSONS-CAP).List }

    #| Each lesson in reach with whether this work is told it and, where
    #| it is not, why: for a person who asks.
    method each-with-why(--> List) {
        my %is-told = self.told.map({ .id => True });
        self.in-reach.map(-> $lesson {
            my $why = $lesson.why-it-is-left-out-of($!work);
            $why = 'over-the-cap' if $why eq '' and not %is-told{$lesson.id};
            %( :$lesson, told => $why eq '', :$why );
        }).List;
    }

    #| The providers the lessons told may go to, when a store they came
    #| from names any, and Nil otherwise.
    method providers-they-may-go-to {
        my @drawn-on = self.told.map(*.store).grep(* ne '').unique.map({ %!store{$_} });
        providers-every-store-allows(@drawn-on);
    }
}

#| What a run in a place is told of the lessons learnt there: the lines,
#| the ids of the lessons among them, and the providers those lessons
#| may go to (Nil where no store says): the package carries that, so the
#| work is placed only where they may go.  They are said as what is
#| known, not as orders.
sub known-lines(Str $place, Str :$agent = '', :@skills, :%policy --> List) is export {
    my $lessons = LessonsForWork.new(:$place, work => WorkAsked.new(:$agent, :@skills), :%policy);
    my @told = $lessons.told;
    (@told.map(*.as-a-run-is-told).List, @told.map(*.id).List, $lessons.providers-they-may-go-to);
}

#| What is known as it still stands: the lines a package carries, less
#| any that a lesson of this place said and a person has since reverted,
#| or whose time ran out.  A package is never changed; what the next
#| attempt is told is.  Each line dropped is said once more, as
#| withdrawn, so an agent that already read it knows.
sub lines-as-they-stand(@lines, Str $place --> List) is export {
    return @lines.List if $place eq '' or not @lines;
    my @gone = lessons($place).map({ Lesson.new(as-read => $_) }).grep({ .is-reverted or .has-expired });
    my %withdrawn = @gone.map({ .as-a-run-is-told => .text });
    return @lines.List unless %withdrawn;
    my @stand = @lines.grep({ not %withdrawn{$_.Str}:exists });
    my @said-again = @lines.grep({ %withdrawn{$_.Str}:exists })
        .map({ phrase('learning.told-earlier-and-since-withdrawn', lesson => %withdrawn{$_.Str}) });
    (|@stand, |@said-again).List;
}
