unit module Do321::Careometer;

use Do321::Tracks;
use Do321::Sweep;

#| The Careometer: what an action on a step should take into account, and
#| no more.  It reads one place's tracks and trails, never another's, and
#| says for every trail it took why, and for every one it left out why.
#|
#|   CORE  what the step is for, on what track, and the project's IZ4.
#|         The IZ4 itself is told whole by the runtime on every run, so it
#|         is named here, never ranked, shortened or left out.
#|   DONE  trails earlier work left: the ones named for this action, then
#|         those on the steps this one waits for, then earlier trails on
#|         this step, then those they link to, then those that say the
#|         step's words.
#|   NOW   this step, and other actions in flight in this place.
#|   NEXT  steps that wait on this one, and what DONE left open.
#|
#| Where Sweep has made a digest of a track, the digest stands in for the
#| trails it covers that would come in only as linked or by words: one
#| record instead of many, each item naming its trails.  What is named,
#| waited on or on this step is always taken itself.  Trails newer than
#| the digest are taken one by one, as before.
#|
#| The first two kinds of DONE are mandatory: they are kept whatever the
#| budget, at least as a headline.  Everything else is ranked and kept
#| while it fits.  A trail another one supersedes is left out unless it
#| was named.  Tokens are an estimate, characters over four, and say so.
#|
#| Care is not authority: NEXT is there to be understood, not done.

constant TOKEN-BASIS is export = 'estimate: characters / 4';
constant DEFAULT-BUDGET is export = 1200;

#| What a reason is called, in the order a trail is wanted.
constant WHY = %(
    named     => 'named for this action',
    waits-on  => 'left by a step this one waits on',
    this-step => 'left earlier on this step',
    linked    => 'linked from a trail taken',
    words     => 'says words this step is about',
    digest    => 'the track\'s trails, consolidated by sweep',
);
constant MANDATORY = <named waits-on>;

sub tokens-of(Str $s --> Int) is export { ($s.chars / 4).ceiling }

#| A trail as the action reads it, at one level of detail.
sub trail-text(%t, Str $level --> Str) is export {
    my $basis = %t<by> && %t<by><kind> ne 'unstated' ?? "%t<by><kind>'s word" !! 'word unstated';
    my $s = "%t<headline>";
    if $level ne 'headline' {
        $s ~= ". %t<summary>" if %t<summary> ne '' && %t<summary> ne %t<headline>;
        $s ~= '. Found: ' ~ %t<findings>.map({ "$_<text> ($_<basis>)" }).join('; ') if %t<findings>;
        $s ~= '. Decided: ' ~ %t<decisions>.join('; ') if %t<decisions>;
        $s ~= '. Open: ' ~ %t<unresolved>.join('; ') if %t<unresolved>;
    }
    $s.subst(/\s+/, ' ', :g).trim ~ " [$basis]";
}

#| The horizon of one step.  @named are addresses or ids the caller wants
#| taken whatever else is chosen; one that names no trail here is said in
#| `problems`, never dropped in silence.
sub horizon(Str $place, Str $step-address, :@named = (), Int :$budget = DEFAULT-BUDGET --> Hash) is export {
    my $t0 = now;
    my %at = resolve($place, $step-address);
    return %( error => %at<error> ) if %at<error>;
    return %( error => "%at<address> is a %at<kind>; a horizon is a step's" ) unless %at<kind> eq 'step';
    my %track = %at<track>;
    my %step = %at<step>;
    my $name = %track<name>;
    my @all = all-trails($place);
    my %by-id = @all.map({ .<id> => $_ });
    # who supersedes or contradicts whom: written on the newer trail
    my (%superseded-by, %contradicted-by);
    for @all -> %o {
        for @(%o<links> // []) -> %l {
            %superseded-by{%l<to>}.push(%o<address>) if %l<rel> eq 'supersedes';
            %contradicted-by{%l<to>}.push(%o<address>) if %l<rel> eq 'contradicts';
        }
    }
    my @problems;
    my @cand;        # (trail or digest, why) in the order they are wanted
    my %seen;
    my %track-name = tracks($place).map({ .<id> => .<name> });
    my (%digest-of, %covered-by);   # a track's latest digest, and what it covers
    my sub digest-for(Str $tid) {
        my $tn = %track-name{$tid} // return Nil;
        %digest-of{$tn} //= do { my %d = latest-digest($place, $tn) // %(); %covered-by{$_} = %d for @(%d<covers> // []); %d };
        %digest-of{$tn} || Nil;
    }
    digest-for(%track<id>);
    my @in-digest;
    my sub want(%t, Str $why) {
        return if %seen{%t<id>}++;
        if $why eq 'linked' | 'words' && (my %d = digest-for(%t<track>) // %()) && %covered-by{%t<id>} {
            @in-digest.push(%( address => %t<address>, id => %t<id>, why => "in the digest {%covered-by{%t<id>}<address>}" ));
            @cand.push(%( digest => %d, why => 'digest' )) unless %seen{%d<id>}++;
            return;
        }
        @cand.push(%( trail => %t, :$why ));
    }
    for @named -> $n {
        my %r = resolve($place, ~$n, current => %( track => $name ));
        if %r<error> || %r<kind> ne 'trail' { @problems.push("$n: " ~ (%r<error> // "a %r<kind>, not a trail")); next }
        want(%r<trail>, 'named');
    }
    for @(%step<after> // []) -> $n {
        my @ts = trails($place, $name, $n.Int);
        @problems.push("{step-address($name, $n.Int)} is waited on and has left no trail yet") unless @ts;
        want($_, 'waits-on') for @ts.reverse;
    }
    want($_, 'this-step') for trails($place, $name, %step<n>.Int).reverse;
    # the track's own digest comes before what is only linked or found
    with %digest-of{$name} { @cand.push(%( digest => $_, why => 'digest' )) if $_ && !%seen{.<id>}++ }
    for @cand.grep(*<trail>).List -> %c {
        for @(%c<trail><links> // []) -> %l {
            next unless %l<rel> eq any(<informed_by depends_on derived_from confirms follows>);
            with %by-id{%l<to>} { want($_, 'linked') }
        }
    }
    want($_, 'words') for find-trails($place, %step<objective>, :limit(12)).grep({ .<step> != %step<n> || .<track> ne %track<id> });

    # superseded is left out unless named; the rest is ranked as wanted
    my (@done, @omitted);
    my $used = 0;
    for @cand -> %c {
        if %c<digest> {
            my %d = %c<digest>;
            my $level = 'summary';
            my $text = digest-text(%d, $level);
            if $used + tokens-of($text) > $budget {
                $level = 'headline';
                $text = digest-text(%d, $level);
                if $used + tokens-of($text) > $budget {
                    @omitted.push(%( address => %d<address>, id => %d<id>, why => "over the budget of $budget tokens; {WHY<digest>}" ));
                    next;
                }
            }
            $used += tokens-of($text);
            @done.push(%( address => %d<address>, id => %d<id>, why => 'digest', reason => WHY<digest>, :$level, :$text,
                          tokens => tokens-of($text), :!mandatory, covers => %d<coversCount> ));
            next;
        }
        my %t = %c<trail>;
        if %superseded-by{%t<id>} && %c<why> ne 'named' {
            @omitted.push(%( address => %t<address>, id => %t<id>, why => "superseded by {%superseded-by{%t<id>}.join(', ')}" ));
            next;
        }
        my $mandatory = %c<why> eq any(MANDATORY);
        my $level = 'summary';
        my $text = trail-text(%t, $level);
        if !$mandatory && $used + tokens-of($text) > $budget {
            $level = 'headline';
            $text = trail-text(%t, $level);
            if $used + tokens-of($text) > $budget {
                @omitted.push(%( address => %t<address>, id => %t<id>, why => "over the budget of $budget tokens; {WHY{%c<why>}}" ));
                next;
            }
        }
        elsif $mandatory && $used + tokens-of($text) > $budget {
            $level = 'headline';
            $text = trail-text(%t, $level);
        }
        $used += tokens-of($text);
        @done.push(%( address => %t<address>, id => %t<id>, why => %c<why>, reason => WHY{%c<why>}, :$level, :$text,
                      tokens => tokens-of($text), :$mandatory,
                      |(%contradicted-by{%t<id>} ?? (contradictedBy => %contradicted-by{%t<id>}.List) !! ()) ));
    }

    # NEXT: steps that wait on this one, and what DONE left open
    my @next;
    for steps($place, $name).grep({ (%step<n>.Int) ∈ @(.<after> // []).map(*.Int) }) -> %s {
        @next.push(%( address => %s<address>, text => "%s<objective> (waits on this step)", why => 'waits on this step' ));
    }
    @omitted.append(@in-digest);
    for @done.grep(*<why> ne 'digest') -> %d {
        my %t = %by-id{%d<id>};
        @next.push(%( address => %d<address>, text => "left open: $_", why => 'left open by a trail taken' )) for @(%t<unresolved> // []);
        @next.push(%( address => %d<address>, text => "said to come next: $_", why => 'named next by a trail taken' )) for @(%t<next> // []);
    }

    my %h = schema => 'horizon.v1', place => $place.IO.basename,
        core => %( track => %track<address>, title => %track<title> // '', step => %step<address>, objective => %step<objective>,
                   iz4 => %( file => ($place.IO.add('IZ4').e ?? 'IZ4' !! Nil), told => 'whole, by the runtime, on every run' ) ),
        done => @done, omitted => @omitted, next => @next,
        now => %( step => %step<address>, objective => %step<objective>, inFlight => in-flight($place, :not(%step<address>)) ),
        considered => @all.elems, tokens => $used + tokens-of(%step<objective>) + @next.map({ tokens-of(.<text>) }).sum,
        tokenBasis => TOKEN-BASIS, budget => $budget, problems => @problems,
        ms => ((now - $t0) * 1000).round;
    %h;
}

#| Actions compiled for a step here and not yet ended: other work in
#| flight in this place.  One left long ago is said to be so, not hidden.
sub in-flight(Str $place, Str :$not = '' --> List) is export {
    pending($place).grep({ .<step> ne $not }).map({
        %( step => .<step>, since => .<compiled>, packageId => .<packageId> )
    }).List;
}
