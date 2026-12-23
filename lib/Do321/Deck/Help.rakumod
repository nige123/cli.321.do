# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Help;

#| The screen's own help: its words and keys, laid over the work until a
#| key is pressed.

use Do321::Deck::Terminal;
use Do321::Run::Words;
use Do321::Deck::Slash;

#| The 3 2 1: what can be done about the run under the cursor, counted
#| down to the prompt.  1 is the first thing offered and stands nearest
#| the prompt: Enter does it from the lines, and it is the first the
#| arrows reach from the prompt.  Beside each, quietly, the word that
#| does the same at the prompt.  The one the arrows are on has the blue
#| arrow before it and its words blue too.
#| The words and keys of this screen, as its lines.  The words come from
#| the table the screen itself reads, so none is listed that it does not
#| take, and none it takes is left out.
sub help-lines(--> List) is export {
    my @w = run-words();
    my $wide = @w.map({ .name.chars }).max + 1;
    (
        ('head', 'Mission Control: what you can say and press'),
        ('', ''),
        ('dim', 'Type to talk to the run you are on. A line that starts with / is a word:'),
        |@w.map({ ('word', '/' ~ .name ~ ' ' x ($wide - .name.chars), .what) }),
        ('', ''),
        ('dim', 'Keys, with nothing typed:'),
        ('word', '↑     ', 'up to the 3 2 1 choices, then to the runs'),
        ('word', '3 2 1 ', 'do the choice with that number'),
        ('word', '← →   ', 'the run before or after; in the flow the arrows walk every run'),
        ('word', 'Tab   ', 'the next run that waits on you; it also completes a word or a name'),
        ('word', '/     ', 'the palette: every command here as you type, from 321, this repository, you and your skills; ↑↓ choose, Tab completes, Enter does it, Esc closes'),
        ('word', 'Enter ', 'send what is typed, or do the first choice'),
        ('word', 'Esc   ', 'back out a level'),
        ('word', 'PgUp  ', 'and PgDn: read back through the conversation'),
        ('word', 'Ctrl-G', 'write a long thought in your own editor'),
        ('dim', 'On the runs:'),
        ('word', 'n v t ', 'a new run, which runs show, the flow, lines, a table or the operations'),
        ('word', '↵ o   ', 'on the operations: why each report was taken for a step, and the report it left'),
        ('word', 'e q   ', 'a run\'s evidence, leave'),
        ('', ''),
        ('dim', 'Any key closes this.   more: 321 help tui'),
    ).List;
}

#| The help, over the work: from $top to the row above $bottom.  Where
#| it does not all fit, the words come first and the last row says so.
sub draw-help(Canvas $cv, Int $top, Int $bottom, Int $cols) is export {
    for $top ..^ $bottom -> $r { $cv.put($r, 0, ' ' x $cols) }
    my @l = help-lines().map(-> @line {
        @line[0] eq 'word' ?? |a-word-and-the-rows-it-runs-on(@line, $cols) !! @line.item
    });
    my $room = $bottom - $top;
    return if $room < 1;
    my $cut = @l.elems > $room;
    @l = @l.head($room - 1) if $cut and $room > 1;
    for @l.kv -> $i, @line {
        last if $i >= $room;
        draw-a-help-line($cv, $top + $i, @line, $cols);
    }
    $cv.put($bottom - 1, 1, 'Any key closes this.   all of it: 321 help tui', 'dim', :max($cols - 2)) if $cut;
}

#| A word of the help and what it does: a line too long for the screen
#| carries on below, under its own words.
my sub a-word-and-the-rows-it-runs-on(@line, Int $cols --> List) {
    my $lead = 3 + text-width(@line[1]) + 2;
    my @parts = wrap(@line[2], ($cols - $lead - 1) max 10);
    (('word', @line[1], @parts[0] // ''), |@parts.skip(1).map({ ('more', $lead, $_) }));
}

#| One row of the help: its heading, a word and what it does, the rest
#| of what it does, or a quiet line.
my sub draw-a-help-line(Canvas $cv, Int $y, @line, Int $cols) {
    given @line[0] {
        when 'head' { $cv.put($y, 1, @line[1], 'bold', :max($cols - 2)) }
        when 'word' {
            my $c = $cv.put($y, 3, @line[1], 'bold+now', :max($cols - 4));
            $cv.put($y, $c + 2, @line[2], '', :max(($cols - $c - 3) max 0));
        }
        when 'more' { $cv.put($y, @line[1], @line[2], '', :max(($cols - @line[1] - 1) max 0)) }
        default { $cv.put($y, 1, @line[1], 'dim', :max($cols - 2)) }
    }
}
