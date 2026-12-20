# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Demo;

#| Christmas Eve at the North Pole: Mission Control as a demo, for the
#| Raku advent calendar.  '321 tui demo' opens the real screen on a home
#| of its own, made up for the evening, where the reindeer are out
#| delivering and Comet waits on an answer.  Missions move on by
#| themselves; '/start hal ...' sends Hal to light the way, and words
#| to a mission that has ended carry it on.  Nothing here runs an agent,
#| a harness or a model: every event is written from the story below, a
#| small 'sleep' stands in for each mission's host, and the home is
#| removed when the person leaves.  A seasonal thing, meant to be taken
#| out after the advent.

use Do321::JSON;
use Do321::Sys;
use Do321::Run::Dir;

#| The reindeer, their colours and the words each is known by.  Hal
#| leads, and lights the way.
my constant %REINDEER =
    hal    => %(
        color  => '#ff4d4d',
        byline => 'reads the route, lights the way',
    ),
    dasher => %(
        color  => '#e8b04b',
        byline => 'the dashing deliverer',
    ),
    dancer => %(
        color  => '#c678dd',
        byline => 'double-checks the list',
    ),
    vixen  => %(
        color  => '#56b6c2',
        byline => 'wraps with vim',
    ),
    comet  => %(
        color  => '#98c379',
        byline => 'covers the far side of the world',
    ),
    cupid  => %(
        color  => '#ff7eb6',
        byline => 'cares for every chimney',
    ),
    donner => %(
        color  => '#d19a66',
        byline => 'does the north',
    );

#| The six the welcome names at the rockets' windows.
my constant @CREW = <comet cupid dancer dasher hal vixen>;

#| The evening: each mission, when it began (seconds from the moment
#| Mission Control shows; before that is the evening so far) and what it
#| does after, as [seconds from its start, what, words].
my constant @EVENING =
    %(
        agent   => 'dancer',
        end     => 'NCE',
        harness => 'claude_code',
        begins  => -2400,
        request => 'check the naughty and nice list twice',
        steps   => (
            (100, 'read',      'nice-list.csv'),
            (400, 'say',       'checked once; checking it twice'),
            (550, 'completed', 'checked twice: 1.9 billion nice, 3 naughty (all on appeal)'),
        ),
    ),
    %(
        agent   => 'cupid',
        end     => 'TKY',
        harness => 'codex',
        begins  => -2000,
        request => 'deliver presents to Tokyo',
        steps   => (
            (500, 'say',       'over Shibuya, rooftops all lit'),
            (750, 'completed', 'delivered: 2.1 million presents under 2.1 million trees'),
        ),
    ),
    %(
        agent   => 'comet',
        end     => 'SYD',
        harness => 'gemini',
        begins  => -1100,
        request => 'deliver presents to Sydney',
        steps   => (
            (300, 'say',     'over the Harbour Bridge'),
            (450, 'blocked', 'no chimney at 42 Wallaby Way: which way in?'),
        ),
    ),
    %(
        agent   => 'dasher',
        end     => 'WC2',
        harness => 'claude_code',
        begins  => -900,
        request => 'deliver presents to London',
        steps   => (
            ( 50, 'read',      'chimneys/london.json'),
            (780, 'say',       'over Hampstead: 1,206 chimneys to go'),
            (906, 'say',       'over Camden: 412 chimneys to go'),
            (914, 'completed', 'delivered: 8.9 million stockings filled in London'),
        ),
    ),
    %(
        agent   => 'vixen',
        end     => 'WRP',
        harness => 'codex',
        begins  => -700,
        request => 'wrap the last 4,000 presents',
        steps   => (
            (400, 'edit',      'presents.csv'),
            (610, 'say',       'wrapped 3,412 of 4,000'),
            (708, 'say',       'wrapped 3,780 of 4,000'),
            (718, 'say',       'wrapped 4,000 of 4,000: bows on'),
            (721, 'completed', 'all 4,000 wrapped, bows on'),
        ),
    ),
    %(
        agent   => 'donner',
        end     => 'KEF',
        harness => 'gemini',
        begins  => -400,
        request => 'deliver presents to Reykjavik',
        steps   => (
            (340, 'say',       'loading the sleigh'),
            (418, 'say',       'over Hallgrímskirkja: 96,000 stockings to go'),
            (430, 'completed', 'delivered: every stocking in Reykjavik'),
        ),
    );

#| What a mission the person starts does: Hal's, Comet's answer, and any other.
my constant @HAL =
    (2,  'say',       'nose on full beam'),
    (4,  'read',      'fog-map.json'),
    (7,  'say',       'the fog is lifting over Rovaniemi'),
    (10, 'say',       'every sleigh is through the fog'),
    (12, 'completed', 'lit the way: every sleigh home before dawn');
my constant @COMET-ANSWERED =
    (2,  'say',       'in by the front door'),
    (5,  'say',       'carrots on the step, presents under the tree'),
    (7,  'completed', 'delivered to Sydney: front door, carrots on the step');
my constant @ANY-OTHER =
    (2,  'say',       'loading the sleigh'),
    (5,  'say',       'over the rooftops'),
    (8,  'completed', 'done, with a jingle');

#| The welcome plays first: the evening goes on once Mission Control shows.
constant WELCOME-SECONDS = 13.1e0;

my constant CROCKFORD = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

class Demo is export {
    has IO::Path $.home;
    has Num $.shows;                 # when Mission Control shows, and the evening goes on
    has @!due;                       # what is still to happen: %( at, mission, what, words )
    has %!mission;                   # id -> %( dir, seq, host )
    has Bool $!told = False;
    has %!was;                       # the settings the evening took over, given back when it closes

    #| A new evening in a home of its own, which this process then uses
    #| for everything: the person's own ~/.321 is not read or written.
    method open(Num() :$now = now.Num --> Demo) {
        my $home = $*TMPDIR.add("321-demo-{my-pid()}");
        my $d = self.bless(:$home, shows => $now + WELCOME-SECONDS);
        $d!make-the-home;
        $d!begin(%$_) for @EVENING;
        $d.play(:now($now));
        $d;
    }

    method !make-the-home {
        private-dir($_) for $!home, $!home.add('runs'), $!home.add('registry'), $!home.add('logs');
        %!was = <DO_321_HOME DO_321_TRUST DO_321_TUI_LOG>.map({ $_ => %*ENV{$_} });
        %*ENV<DO_321_HOME> = $!home.Str;
        %*ENV<DO_321_TRUST> = $!home.add('trust.json').Str;
        %*ENV<DO_321_TUI_LOG> = $!home.add('logs').add('tui.log').Str;
        write-atomic($!home.add('trust.json'), encode-json(%( aliases => %( @CREW.map({ $_ => "north.pole/$_" }) ) )));
        my @agents = %REINDEER.sort(*.key).map({
            %(
                id    => "north.pole/{.key}",
                name  => .key,
                color => .value<color>,
            )
        });
        write-atomic($!home.add('registry').add('agents.json'), encode-json(%( agents => [ @agents ] )));
    }

    #| Write everything whose time has come.  True when anything was, so
    #| the screen is drawn again; the evening's first line is said once
    #| Mission Control shows.
    method play(Num() :$now = now.Num, :&tell --> Bool) {
        my @now = @!due.grep({ .<at> <= $now });
        @!due = @!due.grep({ .<at> > $now });
        self!happen(%$_) for @now.sort(*.<at>);
        if &tell && !$!told && $now >= $!shows {
            $!told = True;
            tell('Christmas Eve, a demo: no agent runs here. Try /start hal light the way through the fog');
        }
        so @now;
    }

    #| A mission the person starts: Hal's, an answer that carries an
    #| ended mission on, or any other, written as 321 would and played
    #| from now.  Returns what launch-run does: the run, and no error.
    method launch(Str $agent, Str $request, RunDir :$follows, *% --> List) {
        my $name = $agent.lc;
        my $answers = so $follows;
        my $id = self!begin(%(
            agent   => $name,
            end     => ends-in($name, $answers),
            harness => ($name eq 'comet' ?? 'gemini' !! 'claude_code'),
            begins  => now.Num - $!shows,
            :$request,
            steps   => what-it-does($name, $answers),
            follows => ($follows ?? $follows.id !! ''),
        ));
        self.play;
        (RunDir.new(dir => %!mission{$id}<dir>), Nil);
    }

    #| The person has left: every stand-in host is stopped, the
    #| evening's home removed, and the settings it took over given back,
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
            byline      => (%REINDEER{%m<agent>}<byline> // ''),
            color       => (%REINDEER{%m<agent>}<color> // '');
        my %run =
            schema     => '321-run/1',
            runId      => $id,
            agent      => %agent,
            request    => %m<request>,
            launchedAt => iso($at),
            workspace  => '/north-pole/sleigh';
        %run<follows> = %( runId => %m<follows> ) if %m<follows>;
        write-atomic($dir.add('run.json'), encode-json(%run));
        write-atomic($dir.add('host.json'), encode-json(self!host-of($id)));
        self!plan-the-mission($id, $at, %m);
        $id;
    }

    #| What the mission will do, each at its time in the evening: it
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

#| What a mission the person starts does: Hal lights the way, Comet
#| answered delivers to Sydney, and any other goes out and comes home.
my sub what-it-does(Str $name, Bool $answers --> List) {
    return @HAL if $name eq 'hal';
    return @COMET-ANSWERED if $name eq 'comet' && $answers;
    @ANY-OTHER;
}

#| The word its short id ends in, where the story gives one.
my sub ends-in(Str $name, Bool $answers --> Str) {
    return 'RED' if $name eq 'hal';
    return 'SYE' if $name eq 'comet' && $answers;
    '';
}

#| A run id as 321 makes one, of the moment it began, ending in a word
#| of the evening's where it has one (SYD, WC2) so the short id says where.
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
    if $p.d && !$p.l { remove-tree($_) for $p.dir; $p.rmdir }
    else { $p.unlink }
}
