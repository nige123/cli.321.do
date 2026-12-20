# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Hooks;

#| `321 hooks`.

use Do321::JSON;
use Do321::CLI::Wire;
use Do321::Controller::Hooks;
use Do321::Screen::Look;
use Do321::CLI::Env;
use Do321::CLI::Commands;

#| The options of `321 hooks`: where, which hook command, and in which
#| form.  It throws a usage error for an option it does not know and for
#| one left without its value.
my sub hooks-options(Global $g, @args --> List) {
    my ($workspace, $command, $strict, $json) = $g.workspace, '', False, $g.json-out;
    my $i = 1;
    while $i < @args {
        my $a = @args[$i];
        my ($name, $value, $has-value) = $a.contains('=') ?? (|$a.split('=', 2), True) !! ($a, '', False);
        my sub need() {
            return $value if $has-value;
            X::Do321::Usage.new(message => "$name needs a value").throw if $i + 1 >= @args;
            $i++;
            @args[$i];
        }
        given $name {
            when '--workspace' { $workspace = need() }
            when '--command'   { $command = need() }
            when '--strict'    { $strict = True }
            when '--json'      { $json = True }
            default { X::Do321::Usage.new(message => "unknown option $name for hooks").throw }
        }
        $i++;
    }
    ($workspace, $command, $strict, $json);
}

#| A hook 321 writes calls 321, which asks the controller.  This
#| older command wrote the controller's own command straight into
#| a harness, and no longer does: what is there is reported and
#| left exactly as it is, and nothing new is written.
my sub what-is-wired-left-as-it-is(IO::Path $workspace, Str $command --> List) {
    status-all($workspace, $command).map({
        %( |$_, action => 'refused',
           error => "321 no longer writes a controller's own command into a harness: hooks 321 installs call 321. "
                  ~ "Nothing was written and nothing here was changed. "
                  ~ "Use: 321 <controller> install (for iz4: 321 iz4 install, with iz4 0.15.0 or later)" )
    }).List
}

my sub say-the-hooks-of-a-harness($w, %r) {
    my $head = %r<harness>
        ~ (%r<available> ?? '' !! ' (not on PATH here)')
        ~ (%r<action>:exists ?? ": {%r<action>}" !! '');
    $w.say($head);
    $w.say("  {%r<settings>}");
    for EVENTS -> $e { $w.say("  {$e}: {%r<events>{$e}}") }
    my $enforced = @(%r<enforced> // []).join(', ') || 'nothing';
    my $advisory = @(%r<advisory> // []).join(', ') || 'nothing';
    $w.say("  enforced: $enforced; advisory: $advisory");
    $w.say("  ! {%r<error>}") with %r<error>;
}

my sub say-hooks(Env $env, Str $sub, Str $workspace, @records) {
    $env.stdout.say(header("hooks $sub", $workspace.IO.absolute.Str));
    $env.stdout.say('');
    say-the-hooks-of-a-harness($env.stdout, $_) for @records;
}

sub cmd-hooks(Env $env, Global $g, @args --> Int) is export {
    return usage-error($env, 'hooks', 'say what to do') unless @args;
    my $sub = @args[0];
    my ($workspace, $command, $strict, $json) = try hooks-options($g, @args);
    if $! { return usage-error($env, 'hooks', $!.message) }
    $workspace = $*CWD.Str if $workspace eq '';
    if $command eq '' { return usage-error($env, 'hooks', '--command names the hook command, such as "iz4 hook"') }
    unless $workspace.IO.d { return usage-error($env, 'hooks', "no such directory {$workspace}") }
    return usage-error($env, 'hooks', "there is no 'hooks $sub'") unless $sub eq 'install' | 'status' | 'remove';
    my @records = do given $sub {
        when 'install' { what-is-wired-left-as-it-is($workspace.IO, $command) }
        when 'status'  { status-all($workspace.IO, $command) }
        when 'remove'  { remove-all($workspace.IO, $command) }
    };
    if $json {
        $env.stdout.say(encode-json-pretty(%(
            schema    => 'hooks.v1',
            workspace => $workspace.IO.absolute,
            command   => $command,
            harnesses => [ |@records ],
        )));
    }
    else {
        say-hooks($env, $sub, $workspace, @records);
    }
    @records.grep({ .<error>.defined }) ?? EXIT-FAILED !! 0;
}
