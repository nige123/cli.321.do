# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::HarnessOptions;

#| The harnesses this 321 can wire, and the options of the commands that wire them.

use Do321::Protocol;
use Do321::CLI::Env;

#| The harness adapters: the ones that say they have controls at all.
sub harness-adapters(Env $env --> List) is export {
    $env.adapters.all.grep({ .controls.elems > 0 }).List;
}

#| The harnesses here that a controller is not wired into, so a status can
#| say the gap rather than leave it out: a harness 321 runs but cannot
#| hook (Codex, and those driven through ACP).  Each with why.
sub unwired-harnesses(Env $env --> List) is export {
    # a harness that is installed counts, logged in or not: the gap is there either way
    my $why = 'runs under 321, but nothing checks the turn end: 321 cannot wire hooks into it yet';
    my @out = $env.adapters.all.grep({ .controls.elems == 0 })
        .map({ $_ => .detect })
        .grep({ .value.version ne 'built-in' && !.value.reason.contains('not on PATH') })
        .map({ %( harness => .key.name, why => $why ) });
    @out.List;
}

#| The 321 command a harness should call back.  A project's settings are
#| shared between machines, so the default is the name on PATH;
#| DO_321_HOOK_SELF overrides it.
sub hook-self(--> Str) is export { %*ENV<DO_321_HOOK_SELF> // '321' }

sub parse-harness-options(Env $env, Global $g, @args, Str $what --> List) is export {
    my ($workspace, $harness, $json, $advisory, $verbose) = $g.workspace, $g.adapter, $g.json-out, False, False;
    my $i = 0;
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
            when '--harness'   { $harness = need() }
            when '--json'      { $json = True }
            when '--advisory'  { $advisory = True }
            when '--verbose'   { $verbose = True }
            default { X::Do321::Usage.new(message => "unknown option $name for $what").throw }
        }
        $i++;
    }
    $workspace = $*CWD.Str if $workspace eq '';
    X::Do321::Usage.new(message => "no such directory $workspace").throw unless $workspace.IO.d;
    ($workspace, $harness, $json, $advisory, $verbose);
}
