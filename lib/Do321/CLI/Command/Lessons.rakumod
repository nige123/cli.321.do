unit module Do321::CLI::Command::Lessons;

#| `321 lessons`.

use Do321::JSON;
use Do321::CLI::Wire;
use Do321::Harness::Enforcement;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Learn::Value;
use Do321::Learn::Proposals;
use Do321::Learn::Measures;
use Do321::Run::Curate;
use Do321::Skill::Promote;
use Do321::CLI::Env;
use Do321::CLI::Learnt;

#| `321 lessons`, asked once: the place it is asked in, the policy that
#| says what that place may draw on, the words after the verb, the form
#| to answer in, and a method for each thing it can be asked.
my class LessonsCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has Str $.place;         # the repository this is asked in; '' in none
    has %.policy;
    has @.a;                 # the words after the verb
    has Bool $.json;
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        return self.answer-where-there-is-no-repository($sub) if $!place eq '';
        given $sub {
            when 'list'   { self.list-them }
            when 'review' { self.let-the-runs-move-them }
            when 'add'    { self.add-one }
            when 'show' | 'keep' | 'revert' | 'remove' { self.with-the-one-named($sub) }
        }
    }

    method answer-where-there-is-no-repository(Str $sub --> Int) {
        return no-place($!env, 'there is nowhere to keep a lesson', 'lessons') unless $sub eq 'list';
        if $!json { $!w.say(encode-json(%( place => Nil, lessons => [] ))); return 0 }
        return 0 if $!g.brief;
        learn-say($!env, [header('lessons', 'no repository here'), '',
            'A lesson is kept in the repository it was learnt in, as a file under .321/lessons, '
                ~ 'and is told to work there. This directory is in no repository.', '',
            next-text('see a repository\'s lessons', '321 --workspace <repo> lessons')]);
        return 0;
    }

    method in-repo(Str $file --> Str) { $file.subst($!place ~ '/', '').subst(($*HOME // '').Str, '~') }

    method fail-line(Str $m, Str $advice, Str $cmd --> Int) {
        $!env.stderr.say("321 lessons: $m");
        $!env.stderr.say(next-text($advice, $cmd));
        EXIT-USAGE;
    }

    #| The lesson of that id, or nothing, said.
    method need-lesson(Str $id) {
        my $l = lessons-in-reach($!place, %!policy).first({ (.<id> // '') eq $id });
        without $l {
            $!env.stderr.say("321: no lesson in {place-name($!place)}, "
                ~ "or in a knowledge store it may draw on, is called '$id'");
            $!env.stderr.say(next-text('see the ones there are', '321 lessons'));
        }
        $l;
    }

    #| What the runs with a lesson and without it show, in a line.
    method verdict(%c --> Str) {
        unless %c<enough> {
            return "applied to {many-of(%c<with><runs>, 'run')}; {MIN-SAMPLE} with it and {MIN-SAMPLE} comparable "
                ~ "without are needed before anything can be said";
        }
        my sub rate(%x) { %x<runs> ?? (100 * %x<finished> / %x<runs>).round ~ '% finished' !! '' }
        my sub cost(%x) { %x<median-usd>.defined ?? 'median ' ~ money(%x<median-usd>) !! 'cost unknown' }
        "with it: {%c<with><runs>} runs, {rate(%c<with>)}, {cost(%c<with>)}, "
            ~ "median {duration(%c<with><median-seconds> // 0)}. "
            ~ "Without: {%c<without><runs>} runs, {rate(%c<without>)}, {cost(%c<without>)}, "
            ~ "median {duration(%c<without><median-seconds> // 0)}."
    }

    method list-them(--> Int) {
        my @ls = lessons-in-reach($!place, %!policy);
        my @stores = stores-for(%!policy, $!place).grep({ .<path> ne $!place });
        my @work = read-work($!home, :days(365));
        return self.list-as-a-document(@ls, @stores, @work) if $!json;
        if $!g.brief {
            $!w.say(brief-line(.<id>, .<state>, .<place>, scope-text($_), .<text>, (.<owner> // ''))) for @ls;
            return 0;
        }
        self.list-on-the-screen(@ls, @stores, @work);
    }

    method list-as-a-document(@ls, @stores, @work --> Int) {
        $!w.say(encode-json(%(
            place   => $!place,
            lessons => [ @ls.map({ self.lesson-doc($_, @work) }) ],
            stores  => [ @stores.map({ self.store-doc($_) }) ],
        )));
        return 0;
    }

    #| One lesson as the list's document gives it: whose it is, who may be
    #| told it, and what the runs with it and without it show.
    method lesson-doc(%l, @work --> Hash) {
        %(
            |%l,
            label      => lesson-label(%l),
            owner      => lesson-owner(%l),
            access     => lesson-access(%l, %!policy),
            comparison => compare-lesson(%l, @work),
        );
    }

    #| A knowledge store as the list's document gives it.
    method store-doc(%s --> Hash) {
        %(
            name   => %s<name>,
            path   => %s<path>,
            places => [ |@(%s<places>) ],
            |((%s<providers>:exists) ?? (providers => [ |@(%s<providers>) ]) !! ()),
        );
    }

    method list-on-the-screen(@ls, @stores, @work --> Int) {
        my $mine = @ls.grep({ (.<owner> // '') eq '' }).elems;
        my $more = @ls.elems > $mine ?? ", {@ls.elems - $mine} more it may draw on" !! '';
        my $kept = $mine ?? many-of($mine, 'lesson') !! 'none yet';
        my @l = header('lessons', $kept ~ " in {place-name($!place)}" ~ $more), '';
        for @ls -> %x { @l.append: self.lines-of-a-lesson(%x, @work) }
        @l.push: '' if @ls;
        for @stores -> %s { @l.append: self.rows-on-a-store(%s) }
        @l.push: '' if @stores;
        @l.append: self.a-skill-worth-making;
        @l.push: @ls
            ?? next-text('see whether one helps: the runs with it against the runs without',
                "321 lessons show {@ls[0]<id>}")
            !! next-text('add one; it is tried from the next run here that it applies to',
                '321 lessons add --agent <agent> <what was learnt...>');
        learn-say($!env, @l);
        return 0;
    }

    #| One lesson's line, with its words wrapped beneath it.
    method lines-of-a-lesson(%x, @work --> List) {
        my $n = @work.grep({ .place eq $!place && %x<id> (elem) .lessons }).elems;
        my $state = lesson-expired(%x) ?? 'expired' !! %x<state>;
        my $whose = (%x<owner> // '') ne '' ?? "of {%x<owner>}; " !! '';
        my $applied = "{scope-text(%x)}; applied to {many-of($n, 'run')}" ~ ($n ?? ' here' !! '');
        (sprintf('  %-7s %-9s %s', %x<id>, $state, $whose ~ $applied),
         |wrap-at(%x<text>, 66).map({ (' ' x 10) ~ $_ }));
    }

    #| A knowledge store this repository may draw on, and where a run told
    #| its lessons may be placed.
    method rows-on-a-store(%s --> List) {
        my $kept-in = %s<path>.subst(($*HOME // '').Str, '~');
        my $placed = (%s<providers>:exists)
            ?? "; a run told its lessons is placed only on {@(%s<providers> // []).join(', ') || 'no provider'}"
            !! '';
        row-lines("{%s<name>}:", "a knowledge store this repository may draw on, kept in {$kept-in}" ~ $placed);
    }

    #| Enough kept lessons for one agent to make a skill worth writing: the
    #| step that makes it, or nothing.
    method a-skill-worth-making(--> List) {
        my $ready = skill-ready($!place).sort(*.key).first;
        return () without $ready;
        (next-text("{$ready.value.elems} lessons {$ready.key.uc} learnt here are kept: "
                ~ 'make them a skill of yours, to use anywhere',
            "321 skills make {$ready.key}-ways {$ready.value.join(' ')}"),);
    }

    method let-the-runs-move-them(--> Int) {
        # let the runs move the lessons only the runs have decided
        my @moved = review-lessons($!place, read-work($!home, :days(365)));
        if $!json {
            my @reviewed = @moved.map({ %( |moved-lesson-doc($_), figures => (.<history>[*-1]<figures> // {}) ) });
            $!w.say(encode-json(%( place => $!place, reviewed => [ @reviewed ] )));
            return 0;
        }
        if $!g.brief { $!w.say(brief-line(.<id>, .<was>, .<state>)) for @moved; return 0 }
        my @rows = @moved
            ?? @moved.map({ |row-lines("{.<id>}:", "{.<was>} -> {.<state>}: {.<history>[*-1]<why>}") })
            !! row-lines('the runs:', "no lesson on trial here has {MIN-SAMPLE} judged runs either way yet; "
                ~ "a person's keep or revert is never moved");
        my $how-many = @moved ?? many-of(@moved.elems, 'lesson') ~ ' moved' !! 'nothing moved';
        learn-say($!env, [header('lessons review', $how-many), '',
            |@rows, '',
            next-text('see them all', '321 lessons')]);
        return 0;
    }

    #| The options before the words of `lessons add`, or the exit code where one was wrong.
    method options-of-add {
        my (%scope, $from);
        my ($when, $because, $to, $expires) = '', '', '', '';
        while @!a && @!a[0].starts-with('--') {
            my $f = @!a.shift;
            my $v = (@!a.shift // '').Str;
            return usage-error($!env, 'lessons', "$f needs a value") if $v eq '';
            given $f {
                when '--agent'   { %scope<agent> = $v }
                when '--skill'   { %scope<skill> = $v }
                when '--from'    { $from = $v }
                when '--when'    { $when = $v }
                when '--because' { $because = $v }
                when '--to'      { $to = $v }
                when '--expires' { $expires = $v }
                default { return self.not-an-option-of-add($f) }
            }
        }
        %( :%scope, :$from, :$when, :$because, :$to, :$expires );
    }

    #| A word `lessons add` does not take: said, with the help.
    method not-an-option-of-add($f --> Int) {
        usage-error($!env, 'lessons',
            "add takes --agent, --skill, --to, --expires, --from, --when and --because, not '$f'");
    }

    #| Where a lesson is kept and whose it then is: this repository, or
    #| the knowledge store named with --to; the exit code where that
    #| store may not be kept in from here.
    method where-to-keep(Str $to) {
        # a lesson for more than this repository is kept where its
        # scope's owner keeps it, and only by work in a place they listed
        return ($!place, '') if $to eq '';
        my $store = stores-for(%!policy, $!place).first({ .<name> eq $to });
        return self.no-store-to-keep-it-in($to) without $store;
        unless $store<path>.IO.d {
            return self.fail-line("the directory $to is kept in is not there: {$store<path>}",
                'see what this repository may draw on', '321 lessons');
        }
        ($store<path>, $to);
    }

    #| No knowledge store this repository may draw on has that name: say
    #| whether policy names one at all.
    method no-store-to-keep-it-in(Str $to --> Int) {
        my $known = knowledge-stores(%!policy)[0].first({ .<name> eq $to });
        my $why = $known.defined
            ?? "$to does not list this repository among the places that may draw on it, "
                ~ "so nothing learnt here is kept there"
            !! "policy names no knowledge store called '$to'";
        self.fail-line($why, 'see what this repository may draw on', '321 lessons');
    }

    method add-one(--> Int) {
        my $said = self.options-of-add;
        return $said if $said ~~ Int;
        my %scope = $said<scope>;
        my ($from, $when, $because, $to, $expires) = $said<from when because to expires>;
        unless @!a {
            return usage-error($!env, 'lessons', 'say what was learnt: 321 lessons add [--agent NAME] <words...>');
        }
        my $kept = self.where-to-keep($to);
        return $kept if $kept ~~ Int;
        my ($keep-in, $owner) = @$kept;
        my %provenance =
            from => ($from.defined ?? 'run' !! 'person'),
            |($from.defined ?? (runId => $from) !! ()),
            by   => who-am-i(),
            |($owner ne '' ?? (learntIn => place-name($!place)) !! ());
        my %l = (try add-lesson($keep-in, @!a.join(' '), %scope, %provenance,
            :$when, :$because, :$expires, :$owner)) // %();
        if $! {
            $!env.stderr.say("321: nothing was kept: {$!.message}");
            $!env.stderr.say(next-text('say it again without the secret', '321 lessons add [--agent NAME] <words...>'));
            return EXIT-USAGE;
        }
        if $!json { $!w.say(encode-json(%l)); return 0 }
        if $!g.brief { $!w.say(brief-line(%l<id>, 'trial')); return 0 }
        self.say-the-lesson-added(%l, $owner, $expires);
    }

    #| A lesson just added: what it says and applies to, its trial, where
    #| it is kept, and who may be told it.
    method say-the-lesson-added(%l, $owner, $expires --> Int) {
        my $applies = $owner ne '' ?? ", wherever $owner is drawn on" !! ", in {place-name($!place)}";
        my $runs = $owner ne '' ?? 'that may draw on it' !! 'here';
        my $kept-in = $owner ne ''
            ?? "{self.in-repo(%l<file>)}, which is {$owner}'s own; 321 commits nothing"
            !! "{self.in-repo(%l<file>)}, this repository's own; it reaches the people who work here "
                ~ "when it is committed, and 321 commits nothing";
        learn-say($!env, [header('lessons add', %l<id>), '', |row-lines('lesson:', %l<text>),
            |row-lines('applies to:', scope-text(%l) ~ $applies),
            |row-lines('state:', 'on trial: runs ' ~ $runs
                ~ ' that it applies to are given it as advice, and record that they were'),
            |row-lines('kept in:', $kept-in),
            |row-lines('who may be told:', lesson-access(%l, %!policy)),
            |($expires ne '' ?? row-lines('until:', "$expires; after that no run is told it") !! ()), '',
            next-text('after a few runs, see whether it helps', "321 lessons show {%l<id>}")]);
        return 0;
    }

    #| Show, keep, revert and remove each speak of one lesson, by its id.
    method with-the-one-named(Str $sub --> Int) {
        return usage-error($!env, 'lessons', "say which lesson: 321 lessons $sub ID") unless @!a;
        my %l = (self.need-lesson(@!a[0]) // return EXIT-USAGE).Hash;
        given $sub {
            when 'show'            { self.show-one(%l) }
            when 'keep' | 'revert' { self.keep-or-revert-one($sub, %l) }
            when 'remove'          { self.remove-one(%l) }
        }
    }

    method show-one(%l --> Int) {
        my @work = read-work($!home, :days(365));
        my %c = compare-lesson(%l, @work);
        return self.show-as-a-document(%l, %c) if $!json;
        if $!g.brief {
            my $enough = %c<enough> ?? 'comparable' !! 'too few';
            $!w.say(brief-line(%l<id>, %l<state>, %c<with><runs>, %c<without><runs>, $enough));
            return 0;
        }
        learn-say($!env, [header('lessons show', %l<id>), '', |row-lines('lesson:', %l<text>),
            |self.rows-on-what-it-is(%l),
            |row-lines('evidence:', self.verdict(%c)),
            |row-lines('the runs say:', judge-lesson(%l, @work)<why>),
            |self.rows-on-what-was-decided(%l),
            |row-lines('mind:', 'the runs are not a controlled trial: other things may differ between them'), '',
            next-text('yours to say', "321 lessons keep {%l<id>}    or    321 lessons revert {%l<id>}")]);
        return 0;
    }

    method show-as-a-document(%l, %c --> Int) {
        $!w.say(encode-json(%(
            |%l,
            comparison => %(
                enough        => %c<enough>,
                minimumSample => MIN-SAMPLE,
                with          => sums-doc(%c<with>),
                without       => sums-doc(%c<without>),
            ),
        )));
        return 0;
    }

    #| What a lesson is: what it applies to, its state, whose it is, who
    #| may be told it, where it is kept, where it came from, and the
    #| skills made of it.
    method rows-on-what-it-is(%l --> List) {
        my $owned = (%l<owner> // '') ne '';
        my $where = $owned ?? ", wherever {%l<owner>} is drawn on" !! ", in {place-name($!place)}";
        my %p = %l<provenance> // {};
        my @l;
        @l.append: row-lines('applies to:', scope-text(%l) ~ $where);
        @l.append: row-lines('state:', self.state-of(%l));
        @l.append: row-lines('owner:', lesson-owner(%l) ~ ($owned ?? ', a knowledge store' !! ', this repository'));
        @l.append: row-lines('label:', lesson-label(%l) ~ ' to its owner; '
            ~ 'what is made from it stays so unless a person makes a shared skill of it');
        @l.append: row-lines('who may be told:', lesson-access(%l, %!policy));
        @l.append: row-lines('kept in:', self.in-repo(%l<file>));
        @l.append: row-lines('came from:', came-from(%p));
        @l.append: row-lines('in skill:', @(%l<skills> // []).join(', ')) if @(%l<skills> // []);
        @l.List;
    }

    #| A lesson's state, and when it expires or expired.
    method state-of(%l --> Str) {
        return "{%l<state>}, and expired on {%l<expires>}: no run is told it" if lesson-expired(%l);
        %l<state> ~ ((%l<expires> // '') ne '' ?? ", until {%l<expires>}" !! '');
    }

    #| What people decided of a lesson, in the order they decided it.
    method rows-on-what-was-decided(%l --> List) {
        my @history = @(%l<history> // []);
        return () unless @history;
        row-lines('decided:', @history.map({ a-decision($_) }).join('; '));
    }

    method keep-or-revert-one(Str $sub, %l --> Int) {
        my %n = set-lesson-state(%l, ($sub eq 'keep' ?? 'kept' !! 'reverted'), @!a[1 .. *].join(' '), by => who-am-i());
        if $!json { $!w.say(encode-json(%n)); return 0 }
        if $!g.brief { $!w.say(brief-line(%n<id>, %n<state>)); return 0 }
        my $now = $sub eq 'keep'
            ?? 'kept: it goes on being given to the runs here that it applies to'
            !! 'reverted: no run is given it; it stays on record, and keep puts it back';
        learn-say($!env, [header("lessons $sub", %n<id>), '', |row-lines('lesson:', %n<text>),
            |row-lines('now:', $now), '',
            next-text('see them all', '321 lessons')]);
        return 0;
    }

    method remove-one(%l --> Int) {
        remove-lesson(%l);
        if $!json { $!w.say(encode-json(%( id => %l<id>, removed => True ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%l<id>, 'removed')); return 0 }
        learn-say($!env, [header('lessons remove', %l<id>), '', |row-lines('removed:', %l<text>),
            |row-lines('runs:', 'the runs that were given it still say so'),
            |row-lines('mind:', 'where its file was committed, the history of that repository still holds it'), '',
            next-text('see what is left', '321 lessons')]);
        return 0;
    }
}

#| Where a lesson came from, as its provenance says: what was said of a
#| run or what a person had to tell it, a run, or a person; then by whom,
#| and when.
my sub came-from(%p --> Str) {
    my $source = %p<from> eq 'outcome' | 'steer' ?? from-what-was-said-of-a-run(%p)
        !! %p<from> eq 'run' ?? "run {%p<runId>}"
        !! 'a person';
    $source ~ ", {%p<by> // '?'}, {%p<at> // '?'}";
}

#| A lesson made of what was said of a run, or of what a person had to
#| tell it: which run, how it ended, and what it ran on.
my sub from-what-was-said-of-a-run(%p --> Str) {
    my $said = %p<from> eq 'steer' ?? 'what a person had to tell run ' !! 'what was said of run ';
    my $model = (%p<model> // '') ne '' ?? " {%p<model>}" !! '';
    my $ran-on = (%p<harness> // '') ne '' ?? ", run on {%p<harness>}" ~ $model !! '';
    $said ~ "{%p<runId>} ({%p<outcome>}" ~ $ran-on ~ ')';
}

#| One decision on a lesson: what it became, who said so, when, and why.
my sub a-decision($d --> Str) {
    "{$d<state>} by {$d<by> // 'a person'}, {$d<at>}" ~ (($d<why> // '') ne '' ?? ": {$d<why>}" !! '');
}

#| `321 lessons`: what agents have learnt in this repository.  Add one,
#| see whether it helps, keep it or revert it.  A lesson is a file in the
#| repository it was learnt in, and is told to work there and nowhere else.
sub cmd-lessons(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $place = place-here($g);
    my %policy = (try trust-of($env).policy) // %();
    my $sub = @a ?? @a.shift !! 'list';
    unless $sub eq 'list' | 'add' | 'show' | 'keep' | 'revert' | 'remove' | 'review' {
        return usage-error($env, 'lessons', "it is add, show, keep, revert, remove or review, not '$sub'");
    }
    LessonsCommand.new(:$env, :$g, home => home-of($env), :$place, :%policy, :@a, :$json).answer($sub);
}
