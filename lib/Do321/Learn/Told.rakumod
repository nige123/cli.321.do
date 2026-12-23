# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Told;

use Do321::Learn::Terms;
use Do321::Learn::Lesson;
use Do321::Learn::Lessons;
use Do321::Learn::KnowledgeStore;

#| What a run is told of what is already known.

my sub newest-first(@lessons) { @lessons.sort(*.learnt-at).reverse }

#| What a run in a place is told of the lessons learnt there: the lines,
#| and the ids of the lessons among them.  Kept lessons before those on
#| trial, the newest first, LESSONS-CAP at most; never a reverted or an
#| expired one, and never a lesson of any other place.  With a policy,
#| the lessons of the stores that name this place are told too.  The
#| third thing returned is the providers those lessons may go to, when a
#| store they came from names any, and Nil otherwise: the package
#| carries it, so the work is placed only where they may go.
#| They are said as what is known, not as orders.
sub known-lines(Str $place, Str :$agent = '', :@skills, :%policy --> List) is export {
    my @all = lessons($place);
    my %have = @all.map({ (.<id> // '').Str => True });
    my %store;
    for stores-serving(%policy, $place) -> $store {
        next if $store.is-kept-in($place);
        %store{$store.name} = $store;
        @all.append($store.lessons-not-among(%have));
    }
    my @mine = @all.map({ Lesson.new(as-read => $_) }).grep({ .applies-to(:$agent, :@skills) });
    my @kept = newest-first(@mine.grep({ .is-kept }));
    my @on-trial = newest-first(@mine.grep({ not .is-kept }));
    my @told = (|@kept, |@on-trial).head(LESSONS-CAP);
    my @drawn-on = @told.map(*.store).grep(* ne '').unique.map({ %store{$_} });
    (@told.map(*.as-a-run-is-told).List, @told.map(*.id).List, providers-every-store-allows(@drawn-on));
}
