# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Prompt;

#| The prompt: the ❮DO❯ field, what stands before the cursor in each
#| mode, the hint that teaches the keys, and where the cursor is.

use Do321::Deck::Model;
use Do321::Deck::Terminal;
use Do321::Deck::Input;
use Do321::Deck::Slash;

#| The input area for this frame: its width, its rows and the cursor.
sub input-area(Model $m, Int $rows, Int $cols --> Hash) is export {
    my ($prompt) = prompt-and-hint($m, $cols);
    my $pc = ($prompt eq FIELD ?? field-col($rows, $cols) !! prompt-col($rows, $cols)) + text-width($prompt) + 1;
    my $t = $m.mode eq 'input' | 'find' ?? $m.field.text !! '';
    my %l = input-layout($t, $m.field.cursor, $cols - $pc - 1, $m.mode eq 'input' ?? input-max($rows) !! 1);
    %( |%l, left => $pc, height => %l<lines>.elems );
}

#| Where the cursor goes: in the typed text, on whichever row it is.
sub cursor-at(Model $m, Int $rows, Int $cols --> List) is export {
    return (-1, 0) unless $m.mode eq 'input' | 'find';
    my %a = input-area($m, $rows, $cols);
    ($rows - 1 - (is-strip($rows, $cols) ?? 0 !! 1) - %a<height> + %a<row>, (%a<left> + %a<col>) min ($cols - 1));
}

#| The field's word in its lens.
constant FIELD is export = '❮DO❯';

#| The column the field's lens begins in: the lit choice's '❮' stands there too.
sub field-col(Int $rows, Int $cols --> Int) is export { (prompt-col($rows, $cols) - 1) max 0 }

sub prompt-and-hint(Model $m, Int $cols --> List) is export {
    my $sc = $m.selected;
    given $m.mode {
        when 'confirm' { return ($m.question.words, '[y] yes   any other key cancels') }
        when 'find' {
            my $whose = $sc.defined ?? $sc.name ~ ' ' ~ $sc.short !! 'this run';
            return ('find ❯', "words in {$whose}'s conversation   [enter] older match   [esc] back");
        }
    }
    # the field, as 123 draws it: its word in the lens, in the column of
    # the 3 2 1's numbers; who the words go to is the run the lens is on
    my $to = FIELD;
    given $m.mode {
        when 'nav'    { return ($to, keys-on-the-runs($m)) }
        when 'choice' { return ($to, the-keys('[↑↓] choice', '[enter] do it', '[esc] back')) }
    }
    my $slash = slash-hint($m);
    return ($to, $slash) if $slash ne '';
    ($to, the-keys('[enter] send', '[↑] choose', '[esc] back', '/ a word'));
}

#| The footer is the keys that matter here, each in brackets with its
#| word, as 123 writes them.
my sub the-keys(*@k) { @k.join('   ') }

#| The keys while the arrows are on the runs: about three, with their
#| verbs, as 123 has it; the rest are under [h] and /help.
my sub keys-on-the-runs(Model $m --> Str) {
    if $m.layout eq 'terrain' {
        return the-keys('[↑↓] steps', '[enter] why each was taken', '[o] its report', '[t] next view', '[h] more');
    }
    return keys-in-the-flow($m) if $m.layout eq 'flow' and not $m.lens.zoom;
    my @k = $m.lens.zoom ?? '[esc] every line' !! $m.layout eq 'lines' ?? '[←→↑] move' !! '[↑↓] move';
    @k.append: '[3 2 1] choose', '[↓] say', '[h] more';
    the-keys(@k);
}

#| In the flow, what the lens is on says what can be done: an agent, a
#| harness or a run.
my sub keys-in-the-flow(Model $m --> Str) {
    if $m.lens.is-on-an-agent {
        my $enter = '[enter] ' ~ ($m.lens.only ne '' ?? 'every agent' !! 'only its runs');
        return the-keys('[←→↑↓] move', $enter, '[tab] next part', '[h] more');
    }
    return the-keys('[←→↑↓] move', '[tab] next part', '[h] more') if $m.lens.is-on-a-harness;
    my $e = '[e] ' ~ ($m.evidence ?? 'conversation' !! 'receipt');
    the-keys('[←→↑↓] move', '[3 2 1] choose', $e, '[↓] say', '[h] more');
}
