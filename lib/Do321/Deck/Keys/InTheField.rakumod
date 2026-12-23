# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys::InTheField;

#| A key while the person is on the field: it types, Enter sends what is
#| typed, Tab finishes a word or moves on, and while the palette is open
#| the arrows walk its commands.

use Do321::Deck::Keys::Pressed;
use Do321::Deck::Keys::MovesTheLens;
use Do321::Deck::Input;
use Do321::Deck::Slash;
use Do321::Deck::Line;
use Do321::Deck::Choices;

class InTheField is Pressed does MovesTheLens is export {
    method apply() {
        given $.key.name {
            when 'esc'       { self.leave-the-field }
            when 'tab'       { self.finish-the-word-or-move-on }
            when 'shift-tab' { self.back-with-shift-tab }
            when 'up'        { self.up-from-the-field }
            when 'down'      { self.down-in-the-field }
            # in the field the arrows are the field's, typed on or not:
            # the lens is here, and the runs hold still behind it
            when 'left' | 'right' { self.edit-the-field }
            when 'enter'     { self.send-what-is-typed }
            when 'char'      { self.choose-or-type }
            default          { self.edit-the-field }
        }
    }

    #| The palette closes, and what was typed with it; the lens stays on
    #| its run.  With no palette, Esc goes to the runs.
    method leave-the-field() {
        unless palette-open($.m) { $.m.mode = 'nav'; return }
        $.m.field.clear;
        $.m.palette.back-to-the-best;
    }

    #| On an empty prompt a digit chooses; once typed on, it is a character.
    method choose-or-type() {
        if $.m.field.is-empty and self.digit() -> $n { do-choice($.m, $n); return }
        self.edit-the-field;
    }

    #| An agent being named, or a word being typed after '/', is
    #| finished; otherwise Tab moves on.
    method finish-the-word-or-move-on() {
        my $typed = $.m.field.text;
        if $.m.field.cursor == $typed.chars and mention($typed) -> ($begun, @names, $at) {
            # the first of the names shown under it, the one in bold, as on 123
            self.put-in-the-field($typed.substr(0, $typed.chars - $begun.chars) ~ @names[0] ~ ' ') if @names;
            return;
        }
        return self.on-with-tab unless palette-open($.m);
        # the one the lens is on, ready for what it takes
        with palette($.m)[$.m.palette.pick] {
            self.put-in-the-field("/{.name} ");
            $.m.palette.back-to-the-best;
        }
    }

    #| Up from an empty prompt walks the 3 2 1, the nearest first, and
    #| past them is back on the lines; with words typed, the arrows read
    #| the conversation.
    method up-from-the-field() {
        if palette-open($.m) { $.m.palette.pick++ if $.m.palette.pick < palette($.m).end; return }
        if $.m.field.is-empty { $.m.mode = 'choice'; $.m.lit = 1; return }
        $.run.scroll += 1 if $.run.defined;
    }

    method down-in-the-field() {
        if palette-open($.m) { $.m.palette.pick-- if $.m.palette.pick > 0; return }
        $.run.scroll = ($.run.scroll - 1) max 0 if $.run.defined;
    }

    method send-what-is-typed() {
        # an Enter with nothing typed is never a dead end: it says what it waits for
        return self.say-what-enter-waits-for if $.m.field.text.trim eq '';
        # a word typed whole is done as it is
        with self.the-command-the-lens-is-on -> $command { return self.do-the-command-the-lens-is-on($command) }
        $.m.palette.back-to-the-best;
        run-line($.m, $.m.field.text);
    }

    method say-what-enter-waits-for() {
        $.m.tell($.run.defined
            ?? "type what {$.run.display} {$.run.short} should do, then [enter]"
            !! 'type /start <agent> <request...>, then [enter]');
    }

    #| In the palette, the command the lens is on, where the line does not
    #| already name it whole; Nil otherwise.
    method the-command-the-lens-is-on() {
        return Nil unless palette-open($.m);
        my $command = palette($.m)[$.m.palette.pick];
        return Nil if $.m.field.text.substr(1) eq ($command.?name // '');
        $command;
    }

    #| In the palette Enter does the one the lens is on; one that needs
    #| words is made ready for them instead.
    method do-the-command-the-lens-is-on($command) {
        $.m.palette.back-to-the-best;
        # on this screen a run left out is the one the lens is on
        my $needs = $command.hint.subst(/^ '<run>' \s*/, '');
        return run-line($.m, '/' ~ $command.name) unless $needs.starts-with('<');
        self.put-in-the-field("/{$command.name} ");
        $.m.tell("/{$command.name} {$needs}: say it, then [enter]");
    }
}
