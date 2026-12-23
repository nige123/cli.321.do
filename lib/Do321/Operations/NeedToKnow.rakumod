# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::NeedToKnow;

use Do321::Operations;
use Do321::Operations::Sweep;
use Do321::Operations::NeedToKnow::Words;
use Do321::Settings;
use Do321::Words;

#| Need to know: what an action on a step should take into account, and
#| no more.  It reads one place's operations and reports, never another's, and
#| says for every report it took why, and for every one it left out why.
#|
#|   CORE  what the step is for, on what operation, and the project's IZ4.
#|         The IZ4 itself is told whole by the runtime on every run, so it
#|         is named here, never ranked, shortened or left out.
#|   DONE  reports earlier work left: the ones named for this action, then
#|         those on the steps this one waits for, then earlier reports on
#|         this step, then those they link to, then those that say the
#|         step's words.
#|   NOW   this step, and other actions in flight in this place.
#|   NEXT  steps that wait on this one, and what DONE left open.
#|
#| Where Sweep has made a digest of an operation, the digest stands in for the
#| reports it covers that would come in only as linked or by words: one
#| record instead of many, each item naming its reports.  What is named,
#| waited on or on this step is always taken itself.  Reports newer than
#| the digest are taken one by one, as before.
#|
#| The first two kinds of DONE are mandatory: they are kept whatever the
#| budget, at least as a headline.  Everything else is ranked and kept
#| while it fits.  A report another one supersedes is left out unless it
#| was named.  Tokens are an estimate, characters over four, and say so.
#|
#| Care is not authority: NEXT is there to be understood, not done.

constant TOKEN-BASIS is export = 'estimate: characters / 4';

#| What a reason is called, in the order a report is wanted.
constant WHY = %(
    named          => 'named for this action',
    waits-on       => 'left by a step this one waits on',
    this-step      => 'left earlier on this step',
    linked         => 'linked from a report taken',
    words          => 'says words this step is about',
    digest         => 'the operation\'s reports, consolidated by sweep',
    named-by       => 'named by a report taken',
    waited-routine => 'left by a step this one waits on: routine, with no decision, finding or question',
    upstream       => 'left further back along what this step waits on: what it decided, found or left open',
    superseding    => 'supersedes a report this step would be told: what stands in its place',
);
constant MANDATORY = <named waits-on>;

sub tokens-of(Str $s --> Int) is export { ($s.chars / 4).ceiling }

#| The reason a thing was taken, as the dossier line says it: short,
#| since it is on every line the action reads.
constant WHY-SHORT is export = %(
    named          => 'named',
    waits-on       => 'waited on',
    this-step      => 'this step',
    linked         => 'linked',
    words          => 'related',
    digest         => 'digest',
    named-by       => 'named by a report',
    waited-routine => 'waited on, routine',
    upstream       => 'further back',
    superseding    => 'supersedes one',
);

#| What one thing costs the action: its text and the line that carries it.
my sub cost(%c, Str $text --> Int) {
    my $addr = (%c<report> // %c<digest>)<address>.subst('local/operation/', '');
    tokens-of("- DONE $addr ({WHY-SHORT{%c<why>} // %c<why>}): $text");
}

#| Did a report decide, find or ask anything, or end other than done?
sub substantive(%t --> Bool) is export {
    so %t<decisions> || %t<findings> || %t<unresolved> || %t<suggestedLessons> || %t<digests>
       || (%t<status> // 'completed') ne any(<completed no_change>)
       || @(%t<links> // []).first({ .<rel> eq any(<contradicts supersedes>) });
}

#| A report as the action reads it, at one level of detail.
sub report-text(%t, Str $level --> Str) is export {
    my $basis = %t<by> && %t<by><kind> ne 'unstated'
        ?? phrase('operations.need-to-know.the-word-of', kind => %t<by><kind>)
        !! phrase('operations.need-to-know.word-unstated');
    # how it ended, when not done: a retry must know it is one
    my $st = (%t<status> // 'completed').Str;
    my $s = ($st eq any(<completed no_change>) ?? '' !! "($st) ") ~ "%t<headline>";
    if $level ne 'headline' {
        $s ~= ". %t<summary>" if %t<summary> ne '' and %t<summary> ne %t<headline>;
        # a finding with its basis, and where its evidence is, so it can be checked
        my $findings = @(%t<findings> // []).map({ finding-text($_) }).join('; ');
        $s ~= phrase('operations.need-to-know.and-what-it-found', :$findings) if %t<findings>;
        $s ~= phrase('operations.need-to-know.and-what-it-decided', decisions => %t<decisions>.join('; '))
            if %t<decisions>;
        $s ~= phrase('operations.need-to-know.and-what-it-left-open', questions => %t<unresolved>.join('; '))
            if %t<unresolved>;
    }
    # what it says of other reports, so a disagreement is told as one
    for @(%t<links> // []).grep({ .<rel> eq any(<contradicts supersedes>) }) -> %l {
        my $address = (%l<address> // %l<to>).subst('local/operation/', '');
        $s ~= %l<rel> eq 'contradicts'
            ?? phrase('operations.need-to-know.and-what-it-says-of-another.contradicts', :$address)
            !! phrase('operations.need-to-know.and-what-it-says-of-another.not-contradicts', :$address);
    }
    $s.subst(/\s+/, ' ', :g).trim ~ " [$basis]";
}

#| A finding with its basis, and where its evidence is, so it can be checked.
my sub finding-text($f --> Str) {
    "$f<text> ($f<basis>" ~ ($f<evidence> ?? ": {$f<evidence>.join(', ')}" !! '') ~ ')';
}

#| The links of a report that say one of these things of another.
my sub links-of(%report, *@rels --> List) {
    @(%report<links> // []).grep({ .<rel> eq any(@rels) }).List;
}

#| What an action on a step is wanted to know: reports and digests in the
#| order they are wanted, each with its reason.  This is the gathering
#| half of need to know; Fitting, below, keeps what the budget has room for.
my class Wanted {
    has Str $.place;
    has %.operation;
    has %.step;
    has @.all;                 # every report in this place
    has %.by-id;
    has %.by-address;
    has %.superseded-by;       # a report's id -> the addresses of the reports that supersede it
    has %.contradicted-by;
    has @.candidates;          # %( report or digest, why ), in the order they are wanted
    has @.problems;
    has @.in-digest;           # reports left to the digest that covers them
    has @!routine;             # routine reports of steps waited on: ranked after the digest
    has @!placed;              # the candidates again, with what supersedes each beside it
    has %!seen;
    has %!operation-name;      # an operation's id -> its name
    has %!digest-of;           # an operation's name -> its latest digest
    has %!covered-by;          # a report's id -> the digest that covers it

    submethod TWEAK() {
        @!all = all-reports($!place);
        %!by-id = @!all.map({ .<id> => $_ });
        %!by-address = @!all.map({ .<address> => $_ });
        self!note-who-answers-whom;
        %!operation-name = operations($!place).map({ .<id> => .<name> });
        self.digest-for(%!operation<id>);
    }

    #| Who supersedes or contradicts whom: it is written on the newer report.
    method !note-who-answers-whom() {
        for @!all -> %newer {
            %!superseded-by{.<to>}.push(%newer<address>)   for links-of(%newer, 'supersedes');
            %!contradicted-by{.<to>}.push(%newer<address>) for links-of(%newer, 'contradicts');
        }
    }

    #| Everything wanted, in the order it is wanted.
    method gather(@named) {
        self!take-named(@named);
        self!take-waited-on;
        self.want($_, 'this-step') for reports($!place, %!operation<name>, %!step<n>.Int).reverse;
        # what the reports taken so far name: a sweep's report names its digests
        self.want-digests-named-by(.<report>, .<why> eq any(MANDATORY)) for @!candidates.grep(*<report>).List;
        self!take-own-digest;
        self.want($_, 'waited-routine') for @!routine;
        self!take-upstream;
        self!take-linked;
        self!take-by-words;
        self!bring-in-what-supersedes;
    }

    #| An operation's latest digest, read once; Nil where it has none.
    method digest-for(Str $operation-id) {
        my $name = %!operation-name{$operation-id} // return Nil;
        %!digest-of{$name} //= self!read-digest($name);
        %!digest-of{$name} || Nil;
    }

    method !read-digest(Str $name --> Hash) {
        my %digest = latest-digest($!place, $name) // %();
        %!covered-by{$_} = %digest for @(%digest<covers> // []);
        %digest;
    }

    #| Want a report, for a reason.  The first reason given is the one kept.
    method want(%report, Str $why) {
        return if %!seen{%report<id>}++;
        my %digest = self!digest-standing-in-for(%report, $why);
        return self!leave-to-digest(%report, %digest) if %digest;
        @!candidates.push(%( report => %report, :$why ));
    }

    #| The digest that stands in for a report wanted only as linked, by its
    #| words or from further back: one record instead of many.  None for a
    #| report wanted for any other reason, or that no digest covers.
    method !digest-standing-in-for(%report, Str $why --> Hash) {
        return %() unless $why eq 'linked' | 'words' | 'upstream';
        my %digest = self.digest-for(%report<operation>) // %();
        %digest && %!covered-by{%report<id>} ?? %digest !! %();
    }

    method !leave-to-digest(%report, %digest) {
        @!in-digest.push(%(
            address => %report<address>,
            id      => %report<id>,
            why     => phrase('operations.need-to-know.left-to-the-digest',
                digest => %!covered-by{%report<id>}<address>),
        ));
        @!candidates.push(%( digest => %digest, why => 'digest' )) unless %!seen{%digest<id>}++;
    }

    #| Want a digest for itself: named, or named by a report taken.  One the
    #| action must have (named, or by a report it waits on) is mandatory.
    method want-digest(%digest, Str $why, Bool :$mandatory = False) {
        return self!want-digest-again(%digest, $why, :$mandatory) if %!seen{%digest<id>}++;
        @!candidates.push(%( digest => %digest, :$why, :$mandatory ));
    }

    #| Wanted again, now as mandatory: it becomes so.
    method !want-digest-again(%digest, Str $why, Bool :$mandatory) {
        with @!candidates.first({ .<digest> && .<digest><id> eq %digest<id> }) {
            .<mandatory> ||= $mandatory;
            .<why> = $why if $mandatory and .<why> eq 'digest';
        }
    }

    method want-digests-named-by(%report, Bool $mandatory) {
        self!want-digest-named-by(%report, $_, $mandatory) for @(%report<digests> // []);
    }

    #| One digest a report names, or the problem with the name.
    method !want-digest-named-by(%report, $address, Bool $mandatory) {
        my %found = resolve($!place, $address);
        return self.want-digest(%found<digest>, 'named-by', :$mandatory) if %found<kind> and %found<kind> eq 'digest';
        my $why = %found<error> // phrase('operations.need-to-know.the-report-names-no-digest.not-a-digest');
        @!problems.push(phrase('operations.need-to-know.the-report-names-no-digest',
            report => %report<address>, named => $address, :$why));
    }

    #| What the caller named: taken whatever else is chosen.  A name that is
    #| no report or digest here is a problem said, never dropped in silence.
    method !take-named(@named) {
        self!take-one-named($_) for @named;
    }

    #| One name: a digest, a report, or a problem said.
    method !take-one-named($n) {
        my %found = resolve($!place, ~$n, current => %( operation => %!operation<name> ));
        return self.want-digest(%found<digest>, 'named', :mandatory) if %found<kind> and %found<kind> eq 'digest';
        if %found<error> or %found<kind> ne 'report' {
            @!problems.push(what-was-named-is-neither($n, %found<error>, %found<kind>));
            return;
        }
        self.want(%found<report>, 'named');
    }

    #| What the steps this one waits on left.
    method !take-waited-on() {
        for @(%!step<after> // []) -> $n {
            my @left = reports($!place, %!operation<name>, $n.Int);
            my $step = step-address(%!operation<name>, $n.Int);
            @!problems.push(phrase('operations.need-to-know.waited-on-and-no-report-yet', :$step)) unless @left;
            self!take-left-by-waited-step($_.value, latest => $_.key == 0) for @left.reverse.pairs;
        }
    }

    #| Mandatory: what the step came to (its latest report), and every
    #| report of it that decided, found or asked something, or did not
    #| complete.  A routine report is ranked after the digest that covers it.
    method !take-left-by-waited-step(%report, Bool :$latest) {
        return self.want(%report, 'waits-on') if $latest or substantive(%report);
        @!routine.push(%report);
    }

    #| The operation's own digest comes before what is only linked or found.
    method !take-own-digest() {
        my $digest = %!digest-of{%!operation<name>} || return;
        @!candidates.push(%( digest => $digest, why => 'digest' )) unless %!seen{$digest<id>}++;
    }

    #| Further back along what the step waits on: what was decided, found or
    #| left open there may be the very thing this step has to settle.
    #| Optional, nearest first; the digest stands in for what it covers.
    method !take-upstream() {
        my @waited-on = @(%!step<after> // []).map(*.Int);
        my %met = @waited-on.map({ $_ => True });
        my %step-numbered = steps($!place, %!operation<name>).map({ .<n>.Int => $_ });
        my @to-visit = @waited-on;
        while @to-visit {
            my @before = @((%step-numbered{@to-visit.shift} // {})<after> // []).map(*.Int);
            my @further = @before.grep({ !%met{$_}++ && $_ != %!step<n>.Int });
            @to-visit.append(@further);
            self!take-what-mattered-on($_) for @further;
        }
    }

    method !take-what-mattered-on(Int $step-n) {
        self.want($_, 'upstream') for reports($!place, %!operation<name>, $step-n).reverse.grep({ substantive($_) });
    }

    #| What the reports taken so far were informed by, depend on, derive
    #| from, confirm or follow.
    method !take-linked() {
        for @!candidates.grep(*<report>).List -> %candidate {
            my @leads-back-to = links-of(%candidate<report>, <informed_by depends_on derived_from confirms follows>);
            self.want($_, 'linked') for @leads-back-to.map({ %!by-id{.<to>} }).grep(*.defined);
        }
    }

    #| Reports elsewhere that say the words this step is about.
    method !take-by-words() {
        my @found = find-reports($!place, %!step<objective>, :limit(12));
        self.want($_, 'words') for @found.grep({ .<step> != %!step<n> || .<operation> ne %!operation<id> });
    }

    #| A report superseded is told by what superseded it: that comes in at
    #| its place, as much a must as the report it replaces, and so on down
    #| a chain.
    method !bring-in-what-supersedes() {
        @!placed = ();
        self!place($_) for @!candidates;
        @!candidates = @!placed;
    }

    method !place(%candidate) {
        @!placed.push(%candidate);
        return unless %candidate<report>;
        return unless %!superseded-by{%candidate<report><id>};
        return if %candidate<why> eq 'named';
        my $must = %candidate<why> eq any(MANDATORY) || so %candidate<mandatory>;
        self!place-newer($_, $must) for @(%!superseded-by{%candidate<report><id>});
    }

    #| The report at an address that supersedes one just placed: made a
    #| must where it is already wanted, otherwise placed right after it.
    #| $must may be a junction (from `eq any(MANDATORY)`): Mu keeps it
    #| whole rather than calling this once for each of its values.
    method !place-newer($address, Mu $must) {
        my %newer = %!by-address{$address} // return;
        with @!candidates.first({ .<report> && .<report><id> eq %newer<id> }) { .<mandatory> ||= $must; return }
        return if %!seen{%newer<id>}++;
        self!place(%( report => %newer, why => 'superseding', mandatory => $must ));
    }
}

#| What is wanted, fitted to a budget: taken in the order it is wanted,
#| each as full as there is room for.  What an action must have is kept
#| whatever the budget, at least as a headline; everything else is kept
#| while it fits, and what is left out is said with the reason.
my class Fitting {
    has Wanted $.wanted;
    has Int $.budget;
    has @.done;
    has @.omitted;
    has Int $.used = 0;
    has %!taken;               # the ids of the reports wanted, each taken itself

    method fit-all() {
        %!taken = $!wanted.candidates.grep(*<report>).map({ .<report><id> => True });
        self!fit($_) for $!wanted.candidates;
    }

    method !fit(%candidate) {
        %candidate<digest> ?? self!fit-digest(%candidate) !! self!fit-report(%candidate);
    }

    method !over-budget(%candidate, Str $text --> Bool) { $!used + cost(%candidate, $text) > $!budget }

    method !leave-out(%thing, Str $why) {
        @!omitted.push(%( address => %thing<address>, id => %thing<id>, :$why ));
    }

    method !fit-digest(%c) {
        my %d = %c<digest>;
        my $mandatory = so %c<mandatory>;
        # the operation's own digest, when every report it covers is taken itself, adds nothing
        my $adds-nothing = %c<why> eq 'digest' && !@(%d<covers> // []).first({ !%!taken{$_} });
        return self!leave-out(%d, phrase('operations.need-to-know.every-report-it-covers-is-taken'))
            if not $mandatory and $adds-nothing;
        # whole when it fits: the digest is the entry point to everything before
        my ($level, $text) = self!fullest-that-fits(%c);
        if not $mandatory and self!over-budget(%c, $text) {
            return self!leave-out(%d,
                phrase('operations.need-to-know.over-the-budget', budget => $!budget, wanted-because => WHY{%c<why>}));
        }
        $!used += cost(%c, $text);
        @!done.push(%(
            address => %d<address>,
            id      => %d<id>,
            why     => %c<why>,
            reason  => WHY{%c<why>},
            :$level,
            :$text,
            tokens  => cost(%c, $text),
            :$mandatory,
            covers  => %d<coversCount>,
            kind    => 'digest',
        ));
    }

    #| A digest at the fullest level there is room for; its headline when
    #| there is room for none.
    method !fullest-that-fits(%c --> List) {
        for <full summary> -> $level {
            my $text = digest-text(%c<digest>, $level);
            return ($level, $text) unless self!over-budget(%c, $text);
        }
        ('headline', digest-text(%c<digest>, 'headline'));
    }

    method !fit-report(%c) {
        my %t = %c<report>;
        my @superseded-by = @($!wanted.superseded-by{%t<id>} // []);
        if @superseded-by and %c<why> ne 'named' {
            return self!leave-out(%t,
                phrase('operations.need-to-know.superseded-by-the-reports', addresses => @superseded-by.join(', ')));
        }
        my $mandatory = %c<why> eq any(MANDATORY) || so %c<mandatory>;
        # a routine report says what it is in its headline; so does one there is no room to say more of
        my $level = %c<why> eq 'waited-routine' ?? 'headline' !! 'summary';
        $level = 'headline' if self!over-budget(%c, report-text(%t, $level));
        my $text = report-text(%t, $level);
        if not $mandatory and self!over-budget(%c, $text) {
            return self!leave-out(%t,
                phrase('operations.need-to-know.over-the-budget', budget => $!budget, wanted-because => WHY{%c<why>}));
        }
        $!used += cost(%c, $text);
        my @contradicted-by = @($!wanted.contradicted-by{%t<id>} // []);
        @!done.push(%(
            address => %t<address>,
            id      => %t<id>,
            why     => %c<why>,
            reason  => WHY{%c<why>},
            :$level,
            :$text,
            tokens  => cost(%c, $text),
            :$mandatory,
            |(@contradicted-by ?? (contradictedBy => @contradicted-by.List) !! ()),
        ));
    }
}

#| NEXT: the steps that wait on this one, and what the reports taken left
#| open or said comes next.  It is there to be understood, not done.
my sub what-comes-next(Wanted $wanted, @done --> List) {
    my %step = $wanted.step;
    my @next;
    my @waiting = steps($wanted.place, $wanted.operation<name>).grep({ (%step<n>.Int) ∈ @(.<after> // []).map(*.Int) });
    for @waiting -> %s {
        @next.push(%(
            address => %s<address>,
            text    => phrase('operations.need-to-know.a-step-that-waits-on-this', objective => %s<objective>),
            why     => 'waits on this step',
        ));
    }
    for @done.grep({ !.<kind> }) -> %d {
        my %t = $wanted.by-id{%d<id>};
        @next.append(left-for-later(%d<address>, %t));
    }
    @next.List;
}

#| What one report taken left open, then what it said comes next.
my sub left-for-later($address, %t --> List) {
    my @later;
    for @(%t<unresolved> // []) {
        @later.push(%(
            address => $address,
            text    => ~$_,
            why     => phrase('operations.need-to-know.left-open-by-a-report-taken'),
            open    => True,
        ));
    }
    for @(%t<next> // []) {
        @later.push(%(
            address => $address,
            text    => phrase('operations.need-to-know.said-to-come-next', what => $_),
            why     => phrase('operations.need-to-know.named-next-by-a-report-taken'),
        ));
    }
    @later.List;
}

#| A dossier is a step's.  Asked for anything else, 321 says what it was given.
my sub not-a-step(%at --> Hash) {
    my ($address, $kind) = %at<address kind>;
    %( error => phrase('operations.need-to-know.a-dossier-is-a-steps', :$address, :$kind) );
}

#| The dossier of one step.  @named are addresses or ids the caller wants
#| taken whatever else is chosen; one that names no report here is said in
#| `problems`, never dropped in silence.
sub need-to-know(Str $place, Str $step-address, :@named = (), Int :$budget = DOSSIER-BUDGET --> Hash) is export {
    my $t0 = now;
    my %at = resolve($place, $step-address);
    return %( error => %at<error> ) if %at<error>;
    return not-a-step(%at) unless %at<kind> eq 'step';

    my $wanted = Wanted.new(:$place, operation => %at<operation>, step => %at<step>);
    $wanted.gather(@named);
    my $fitting = Fitting.new(:$wanted, :$budget);
    $fitting.fit-all;
    my @done = $fitting.done;
    my @next = what-comes-next($wanted, @done);
    my @omitted = |$fitting.omitted, |$wanted.in-digest;

    # what is mandatory may go past the budget; that is said, never silent
    my $mand = @done.grep(*<mandatory>).map(*<tokens>).sum;
    my @problems = $wanted.problems;
    @problems.push(phrase('operations.need-to-know.the-must-haves-are-over-the-budget', tokens => $mand, :$budget))
        if $mand > $budget;
    my %operation = $wanted.operation;
    my %step = $wanted.step;
    %(
        schema          => 'dossier.v1',
        place           => $place.IO.basename,
        core            => core-of($place, %operation, %step),
        done            => @done,
        omitted         => @omitted,
        next            => @next,
        now             => now-of($place, %step),
        considered     => $wanted.all.elems,
        tokens          => $fitting.used + tokens-of(%step<objective>) + @next.map({ tokens-of(.<text>) }).sum,
        tokenBasis      => TOKEN-BASIS,
        budget          => $budget,
        problems        => @problems,
        mandatoryTokens => $mand,
        |past-the-ceiling($mand, $budget),
        ms              => ((now - $t0) * 1000).round,
    );
}

#| CORE: what the step is for, on what operation, and the project's IZ4,
#| which the runtime tells whole and is only named here.
my sub core-of(Str $place, %operation, %step --> Hash) {
    %(
        operation => %operation<address>,
        title     => %operation<title> // '',
        step      => %step<address>,
        objective => %step<objective>,
        iz4       => %(
            file => ($place.IO.add('IZ4').e ?? 'IZ4' !! Nil),
            told => phrase('operations.need-to-know.whole-by-the-runtime-on-every-run'),
        ),
    );
}

#| NOW: this step, and the other actions in flight in this place.
my sub now-of(Str $place, %step --> Hash) {
    %(
        step      => %step<address>,
        objective => %step<objective>,
        inFlight  => in-flight($place, :not(%step<address>)),
    );
}

#| Past the ceiling, what the step must have is refused with the reason:
#| never a context the action cannot hold.
my sub past-the-ceiling($mand, $budget --> List) {
    return () unless $mand > $budget * DOSSIER-CEILING-FACTOR;
    (error => phrase('operations.need-to-know.more-than-an-action-can-hold',
        tokens => $mand, ceiling-factor => DOSSIER-CEILING-FACTOR, :$budget),);
}

#| Actions compiled for a step here and not yet ended: other work in
#| flight in this place.  One left long ago is said to be so, not hidden.
sub in-flight(Str $place, Str :$not = '' --> List) is export {
    pending($place).grep({ .<step> ne $not }).map({
        %( step => .<step>, since => .<compiled>, packageId => .<packageId> )
    }).List;
}
