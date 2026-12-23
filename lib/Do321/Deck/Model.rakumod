# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Model;

#| What Mission Control's screen knows between one key and the next: the
#| crew, where the lens is, what is typed on the field, which layout is
#| shown, what a person is being asked.  The screen is drawn from a Model
#| and nothing else, so a test makes one and asks for any moment.

use Do321::Run::Dir;
use Do321::Learn;
use Do321::Learn::Measures;
use Do321::Deck::Welcome;
use Do321::Deck::Crew;
use Do321::Deck::Flow::Board;
use Do321::Deck::Field;
use Do321::Deck::Lens;
use Do321::Deck::Palette;
use Do321::Deck::Overlay;
use Do321::Deck::Question;

sub filter-word(Str $f --> Str) is export {
    given $f { when 'active' { 'active runs' }; when 'needs' { 'runs that need you' }; default { 'every run' } }
}

class Model is export {
    has IO::Path $.home = home-dir();
    has @.crew;
    has Str $.mode is rw = 'input';         # input | nav | choice | confirm | find
    has Int $.lit is rw = 0;                # in choice mode: which of the 3 2 1 the arrows are on

    has Field $.field = Field.new;          # the line a person types on
    has Lens $.lens = Lens.new;             # where they are looking
    has Palette $.palette;                  # the slash commands, while a '/' is typed
    has Overlay $.over = Overlay.new;       # the help or an answer, over the work until a key is pressed
    has Question $.question;                # what they are being asked, while they are

    # what is shown, and how
    has Str $.layout is rw = 'table';       # table | lines | flow | terrain: a row a run, a trackline an
                                            # agent, the flow, or the operations and their dossiers
    has Str $.filter is rw = 'all';         # all | active | needs
    has Bool $.evidence is rw = False;      # the run's evidence beside its conversation, when asked for
    has Int $.board-w is rw = 70;           # how wide the flow was last drawn, for the arrows
    has $.terrain is rw;                    # the operations view, once it has been opened (Do321::Deck::Terrain)

    # what was last said to the person, and when
    has Str $.flash is rw = '';
    has Num $.flash-at is rw = 0e0;

    has Int $.tick is rw = 0;
    #| The moment the screen is drawn for, in seconds; 0 means now.  The
    #| lens's light is read from it, so a test asks for any moment.
    has Num $.now is rw = 0e0;
    has Num $.scanned is rw = 0e0;
    has Bool $.quit is rw = False;
    has $.log is rw;                        # a TUILog, when there is a terminal
    has $.demo is rw;                       # '321 tui demo': the story that writes its missions (Do321::Deck::Demo)
    has @.pft;                              # please-fix-this notes said and not yet written down
    has %.was;                              # how each run stood at the last look, for notice
    # the harnesses here: %( adapter, display, version, available ), found
    # once, off the screen's thread
    has @.harnesses is rw;
    has @!work;                             # the runs of the last 30 days, as their receipts say
    has Num $!work-at = 0e0;

    submethod TWEAK { $!palette = Palette.new(home => $!home) }

    method clock(--> Num) { $!now || now.Num }

    #| The record of the last 30 days, read again at most every half
    #| minute; :before the 30 days ahead of those, to compare against.
    method work(Bool :$before = False --> List) {
        if now.Num - $!work-at > 30 { @!work = read-work($!home, :days(60)); $!work-at = now.Num }
        my $split = DateTime.now.earlier(:days(30));
        $before ?? @!work.grep({ .started < $split }).List !! @!work.grep({ .started >= $split }).List;
    }

    #| Where a draft waits while an editor has it: the person's alone.
    method draft-file(--> IO::Path) { private-dir($!home.add('tmp')).add("draft-{$*PID}.md") }

    #| The runs the deck shows, under the filter.
    method visible(--> List) {
        my $only = $!lens.only;
        my @crew = $only ne '' && $!layout eq 'flow' ?? @!crew.grep({ .name eq $only }) !! @!crew;
        given $!filter {
            when 'active' { self.ordered(@crew.grep(*.active)) }
            when 'needs'  { self.ordered(@crew.grep({ needs-you($_) })) }
            default       { self.ordered(@crew) }
        }
    }
    #| The runs in the order the screen walks them: as the table lists
    #| them, or, on tracklines, agent by agent and oldest first along
    #| each line, so the arrows move through time and the lines hold still.
    method ordered(@runs --> List) {
        return self!as-the-flow-reads(@runs) if $!layout eq 'flow';
        return self!as-a-tree(@runs) unless $!layout eq 'lines';
        self!along-the-tracklines(@runs);
    }

    #| The flow is walked as it reads: top to bottom, left to right.
    method !as-the-flow-reads(@runs --> List) {
        my %at = flow-layout(self, @runs, $!board-w)<at>;
        @runs.sort({
            (%at{$^a.id} // (9999, 0))[0] <=> (%at{$^b.id} // (9999, 0))[0]
                || (%at{$^a.id} // (0, 0))[1] <=> (%at{$^b.id} // (0, 0))[1]
        }).List;
    }

    #| The runs of one orchestration together, its plan first, so they
    #| read as a tree; everything else as it came.
    method !as-a-tree(@runs --> List) {
        my (@order, %in);
        for @runs { my $g = .group; @order.push($g) unless %in{$g}:exists; %in{$g}.push($_) }
        @order.map({ |%in{$_}.sort(*.id) }).List;
    }

    #| Agent by agent, and along each agent's line done, then now, then next.
    method !along-the-tracklines(@runs --> List) {
        my %z = self.zones;
        my %rank =
            done => 0,
            now  => 1,
            next => 2;
        @runs.sort({ $^a.name cmp $^b.name || %rank{%z{$^a.id}} <=> %rank{%z{$^b.id}} || $^a.id cmp $^b.id }).List;
    }
    #| Where each run sits on its agent's trackline: done, now or next.  A
    #| run that waits on a person is still now, until another run goes on
    #| from it: then it has been answered, and is done.
    method zones(--> Hash) {
        my %answered = @!crew.map({
            |(
                ((.run<continues> // {})<runId> // '') => True,
                ((.run<follows> // {})<runId> // '')   => True,
            )
        });
        %( @!crew.map({ .id => track-zone($_, :answered(%answered{.id}.so)) }) );
    }

    # ------------------------------------------------------------- the lens

    #| The run the lens is on, of those shown.
    method selected(--> Crew) { self.visible[$!lens.at] // Crew }

    #| The lens goes to the run with this id, where it is shown.  Where it
    #| is not, the lens stays, or with :or-the-first goes to the first run.
    method put-the-lens-on(Str $id, Bool :$or-the-first = False) {
        $!lens.at = self.visible.first({ .id eq $id }, :k) // ($or-the-first ?? 0 !! $!lens.at);
    }

    #| What is shown changes, and the lens stays on the run it was on;
    #| where that run is no longer shown, it goes to the first.
    method keep-the-lens-on-its-run(&change) {
        my $keep = self.selected;
        change();
        $!lens.at = self.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
    }

    #| A run just started is shown whatever the filter was, the lens on it.
    method show-the-new-run(Str $id, Bool :$or-stay = False) {
        $!filter = 'all';
        self.scan;
        self.put-the-lens-on($id, or-the-first => not $or-stay);
    }

    # --------------------------------------------------------- the question

    #| Ask before doing: the question stands in the prompt until a key
    #| answers it, and only a y is a yes.
    method ask(Str $words, Str :$then!, Str :$harness = '', :%more) {
        $!question = Question.new(:$words, :$then, :$harness, :%more);
        $!mode = 'confirm';
    }

    #| The question is answered: it is taken down, and given back so that
    #| a yes can do what it said.
    method take-the-question-down(--> Question) {
        my $asked = $!question;
        $!question = Question;
        $!mode = 'nav';
        $asked;
    }

    # ------------------------------------------------------------- the crew

    #| Find runs: every hosted run that is active, or ended in the last day.
    method scan() {
        my $keep = self.selected;
        my %have = @!crew.map({ .id => True });
        for all-runs($!home) -> $rd {
            next if %have{$rd.id} or not $rd.hosted;
            my $c = Crew.new(:$rd, :tail(EventTail.new(:path($rd.events-file))), :run($rd.run));
            $c.refresh;
            $c.seen = $c.total;      # what was said before this screen opened is not news
            next if not $c.active and run-older-than($c.run<launchedAt> // '', 86400);
            @!crew.push($c);
        }
        @!crew = @!crew.sort({ ($^a.active ?? 0 !! 1) <=> ($^b.active ?? 0 !! 1) || $^b.id cmp $^a.id });
        $!lens.at = (self.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0);
        $!scanned = now.Num;
    }

    #| A run is news once it has ended or been lost since the last look.
    my sub is-news($was, Str $now --> Bool) {
        return False without $was;          # the first look only remembers
        return False if $was eq $now;       # nothing has changed
        return True  if $now eq 'lost';
        $now.starts-with('ended');
    }

    #| Say once what has just changed for a person: a run that finished,
    #| one that now waits on them, one that did not finish.  The first
    #| look only remembers how things stand: what ended before the screen
    #| opened is not news.  Returns whether anything was said.
    method notice(--> Bool) {
        my $said = False;
        for @!crew -> $c {
            my $now = $c.phase eq 'ended' ?? "ended {$c.outcome}" !! $c.phase;
            my $was = %!was{$c.id};
            %!was{$c.id} = $now;
            next unless is-news($was, $now);
            my $who = "{$c.display} {$c.short}";
            self.tell(do given $c.outcome {
                when $c.phase eq 'lost'   { "✗ $who was lost   [tab] goes to it" }
                when 'done' | 'no_change' { "✓ $who is done: {$c.request}" }
                when 'blocked'            { "? $who waits on you   [tab] goes to it" }
                when 'stopped'            { "· $who stopped, as asked" }
                default                   { "✗ $who did not finish   [tab] goes to it" }
            });
            $said = True;
        }
        $said;
    }

    method tell(Str $s) {
        # the home directory is said the short way, so the advice fits the line
        my $home = $*HOME.Str;
        $!flash = $home.chars > 1 ?? $s.subst($home, '~', :g) !! $s;
        $!flash-at = now.Num;
        .note("said: $s") with $!log;
    }
}

sub run-older-than(Str $iso, Int $secs --> Bool) {
    return False if $iso eq '';
    my $t = try DateTime.new($iso);
    return False without $t;
    now - $t.Instant > $secs;
}
