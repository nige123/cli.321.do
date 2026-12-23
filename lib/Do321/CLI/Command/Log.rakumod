# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Log;

#| `321 log`.

use Do321::Screen::Look;
use Do321::Screen::Catalogue;
use Do321::Run::History :read;
use Do321::CLI::Env;
use Do321::Settings;

#| The number of days after --days, taken from the words left.
my sub days-said(@rest --> Int) {
    my $v = (@rest.shift // '').Str;
    my $is-a-count-of-days = $v ~~ / ^ \d+ $ / && $v.Int > 0;
    X::Do321::Usage.new(message => "--days takes a number of days, not '$v'").throw unless $is-a-count-of-days;
    $v.Int;
}

#| The crew member after --agent, taken from the words left.
my sub agent-said(@rest --> Str) {
    my $agent = (@rest.shift // '').Str;
    X::Do321::Usage.new(message => 'say which crew member: 321 agents lists them').throw
        if $agent eq '' or $agent.starts-with('-');
    $agent;
}

#| The options of `321 log`: how far back, whose runs, and whether a
#| document was asked for.  It throws a usage error for a word it does
#| not take.
my sub log-options(Global $g, @args --> List) {
    my $days  = 7;
    my $agent = '';
    # A command never shows a person's screen where a document was asked
    # for, wherever the ask stands on the line.
    my $json  = $g.json-out;
    my @rest  = @args;
    while @rest {
        my $word = @rest.shift;
        given $word {
            when '--json'  { $json = True }
            when '--brief' { $g.brief = True }
            when '--plain' { }   # taken around the command
            when '--days'  { $days = days-said(@rest) }
            when '--agent' { $agent = agent-said(@rest) }
            default { not-a-log-option($word) }
        }
    }
    ($days, $agent, $json);
}

#| A word `321 log` does not take: the usage error that says so.
my sub not-a-log-option($word) {
    X::Do321::Usage.new(message => "it takes --days N, --agent NAME, --json and --brief, not '$word'").throw;
}

# A tool gets one record per run, newest first, and nothing else.
my sub say-log-as-records(Env $env, @runs --> Int) {
    for @runs -> $r {
        $env.stdout.say(brief-line($r.started.Str, $r.agent, outcome-of($r.status),
            ($r.objective ne '' ?? $r.objective !! $r.summary), $r.waiting));
    }
    0;
}

my sub say-log-as-a-screen(Env $env, @runs, %tally, IO::Path $dir, Int :$days, Str :$agent, Bool :$capped --> Int) {
    my $home = ($*HOME // ''.IO).Str;
    my $shown = $home ne '' && $dir.Str.starts-with($home) ?? '~' ~ $dir.Str.substr($home.chars) !! $dir.Str;
    $env.stdout.say($_) for screen-text(
        log-screen(@runs, %tally, :$days, :$agent, :$capped, dir => $shown),
        :colour(pretty-on()), :utf8(utf8-terminal()));
    0;
}

#| `321 log`: what the crew has done, read back from the receipts.  The
#| command gathers facts and hands them to one screen builder; the
#| renderer is told the width, the colour and the character set
#| separately (Do321::Screen::Catalogue, Do321::Screen).  Every count here is a
#| receipt that exists: a run that reported no cost is said to have
#| reported none, never averaged into one that did
#| (cost-carries-its-basis.cli.321.do).
sub cmd-log(Env $env, Global $g, @args --> Int) is export {
    my ($days, $agent, $json) = try log-options($g, @args);
    if $! { return usage-error($env, 'log', $!.message) }
    my $dir   = home-of($env).add('runs');
    # One reading opens at most this many receipts; the screen says so
    # when it stopped there, rather than letting a count look complete.
    my @runs  = read-runs($dir, :$days, :$agent, :cap(RECEIPTS-READ-CAP));
    my %tally = tally(@runs);
    my $capped = @runs.elems >= RECEIPTS-READ-CAP;

    return say-log-as-records($env, @runs) if $g.brief;
    if $json { $env.stdout.say(log-json(@runs, %tally, :$days, :$agent, dir => $dir.Str)); return 0 }
    say-log-as-a-screen($env, @runs, %tally, $dir, :$days, :$agent, :$capped);
}
