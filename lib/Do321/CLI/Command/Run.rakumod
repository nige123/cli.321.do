# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Run;

#| `321 run --package`: the door a work system uses.

use Do321::Async;
use Do321::CLI::Wire;
use Do321::Run::Choose;
use Do321::CLI::Env;

#| One option of `321 run`, set on what the runtime will be started with
#| (%o) or on what was asked of the plan (%asked).  need() gives the
#| option's value, taken from the next word where it did not carry it.
my sub set-run-option(%o, %asked, Str $name, &need) {
    given $name {
        when '--package'     { %o<package-source> = need() }
        when '--workspace'   { %o<workspace> = need() }
        when '--package-dir' { %o<package-dir> = need() }
        when '--receipt'     { %o<receipt-path> = need() }
        when '--events'      { %o<events-path> = need() }
        when '--run-id'      { %o<run-id> = need() }
        when '--history-dir' { %o<history-dir> = need() }
        when '--adapter'     { %o<adapter> = need() }
        when '--task'        { %asked<task> = need() }
        when '--profile'     { %asked<profile> = need() }
        when '--model'       { %asked<model> = need() }
        when '--effort'      { %asked<effort> = need() }
        when '--continue'    { %o<continue-from> = need() }
        when '--follows'     { %o<follows-from> = need() }
        when '--dossier'     { %o<told-path> = need() }
        when '--stop-first'  { %o<stop-first> = True }
        default { X::Do321::Usage.new(message => "unknown option $name for run").throw }
    }
}

#| Every option of `321 run`, read in turn onto %o and %asked; it throws a
#| usage error at the first it cannot read.
my sub read-the-run-options(@args, %o, %asked) {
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
        set-run-option(%o, %asked, $name, &need);
        $i++;
    }
}

sub cmd-run(Env $env, Global $g, @args --> Int) is export {
    my %o =
        package-source => '-',
        package-dir    => $g.package-dir,
        workspace      => $g.workspace,
        adapter        => $g.adapter;
    my %asked =
        task    => $g.task,
        profile => $g.profile,
        model   => $g.model,
        effort  => $g.effort;
    try read-the-run-options(@args, %o, %asked);
    if $! { return usage-error($env, 'run', $!.message) }
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321 run: {$!.message}"); return EXIT-INTERNAL }
    my $opts = WireOptions.new(
        |%o,
        :asked(Asked.new(|%asked)),
        :stdin($env.stdin),
        :stdout($env.stdout),
        :stderr($env.stderr),
        :runner(runner-of($env)),
        :signals($env.signals),
        :trust($cfg),
        :home(home-of($env).Str),
    );
    serve(Cancel.new, $opts);
}
