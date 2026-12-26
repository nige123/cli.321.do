# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Learn::Proposals;

#| A lesson on trial: proposed from an outcome or from what a person said
#| to a run, compared with the work before it, and judged.

use Do321::Learn;
use Do321::Learn::Files;
use Do321::Learn::Measures;
use Do321::Learn::Outcomes;
use Do321::Learn::Words;
use Do321::Operations::Address;
use Do321::Settings;
use Do321::Words;

#| A lesson against the work it could have helped: the runs in its place
#| that were given it, and comparable runs there that were not (the same
#| agent).  Two sums and whether there is enough of each to say anything.
sub compare-lesson(%l, @work --> Hash) is export {
    my %s = %l<scope> ~~ Associative ?? %l<scope>.Hash !! {};
    # a store's lesson is tried wherever the store is drawn on
    my @here = (%l<owner> // '') ne ''
        ?? @work.grep({ .place ne '' })
        !! @work.grep({ .place ne '' && .place eq (%l<place> // '') });
    # a run that went wrong for a reason that is not the agent's is no
    # evidence about what the agent was taught
    @here = @here.grep({ !(.cause (elem) NOT-THE-AGENT) });
    my @with = @here.grep({ (%l<id> // '') (elem) .lessons });
    my @pool = @here.grep({ !((%l<id> // '') (elem) .lessons) });
    @pool = @pool.grep({ .who eq %s<agent> || .agent eq %s<agent> }) if (%s<agent> // '') ne '';
    # with no agent in its scope, compare within the agents it ran with
    if (%s<agent> // '') eq '' and @with {
        my %who = @with.map({ .agent => True });
        @pool = @pool.grep({ %who{.agent} });
    }
    %(
        with    => sums(@with),
        without => sums(@pool),
        enough  => (@with.elems >= MIN-SAMPLE && @pool.elems >= MIN-SAMPLE),
    );
}

#| A lesson's runs, counted apart: those it was for, those told it, and
#| those of the told that someone judged and accepted.  A run it was for
#| and past the cap was not told it; a run told it is not a run that
#| went by it, which nothing here can show.  So the runs alone never
#| demonstrate that it helps: a paired comparison does (`321 bench
#| compare`), and until one has, the benefit is said to be undemonstrated.
sub lesson-counts(%l, IO::Path $home, @work --> Hash) is export {
    my $id = (%l<id> // '').Str;
    my @told = @work.grep({ $id (elem) .lessons });
    my %was-told = @told.map({ .id => True });
    my @for-it-and-not-told = runs-applied($home).values.grep({
        $id (elem) @(.<eligible> // []) and not %was-told{(.<runId> // '').Str}
    });
    my %sum = sums(@told);
    %(
        eligible => @told.elems + @for-it-and-not-told.elems,
        told     => @told.elems,
        judged   => %sum<accepted> + %sum<rejected> + %sum<corrected>,
        accepted => %sum<accepted>,
        benefit  => 'not-demonstrated',
    );
}

#| Who decided a lesson's state when the runs did, not a person.
constant EVIDENCE is export = 'evidence';

#| A person's correction is the cheapest lesson there is: their own words,
#| said of a run they judged.  An outcome of corrected or rejected that
#| carries words becomes ONE lesson on trial in the place the run worked
#| in, scoped to the run's agent and to no harness and no model, so it
#| reaches that agent's next runs there whatever they run on.  Its
#| provenance names the run, the outcome, who said it and what the run ran
#| on.  No model is asked: the words are the person's, as written.  The
#| same run never proposes a second lesson, however often its outcome is
#| said again; an outcome with no words proposes nothing, since there is
#| nothing to learn from it.  Words that cannot be kept come back as
#| `refused`, with why, and nothing is written.
sub propose-from-outcome(IO::Path $home, Str $place, %o --> Hash) is export {
    return %() if $place eq '';
    return %( skipped => phrase('learning.its-own-word-teaches-nothing') ) if self-judged(%o);
    return %( skipped => phrase('learning.only-a-persons-words-teach') ) unless said-by-a-person(%o);
    return %() unless (%o<outcome> // '') eq 'corrected' | 'rejected';
    my $text = (%o<note> // '').Str.trim.subst(/\s+/, ' ', :g);
    return %() if $text eq '';
    # what went wrong with the request, the harness, the model or the
    # authority is not something the agent should be taught
    return %( skipped => phrase('learning.the-cause-was-not-the-agent', cause => %o<cause>) )
        if (%o<cause> // '') (elem) NOT-THE-AGENT;
    my $run = (%o<runId> // '').Str;
    return %() if $run eq '';
    my $existing = lessons($place).first({ ((.<provenance> // {})<fromOutcome> // '') eq $run });
    return %( |$existing, existing => True ) with $existing;
    my ($scope, $prov) = outcome-basis($home, %o);
    return %() unless $scope;
    my %provenance = |$prov.Hash, from => 'outcome', fromOutcome => $run;
    my %l = (try add-lesson($place, $text.substr(0, LESSON-TEXT-MAX), $scope.Hash, %provenance)) // %();
    $! ?? %( refused => $!.message, text => $text ) !! %l;
}

#| Was this said by a person?  What an agent or a check said of a run is
#| its own observation: it is kept as said, and it is never written down
#| as a lesson, which is a person's words.
my sub said-by-a-person(%o --> Bool) {
    return True unless %o<judge> ~~ Associative;
    my $kind = (%o<judge><kind> // '').Str;
    $kind eq '' or $kind eq 'person';
}

#| Where a run worked, as its receipt says: the operation of the step it
#| acted on, or else the files it changed (the directories they are in,
#| past MOST-FILES-A-LESSON-NAMES).  A lesson made of what a person said
#| of the run is for work there: "make this button red" is about this
#| button.  Only a person makes it for more (`321 lessons scope`).
#| Where the receipt says neither, nothing narrower is known.
my sub where-the-run-worked($doc --> Hash) {
    return %() without $doc;
    my $operation = operation-of-a-step((($doc<dossier> // {})<step> // '').Str);
    return %( :$operation ) if $operation ne '';
    my @files = @(($doc<evidence> // {})<filesChanged> // []).map(*.Str).unique.sort;
    return %() unless @files;
    return %( paths => [ |@files ] ) if @files.elems <= MOST-FILES-A-LESSON-NAMES;
    my @directories = @files.map({ .contains('/') ?? .IO.dirname !! $_ }).unique.sort;
    %( paths => [ |@directories.head(MOST-FILES-A-LESSON-NAMES) ] );
}

#| Whose run it was, where it worked and what it ran on, for a lesson
#| learnt from what was said of it: the scope (the agent, and where the
#| run worked) and the provenance.  Nil when the run names no agent.
my sub outcome-basis(IO::Path $home, %o) {
    my $run = (%o<runId> // '').Str;
    my $doc = read-doc($home.add('runs').add($run).add('receipt.json'));
    my %ap = (runs-applied($home){$run} // {}).Hash;
    my $agent = ($doc ?? (($doc<agent> // {})<id> // '') !! (%ap<agent> // '')).Str;
    return Nil if $agent eq '';
    my %scope =
        agent => ($agent.contains('/') ?? $agent.split('/').tail !! $agent),
        |where-the-run-worked($doc);
    my %plan = $doc && $doc<plan> ~~ Associative ?? $doc<plan>.Hash !! {};
    my %prov =
        runId        => $run,
        outcome      => (%o<outcome> // '').Str,
        by           => (%o<by> // '').Str,
        agent        => $agent,
        agentVersion => ($doc ?? (($doc<agent> // {})<version> // '') !! '').Str,
        harness      => ($doc ?? (($doc<harness> // {})<adapter> // '') !! (%ap<harness> // '')).Str,
        model        => (%plan<modelName> // %plan<model> // '').Str;
    (%scope, %prov);
}

#| A steer is a person driving the work by hand: what they had to tell it
#| while it ran is what it should have known.  Each steer an outcome
#| carries becomes ONE lesson on trial for the run's agent in the place
#| the run worked in, on any harness or model, in the person's own words,
#| whatever the verdict: an accepted run that needed steering still needed
#| it.  The same words already on trial or kept there for that agent are
#| that lesson, not a second one (a person repeating themselves is the
#| lesson most worth keeping, and the evidence decides it); a run never
#| proposes a steer twice.  No model is asked.  Returns one entry per
#| steer, in order; one whose words cannot be kept is `refused`, with why.
sub propose-from-steers(IO::Path $home, Str $place, %o --> List) is export {
    return () if $place eq '';
    # steers are a person's words; an outcome the agent gave itself carries none
    return () if self-judged(%o);
    return () unless said-by-a-person(%o);
    my @steers = @(%o<steers> // []).map(*.Str.trim.subst(/\s+/, ' ', :g)).grep(* ne '');
    return () unless @steers;
    my $run = (%o<runId> // '').Str;
    return () if $run eq '';
    my ($scope, $prov) = outcome-basis($home, %o);
    return () unless $scope;
    my @out;
    for @steers.kv -> $i, $text {
        @out.push(lesson-from-steer($place, $text, "$run#$i", $scope, $prov));
    }
    @out.List;
}

#| One steer as a lesson for the run's agent: the lesson already made from
#| this very steer, or one on trial or kept with the same words, or else a
#| new one; `refused`, with why, when its words cannot be kept.  The
#| lessons are read afresh for each steer, so the same words twice in one
#| run make one lesson.
my sub lesson-from-steer(Str $place, Str $text, Str $steer, $scope, $prov --> Hash) {
    my $words = $text.substr(0, LESSON-TEXT-MAX);
    my @mine = lessons($place).grep({ ((.<scope> // {})<agent> // '') eq ($scope<agent> // "") });
    my $had = @mine.first({ ((.<provenance> // {})<fromSteer> // '') eq $steer })
        // @mine.first({ says-the-same($_, $words) });
    return %( |reaching-here-too($had, $scope, $prov), existing => True ) with $had;
    my %provenance = |$prov.Hash, from => 'steer', fromSteer => $steer;
    my %l = (try add-lesson($place, $words, $scope.Hash, %provenance)) // %();
    $! ?? %( refused => $!.message, text => $words ) !! %l;
}

#| A lesson a person gave before, now that they have given it again of
#| work on other files: it is for those files too, and says who made it
#| so.  Their saying it twice is theirs; nothing else widens a lesson.
my sub reaching-here-too(%had, $scope, $prov --> Hash) {
    my @known = @((%had<scope> // {})<paths> // []);
    my %is-known = @known.map({ $_ => True });
    my @more = @($scope<paths> // []).grep({ not %is-known{$_} });
    return %had unless @known and @more;
    my %wider = |%had<scope>, paths => [ |@known, |@more ];
    rescope-lesson(%had, %wider, by => ($prov<by> // '').Str);
}

#| Is this a lesson on trial or kept that says these words, case and
#| punctuation aside?
my sub says-the-same(%l, Str $words) {
    (%l<state> // '') eq 'trial' | 'kept' && same-words((%l<text> // '').Str) eq same-words($words);
}

#| Words as compared for sameness: case folded, and nothing but letters,
#| digits and spaces.
my sub same-words(Str $t) { $t.fc.subst(/<-[\w\s]>/, '', :g).trim }

#| Did a person decide this lesson?  Any change of state not made by
#| the evidence is a person's, and the evidence never overrules it.
sub person-decided(%l --> Bool) is export {
    so @(%l<history> // []).first({ $_ ~~ Associative && ($_<by> // '') ne EVIDENCE });
}

#| What the runs say of a lesson: supported, contradicted, or not enough
#| to say.  Judged runs are those a person or a work system gave an
#| outcome; a finished run nobody judged is not evidence either way.
#|   contradicted: MIN-SAMPLE judged runs with it, and none accepted, or
#|                 accepted less often than MIN-SAMPLE judged comparable
#|                 runs without it.
#|   supported:    MIN-SAMPLE accepted runs with it, and accepted at
#|                 least as often as MIN-SAMPLE judged comparable runs
#|                 without it.  One success, or a few with nothing to
#|                 compare them to, is not support.
sub judge-lesson(%l, @work --> Hash) is export {
    my %c = compare-lesson(%l, @work);
    my sub judged(%x) { %x<accepted> + %x<rejected> + %x<corrected> }
    my ($wj, $oj) = judged(%c<with>), judged(%c<without>);
    my %f =
        with-judged      => $wj,
        with-accepted    => %c<with><accepted>,
        without-judged   => $oj,
        without-accepted => %c<without><accepted>;
    my sub rate($a, $n) { $n ?? $a / $n !! 0 }
    my $wr = rate(%c<with><accepted>, $wj);
    my $or = rate(%c<without><accepted>, $oj);
    my sub pct($r) { ($r * 100).round ~ '%' }
    my sub the-verdict(Str $verdict, Str $why) { %( :$verdict, figures => %f, :$why ) }
    my $rates = phrase('learning.accepted-with-it-against-without',
        with-rate => pct($wr), with-runs => $wj,
        without-rate => pct($or), without-runs => $oj);
    return the-verdict('too-few', phrase('learning.too-few-judged-runs-with-it', judged => $wj, needed => MIN-SAMPLE))
        if $wj < MIN-SAMPLE;
    return the-verdict('contradicted', phrase('learning.none-with-it-was-accepted', judged => $wj))
        if %c<with><accepted> == 0;
    if $oj < MIN-SAMPLE {
        return the-verdict('no-baseline',
            phrase('learning.too-few-judged-runs-without-it', judged => $oj, needed => MIN-SAMPLE));
    }
    return the-verdict('contradicted', $rates) if $wr < $or;
    if %c<with><accepted> < MIN-SAMPLE {
        return the-verdict('too-few',
            phrase('learning.too-few-accepted-runs-with-it', accepted => %c<with><accepted>, needed => MIN-SAMPLE));
    }
    the-verdict('supported', $rates);
}

#| Let the runs move the lessons the runs may move: a place's lessons
#| that no person has decided, on trial or kept by the evidence.
#| Supported moves trial to kept; contradicted moves trial, or kept by
#| the evidence, to reverted, where it stays on record and is given to
#| no run.  A person's keep or revert stands, and only a person restores
#| a reverted lesson.  Returns what changed.
sub review-lessons(Str $place, @work --> List) is export {
    my @changed;
    for lessons($place).grep({ !person-decided($_) }) -> %l {
        my $state = (%l<state> // '').Str;
        next unless $state eq 'trial' | 'kept';
        my %j = judge-lesson(%l, @work);
        my $to = %j<verdict> eq 'contradicted'                     ?? 'reverted'
              !! (%j<verdict> eq 'supported' && $state eq 'trial') ?? 'kept'
              !! '';
        next if $to eq '';
        my %n = set-lesson-state(%l, $to, %j<why>, by => EVIDENCE, figures => %j<figures>);
        @changed.push(%( |%n, was => $state ));
    }
    @changed.List;
}
