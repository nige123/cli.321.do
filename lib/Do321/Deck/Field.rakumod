# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Field;

#| The line a person types on, under the work: its words, and where the
#| cursor is in them.

class Field is export {
    has Str $.text is rw = '';
    has Int $.cursor is rw = 0;
    has Str $.draft is rw = '';                  # the words that come back when a find ends
    has Bool $.wants-the-editor is rw = False;   # Ctrl-G asked for the words in $EDITOR

    method is-empty(--> Bool) { $!text eq '' }

    #| The field holds these words, the cursor after the last of them.
    method put(Str $words) {
        $!text = $words;
        $!cursor = $words.chars;
    }

    method clear() { self.put('') }

    #| What is typed or pasted goes in where the cursor is.
    method type(Str $typed) {
        $!text = $!text.substr(0, $!cursor) ~ $typed ~ $!text.substr($!cursor);
        $!cursor += $typed.chars;
    }

    method delete-before-the-cursor() {
        return unless $!cursor > 0;
        $!text = $!text.substr(0, $!cursor - 1) ~ $!text.substr($!cursor);
        $!cursor--;
    }

    method delete-at-the-cursor() {
        return unless $!cursor < $!text.chars;
        $!text = $!text.substr(0, $!cursor) ~ $!text.substr($!cursor + 1);
    }

    method to-the-start() { $!cursor = 0 }
    method to-the-end()   { $!cursor = $!text.chars }
    method left()         { $!cursor-- if $!cursor > 0 }
    method right()        { $!cursor++ if $!cursor < $!text.chars }

    #| A find takes the field for the words it looks for.
    method lend-to-a-find(Str $words) {
        $!draft = '';
        self.put($words);
    }

    #| The find is over: the draft comes back to the field.
    method take-the-draft-back() {
        self.put($!draft);
        $!draft = '';
    }
}
