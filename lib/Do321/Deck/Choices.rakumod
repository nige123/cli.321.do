# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Choices;

#| The 3 2 1: what can be done about the run under the lens, counted
#| down to the prompt, with 1 the first thing offered.

use Do321::Deck::Model;
use Do321::Sys;
use Do321::Deck::Terminal;
use Do321::Deck::Crew;
use Do321::Deck::Flow;
use Do321::Deck::Input;
use Do321::Deck::Actions;
use Do321::Deck::Line;
use Do321::Deck::Words;
use Do321::Words;

#| The rows kept for the 3 2 1: three, always, so nothing moves as the
#| cursor goes from run to run, and on a tall screen an empty row under
#| them, as 123 has.  None on the strip, nor while a question or a find
#| has the keys.
sub choice-rows(Model $m, Int $rows, Int $cols --> Int) is export {
    is-strip($rows, $cols) || $m.mode eq 'confirm' | 'find' ?? 0 !! $rows >= 30 ?? 4 !! 3;
}

sub draw-choices(Canvas $cv, Model $m, Int $top, Int $rows, Int $cols) is export {
    my @c = choices-for($m);
    # the words begin in one column, a little past the longest choice
    my $at = 4 + 4 + (@c.map({ text-width(.<label>) }).max // 0) + 3;
    for @c.kv -> $i, %c {
        my $n = $i + 1;
        my $row = $top + 3 - $n;
        my $on = $m.mode eq 'choice' && $m.lit == $n;
        # the lens about the choice's number, as 123 draws it: 1. is ❮1❯
        # while the arrows are on it, its bracket where the point was
        $cv.put($row, 4, "$n.  {%c<label>}", $on ?? 'now' !! '', :max($cols - 6));
        if $on { $cv.put($row, 3, '❮', 'bold+now'); $cv.put($row, 5, '❯', 'bold+now') }
        my $word = (%c<word> // %c<type> // '').trim;
        $cv.put($row, $at, $word, 'dim') if $word ne '' and $at + text-width($word) < $cols - 1;
    }
}

#| The 3 2 1 for the run under the cursor: at most three things, the
#| first the likeliest.  Each is a word run as if typed at the prompt
#| (word), words begun at the prompt for the person to finish (type), or
#| something that only shows (act).  What a word sends is as careful as
#| when it is typed: a stop or a run again still asks first.
sub choices-for(Model $m --> List) is export {
    return choices-for-an-agent($m) if $m.layout eq 'flow' and $m.lens.is-on-an-agent;
    my $c = $m.selected;
    return (%( label => phrase('deck.start-an-agent-on-something'), type => '/start ' ),).List unless $c.defined;
    RunChoices.new(:$m, :$c).three;
}

#| In the flow, with the lens on an agent: its runs alone or everyone's,
#| and something new for it.
my sub choices-for-an-agent(Model $m --> List) {
    my $who = $m.crew.first({ .name eq $m.lens.agent });
    my $n = $who.defined ?? $who.display !! $m.lens.agent;
    (
        $m.lens.only eq $m.lens.agent
            ?? %( label => phrase('deck.every-agents-runs'), act => 'all' )
            !! %(label => phrase('deck.only-their-runs', agent => $n),
                act => 'only'),
        %(label => phrase('deck.start-them-on-something', agent => $n),
            type => "/start {$m.lens.agent.lc} "),
    ).List;
}

#| What can be offered for one run: each thing by name, and which three
#| fit how the run stands.
my class RunChoices {
    has Model $.m;
    has Crew $.c;

    method watch {
        return %( label => phrase('deck.back-to-every-line'), act => 'unzoom' ) if $!m.lens.zoom;
        %(label => phrase('deck.watch-them-alone', agent => $!c.display),
            act => 'zoom');
    }
    method look {
        return %( label => phrase('deck.put-the-evidence-away'), act => 'evidence' ) if $!m.evidence;
        %( label => phrase('deck.see-the-evidence'), act => 'evidence' );
    }
    method stop  { %( label => phrase('deck.stop-it'), word => '/stop' ) }
    method again { %( label => phrase('deck.run-it-again'), word => '/restart' ) }
    method force { %( label => phrase('deck.force-stop-it'), act => 'force' ) }
    method anew  {
        %(label => phrase('deck.start-them-on-something-new', agent => $!c.display),
            type => "/start {$!c.name.lc} ")
    }
    method answer {
        %(label => phrase('deck.answer-them', agent => $!c.display),
            type => '')
    }
    method more   {
        %(label => phrase('deck.ask-them-for-more', agent => $!c.display),
            type => '')
    }

    #| A control nobody acknowledged, a run lost, or one that will not
    #| end: the way out is to force it.
    method must-be-forced(--> Bool) { needs-forcing($!c) }

    method three(--> List) {
        my @a = self.for-its-phase;
        # a control nobody acknowledged: the way out leads
        @a = (self.force, |@a).head(3) if self.must-be-forced and not @a.first({ (.<act> // '') eq 'force' });
        @a.head(3).List;
    }

    method for-its-phase(--> List) {
        given $!c.phase {
            when 'running'  { (self.watch, %( label => phrase('deck.hold-it'), word => '/hold' ), self.stop) }
            when 'held'     { (%( label => phrase('deck.carry-on'), word => '/resume' ), self.stop, self.watch) }
            when 'queued'   { (%( label => phrase('deck.start-it-now'), word => '/resume' ), self.stop, self.watch) }
            when 'starting' { (self.watch, self.stop, self.look) }
            when 'stopping' {
                self.must-be-forced ?? (self.force, self.watch, self.look) !! (self.watch, self.look, self.anew)
            }
            when 'lost'     { (self.again, self.look, self.force) }
            default         { self.for-how-it-ended }
        }
    }

    method for-how-it-ended(--> List) {
        given $!c.outcome {
            when 'blocked'            { self.for-a-blocked-run }
            when 'done' | 'no_change' { (self.look, self.more, self.again) }
            when 'stopped'            { (self.again, self.look, self.anew) }
            default                   { (self.again, self.look, (self.must-be-forced ?? self.force !! self.anew)) }
        }
    }

    #| It said what it needs: a person may run it again with that, and
    #| nothing else.
    method for-a-blocked-run(--> List) {
        my %a = $!c.asks;
        return (self.answer, self.look, self.again) if not %a<grant> and not %a<skill>;
        my @more = (|@(%a<grant>), |@(%a<skill>));
        my $grants = @(%a<grant>).map({ " --grant $_" }).join;
        my $skills = @(%a<skill>).map({ " --skill $_" }).join;
        my $word = '/restart' ~ $grants ~ $skills;
        (%(label => phrase('deck.run-it-again-with', more => @more.join(', ')),
            word => $word),
            self.answer, self.look);
    }
}

#| Do one of the 3 2 1.  Returns False when there is no such choice.
sub do-choice(Model $m, Int $n --> Bool) is export {
    my %c = choices-for($m)[$n - 1] // return False;
    my $c = $m.selected;
    my $back = $m.mode eq 'nav' ?? 'nav' !! 'input';
    $m.lit = 0;
    .note(phrase('deck.log-choice', :$n, label => %c<label>)) with $m.log;
    with %c<type> {
        $m.mode = 'input';
        $m.field.put($_);
        $m.tell($_ eq '' ?? phrase('deck.say-it-to', agent => $c.display) !! phrase('deck.say-what-it-should-do'));
        return True;
    }
    $m.mode = $back;
    with %c<word> { run-line($m, $_); return True }
    given %c<act> {
        when 'zoom'     { $m.lens.zoom = True; $m.tell(watching-it-alone($c)) }
        when 'unzoom'   { $m.lens.zoom = False }
        when 'evidence' { show-evidence($m) }
        when 'force'    { do-action($m, 'force') }
        when 'only' {
            $m.lens.only = $m.lens.agent;
            flow-go($m, "agent:{$m.lens.agent}");
            $m.tell(phrase('deck.their-runs-alone', agent => $m.lens.only));
        }
        when 'all'      {
            $m.lens.only = ''; flow-go($m, "agent:{$m.lens.agent}"); $m.tell(phrase('deck.every-agents-runs-again'))
        }
    }
    True;
}
