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

#| The palette: while a line is '/' and a word, the commands it could be
#| stand where the 3 2 1 do, the best nearest the prompt, the lens on one.
sub palette-open(Model $m --> Bool) is export {
    so $m.mode eq 'input'
        && $m.input.starts-with('/')
        && !$m.input.starts-with('//')
        && !$m.input.contains(' ')
        && !$m.input.contains("\n");
}

sub palette(Model $m --> List) is export {
    $m.commands = all-commands(home => $m.home, run-words => run-words())[0].List unless $m.commands;
    find-commands($m.commands, $m.input.substr(1)).List;
}

sub draw-palette(Canvas $cv, Model $m, Int $top, Int $rows, Int $cols) is export {
    my @p = palette($m);
    unless @p {
        $cv.put($top + $rows - 1, 4, "no command here is like '{$m.input}'; /help lists them", 'dim', :max($cols - 6));
        return;
    }
    $m.pick = @p.end if $m.pick > @p.end;
    my $first = ($m.pick - $rows + 1) max 0;
    my $nw = (@p.map({ .name.chars }).max + 1) min 16;
    for ^$rows -> $i {
        my $c = @p[$first + $i] // last;
        my $row = $top + $rows - 1 - $i;
        my $on = $first + $i == $m.pick;
        $cv.put($row, 4, '/' ~ $c.name, $on ?? 'bold+now' !! 'now');
        if $on { $cv.put($row, 3, '❮', 'bold+now'); $cv.put($row, 5 + $c.name.chars, '❯', 'bold+now') }
        my $what = $c.description ~ ($c.kind eq 'agent' && $c.scope ne 'builtin' ?? "  ({$c.scope})" !! '');
        $cv.put($row, 7 + $nw, $what, $on ?? '' !! 'dim', :max(($cols - 8 - $nw) max 0));
    }
}

#| A native command's answer, over the work, until a key is pressed.
sub draw-sheet(Canvas $cv, Model $m, Int $top, Int $bottom, Int $cols) is export {
    for $top ..^ $bottom -> $r { $cv.put($r, 0, ' ' x $cols) }
    my @l = @($m.sheet<lines>).grep({ $_ !~~ /^ \s* $/ || True });
    my $room = $bottom - $top - 1;
    return if $room < 2;
    my $cut = @l.elems > $room;
    @l = @l.head($room - 1) if $cut;
    $cv.put($top + $_, 1, @l[$_], '', :max($cols - 2)) for ^@l;
    my $more = $cut ?? "   all of it: 321 {$m.sheet<words>}" !! '';
    $cv.put($bottom - 1, 1, 'Any key closes this.' ~ $more, 'dim', :max($cols - 2));
}

#| In the operations view, the step under the lens explained in full: why
#| each report was taken or left out (321 operations dossier), or the report it
#| last left (321 reports show).  Read as any native command is, with no
#| model, and shown over the work.
sub terrain-sheet(Model $m, Str $what) is export {
    my $v = $m.terrain // return;
    my @words = $what eq 'report' ?? terrain-report-words($v) !! terrain-why-words($v);
    unless @words {
        $m.tell($what eq 'report' ?? 'this step has left no report yet' !! 'the lens is on no step');
        return;
    }
    my @argv = |mission-argv(), '--plain', |@words;
    my $title = $what eq 'report' ?? 'its report' !! 'why';
    $m.sheet-job = [
        $title,
        @words.join(' '),
        start {
            my $p = run(|@argv, :out, :err);
            my $o = $p.out.slurp(:close);
            my $e = $p.err.slurp(:close);
            $o ~ $e
        },
    ];
    $m.tell("reading {$title}…");
}

#| A native command's answer has come: it goes over the work.
sub sheet-ready(Model $m --> Bool) is export {
    my $j = $m.sheet-job // return False;
    my $st = $j[2].status.Str;
    return False if $st eq 'Planned';
    my $text = $st eq 'Kept' ?? $j[2].result !! "it did not finish: {$j[2].cause.message}";
    $m.sheet = %(
        title => $j[0],
        words => $j[1],
        lines => $text.lines.List,
    );
    $m.sheet-job = Nil;
    .note("sheet {$j[0]}") with $m.log;
    True;
}

#| A slash command that is not a word of this screen: a native one is
#| 321 run for its answer, with no model; an agent one starts a run of
#| the agent, given the command's skills and asking for what it requires,
#| which the trust file grants or refuses as for anyone.
sub slash-run(Model $m, SlashCommand $c, Str $rest) is export {
    my $clear = { $m.input = ''; $m.cursor = 0; $m.pick = 0 };
    if $c.kind eq 'native' {
        my @words = native-argv($c, $rest);
        $clear();
        my @argv = |mission-argv(), '--plain', |@words;
        $m.sheet-job = [
            "/{$c.name}",
            @words.join(' '),
            start {
                my $p = run(|@argv, :out, :err);
                my $o = $p.out.slurp(:close);
                my $e = $p.err.slurp(:close);
                $o ~ $e
            },
        ];
        $m.tell("reading /{$c.name}…");
        return;
    }
    my %i = split-invocation($rest);
    my $here = $m.on-agent ne '' ?? $m.on-agent !! ($m.selected.defined ?? $m.selected.name.lc !! '');
    my ($agent, $why) = agent-for($c, %i<agent>, $here, agents-here());
    with $why { $m.tell($why); return }
    my $harness = '';
    if %i<harness> ne '' {
        my ($name, $no) = check-harness(%i<harness>);
        with $no { $m.tell($no); return }
        $harness = $name;
    }
    $clear();
    $m.tell("starting $agent on /{$c.name}…");
    my ($rd, $err) = launch($m, $agent, render-command($c, %i<args>), :via('mission-control'), :$harness,
        :want($c.requires.List), :skill($c.skills.List), :isolate($c.context eq 'isolated'));
    with $err { $m.tell("not started: $_"); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
    my $asking = $c.requires ?? ", asking for {$c.requires.join(', ')}" !! '';
    $m.tell("started $agent {$rd.short} on /{$c.name}" ~ $asking ~ '; it keeps going when you leave');
}

sub slash-hint(Model $m --> Str) is export {
    my $t = $m.input;
    # an agent being named: who it could be
    if mention($t) -> ($typed, @names, $at) {
        my $p = $at ?? '@' !! '';
        return "no agent here begins '{$p}{$typed}'; 321 agents lists them" unless @names;
        my $then = $typed eq @names[0] ?? 'then what it should do' !! 'Tab completes';
        return "{$p}{@names[0]}   $then" if @names == 1;
        return @names.map({ $p ~ $_ }).join('  ') ~ '   Tab completes';
    }
    return '' unless $t.starts-with('/') && !$t.starts-with('//');
    my $word = $t.substr(1).split(' ', 2)[0];
    # the palette shows the commands; the line under says what the lens is on
    if palette-open($m) {
        my $p = palette($m)[$m.pick] // return "nothing here is like '/{$word}'; Esc closes   /help lists every word";
        my $hint = $p.hint ne '' ?? " {$p.hint}" !! '';
        return "/{$p.name}$hint" ~ '   [↑↓] choose   [tab] complete   [enter] do it   [esc] close';
    }
    if !run-word($word) && $m.commands && command-named($m.commands, $word) -> $p {
        return "/{$p.name}" ~ ($p.hint ne '' ?? " {$p.hint}" !! '') ~ "   {$p.description}   Enter does it";
    }
    my @w = $t.contains(' ') ?? run-words().grep(*.name eq $word) !! run-words-starting($word);
    return "no word starts '/{$word}'; /help lists them" unless @w;
    return @w.map({ '/' ~ .name }).join('  ') ~ '   Tab completes' if @w > 1;
    # on the screen a run left out is the one you are on, and a steer has no run word
    my $usage = @w[0].name eq 'steer' ?? '<words...>' !! @w[0].usage.subst('<run>', '[run]');
    "/{@w[0].name} $usage   {@w[0].what}" ~ ($t.contains(' ') ?? '   Enter does it' !! '   Tab completes');
}

#| Start a run as the person asked: in the demo, one of Christmas Eve's
#| missions, and nothing is run.
sub launch(Model $m, |c --> List) is export { $m.demo ?? $m.demo.launch(|c) !! launch-run(|c) }
