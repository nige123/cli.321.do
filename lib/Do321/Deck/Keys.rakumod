# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys;

#| What a key does.  A few keys mean the same wherever the person is;
#| every other key belongs to the mode the screen is in, and each mode's
#| keys are a class under Keys/.

use Do321::Deck::Model;
use Do321::Deck::Terminal;
use Do321::Deck::Keys::AnsweringAQuestion;
use Do321::Deck::Keys::WhileFinding;
use Do321::Deck::Keys::OnTheRuns;
use Do321::Deck::Keys::OnTheChoices;
use Do321::Deck::Keys::InTheField;

#| One key, applied to the model.  Keys are for moving and for the few
#| things done often; everything else is a word on the input line.
sub handle-key(Model $m, Key $key, Int :$page = 10) is export {
    # the terminal's own interrupt still leaves; the runs keep going
    if $key.name eq 'ctrl-c' { $m.quit = True; return }
    # the help, or an answer, is over the work until a key is pressed; that key does nothing else
    return if $m.over.put-one-away;
    # a long thought is written in the person's own editor
    if $key.name eq 'ctrl-g' and $m.mode eq 'input' { $m.field.wants-the-editor = True; return }
    return page-the-conversation($m.selected, $key, $page) if $key.name eq 'pgup' | 'pgdn';
    the-keys-of($m.mode).new(:$m, :$key, :$page).apply;
}

#| The class that knows what a key does in this mode.
my sub the-keys-of(Str $mode) {
    given $mode {
        when 'confirm' { AnsweringAQuestion }
        when 'find'    { WhileFinding }
        when 'nav'     { OnTheRuns }
        when 'choice'  { OnTheChoices }
        default        { InTheField }
    }
}

#| Page Up and Page Down read back through the run's conversation.
my sub page-the-conversation($run, Key $key, Int $page) {
    return without $run;
    given $key.name {
        when 'pgup' { $run.scroll += $page }
        when 'pgdn' { $run.scroll = ($run.scroll - $page) max 0 }
    }
}
