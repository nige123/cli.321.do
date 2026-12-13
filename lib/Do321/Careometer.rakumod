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
    named-by  => 'named by a trail taken',
    waited-routine => 'left by a step this one waits on: routine, with no decision, finding or question',
    upstream  => 'left further back along what this step waits on: what it decided, found or left open',
    superseding => 'supersedes a trail this step would be told: what stands in its place',
);
constant MANDATORY = <named waits-on>;
#| Mandatory understanding beyond this many times the budget is not
#| compiled at all: the action is refused with the reason, never handed a
#| context it cannot hold, and nothing mandatory is dropped in silence.
constant CEILING-FACTOR is export = 8;

sub tokens-of(Str $s --> Int) is export { ($s.chars / 4).ceiling }

#| The reason a thing was taken, as the handoff line says it: short,
#| since it is on every line the action reads.
constant WHY-SHORT is export = %(
    named => 'named', waits-on => 'waited on', this-step => 'this step', linked => 'linked', words => 'related',
    digest => 'digest', named-by => 'named by a trail', waited-routine => 'waited on, routine', upstream => 'further back', superseding => 'supersedes one',
);

#| What one thing costs the action: its text and the line that carries it.
my sub cost(%c, Str $text --> Int) {
    my $addr = (%c<trail> // %c<digest>)<address>.subst('local/track/', '');
    tokens-of("- DONE $addr ({WHY-SHORT{%c<why>} // %c<why>}): $text");
}

#| Did a trail decide, find or ask anything, or end other than done?
sub substantive(%t --> Bool) is export {
    so %t<decisions> || %t<findings> || %t<unresolved> || %t<suggestedLessons> || %t<digests>
       || (%t<status> // 'completed') ne any(<completed no_change>)
       || @(%t<links> // []).first({ .<rel> eq any(<contradicts supersedes>) });
}

#| A trail as the action reads it, at one level of detail.
sub trail-text(%t, Str $level --> Str) is export {
    my $basis = %t<by> && %t<by><kind> ne 'unstated' ?? "%t<by><kind>'s word" !! 'word unstated';
    # how it ended, when not done: a retry must know it is one
    my $st = (%t<status> // 'completed').Str;
    my $s = ($st eq any(<completed no_change>) ?? '' !! "($st) ") ~ "%t<headline>";
    if $level ne 'headline' {
        $s ~= ". %t<summary>" if %t<summary> ne '' && %t<summary> ne %t<headline>;
        # a finding with its basis, and where its evidence is, so it can be checked
        $s ~= '. Found: ' ~ %t<findings>.map({ "$_<text> ($_<basis>" ~ (.<evidence> ?? ": {.<evidence>.join(', ')}" !! '') ~ ')' }).join('; ') if %t<findings>;
        $s ~= '. Decided: ' ~ %t<decisions>.join('; ') if %t<decisions>;
        $s ~= '. Open: ' ~ %t<unresolved>.join('; ') if %t<unresolved>;
    }
    # what it says of other trails, so a disagreement is told as one
    for @(%t<links> // []).grep({ .<rel> eq any(<contradicts supersedes>) }) -> %l {
        $s ~= ". {%l<rel> eq 'contradicts' ?? 'Contradicts' !! 'Supersedes'} {(%l<address> // %l<to>).subst('local/track/', '')}";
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
    my @routine;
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
        if $why eq 'linked' | 'words' | 'upstream' && (my %d = digest-for(%t<track>) // %()) && %covered-by{%t<id>} {
            @in-digest.push(%( address => %t<address>, id => %t<id>, why => "in the digest {%covered-by{%t<id>}<address>}" ));
            @cand.push(%( digest => %d, why => 'digest' )) unless %seen{%d<id>}++;
            return;
        }
        @cand.push(%( trail => %t, :$why ));
    }
    # a digest wanted for itself: named, or named by a trail taken.  One
    # the action must have (named, or by a trail it waits on) is mandatory.
    my sub want-digest(%d, Str $why, Bool :$mandatory = False) {
        if %seen{%d<id>}++ {
            # wanted again, now as mandatory: it becomes so
            with @cand.first({ .<digest> && .<digest><id> eq %d<id> }) { .<mandatory> ||= $mandatory; .<why> = $why if $mandatory && .<why> eq 'digest' }
            return;
        }
        @cand.push(%( digest => %d, :$why, :$mandatory ));
    }
    my sub digests-of(%t, Bool $mandatory) {
        for @(%t<digests> // []) -> $a {
            my %r = resolve($place, $a);
            if %r<kind> && %r<kind> eq 'digest' { want-digest(%r<digest>, 'named-by', :$mandatory) }
            else { @problems.push("%t<address> names $a: " ~ (%r<error> // 'not a digest')) }
        }
    }
    for @named -> $n {
        my %r = resolve($place, ~$n, current => %( track => $name ));
        if %r<kind> && %r<kind> eq 'digest' { want-digest(%r<digest>, 'named', :mandatory); next }
        if %r<error> || %r<kind> ne 'trail' { @problems.push("$n: " ~ (%r<error> // "a %r<kind>, not a trail or a digest")); next }
        want(%r<trail>, 'named');
    }
    for @(%step<after> // []) -> $n {
        my @ts = trails($place, $name, $n.Int);
        @problems.push("{step-address($name, $n.Int)} is waited on and has left no trail yet") unless @ts;
        # mandatory: what the step came to (its latest), and every trail of
        # it that decided, found or asked something, or did not complete.
        # A routine trail is ranked after the digest that covers it.
        for @ts.reverse.kv -> $i, %t {
            if $i == 0 || substantive(%t) { want(%t, 'waits-on') } else { @routine.push(%t) }
        }
    }
    want($_, 'this-step') for trails($place, $name, %step<n>.Int).reverse;
    # what the trails taken so far name: a sweep's trail names its digests
    digests-of(.<trail>, .<why> eq any(MANDATORY)) for @cand.grep(*<trail>).List;
    # the track's own digest comes before what is only linked or found
    with %digest-of{$name} { @cand.push(%( digest => $_, why => 'digest' )) if $_ && !%seen{.<id>}++ }
    want($_, 'waited-routine') for @routine;
    # further back along what it waits on: what was decided, found or left
    # open there may be the very thing this step has to settle.  Optional,
    # nearest first; the digest stands in for what it covers.
    {
        my %met = @(%step<after> // []).map({ .Int => True });
        my @q = @(%step<after> // []).map(*.Int);
        my %of-n = steps($place, $name).map({ .<n>.Int => $_ });
        while @q {
            my $n = @q.shift;
            for @((%of-n{$n} // {})<after> // []).map(*.Int) -> $m {
                next if %met{$m}++ || $m == %step<n>.Int;
                @q.push($m);
                want($_, 'upstream') for trails($place, $name, $m).reverse.grep({ substantive($_) });
            }
        }
    }
    for @cand.grep(*<trail>).List -> %c {
        for @(%c<trail><links> // []) -> %l {
            next unless %l<rel> eq any(<informed_by depends_on derived_from confirms follows>);
            with %by-id{%l<to>} { want($_, 'linked') }
        }
    }
    want($_, 'words') for find-trails($place, %step<objective>, :limit(12)).grep({ .<step> != %step<n> || .<track> ne %track<id> });

    # a trail superseded is told by what superseded it: that comes in at its
    # place, as much a must as the trail it replaces, and so on down a chain
    {
        my %by-address = @all.map({ .<address> => $_ });
        my @out;
        my sub place(%c) {
            @out.push(%c);
            return unless %c<trail> && %superseded-by{%c<trail><id>} && %c<why> ne 'named';
            my $must = %c<why> eq any(MANDATORY) || so %c<mandatory>;
            for @(%superseded-by{%c<trail><id>}) -> $a {
                my %n = %by-address{$a} // next;
                with @cand.first({ .<trail> && .<trail><id> eq %n<id> }) { .<mandatory> ||= $must; next }
                next if %seen{%n<id>}++;
                place(%( trail => %n, why => 'superseding', mandatory => $must ));
            }
        }
        place($_) for @cand;
        @cand = @out;
    }

    # superseded is left out unless named; the rest is ranked as wanted
    my (@done, @omitted);
    my $used = 0;
    my %taken = @cand.grep(*<trail>).map({ .<trail><id> => True });
    for @cand -> %c {
        if %c<digest> {
            my %d = %c<digest>;
            my $mandatory = so %c<mandatory>;
            # the track's own digest, when every trail it covers is taken itself, adds nothing
            if !$mandatory && %c<why> eq 'digest' && !@(%d<covers> // []).first({ !%taken{$_} }) {
                @omitted.push(%( address => %d<address>, id => %d<id>, why => 'every trail it covers is taken itself' ));
                next;
            }
            # whole when it fits: the digest is the entry point to everything before
            my @levels = <full summary headline>;
            my ($level, $text);
            for @levels -> $l {
                ($level, $text) = $l, digest-text(%d, $l);
                last if $used + cost(%c, $text) <= $budget;
            }
            if !$mandatory && $used + cost(%c, $text) > $budget {
                @omitted.push(%( address => %d<address>, id => %d<id>, why => "over the budget of $budget tokens; " ~ WHY{%c<why>} ));
                next;
            }
            $used += cost(%c, $text);
            @done.push(%( address => %d<address>, id => %d<id>, why => %c<why>, reason => WHY{%c<why>}, :$level, :$text,
                          tokens => cost(%c, $text), :$mandatory, covers => %d<coversCount>, kind => 'digest' ));
            next;
        }
        my %t = %c<trail>;
        if %superseded-by{%t<id>} && %c<why> ne 'named' {
            @omitted.push(%( address => %t<address>, id => %t<id>, why => "superseded by {%superseded-by{%t<id>}.join(', ')}" ));
            next;
        }
        my $mandatory = %c<why> eq any(MANDATORY) || so %c<mandatory>;
        # a routine trail says what it is in its headline
        my $level = %c<why> eq 'waited-routine' ?? 'headline' !! 'summary';
        my $text = trail-text(%t, $level);
        if !$mandatory && $used + cost(%c, $text) > $budget {
            $level = 'headline';
            $text = trail-text(%t, $level);
            if $used + cost(%c, $text) > $budget {
                @omitted.push(%( address => %t<address>, id => %t<id>, why => "over the budget of $budget tokens; " ~ WHY{%c<why>} ));
                next;
            }
        }
        elsif $mandatory && $used + cost(%c, $text) > $budget {
            $level = 'headline';
            $text = trail-text(%t, $level);
        }
        $used += cost(%c, $text);
        @done.push(%( address => %t<address>, id => %t<id>, why => %c<why>, reason => WHY{%c<why>}, :$level, :$text,
                      tokens => cost(%c, $text), :$mandatory,
                      |(%contradicted-by{%t<id>} ?? (contradictedBy => %contradicted-by{%t<id>}.List) !! ()) ));
    }

    # NEXT: steps that wait on this one, and what DONE left open
    my @next;
    for steps($place, $name).grep({ (%step<n>.Int) ∈ @(.<after> // []).map(*.Int) }) -> %s {
        @next.push(%( address => %s<address>, text => "%s<objective> (waits on this step)", why => 'waits on this step' ));
    }
    @omitted.append(@in-digest);
    for @done.grep({ !.<kind> }) -> %d {
        my %t = %by-id{%d<id>};
        @next.push(%( address => %d<address>, text => ~$_, why => 'left open by a trail taken', open => True )) for @(%t<unresolved> // []);
        @next.push(%( address => %d<address>, text => "said to come next: $_", why => 'named next by a trail taken' )) for @(%t<next> // []);
    }

    # what is mandatory may go past the budget; that is said, never silent
    my $mand = @done.grep(*<mandatory>).map(*<tokens>).sum;
    @problems.push("what it must have is $mand tokens (an estimate), over the budget of $budget; each such item is at its shortest") if $mand > $budget;
    my %h = schema => 'horizon.v1', place => $place.IO.basename,
        core => %( track => %track<address>, title => %track<title> // '', step => %step<address>, objective => %step<objective>,
                   iz4 => %( file => ($place.IO.add('IZ4').e ?? 'IZ4' !! Nil), told => 'whole, by the runtime, on every run' ) ),
        done => @done, omitted => @omitted, next => @next,
        now => %( step => %step<address>, objective => %step<objective>, inFlight => in-flight($place, :not(%step<address>)) ),
        considered => @all.elems, tokens => $used + tokens-of(%step<objective>) + @next.map({ tokens-of(.<text>) }).sum,
        tokenBasis => TOKEN-BASIS, budget => $budget, problems => @problems, mandatoryTokens => $mand,
        |($mand > $budget * CEILING-FACTOR ?? (error => "what this step must have is $mand tokens (an estimate), past {CEILING-FACTOR} times the budget of $budget: name fewer trails, or sweep the tracks it waits on, and ask again") !! ()),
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
