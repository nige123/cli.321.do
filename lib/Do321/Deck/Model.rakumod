# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Model;

#| What Mission Control's screen knows between one key and the next: the
#| crew, which run the lens is on, what is typed, which layout is shown.
#| The screen is drawn from a Model and nothing else, so a test makes one
#| and asks for any moment.

use Do321::Run::Dir;
use Do321::Learn;
use Do321::Learn::Measures;
use Do321::Deck::Welcome;
use Do321::Deck::Crew;
use Do321::Deck::Flow::Board;

sub filter-word(Str $f --> Str) is export {
    given $f { when 'active' { 'active runs' }; when 'needs' { 'runs that need you' }; default { 'every run' } }
}

class Model is export {
    has IO::Path $.home = home-dir();
    has @.crew;
    has Int $.sel is rw = 0;
    has Str $.mode is rw = 'input';      # input | nav | choice | confirm | find
    has Int $.lit is rw = 0;              # in choice mode: which of the 3 2 1 the arrows are on
    has Str $.input is rw = '';
    has Int $.cursor is rw = 0;
    has Str $.flash is rw = '';
    has Num $.flash-at is rw = 0e0;
    has Int $.tick is rw = 0;
    #| The moment the screen is drawn for, in seconds; 0 means now.  The
    #| lens's light is read from it, so a test asks for any moment.
    has Num $.now is rw = 0e0;
    method clock(--> Num) { $!now || now.Num }
    has $.confirm is rw;                  # [question, action]
    has Str $.pick-harness is rw = '';
    has %.pick-more is rw;                # a restart's added grants and skills, while it is asked about
    has $.log is rw;                      # a TUILog, when there is a terminal
    has Bool $.quit is rw = False;
    has Num $.scanned is rw = 0e0;
    has Str $.filter is rw = 'all';       # all | active | needs
    has Str $.draft is rw = '';           # the input line, kept while finding
    has Bool $.want-editor is rw = False; # Ctrl-G asked for the draft in $EDITOR
    has Bool $.evidence is rw = False;    # on tracklines: the run's evidence beside its conversation, when asked for
    has Bool $.help is rw = False;        # the words and keys of this screen, over the work, until a key is pressed
    has Bool $.zoom is rw = False;        # on tracklines: the cursor's job alone, its conversation the rest
    # table | lines | flow | mind: a row a run, a trackline an agent, the
    # flow, or the operations and their dossiers
    has Str $.layout is rw = 'table';
    has $.terrain is rw;                     # the operations view, when it has been opened (Do321::Deck::Terrain)
    has Str $.on-agent is rw = '';        # in the flow: the lens on an agent, not a run
    has Str $.on-harness is rw = '';      # in the flow: the lens on a harness
    has @.commands is rw;                 # the slash commands, read again each time '/' begins a line
    has Int $.pick is rw = 0;             # in the palette: the command the lens is on, 0 nearest the prompt
    has $.sheet is rw;                    # a native command's answer, over the work until a key is pressed
    has $.sheet-job is rw;                # [title, Promise] while it is read
    # the harnesses here: %( adapter, display, version, available ), found
    # once, off the screen's thread
    has @.harnesses is rw;
    has @!work;                           # the runs of the last 30 days, as their receipts say
    has Num $!work-at = 0e0;
    #| The record of the last 30 days, read again at most every half
    #| minute; :before the 30 days ahead of those, to compare against.
    method work(Bool :$before = False --> List) {
        if now.Num - $!work-at > 30 { @!work = read-work($!home, :days(60)); $!work-at = now.Num }
        my $split = DateTime.now.earlier(:days(30));
        $before ?? @!work.grep({ .started < $split }).List !! @!work.grep({ .started >= $split }).List;
    }
    has Str $.only is rw = '';            # in the flow: one agent's runs alone
    has Int $.board-w is rw = 70;         # how wide the flow was last drawn, for the arrows
    has %.was;                            # how each run stood at the last look, for notice
    has $.demo is rw;                     # '321 tui demo': the evening that writes its missions (Do321::Deck::Demo)
    has @.pft;                            # please-fix-this notes said and not yet written down

    #| Where a draft waits while an editor has it: the person's alone.
    method draft-file(--> IO::Path) { private-dir($!home.add('tmp')).add("draft-{$*PID}.md") }

    #| The runs the deck shows, under the filter.
    method visible(--> List) {
        my @crew = $!only ne '' && $!layout eq 'flow' ?? @!crew.grep({ .name eq $!only }) !! @!crew;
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
    method selected(--> Crew) { self.visible[$!sel] // Crew }

    #| Find runs: every hosted run that is active, or ended in the last day.
    method scan() {
        my $keep = self.selected;
        my %have = @!crew.map({ .id => True });
        for all-runs($!home) -> $rd {
            next if %have{$rd.id} || !$rd.hosted;
            my $c = Crew.new(:$rd, :tail(EventTail.new(:path($rd.events-file))), :run($rd.run));
            $c.refresh;
            $c.seen = $c.total;      # what was said before this screen opened is not news
            next if !$c.active && run-older-than($c.run<launchedAt> // '', 86400);
            @!crew.push($c);
        }
        @!crew = @!crew.sort({ ($^a.active ?? 0 !! 1) <=> ($^b.active ?? 0 !! 1) || $^b.id cmp $^a.id });
        $!sel = (self.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0);
        $!scanned = now.Num;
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
            next if !$was.defined || $was eq $now || !$now.starts-with('ended') && $now ne 'lost';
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
