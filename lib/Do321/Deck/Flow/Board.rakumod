# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Flow::Board;

#| Where everything sits on the flow's board.  Worked out once, for both
#| the drawing and the arrows, so the two never disagree.

use Do321::Harness::Names;

#| The flow is an hourglass, as the welcome draws it: what is coming in,
#| by where it came from; the agents across the top, many; the harnesses
#| in the neck, every one that is here, with what is at work on each; and
#| what is done piling up at the bottom, by the field where the person
#| is.  Every mark is a run, and every agent and harness a place, and the
#| lens walks them all: the arrows within a part, Tab from part to part.
#| Places are worked out once, for both the drawing and the arrows, so
#| the two never disagree: rows from the top of the board, columns from
#| its left; the pile has as many rows as it needs, and the drawing shows
#| a window of it.
my constant LABEL-W = 10;    # INCOMING, AGENTS, AT WORK, DONE: the margin they are said in

my constant STEP = 3;        # a mark and two spaces: the lens fits about one and touches no other

#| The board being laid out: the runs shown, the width, the row reached,
#| and what has been placed so far.
my class Board {
    has $.m;                 # the deck's Model, which is built on this
    has @.runs;
    has Int $.w;
    has %!zone;
    has %!at;                # place name -> (row, col): a run's id, 'agent:NAME' or 'harness:NAME'
    has %!part;              # place name -> the part it is in
    has @!items;             # what is drawn: %( r, c, kind, ... )
    has Int $!x0 = LABEL-W;
    has Int $!right;
    has Int $!r = 0;         # the row being laid

    submethod TWEAK {
        %!zone = $!m.zones;
        $!right = ($!w - 1) max ($!x0 + 12);
    }

    method place(Str $name, Int $r, Int $c, Str $part) { %!at{$name} = ($r, $c); %!part{$name} = $part }

    #| Words on the board: a part's label, or text in its place.
    method !write(Str $kind, Int $r, Int $c, Str $text, Str $style) {
        @!items.push(%(
            :$r,
            :$c,
            :$kind,
            :$text,
            :$style,
        ));
    }

    #| A run on the board, placed so the arrows find it.
    method !put-run($run, Int $r, Int $c, Str $part) {
        self.place($run.id, $r, $c, $part);
        @!items.push(%(
            :$r,
            :$c,
            kind => 'run',
            :$run,
        ));
    }

    #| Runs side by side along the row being laid, a step apart.
    method !put-runs-in-a-row(@these, Int $from, Str $part) {
        my $k = $from;
        for @these -> $run { self!put-run($run, $!r, $k, $part); $k += STEP }
    }

    #| A group that would run past the right edge starts a new row.
    method wrap-before(Int $c, Int $wide --> Int) {
        return $c unless $c + $wide > $!right;
        return $c unless $c > $!x0 + 1;
        $!r++;
        $!x0 + 1;
    }

    method layout(--> Hash) {
        self.lay-what-is-coming-in;
        $!r += 2;
        self.lay-the-agents;
        $!r += 2;
        self.lay-the-neck;
        $!r += 2;
        self.lay-the-pile;
    }

    #| What is coming in: work waiting its turn, by where it came from.
    method lay-what-is-coming-in {
        self!write('label', 0, 0, 'INCOMING', 'wait');
        my @next = @!runs.grep({ %!zone{.id} eq 'next' }).sort(*.id);
        unless @next { self!write('text', $!r, $!x0 + 1, 'nothing waiting', 'dim'); return }
        my %from;
        %from{.origin || 'here'}.push($_) for @next;
        my $c = $!x0 + 1;
        for %from.keys.sort -> $src {
            my $sw = $src.chars + 1 + STEP * %from{$src}.elems + 2;
            $c = self.wrap-before($c, $sw);
            self!write('text', $!r, $c, $src, 'dim');
            self!put-runs-in-a-row(%from{$src}.list, $c + $src.chars + 2, 'incoming');
            $c += $sw + 2;
        }
    }

    #| The agents: every one the person has runs of, whatever is shown,
    #| so another is always a step away; each with its count at work.
    method lay-the-agents {
        my @names = $!m.crew.map(*.name).unique.sort;
        my $c = $!x0 + 1;
        self!write('label', $!r, 0, 'AGENTS', 'dim');
        for @names -> $n {
            my $held = @!runs.grep({ .name eq $n && %!zone{.id} eq 'now' }).elems;
            my $count = $held > 1 ?? "×$held" !! '';
            my $wide = 2 + $n.chars + ($count ?? $count.chars + 2 !! 0) + 4;
            $c = self.wrap-before($c, $wide);
            self.place("agent:$n", $!r, $c, 'agents');
            @!items.push(%(
                r    => $!r,
                :$c,
                kind => 'agent',
                name => $n,
                :$count,
                :$held,
            ));
            $c += $wide;
        }
    }

    #| The neck: every harness that is here, and any a run is on, each
    #| with its runs at work; one quiet with nothing on it.
    method lay-the-neck {
        self!write('label', $!r, 0, 'AT WORK', 'now');
        my %on;
        %on{$_} = [] for $!m.harnesses.grep(*.<available>).map(*.<display>);
        for @!runs.grep({ %!zone{.id} eq 'now' }) -> $cr {
            my $harness = $cr.harness ne '' ?? harness-name($cr.harness) !! 'starting';
            %on{$harness}.push($cr);
        }
        my @groups = %on.keys.sort({ -%on{$_}.elems, $_ }).map({ %( name => $_, runs => %on{$_}.sort(*.id).List ) });
        unless @groups { self!write('text', $!r, $!x0 + 1, 'nothing at work', 'dim'); return }
        my $c = $!x0 + 1;
        for @groups -> %g {
            my $gw = %g<name>.chars + 2 + STEP * %g<runs>.elems + 1;
            $c = self.wrap-before($c, $gw);
            self.place("harness:{%g<name>}", $!r, $c, 'harnesses');
            @!items.push(%(
                r    => $!r,
                :$c,
                kind => 'harness',
                name => %g<name>,
                runs => %g<runs>,
            ));
            self!put-runs-in-a-row(%g<runs>.list, $c + %g<name>.chars + 3, 'harnesses');
            $c += $gw + 3;
        }
    }

    #| The pile: what is done, newest first, row after row.  With it the
    #| board is whole, and is handed back.
    method lay-the-pile(--> Hash) {
        my $pile = $!r;
        self!write('label', $!r, 0, 'DONE', 'ok');
        my $per = (($!right - $!x0 - 1) div STEP) max 4;
        my @done = @!runs.grep({ %!zone{.id} eq 'done' }).sort({ $^b.id cmp $^a.id });
        for @done.kv -> $i, $cr {
            my ($pr, $pc) = $pile + $i div $per, $!x0 + 1 + STEP * ($i % $per);
            self!put-run($cr, $pr, $pc, 'done');
        }
        self!write('text', $pile, $!x0 + 1, 'nothing yet', 'dim') unless @done;
        %(
            at    => %!at,
            part  => %!part,
            items => @!items,
            :$pile,
            :$per,
            done  => @done.List,
            rows  => $pile + ((@done.elems - 1) div $per max 0) + 1,
        );
    }
}

sub flow-layout($m, @runs, Int $w --> Hash) is export {    # $m is the deck's Model, which is built on this
    Board.new(:$m, :@runs, :$w).layout;
}

#| The parts of the flow, in the order Tab goes through them.
constant FLOW-PARTS is export = <incoming agents harnesses done>;
