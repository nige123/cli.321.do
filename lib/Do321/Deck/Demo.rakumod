# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Demo;

#| Mission Control as a demo.  '321 tui demo' opens the real screen on a
#| home of its own, made up for the occasion, where a crew is at work
#| and one of them waits on an answer.  Missions move on by themselves;
#| '/start hal ...' sends Hal out, and words to a mission that has ended
#| carry it on.  Nothing here runs an agent, a harness or a model: every
#| event is written from a story (Do321::Deck::Demo::Story), a small
#| 'sleep' stands in for each mission's host, and the home is removed
#| when the person leaves.
#|
#| There are two stories.  Christmas Eve at the North Pole plays in its
#| season, and launch day at a shop for the rest of the year; either
#| can be asked for by its word.

use Do321::JSON;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Deck::Demo::Story;
use Do321::Deck::Demo::ChristmasEve;
use Do321::Deck::Demo::LaunchDay;

#| The story for a day: Christmas Eve from the first of December to
#| Twelfth Night, the sixth of January, and launch day otherwise.
sub story-for(Date $day --> Story) is export {
    my $in-season = $day.month == 12 || ($day.month == 1 && $day.day <= 6);
    $in-season ?? christmas-eve() !! launch-day();
}

#| The story of that word, or Nil where the demo has none.
sub story-named(Str $word) is export {
    given $word {
        when 'christmas' { christmas-eve() }
        when 'launch'    { launch-day() }
        default          { Nil }
    }
}

#| The welcome plays first: the story goes on once Mission Control shows.
constant WELCOME-SECONDS = 13.1e0;

#| A mission asked for before the screen opened leaves this long after
#| it shows, so the person sees it go.
my constant SOON-AFTER-IT-SHOWS = 1.5e0;

my constant CROCKFORD = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

class Demo is export {
    has IO::Path $.home;
    has Story $.story;               # what is told
    has Num $.shows;                 # when Mission Control shows, and the story goes on
    has Str $.opening = '';          # said in place of the story's first line, where the demo stands in for a run
    has @!due;                       # what is still to happen: %( at, mission, what, words )
    has %!mission;                   # id -> %( dir, seq, host )
    has Bool $!told = False;
    has %!was;                       # the settings the demo took over, given back when it closes

    #| A story begun in a home of its own, which this process then uses
    #| for everything: the person's own ~/.321 is not read or written.
    #| With no story named, it is the one for today.
    method open(Num() :$now = now.Num, Story :$story = story-for(Date.today), Str :$opening = '' --> Demo) {
        my $home = $*TMPDIR.add("321-demo-{my-pid()}");
        my $d = self.bless(:$home, :$story, :$opening, shows => $now + WELCOME-SECONDS);
        $d!make-the-home;
        $d!begin(%$_) for $story.under-way;
        $d.play(:now($now));
        $d;
    }

    method !make-the-home {
        private-dir($_) for $!home, $!home.add('runs'), $!home.add('registry'), $!home.add('logs');
        %!was = <DO_321_HOME DO_321_TRUST DO_321_TUI_LOG>.map({ $_ => %*ENV{$_} });
        %*ENV<DO_321_HOME> = $!home.Str;
        %*ENV<DO_321_TRUST> = $!home.add('trust.json').Str;
        %*ENV<DO_321_TUI_LOG> = $!home.add('logs').add('tui.log').Str;
        my $of = $!story.publisher;
        write-atomic($!home.add('trust.json'), encode-json(%( aliases => %( $!story.at-the-windows.map({ $_ => "$of/$_" }) ) )));
        my @agents = $!story.crew.sort(*.key).map({
            %(
                id    => "$of/{.key}",
                name  => .key,
                color => .value<color>,
            )
        });
        write-atomic($!home.add('registry').add('agents.json'), encode-json(%( agents => [ @agents ] )));
    }

    #| Write everything whose time has come.  True when anything was, so
    #| the screen is drawn again; the story's first line is said once
    #| Mission Control shows.
    method play(Num() :$now = now.Num, :&tell --> Bool) {
        my @now = @!due.grep({ .<at> <= $now });
        @!due = @!due.grep({ .<at> > $now });
        self!happen(%$_) for @now.sort(*.<at>);
        if &tell and not $!told and $now >= $!shows {
            $!told = True;
            tell($!opening || $!story.first-line);
        }
        so @now;
    }

    #| A mission the person starts: Hal's, an answer that carries an
    #| ended mission on, or any other, written as 321 would and played
    #| from now.  Returns what launch-run does: the run, and no error.
    method launch(Str $agent, Str $request, RunDir :$follows, *% --> List) {
        my $name = $agent.lc;
        my %part = $!story.part-for($name, so $follows);
        my $id = self!begin(%(
            agent   => $name,
            end     => %part<end>,
            harness => $!story.harness-of($name),
            begins  => now.Num - $!shows,
            :$request,
            steps   => %part<steps>,
            follows => ($follows ?? $follows.id !! ''),
        ));
        self.play;
        (RunDir.new(dir => %!mission{$id}<dir>), Nil);
    }

    #| A mission asked for before the screen opened: '321 hal ...' where
    #| nobody has set up an agent of that name.  It is written as one the
    #| person starts, and leaves a moment after Mission Control shows.
    method send-as-it-shows(Str $agent, Str $request --> Str) {
        my $name = $agent.lc;
        my %part = $!story.part-for($name, False);
        self!begin(%(
            agent   => $name,
            end     => %part<end>,
            harness => $!story.harness-of($name),
            begins  => SOON-AFTER-IT-SHOWS,
            :$request,
            steps   => %part<steps>,
            follows => '',
        ));
    }

    #| The welcome ended before its time, as any key ends it: the story
    #| is brought forward to now, so nobody waits out the rest of it.
    method bring-forward(Num() :$now = now.Num) {
        my $early = $!shows - $now;
        return unless $early > 0;
        $!shows = $now;
        $_<at> -= $early for @!due;
    }

    #| The person has left: every stand-in host is stopped, the
    #| demo's home removed, and the settings it took over given back,
    #| so what 321 writes after (its command log) goes where it always does.
    method close {
        for %!mission.values -> %m { send-signal(%m<host>, 15) if %m<host> }
        remove-tree($!home) if $!home.e;
        for %!was.kv -> $k, $v {
            unless $v.defined { %*ENV{$k}:delete; next }
            %*ENV{$k} = $v;
        }
    }

    # ---- a mission, as 321's files say it

    method !begin(%m --> Str) {
        my $at = $!shows + %m<begins>;
        my $id = run-id($at, %m<end> // '');
        my $dir = $!home.add('runs').add($id);
        private-dir($_) for $dir, $dir.add('inbox');
        %!mission{$id} = %( :$dir, seq => 0, host => stand-in-host() );
        my %agent =
            name        => %m<agent>,
            displayName => %m<agent>.tc,
            byline      => ($!story.crew{%m<agent>}<byline> // ''),
            color       => ($!story.crew{%m<agent>}<color> // '');
        my %run =
            schema     => '321-run/1',
            runId      => $id,
            agent      => %agent,
            request    => %m<request>,
            launchedAt => iso($at),
            workspace  => $!story.workspace;
        %run<follows> = %( runId => %m<follows> ) if %m<follows>;
        write-atomic($dir.add('run.json'), encode-json(%run));
        write-atomic($dir.add('host.json'), encode-json(self!host-of($id)));
        self!plan-the-mission($id, $at, %m);
        $id;
    }

    #| What the mission will do, each at its time in the story: it
    #| begins, then each of its steps.
    method !plan-the-mission(Str $id, $at, %m) {
        @!due.push: %(
            :$at,
            mission => $id,
            what    => 'begin',
            words   => %m<request>,
            harness => %m<harness>,
        );
        for @(%m<steps>) {
            @!due.push: %(
                at      => $at + .[0],
                mission => $id,
                what    => .[1],
                words   => .[2],
            );
        }
    }

    method !host-of(Str $id --> Hash) {
        my $pid = %!mission{$id}<host>;
        %(
            pid        => $pid,
            startTicks => ((proc-stat($pid) // {})<start> // 0),
            bootId     => boot-id(),
        );
    }

    method !happen(%e) {
        my $id = %e<mission>;
        given %e<what> {
            when 'begin' {
                self!event($id, 'host_started', %( request => %e<words> ), %e<at>, :src<host>);
                self!event($id, 'attempt_started', %( attempt => 1 ), %e<at>);
                self!event($id, 'adapter_selected', %( adapter => %e<harness> ), %e<at>);
            }
            when 'say'  { self!event($id, 'progress', %( text => %e<words> ), %e<at>) }
            when 'read' { self!event($id, 'tool_call', %( tool => 'Read', target => %e<words> ), %e<at>) }
            when 'edit' { self!event($id, 'tool_call', %( tool => 'Edit', target => %e<words> ), %e<at>) }
            default     { self!end($id, %e<what>, %e<words>, %e<at>) }
        }
    }

    #| The mission ends as a host ends one: its receipt, then its host goes.
    method !end(Str $id, Str $status, Str $summary, Num() $at) {
        self!event($id, 'receipt', %( :$status, :$summary ), $at, :src<host>);
        write-atomic(%!mission{$id}<dir>.add('receipt.json'), encode-json(%( :$status, :$summary )));
        send-signal(%!mission{$id}<host>, 15) if %!mission{$id}<host>;
        %!mission{$id}<host> = 0;
    }

    method !event(Str $id, Str $kind, %payload, Num() $at, Str :$src = 'run') {
        my $seq = ++%!mission{$id}<seq>;
        %!mission{$id}<dir>.add('events.jsonl').spurt(
            encode-json(%( at => iso($at), :$kind, payload => %payload, :$seq, :$src )) ~ "\n", :append);
        %!mission{$id}<dir>.add('events.jsonl').chmod(0o600);
    }
}

#| A run id as 321 makes one, of the moment it began, ending in a word
#| of the story's where it has one (SYD, KEY) so the short id says what.
my sub run-id(Num() $at, Str $end --> Str) {
    my $ms = ($at * 1000).Int;
    my $time = (^10).reverse.map({ CROCKFORD.substr(($ms +> (5 * $_)) +& 31, 1) }).join;
    my $rest = (^16).map({ CROCKFORD.substr(32.rand.Int, 1) }).join;
    ($time ~ $rest).substr(0, 26 - $end.chars) ~ $end;
}

#| A host that is alive while its mission is: a sleeper, stopped when the mission ends.
my sub stand-in-host(--> Int) {
    my $p = run 'sh', '-c', 'sleep 3600 >/dev/null 2>&1 & echo $!', :out;
    $p.out.slurp(:close).trim.Int;
}

my sub iso(Num() $at --> Str) {
    my $d = DateTime.new($at.Int, :timezone(0));
    sprintf('%sT%02d:%02d:%02dZ', $d.yyyy-mm-dd, $d.hour, $d.minute, $d.whole-second);
}

my sub remove-tree(IO::Path $p) {
    if $p.d and not $p.l { remove-tree($_) for $p.dir; $p.rmdir }
    else { $p.unlink }
}
