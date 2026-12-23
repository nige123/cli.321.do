# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Detail;

#| What the lens is on, said in a few rows: a run, an agent or a harness,
#| with who it is, how it stands and what it has done.

use Do321::Deck::Model;
use Do321::JSON;
use Do321::Screen::Look;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Learn;
use Do321::Learn::Value;
use Do321::Learn::Measures;
use Do321::Deck::Crew;
use Do321::Deck::Marks;
use Do321::Deck::Evidence;
use Do321::Deck::Words;
use Do321::Words;

#| The lower window is the focus lens: it says in full what the lens is
#| on, run, agent or harness, under a title bar in reverse, so it reads as
#| the window onto that one thing.  Returns the next free row.
#| The lens's window being drawn: where it is on the screen, and the row
#| the drawing has reached.
my class LensWindow {
    has Canvas $.cv;
    has Model $.m;
    has Int $.top;
    has Int $.cols;
    has Int $.left;
    has Bool $.bar;
    has $!row;
    has $!sc;
    has %!zone;

    submethod TWEAK {
        $!row = $!top;
        $!sc = $!m.selected;
        %!zone = $!m.zones;
    }

    #| Says what the lens is on: a harness, an agent, or the job under the
    #| cursor.  Returns the next free row.
    method draw(--> Int) {
        return self.draw-a-harness if $!m.lens.is-on-a-harness;
        return self.draw-an-agent  if $!m.lens.is-on-an-agent;
        self.draw-the-job if $!sc.defined;
        $!row;
    }

    #| The title bar: the whole width, in reverse, while the flow has it.
    method title(**@parts) {
        $!cv.put($!row, $!left, ' ' x ($!cols - $!left), 'rev') if $!bar;
        my $c = $!left + 1;
        for @parts -> ($t, $s) {
            my $style = $!bar ?? ($s ?? "$s+" !! '') ~ 'rev' !! $s;
            $c = $!cv.put($!row, $c, fit($t, ($!cols - $c - 1) max 0), $style);
        }
        $!row++;
    }

    #| A labelled line, where there is something to say.
    method line(Str $label, Str $text, Str $style = '') {
        return if $text eq '';
        $!cv.put($!row, $!left + 3, $label, 'dim') if $label ne '';
        $!cv.put($!row, $!left + 3 + ($label ne '' ?? 13 !! 0), fit($text, ($!cols - $!left - 17) max 8), $style);
        $!row++;
    }

    #| The lens on a harness: what it is here, what it can hold to, what is on it.
    method draw-a-harness(--> Int) {
        my %h = $!m.harnesses.first({ .<display> eq $!m.lens.harness }) // %( display => $!m.lens.harness );
        self.title(
            (%h<display>, 'bold'),
            (%h<version> ?? "  {%h<version>}" !! '', ''),
            (%h<available> ?? phrase('deck.harness-is-here') !! %h<adapter> ?? phrase('deck.harness-is-not-here') !! '',
                ''),
        );
        my @on = $!m.crew.grep({ .harness ne '' && harness-name(.harness) eq %h<display> });
        my $at = @on.grep({ %!zone{.id} eq 'now' }).elems;
        self.line('now', runs-at-work-on-it($at, @on.elems));
        self.say-what-it-holds-to($_) with %h<adapter>;
        my @w = $!m.work.grep({ .harness ne '' && harness-name(.harness) eq %h<display> });
        self.line('30 days', work-words(@w));
        self.line('', more-on-the-harness(%h<adapter> // ''), 'dim');
        $!row;
    }

    #| What a harness's adapter holds a run to, and what it cannot.
    method say-what-it-holds-to($adapter) {
        my $ad = known-registry().get($adapter) // return;
        my %ab = abilities($ad);
        self.line('holds to', %ab<enforces>.join(', '));
        self.line('cannot', %ab<cannot>.join(', '), 'wait');
    }

    #| The lens on an agent: who it is, and what the record says of it,
    #| every figure from receipts and outcomes on this machine.
    method draw-an-agent(--> Int) {
        my @its = $!m.crew.grep({ .name eq $!m.lens.agent });
        my $who = @its.head;
        return $!row without $who;
        my $hue = $who.accent eq 'wait' ?? 'now' !! $who.accent;
        my $id = ($who.run<agent> // {})<id> // '';
        my $role = agent-role($!m.home, $id);
        self.title(
            ('■ ', $!bar ?? '' !! $hue),
            ($who.display, 'bold'),
            ($who.byline ne '' ?? ", {$who.byline}" !! '', ''),
            ($role ne '' ?? "  · $role" !! '', ''),
        );
        my $at = @its.grep({ %!zone{.id} eq 'now' }).elems;
        my $next = @its.grep({ %!zone{.id} eq 'next' }).elems;
        my $waits = @its.grep({ needs-you($_) }).elems;
        my $now = so-many-at-work($at)
            ~ ($next ?? ' · ' ~ phrase('deck.so-many-next', :$next) !! '')
            ~ ($waits ?? ' · ' ~ phrase('deck.so-many-wait-on-you', n => $waits) !! '');
        self.line('now', $now);
        self.say-its-record($who, $id);
        $!row;
    }

    #| What the record says of an agent: its last 30 days, how they ended,
    #| its lessons, how it compares with the 30 before, and its harnesses.
    method say-its-record($who, Str $id) {
        my $lc = $who.run<agent><name> // $!m.lens.agent.lc;
        my @w = $!m.work.grep({ .who eq $lc });
        self.line('30 days', work-words(@w));
        self.line('outcomes', outcome-words(@w));
        my %s = sums(@w);
        self.line('stepped in', %s<driven-runs>
            ?? phrase('deck.stepped-in-on', stepped-in => %s<stepped-in-runs>, judged => %s<driven-runs>)
            !! '');
        self.line('lessons', lesson-words($!m, $id, @w));
        # against its 30 days before, like with like, where both have enough
        my @before = $!m.work(:before).grep({ .who eq $lc });
        for compare-periods(@w, @before).grep({ .<rate> || .<measure> eq 'median time' }).head(3) -> %c {
            self.line('since before', since-before(%c), 'dim');
        }
        my %by;
        %by{harness-name(.harness)}.push($_) for @w.grep(*.harness ne '');
        my @by-harness = %by.keys.sort({ -%by{$_}.elems }).map({
            phrase('deck.harness-tally',
                harness => $_, runs => %by{$_}.elems,
                finished => %by{$_}.grep(*.finished).elems)
        });
        self.line('harnesses', @by-harness.join(' · '));
    }

    #| The job under the cursor: what it is, then how it stands.
    method draw-the-job {
        my ($mark, $tone) = track-mark($!sc, $!m.tick, :answered(%!zone{$!sc.id} eq 'done'));
        # its mark, without the cursor: the cursor is in one place only
        self.title(
            ("$mark ", $!bar ?? '' !! $tone),
            ($!sc.display, 'bold' ~ ($!bar ?? '' !! '+' ~ $!sc.accent)),
            (" {$!sc.short}  ", 'bold'),
            ($!sc.request, 'bold'),
        );
        # what a person wants at a glance: how it stands, the time it has
        # taken, what it has cost, and the harness it is on.  These are
        # kept whole; the status takes the room that is left.
        my ($, $word, $wt) = crew-line($!sc, $!m.tick, :narrow($!cols - $!left < 110));
        my $time = met($!sc);
        my $on-the-harness = $!sc.harness eq '' ?? ''
            !! ' · ' ~ phrase('deck.on-the-harness', harness => harness-name($!sc.harness));
        my $rest = ($time ne '' ?? " · $time" !! '')
            ~ ($!sc.state.cost-reported ?? " · {$!sc.state.cost-text}" !! '')
            ~ $on-the-harness
            ~ ($!sc.state.model ne '' && $!cols - $!left >= 110 ?? ", {$!sc.state.model}" !! '');
        my $from = $!sc.origin ne '' ?? ' · ' ~ phrase('deck.from-where', origin => $!sc.origin) !! '';
        my $room = ($!cols - $!left - 4 - text-width($rest)) max 12;
        my $c = $!cv.put($!row, $!left + 3, fit($word, $room), $wt eq 'ok' | 'now' ?? '' !! $wt);
        $c = $!cv.put($!row, $c, fit($rest, $!cols - $c - 1));
        $!cv.put($!row, $c, fit($from, $!cols - $c - 1), 'dim') if $!cols - $c > 12;
        $!row++;
        $!row = draw-ending($!cv, $!sc, $!row, $!cols, :$!left);
    }
}

#| Draw the lens's window from $top down.  Returns the next free row.
sub draw-detail(Canvas $cv, Model $m, Int $top, Int $cols, Int :$left = 0, Bool :$bar = False --> Int) is export {
    LensWindow.new(:$cv, :$m, :$top, :$cols, :$left, :$bar).draw;
}

#| One measure of an agent's last 30 days against its 30 before: which
#| way it went, the two figures, and how many runs each stands on.
my sub since-before(%c --> Str) {
    my sub fig($v) { %c<rate> ?? (($v * 100).round ~ '%') !! duration($v.Int) }
    my $arrow = %c<before> == %c<now> ?? '=' !! %c<now> < %c<before> ?? '↓' !! '↑';
    my $group = %c<group>.subst(/^ \S+ ' on '/, '');
    phrase('deck.measured-against-before',
        measure => %c<measure>, :$arrow, before => fig(%c<before>),
        now => fig(%c<now>), runs-before => %c<runsBefore>,
        runs-now => %c<runsNow>, :$group);
}

#| An agent's role as the registry this machine synced gives it, or ''.
#| Read as data: nothing is loaded and nothing about any agent is known here.
sub agent-role(IO::Path $home, Str $id --> Str) is export {
    return '' if $id eq '';
    my $f = $home.add('registry').add('agents.json');
    return '' unless $f.e;
    my $doc = try parse-json($f.slurp);
    return '' unless $doc ~~ Associative;
    my $a = @($doc<agents> // []).first({ $_ ~~ Associative && (.<id> // '') eq $id });
    ($a // {})<role> // '';
}
