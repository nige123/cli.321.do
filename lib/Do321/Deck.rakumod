# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::Deck::Model;

#| Whoever can draw the screen can make its model: `use Do321::Deck` hands
#| the Model on.  It stands above `unit module` because that is where an
#| EXPORT is read from.  It takes whatever it is handed: Raku++ gives it
#| the list of a `require Do321::Deck <&run-deck>`, and an EXPORT with
#| no room for one warns on the terminal (ash/rakupp#361).
sub EXPORT(|) { %( Model => Model ) }

unit module Do321::Deck;

#| Mission Control's screen.  The crew's deck over the selected run's
#| conversation, an input line, and one footer that teaches the keys.
#| Below 80 columns or 22 rows the deck folds into a one-line strip.
#|
#| The screen is a reader of run directories and a writer of inbox files,
#| nothing else: closing it, or its crashing, stops no run.  Every word
#| on it comes from a run's events, its receipt or the kernel.  A run is
#| "running" only while its host is that very process; a control is
#| "confirmed" only on the run's own evidence; "quiet for 6m" is said,
#| never "stuck".
#|
#| model -> render(model, rows, cols) -> Canvas is pure, so the screens
#| are tested at every size without a terminal.

use Do321::Screen::Look;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Deck::Log;
use Do321::Deck::Welcome;
use Do321::Deck::Marks;
use Do321::Deck::Demo;
use Do321::Deck::Slash;
use Do321::Deck::Prompt;
use Do321::Deck::Keys;
use Do321::Deck::Frame;
use Do321::Deck::Words;
use Do321::Words;

# ------------------------------------------------------------ render

#| Draw the whole screen into a canvas.  Pure but for a find, which moves
#| the scroll once: the model and the size in, the canvas out.
#|
#| Three layouts: the strip below 80 columns or 22 rows; the deck over
#| the conversation; and from 150 columns the crew in a rail at the left,
#| the conversation in the middle and the run's evidence at the right.
sub render(Model $m, Int $rows, Int $cols --> Canvas) is export {
    my $cv = Canvas.new(:$rows, :$cols);
    return $cv if $rows < 6 or $cols < 30;
    DeckFrame.new(:$m, :$rows, :$cols, :$cv).draw;
    $cv;
}

# ------------------------------------------------------------ please-fix-this notes

#| Where the notes are kept: beside the screen's own log.
sub pft-path(--> IO::Path) is export { tui-log-path().parent.add('pft.log') }

#| Write a please-fix-this note down: what was said, where the person
#| was, the keys that led there and the screen as it stood.  It is the
#| one log that holds what was on screen, because it is asked for, one
#| note at a time; it stays on this machine, readable by its owner.
sub write-pft(Model $m, %note, Int $rows, Int $cols) is export {
    my $file = pft-path();
    my $c = $m.selected;
    my @tail = (try tui-log-path().lines.tail(30)) // ();
    my $cv = render($m, $rows, $cols);
    my $text = (
        '=== pft ' ~ DateTime.now(:timezone(0)).truncated-to('second'),
        'said: ' ~ (%note<words> || phrase('deck.nothing-more-said')),
        where-the-person-was($m, $c, $rows, $cols),
        'said back before: ' ~ (%note<said> // ''),
        'keys:', |@tail.map({ '  ' ~ $_ }),
        'screen:', |(^$rows).map({ '  |' ~ $cv.line($_) }),
        '', '',
    ).join("\n");
    # a note that could not be written is said so, never claimed noted
    try {
        private-dir($file.parent);
        my $h = open($file, :a); $h.print($text); $h.close; $file.chmod(0o600);
        $m.tell(phrase('deck.noted-for-fixing', :$file));
        CATCH { default { $m.tell(phrase('deck.note-could-not-be-written', :$file, why => .message.lines.head)) } }
    }
}

#| Where a person was when they asked for a fix: the screen's mode and
#| view, the run the lens was on, and the size of the screen.
my sub where-the-person-was(Model $m, $c, Int $rows, Int $cols --> Str) {
    my $how = ($m.lens.zoom ?? ' alone' !! '') ~ ($m.evidence ?? ' evidence' !! '');
    "where: mode={$m.mode} layout={$m.layout} view={$m.filter}" ~ $how ~ the-run-it-was-on($c) ~ " size={$cols}x$rows";
}

my sub the-run-it-was-on($c --> Str) {
    return ' no run' unless $c.defined;
    my $outcome = $c.outcome ne '' ?? " outcome={$c.outcome}" !! '';
    " run={$c.short} agent={$c.name} phase={$c.phase}" ~ $outcome;
}

# ------------------------------------------------------------ the editor

#| The editor a person named: $VISUAL, else $EDITOR, else vi.
sub editor-command(--> Str) is export { (%*ENV<VISUAL> // '').trim || (%*ENV<EDITOR> // '').trim || 'vi' }

#| The draft, written in an editor: the input goes into a private file,
#| &open is handed its path and returns when the editor closes, and what
#| the file then holds is the input.  Nothing is sent: the person reads
#| it back on the input line and presses Enter themselves.  Returns what
#| went wrong, or Str.
sub edit-draft(Model $m, &open --> Str) is export {
    my $f = $m.draft-file;
    my $err = Str;
    {
        $f.spurt($m.field.text);
        $f.chmod(0o600);
        open($f);
        $m.field.put($f.slurp.subst(/\n+ $/, ''));
        $m.mode = 'input';
        CATCH { default { $err = .message } }
    }
    try $f.unlink;
    $err;
}

# ------------------------------------------------------------ the loop

#| Open Mission Control.  Returns the exit code when the person leaves.
sub run-deck(Str :$focus = '', Bool :$welcome = False, Bool :$demo = False, Str :$story = '', Str :$hal = '' --> Int) is export {
    # the demo opens its own home first, so nothing after reads the person's
    my $told = $demo ?? the-demo-it-opens-on($story, $hal) !! Nil;
    LEAVE { .close with $told }
    my $m = the-model-it-opens-on($focus);
    $m.demo = $told;
    my $t = Terminal.new;
    my $log = TUILog.new.open;
    $m.log = $log;
    # a warning from anything the screen calls goes to the log, never
    # across the screen
    my $*ERR = (try open(tui-log-path(), :a)) // $*ERR;
    LEAVE { try $*ERR.close if $*ERR !=== $PROCESS::ERR }
    $t.size;                                   # the real size, not the defaults, in the log
    $log.note(log-opened($t.cols, $t.rows, +$m.crew, $focus));
    $t.enter;
    LEAVE $t.leave;
    signal(SIGTERM, SIGHUP).tap({ $t.leave; exit 0 });
    my $keys = Channel.new;
    $t.key-reader($keys);
    my $deck = MissionControlAtWork.new(:$m, :$t, :$log, :$keys);
    signal(SIGWINCH).tap({ $deck.resized = True });
    $deck.show = the-welcome-if-owed($m, $log, $welcome || $demo);
    # the harnesses here, found off the screen's thread: asking each for
    # its version takes seconds, and the screen does not wait for it
    $deck.found = start { harnesses-here() };
    $deck.until-the-person-leaves;
    $t.leave;
    return the-demo-has-ended($log, $told.story.when-it-ends) if $demo;
    say-mission-control-is-left($m, $log);
}

#| The model the screen opens on: the flow, or the view DO_321_VIEW
#| names, with the cursor on work in hand, the run asked for, or the newest.
sub the-model-it-opens-on(Str $focus --> Model) {
    my $m = Model.new;
    $m.scan;
    # the flow: what is next, the agents, the harnesses, what is done.
    # DO_321_VIEW=lines or table opens on a trackline an agent, or a row a run.
    my $want = (%*ENV<DO_321_VIEW> // '').lc;
    $want = 'terrain' if $want eq 'mind';   # the view's first name, still read
    $m.layout = $want eq 'table' | 'lines' | 'terrain' ?? $want !! 'flow';
    # the cursor opens on work in hand, else on the newest thing
    $m.lens.at = $m.visible.first(*.active, :k) // ($m.layout eq 'table' ?? 0 !! ($m.visible.end max 0));
    $m.put-the-lens-on($focus, :or-the-first) if $focus ne '';
    # the screen opens on the runs, as 123 opens on its line; with none
    # yet, on the prompt, where the first is started
    $m.mode = $m.visible ?? 'nav' !! 'input';
    $m;
}

#| The first time Mission Control opens on a machine, or when asked
#| for, the welcome plays first; then the screen is the person's.
sub the-welcome-if-owed(Model $m, $log, Bool $welcome --> WelcomeShow) {
    return WelcomeShow if not $welcome and not welcome-owed();
    my $show = WelcomeShow.new(name => welcome-name(), agents => welcome-agents($m.home));
    welcome-given();
    $log.note(log-welcome($show.still));
    $show;
}

#| The demo for today, or the story named.  With words for Hal ('321 hal
#| ...' where no agent of that name is set up), it says first that this is
#| the demo and why, and Hal leaves on those words as the screen shows.
sub the-demo-it-opens-on(Str $story, Str $hal --> Demo) {
    my $tells = story-named($story) // story-for(Date.today);
    return Demo.open(story => $tells) unless $hal;
    my $told = Demo.open(story => $tells, opening => phrase('deck.the-demo-stands-in-for-hal'));
    $told.send-as-it-shows('hal', $hal);
    $told;
}

#| The person has left the demo: its story's last words, in place of the
#| count of runs still going, since none ever were.
sub the-demo-has-ended($log, Str $when-it-ends --> Int) {
    $log.note(phrase('deck.log-left-the-demo'));
    $log.close;
    say the-demo-is-over($when-it-ends);
    0;
}

sub say-mission-control-is-left(Model $m, $log --> Int) {
    my $live = $m.crew.grep(*.active).elems;
    $log.note(phrase('deck.log-left', still-going => $live));
    $log.close;
    say left-mission-control($live);
    say next-text(phrase('deck.come-back-to-them'), '321 tui') if $live;
    0;
}

#| Mission Control while it is open: the keys taken as they come, the
#| screen handed to an editor and back, what changed noticed, and the
#| screen drawn when it is due, until the person leaves.
my class MissionControlAtWork {
    has Model $.m;
    has $.t;
    has $.log;
    has Channel $.keys;
    has $.found is rw;
    has $.show is rw = WelcomeShow;
    has Bool $.resized is rw = False;
    has Bool $!dirty = True;
    has $!last-draw = 0e0;
    has $!last-tick = now.Num;

    method until-the-person-leaves {
        until $!m.quit {
            if not $!m.harnesses and $!found.status ~~ Kept { $!m.harnesses = $!found.result.List; $!dirty = True }
            # keys first: input never waits for a draw
            self!take-the-keys-waiting;
            last if $!m.quit;
            self!hand-the-screen-to-the-editor if $!m.field.wants-the-editor;
            self!notice-what-changed;
            self!draw-when-it-is-due;
            sleep 0.03;
        }
    }

    #| Every key that has come, as it came, until the person leaves.
    method !take-the-keys-waiting {
        while $!keys.poll -> $k {
            self!take-a-key($k);
            last if $!m.quit;
        }
    }

    #| What the person sees change after a key: the mode, the run, the view, a question.
    method !seen(--> Str) {
        my $c = $!m.selected;
        my $asking = $!m.question.defined ?? " asking: {$!m.question.words}" !! '';
        "mode={$!m.mode} run={$c.defined ?? $c.short !! '-'} view={$!m.filter}" ~ $asking;
    }

    method !take-a-key($k) {
        my ($rows, $cols) = ($!t.rows, $!t.cols);
        my $name = $k.name eq 'char'  ?? 'typed'
                !! $k.name eq 'paste' ?? phrase('deck.a-paste-of', characters => $k.text.chars)
                !!                       $k.name;
        return self!end-the-welcome-with-a-key if $!show.defined;
        my $before = self!seen;
        try {
            handle-key($!m, $k, :page(($rows - 12) max 5));
            CATCH { default {
                $!log.note(phrase('deck.log-error-after-key',
                    :$name, message => .message, backtrace => .backtrace.Str));
                $!m.tell(phrase('deck.that-went-wrong', why => .message.lines.head, log => $!log.path));
            } }
        }
        # a note for fixing is written with the screen as it stood when it was said
        while $!m.pft { write-pft($!m, $!m.pft.shift, $rows, $cols); $!log.note(phrase('deck.log-pft-noted')) }
        my $after = self!seen;
        # a letter typed is logged only when it changed what is shown
        my $changed = $after ne $before;
        my $key = $changed
            ?? phrase('deck.log-key.now-seen', :$name, now-seen => $after)
            !! phrase('deck.log-key', :$name);
        $!log.note($key) if $name ne 'typed' or $changed;
        $!dirty = True;
    }

    #| A key ends the welcome and is spent doing so: it reaches nothing on the screen under it.
    method !end-the-welcome-with-a-key {
        $!show.key;
        $!log.note(phrase('deck.log-welcome-ended-by-a-key', ms => $!show.ms));
        $!show = WelcomeShow;
        .bring-forward with $!m.demo;          # the demo's story does not wait out a welcome nobody is watching
        $!t.invalidate;
        $!dirty = True;
    }

    #| The screen and the keys go to the editor, and come back after.
    method !hand-the-screen-to-the-editor {
        $!m.field.wants-the-editor = False;
        my $ed = editor-command();
        $!log.note(phrase('deck.log-editor', editor => $ed));
        $!t.leave;
        sleep 0.2;
        my $why = edit-draft($!m, -> $f {
            my $p = shell("$ed '{$f.Str.subst("'", "'\\''", :g)}'");
            die phrase('deck.editor-ended-with', editor => $ed, exit-code => $p.exitcode) if $p.exitcode != 0;
        });
        $!t.enter;
        while $!keys.poll { }
        $!t.key-reader($!keys);
        $!t.invalidate;
        $!m.tell($why.defined     ?? phrase('deck.editor-did-not-finish', :$why)
              !! $!m.field.text eq '' ?? phrase('deck.nothing-was-written')
              !!                    phrase('deck.written-enter-sends-it'));
        $!dirty = True;
    }

    #| Whatever changed since the last look marks the screen to be drawn again.
    method !notice-what-changed {
        self!take-the-new-size if $!resized;
        $!dirty = True if $!m.demo and $!m.demo.play(tell => -> $words { $!m.tell($words) });
        for $!m.crew -> $c { $!dirty = True if $c.refresh }
        $!dirty = True if $!m.notice;
        $!dirty = True if sheet-ready($!m);
        # a run started elsewhere shows within two seconds; a run started
        # here is scanned for at once
        if now.Num - $!m.scanned > 2 { my $n = $!m.crew.elems; $!m.scan; $!dirty = True if $!m.crew.elems != $n }
        if now.Num - $!last-tick >= 0.4 {
            $!m.tick++;
            $!last-tick = now.Num;
            # the beat moves while a run works; otherwise only the clock,
            # the flash and the 'ago' words change, once a second at most.
            # An idle screen is not redrawn more often than that
            $!dirty = True if $!m.crew.first(*.active) or $!last-tick.Int != $!last-draw.Int;
        }
        if $!show.defined and $!show.over {
            $!log.note(phrase('deck.log-welcome-played-out'));
            $!show = WelcomeShow;
            $!t.invalidate;
            $!dirty = True;
        }
        $!dirty = True if $!show.defined;
        # the lens's light changes smoothly while it is lit: about twelve frames a second
        $!dirty = True if !$!dirty && now.Num - $!last-draw >= 0.08
            && $!m.selected.defined && lens-light($!m.selected, now.Num) ne '';
    }

    #| The terminal changed size: the screen is drawn again, whole, at the new one.
    method !take-the-new-size {
        $!resized = False;
        $!t.size;
        $!t.invalidate;
        $!dirty = True;
        $!log.note(phrase('deck.log-resized', cols => $!t.cols, rows => $!t.rows));
    }

    #| At most thirty frames a second, and only when something changed.
    method !draw-when-it-is-due {
        return unless $!dirty;
        return unless now.Num - $!last-draw >= 1/30;
        my ($rows, $cols) = ($!t.rows, $!t.cols);
        $!m.now = 0e0;
        try {
            self!draw-a-frame($rows, $cols);
            CATCH { default { self!say-the-screen-could-not-be-drawn($_, $rows, $cols) } }
        }
        $!last-draw = now.Num;
        $!dirty = False;
    }

    #| The welcome while it plays, else the screen and its cursor.
    method !draw-a-frame(Int $rows, Int $cols) {
        # no cursor while the welcome plays: nothing is being typed yet
        return $!t.draw($!show.frame(now.Num, $rows, $cols, { render($!m, $rows, $cols) })) if $!show.defined;
        my $cv = render($!m, $rows, $cols);
        my ($cr, $cc) = cursor-at($!m, $rows, $cols);
        $!t.draw($cv, :cursor-row($cr), :cursor-col($cc));
    }

    #| A welcome that cannot be drawn gives way to the screen.  What went
    #| wrong is said once per message, not thirty times a second.
    method !say-the-screen-could-not-be-drawn($e, Int $rows, Int $cols) {
        $!show = WelcomeShow;
        my $msg = $e.message.lines.head;
        return if $!m.flash.contains($msg);
        $!log.note(phrase('deck.log-error-drawing',
            :$cols, :$rows, message => $e.message, backtrace => $e.backtrace.Str));
        $!m.tell(phrase('deck.screen-could-not-be-drawn', why => $msg, log => $!log.path));
    }
}
