# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Keys;

#| What each key does, by the mode the screen is in.

use Do321::Deck::Model;
use Do321::Deck::Terminal;
use Do321::Deck::Crew;
use Do321::Deck::Flow;
use Do321::Deck::Input;
use Do321::Deck::Slash;
use Do321::Deck::Actions;
use Do321::Deck::Line;
use Do321::Deck::Choices;

#| The layout t goes to from each.
my constant %NEXT-LAYOUT =
    flow    => 'lines',
    lines   => 'table',
    table   => 'terrain',
    terrain => 'flow';

#| One key being applied to the model: the key, the model, and the run
#| the lens was on when the key came.
my class KeyPress {
    has Model $.m;
    has Key $.k;
    has Int $.page;
    has $!c;

    submethod TWEAK { $!c = $!m.selected }

    method apply {
        # the terminal's own interrupt still leaves; the runs keep going
        if $!k.name eq 'ctrl-c' { $!m.quit = True; return }
        # the help is over the work until a key is pressed; that key does nothing else
        if $!m.help { $!m.help = False; return }
        if $!m.sheet { $!m.sheet = Nil; return }
        # a long thought is written in the person's own editor
        if $!k.name eq 'ctrl-g' && $!m.mode eq 'input' { $!m.want-editor = True; return }
        return self.page-the-conversation if $!k.name eq 'pgup' | 'pgdn';
        given $!m.mode {
            when 'confirm' { self.answer-the-question }
            when 'find'    { self.key-while-finding }
            when 'nav'     { self.key-on-the-runs }
            when 'choice'  { self.key-on-the-choices }
            default        { self.key-in-the-field }
        }
    }

    method page-the-conversation {
        return unless $!c.defined;
        given $!k.name {
            when 'pgup' { $!c.scroll += $!page }
            when 'pgdn' { $!c.scroll = ($!c.scroll - $!page) max 0 }
        }
    }

    # ---- where the keys can be

    method answer-the-question {
        my $action = $!m.confirm[1];
        $!m.mode = 'nav';
        $!m.confirm = Nil;
        if $!k.name eq 'char' && $!k.text eq 'y' | 'Y' { do-action($!m, $action) }
        else { $!m.tell('cancelled; nothing was sent') }
    }

    method key-while-finding {
        given $!k.name {
            when 'esc'   { self.stop-finding }
            when 'enter' { find-next($!m) }
            default      { self.edit-the-field; .hit = Int with $!c }
        }
    }

    #| Esc ends a find: the draft comes back to the field.
    method stop-finding {
        $!m.mode = 'input';
        $!m.input = $!m.draft;
        $!m.cursor = $!m.input.chars;
        $!m.draft = '';
        .hit = Int with $!c;
    }

    method key-on-the-runs {
        given $!k.name {
            when 'left'  { self.along(-1) }
            when 'right' { self.along(1) }
            when 'up'    { self.to-the-line(-1) }
            when 'down'  { self.go-down }
            when 'tab' {
                if $!m.layout eq 'flow' { self.to-the-part(1) }
                else { self.to-what-waits }
            }
            when 'shift-tab' { self.back-with-shift-tab }
            # Enter does the first thing offered, as on 123's line.
            # Esc comes back out a level; at the top it stays.
            when 'enter' {
                if $!m.layout eq 'terrain' { terrain-sheet($!m, 'why') }
                else { do-choice($!m, 1) }
            }
            when 'esc'   { self.come-out-a-level }
            when 'char'  { self.letter-on-the-runs }
        }
    }

    method come-out-a-level {
        if $!m.only ne '' {
            my $was = $!m.only;
            $!m.only = '';
            $!m.tell("every agent's runs again, not {$was}'s alone");
        }
        elsif $!m.zoom { $!m.zoom = False }
        else { $!m.tell('[↓] to say something   [q] leaves; every run keeps going') }
    }

    #| The digits choose; there are no letter keys for what is done to a
    #| run, as there are none on 123.
    method letter-on-the-runs {
        if self.digit() -> $n { do-choice($!m, $n); return }
        given $!k.text {
            when 'h' | '?' { $!m.help = True; .note('help shown') with $!m.log }
            when 'n' | '+' { self.put-in-the-field('/start ') }
            when '/' { self.put-in-the-field('/') }
            when 'v' { cycle-filter($!m) }
            when 'e' { show-evidence($!m) }
            when 't' { set-layout($!m, %NEXT-LAYOUT{$!m.layout} // 'flow') }
            when 'o' { terrain-sheet($!m, 'report') if $!m.layout eq 'terrain' }
            when 'q' { $!m.quit = True }
            when 'i' { $!m.mode = 'input' }
            when 'k' { self.to-the-line(-1) }
            when 'j' { self.go-down }
        }
    }

    #| Walking the 3 2 1: Up counts up and away from the prompt, Down
    #| back to it; Enter does the one the arrow is on.
    method key-on-the-choices {
        my $n = choices-for($!m).elems;
        given $!k.name {
            when 'up' {
                if $!m.lit < $n { $!m.lit++ }
                elsif $!m.layout eq 'lines' | 'flow' { $!m.lit = 0; $!m.mode = 'nav' }
            }
            when 'down'  { $!m.lit--; if $!m.lit < 1 { $!m.lit = 0; $!m.mode = 'input' } }
            when 'esc'   { $!m.lit = 0; $!m.mode = 'input' }
            when 'enter' { do-choice($!m, $!m.lit) }
            # the lens is on the 3 2 1: left and right move nothing
            # under it, so nothing moves that the person is not on
            when 'tab' {
                $!m.lit = 0;
                if $!m.layout eq 'flow' { $!m.mode = 'nav'; self.to-the-part(1) }
                else { $!m.mode = 'input'; self.to-what-waits }
            }
            when 'char' | 'paste' {
                if self.digit() -> $d { do-choice($!m, $d) }
                else { $!m.lit = 0; $!m.mode = 'input'; self.edit-the-field }
            }
        }
    }

    method key-in-the-field {
        given $!k.name {
            # the palette closes, and what was typed with it; the lens stays on its run
            when 'esc' {
                if palette-open($!m) { $!m.input = ''; $!m.cursor = 0; $!m.pick = 0 }
                else { $!m.mode = 'nav' }
            }
            when 'tab'       { self.tab-in-the-field }
            when 'shift-tab' { self.back-with-shift-tab }
            when 'up'        { self.up-from-the-field }
            when 'down' {
                if palette-open($!m) { $!m.pick-- if $!m.pick > 0 }
                elsif $!c.defined { $!c.scroll = ($!c.scroll - 1) max 0 }
            }
            # in the field the arrows are the field's, typed on or not:
            # the lens is here, and the runs hold still behind it
            when 'left' | 'right' { self.edit-the-field }
            when 'enter' { self.send-what-is-typed }
            # on an empty prompt a digit chooses; once typed on, it is a character
            when 'char' {
                if $!m.input eq '' && self.digit() -> $n { do-choice($!m, $n) }
                else { self.edit-the-field }
            }
            default { self.edit-the-field }
        }
    }

    #| A word being typed after '/' is finished; otherwise the next run.
    method tab-in-the-field {
        my $t = $!m.input;
        if $!m.cursor == $t.chars && mention($t) -> ($typed, @names, $at) {
            # an agent being named is finished: the first of the
            # names shown under it, the one in bold, as on 123
            my $head = $t.substr(0, $t.chars - $typed.chars);
            self.put-in-the-field($head ~ @names[0] ~ ' ') if @names;
        }
        elsif palette-open($!m) {
            # the one the lens is on, ready for what it takes
            with palette($!m)[$!m.pick] { self.put-in-the-field("/{.name} "); $!m.pick = 0 }
        }
        elsif $!m.layout eq 'flow' { self.to-the-part(1) }
        else { self.to-what-waits }
    }

    #| Up from an empty prompt walks the 3 2 1, the nearest first, and
    #| past them is back on the lines; with words typed, the arrows read
    #| the conversation.
    method up-from-the-field {
        if palette-open($!m) { $!m.pick++ if $!m.pick < palette($!m).end }
        elsif $!m.input eq '' { $!m.mode = 'choice'; $!m.lit = 1 }
        elsif $!c.defined { $!c.scroll += 1 }
    }

    method send-what-is-typed {
        # an Enter with nothing typed is never a dead end: it says what it waits for
        if $!m.input.trim eq '' {
            return $!m.tell($!c.defined
                ?? "type what {$!c.display} {$!c.short} should do, then [enter]"
                !! 'type /start <agent> <request...>, then [enter]');
        }
        # a word typed whole is done as it is
        with self.the-command-the-lens-is-on -> $p { return self.do-the-command-the-lens-is-on($p) }
        $!m.pick = 0;
        run-line($!m, $!m.input);
    }

    #| In the palette, the command the lens is on, where the line does not
    #| already name it whole; Nil otherwise.
    method the-command-the-lens-is-on {
        return Nil unless palette-open($!m);
        my $p = palette($!m)[$!m.pick];
        return Nil if $!m.input.substr(1) eq ($p.?name // '');
        $p;
    }

    #| In the palette Enter does the one the lens is on; one that needs
    #| words is made ready for them instead.
    method do-the-command-the-lens-is-on($p) {
        $!m.pick = 0;
        # on this screen a run left out is the one the lens is on
        my $needs = $p.hint.subst(/^ '<run>' \s*/, '');
        return run-line($!m, '/' ~ $p.name) unless $needs.starts-with('<');
        self.put-in-the-field("/{$p.name} ");
        $!m.tell("/{$p.name} {$needs}: say it, then [enter]");
    }

    # ---- what a key can do

    #| The arrows stop at the ends of the crew, as a list does; Tab
    #| cycles, which is what Tab is for.
    method move(Int $d, Bool :$cycle = False) {
        my $n = $!m.visible.elems;
        return unless $n;
        $!m.sel = $cycle ?? ($!m.sel + $d) % $n !! (($!m.sel + $d) max 0) min ($n - 1);
        $!m.on-agent = ''; $!m.on-harness = '';
    }

    method go-to($to) {
        return without $to;
        $!m.on-agent = '';
        $!m.on-harness = '';
        $!m.sel = $!m.visible.first({ .id eq $to.id }, :k) // $!m.sel;
    }

    #| On tracklines the arrows go where the eye does: left and right
    #| along one agent's line, through done, now and next, stopping at
    #| its ends.
    method along(Int $d) {
        return flow-go($!m, flow-step($!m, $d < 0 ?? 'left' !! 'right')) if $!m.layout eq 'flow';
        return self.move($d) unless $!m.layout eq 'lines' && $!c.defined;
        my @on = $!m.visible.grep({ .name eq $!c.name });
        my $at = @on.first({ .id eq $!c.id }, :k) + $d;
        self.go-to(@on[$at]) if 0 <= $at < @on.elems;
    }

    #| Up and down to the next agent, landing on what it has in hand,
    #| else on the newest thing it did.
    method to-the-line(Int $d) {
        return flow-go($!m, flow-step($!m, $d < 0 ?? 'up' !! 'down')) if $!m.layout eq 'flow';
        if $!m.layout eq 'terrain' { .move($d) with $!m.terrain; return }
        return self.move($d) unless $!m.layout eq 'lines' && $!c.defined;
        my @v = $!m.visible;
        my %z = $!m.zones;
        my @names = @v.map(*.name).unique;
        my $i = (@names.first({ $_ eq $!c.name }, :k) // 0) + $d;
        return if $i < 0 || $i >= @names.elems;
        my @on = @v.grep({ .name eq @names[$i] });
        self.go-to(@on.first({ %z{.id} eq 'now' }) // @on.grep({ %z{.id} eq 'done' }).tail // @on.head);
    }

    #| The arrows live in two places, one above the other: the lines and
    #| the prompt.  Down from the last line goes to the prompt; up from
    #| an empty prompt goes back to the lines.
    method go-down {
        return self.down-in-the-flow if $!m.layout eq 'flow';
        if $!m.layout eq 'terrain' { $!m.mode = 'input' unless $!m.terrain.defined && $!m.terrain.move(1); return }
        return self.to-the-line(1) unless $!m.layout eq 'lines' && $!c.defined;
        if $!m.zoom || $!c.name eq $!m.visible.map(*.name).unique.tail { $!m.mode = 'input' }
        else { self.to-the-line(1) }
    }

    #| In the flow, down from the lowest run in its part is the prompt.
    method down-in-the-flow {
        my $to = flow-step($!m, 'down');
        if $to eq '' { $!m.mode = 'input'; return }
        flow-go($!m, $to);
    }

    method put-in-the-field(Str $text) { $!m.mode = 'input'; $!m.input = $text; $!m.cursor = $text.chars }

    #| Tab goes to the next run that waits on a person, as 123's goes to
    #| what waits on you; with none waiting it goes round the runs.
    method to-what-waits {
        my @v = $!m.visible;
        my $n = @v.elems or return;
        my $to = (1 .. $n).map({ ($!m.sel + $_) % $n }).first({ needs-you(@v[$_]) });
        with $to { $!m.sel = $_ }
        else { self.move(1, :cycle) }
    }

    #| Tab in the flow: the next part, or the field after the last.
    method to-the-part(Int $d) {
        my $to = flow-part($!m, $d);
        if $to eq '' { $!m.mode = 'input'; return }
        $!m.mode = 'nav';
        flow-go($!m, $to);
    }

    method back-with-shift-tab {
        if $!m.layout eq 'flow' { self.to-the-part(-1) }
        else { self.move(-1, :cycle) }
    }

    method digit(--> Int) { $!k.name eq 'char' && $!k.text eq '1' | '2' | '3' ?? $!k.text.Int !! 0 }

    method edit-the-field {
        given $!k.name {
            when 'char' | 'paste' {
                $!m.input = $!m.input.substr(0, $!m.cursor) ~ $!k.text ~ $!m.input.substr($!m.cursor);
                $!m.cursor += $!k.text.chars;
            }
            when 'alt-enter' {
                $!m.input = $!m.input.substr(0, $!m.cursor) ~ "\n" ~ $!m.input.substr($!m.cursor);
                $!m.cursor++;
            }
            when 'backspace' { self.delete-before-the-cursor }
            when 'delete'    { self.delete-at-the-cursor }
            when 'home' { $!m.cursor = 0 }
            when 'end'  { $!m.cursor = $!m.input.chars }
            when 'left'  { $!m.cursor-- if $!m.cursor > 0 }
            when 'right' { $!m.cursor++ if $!m.cursor < $!m.input.chars }
        }
        # what is typed changed: the palette's lens goes back to the best,
        # and a new '/' reads the commands again, so a file just written shows
        return if $!k.name eq 'left' | 'right' | 'home' | 'end';
        $!m.pick = 0;
        $!m.commands = () if $!m.input eq '/';
    }

    method delete-before-the-cursor {
        return unless $!m.cursor > 0;
        $!m.input = $!m.input.substr(0, $!m.cursor - 1) ~ $!m.input.substr($!m.cursor);
        $!m.cursor--;
    }

    method delete-at-the-cursor {
        return unless $!m.cursor < $!m.input.chars;
        $!m.input = $!m.input.substr(0, $!m.cursor) ~ $!m.input.substr($!m.cursor + 1);
    }
}

#| One key, applied to the model.  Keys are for moving and for the few
#| things done often; everything else is a word on the input line.
sub handle-key(Model $m, Key $k, Int :$page = 10) is export {
    KeyPress.new(:$m, :$k, :$page).apply;
}
