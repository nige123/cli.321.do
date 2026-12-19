unit module Do321::Deck::Terrain;

use Do321::Deck::Terminal;
use Do321::Run::Dir;
use Do321::Learn;
use Do321::Operations;
use Do321::Operations::Schedule;
use Do321::Operations::Sweep;
use Do321::Operations::NeedToKnow;

#| Mission Control's view of the understanding agents work in: the operations
#| of the places in sight, their steps and where each stands, and for the
#| step under the lens its dossier: what was done that it takes
#| in, what is in hand now, what comes next, and at the centre the IZ4 it
#| works under.  Everything shown is read from the files the runtime
#| keeps (operations, reports, digests, pending actions, claims) and the runs
#| it hosts; nothing is estimated but the tokens, and those say so.
#|
#| It is read again at most every two seconds, and a step's dossier only
#| for the step under the lens, so the screen stays quick however much
#| work there is.

constant REFRESH = 2e0;
#| What a person is asked about: an agent waiting on them, or work that failed.
constant NEEDS-YOU = <waits bad>;

#| The places in sight: where the screen was opened, the places with
#| something scheduled, and the places runs on a step are working in.
sub terrain-places(IO::Path $home, @runs = () --> List) is export {
    my @p;
    with place-of($*CWD.Str) { @p.push($_) if $_ ne '' }
    @p.append(scheduled-places($home));
    for @runs -> %run { my $pl = place-of(~(%run<workspace> // '')); @p.push($pl) if %run<step> && $pl ne '' }
    @p.grep({ operations-dir($_).d }).unique.List;
}

#| A step's state, as the screen marks it, from evidence only.
sub step-state(Str $place, %t, %s, @pending, %runs --> Hash) is export {
    with @pending.first({ .<step> eq %s<address> }) -> %p {
        return in-hand-state(%p, %runs);
    }
    if %s<run> {
        my %scheduled = scheduled-state(standing($place, %t, %s));
        return %scheduled if %scheduled;
    }
    my @tr = reports($place, %t<name>, %s<n>.Int);
    return shown-as('open', 'no report yet', '□', 'dim') unless @tr;
    # what it last said, so a step that waits on the person says what it asks
    my %said =
        said   => (@tr.tail<blocked_on> || @tr.tail<blockedOn> || @tr.tail<headline> // ''),
        report => @tr.tail<address>;
    %(|%said, |reported-state(@tr.tail<status>), reports => @tr.elems)
}

#| A state as the screen shows it: its name, its word, its mark and its tone.
my sub shown-as($state, $word, $mark, $tone --> Hash) {
    %(
        :$state,
        :$word,
        :$mark,
        :$tone,
    );
}

#| A step an action is in hand on: the run that has it, and who.
my sub in-hand-state(%p, %runs --> Hash) {
    my %r = %runs{%p<packageId>} // %();
    %(
        |shown-as('running', 'in hand', '▣', 'now'),
        run     => %p<packageId>,
        who     => (%r<agent><name> // ''),
        harness => ((%r<harness> // {})<requested> // ''),
    );
}

#| A scheduled step's standing, and why; empty where the schedule has
#| nothing to say and its reports decide.
my sub scheduled-state(%b --> Hash) {
    my %shown = do given %b<state> {
        when 'due'     { shown-as('due',       'due',             '□', 'wait') }
        when 'waiting' { shown-as('scheduled', 'scheduled',       '◷', 'dim')  }
        when 'blocked' { shown-as('blocked',   'waits on a step', '◫', 'wait') }
        when 'held'    { shown-as('held',      'held',            '◫', 'wait') }
        default        { return %() }
    };
    %(|%shown, why => %b<why>);
}

#| A step's state from the status of its latest report.
my sub reported-state($status --> Hash) {
    given $status {
        when 'completed' | 'done' { return shown-as('done',     'done',         '■', 'ok')   }
        when 'no_change'          { return shown-as('done',     'no change',    '▪', 'ok')   }
        when 'blocked'            { return shown-as('waits',    'waits on you', '◧', 'wait') }
        when 'failed' | 'interrupted' | 'abandoned' | 'lost' {
            return shown-as('bad', $status, '⊠', 'bad');
        }
        when 'stopped'            { return shown-as('stopped',  'stopped',      '⊟', 'dim')  }
        default                   { return shown-as('recorded', $status,        '■', 'dim')  }
    }
}

class TerrainView is export {
    has IO::Path $.home = home-dir();
    has @.rows;            # %( kind => place|operation|step, ... ) in the order drawn
    has Int $.sel is rw = -1;
    has Num $!read-at = 0e0;
    has %!dossier;         # the step under the lens: %( address, at, h )

    method steps(--> List) { @!rows.grep(*<kind> eq 'step').List }
    method selected { $!sel >= 0 ?? (@!rows[$!sel] // Nil) !! Nil }

    #| Read the places again, keeping the lens on the step it was on.
    method refresh(@runs = (), Bool :$force = False) {
        return if !$force && now.Num - $!read-at < REFRESH;
        $!read-at = now.Num;
        my $keep = self.selected ?? self.selected<address> !! '';
        my $keep-place = self.selected ?? self.selected<place> !! '';
        my %runs = @runs.map({ (.<runId> // '') => $_ });
        my @places = terrain-places($!home, @runs);
        my @r;
        for @places -> $p {
            @r.push(place-row($p)) if @places > 1;
            @r.append(rows-of-a-place($p, %runs));
        }
        @!rows = @r;
        my $at = $keep ne ''
            ?? @r.first({ .<kind> eq 'step' && .<address> eq $keep && .<place> eq $keep-place }, :k)
            !! Nil;
        # first sight: what needs the person, then what is in hand
        $!sel = $at
            // @r.first({ .<kind> eq 'step' && .<state> eq any(NEEDS-YOU) }, :k)
            // @r.first({ .<kind> eq 'step' && .<state> eq 'running' }, :k)
            // @r.first(*<kind> eq 'step', :k)
            // -1;
    }

    #| The steps in sight, counted the way a person asks: what is done,
    #| what is in hand, what comes next, and what needs them.
    method glance(--> Hash) {
        my %g =
            done => 0,
            now  => 0,
            next => 0,
            you  => 0;
        for self.steps -> %s {
            given %s<state> {
                when 'done'          { %g<done>++ }
                when 'running'       { %g<now>++ }
                when any(NEEDS-YOU)  { %g<you>++ }
                when 'stopped' | 'recorded' { }
                default              { %g<next>++ }
            }
        }
        %g;
    }

    #| Move the lens to the next or previous step; False at either end.
    method move(Int $d --> Bool) {
        my @at = @!rows.grep(*<kind> eq 'step', :k);
        return False unless @at;
        my $i = (@at.first(* == $!sel, :k) // 0) + $d;
        return False if $i < 0 || $i > @at.end;
        $!sel = @at[$i];
        True;
    }

    #| The dossier of the step under the lens, read again with the rows.
    method dossier(--> Hash) {
        my %s = self.selected // return %();
        return %() unless %s<kind> eq 'step';
        if self!dossier-is-stale(%s) {
            %!dossier =
                address => %s<address>,
                place   => %s<place>,
                at      => now.Num,
                h       => (try need-to-know(%s<place>, %s<address>)) // %( error => 'its dossier could not be read' );
        }
        %!dossier<h>;
    }

    #| Whether the dossier kept is another step's, or has grown old.
    method !dossier-is-stale(%s --> Bool) {
        (%!dossier<address> // '') ne %s<address>
            || (%!dossier<place> // '') ne %s<place>
            || now.Num - (%!dossier<at> // 0) > REFRESH;
    }
}

#| A place's own row, over its operations, where more than one is in sight.
my sub place-row($p --> Hash) {
    %(
        kind  => 'place',
        place => $p,
        name  => $p.IO.basename,
    );
}

#| A place's rows: each operation, the personal ones first, and under it
#| its steps.
my sub rows-of-a-place($p, %runs --> List) {
    my @pend = pending($p);
    my @r;
    for operations($p).sort({ (.<kind> eq 'personal' ?? 0 !! 1), .<name> }) -> %t {
        @r.append(rows-of-an-operation($p, %t, @pend, %runs));
    }
    @r.List;
}

#| An operation's row, and a row for each of its steps with where it stands.
my sub rows-of-an-operation($p, %t, @pend, %runs --> List) {
    my @s = steps($p, %t<name>);
    my %d = latest-digest($p, %t<name>) // %();
    my @r;
    @r.push(%(
        kind      => 'operation',
        place     => $p,
        operation => %t,
        steps     => @s.elems,
        digest    => (%d<address> // ''),
    ));
    for @s -> %s {
        @r.push(%(
            kind      => 'step',
            place     => $p,
            operation => %t,
            step      => %s,
            address   => %s<address>,
            |step-state($p, %t, %s, @pend, %runs),
        ));
    }
    @r.List;
}

my sub short(Str $a --> Str) { $a.subst(/^ 'local/operation/' /, '') }

#| Draw the view: the operations at the left, the dossier of the step under
#| the lens at the right; one over the other on a narrow screen.
sub draw-terrain(Canvas $cv, TerrainView $v, Int $top, Int $bottom, Int $cols, Bool :$nav = False) is export {
    my $wide = $cols >= 110;
    my $lw = $wide ?? (($cols * 0.42).Int min 56) !! $cols;
    my $list-bottom = $wide ?? $bottom !! ($top + (($bottom - $top) * 0.45).Int max $top + 4);
    unless $v.rows {
        draw-how-to-begin($cv, $top, $cols);
        return;
    }
    draw-glance($cv, $v.glance, $top, $lw);
    draw-rows($cv, $v, $top, $list-bottom, $lw, :$nav);
    # the dossier
    my ($hx, $hy, $hw) = $wide ?? ($lw + 2, $top, $cols - $lw - 3) !! (1, $list-bottom + 1, $cols - 2);
    if $wide { $cv.put($_, $lw, '│', $nav ?? 'now' !! 'rule') for $top ..^ $bottom }
    else { $cv.put($list-bottom, 0, '─' x $cols, 'rule') }
    draw-dossier($cv, $v, $hy, $bottom, $hx, $hw);
}

#| With no operation yet, the screen says how to begin one.
my sub draw-how-to-begin(Canvas $cv, Int $top, Int $cols) {
    $cv.put($top + 1, 2,
        'No operations here yet.  A step is where agents leave what they found, for the next to build on:',
        'dim', :max($cols - 3));
    $cv.put($top + 2, 4,
        '321 operations new NAME   then   321 operations step NAME "what it is for"',
        '', :max($cols - 5));
    $cv.put($top + 3, 4,
        '321 --step NAME/1 <agent> <request...>   runs on it, told its dossier',
        'dim', :max($cols - 5));
}

#| At a glance: done, in hand, next, and what needs the person.
my sub draw-glance(Canvas $cv, %g, Int $top, Int $lw) {
    my $gx = $cv.put($top, 1, "■ {%g<done>} done", 'ok');
    $gx = $cv.put($top, $gx + 2, "▣ {%g<now>} in hand", %g<now> ?? 'now' !! 'dim');
    $gx = $cv.put($top, $gx + 2, "□ {%g<next>} next", 'dim');
    my $you = %g<you> ?? "◧ {%g<you>} {%g<you> == 1 ?? 'needs' !! 'need'} you" !! 'nothing needs you';
    $cv.put($top, $gx + 2, $you, %g<you> ?? 'bold+wait' !! 'ok', :max($lw - $gx - 3));
}

#| The list, scrolled to keep the lens in sight.  Past the room, the last
#| row says how many more instead of a step.
my sub draw-rows(Canvas $cv, TerrainView $v, Int $top, Int $list-bottom, Int $lw, Bool :$nav) {
    my $room = $list-bottom - $top - 1;
    my $first = (($v.sel - $room + 2) min ($v.rows.elems - $room)) max 0;
    my $more = $v.rows.elems - $first > $room;
    $room-- if $more;
    for $v.rows.kv -> $i, %r {
        next if $i < $first;
        last if $i - $first >= $room;
        my $y = $top + 1 + $i - $first;
        given %r<kind> {
            when 'place'     { $cv.put($y, 1, %r<name>, 'bold', :max($lw - 2)) }
            when 'operation' { draw-operation-row($cv, $y, %r, $lw) }
            when 'step'      { draw-step-row($cv, $y, %r, $lw, on => $i == $v.sel, :$nav) }
        }
    }
    $cv.put($top + 1 + $room, 3, "↓ {$v.rows.elems - $first - $room} more", 'dim') if $more;
}

#| An operation: its mark, its name, and what it is (or whose), with its digest.
my sub draw-operation-row(Canvas $cv, Int $y, %r, Int $lw) {
    my %t = %r<operation>;
    my $c = $cv.put($y, 1, %t<kind> eq 'personal' ?? '◇ ' !! '◆ ', %t<kind> eq 'personal' ?? 'now' !! 'brand');
    $c = $cv.put($y, $c, %t<name>, 'bold', :max($lw - $c - 1));
    my $what = %t<kind> eq 'personal'
        ?? ((%t<agent> // '') eq %t<name> ?? 'personal' !! "{%t<agent>}'s own")
        !! (%t<title> || '');
    $what ~= ($what ne '' ?? ' · ' !! '') ~ short(%r<digest>) if %r<digest>;
    $cv.put($y, $c + 1, $what, 'dim', :max($lw - $c - 2)) if $what ne '';
}

#| A step: its mark (inside the lens when it is the one in sight), its
#| number and objective, and at the right its state and who has it.
my sub draw-step-row(Canvas $cv, Int $y, %r, Int $lw, Bool :$on, Bool :$nav) {
    my $br = $nav ?? 'bold+now' !! 'dim';
    $cv.put($y, 2, '❮', $br) if $on;
    $cv.put($y, 3, %r<mark>, $on ?? "bold+{%r<tone>}" !! %r<tone>);
    $cv.put($y, 4, '❯', $br) if $on;
    my $c = $cv.put($y, 6, ~%r<step><n>, 'dim');
    my $right = %r<word> ~ (%r<who> ?? " · {%r<who>}" !! '');
    my $rw = text-width($right) min 24;
    $cv.put($y, $c + 1, %r<step><objective>, $on ?? 'bold' !! '', :max($lw - $c - $rw - 3));
    $cv.put($y, $lw - $rw - 1, $right, %r<tone> eq 'dim' ?? 'dim' !! %r<tone>, :max($rw));
}

#| Where the dossier is being written: its column, and the row the next
#| line goes on.
my class Pen {
    has Canvas $.cv;
    has Int $.x;
    has Int $.w;
    has Int $.bottom;
    has Int $.y;

    #| Write a line and move down a row; past the bottom nothing is written.
    method line(Str $text, Str $style = '', Int :$at = $!x) {
        return if $!y >= $!bottom;
        $!cv.put($!y, $at, $text, $style, :max($!x + $!w - $at));
        $!y++;
    }
    method down { $!y++ }
    #| A blank row, where there is room for one.
    method gap { $!y++ if $!y < $!bottom }
}

#| The dossier of the step under the lens, IZ4 at its centre.
sub draw-dossier(Canvas $cv, TerrainView $v, Int $top, Int $bottom, Int $x, Int $w) is export {
    my %s = $v.selected // return;
    return unless %s<kind> eq 'step';
    my %h = $v.dossier;
    my $pen = Pen.new(:$cv, :$x, :$w, :$bottom, y => $top);
    if %h<error> { $pen.line(%h<error>, 'bad'); return }
    write-centre($pen, %s, %h);
    write-done($pen, %h);
    $pen.gap;
    write-now($pen, %s, %h);
    $pen.gap;
    write-next($pen, %h);
    write-left-out($pen, @(%h<omitted>));
}

#| The centre: the intention the action serves, and the promises it is under.
my sub write-centre(Pen $pen, %s, %h) {
    my ($cv, $x, $w, $y) = $pen.cv, $pen.x, $pen.w, $pen.y;
    my $c = $cv.put($y, $x, '◈ ', 'ok');
    $c = $cv.put($y, $c, 'IZ4', 'bold+ok');
    my $promises = %h<core><iz4><file>
        ?? 'the project\'s promises, told whole on every run'
        !! 'no IZ4 in this place: the foundation alone';
    $cv.put($y, $c + 2, $promises, 'dim', :max($x + $w - $c - 2));
    $pen.down;
    $pen.line("for   {%s<step><objective>}", 'bold');
    $pen.line("on    {short(%h<core><operation>)}" ~ (%h<core><title> ne '' ?? " · {%h<core><title>}" !! ''), 'dim');
    $pen.down;
}

#| DONE: what it takes in, and why.
my sub write-done(Pen $pen, %h) {
    my @d = @(%h<done>);
    my $nd = @d.grep({ .<kind> }).elems;
    my $digests = $nd ?? " and {$nd == 1 ?? 'a digest' !! "$nd digests"}" !! '';
    my $reports = "DONE  {@d.elems - $nd} of {%h<considered>} reports";
    $pen.line($reports ~ $digests ~ " · {%h<tokens>} tokens, an estimate", 'ok');
    write-done-item($pen, $_) for @d.head(6);
    $pen.line("  … {@d.elems - 6} more", 'dim') if @d > 6;
    $pen.line('  nothing earlier bears on it', 'dim') unless @d;
}

#| One thing taken in: a mark for its kind, its address, why, and its first line.
my sub write-done-item(Pen $pen, %d) {
    my ($cv, $y) = $pen.cv, $pen.y;
    my $mark = %d<kind> ?? '◆' !! %d<mandatory> ?? '■' !! '▪';
    my $k = $cv.put($y, $pen.x + 1, $mark, %d<kind> ?? 'brand' !! 'ok');
    $k = $cv.put($y, $k + 1, short(%d<address>), 'bold', :max(18));
    $k = $cv.put($y, $k + 1, %d<why>.subst('-', ' '), 'dim', :max(10));
    $pen.line(%d<text>.lines.head.subst(/ \s* '[' <-[\]]>* ']' $/, ''), at => $k + 1);
}

#| NOW: the action in hand on it, and what else is in flight here.
my sub write-now(Pen $pen, %s, %h) {
    $pen.line('NOW', 'now');
    if %s<state> eq 'running' {
        my $on = %s<harness> ?? " on {%s<harness>}" !! '';
        $pen.line("  ▣ {%s<who> || 'a run'} {(%s<run> // '').substr(*-3)}" ~ $on ~ ', in hand', 'now');
    }
    else {
        $pen.line("  {%s<mark>} {%s<word>}" ~ (%s<why> ?? ": {%s<why>}" !! ''), %s<tone> eq 'dim' ?? 'dim' !! %s<tone>);
    }
    # what needs the person, in the step's own last words, and where they are
    if %s<state> eq any(NEEDS-YOU) && %s<said> {
        $pen.line("    {%s<state> eq 'waits' ?? 'asks' !! 'said'}: {%s<said>}", 'bold');
        $pen.line("    o opens {short(%s<report>)}", 'dim');
    }
    my @f = @(%h<now><inFlight>);
    $pen.line("  also in flight here: {@f.map({ short(.<step>) }).join(', ')}", 'dim') if @f;
}

#| NEXT: what waits on it and what was left open; care is not authority.
my sub write-next(Pen $pen, %h) {
    my @n = @(%h<next>);
    $pen.line('NEXT' ~ (@n ?? '   to understand, not to do unless asked' !! ''), 'wait');
    $pen.line("  {.<text>}", .<why>.starts-with('waits') ?? '' !! 'dim') for @n.head(4);
    $pen.line("  … {@n.elems - 4} more", 'dim') if @n > 4;
    $pen.line('  nothing waits on it', 'dim') unless @n;
}

#| How much was left out, counted by why, where two rows are free for it.
my sub write-left-out(Pen $pen, @o) {
    return unless @o && $pen.y < $pen.bottom - 1;
    $pen.down;
    my %by;
    %by{left-out-because(.<why>)}++ for @o;
    $pen.line("left out {@o.elems}: {%by.sort.map({ "{.value} {.key}" }).join(', ')}", 'dim');
}

#| Why a thing was left out of a dossier, in the screen's words.
my sub left-out-because($why --> Str) {
    return 'in a digest' if $why.starts-with('in the digest');
    return 'superseded'  if $why.starts-with('superseded');
    'over the budget';
}

#| Where the lens is, said as the command that shows it in full.
sub terrain-why-words(TerrainView $v --> List) is export {
    my %s = $v.selected // return ();
    return () unless %s<kind> eq 'step';
    ('--workspace', %s<place>, 'operations', 'dossier', short(%s<address>));
}

#| The latest report of the step under the lens, as the command that shows it.
sub terrain-report-words(TerrainView $v --> List) is export {
    my %s = $v.selected // return ();
    return () unless %s<kind> eq 'step';
    my @t = reports(%s<place>, %s<operation><name>, %s<step><n>.Int);
    return () unless @t;
    ('--workspace', %s<place>, 'reports', 'show', short(@t.tail<address>));
}
