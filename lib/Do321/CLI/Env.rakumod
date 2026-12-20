# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Env;

#| What every command is handed: the Env it reads and writes through, the
#| Global options a person gave before the command, and where this 321
#| keeps its home, its trust and its runner.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust;
use Do321::Run::Tool;
use Do321::Harness::Adapter;
use Do321::Harness::Procedure;
use Do321::Harness::ClaudeCode;
use Do321::Harness::Registry;
use Do321::Harness::Codex;
use Do321::Harness::Pi;
use Do321::CLI::Interactions;
use Do321::Run;
use Do321::CLI::Wire;
use Do321::CLI::Help;
use Do321::Screen::Look;
use Do321::CLI::Complete;
use Do321::Run::Choose;
use Do321::Harness::Versions;
use Do321::Harness::ACP;

#| Stamped at build time in the release workflow.
constant VERSION is export = '0.26.1';

#| Everything a command touches, so tests can substitute all of it.
class Env is export {
    has $.stdin;                 # a LineSource
    has $.stdout;                # IO::Handle
    has $.stderr;                # IO::Handle
    has @.args;
    has Str $.trust-path = '';   # '' means the default
    has Str $.home = '';         # ~/.321; '' means the default
    has Registry $.adapters;
    has Bool $.interactive = False;
    has Bool $.signals = False;
}

#| The installed adapter set: the procedure executor and the fake (hidden,
#| selectable only by name), Claude Code and Codex.  DO_321_CLAUDE_BINARY
#| and DO_321_CODEX_BINARY name the harness executables for an isolated
#| test environment without touching PATH.
sub default-registry($stderr --> Registry) is export {
    # DO_321_FAKE_SCRIPT is a test seam: a JSON list of procedure steps the
    # hidden fake adapter runs instead of its default script (the JSON
    # itself, or @<file> holding it), so the suite can drive every
    # directive path through the real entry point.
    my $seam = %*ENV<DO_321_FAKE_SCRIPT> // '';
    $seam = (try $seam.substr(1).IO.slurp) // '' if $seam.starts-with('@');
    my $script = $seam ne '' ?? (try parse-json($seam)) !! Any;
    $script = [ @$script.map({ load('ProcedureStep', $_) }) ] if $script ~~ Positional;
    Registry.new
        .register-hidden(new-procedure(:tools(default-tools())))
        .register-hidden(new-fake($script, :controls(fake-controls-seam())))
        # No transcript handle: a run is shown from its own events, which the
        # CLI renders in the house style, so teeing the adapter's readable copy
        # of the same stream to standard error would say every line twice on a
        # terminal.  :stderr carries the harness's error output, which nothing
        # else shows.
        # A promoted version still on disk is the one run, whatever PATH has
        # moved to (321 harness pin); the test seam comes first.
        .register(ClaudeCode.new(
            :binary(%*ENV<DO_321_CLAUDE_BINARY> // pinned-binary(versions-home(), 'claude_code')),
            :stderr($stderr),
        ))
        # Codex is chosen only where its claims cover the package and it
        # can hold the grants exactly: it says which sets it cannot.
        .register(Codex.new(:binary(%*ENV<DO_321_CODEX_BINARY> // ''), :stderr($stderr)))
        # Pi is held to a list of tools and has no sandbox: it is given
        # work only where nothing more than the list is needed.
        .register(Pi.new(:binary(%*ENV<DO_321_PI_BINARY> // ''), :stderr($stderr)))
        # Harnesses driven through the Agent Client Protocol.  Each claims
        # only what the protocol lets 321 hold it to, which is no tool
        # allowlist: a package that grants tools is never placed on one.
        .register-all(acp-harnesses($stderr));
}

sub versions-home(--> IO::Path) is export { (%*ENV<DO_321_HOME> // $*HOME.add('.321').Str).IO }

#| DO_321_FAKE_CONTROLS is a test seam: a JSON object of control =>
#| strength that makes the hidden fake adapter stand in for a harness with
#| exactly those controls, so a weaker environment can be shown through
#| the real entry point.
sub fake-controls-seam(--> Hash) {
    my $seam = %*ENV<DO_321_FAKE_CONTROLS> // '';
    return %() if $seam eq '';
    my $c = try parse-json($seam);
    $c ~~ Associative ?? %$c !! %();
}

#| The externally configured tools a procedure may reach, each an explicit
#| path from the environment; nothing is looked up by name on PATH.
#|   DP_BIN      the deployment engine's entry point (deploy.321.do/bin/dp)
#|   DP_EXECUTE  a comma-separated list of targets on which an APPROVED
#|               deployment may be executed through the engine's `go`.
#|               Unset means execute is unavailable, the state of every
#|               production binding.
sub default-tools(--> Hash) is export {
    my $bin = %*ENV<DP_BIN> // '';
    my $exec;
    my $allow = (%*ENV<DP_EXECUTE> // '').trim;
    if $allow ne '' && $bin ne '' {
        my @targets = $allow.split(',').map(*.trim).grep(* ne '');
        $exec = EngineExecutor.new(:$bin, :allowed-targets(@targets));
    }
    %( dp => DP.new(:$bin, :$exec) );
}

class X::Do321::Usage is Exception is export {
    has Str $.message;
}

#| Options that precede the command word.  Options after the agent name
#| belong to the request text.
class Global is export {
    has Str $.trust-path is rw = '';
    has Str $.workspace is rw = '';
    has Str $.package-dir is rw = '';
    has Str $.placement is rw = '';
    has Str $.adapter is rw = '';
    has Str $.network is rw = '';
    #| --skill: installed skills selected for a run (Do321::Registry).
    has @.skill is rw;
    has @.attach is rw;
    #| --with: resources this run is given besides its workspace (Do321::Run::Resources).
    has @.with is rw;
    #| --step: the step of an operation this run acts on, and --recall: reports
    #| named for it whatever else is chosen (Do321::Operations::Dossier).
    has Str $.step is rw = '';
    has @.recall is rw;
    #| --schema: the output schema the agent's package names for this kind
    #| of work (outputSchemas.byProcedure), instead of its default.
    has Str $.schema is rw = '';
    has @.done is rw;
    has @.grant is rw;
    #| What a slash command requires: asked for, never given by it.
    has @.wants is rw;
    has Bool $.non-interactive is rw = False;
    has Bool $.json-out is rw = False;
    #| --brief: one record per line for a tool, no title, no next step.
    has Bool $.brief is rw = False;
    #| --verbose: the whole transcript of a run (trust, grants, every
    #| event, every tool call); the default screen is the short one.
    has Bool $.verbose is rw = False;
    #| --task, --profile, --model, --effort: what a person sets by hand
    #| in place of the agent's own choice (Do321::Run::Choose).
    has Str $.task is rw = '';
    has Str $.profile is rw = '';
    has Str $.model is rw = '';
    has Str $.effort is rw = '';
    method asked(--> Asked) {
        Asked.new(
            task    => $!task,
            profile => $!profile,
            model   => $!model,
            effort  => $!effort,
        );
    }
}

#| The two switches a pipeline reaches for, taken from wherever they
#| stand around a reserved command (321 --brief status, 321 status
#| --brief): --plain is the pipe form on a terminal, --brief one record
#| per line.  After an agent's name every word is the request, so they
#| are never taken from there.
sub take-pipe-flags(Global $g, @args --> List) is export {
    my @rest;
    for @args -> $a {
        if $a eq '--brief'    { $g.brief = True }
        elsif $a eq '--plain' { %*ENV<DO_321_COLOR> = '0' }
        else { @rest.push($a) }
    }
    @rest;
}

#| One option before the agent's name, set on what the command will read.
#| need() gives the option's value, taken from the next word where the
#| option did not carry it.
my sub set-option(Global $g, Str $name, &need) {
    given $name {
        when '--trust'           { $g.trust-path = need() }
        when '--workspace'       { $g.workspace = need() }
        when '--package-dir'     { $g.package-dir = need() }
        when '--placement'       { $g.placement = need() }
        when '--adapter' | '--harness' { $g.adapter = need() }
        when '--network'         { $g.network = need() }
        when '--task'            { $g.task = need() }
        when '--profile'         { $g.profile = need() }
        when '--model'           { $g.model = need() }
        when '--effort'          { $g.effort = need() }
        when '--skill'           { $g.skill.push(need()) }
        when '--attach'          { $g.attach.push(need()) }
        when '--with'            { $g.with.push(need()) }
        when '--step'            { $g.step = need() }
        when '--recall'          { $g.recall.push(need()) }
        when '--schema'          { $g.schema = need() }
        when '--done'            { $g.done.push(need()) }
        when '--grant'           { $g.grant.push(need()) }
        when '--non-interactive' { $g.non-interactive = True }
        when '--json'            { $g.json-out = True }
        when '--brief'           { $g.brief = True }
        when '--verbose'         { $g.verbose = True }
        when '--plain'           { %*ENV<DO_321_COLOR> = '0' }
        default { X::Do321::Usage.new(message => "unknown option $name").throw }
    }
}

sub parse-global(@args --> List) is export {
    my $g = Global.new;
    my $i = 0;
    while $i < @args {
        my $a = @args[$i];
        return ($g, [ |@args[$i + 1 .. *] ]) if $a eq '--';
        return ($g, ['help', |@args[$i + 1 .. *]]) if $a eq '-h' || $a eq '--help';   # help is never an unknown option
        return ($g, ['version']) if $a eq '--version';                                  # nor is version, out of habit
        last unless $a.starts-with('-');
        my ($name, $value, $has-value) = $a.contains('=') ?? (|$a.split('=', 2), True) !! ($a, '', False);
        my sub need() {
            return $value if $has-value;
            X::Do321::Usage.new(message => "$name needs a value").throw if $i + 1 >= @args;
            $i++;
            @args[$i];
        }
        set-option($g, $name, &need);
        $i++;
    }
    ($g, [ |@args[$i .. *] ]);
}

sub trust-of(Env $env --> Config) is export {
    my $p = $env.trust-path ne '' ?? $env.trust-path.IO !! default-trust-path();
    load-trust($p);
}

sub home-of(Env $env --> IO::Path) is export {
    return $env.home.IO if $env.home ne '';
    return %*ENV<DO_321_HOME>.IO if %*ENV<DO_321_HOME>;
    $*HOME.add('.321');
}

sub runner-of(Env $env --> Runner) is export { Runner.new(:adapters($env.adapters)) }

#| What the help screens need to make their examples the person's own:
#| the configured aliases, whether a trust file exists, the dp binding.
sub help-ctx(Env $env --> Hash) is export {
    my $cfg = try trust-of($env);
    my @agents = $cfg.defined ?? $cfg.configured.map({ .alias ne '' ?? .alias !! .id.Str }) !! ();
    %(
        agents       => @agents,
        trust-exists => ($cfg.defined && $cfg.path.IO.e),
        dp-bound     => ((%*ENV<DP_BIN> // '') ne ''),
        dp-bin       => (%*ENV<DP_BIN> // '').Str,
        dp-execute   => (%*ENV<DP_EXECUTE> // '').Str,
    );
}

#| A command called wrongly: one line saying what was wrong, then that
#| command's own help, to standard error, and the usage exit.
sub usage-error(Env $env, Str $topic, Str $line = '' --> Int) is export {
    interaction-note("usage $topic" ~ ($line ne '' ?? ": $line" !! ''));
    $env.stderr.say("{glyph('no')} 321 $topic: $line") if $line ne '';
    with topic($topic) { $env.stderr.print(help-topic($_, help-ctx($env))) }
    else { $env.stderr.print(help-for([$topic], help-ctx($env))[0]) }
    EXIT-USAGE;
}
