unit module Do321::Deck::Actions;

#| What a person can do to the run under the lens, and to the view: the
#| actions its state allows, sending a control, changing the layout or
#| the filter, finding a line, going to a run.

use Do321::Deck::Model;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Run::Host;
use Do321::Run::Host::Stopping;
use Do321::Harness::Names;
use Do321::Run::Words;
use Do321::Deck::Crew;

#| A control nobody acknowledged, a run lost, or one that will not end:
#| the way out is to force it.
sub needs-forcing(Crew $c --> Bool) is export {
    so $c.phase eq 'lost' || $c.live<unswept> || control-note($c).contains('unconfirmed')
        || ($c.phase eq 'stopping' && ($c.live<phase> // '') ne 'ended');
}

#| The view that comes after each, as v and /view go round them.
my constant %NEXT-FILTER =
    all    => 'active',
    active => 'needs',
    needs  => 'all';

sub actions-for(Model $m --> List) is export {
    my $c = $m.selected;
    my @a = $c.defined ?? actions-on-the-run($c) !! ();
    @a.push(an-action('new', 'New run', 'start an agent on something; it keeps going when you leave'));
    my $next = %NEXT-FILTER{$m.filter};
    @a.push(an-action('view', "Show {filter-word($next)}", "the deck shows {filter-word($m.filter)} now"));
    @a.push(an-action('follow', 'Follow live', 'scroll to the newest line and stay there')) if $c.defined;
    @a.push(an-action('quit', 'Leave', 'close Mission Control; every run keeps going'));
    @a.List;
}

#| What can be done to the run under the cursor, by how it stands.
my sub actions-on-the-run(Crew $c --> List) {
    my @a;
    given $c.phase {
        when 'running' {
            @a.push(an-action('hold', 'Hold',
                'ends the current step now and waits; Resume continues the conversation'));
            @a.push(an-action('stop', 'Stop', "ends this run; the others keep running"));
        }
        when 'held' {
            @a.push(an-action('resume', 'Resume', 'continues the conversation where it was held'));
            @a.push(an-action('stop', 'Stop', 'ends this run; the others keep running'));
        }
        when 'queued' {
            @a.push(an-action('go', 'Go now', 'starts it now, ahead of its turn'));
            @a.push(an-action('stop', 'Stop', 'ends it before it starts; nothing will have run'));
        }
        when 'stopping' | 'starting' {
            @a.push(an-action('stop', 'Stop', 'ends this run; the others keep running'));
        }
    }
    if $c.phase eq 'ended' | 'lost' {
        @a.push(an-action('restart', 'Run again',
            'a new run of this request, with its own budget; this one stays as it ended'));
    }
    if needs-forcing($c) {
        @a.push(an-action('force', 'Force stop',
            'stops its host and everything below it, checked by process identity'));
    }
    @a.List;
}

#| An action as the screen offers it: its key, its label and what it does.
my sub an-action(Str $key, Str $label, Str $what --> Hash) {
    %(
        :$key,
        :$label,
        :$what,
    );
}

#| The same thing said at the shell, for a person learning the words:
#| 'CLI: 321 stop K3F'.  Only for what the shell takes word for word
#| (Do321::Run::Words); DO_321_HINTS=0 leaves it out.
sub cli-hint(Str $verb, Crew $c, Str $rest = '' --> Str) is export {
    return '' if (%*ENV<DO_321_HINTS> // '1') eq '0';
    my $w = run-word($verb);
    return '' if !$w.defined || $w.screen-only;
    " · CLI: 321 $verb {$c.short}" ~ ($rest ne '' ?? " $rest" !! '');
}

sub send-control(Model $m, Str $kind) {
    my $c = $m.selected // return;
    my $id = try send-directive($c.rd, $kind,
        :reason("$kind from Mission Control"),
        :client('mission-control'));
    if $! { $m.tell("not sent: {$!.message}"); return }
    $c.sent{$id} = [$kind, now.Num, ''];
    $m.tell("{$kind} requested for {$c.name} {$c.short}" ~ cli-hint($kind, $c));
}

sub do-action(Model $m, Str $key) is export {
    my $c = $m.selected;
    given $key {
        when 'hold'   { send-control($m, 'hold') if $c.defined && $c.phase eq 'running' }
        when 'go'     { send-control($m, 'resume') if $c.defined && $c.phase eq 'queued' }
        when 'resume' { send-control($m, 'resume') if $c.defined && $c.phase eq 'held' }
        when 'stop'        { ask-before-stopping($m, $c) }
        when 'force'       { ask-before-forcing($m, $c) }
        when 'stop-now'    { send-control($m, 'stop') }
        when 'force-now'   { force-it-now($m, $c) }
        when 'restart'     { ask-before-running-again($m, $c) }
        when 'restart-now' { run-it-again-now($m, $c) }
        when 'view' { cycle-filter($m) }
        when 'new'    { $m.mode = 'input'; $m.input = '/start '; $m.cursor = $m.input.chars }
        when 'follow' { .scroll = 0 with $c }
        when 'quit'   { $m.quit = True }
    }
}

#| A stop is asked about first, and the question says who keeps running.
my sub ask-before-stopping(Model $m, $c) {
    return unless $c.defined && $c.active;
    my @others = $m.crew.grep({ .active && .id ne $c.id }).map({ "{.name} {.short}" });
    my $who = @others.head(3).join(', ') ~ (@others > 3 ?? ' and others' !! '');
    my $rest = @others ?? " $who keep{@others == 1 ?? 's' !! ''} running." !! '';
    $m.confirm = ["Stop {$c.name} {$c.short}?$rest", 'stop-now'];
    $m.mode = 'confirm';
}

my sub ask-before-forcing(Model $m, $c) {
    return unless $c.defined;
    $m.confirm = ["Force stop {$c.name} {$c.short}? Its processes are killed, checked by identity.", 'force-now'];
    $m.mode = 'confirm';
}

#| The killing is done off the screen's thread; what came of it is said
#| when it is known.
my sub force-it-now(Model $m, $c) {
    my $rd = $c.rd;
    $m.tell("force stop of {$c.name} {$c.short} in progress");
    start {
        my %f = force-stop($rd);
        $m.tell(%f<done>
            ?? "force stopped {$c.short}: {+@(%f<signalled> // [])} processes signalled"
            !! "not needed: {%f<why>}");
    }
}

my sub ask-before-running-again(Model $m, $c) {
    return unless $c.defined;
    with restart-refusal($c.rd) { $m.tell("not now: $_"); return }
    $m.pick-harness = '';
    $m.pick-more = %();
    $m.confirm = [restart-question($c.rd), 'restart-now'];
    $m.mode = 'confirm';
}

#| The run again, with the harness and whatever more the question named;
#| the lens goes to the new run.
my sub run-it-again-now(Model $m, $c) {
    my ($rd, $err) = restart-run($c.rd,
        :harness($m.pick-harness),
        grant => @($m.pick-more<grant> // []),
        skill => @($m.pick-more<skill> // []));
    $m.pick-more = %();
    with $err { $m.tell("not started: $_"); return }
    $m.filter = 'all';
    $m.scan;
    $m.sel = $m.visible.first({ .id eq $rd.id }, :k) // 0;
    my $on = $m.pick-harness ne '' ?? ' on ' ~ harness-name($m.pick-harness) !! '';
    $m.tell("started {$rd.short}, again of {$c.short}$on; it has its own budget");
}

#| The same runs as a line an agent, or as a table a run; the cursor
#| stays on the run it was on.
sub set-layout(Model $m, Str $layout) is export {
    my $keep = $m.selected;
    $m.zoom = False;
    $m.on-agent = ''; $m.on-harness = '';
    $m.only = '';
    $m.layout = $layout;
    $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
    $m.tell(do given $layout {
        when 'flow'    { 'the flow: agents, harnesses at work, done   the arrows walk it all' }
        when 'lines'   {
            'a line for each agent: done, now, next   ←→ through time   ↑↓ between agents   /view flow, /view table'
        }
        when 'terrain' {
            'operations and steps, and the dossier of the step under the lens'
                ~ '   [enter] why   [o] its report   /view flow'
        }
        default        { 'a row for each run   /view flow, /view lines' }
    });
}

#| The evidence for the run under the cursor, shown or put away.  It is
#| detail: there for a person who wants to look, out of the way otherwise.
sub show-evidence(Model $m) is export {
    $m.evidence = !$m.evidence;
    $m.tell($m.evidence ?? 'the evidence for the job under the cursor' !! 'the evidence is put away');
}

sub cycle-filter(Model $m) is export {
    my $keep = $m.selected;
    $m.filter = %NEXT-FILTER{$m.filter};
    $m.sel = $m.visible.first({ $keep.defined && .id eq $keep.id }, :k) // 0;
    $m.tell("showing {filter-word($m.filter)}: {+$m.visible} of {+$m.crew}");
}

#| Bring the next older line that says what was typed into view; past the
#| oldest, start again from the newest.
sub find-next(Model $m) is export {
    my $c = $m.selected // return;
    my $q = $m.input.trim.lc;
    if $q eq '' { $m.tell('type what to look for'); return }
    my @lines = $c.state.lines;
    my $d = $c.state.dropped;
    my @hits = @lines.grep({ .text.lc.contains($q) }, :k);
    unless @hits { $m.tell("no line of {$c.name} {$c.short} says '{$m.input.trim}'"); return }
    my $from = $c.hit.defined ?? $c.hit - $d !! @lines.elems;
    my @older = @hits.grep(* < $from);
    my $i = @older ?? @older.tail !! @hits.tail;
    $c.hit = $i + $d;
    $c.find-at = $i;
    my $nth = @hits.elems - @hits.first({ $_ == $i }, :k);
    my $again = @older ?? '' !! (@hits > 1 && $from <= @hits.head ?? '; back to the newest' !! '');
    $m.tell("match $nth of {+@hits}, {hhmm(@lines[$i].at)}" ~ $again);
}

#| The run a word names: '' is the one you are on; otherwise its id, or
#| the end of it.  A run the filter hides is shown, rather than refused.
sub pick-run(Model $m, Str $ref --> Crew) is export {
    return $m.selected if $ref eq '';
    my $want = $ref.uc;
    my $c = $m.crew.first({ .id eq $want || .id.ends-with($want) });
    without $c { $m.tell("no run here ends in '$ref'"); return Crew }
    unless $m.visible.first({ .id eq $c.id }) { $m.filter = 'all' }
    $m.sel = $m.visible.first({ .id eq $c.id }, :k) // $m.sel;
    $c;
}
