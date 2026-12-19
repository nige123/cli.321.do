unit module Do321::Screen::Catalogue;

use Do321::Screen;

#| The screen's width, for a command that writes a row of its own.
sub screen-cols(--> Int) is export { screen-width() }
use Do321::Run::History;
use Do321::CLI::Commands;
use Do321::Screen::Result;

#| Facts in, a Screen out.  One function per screen, no printing, no
#| colour, no width: a command gathers what it knows and calls one of
#| these, and the renderer does the rest.  This is where the commands
#| move to, one at a time.

#| The mark a crew member wears, from its package.  Until a package names
#| one, its initial stands in: an identity is the publisher's, never the
#| runtime's, so nothing here holds a table of names
#| (official-agents-not-special.cli.321.do).
sub crew-mark(Str $agent, %marks --> Str) is export { (%marks{$agent} // '').Str }

#| What the crew has done, and what came of it.
sub log-screen(@runs, %tally, Int :$days = 7, Str :$agent = '', Str :$dir = '',
               Int :$shown = 12, Bool :$capped = False, :%marks --> Screen) is export {
    my @table = run-table(@runs, $shown, %marks);
    Screen.new(
        title => 'log',
        subtitle => log-subtitle(%tally, $days, $agent, $dir, $capped),
        blocks => [
            Rows.new(rows => [ |outcome-rows(%tally), spend-row(%tally) ]),
            |(@table ?? Table.new(heads => ['when', 'who', 'work', 'outcome'], rows => @table) !! ()),
            |more-runs-note(@runs, $shown, $capped),
            Note.new(text => 'a receipt says what ran and what changed, never that the work is right'),
        ],
        next => what-to-read-next(@runs),
        closer => all-clear(%tally, $days),
    );
}

#| The quiet line under log's title: the window, how many runs, whose,
#| and where.
my sub log-subtitle(%tally, Int $days, Str $agent, Str $dir, Bool $capped --> Array) {
    my $runs = many-of(%tally<runs>, 'run');
    [
        many-of($days, "day"),
        ($capped ?? "the newest $runs" !! $runs),
        ($agent ne '' ?? "by $agent" !! ''),
        $dir,
    ]
}

#| Where there were more runs than the table shows, a note that says so,
#| and how to read the rest.
my sub more-runs-note(@runs, Int $shown, Bool $capped --> List) {
    return () unless @runs > $shown;
    my $how-to-read-more = $capped
        ?? ', which is as far back as one reading goes: --days narrows it.'
        !! '. 321 receipt show <id> reads one in full.';
    (Note.new(text => "The newest $shown of the {many-of(@runs.elems, 'run')} in this window" ~ $how-to-read-more),)
}

#| What each outcome that happened is, in words, in this order.
my constant OUTCOMES = (
    'done'      => '{n} changed something and said what',
    'no change' => '{n} ran and changed nothing',
    'blocked'   => '{n} waiting on you',
    'failed'    => '{n} did not finish',
    'denied'    => '{n} refused before anything ran',
    'stopped'   => '{n} stopped by hand',
);

#| A row for each outcome that happened, and none for an outcome that
#| did not: a column of zeroes is something to read past, and reading
#| past things is how a real one gets missed.
my sub outcome-rows(%tally --> List) {
    my @rows;
    for OUTCOMES -> $outcome {
        my ($state, $what) = $outcome.key, $outcome.value;
        my $n = %tally<by>{$state} // 0;
        next if $n == 0;
        @rows.push(Row.new(label => "$state:", value => $what.subst('{n}', many-of($n, 'run'))));
    }
    @rows.List;
}

#| Spend: only what a harness actually reported, and the rest said
#| plainly rather than rolled in.
my sub spend-row(%tally --> Row) {
    my @spend = sprintf('$%.2f measured across %s', %tally<measured>, many-of(%tally<measured-runs>, 'run'));
    @spend.push("{%tally<unreported>} reported no cost") if %tally<unreported> > 0;
    @spend.push("{%tally<modelless>} used no model") if %tally<modelless> > 0;
    @spend.push("{%tally<unstated>} said nothing about cost") if (%tally<unstated> // 0) > 0;
    Row.new(label => 'spend:', value => @spend.join('; '));
}

#| The newest runs, a row each: when, who, the work and how it came out.
my sub run-table(@runs, Int $shown, %marks) {
    @runs.head($shown).map(-> $r {
        [ when-text($r.started), Who.new(mark => crew-mark($r.agent, %marks), name => $r.who),
          ($r.objective ne '' ?? $r.objective !! $r.summary), State.new(word => $r.state) ]
    });
}

#| The receipt worth reading next: the one waiting on the person, else
#| the last that did not finish.
my sub what-to-read-next(@runs --> Array) {
    my @next;
    my $waiting = @runs.first({ .state eq 'blocked' });
    @next.push(read-the-receipt('the one waiting on you', $waiting)) with $waiting;
    my $last-failed = @runs.first({ .state eq 'failed' });
    @next.push(read-the-receipt('the last one that did not finish', $last-failed))
        with ($waiting ?? Nil !! $last-failed);
    @next;
}

#| A step that reads one run's receipt, named by the first eight of its id.
my sub read-the-receipt(Str $advice, $run --> Step) {
    Step.new(:$advice, command => "321 receipt show {$run.id.substr(0, 8)}");
}

#| Said last, and only where it is true: nothing waiting, nothing
#| unfinished, and something actually ran.  A period with nothing in it
#| is not an achievement, and is not congratulated.
my sub all-clear(%tally, Int $days --> Str) {
    my $trouble = (%tally<by><blocked> // 0) + (%tally<by><failed> // 0) + (%tally<by><denied> // 0);
    my $did = (%tally<by><done> // 0);
    $trouble == 0 && $did > 0
        ?? "All clear: {many-of($did, 'run')} did their work in the last $days days, and nothing is waiting on you."
        !! '';
}

#| Where a screen becomes lines.  A command calls this and never needs
#| the value types in its own namespace.
sub screen-text($s, Bool :$colour = False, Bool :$utf8 = True --> List) is export {
    screen-lines($s, :$colour, :$utf8);
}

#| A count that reads like English: one run, not 1 runs.
sub many-of(Int $n, Str $word --> Str) { "$n $word" ~ ($n == 1 ?? '' !! 's') }

#| The envelope's word for what a receipt says happened, so that every
#| record a caller reads carries one of OUTCOMES and nothing else.  The
#| screen keeps a word of its own for a person in Do321::Screen, and that
#| one is never serialised: 'no change' with a space is in neither
#| OUTCOMES nor any receipt on disk, and a caller matching the envelope's
#| 'no_change' against it would find nothing.
#|
#| Where a receipt's status is not a word we can name, this says nothing
#| rather than guessing: naming it 'failed' would assert the work did not
#| finish, which we have not established.  All 993 receipts on this
#| machine carry one of the six it knows.  It lives here, not beside
#| OUTCOMES in Do321::Screen::Result, because Do321::CLI::Wire defines the same
#| exit-code names and so Do321::CLI cannot import Result as well.
sub outcome-of(Str $status --> Str) is export {
    my $w = $status.lc.subst(' ', '_', :g);
    return 'done' if $w eq 'completed';
    so($w eq any(OUTCOMES)) ?? $w !! '';
}

#| What became of a run, in one word a machine can read: the envelope
#| outcome once it has ended, and 'running' while it has not.  Never
#| empty: a blank field cannot be told from one a reader missed.
sub run-word(Str $status --> Str) is export {
    my $w = outcome-of($status);
    $w ne '' ?? $w !! $status.lc.subst(' ', '_', :g);
}

#| The same facts as a machine document: the one envelope, with log's own
#| data under it.  A command never emits a screen when a document was
#| asked for, so the two are built from the same values side by side.
sub log-json(@runs, %tally, Int :$days = 7, Str :$agent = '', Str :$dir = '' --> Str) is export {
    result-json(result-document(
        command => 'log',
        outcome => 'done',
        dataSchema => 'log.v1',
        data => %(
            days      => $days,
            agent     => $agent,
            directory => $dir,
            runs      => @runs.elems,
            by        => %tally<by>,
            spend     => %( measured     => %tally<measured>,
                            measuredRuns => %tally<measured-runs>,
                            unreported   => %tally<unreported>,
                            modelless    => %tally<modelless>,
                            unstated     => %tally<unstated> ),
            recent    => @runs.map(-> $r { %(
                id        => $r.id,
                agent     => $r.agent,
                outcome   => outcome-of($r.status),
                status    => $r.status,
                objective => $r.objective,
                summary   => $r.summary,
                startedAt => $r.started.Str,
                seconds   => $r.seconds,
                cost      => %(
                    usd   => $r.usd,
                    basis => $r.basis,
                ),
                waitingOn => $r.waiting,
                |ran-on($r),
            ) }).List,
        ),
    ));
}

#| What a run ran on, where it said: a run that named neither a model nor
#| an effort carries no ranOn at all.
my sub ran-on($r --> List) {
    return () unless $r.model ne '' || $r.effort ne '';
    my %ran-on = (
        model   => $r.model,
        effort  => $r.effort,
        profile => $r.profile,
    );
    (ranOn => %ran-on,)
}
