# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Comms;

#| A run's conversation: what was asked, what the agent said and did, and
#| what a person sent it, as lines that fit a width, and drawn so the
#| newest is in sight unless the person has scrolled up.

use Do321::Run::Fold;
use Do321::Deck::Terminal;
use Do321::Deck::Crew;
use Do321::Deck::Marks;
use Do321::Settings;

#| The selected run's conversation in a box, following the newest line
#| unless the person scrolled up, or a find asked for a line.
sub draw-comms(Canvas $cv, Crew $sc, Int $top, Int $bottom, Int $left, Int $width, Bool :$narrow = False) is export {
    my $rows = $bottom - $top;
    return if $rows <= 0;
    my @starts;
    my @lines = comms-lines($sc, $width, :$narrow, :@starts);
    my $total = @lines.elems;
    with $sc.find-at -> $i {
        $sc.scroll = ($total - (@starts[$i] // 0) - ($rows div 2)) max 0;
        $sc.find-at = Int;
    }
    $sc.scroll-max = ($total - $rows) max 0;
    my $scroll = $sc.scroll min ($total - $rows max 0);
    $sc.scroll = $scroll;
    my $end = $total - $scroll;
    my $start = ($end - $rows) max 0;
    # what is said fills its space from the bottom, as 123's talk does:
    # the newest stands just over the choices, and spare rows are above
    my $pad = ($rows - ($end - $start)) max 0;
    my $r = $top + $pad;
    for @lines[$start ..^ $end] -> @l {
        draw-a-said-line($cv, $r, $left, $width, @l);
        $r++;
    }
    # the line a find stopped on is lit, as much of it as shows
    with $sc.hit -> $abs {
        my $h = $abs - $sc.state.dropped;
        my $lit = $h >= 0 && @starts[$h].defined ?? @starts[$h] ..^ (@starts[$h + 1] // $total) !! ();
        $cv.tint($top + $pad + $_ - $start, $left, $left + $width, 'sel') for $lit.grep({ $start <= $_ < $end });
    }
    if $scroll > 0 { $cv.put($bottom - 1, $left + $width - 21, pad("▼ {$scroll} more below", 21), 'dim') }
    else { $sc.seen = $sc.total }
}

#| One row of the conversation: its runs of text, each in its style, as
#| far as the width goes.
my sub draw-a-said-line(Canvas $cv, Int $r, Int $left, Int $width, @l) {
    my $c = $left;
    for @l -> ($text, $style) { $c = $cv.put($r, $c, $text, $style, :max(($left + $width - $c) max 0)) }
}

#| A run's conversation being laid out as screen rows, each a list of
#| [text, style]: the run, the width, and the two columns every row
#| begins with, the time and who spoke.
my class Conversation {
    has Crew $.c;
    has Int $.w;
    has Int $!time-w = 7;
    has Int $!who-w;

    submethod TWEAK { $!who-w = ($!c.name.chars + 1) max 4 }

    method rows(:@starts --> List) {
        my @out;
        if $!c.state.dropped {
            my $where = fit("· {$!c.state.dropped} earlier lines are in {$!c.rd.events-file}", $!w - $!time-w);
            @out.push([[' ' x $!time-w, ''], [$where, 'dim']]);
        }
        for $!c.state.lines -> $l {
            @starts.push(@out.elems);
            @out.append(self.rows-of($l));
        }
        @out.append(self.rows-being-sent);
        # a run that ended without a word from its log still says how it ended
        if not $!c.state.lines.first(*.who eq 'end') and $!c.phase eq 'ended' | 'lost' {
            my ($mark, $word, $tone) = crew-line($!c, 0);
            @out.push([[' ' x $!time-w, ''], ["$mark $word", "bold+$tone"]]);
        }
        @out.List;
    }

    method rows-of($l --> Array) {
        given $l.who {
            when 'tool' | 'note' { self.rows-of-a-note($l) }
            when 'end'           { self.rows-of-the-ending($l) }
            default              { self.rows-of-words($l) }
        }
    }

    #| What a tool did, or a note: quieter, under nobody's name.
    method rows-of-a-note($l --> Array) {
        my @rows;
        my $t = hhmm($l.at);
        my $mark = $l.mark;
        my $text = "· {$l.text}";
        my $room = $!w - $!time-w - $!who-w - (text-width($mark) + 2);
        my @wr = wrap($text, $room max 10);
        for @wr.kv -> $i, $part {
            my @row =
                [' ' ~ pad($i ?? '' !! $t, $!time-w - 1), 'dim'],
                [' ' x $!who-w, ''],
                [pad($part, $room), $l.tone eq '' ?? 'dim' !! $l.tone];
            @row.push([' ' ~ $mark, $l.tone || 'dim']) if $i == 0 and $mark ne '';
            @rows.push(@row);
        }
        @rows;
    }

    #| How the run ended, in its own mark and tone.
    method rows-of-the-ending($l --> Array) {
        my @rows;
        my $t = hhmm($l.at);
        for wrap($l.text, $!w - $!time-w - 3).kv -> $i, $part {
            @rows.push([
                [' ' ~ pad($i ?? '' !! $t, $!time-w - 1), 'dim'],
                [($i ?? '  ' !! (crew-line($!c, 0)[0] ~ ' ')), $l.tone],
                [$part, "bold+{$l.tone}"],
            ]);
        }
        @rows;
    }

    #| What the agent said, or the person: the speaker's name on the first row.
    method rows-of-words($l --> Array) {
        my @rows;
        my $t = hhmm($l.at);
        my $mark = $l.mark;
        my $who = $l.who eq 'you' ?? 'you' !! $!c.name;
        my $room = $!w - $!time-w - $!who-w - ($mark ne '' ?? text-width($mark) + 2 !! 0);
        my @wr = wrap($l.text, $room max 10);
        for @wr.kv -> $i, $part {
            my $speaker = $l.who eq 'you' ?? 'bold' !! 'bold+' ~ $!c.accent;
            my @row = [' ' ~ pad($i ?? '' !! $t, $!time-w - 1), 'dim'], [pad($i ?? '' !! $who, $!who-w), $speaker];
            # the mark stands at the end of the first row
            my $marked = $mark ne '' && $i == 0;
            @row.push([$marked ?? pad($part, $room) !! $part, '']);
            @row.push(['  ' ~ $mark, $l.tone || 'dim']) if $marked;
            @rows.push(@row);
        }
        @rows;
    }

    #| What this screen sent and the host has not yet delivered, echoed at
    #| once, and called unconfirmed when no answer comes.
    method rows-being-sent(--> Array) {
        my @rows;
        for $!c.sent.kv -> $id, @v {
            next unless @v[0] eq 'steer';
            next if $!c.state.controls{$id};
            my $late = now.Num - @v[1] > ACK-TIMEOUT;
            my $mark = $late ?? '… unconfirmed' !! '· sending';
            my $room = $!w - $!time-w - $!who-w - text-width($mark) - 2;
            my $said = pad(fit((@v[2] // '').subst("\n", ' ', :g), $room), $room);
            @rows.push([
                [' ' x $!time-w, ''],
                [pad('you', $!who-w), 'bold'],
                [$said, ''],
                ['  ' ~ $mark, $late ?? 'wait' !! 'dim'],
            ]);
        }
        @rows;
    }
}

#| A run's conversation as screen lines: each a list of [text, style].
#| :@starts receives the first screen line of each conversation line.
sub comms-lines(Crew $c, Int $w, Bool :$narrow = False, :@starts --> List) is export {
    Conversation.new(:$c, :$w).rows(:@starts);
}
