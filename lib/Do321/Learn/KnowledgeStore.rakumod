# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::KnowledgeStore;

use Do321::Words;
use Do321::Learn::Words;
use Do321::Learn::Place;
use Do321::Learn::Lesson;
use Do321::Learn::Lessons;

#| A scope wider than a repository: a knowledge store its owner keeps
#| for more than one (an organisation's, a team's, a person's own) and
#| names in policy with the places that may draw on it.

my sub tidy-path(Str $p --> Str) { $p.chars > 1 ?? $p.subst(/ '/'+ $ /, '') !! $p }

#| A path as the system itself names it, links followed, so two spellings
#| of one directory compare equal (macOS keeps /var under /private/var).
#| One that is not there is only tidied.
my sub real-path(Str $p --> Str) {
    my $t = tidy-path($p);
    $t.IO.e ?? $t.IO.resolve.Str !! $t;
}

#| Does a place, as a store lists it, cover this one?  A directory listed
#| with a closing slash covers every repository under it; one listed
#| without is that repository alone.
my sub covers($listed, Str $here --> Bool) {
    return real-path($listed) eq $here unless $listed.ends-with('/');
    ($here ~ '/').starts-with(real-path($listed) ~ '/');
}

class KnowledgeStore is export {
    has Str $.name = '';
    has Str $.path = '';     # the directory its owner keeps it in
    has @.places;            # the places that may draw on it
    has $.providers;         # where its knowledge may go; undefined when it does not say

    #| A store as it is written: by policy, or by a caller.
    method from(%written --> KnowledgeStore) {
        self.new(
            name   => (%written<name> // '').Str,
            path   => (%written<path> // '').Str,
            places => @(%written<places> // []),
            |((%written<providers>:exists) ?? (providers => @(%written<providers> // []).List) !! ()),
        );
    }

    #| As it is written, for a caller that reads a store by key.
    method as-written(--> Hash) {
        %(
            name   => $!name,
            path   => $!path,
            places => @!places.List,
            |(self.says-where-knowledge-may-go ?? (providers => $!providers) !! ()),
        );
    }

    method says-where-knowledge-may-go(--> Bool) { $!providers.defined }

    #| Is this place the store itself?  Its lessons are its own there,
    #| not drawn from a store.
    method is-kept-in(Str $place --> Bool) { $!path eq tidy-path($place) }

    #| May work in this place draw on the store?  Only where its owner
    #| listed the place: by its own path, or under a directory listed
    #| with a closing slash.  The store itself is a place that may.
    method serves(Str $place --> Bool) {
        return False if $place eq '';
        my $here = real-path($place);
        return True if $here eq real-path($!path);
        so @!places.first(-> $listed { covers($listed, $here) });
    }

    #| Its lessons, each saying it is the store's.
    method lessons(--> List) { LessonFolder.new(place => $!path, owner => $!name).all }

    #| Its lessons whose ids are not among those already had.  Each one
    #| taken is had from then on, so of two lessons with one id the
    #| nearer stands.
    method lessons-not-among(%have --> List) {
        my @new;
        for self.lessons -> %lesson {
            next if %have{(%lesson<id> // '').Str}++;
            @new.push(%lesson);
        }
        @new.List;
    }

    #| Who may be told its lessons, in words: the runs of the places it
    #| lists, and the providers they may be sent to where it names any.
    method who-may-be-told(--> Str) {
        my $places = @!places
            .map({ .ends-with('/') ?? phrase('learning.any-repository-under', directory => $_) !! place-name($_) })
            .join(', ') || phrase('learning.no-place-yet');
        my $sent-to = self.says-where-knowledge-may-go ?? and-sent-only-to(@($!providers)) !! '';
        phrase('learning.told-to-runs-in-the-places-listed', :$places) ~ $sent-to;
    }
}

#| Why a knowledge store as policy names it cannot be drawn on, or '' when
#| it can: its name, a name given twice (%seen counts the names read so
#| far), or a path that is not absolute.
my sub store-problem(Str $name, Str $path, %seen --> Str) {
    return phrase('learning.not-a-name-for-a-knowledge-store', :$name)
        if $name !~~ / ^ <[a..z0..9]> <[a..z0..9-]> ** 0..47 $ /;
    return phrase('learning.the-knowledge-store-is-named-twice', :$name) if %seen{$name}++;
    return phrase('learning.the-knowledge-store-needs-its-path', :$name) unless $path.starts-with('/');
    '';
}

#| One store as policy wrote it, checked.  One that is not whole is left
#| out, and why is said among the problems.
my sub store-policy-wrote(%written, %seen, @problems) {
    my $name = (%written<name> // '').Str;
    my $path = (%written<path> // '').Str;
    my $why = store-problem($name, $path, %seen);
    if $why {
        @problems.push($why);
        return Nil;
    }
    KnowledgeStore.new(
        :$name,
        path   => tidy-path($path),
        places => @(%written<places> // []).map(*.Str).grep(*.starts-with('/')),
        |((%written<providers>:exists) ?? (providers => @(%written<providers> // []).map(*.Str).List) !! ()),
    );
}

#| The knowledge stores policy names, each checked: a name, the directory
#| its owner keeps it in, and the places that may draw on it.
#| Returns (stores, problems).
sub stores-policy-names(%policy --> List) is export {
    my (@stores, @problems, %seen);
    for @(%policy<knowledge> // []).grep(Associative) -> %written {
        my $store = store-policy-wrote(%written, %seen, @problems) // next;
        @stores.push($store);
    }
    (@stores.List, @problems.List);
}

#| The stores a place may draw on, under this policy.
sub stores-serving(%policy, Str $place --> List) is export {
    stores-policy-names(%policy)[0].grep({ .serves($place) }).List;
}

#| The providers knowledge may go to when it is drawn from these stores:
#| the ones every store that names any allows, or Nil when none of them
#| names any.  A run's package carries the answer (context.providers),
#| and the work is placed only on a harness that reaches no other.
sub providers-every-store-allows(@stores) is export {
    my @limited = @stores.grep({ .says-where-knowledge-may-go });
    return Nil unless @limited;
    my @allowed = @(@limited[0].providers);
    for @limited.skip(1) -> $store { @allowed = @allowed.grep({ $_ ∈ @($store.providers) }) }
    @allowed.unique.sort.List;
}

# The same, with a store as it is written: what callers have always said.

sub knowledge-stores(%policy --> List) is export {
    my ($stores, $problems) = stores-policy-names(%policy);
    ($stores.map(*.as-written).List, $problems);
}

sub store-serves(%store, Str $place --> Bool) is export { KnowledgeStore.from(%store).serves($place) }

sub stores-providers(@stores) is export {
    providers-every-store-allows(@stores.map({ KnowledgeStore.from($_) }).List);
}

sub stores-for(%policy, Str $place --> List) is export { stores-serving(%policy, $place).map(*.as-written).List }

#| Every lesson work in a place may be told: the repository's, then
#| those of each store that names it.  One id, one lesson: where a store
#| holds an id the repository has too, the nearer one stands.
sub lessons-in-reach(Str $place, %policy --> List) is export {
    my @lessons = lessons($place);
    my %have = @lessons.map({ (.<id> // '').Str => True });
    for stores-serving(%policy, $place) -> $store {
        next if $store.is-kept-in($place);
        @lessons.append($store.lessons-not-among(%have));
    }
    @lessons.List;
}

#| Who may be told a lesson, in words: the runs of its repository, or of
#| the places its store lists.
sub lesson-access(%l, %policy --> Str) is export {
    my $lesson = Lesson.new(as-read => %l);
    return phrase('learning.told-to-runs-in-its-repository', repository => place-name((%l<place> // '').Str))
        unless $lesson.is-of-a-store;
    my $store = stores-policy-names(%policy)[0].first({ .name eq $lesson.store });
    return phrase('learning.told-to-no-run') without $store;
    $store.who-may-be-told;
}
