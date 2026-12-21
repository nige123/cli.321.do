# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Line;

#| What a typed line does when Enter is pressed: a slash command, a word
#| that acts on a run, a note to fix something, or words for the agent.

use Do321::Deck::Model;
use Do321::Run::Dir;
use Do321::Run::Host;
use Do321::Harness::Names;
use Do321::Run::Words;
use Do321::CLI::Slash;
use Do321::Deck::Crew;
use Do321::Deck::Input;
use Do321::Deck::Slash;
use Do321::Deck::Actions;
use Do321::Deck::Words;
use Do321::Words;

#| Whether a line is a please-fix-this note: the token pft anywhere in
#| it, a word by itself, in either case, as 123 takes it.
sub is-pft(Str $line --> Bool) is export { so $line ~~ /:i [^ | <-alnum>] 'pft' [<-alnum> | $]/ }

#| A line from the input: a steer, or a run word said as '/word', the same
#| words '321 <word>' takes at the shell (Do321::Run::Words).
sub run-line(Model $m, Str $line) is export {
    # what a person says to a run is theirs: the log keeps the word of a
    # /word and, of anything else, only how long it was
    .note($line.starts-with('/')
        ?? phrase('deck.log-line-word', word => $line.words.head)
        !! phrase('deck.log-line-length', characters => $line.chars)) with $m.log;
    return note-for-fixing($m, $line) if is-pft($line);
    my $said = as-work-for-an-agent-named($line);
    with a-command-not-of-this-screen($m, $said) -> $c {
        my $word = $said.substr(1).words.head // '';
        return slash-run($m, $c, $said.trim.substr(1 + $word.chars).trim);
    }
    my %w = parse-run-line($said);
    with %w<error> { $m.tell($_); return }
    given %w<verb> {
        when 'steer'   { steer-as-said($m, %w<words>) }
        when 'start'   { start-as-said($m, %w) }
        when 'stop' | 'hold' | 'resume' { control-as-said($m, %w, $_) }
        when 'restart' { ask-to-restart($m, %w) }
        when 'attach'  { attach-as-said($m, %w) }
        when 'find'    { find-as-said($m, %w<words>) }
        when 'view'    { clear-the-field($m); view-as-said($m, %w<view>) }
        when 'edit'    { edit-as-said($m, %w<words>) }
        when 'help'    { clear-the-field($m); $m.help = True; .note(phrase('deck.log-help-shown')) with $m.log }
        when 'quit' { $m.quit = True }
    }
}

my sub clear-the-field(Model $m) { $m.input = ''; $m.cursor = 0 }

#| The command a '/word' names when the word is not one of this screen's
#| run words, or Nil.  The commands are read the first time one is asked for.
my sub a-command-not-of-this-screen(Model $m, Str $said) {
    return Nil unless $said.starts-with('/') && !$said.starts-with('//');
    my $word = $said.substr(1).words.head // '';
    return Nil if run-word($word);
    $m.commands = all-commands(home => $m.home, run-words => run-words())[0].List unless $m.commands;
    command-named($m.commands, $word);
}

my sub attach-as-said(Model $m, %w) {
    my $c = pick-run($m, %w<run>) // return;
    clear-the-field($m);
    $m.tell(now-on-the-run($c));
}

#| /find WORDS: the words looked for in the run under the lens.
my sub find-as-said(Model $m, Str $words) {
    return $m.tell(phrase('deck.no-run-is-selected')) unless $m.selected.defined;
    $m.draft = '';
    $m.mode = 'find'; $m.input = $words; $m.cursor = $m.input.chars;
    find-next($m);
}

#| /edit WORDS: the words after it are the draft the editor opens on.
my sub edit-as-said(Model $m, Str $words) {
    $m.input = $words; $m.cursor = $m.input.chars;
    $m.want-editor = True;
}

#| pft: please fix this.  A note for whoever mends 321, kept on this
#| machine with the screen it was said over.  Nothing is sent: not to
#| the run under the cursor, and nowhere else.
my sub note-for-fixing(Model $m, Str $line) {
    $m.pft.push(%( words => $line.trim.subst(/:i ^ '/'? 'pft' <|w> \s*/, '').trim, said => $m.flash ));
    clear-the-field($m);
    return;
}

#| A line that begins by naming an agent here is work for that agent:
#| the same as /start with its name.  Any other line is as it was said.
my sub as-work-for-an-agent-named(Str $line --> Str) {
    if $line.trim ~~ /^ '@' (\S+) \s+ \S / && agents-here().first({ .lc eq $0.Str.lc }) -> $name {
        return "/start $name " ~ $line.trim.split(/\s+/, 2)[1];
    }
    $line;
}

#| Words for the run under the lens: a steer while it works; once it is
#| over, the beginning of the agent's next run.
my sub steer-as-said(Model $m, Str $words) {
    my $c = $m.selected;
    return $m.tell(phrase('deck.no-run-is-selected-start-one')) unless $c.defined;
    unless $c.phase eq 'running' | 'held' | 'starting' | 'queued' {
        # the run is over, so the words begin the agent's next one:
        # same agent, same workspace, its conversation carried on
        return $m.tell(run-has-been-lost($c)) if $c.phase eq 'lost';
        return follow-up($m, $c, $words, { clear-the-field($m) });
    }
    my $id = try send-directive($c.rd, 'steer', :text($words), :client('mission-control'));
    if $! { $m.tell(phrase('deck.not-sent', why => $!.message)); return }
    $c.sent{$id} = ['steer', now.Num, $words];
    clear-the-field($m);
    $c.scroll = 0;
    my $note = $c.phase eq 'queued' ?? phrase('deck.kept-for-its-turn') !! steer-note($c.harness);
    $m.tell($note ~ cli-hint('steer', $c, '<words>'));
}

#| The harness a person named, as 321 knows it: its name, or why not.
#| No name asks for none, and is no reason to stop.
my sub harness-as-said(Str $said --> List) {
    return ('', Str) if $said eq '';
    check-harness($said);
}

my sub start-as-said(Model $m, %w) {
    my ($harness, $why) = harness-as-said(%w<harness>);
    with $why { $m.tell($why); return }
    clear-the-field($m);
    $m.tell(phrase('deck.starting-the-agent', agent => %w<agent>));
    my ($rd, $err) = launch($m, %w<agent>, %w<words>, :via('mission-control'), :$harness,
        :workspace(%w<workspace>), :isolate(%w<isolate>));
    with $err { $m.tell(phrase('deck.not-started', why => $_)); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
    $m.tell(phrase('deck.started-the-agent', agent => %w<agent>, short => $rd.short));
}

#| Stop, hold or resume the run named, or the one under the lens; said
#| of a run it does not fit, it says so and sends nothing.
my sub control-as-said(Model $m, %w, Str $said) {
    my $c = pick-run($m, %w<run>) // return;
    clear-the-field($m);
    my $verb = %w<force> ?? 'force' !! $said;
    if $verb eq 'hold' && $c.phase ne 'running' {
        return $m.tell(nothing-to-hold($c));
    }
    if $verb eq 'resume' && $c.phase eq 'queued' { return do-action($m, 'go') }
    if $verb eq 'resume' && $c.phase ne 'held' { return $m.tell(run-is-not-held($c)) }
    if $verb eq 'stop' && !$c.active { return $m.tell(run-has-already-ended($c)) }
    do-action($m, $verb);
}

#| A run again is asked about first: the question says what it would be
#| given, and the yes is the person's.
my sub ask-to-restart(Model $m, %w) {
    my $c = pick-run($m, %w<run>) // return;
    clear-the-field($m);
    with restart-refusal($c.rd) { $m.tell(phrase('deck.not-now', why => $_)); return }
    my ($harness, $why) = harness-as-said(%w<harness>);
    with $why { $m.tell($why); return }
    $m.pick-harness = $harness;
    $m.pick-more = grant => [ |@(%w<grant> // []) ], skill => [ |@(%w<skill> // []) ];
    $m.confirm = [restart-question($c.rd, :$harness, |$m.pick-more), 'restart-now'];
    $m.mode = 'confirm';
}

#| /view: the next filter, a layout, the evidence, or a filter by name.
my sub view-as-said(Model $m, Str $view) {
    given $view {
        when '' { cycle-filter($m) }
        # mind: what the terrain view was first called, kept so the word still works
        when 'flow' | 'lines' | 'table' | 'terrain' | 'mind' { set-layout($m, $view eq 'mind' ?? 'terrain' !! $view) }
        when 'evidence' { show-evidence($m) }
        default {
            my $keep = $m.selected;
            $m.filter = $view;
            $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
            $m.tell(phrase('deck.showing-so-many',
                view => filter-word($m.filter), shown => +$m.visible,
                of => +$m.crew));
        }
    }
}

#| Words to an agent whose run has ended: a new run of the same agent in
#| the same workspace, going on from the ended run's receipt, so the
#| agent answers with what it did in mind.  No question first: the words
#| are the person's own, the run has its own budget, and no approval
#| carries over.
sub follow-up(Model $m, Crew $c, Str $words, &clear) {
    my %run = $c.run;
    my $name = %run<agent><name> // '';
    return $m.tell(run-names-no-agent($c)) if $name eq '';
    clear();
    $m.tell(phrase('deck.asking-the-agent', agent => $c.display));
    my ($rd, $err) = launch($m, $name, $words, :via('mission-control'), :follows($c.rd),
        :workspace((%run<workspace> // '').Str), :harness(((%run<harness> // {})<requested> // '').Str));
    with $err { $m.tell(phrase('deck.not-asked', why => $_)); return }
    $m.filter = 'all'; $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // $m.sel;
    $m.tell(phrase('deck.goes-on-from',
        agent => $c.display, new-short => $rd.short,
        short => $c.short));
}
