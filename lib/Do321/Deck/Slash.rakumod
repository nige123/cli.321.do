# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Slash;

#| Slash commands on the screen: the palette that opens when a line
#| begins with '/', the hint under it, running the chosen word, and the
#| sheet a native command's answer is shown on.

use Do321::Deck::Model;
use Do321::Sys;
use Do321::Run::Host;
use Do321::Deck::Terminal;
use Do321::Harness::Names;
use Do321::Run::Words;
use Do321::CLI::Slash;
use Do321::Deck::Terrain;
use Do321::Deck::Input;
use Do321::Deck::Words;
use Do321::Words;

#| The palette: while a line is '/' and a word, the commands it could be
#| stand where the 3 2 1 do, the best nearest the prompt, the lens on one.
sub palette-open(Model $m --> Bool) is export {
    my $typed = $m.field.text;
    so $m.mode eq 'input'
        && $typed.starts-with('/')
        && !$typed.starts-with('//')
        && !$typed.contains(' ')
        && !$typed.contains("\n");
}

#| The commands the palette shows: those like what is typed after the '/'.
sub palette(Model $m --> List) is export { $m.palette.like($m.field.text.substr(1)) }

sub draw-palette(Canvas $cv, Model $m, Int $top, Int $rows, Int $cols) is export {
    my @p = palette($m);
    unless @p {
        $cv.put($top + $rows - 1, 4, phrase('deck.no-command-is-like', typed => $m.field.text), 'dim', :max($cols - 6));
        return;
    }
    $m.palette.pick = @p.end if $m.palette.pick > @p.end;
    my $first = ($m.palette.pick - $rows + 1) max 0;
    my $nw = (@p.map({ .name.chars }).max + 1) min 16;
    for ^$rows -> $i {
        my $c = @p[$first + $i] // last;
        my $row = $top + $rows - 1 - $i;
        my $on = $first + $i == $m.palette.pick;
        $cv.put($row, 4, '/' ~ $c.name, $on ?? 'bold+now' !! 'now');
        if $on { $cv.put($row, 3, '❮', 'bold+now'); $cv.put($row, 5 + $c.name.chars, '❯', 'bold+now') }
        my $what = $c.description ~ ($c.kind eq 'agent' && $c.scope ne 'builtin' ?? "  ({$c.scope})" !! '');
        $cv.put($row, 7 + $nw, $what, $on ?? '' !! 'dim', :max(($cols - 8 - $nw) max 0));
    }
}

#| A native command's answer, over the work, until a key is pressed.
sub draw-sheet(Canvas $cv, Model $m, Int $top, Int $bottom, Int $cols) is export {
    for $top ..^ $bottom -> $r { $cv.put($r, 0, ' ' x $cols) }
    my @l = @($m.over.sheet<lines>).grep({ $_ !~~ /^ \s* $/ || True });
    my $room = $bottom - $top - 1;
    return if $room < 2;
    my $cut = @l.elems > $room;
    @l = @l.head($room - 1) if $cut;
    $cv.put($top + $_, 1, @l[$_], '', :max($cols - 2)) for ^@l;
    my $more = $cut ?? phrase('deck.all-of-it-at-the-shell', words => $m.over.sheet<words>) !! '';
    $cv.put($bottom - 1, 1, phrase('deck.any-key-closes-this') ~ $more, 'dim', :max($cols - 2));
}

#| In the operations view, the step under the lens explained in full: why
#| each report was taken or left out (321 operations dossier), or the report it
#| last left (321 reports show).  Read as any native command is, with no
#| model, and shown over the work.
sub terrain-sheet(Model $m, Str $what) is export {
    my $v = $m.terrain // return;
    my @words = $what eq 'report' ?? terrain-report-words($v) !! terrain-why-words($v);
    unless @words {
        $m.tell($what eq 'report' ?? phrase('deck.no-report-from-this-step') !! phrase('deck.the-lens-is-on-no-step'));
        return;
    }
    my @argv = |mission-argv(), '--plain', |@words;
    my $title = $what eq 'report' ?? phrase('deck.its-report-title') !! phrase('deck.why-title');
    $m.over.read($title, @words.join(' '), @argv);
    $m.tell(phrase('deck.reading-it', :$title));
}

#| A native command's answer has come: it goes over the work.
sub sheet-ready(Model $m --> Bool) is export {
    my $title = $m.over.put-up-what-was-read // return False;
    .note(phrase('deck.log-sheet', :$title)) with $m.log;
    True;
}

#| A slash command that is not a word of this screen: a native one is
#| 321 run for its answer, with no model; an agent one starts a run of
#| the agent, given the command's skills and asking for what it requires,
#| which the trust file grants or refuses as for anyone.
sub slash-run(Model $m, SlashCommand $c, Str $rest) is export {
    my $clear = { $m.field.clear; $m.palette.back-to-the-best };
    if $c.kind eq 'native' {
        my @words = native-argv($c, $rest);
        $clear();
        my @argv = |mission-argv(), '--plain', |@words;
        $m.over.read("/{$c.name}", @words.join(' '), @argv);
        $m.tell(phrase('deck.reading-it', title => "/{$c.name}"));
        return;
    }
    my %i = split-invocation($rest);
    my $here = $m.lens.is-on-an-agent ?? $m.lens.agent !! ($m.selected.defined ?? $m.selected.name.lc !! '');
    my ($agent, $why) = agent-for($c, %i<agent>, $here, agents-here());
    with $why { $m.tell($why); return }
    my $harness = '';
    if %i<harness> ne '' {
        my ($name, $no) = check-harness(%i<harness>);
        with $no { $m.tell($no); return }
        $harness = $name;
    }
    $clear();
    $m.tell(phrase('deck.starting-on-the-command', :$agent, command => $c.name));
    my ($rd, $err) = launch($m, $agent, render-command($c, %i<args>), :via('mission-control'), :$harness,
        :want($c.requires.List), :skill($c.skills.List), :isolate($c.context eq 'isolated'));
    with $err { $m.tell(phrase('deck.not-started', why => $_)); return }
    $m.show-the-new-run($rd.id);
    $m.tell(started-on-the-command($agent, $rd.short, $c.name, $c.requires));
}

sub slash-hint(Model $m --> Str) is export {
    my $t = $m.field.text;
    # an agent being named: who it could be
    if mention($t) -> ($typed, @names, $at) {
        my $p = $at ?? '@' !! '';
        return phrase('deck.no-agent-begins', typed => $p ~ $typed) unless @names;
        my $then = $typed eq @names[0] ?? phrase('deck.then-what-it-should-do') !! phrase('deck.tab-completes');
        return "{$p}{@names[0]}   $then" if @names == 1;
        return @names.map({ $p ~ $_ }).join('  ') ~ '   ' ~ phrase('deck.tab-completes');
    }
    return '' unless $t.starts-with('/');
    return '' if $t.starts-with('//');
    my $word = $t.substr(1).split(' ', 2)[0];
    # the palette shows the commands; the line under says what the lens is on
    if palette-open($m) {
        my $p = palette($m)[$m.palette.pick] // return phrase('deck.nothing-is-like', :$word);
        my $hint = $p.hint ne '' ?? " {$p.hint}" !! '';
        return "/{$p.name}$hint" ~ phrase('deck.palette-keys');
    }
    if not run-word($word) and $m.palette.has-read-them and $m.palette.named($word) -> $p {
        return "/{$p.name}" ~ ($p.hint ne '' ?? " {$p.hint}" !! '')
            ~ "   {$p.description}   " ~ phrase('deck.enter-does-it');
    }
    my @w = $t.contains(' ') ?? run-words().grep(*.name eq $word) !! run-words-starting($word);
    return phrase('deck.no-word-starts', :$word) unless @w;
    return @w.map({ '/' ~ .name }).join('  ') ~ '   ' ~ phrase('deck.tab-completes') if @w > 1;
    # on the screen a run left out is the one you are on, and a steer has no run word
    my $usage = @w[0].name eq 'steer' ?? '<words...>' !! @w[0].usage.subst('<run>', '[run]');
    "/{@w[0].name} $usage   {@w[0].what}" ~ '   ' ~ ($t.contains(' ')
        ?? phrase('deck.enter-does-it')
        !! phrase('deck.tab-completes'));
}

#| Start a run as the person asked: in the demo, one of its story's
#| missions, and nothing is run.
sub launch(Model $m, |c --> List) is export { $m.demo ?? $m.demo.launch(|c) !! launch-run(|c) }
