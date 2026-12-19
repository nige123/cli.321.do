unit module Do321::CLI::Command::Value;

#| `321 value` and `321 outcome`: what runs came to, and what a person says of one.

use Do321::JSON;
use Do321::Protocol;
use Do321::Controller::Exercised;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Learn::Value;
use Do321::Learn::Proposals;
use Do321::Learn::Measures;
use Do321::Learn::Outcomes;
use Do321::Run::Curate;
use Do321::CLI::Env;
use Do321::CLI::Learnt;

#| What `321 value` was asked, read from its words: the period, whose
#| runs, the form, and a baseline's figures; the exit code where a word
#| was wrong.
my sub value-options(Env $env, Global $g, @args) {
    my ($days, $agent, $here, $minutes, $rate) = 30, '', False, Any, Any;
    my $json = $g.json-out;
    my @rest = @args;
    my $sub = @rest && @rest[0] eq 'baseline' ?? @rest.shift !! '';
    # a word it cannot read: said, with the help, and the usage exit
    my sub misused(Str $why) { usage-error($env, 'value', $why) }
    while @rest {
        my $word = @rest.shift;
        my sub num(Str $what) {
            my $v = (@rest.shift // '').Str;
            $v ~~ / ^ \d+ [ '.' \d+ ]? $ / && $v > 0 ?? $v.Numeric !! Nil;
        }
        given $word {
            when '--json'    { $json = True }
            when '--brief'   { $g.brief = True }
            when '--plain'   { }
            when '--days'    { $days = (num('days') // return misused('--days takes a number of days')).Int }
            when '--minutes' { $minutes = num('minutes') // return misused('--minutes takes a number') }
            when '--rate'    { $rate = num('rate') // return misused('--rate takes dollars an hour, as a number') }
            when '--agent'   { $agent = (@rest.shift // '').Str; return misused('say which agent') if $agent eq '' }
            when '--here'    { $here = True }
            default { return misused("it takes --days N, --agent NAME, --here, --json and --brief, not '$word'") }
        }
    }
    %( :$sub, :$days, :$agent, :$here, :$minutes, :$rate, :$json );
}

#| `321 value baseline`: a person's own estimate, which every savings figure rests on.
my sub set-the-baseline(Env $env, Global $g, IO::Path $home, $minutes, $rate, Bool $json --> Int) {
    my $w = $env.stdout;
    unless $minutes.defined && $rate.defined {
        return usage-error($env, 'value', 'a baseline is --minutes N (a person\'s time for one accepted run) '
            ~ 'and --rate DOLLARS (an hour of it)');
    }
    my %b = set-baseline($home, $minutes, $rate);
    if $json { $w.say(encode-json(%( schema => SCHEMA-VALUE, baseline => %b ))); return 0 }
    if $g.brief { $w.say(brief-line('baseline', $minutes, $rate)); return 0 }
    learn-say($env, [header('value baseline', 'set'), '',
        |row-lines('baseline:', "$minutes minutes of a person's time for each accepted run, at \$$rate an hour"),
        |row-lines('it is:', 'your own estimate; every savings figure says it rests on it'), '',
        next-text('see what the work has cost and saved', '321 value')]);
    return 0;
}

#| The runs of a period added up: what they cost, what came of them, how
#| they compare with the period before, and what was saved where that
#| can be estimated; said as records, as a document or as a screen.
my class ValueReport {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has Int $.days;
    has Str $.agent;         # '' for every agent
    has Bool $.here;
    has Str $.place;         # the repository of --here; '' without it
    has Bool $.json;
    has $!w;
    has @!work;              # the runs of this period
    has @!compared;          # this period against the one before, like with like
    has $!first-try;
    has $!taught;
    has %!total;
    has $!base;
    has %!sv;                # what was saved, or why that cannot be said
    has %!by-agent;
    has %!by-harness;
    has %!by-place;

    submethod TWEAK {
        $!w = $!env.stdout;
        # this period and the one before it, for comparing like with like
        my @both = read-work($!home, days => $!days * 2);
        @both = @both.grep({ .who eq $!agent || .agent eq $!agent }) if $!agent ne '';
        @both = @both.grep({ .place eq $!place }) if $!here;
        my $split = DateTime.now.earlier(:days($!days));
        @!work = @both.grep({ .started >= $split });
        @!compared = compare-periods(@!work, @both.grep({ .started < $split }));
        $!first-try = @!work.grep({ .finished && .attempts <= 1 }).elems;
        $!taught = @!work.grep({ .lessons.elems }).elems;
        %!total = sums(@!work);
        $!base = baseline($!home);
        %!sv = savings(%!total, $!base);
        %!by-agent = @!work.classify(*.who).map({ .key => sums(.value) });
        %!by-harness = @!work.grep({ .harness ne '' && .harness ne 'none' })
            .classify(*.harness).map({ .key => sums(.value) });
        # by place: a run nothing here places is in none, and is not guessed into one
        %!by-place = @!work.grep({ .place ne '' }).classify(*.place).map({ .key => sums(.value) });
    }

    method answer(--> Int) {
        return self.say-a-record-a-group if $!g.brief;
        return self.say-the-document if $!json;
        self.say-the-screen;
    }

    method say-a-record-a-group(--> Int) {
        # one record a group: kind, name, runs, finished, usd or '?', runs
        # reporting cost, tokens or '?', seconds, accepted, rejected,
        # corrected, unknown
        my sub rec(Str $kind, Str $name, %x) {
            my $usd = %x<priced-runs> ?? sprintf('%.4f', %x<usd>) !! %x<unpriced-runs> ?? '?' !! '0';
            my $tokens = %x<token-runs> ?? %x<tokens> !! '?';
            $!w.say(brief-line($kind, $name, %x<runs>, %x<finished>, $usd, %x<priced-runs>, $tokens,
                %x<seconds>.Int, %x<accepted>, %x<rejected>, %x<corrected>, %x<unknown>));
        }
        rec('all', '-', %!total);
        rec('agent', .key, .value) for %!by-agent.sort(*.key);
        rec('harness', .key, .value) for %!by-harness.sort(*.key);
        rec('place', .key, .value) for %!by-place.sort(*.key);
        my $net = %!sv<known> ?? sprintf('%.2f', %!sv<net>) !! '?';
        $!w.say(brief-line('savings', $net, (%!sv<known> ?? %!sv<assumption> !! %!sv<why>)));
        return 0;
    }

    method say-the-document(--> Int) {
        $!w.say(encode-json(%(
            schema           => SCHEMA-VALUE,
            days             => $!days,
            agent            => ($!agent || Nil),
            place            => ($!place || Nil),
            total            => sums-doc(%!total),
            byAgent          => %( %!by-agent.map({ .key => sums-doc(.value) }) ),
            byHarness        => %( %!by-harness.map({ .key => sums-doc(.value) }) ),
            byPlace          => %( %!by-place.map({ .key => sums-doc(.value) }) ),
            baseline         => ($!base ~~ Associative ?? $!base !! Nil),
            firstTry         => %(
                finished   => %!total<finished>,
                oneAttempt => $!first-try,
            ),
            runsGivenLessons => $!taught,
            compared         => [ @!compared.map({ self.comparison-doc($_) }) ],
            comparedWith     => "the $!days days before, like with like: the same agent, harness and kind of work, "
                ~ "{MIN-SAMPLE} runs or more on each side",
            savings          => self.savings-doc,
        )));
        return 0;
    }

    #| One comparison as the document gives it, its figures as plain numbers.
    method comparison-doc(%c --> Hash) {
        %(
            |%c,
            before => %c<before>.Num,
            now    => %c<now>.Num,
            change => (%c<change>.defined ?? %c<change>.Num !! Nil),
        );
    }

    #| What was saved, as the document gives it: the estimate and what it
    #| rests on, or why there is none.
    method savings-doc(--> Hash) {
        unless %!sv<known> {
            return %(
                estimate      => False,
                why           => %!sv<why>,
                minimumSample => MIN-SAMPLE,
            );
        }
        %(
            estimate              => True,
            acceptedRuns          => %!sv<accepted>,
            minutesOfAPersonsTime => %!sv<minutes>,
            worthUsd              => %!sv<worth>,
            spendUsd              => %!sv<spend>,
            spendIsAFloor         => %!sv<spend-is-floor>,
            netUsd                => %!sv<net>,
            assumption            => %!sv<assumption>,
            minimumSample         => MIN-SAMPLE,
        );
    }

    method say-the-screen(--> Int) {
        my $what = since-text($!days)
            ~ ($!agent ne '' ?? ", $!agent" !! '')
            ~ ($!here ?? ", in {place-name($!place)}" !! '');
        my @l = header('value', $what), '';
        unless @!work {
            @l.append: 'No runs with a receipt in that time.', '',
                next-text('ask an agent for something', '321 agents');
            learn-say($!env, @l);
            return 0;
        }
        @l.append: self.rows-on-the-totals;
        @l.append: self.rows-on-what-was-saved;
        @l.append: self.rows-against-the-period-before;
        @l.append: self.rows-by('by agent', %!by-agent);
        @l.append: self.rows-by('by harness', %!by-harness);
        @l.append: self.rows-by('by place', %!by-place);
        @l.push: '';
        @l.push: self.next-step;
        learn-say($!env, @l);
        0;
    }

    #| The one next step: a baseline to rest savings on first, then the
    #| outcomes still to say, then the whole calculation.
    method next-step(--> Str) {
        unless $!base.defined {
            return next-text('say what accepted work would have taken you, and savings can be estimated',
                '321 value baseline --minutes 30 --rate 60');
        }
        if %!total<unknown> {
            return next-text('say what came of a run, so it can be counted', '321 outcome <run> accepted');
        }
        next-text('the whole calculation, for a program', '321 value --json');
    }

    method rows-on-the-totals(--> Array) {
        my @l;
        @l.append: sum-rows(%!total);
        if %!total<finished> {
            @l.append: row-lines('first try:', "$!first-try of {%!total<finished>} finished runs needed one attempt");
        }
        my $lessons = $!taught
            ?? "{many-of($!taught, 'run')} were given lessons learnt where they worked"
            !! 'no run was given a lesson yet';
        @l.append: row-lines('lessons:', $lessons);
        @l;
    }

    method rows-on-what-was-saved(--> Array) {
        my @l;
        if %!sv<known> {
            @l.append: row-lines('saved:', "about {money(%!sv<net>)}, an estimate: {%!sv<accepted>} accepted runs "
                ~ "at your baseline is {duration(%!sv<minutes> * 60)} of a person's time, "
                ~ "worth {money(%!sv<worth>)}, less the {money(%!sv<spend>)} spent"
                ~ (%!sv<spend-is-floor> ?? ' (at least: some runs reported no cost)' !! ''));
            @l.append: row-lines('rests on:',
                %!sv<assumption> ~ '; only accepted work is counted, and everything spent is set against it');
        }
        else {
            @l.append: row-lines('savings:', "none estimated: {%!sv<why>}");
        }
        @l;
    }

    #| This period against the one before, like with like, only where both have enough.
    method rows-against-the-period-before(--> Array) {
        my @l;
        @l.append: '', "compared with the $!days days before";
        unless @!compared {
            @l.push: "  nothing comparable yet: that needs {MIN-SAMPLE} finished runs of one agent, "
                ~ "harness and kind of work in each period";
            return @l;
        }
        my $was = '';
        for @!compared.head(8) -> %c {
            @l.push: "  {%c<group>}" if %c<group> ne $was;
            $was = %c<group>;
            @l.push: self.line-of-a-comparison(%c);
        }
        @l.push: '  time and cost say nothing of whether the work was right; acceptance does';
        @l;
    }

    #| One measure, before and now: which way it moved, by how much, and
    #| whether that is better, where better can be said.
    method line-of-a-comparison(%c --> Str) {
        my sub fig($v) {
            return (($v * 100).round ~ '%') if %c<rate>;
            return money($v) if %c<measure> eq 'median cost';
            duration($v.Int);
        }
        my $same = %c<before> == %c<now>;
        my $arrow = $same ?? '=' !! %c<now> < %c<before> ?? '↓' !! '↑';
        # shorter and cheaper say nothing of whether the work was right:
        # only acceptance and stepping in are called better or worse
        my $good = $same || !%c<rate> ?? ''
            !! (%c<now> < %c<before>) == (%c<better> eq 'lower') ?? ', better' !! ', worse';
        my $by = !$same && !%c<rate> && %c<change>.defined ?? ' ' ~ (abs(%c<change>) * 100).round ~ '%' !! '';
        sprintf('    %-12s %s%s: %s over %d runs, now %s over %d%s',
            %c<measure>, $arrow, $by, fig(%c<before>), %c<runsBefore>, fig(%c<now>), %c<runsNow>, $good);
    }

    #| The runs by agent, harness or place, most runs first; nothing where
    #| there is only one to show.
    method rows-by(Str $title, %g --> Array) {
        my @l;
        # a place is shown by its directory's name, and by its whole path
        # when two places here share that name
        my %named = %!by-place.keys.classify({ place-name($_) });
        return @l unless %g.elems > 1 || ($title eq 'by place' && %g && !$!here);
        @l.append: '', $title;
        for %g.sort({ -.value<runs> }) -> $p {
            my $name = $title ne 'by place' ?? $p.key.substr(0, 14)
                !! %named{place-name($p.key)}.elems > 1 ?? $p.key
                !! place-name($p.key);
            @l.push: self.line-of-a-group($name, $p.value);
        }
        @l;
    }

    #| One group's line: its name, its runs, what they cost, how long they
    #| took, and what was said of them.
    method line-of-a-group($name, %x --> Str) {
        my $cost = (%x<priced-runs> ?? money(%x<usd>) !! %x<unpriced-runs> ?? 'cost unknown' !! 'no model')
            ~ (%x<priced-runs> && %x<unpriced-runs> ?? '+' !! '');
        my $said = %x<accepted> + %x<rejected> + %x<corrected>;
        my $outcomes = $said ?? "{%x<accepted>} accepted of $said said" !! 'outcomes not said';
        sprintf('  %-14s %-10s %-13s %-9s %s',
            $name, many-of(%x<runs>, 'run'), $cost, duration(%x<seconds>), $outcomes);
    }
}

#| `321 value`: what the work cost and, where it can be shown, what it
#| saved.  Spend is what a harness reported; a run that reported nothing
#| is unknown.  Savings are an estimate against a stated baseline, and
#| are withheld until there is enough accepted work to rest them on.
sub cmd-value(Env $env, Global $g, @args --> Int) is export {
    my $asked = value-options($env, $g, @args);
    return $asked if $asked ~~ Int;
    my %o = $asked;
    my $home = home-of($env);
    return set-the-baseline($env, $g, $home, %o<minutes>, %o<rate>, %o<json>) if %o<sub> eq 'baseline';
    my $here = %o<here>;
    # --here: the runs that worked in the repository this is typed in
    my $place = $here ?? place-here($g) !! '';
    return no-place($env, 'there are no runs here to add up', 'value --here') if $here && $place eq '';
    ValueReport.new(
        :$env,
        :$g,
        :$home,
        days  => %o<days>,
        agent => %o<agent>,
        :$here,
        :$place,
        json  => %o<json>,
    ).answer;
}

#| What `321 outcome` was told beyond the run and the verdict, read from
#| its words; the exit code where an option was wrong.
my sub outcome-options(Env $env, @a) {
    # what a person had to do while it ran: --steer WORDS (each one value,
    # as often as they steered), --steered N (steers whose words stay with
    # whoever reports them) and --answered N (questions they answered)
    my (@steers, $answered, $steered);
    # what a judge says beyond the verdict: what went wrong, what kind of
    # judge it is, which conditions held and which did not, the rework
    my $cause = '';
    my %judge =
        kind   => (%*ENV<DO_321_OUTCOME_JUDGE> // '').Str,
        met    => [],
        unmet  => [],
        rework => '';
    my @pos;
    my $i = 0;
    my sub value(Str $flag) {
        usage-error($env, 'outcome', "$flag takes {what-it-takes($flag)}, as one value") if $i + 1 >= @a;
        $i + 1 < @a ?? @a[$i + 1] !! Str;
    }
    my sub count(Str $flag) {
        return @a[$i + 1].Int if $i + 1 < @a && @a[$i + 1] ~~ /^ \d+ $/;
        usage-error($env, 'outcome', "$flag takes {what-it-takes($flag)}, a whole number");
        Int;
    }
    while $i < @a {
        given @a[$i] {
            when '--cause'    { $cause = value('--cause') // return EXIT-USAGE; $i += 2 }
            when '--judge'    { %judge<kind> = value('--judge') // return EXIT-USAGE; $i += 2 }
            when '--met'      { %judge<met>.push(value('--met') // return EXIT-USAGE); $i += 2 }
            when '--unmet'    { %judge<unmet>.push(value('--unmet') // return EXIT-USAGE); $i += 2 }
            when '--rework'   { %judge<rework> = value('--rework') // return EXIT-USAGE; $i += 2 }
            when '--steer'    { @steers.push(value('--steer') // return EXIT-USAGE); $i += 2 }
            when '--steered'  { $steered = count('--steered') // return EXIT-USAGE; $i += 2 }
            when '--answered' { $answered = count('--answered') // return EXIT-USAGE; $i += 2 }
            default { @pos.push($_); $i++ }
        }
    }
    %( :@steers, :$answered, :$steered, :$cause, :%judge, :@pos );
}

#| What an option of `321 outcome` takes, as its usage error says it.
my sub what-it-takes(Str $flag --> Str) {
    given $flag {
        when '--cause'    { CAUSES.join('|') }
        when '--judge'    { JUDGES.join('|') }
        when '--met'      { 'a condition that held' }
        when '--unmet'    { 'a condition that did not' }
        when '--rework'   { 'what is still to do' }
        when '--steer'    { 'what the person told the run' }
        when '--steered'  { 'how many times a person steered it' }
        when '--answered' { 'how many questions a person answered' }
    }
}

#| The one run here whose id is, or ends in, what was typed; the exit
#| code, said, where that is none or several.
my sub run-called(Env $env, IO::Path $home, Str $ref) {
    my $n = $ref.uc;
    my $runs = $home.add('runs');
    my @m = $runs.d
        ?? $runs.dir.grep(*.d).map(*.basename).grep({ $_ eq $n || (.ends-with($n) && $n.chars >= 3) })
        !! ();
    if @m != 1 {
        $env.stderr.say(@m
            ?? "321: {@m.elems} runs end in $ref; give more of the id"
            !! "321: no run here is called $ref");
        $env.stderr.say(next-text('see your runs and their ids', '321 status'));
        return EXIT-USAGE;
    }
    @m[0];
}

#| An outcome that has been recorded: what it teaches the repository the
#| run worked in, and the answer in the form asked for.
my class OutcomeSaid {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has Str $.run;           # the run's id
    has Str $.word;          # accepted, rejected or corrected
    has Str $.by;
    has %.o;                 # the outcome as it was recorded
    has Bool $.json;
    has $!issuer;
    has $!place;             # where the run worked; '' where it teaches nothing here
    has %!lesson;            # the lesson made of what was said
    has @!steered;
    has @!moved;             # lessons the evidence moved
    has @!refused;
    has $!skipped;
    has @!taught;            # the steers that became lessons

    submethod TWEAK {
        # A run built on this machine teaches the repository it worked in:
        # what was said may be a lesson there, every time a person had to
        # steer it by hand is one, and the outcome is evidence for what that
        # repository was taught.  A run a work system issued teaches nothing
        # here: its place's lessons are the work system's to keep.
        $!issuer = run-issuer-kind($!home, $!run);
        $!place = $!issuer eq ISSUER-LOCAL ?? ((runs-applied($!home){$!run} // {})<place> // '').Str !! '';
        %!lesson = (try propose-from-outcome($!home, $!place, %!o)) // %();
        @!steered = (try propose-from-steers($!home, $!place, %!o)) // ();
        @!moved = $!place ne '' ?? ((try review-lessons($!place, read-work($!home, :days(365)))) // ()) !! ();
        # a copy of the lesson: it is emptied below where it was refused,
        # and the row that says so must still say why
        @!refused = (%!lesson.clone, |@!steered).grep({ .<refused>:exists });
        $!skipped = (%!lesson<skipped> // '').Str;
        %!lesson = %() if (%!lesson<refused>:exists) || (%!lesson<skipped>:exists);
        @!taught = @!steered.grep({ !(.<refused>:exists) });
    }

    method answer(--> Int) {
        return self.say-the-document if $!json;
        return self.say-a-record if $!g.brief;
        self.say-the-screen;
    }

    method say-the-document(--> Int) {
        my %lesson =
            id    => %!lesson<id>,
            state => %!lesson<state>,
            new   => !%!lesson<existing>;
        my @steer-lessons = @!taught.map({ %(
            id    => .<id>,
            state => .<state>,
            new   => !.<existing>,
            text  => .<text>,
        ) });
        my @reviewed = @!moved.map({ moved-lesson-doc($_) });
        $!env.stdout.say(encode-json(%(
            |%!o,
            |(%!lesson ?? (lesson => %lesson) !! ()),
            |(@!taught ?? (steerLessons => [ @steer-lessons ]) !! ()),
            |(@!moved ?? (reviewed => [ @reviewed ]) !! ()),
        )));
        0;
    }

    method say-a-record(--> Int) {
        $!env.stdout.say(brief-line($!run, $!word, (%!lesson ?? %!lesson<id> !! '')));
        0;
    }

    method say-the-screen(--> Int) {
        my @l = header('outcome', "{$!run.substr(*-3)} $!word"), '';
        @l.append: self.rows-on-what-was-said;
        @l.append: self.rows-on-what-it-taught;
        @l.append: '', self.next-step;
        learn-say($!env, @l);
        0;
    }

    #| The run, what was said of it, where that is kept, and who judged it.
    method rows-on-what-was-said(--> List) {
        my $had = $!home.add('runs').add($!run).add('receipt.json').e;
        my $note = %!o<note> ne '' ?? ": {%!o<note>}" !! '';
        my $kept-by = self.why-no-lesson-is-made-here;
        my @l;
        @l.append: row-lines('run:', $!run);
        @l.append: row-lines('said:', "$!word, by $!by" ~ $note);
        @l.append: row-lines('receipt:', $had
            ?? 'unchanged; the outcome is kept beside it'
            !! 'none yet; the outcome is kept for when there is');
        @l.append: row-lines('lessons:', $kept-by) if $kept-by ne '';
        @l.append: row-lines('lessons:', "none made from what was said: $!skipped") if $!skipped ne '';
        @l.append: self.rows-on-the-judge;
        @l.List;
    }

    #| Why nothing was learnt here, where something was said that could
    #| have been; '' where there is nothing to explain.
    method why-no-lesson-is-made-here(--> Str) {
        my $words = %!o<note> ne '' && $!word ne 'accepted' || @(%!o<steers> // []);
        if $!issuer ne '' && $!issuer ne ISSUER-LOCAL {
            return 'none made here: the work system that issued this run keeps its place\'s lessons';
        }
        return '' if !$words || $!place ne '';
        return 'none made: nothing here says who issued this run or where it worked' if $!issuer eq '';
        'none made: the run worked in no repository, so there is nowhere to keep one';
    }

    #| What kind of judge said it, and the conditions it found not met.
    method rows-on-the-judge(--> List) {
        my $judge = %!o<judge> // {};
        return () unless $judge<kind>;
        my @unmet = @($judge<unmet> // []);
        row-lines('judge:', "{$judge<kind>}" ~ (@unmet ?? "; not met: {@unmet.join('; ')}" !! ''));
    }

    #| The lesson made of what was said, how often a person stepped in, the
    #| steers kept as lessons or not, and the lessons the evidence moved.
    method rows-on-what-it-taught(--> List) {
        my @l;
        @l.append: self.rows-on-the-lesson if %!lesson;
        if (%!o<answered>:exists) {
            @l.append: row-lines('stepped in:', "{many-of(steers-of(%!o), 'steer')} and "
                ~ "{many-of(%!o<answered>, 'answer')} from a person while it ran");
        }
        for @!taught {
            @l.append: row-lines('steer:', .<existing>
                ?? "already a lesson as {.<id>} ({.<state>}): {.<text>}"
                !! "{.<id>}, on trial, so it need not be said again: {.<text>}");
        }
        @l.append: row-lines('not kept:', "{.<refused>}: {.<text>}") for @!refused;
        @l.append: row-lines('evidence:', "{.<id>} {.<was>} -> {.<state>}: {.<history>[*-1]<why>}") for @!moved;
        @l.List;
    }

    #| The lesson made of what was said: learnt before, or new and on trial.
    method rows-on-the-lesson(--> List) {
        if %!lesson<existing> {
            return row-lines('lesson:', "already learnt from this run as {%!lesson<id>} ({%!lesson<state>})");
        }
        row-lines('lesson:', "{%!lesson<id>}, on trial in {place-name($!place)}: "
            ~ "{scope-text(%!lesson)} is given what you said as advice from its next run there, "
            ~ "on any model or harness");
    }

    #| See a new lesson, to stop it if it is wrong; else see what the work
    #| has come to.
    method next-step(--> Str) {
        return next-text('see what the work has come to', '321 value') unless %!lesson && !%!lesson<existing>;
        my $workspace = place-here($!g) eq $!place ?? '' !! "--workspace $!place ";
        next-text('see it, and stop it if it is wrong', '321 ' ~ $workspace ~ "lessons show {%!lesson<id>}");
    }
}

#| `321 outcome <run> accepted|rejected|corrected [why...]`: what a person
#| or the calling work system says came of a run.  Kept beside the
#| receipt, which is never changed.
sub cmd-outcome(Env $env, Global $g, @args --> Int) is export {
    my $home = home-of($env);
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $said = outcome-options($env, @a);
    return $said if $said ~~ Int;
    my @steers = @($said<steers>);
    my ($answered, $steered, $cause) = $said<answered steered cause>;
    my %judge = $said<judge>;
    @a = @($said<pos>);
    return usage-error($env, 'outcome', 'say which run and what came of it: accepted, rejected or corrected') if @a < 2;
    my ($ref, $word) = @a[0], @a[1];
    unless is-in($word, OUTCOMES) {
        return usage-error($env, 'outcome', "an outcome is accepted, rejected or corrected, not '$word'");
    }
    my $run = run-called($env, $home, $ref);
    return $run if $run ~~ Int;
    if $cause ne '' && !($cause (elem) CAUSES) {
        return usage-error($env, 'outcome', "a cause is one of {CAUSES.join(', ')}");
    }
    if %judge<kind> ne '' && !(%judge<kind> (elem) JUDGES) {
        return usage-error($env, 'outcome', "a judge is one of {JUDGES.join(', ')}");
    }
    my $by = (%*ENV<DO_321_OUTCOME_BY> // '').Str;
    # typed here, by the person this machine runs as: a person's judgement.
    # Said for someone else, the judge is what the caller says it is, or
    # not said; a name is never taken for a person
    if $by eq '' { $by = who-am-i(); %judge<kind> ||= 'person' }
    my %o = (try record-outcome($home, $run, $word,
        note => @a[2 .. *].join(' '), :$by, :@steers, :$answered, :$steered, :$cause, :%judge)) // %();
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    OutcomeSaid.new(:$env, :$g, :$home, :$run, :$word, :$by, :%o, :$json).answer;
}
