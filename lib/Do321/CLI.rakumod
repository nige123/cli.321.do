unit module Do321::CLI;

#| The front door: `321 <agent> <request>` for people and `321 run` for
#| machines, plus the small inspection commands.
#|
#| Reserved first words are RESERVED in Do321::Trust (run, agents, status,
#| help and the rest).  Anything else is an agent alias or a canonical id.  A request
#| is the remaining words joined by single spaces; it becomes the objective
#| of a WorkPackage and is never handed to a shell.

use Data::Native;
use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Trust::Digest;
use Do321::Trust::Keys;
use Do321::Trust;
use Do321::Run::Tool;
use Do321::Harness::Adapter;
use Do321::Harness::Codex;
use Do321::Harness::Pi;
use Do321::Controller::Exercised;
use Do321::CLI::Interactions;
use Do321::Run::Words :parse;     # the parser alone: this module has a run-word of its own
use Do321::Run;
use Do321::CLI::Wire;
use Do321::Controller::Hooks;
use Do321::Controller;
use Do321::Harness::Enforcement;
use Do321::CLI::Help;
use Do321::Screen::Look;
# Only the names these commands call: Do321::Screen's value types (Row,
# State, Table, Note and the rest) are deliberately generic and belong to
# the screen builders in Do321::Screen::Catalogue, not to a namespace shared with
# Run, Adapter and Controller.  Do321::Run::History keeps a when-text of its
# own, and this module's is a different thing.
use Do321::Screen::Catalogue;
use Do321::Run::History :read;
use Do321::Learn;
use Do321::CLI::Operations;
use Do321::Operations::Dossier;
use Do321::Harness::Recommend;
use Do321::Harness::Notes;
use Do321::Registry;
use Do321::CLI::Slash;
use Do321::Learn::Record;
use Do321::CLI::Complete;
use Do321::Harness::Models;
use Do321::Run::Plan;
use Do321::Run::Curate;
use Do321::Run::Choose;
use Do321::Harness::Versions;
use Do321::Run::Resources;
use Do321::Skill::Promote;
use Do321::Skill::Bundle;
use Do321::Skill::Format;
use Do321::CLI::Upgrade;
use Do321::Harness::ACP;
use Do321::Run::Dir;
use Do321::Run::Evidence;

#| Stamped at build time in the release workflow.
constant VERSION is export = '0.24.0';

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

my sub versions-home(--> IO::Path) { (%*ENV<DO_321_HOME> // $*HOME.add('.321').Str).IO }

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
class Global {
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
sub take-pipe-flags(Global $g, @args --> List) {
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

sub parse-global(@args --> List) {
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

sub trust-of(Env $env --> Config) {
    my $p = $env.trust-path ne '' ?? $env.trust-path.IO !! default-trust-path();
    load-trust($p);
}

sub home-of(Env $env --> IO::Path) {
    return $env.home.IO if $env.home ne '';
    return %*ENV<DO_321_HOME>.IO if %*ENV<DO_321_HOME>;
    $*HOME.add('.321');
}

sub runner-of(Env $env --> Runner) { Runner.new(:adapters($env.adapters)) }

#| Run the CLI and return the exit code.
#| Mission Control's words go to Mission Control.  The entry that carries
#| it (bin/321) hands it in: it drives this runtime, so the runtime cannot
#| name it.  A build without it says so.
my &MISSION;
sub hand-runs-to(&mission) is export { &MISSION = &mission }

#| Whether a person at a terminal is asking for a screen: both ends are a
#| terminal, nothing asked for a record or the plain form, and Mission
#| Control is in this build.
sub screen-wanted(Env $env, Global $g --> Bool) {
    return False without &MISSION;
    return False unless $*KERNEL.name eq 'linux';   # no screen there yet: the help instead
    return False if $g.json-out || $g.brief || brief-on() || is-in('--plain', $env.args);
    my $term = %*ENV<TERM> // '';
    return False if $term eq '' || $term eq 'dumb';
    so $*IN.t && (try $env.stdout.t);
}

sub cmd-mission(Env $env, Global $g, @words --> Int) {
    without &MISSION {
        $env.stderr.say("321: '{@words[0]}' needs Mission Control, and this build has none");
        return EXIT-USAGE;
    }
    my @argv = |($g.trust-path ne '' ?? ('--trust', $g.trust-path) !! ()),
               |($g.workspace ne '' ?? ('--workspace', $g.workspace) !! ()),
               |($g.step ne '' ?? ('--step', $g.step) !! ()),
               |($g.brief ?? ('--brief',) !! ()), |($g.json-out ?? ('--json',) !! ()), |@words;
    MISSION(@argv);
}

#| Every command a person types goes through here: answered, then one
#| line about it kept for the people who shape 321 (Do321::CLI::Interactions).
#| The record never changes the answer.
sub cli-main(Env $env --> Int) is export {
    my $t0 = now;
    my $code = cli-run($env);
    try { my %i = interaction-of($env, $code, now - $t0); record-interaction(interactions-home($env), %i) if %i }
    $code;
}

sub interactions-home(Env $env --> IO::Path) {
    $env.home ne '' ?? $env.home.IO !! (%*ENV<DO_321_HOME> ?? %*ENV<DO_321_HOME>.IO !! $*HOME.add('.321'));
}

#| What one invocation looked like, for the record: the command word and
#| the options and arguments around it, with the person's own prose
#| counted rather than kept.  Nothing for the hooks a harness calls or
#| the processes 321 runs for itself: those are not a person typing.
sub interaction-of(Env $env, Int $code, Duration $took --> Hash) {
    my ($g, $rest) = try parse-global($env.args);
    my @rest = $g.defined ?? @$rest !! @($env.args);
    my $typed = @rest ?? @rest[0] !! '';
    return %() if $typed eq 'hook' | 'host' | 'run';
    my ($word, $agent, $free, $args) = words-of-the-command($typed, @rest[1 .. *]);
    my @args = @$args;
    my @opts = $env.args.grep(*.starts-with('--')).grep({ !is-in($_, @args) }).unique;
    my $tty = so (try $env.stdout.t);
    my $form = ($g.defined && $g.json-out) || is-in('--json', $env.args) ?? 'json'
            !! ($g.defined && $g.brief) || brief-on() ?? 'brief'
            !! !$tty || (%*ENV<DO_321_COLOR> // '') eq '0' || is-in('--plain', $env.args) ?? 'plain'
            !! 'screen';
    my %rec =
        command => $word,
        options => @opts,
        args    => @args.map(*.Str).List,
        free    => $free,
        form    => $form,
        tty     => $tty,
        exit    => $code,
        ms      => ($took * 1000).Int,
        note    => take-interaction-note();
    %rec<agent> = $agent if $agent ne '';
    %rec<cols> = screen-cols() if $tty;
    %rec;
}

#| The command word as the record names it, the agent addressed, how many
#| words of the person's own prose there were, and the options and
#| arguments left once that prose is taken out.
my sub words-of-the-command(Str $word, @args --> List) {
    return ('(nothing)', '', 0, @args) if $word eq '';
    return words-of-a-run-word($word, @args) if $word eq 'start' | 'steer';
    return ('agent', $word, @args.elems, ()) if !is-in($word, RESERVED) && $word !~~ /^ '-'/;
    ($word, '', 0, @args);
}

#| After 'start' or 'steer' the request is the person's own: counted, not
#| kept.  The agent is named on its own; what remains is the options.
my sub words-of-a-run-word(Str $word, @typed --> List) {
    my @args = @typed;
    my $free = 0;
    my $agent = '';
    my %r = parse-run-words($word, @args);
    if !%r<error> && %r<words> ne '' {
        $free = %r<words>.words.elems;
        @args = @args.head(* - $free);
    }
    if $word eq 'start' && (%r<agent> // '') ne '' {
        $agent = %r<agent>;
        @args = @args.head(* - 1);
    }
    ($word, $agent, $free, @args);
}

#| The same call, with the harnesses of this machine where the caller
#| named none.
my sub with-its-harnesses(Env $env --> Env) {
    return $env with $env.adapters;
    Env.new(
        :stdin($env.stdin),
        :stdout($env.stdout),
        :stderr($env.stderr),
        :args($env.args),
        :trust-path($env.trust-path),
        :home($env.home),
        :adapters(default-registry($env.stderr)),
        :interactive($env.interactive),
        :signals($env.signals),
    );
}

#| The same call, reading the trust file an option named.
my sub trusting(Env $env, Str $trust-path --> Env) {
    Env.new(
        :stdin($env.stdin),
        :stdout($env.stdout),
        :stderr($env.stderr),
        :args($env.args),
        :trust-path($trust-path),
        :home($env.home),
        :adapters($env.adapters),
        :interactive($env.interactive),
        :signals($env.signals),
    );
}

#| The options before the agent's name could not be read: why, and where they are listed.
my sub options-are-wrong(Env $env, Str $why --> Int) {
    $env.stderr.say("321: $why");
    $env.stderr.say(next-text('see the options that go before the agent name', '321 help options'));
    return EXIT-USAGE;
}

#| The form asked for, wherever in the line it was said: the words that
#| are left are the command's own.
my sub take-the-form-asked-for(Global $g, @words --> List) {
    my @rest = @words;
    $g.brief = True if brief-on();
    # a request after 'start', or a steer, is the person's own, word for word
    @rest = (@rest[0], |take-pipe-flags($g, @rest[1 .. *]))
        if is-in(@rest[0], RESERVED) && @rest[0] ne 'start' | 'steer';
    # these read no --json of their own: after the command it means what it means before
    if is-in(@rest[0], <agents key trust version>) && is-in('--json', @rest[1 .. *]) {
        $g.json-out = True;
        @rest = @rest.grep({ $_ ne '--json' }).List;
    }
    dress(False) if $g.brief;
    @rest.List;
}

#| the two machine forms are exclusive: a document, or a record per line
my sub two-forms-were-asked-for(Env $env --> Int) {
    $env.stderr.say('321: --json and --brief are two forms; ask for one');
    $env.stderr.say(next-text('one record per line, or the document', '321 help brief'));
    return EXIT-USAGE;
}

#| The command a reserved word names, answered; nothing where the first
#| word is no command, and so an agent's name.
my sub answer-a-command(Env $env, Global $g, @rest --> Int) {
    given @rest[0] {
        when 'help' | '-h' | '--help' { return cmd-help($env, @rest[1 .. *]) }
        when 'version' | '--version' { return cmd-version($env, $g) }
        when 'run'      { return cmd-run($env, $g, @rest[1 .. *]) }
        when 'agents'   { return cmd-agents($env, $g, @rest[1 .. *]) }
        when 'whois'    { return cmd-whois($env, $g, @rest[1 .. *]) }
        when 'packages' { return cmd-packages($env, $g, @rest[1 .. *]) }
        when 'trust'    { return cmd-trust($env, $g, @rest[1 .. *]) }
        when 'doctor'   { return cmd-doctor($env, $g, @rest[1 .. *]) }
        when 'status'   { return cmd-status($env, $g, @rest[1 .. *]) }
        when 'log'      { return cmd-log($env, $g, @rest[1 .. *]) }
        when 'value'    { return cmd-value($env, $g, @rest[1 .. *]) }
        when 'outcome'  { return cmd-outcome($env, $g, @rest[1 .. *]) }
        when 'lessons'  { return cmd-lessons($env, $g, @rest[1 .. *]) }
        when 'operations'   { return cmd-operations($env, $g, @rest[1 .. *]) }
        when 'issuers'  { return cmd-issuers($env, $g, @rest[1 .. *]) }
        when 'reports'   { return cmd-reports($env, $g, @rest[1 .. *]) }
        when 'resources' { return cmd-resources($env, $g, @rest[1 .. *]) }
        when 'skills'   { return cmd-skills($env, $g, @rest[1 .. *]) }
        when 'registry' { return cmd-registry($env, $g, @rest[1 .. *]) }
        when 'record'   { return cmd-record($env, $g, @rest[1 .. *]) }
        when 'models'   { return cmd-models($env, $g, @rest[1 .. *]) }
        when 'choose'   { return cmd-choose($env, $g, @rest[1 .. *]) }
        when 'completion' { return cmd-completion($env, $g, @rest[1 .. *]) }
        when 'upgrade'  { return cmd-upgrade($env, $g, @rest[1 .. *]) }
        when 'key'      { return cmd-key($env, $g, @rest[1 .. *]) }
        when 'receipt'  { return cmd-receipt($env, $g, @rest[1 .. *]) }
        when 'hooks'    { return cmd-hooks($env, $g, @rest[1 .. *]) }
        when 'harness'  { return cmd-harness($env, $g, @rest[1 .. *]) }
        when 'hook'     { return cmd-hook($env, @rest[1 .. *]) }
        # Runs that outlive the terminal, and the screen that watches them
        when 'tui'      { return cmd-mission($env, $g, @rest) }
        when 'start'    { return cmd-mission($env, $g, @rest) }
        when 'stop'     { return cmd-mission($env, $g, @rest) }
        when 'attach'   { return cmd-mission($env, $g, @rest) }
        when 'restart'  { return cmd-mission($env, $g, @rest) }
        when 'steer'    { return cmd-mission($env, $g, @rest) }
        when 'hold'     { return cmd-mission($env, $g, @rest) }
        when 'resume'   { return cmd-mission($env, $g, @rest) }
        when 'host'     { return cmd-mission($env, $g, @rest) }
        when 'orchestration' { return cmd-mission($env, $g, @rest) }
        when 'commands' { return cmd-commands($env, $g, @rest[1 .. *]) }
        # A controller by name.  Another controller is one more line here.
        when 'iz4'      { return cmd-controller($env, $g, 'iz4', @rest[1 .. *]) }
    }
    Int;
}

sub cli-run(Env $env is copy --> Int) {
    adopt-old-names();
    $env = with-its-harnesses($env);
    # Names a person cites are shown in bold on a terminal; a document
    # for a machine is never dressed.
    emphasise-harnesses($env.adapters.all.grep({ .controls.elems > 0 }).map(*.name).List);
    dress(False) if is-in('--json', $env.args);
    my ($g, $rest) = try parse-global($env.args);
    return options-are-wrong($env, $!.message) if $!;
    my @rest = @$rest;
    $env = trusting($env, $g.trust-path) if $g.trust-path ne '';
    # 321 alone at a terminal is Mission Control; anywhere else, the help it always was
    return cmd-mission($env, $g, ['tui']) if !@rest && screen-wanted($env, $g);
    unless @rest { $env.stdout.print(help-index(help-ctx($env))); return EXIT-USAGE }
    @rest = take-the-form-asked-for($g, @rest);
    return two-forms-were-asked-for($env) if $g.brief && ($g.json-out || is-in('--json', @rest));
    # '321 status --help' is '321 help status'
    return cmd-help($env, [@rest[0]]) if is-in(@rest[0], RESERVED) && @rest.grep('--help' | '-h');
    # '321 /review src/': a slash command, as Mission Control takes it
    if @rest[0].starts-with('/') && @rest[0].chars > 1 {
        my ($code, @to) = slash-to-words($env, $g, @rest[0].substr(1), @rest[1 .. *].join(' '));
        return $code if $code.defined;
        @rest = @to;
    }
    answer-a-command($env, $g, @rest) // cmd-agent($env, $g, @rest[0], @rest[1 .. *]);
}

# ------------------------------------------------------------- commands

my sub commands-here(Env $env, Global $g --> List) {
    my ($ws) = resolve-workspace($g.workspace);
    all-commands(home => home-of($env), from => ($ws ne '' ?? $ws.IO !! $*CWD));
}

my sub agent-names(Env $env --> List) {
    my $cfg = try trust-of($env);
    $cfg.defined ?? $cfg.configured.map({ .alias ne '' ?? .alias !! .id.Str }).List !! ();
}

#| A slash command as the words of 321 it comes to.  Returns (exit code)
#| when it was answered here, or (Nil, words...) to go on with.  A native
#| command is 321's own words; an agent command is a run of an agent,
#| given the command's skills and asking for what it requires, which the
#| trust file grants or refuses as for any request.
sub slash-to-words(Env $env, Global $g, Str $typed, Str $rest --> List) {
    my ($all) = commands-here($env, $g);
    my $c = command-named(@$all, $typed);
    without $c {
        my @near = find-commands(@$all, $typed).head(3).map({ '/' ~ .name });
        my $did-you-mean = @near ?? "; did you mean {@near.join(' or ')}?" !! '';
        $env.stderr.say("{glyph('no')} 321: no command is called /$typed" ~ $did-you-mean);
        $env.stderr.say(next-text('see the commands here', '321 commands'));
        return (EXIT-USAGE,);
    }
    if $c.kind eq 'native' {
        return (cmd-commands($env, $g, []),) if $c.name eq 'help';
        return (Nil, |native-argv($c, $rest)) if $c.argv;
        $env.stderr.say("{glyph('no')} 321: /{$c.name} is a word of Mission Control; "
            ~ "on the command line it is 321 {$c.name}");
        return (EXIT-USAGE,);
    }
    my %i = split-invocation($rest);
    my ($agent, $why) = agent-for($c, %i<agent>, '', agent-names($env));
    with $why { $env.stderr.say("{glyph('no')} 321 /{$c.name}: $why"); return (EXIT-USAGE,) }
    # whether it can hold the run to its grants is the runtime's to say; whether it is one is said here
    if %i<harness> ne '' {
        $g.adapter = harness-named-by($env, $c, %i<harness>) // return (EXIT-USAGE,);
    }
    $g.wants.push($_) for $c.requires;
    $g.skill.push($_) for $c.skills;
    (Nil, $agent, render-command($c, %i<args>));
}

#| The harness a slash command's invocation named, by the name the
#| runtime knows it by; Nil, said, where no harness here has that name.
my sub harness-named-by(Env $env, $c, $named) {
    my $h = $named.lc ~~ /^ 'claude' ['-'? 'code']? $/ ?? 'claude_code' !! $named.lc;
    return $h with $env.adapters.get($h);
    $env.stderr.say("{glyph('no')} 321 /{$c.name}: no harness is called '{$named}'");
    $env.stderr.say(next-text('see the harnesses here', '321 harness can'));
    Nil;
}

#| What `321 commands` says: the commands here, one of them, or the files
#| that would be commands, checked.
my class CommandsSaid {
    has Env $.env;
    has Global $.g;
    has @.a;            #= the words after `commands`, without the flags
    has Bool $.json;
    has @.all;
    has $.bad;          #= (path, reason) for each file that is not a command
    has $.w;

    method list(--> Int) {
        my @show = @!all.grep({ .user });
        return self.list-as-a-document if $!json;
        return self.list-as-records(@show) if $!g.brief;
        self.list-as-a-screen(@show);
    }

    method list-as-a-document(--> Int) {
        $!w.say(encode-json(%(
            schema   => '321.commands.v1',
            commands => @!all.map({ self.document-of($_) }).Array,
            problems => $!bad.map({ %(
                path    => .[0],
                problem => .[1],
            ) }).Array,
        )));
        return $!bad.elems ?? 1 !! 0;
    }

    #| One command as the list's document gives it.
    method document-of($c --> Hash) {
        %(
            name        => $c.name,
            kind        => $c.kind,
            scope       => $c.scope,
            description => $c.description,
            hint        => $c.hint,
            agent       => $c.agent,
            skills      => [ |$c.skills ],
            requires    => [ |$c.requires ],
            invocation  => $c.invocation,
            context     => $c.context,
            shadowed    => $c.shadowed,
            |($c.path ne '' ?? (path => $c.path) !! ()),
        );
    }

    method list-as-records(@show --> Int) {
        $!w.say(.full ~ "	" ~ .kind ~ "	" ~ (.shadowed ?? 'shadowed' !! 'used') ~ "	" ~ .description) for @show;
        return $!bad.elems ?? 1 !! 0;
    }

    method list-as-a-screen(@show --> Int) {
        my @l = header('commands', "{@show.grep(!*.shadowed).elems} here; type / in Mission Control"), '';
        for <native project personal builtin skill> -> $s {
            @l.append: self.lines-of-a-scope($s, @show.grep({ .scope eq $s }));
        }
        for @$!bad -> $b { @l.push("{glyph('no')} {$b[0]}: {$b[1]}") }
        @l.push('') if @$!bad;
        @l.push(next-text(
            'write one for this repository as a .md file in .321/commands, then check it',
            '321 commands check',
        ));
        learn-say($!env, @l);
        return $!bad.elems ?? 1 !! 0;
    }

    #| The commands from one place, under the words that say where that is.
    method lines-of-a-scope(Str $s, @in --> List) {
        return () unless @in;
        my %where-from =
            native   => '321 itself, no model',
            project  => 'this repository (.321/commands)',
            personal => 'yours (~/.321/commands)',
            builtin  => 'agent commands 321 brings',
            skill    => 'installed skills, by name';
        my @l;
        @l.push(%where-from{$s});
        for @in -> $c {
            my $n = '/' ~ ($c.shadowed ?? $c.full !! $c.name);
            @l.push(sprintf('  %-22s %s', $n, $c.description ~ ($c.shadowed ?? '  (a nearer one has the name)' !! '')));
        }
        @l.push('');
        @l.List;
    }

    method show(--> Int) {
        return usage-error($!env, 'commands', 'say which: 321 commands show NAME') unless @!a > 1;
        my $c = command-named(@!all, @!a[1].subst(/^ '/'/, ''));
        without $c { $!env.stderr.say("{glyph('no')} 321 commands: no command is called /{@!a[1]}"); return EXIT-USAGE }
        return self.show-as-a-document($c) if $!json;
        my @l = header("/{$c.name}", $c.description), '';
        @l.append: row-lines('from', $c.scope ~ ($c.path ne '' ?? ", {$c.path}" !! ''));
        @l.append: self.rows-on-what-it-does($c);
        @l.push('');
        @l.push(next-text('try it', "321 /{$c.name}" ~ ($c.hint ne '' ?? " {$c.hint}" !! '')));
        learn-say($!env, @l);
        return 0;
    }

    method show-as-a-document($c --> Int) {
        $!w.say(encode-json(%(
            name        => $c.name,
            kind        => $c.kind,
            scope       => $c.scope,
            description => $c.description,
            hint        => $c.hint,
            agent       => $c.agent,
            skills      => [ |$c.skills ],
            requires    => [ |$c.requires ],
            invocation  => $c.invocation,
            context     => $c.context,
            body        => $c.body,
            words       => [ |$c.argv ],
        )));
        return 0;
    }

    method rows-on-what-it-does($c --> List) {
        if $c.kind eq 'native' {
            my $does = $c.argv ?? "321 {$c.argv.join(' ')}, with no model" !! 'a word of Mission Control';
            return row-lines('does', $does).List;
        }
        my $asks-for = $c.requires
            ?? $c.requires.join(', ') ~ '; asked for as grants, never given by the command'
            !! 'nothing beyond the agent\'s own';
        my @l;
        @l.append: row-lines('agent', $c.agent ne '' ?? $c.agent !! 'the one in front of you, or @NAME');
        @l.append: row-lines('skills', $c.skills ?? $c.skills.join(', ') !! 'none');
        @l.append: row-lines('requires', $asks-for);
        @l.append: row-lines('asks', $c.body.lines.head // '');
        @l.List;
    }

    method check(--> Int) {
        my @files = @!a > 1 ?? @!a[1 .. *].map(*.IO) !! self.command-files-here;
        my $fail = 0;
        for @files -> $f { $fail++ if self.check-a-file($f) }
        unless @files || $!g.brief {
            $!w.say('no command files here: .321/commands in this repository, or ~/.321/commands');
        }
        return $fail ?? 1 !! 0;
    }

    #| The command files of this repository and of this person, for a
    #| check that named none.
    method command-files-here {
        (project-commands-dir($*CWD), personal-commands-dir(home-of($!env)))
            .grep(*.defined).grep(*.d)
            .map({ .dir(test => / '.md' $ /).sort }).flat;
    }

    #| Says what is wrong with one file, or that nothing is; True when it fails.
    method check-a-file($f --> Bool) {
        my @p = $f.d ?? ('it is a folder; name the files',) !! command-problems((try $f.slurp) // '', file => $f.Str);
        my $native = NATIVE.first({ .<name> eq $f.basename.subst(/ '.md' $/, '') });
        if $native && !@p {
            @p.push("/{$native<name>} is 321's own; this is reached only as "
                ~ "/project:{$native<name>} or /personal:{$native<name>}");
        }
        self.say-a-checked-file($f, @p);
        so @p && !$native;
    }

    method say-a-checked-file($f, @p) {
        if $!g.brief { $!w.say((@p ?? 'invalid' !! 'valid') ~ "	" ~ $f.Str ~ "	" ~ @p.join('; ')); return }
        $!w.say(@p ?? "{glyph('no')} {$f.Str}: {@p.join('; ')}" !! "{glyph('yes')} {$f.Str}");
    }
}

#| The slash commands here: what each is, where it comes from, and any
#| file that is not one, with why.
sub cmd-commands(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ !.starts-with('--') });
    my $json = $g.json-out || is-in('--json', @args);
    my ($all, $bad) = commands-here($env, $g);
    my $said = CommandsSaid.new(
        :$env,
        :$g,
        :@a,
        json => so $json,
        all  => @$all,
        :$bad,
        w    => $env.stdout,
    );
    given @a[0] // 'list' {
        when 'list'  { return $said.list }
        when 'show'  { return $said.show }
        when 'check' { return $said.check }
        default { return usage-error($env, 'commands', "it is list, show or check, not '$_'") }
    }
}

# ----------------------------------------------------------------- help

#| What the help screens need to make their examples the person's own:
#| the configured aliases, whether a trust file exists, the dp binding.
sub help-ctx(Env $env --> Hash) {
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
sub usage-error(Env $env, Str $topic, Str $line = '' --> Int) {
    interaction-note("usage $topic" ~ ($line ne '' ?? ": $line" !! ''));
    $env.stderr.say("{glyph('no')} 321 $topic: $line") if $line ne '';
    with topic($topic) { $env.stderr.print(help-topic($_, help-ctx($env))) }
    else { $env.stderr.print(help-for([$topic], help-ctx($env))[0]) }
    EXIT-USAGE;
}

# ------------------------------------------------------------------ key

my sub say-a-new-key(Env $env, IO::Path $home, %pub --> Int) {
    my $w = $env.stdout;
    $w.say(header('key new', "{%pub<keyId>} made"));
    $w.say('');
    $w.say($_) for flat row-lines('key:', key-path($home).Str), row-lines('public key:', %pub<publicKey>.Str);
    $w.say('');
    $w.say('Receipts from this 321 are signed with it from now on. '
        ~ 'A signature says a receipt is as it was issued; it never says the work is right.');
    $w.say('');
    $w.say(next-text('pin the public key where receipts are checked; this shows it again', '321 key'));
    0;
}

my sub say-there-is-no-key(Env $env, Global $g, IO::Path $home --> Int) {
    my $w = $env.stdout;
    if $g.json-out { $w.say(encode-json(%())); return 0 }
    return 0 if $g.brief;
    $w.say(header('key', 'none yet'));
    $w.say('');
    $w.say($_) for flat row-lines('key:', "none at {key-path($home)}"),
                        row-lines('receipts:', 'unsigned until there is one');
    $w.say('');
    $w.say(next-text('make one', '321 key new'));
    0;
}

my sub say-the-key(Env $env, IO::Path $home, %pub --> Int) {
    my $w = $env.stdout;
    $w.say(header('key', %pub<keyId>.Str));
    $w.say('');
    $w.say($_) for flat row-lines('key:', key-path($home).Str),
                        row-lines('public key:', %pub<publicKey>.Str),
                        row-lines('receipts:', 'signed with it');
    $w.say('');
    $w.say('A signature says a receipt is as it was issued; it never says the work is right.');
    0;
}

my sub key-new(Env $env, Global $g, IO::Path $home --> Int) {
    my %pub = (try new-key($home)) // %();
    if $! { $env.stderr.say("321 key: {$!.message}"); return EXIT-FAILED }
    if $g.json-out { $env.stdout.say(encode-json(%pub)); return 0 }
    if $g.brief { $env.stdout.say(brief-line(%pub<keyId>, %pub<publicKey>, key-path($home))); return 0 }
    say-a-new-key($env, $home, %pub);
}

my sub key-show(Env $env, Global $g, IO::Path $home --> Int) {
    my $k = try load-key($home);
    if $! { $env.stderr.say("321 key: {$!.message}"); return EXIT-FAILED }
    return say-there-is-no-key($env, $g, $home) without $k;
    my $w = $env.stdout;
    my %pub = public-part(%$k);
    if $g.json-out { $w.say(encode-json(%pub)); return 0 }
    if $g.brief { $w.say(brief-line(%pub<keyId>, %pub<publicKey>, key-path($home))); return 0 }
    say-the-key($env, $home, %pub);
}

#| The runtime's signing key: show it, or make one.  With a key under the
#| home every receipt this 321 writes is signed over its digest; the
#| public half is what an issuer pins to check them.
sub cmd-key(Env $env, Global $g, @args --> Int) {
    my $home = home-of($env);
    my $sub = @args ?? @args[0] !! 'show';
    given $sub {
        when 'new'  { key-new($env, $g, $home) }
        when 'show' { key-show($env, $g, $home) }
        default { usage-error($env, 'key', "there is no 'key $sub'") }
    }
}

#| `321 version`: which 321 this is, as words or, with --json, a document.
sub cmd-version(Env $env, Global $g --> Int) {
    $env.stdout.say($g.json-out ?? encode-json(%( schema => '321.version.v1', version => VERSION )) !! "321 {VERSION}");
    0;
}

# -------------------------------------------------------------- receipt

#| A run's receipt as a person reads it: what was asked, what happened,
#| what ran it, what changed, what was checked and what was not, the
#| authority, the time and cost, the lessons, what was said since, the
#| signature.  --json is the evidence document; --brief a line a row.
sub receipt-show(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    return usage-error($env, 'receipt', 'which run? its id or the last three characters') unless @a == 1;
    my $home = home-of($env);
    my ($rd, $err) = find-run(@a[0], $home);
    without $rd {
        $env.stderr.say("321 receipt show: $err");
        $env.stderr.say(next-text('see your runs and their ids', '321 status'));
        return EXIT-USAGE;
    }
    default-registry($env.stderr);      # the harnesses' own names, as each adapter gives them
    my %e = run-evidence($rd, $home);
    if $json { $env.stdout.say(encode-json(%e)); return 0 }
    my @s = evidence-sections(%e);
    return say-the-evidence-as-records($env, @s) if $g.brief;
    say-the-evidence-as-a-screen($env, $rd, %e, @s);
}

#| The receipt for a tool: a line a row, under its section's title.
my sub say-the-evidence-as-records(Env $env, @s --> Int) {
    for @s -> %s { $env.stdout.say(brief-line(%s<title>, .[0], .[1])) for %s<rows>.list }
    0;
}

#| The receipt for a person: each section under its title, a row a line
#| with its mark, then the next step.
my sub say-the-evidence-as-a-screen(Env $env, $rd, %e, @s --> Int) {
    my $w = $env.stdout;
    my %r = %e<receipt>;
    my $how-it-ended = %r ?? ", {last-word((%r<status> // '').Str)}" !! ', not ended';
    $w.say(header('receipt show', "{$rd.short}" ~ $how-it-ended));
    for @s -> %s {
        $w.say('');
        $w.say(%s<title>.lc);
        for %s<rows>.list -> ($k, $t, $tone) { say-an-evidence-row($w, $k, $t, $tone) }
    }
    $w.say('');
    $w.say(%e<outcome>
        ?? next-text('the receipt as a file', "321 receipt verify {$rd.receipt-file}")
        !! next-text('say what came of it', "321 outcome {$rd.short} accepted"));
    0;
}

#| One row of a receipt's section: its mark, then the row, wrapped under it.
my sub say-an-evidence-row($w, $k, $t, $tone) {
    my @l = row-lines($k, $t);
    $w.say("  {mark-of-a-tone($tone)} " ~ @l[0]);
    $w.say("    " ~ $_) for @l[1 .. *];
}

#| The mark a row's tone is shown with: held, failed, waiting, or none.
my sub mark-of-a-tone($tone) {
    return glyph('yes')     if $tone eq 'ok';
    return glyph('no')      if $tone eq 'bad';
    return glyph('unknown') if $tone eq 'wait';
    ' ';
}

#| The words of `321 receipt verify`: the file, and the key it is to be
#| checked against when one was given; and, for a word it does not take,
#| what to say of it, so an option is never read as the file.
my sub receipt-verify-words(@rest --> List) {
    my ($file, $key) = (Str, Str);
    my $i = 0;
    while $i < @rest {
        given @rest[$i] {
            when '--key' { $i++; $key = @rest[$i] // Str }
            when /^ '--key=' (.*) $/ { $key = ~$0 }
            when .starts-with('-') && $_ ne '-' { return (Str, Str, not-a-verify-word($_)) }
            default { $file = $_ }
        }
        $i++;
    }
    ($file, $key, Str);
}

#| What is said of an option `receipt verify` does not take.
my sub not-a-verify-word($word --> Str) { "verify takes a receipt file and --key B64, not '$word'" }

#| This home's own public key, for a receipt given no other; undefined
#| when the home has none.
my sub public-key-of-this-home(Env $env --> Str) {
    my $k = try load-key(home-of($env));
    $k.defined ?? $k<publicKey> !! Str;
}

my sub say-a-receipt-verified(Env $env, Str $file, $r, Str $id --> Int) {
    my $w = $env.stdout;
    $w.say(header('receipt verify', $file));
    $w.say('');
    $w.say("{glyph('yes')} verified: the digest matches the content and the signature holds under key $id");
    $w.say('');
    $w.say($_) for flat row-lines('receipt:', $r<receiptId>.Str),
                        row-lines('package:', $r<packageId>.Str),
                        row-lines('key:', $id.Str);
    $w.say('');
    $w.say('That says the receipt is as it was issued; it never says the work is right.');
    0;
}

#| Check a receipt file: its digest against its content, and its signature
#| against a public key (--key <base64>, else this home's own).
my sub receipt-verify(Env $env, Global $g, @rest --> Int) {
    my ($file, $key, $not-taken) = receipt-verify-words(@rest);
    with $not-taken { return usage-error($env, 'receipt', $_) }
    without $file { return usage-error($env, 'receipt', 'which file?') }
    my $r = try parse-json($file.IO.slurp);
    if $! || $r !~~ Associative {
        $env.stderr.say("321 receipt verify: {$file} is not a receipt: {$!.message // 'not a JSON object'}");
        $env.stderr.say(next-text('the last runs are listed, each with its receipt, under', '321 status'));
        return EXIT-FAILED;
    }
    $key //= public-key-of-this-home($env);
    without $key {
        $env.stderr.say("321 receipt verify: no key to check against: give --key <base64>, or make this 321's own");
        $env.stderr.say(next-text('make one', '321 key new'));
        return EXIT-USAGE;
    }
    my $id = try verify-receipt(%$r, $key);
    if $! {
        $env.stderr.say("321 receipt verify: {$file}: {$!.message}");
        $env.stderr.say(next-text('check it against the key it was signed with', "321 receipt verify $file --key B64"));
        return EXIT-FAILED;
    }
    if $g.brief { $env.stdout.say(brief-line('verified', $r<receiptId>, $r<packageId>, $id)); return 0 }
    say-a-receipt-verified($env, $file, $r, $id);
}

#| `321 receipt show RUN` and `321 receipt verify FILE`.
sub cmd-receipt(Env $env, Global $g, @args --> Int) {
    my $sub = @args ?? @args[0] !! '';
    return receipt-show($env, $g, @args[1 .. *]) if $sub eq 'show';
    return usage-error($env, 'receipt', 'say what to do') if $sub eq '';
    return usage-error($env, 'receipt', "there is no 'receipt $sub'") unless $sub eq 'verify';
    receipt-verify($env, $g, @args[1 .. *]);
}

#| `321 help [<command>]`: one screen at a time.
sub cmd-help(Env $env, @args --> Int) {
    my ($text, $known) = help-for(@args.grep({ !.starts-with('-') }), help-ctx($env));
    unless $known { $env.stderr.print($text); return EXIT-USAGE }
    $env.stdout.print($text);
    0;
}

# --------------------------------------------------------------- status

#| One run's line on the status screen, from its directory under
#| ~/.321/runs: when it started, which agent, what was asked, how it
#| ended, and the question it is waiting on if it ended blocked.  A
#| directory with a package but no receipt is a run that has not ended.
sub run-summary(IO::Path $dir, %alias-of --> Hash) {
    my %wp = (try parse-json($dir.add('work-package.json').slurp)) // %();
    my %r  = $dir.add('receipt.json').f ?? (try parse-json($dir.add('receipt.json').slurp)) // %() !! %();
    my $id = (%wp<agent><id> // %r<agent><id> // '').Str;
    my $agent = %alias-of{$id} // $id;
    %(
        packageId => $dir.basename,
        startedAt => (%r<startedAt> // %wp<issuedAt> // '').Str,
        agent     => $agent,
        objective => (%wp<objective> // '').Str,
        status    => (%r ?? %r<status>.Str !! 'running'),
        blockedOn => (%r<blockedOn> // '').Str,
        summary   => (%r<summary> // '').Str,
        receipt   => $dir.add('receipt.json').Str,
    );
}

#| How long ago, as a person says it: "just now", "5 mins ago", "3 hours
#| ago", "yesterday", "4 days ago"; beyond a week the date, with the year
#| once it differs.  A run is placed by how far back it is, not by a clock.
sub when-text(Str $iso, DateTime :$now = DateTime.now --> Str) is export {
    return '' if $iso eq '';
    my $d = try DateTime.new($iso);
    return '' without $d;
    my $s = ($now - $d).Int;
    return 'just now'           if $s < 60;
    my $m = $s div 60;
    return "$m min{$m == 1 ?? '' !! 's'} ago" if $m < 60;
    my $h = $s div 3600;
    return "$h hour{$h == 1 ?? '' !! 's'} ago" if $h < 24;
    my $days = $now.local.Date - $d.local.Date;
    return 'yesterday'          if $days <= 1;
    return "$days days ago"     if $days < 7;
    my $l = $d.local;
    my $md = sprintf('%d %s', $l.day, <Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec>[$l.month - 1]);
    $l.year == $now.local.year ?? $md !! "$md {$l.year}";
}

sub trim-to(Str $s, Int $n --> Str) { $s.chars <= $n ?? $s !! $s.substr(0, $n - 1) ~ '…' }

#| Who a person is addressing, in a few words after the agent's name: the
#| package's own byline (identity.byline, written to be remembered), or
#| failing that the first clause of its role.
sub agent-byline(%m --> Str) {
    my $b = (%m<identity><byline> // '').trim;
    return $b if $b ne '';
    trim-to((%m<identity><role> // '').split(/ <[:;,.]> /, 2)[0].trim, 40);
}

#| What `321 status` has to say, worked out once: where this is, who can
#| be asked, how receipts are signed and the last runs; then said as a
#| document, as records, or on the screen.
my class StatusSaid {
    has Env $.env;
    has Global $.g;
    has @.args;
    has Int $.want;          # how many of the last runs to show
    has %!ctx;
    has $!home;
    has $!workspace;
    has $!kind;
    has $!cfg;
    has $!iz4;               # the workspace's IZ4 file, where it has one
    has @!harnesses;
    has $!key;
    has $!runs;
    has @!runs;              # the last runs, newest first
    has $!total;
    has @!agents;
    has $!done;              # how many of the runs shown completed
    has $!w;

    submethod TWEAK {
        $!w = $!env.stdout;
        %!ctx = help-ctx($!env);
        $!home = home-of($!env);
        ($!workspace, $!kind) = resolve-workspace($!g.workspace);
        $!cfg = try trust-of($!env);
        my %alias-of = $!cfg.defined ?? $!cfg.aliases.kv.map(-> $a, $id { $id.Str => $a }).Hash !! %();

        # the workspace and whether its IZ4 is enforced in a harness that is here
        $!iz4 = $!workspace ne '' ?? find-iz4-file($!workspace) !! IO::Path;
        @!harnesses = self.how-the-harnesses-here-hold-the-iz4;

        # receipt signing
        $!key = try load-key($!home);

        # the last runs, newest first
        $!runs = $!home.add('runs');
        my @dirs = $!runs.d ?? $!runs.dir.grep(*.d).sort(*.basename).reverse !! ();
        @!runs = @dirs.head($!want).map({ run-summary($_, %alias-of) });
        $!total = @dirs.elems;
        @!agents = @(%!ctx<agents> // []);
        $!done = @!runs.grep({ .<status> eq 'completed' | 'no_change' }).elems;
    }

    #| In the controller's own words: the headline iz4 status gives for each
    #| harness that is here (aware, enforced, ...), never a reading of ours.
    method how-the-harnesses-here-hold-the-iz4(--> List) {
        return () unless $!iz4.defined && $!iz4.f;
        my @harnesses;
        my $controller = controller-named('iz4');
        for harness-adapters($!env).grep({ .detect.available }) -> $a {
            my %s = (try enforcement-status($a, $controller, $!workspace.IO)) // %();
            next unless %s;
            @harnesses.push(%( harness => $a.name, headline => (%s<headline> // '').Str ));
        }
        @harnesses.List;
    }

    method where-this-is(--> Str) {
        return 'no workspace (not inside a git repository)' if $!workspace eq '';
        "$!workspace ($!kind)" ~ self.how-its-iz4-is-held;
    }

    #| The workspace's IZ4, as a clause: absent, present, or how each
    #| harness here holds it.
    method how-its-iz4-is-held(--> Str) {
        return ', no IZ4' unless $!iz4.defined && $!iz4.f;
        return ', IZ4 present' unless @!harnesses;
        ', IZ4 ' ~ @!harnesses.map({ "{.<headline>.lc} in {.<harness>}" }).join('; ');
    }

    method how-receipts-are-signed(--> Str) {
        $!key.defined ?? "signed with key {public-part(%$!key)<keyId>}" !! 'unsigned (no key; 321 key new makes one)';
    }

    method answer(--> Int) {
        return self.say-the-document if $!g.json-out || is-in('--json', @!args);
        return self.say-the-records if $!g.brief;
        self.say-the-screen;
    }

    method say-the-document(--> Int) {
        $!env.stdout.say(encode-json-pretty(%(
            schema    => 'status.v1',
            version   => VERSION,
            host      => $*KERNEL.hostname.Str,
            workspace => %(
                path      => $!workspace,
                kind      => $!kind,
                iz4       => ($!iz4.defined && $!iz4.f ?? $!iz4.Str !! ''),
                harnesses => @!harnesses,
            ),
            trust     => %(
                path   => ($!cfg.defined ?? $!cfg.path.Str !! ''),
                exists => %!ctx<trust-exists>,
                agents => %!ctx<agents>,
            ),
            deploy    => %(
                bound   => %!ctx<dp-bound>,
                bin     => %!ctx<dp-bin>,
                execute => %!ctx<dp-execute>,
            ),
            receipts  => %(
                signed => $!key.defined,
                keyId  => ($!key.defined ?? public-part(%$!key)<keyId> !! ''),
            ),
            runs      => %(
                total  => $!total,
                recent => @!runs,
            ),
        )));
        0;
    }

    #| One run per line, newest first, for a tool: when (ISO 8601), agent,
    #| status, what was asked, what it waits on.
    method say-the-records(--> Int) {
        for @!runs {
            $!env.stdout.say(brief-line(.<startedAt>, .<agent>, run-word(.<status>), .<objective>, .<blockedOn>));
        }
        0;
    }

    method say-the-screen(--> Int) {
        $!w.say(header('status'));
        $!w.say(subtitle(VERSION, $*KERNEL.hostname.Str));
        $!w.say('');
        self.say-the-runtime;
        self.say-the-last-runs;
        self.say-the-next-step;
        0;
    }

    method row(Str $label, Str $value) { $!w.say(sprintf('%-13s %s', $label, $value)) }

    method say-the-runtime {
        self.row('here:', self.where-this-is);
        self.row('agents:', @!agents
            ?? "{@!agents.elems} configured ({trim-to(@!agents.join(', '), 40)}); trust: {$!cfg.path}"
            !! (%!ctx<trust-exists> ?? "none configured in {$!cfg.path}" !! 'none; no trust file yet'));
        my $bound   = %!ctx<dp-bound> ?? "dp bound ({%!ctx<dp-bin>})" !! 'dp not bound (DP_BIN unset)';
        my $execute = %!ctx<dp-execute> ne ''
            ?? "enabled for {%!ctx<dp-execute>}"
            !! 'not enabled here (DP_EXECUTE unset)';
        self.row('deploy:', $bound ~ '; execute ' ~ $execute);
        self.row('receipts:', self.how-receipts-are-signed);
        $!w.say('');
    }

    method say-the-last-runs {
        if @!runs { self.say-each-of-the-last-runs }
        else      { self.row('last runs:', 'none yet') }
        $!w.say('');
    }

    method say-each-of-the-last-runs {
        my $more = $!total > @!runs ?? ' (321 status --runs N for more)' !! '';
        self.row('last runs:', "{@!runs.elems} of $!total, " ~ "$!done completed" ~ $more);
        $!w.say(self.line-of-a-run($_)) for @!runs;
        $!w.say('  a receipt says what ran and what changed, never that the work is right');
    }

    #| One run in three columns: how long ago, what was asked as it was
    #| typed, and how it ended; a question it waits on follows its line.
    method line-of-a-run(%r --> Str) {
        my $line = sprintf('  %-13s %-44s %s',
            when-text(%r<startedAt>), trim-to("{%r<agent>} {%r<objective>}", 44), last-word(%r<status>));
        $line ~= '   ' ~ trim-to(%r<blockedOn>, 40) if %r<blockedOn> ne '';
        $line;
    }

    method say-the-next-step {
        # the next step: the newest run waiting on a person wins
        my $blocked = @!runs.first({ .<status> eq 'blocked' && .<blockedOn> ne '' });
        # an older failure that later runs moved past is not news
        my $failed  = @!runs && @!runs[0]<status> eq 'failed' ?? @!runs[0] !! Nil;
        my $running = @!runs.first({ .<status> eq 'running' });
        $!w.say(self.next-step-after($blocked, $running, $failed));
        # a clean state is said last, plainly, and only when it is so: every
        # run shown ended completed and nothing waits on the person
        if @!runs && $!done == @!runs && !$blocked && !$running && !$failed {
            $!w.say('');
            $!w.say(all-well('clear',
                "the last {many-of(@!runs.elems, 'run')} completed and nothing is waiting on you."));
        }
    }

    #| The one next step: a run waiting on an answer comes first, then one
    #| that has not ended, then the last run failing; else what to ask.
    method next-step-after($blocked, $running, $failed --> Str) {
        with $blocked {
            return next-text("a run is waiting on an answer: {.<blockedOn>}", "321 {.<agent>} {.<objective>} <answer>");
        }
        with $running {
            return next-text('a run has not ended; its directory has the package but no receipt yet',
                "ls {$!runs.add(.<packageId>)}");
        }
        with $failed {
            return next-text('the last run failed; its receipt names the cause. Fix that, then ask again',
                "321 {.<agent>} {.<objective>}");
        }
        my $first = @!agents ?? @!agents[0] !! 'helper';
        return next-text('no agent is configured yet; set one up', '321 help trust') unless @!agents;
        return next-text('make a first run', "321 $first status") unless @!runs;
        next-text('ask the next thing', "321 $first <request...>");
    }
}

#| `321 status`: what is going on with this 321, on one screen: the
#| runtime, the workspace and its IZ4, the agents, the deploy binding,
#| receipt signing, the last runs, and the next step the newest run that
#| needs a person is waiting for.  This is the runtime's own state; an
#| agent's `status` request (321 <agent> status) is the engine's view of
#| services, a different thing.
sub cmd-status(Env $env, Global $g, @args --> Int) {
    my $want = 5;
    if @args && @args[0] eq '--runs' {
        my $said = (@args[1] // '5').Str;
        return usage-error($env, 'status', "--runs takes a number of runs, not '$said'") unless $said ~~ / ^ \d+ $ /;
        $want = $said.Int max 1;
    }
    elsif @args && @args[0] ne '--json' {
        return usage-error($env, 'status', "it takes --runs N, --json and --brief, not '{@args[0]}'");
    }
    StatusSaid.new(:$env, :$g, :@args, :$want).answer;
}

# ------------------------------------------------------------------ run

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

sub cmd-run(Env $env, Global $g, @args --> Int) {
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

# ------------------------------------------------------------- inspection

#| The agent a name stands for: the local package by path when one was
#| named, else the one trust configuration resolves.  Returns (package,
#| error) so a caller can say what it was looking for.
sub load-agent-named($cfg, Global $g, Str $name --> List) is export {
    if $g.package-dir ne '' {
        my $a = try load-path($g.package-dir.IO);
        return (Nil, $!.message) if $!;
        return (Nil, "the package at {$g.package-dir} is {$a.id}, not $name")
            if $a.id ne $name && $a.manifest<name> ne $name;
        return ($a, Str);
    }
    my $a = try load-resolved($cfg.resolve($name));
    return (Nil, $!.message) if $!;
    ($a, Str);
}

#| One agent, for a person deciding which one to ask: what it is for, what
#| each skill it carries says it does, and what the package asks to be
#| allowed and refuses outright.  Every description is the package's own
#| words, shown as the claim it is - a profile is not evidence of
#| anything, and what a run may actually do is this intersected with the
#| caller's grants and local policy (authority-is-intersection.cli.321.do).
#| `321 whois <agent>`: an introduction to one agent, for a person about
#| to address it.  The same screen answers `321 agents <agent>`.
sub cmd-whois(Env $env, Global $g, @args --> Int) {
    unless @args == 1 && !@args[0].starts-with('-') {
        return usage-error($env, 'whois', @args
            ?? "it takes one agent's name, not '{@args.join(' ')}'"
            !! 'say which agent; 321 agents lists them');
    }
    cmd-agent-profile($env, $g, @args[0]);
}

#| What the harnesses on this machine would let an agent do by a means of
#| their own, a browser being the first: of the capabilities its package
#| asks for or accepts, each that some harness has such a means for, and
#| whether a harness that can hold the agent has it usable here now.
#| This reports a machine and grants nothing: a run still needs the
#| capability granted, and is placed by its grants and policy.
sub means-here(%manifest, @adapters --> List) is export {
    my @may = (|@(%manifest<capabilities><required> // []), |@(%manifest<capabilities><optional> // [])).unique;
    my @needs = @(%manifest<harness><requires> // []);
    @may.map(-> $cap { means-for($cap, @needs, @adapters) }).grep(*.elems).List;
}

sub means-for(Str $cap, @needs, @adapters --> Hash) {
    my @with = @adapters.grep({ .native{$cap}:exists });
    return %() unless @with;
    my @why = @with.map(-> $a { $a => why-not-here($a, $cap, @needs) });
    my $ok = @why.first({ .value eq '' });
    my $a = ($ok // @why.head).key;
    %(
        capability => $cap,
        harness    => $a.name,
        means      => ($a.native{$cap}<means> // '').Str,
        here       => $ok.defined,
        reason     => ($ok.defined ?? '' !! @why.head.value),
    );
}

#| Why one harness cannot lend an agent its own means for a capability
#| here; '' when it can.
sub why-not-here(Adapter $a, Str $cap, @needs --> Str) {
    return "{harness-display($a.name)} is not installed here" unless $a.detect.available;
    my %e = $a.enforcement;
    my @lack = @needs.grep({ !%e{$_} });
    return "{harness-display($a.name)} cannot enforce {@lack.join(', ')}, which the agent requires" if @lack;
    $a.native-here($cap).subst(/^ 'not found: ' /, '');
}

#| An agent introduced to a person about to address it: the screen of
#| `321 whois NAME`.  Each line is the package's own field under its own
#| label.
my class AgentIntroduced {
    has Str $.name;         #= as the person typed it
    has $.agent;
    has %.m;                #= its manifest
    has @.means;            #= what a harness here has of its own for it
    has $.w;

    method say(--> Int) {
        self.say-who-it-is;
        self.say-its-skills;
        self.say-what-it-may-do;
        self.say-what-a-harness-here-has-for-it;
        self.say-its-trust-and-what-next;
        0;
    }

    method row(Str $k, Str $v) { $!w.say($_) for flat row-lines($k, $v) }

    # a skill and what it is for, in a column of its own so a long name
    # never pushes the words it explains out of line
    method note(Str $n, Str $t) {
        my @l = wrap-at($t, 54);
        $!w.say(sprintf('  %-14s %s', $n, @l[0] // ''));
        $!w.say((' ' x 17) ~ $_) for @l[1 .. *];
    }

    method say-who-it-is {
        $!w.say(header('whois', "{%!m<displayName>}, {agent-byline(%!m)}"));
        $!w.say(subtitle("{%!m<id>} {%!m<version>}", $!agent.level));
        $!w.say('');
        # The introduction: its reason for being, its personality, and its ways
        # of working (how it speaks, how it decides), then its skills and what
        # it may do.  Each line is the package's own field under its own label:
        # joining two of them into a sentence would be writing words the
        # publisher did not.
        self.row('is for:', %!m<identity><role>);
        for ('personality:', 'personality'), ('speaks:', 'tone'), ('decides:', 'decisionStyle') -> ($label, $field) {
            my $v = (%!m<identity>{$field} // '').trim;
            self.row($label, $v) if $v ne '';
        }
    }

    method say-its-skills {
        my @skills = (try $!agent.skill-notes) // ();
        return unless @skills;
        $!w.say('');
        self.row('skills:', "{many-of(@skills.elems, 'skill')}, as the package describes them");
        self.note(.<name>, .<what>) for @skills;
    }

    method say-what-it-may-do {
        my @req = @(%!m<capabilities><required> // []);
        my @opt = @(%!m<capabilities><optional> // []);
        my @no  = @(%!m<capabilities><denied> // []);
        $!w.say('');
        self.row('may:', 'what it asks to be allowed, and what it refuses even if offered');
        $!w.say("  {glyph('yes')} {capability-plain($_)}") for @req;
        $!w.say("  {glyph('unknown')} {capability-plain($_)}, if you grant it") for @opt;
        $!w.say("  {glyph('no')} {capability-plain($_)}") for @no;
        $!w.say("  a run gets that, your grants and this machine's policy, intersected");
    }

    method say-what-a-harness-here-has-for-it {
        return unless @!means;
        $!w.say('');
        self.row('here:', 'what a harness on this machine has of its own for it');
        $!w.say('  ' ~ means-line($_)) for @!means;
    }

    method say-its-trust-and-what-next {
        $!w.say('');
        self.row('trust:', $!agent.label);
        self.row('note:', $_) for $!agent.warnings;
        $!w.say('');
        $!w.say(next-text(
            'ask it; nothing is committed, so you read the change and commit it',
            "321 $!name <request...>",
        ));
    }
}

sub cmd-agent-profile(Env $env, Global $g, Str $name --> Int) {
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my ($agent, $err) = load-agent-named($cfg, $g, $name);
    with $err {
        $env.stderr.say("321: $err");
        $env.stderr.say($cfg.configured.elems
            ?? next-text('see who is configured here', '321 agents')
            !! next-text('configure an agent first', '321 help trust'));
        return EXIT-DENIED;
    }
    my %m = $agent.manifest;
    my $w = $env.stdout;
    my @means = means-here(%m, default-registry($env.stderr).all);
    if $g.brief {
        $w.say(brief-line(%m<id>, %m<version>, $agent.level, agent-byline(%m), %m<identity><role>,
                          @means.grep(*<here>).map(*<capability>).join(',')));
        return 0;
    }
    AgentIntroduced.new(:$name, :$agent, :%m, :@means, :$w).say;
}

#| One line for a means of a harness's own: there to be used, or why not.
sub means-line(%m --> Str) {
    my $by = "{%m<capability>} by {%m<means>} on {harness-display(%m<harness>)}";
    %m<here> ?? "{glyph('yes')} $by; a run needs the grant" !! "{glyph('no')} $by: not here: {%m<reason>}";
}

sub cmd-agents(Env $env, Global $g, @args --> Int) {
    return cmd-agent-profile($env, $g, @args[0]) if @args == 1 && !@args[0].starts-with('-');
    return usage-error($env, 'agents', "it takes one agent's name or none, not '{@args.join(' ')}'") if @args;
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my @list = $cfg.configured;
    if $g.brief {
        $env.stdout.say(brief-line(.id.Str, .level, ($_.pin.defined ?? .pin<version> !! ''), .alias)) for @list;
        return 0;
    }
    return say-the-agents-as-a-document($env, $cfg, @list) if $g.json-out;
    return say-there-are-no-agents($env, $cfg) unless @list;
    say-the-agents-as-a-screen($env, $cfg, @list);
}

#| The agents configured here, as a document for a program.
my sub say-the-agents-as-a-document(Env $env, $cfg, @list --> Int) {
    my @agents = @list.map({ %(
        id      => .id.Str,
        level   => .level,
        version => (.pin.defined ?? .pin<version> !! Nil),
        alias   => (.alias || Nil),
    ) });
    $env.stdout.say(encode-json(%(
        schema => '321.agents.v1',
        trust  => $cfg.path.Str,
        agents => [ @agents ],
    )));
    0;
}

#| No agent is configured yet: say where one goes.
my sub say-there-are-no-agents(Env $env, $cfg --> Int) {
    $env.stdout.print(calm("No agents are configured in {$cfg.path}",
        'Add a pinned publisher package or a local package there, '
            ~ 'or run an unsigned local package by path with --package-dir DIR.',
        :next(['help trust' => 'how a package is pinned or a local one named'])));
    0;
}

#| The agents configured here, a line each, and how to meet one.
my sub say-the-agents-as-a-screen(Env $env, $cfg, @list --> Int) {
    $env.stdout.say(header('agents'));
    $env.stdout.say(subtitle("{many-of(@list.elems, 'agent')} configured", $cfg.path.Str));
    $env.stdout.say('');
    for @list -> $r {
        my $alias = $r.alias ne '' ?? '  alias ' ~ $r.alias !! '';
        my $version = $r.pin.defined ?? '  ' ~ $r.pin<version> !! '';
        $env.stdout.say(sprintf('%-32s %-12s%s%s', $r.id.Str, $r.level, $version, $alias));
    }
    my $first = @list[0].alias ne '' ?? @list[0].alias !! @list[0].id.Str;
    $env.stdout.say('');
    $env.stdout.say(next-text('read what one of them is for', "321 agents $first"));
    $env.stdout.say("then:  ask one of them");
    $env.stdout.say("       321 $first <request...>");
    0;
}

#| What the prompt package says it is: its agent.json.
my sub prompt-package-manifest(--> Str) {
    q:to/JSON/;
        {
          "schema": "agent-package.v1",
          "id": "local/prompt",
          "name": "prompt",
          "displayName": "Prompt",
          "version": "0.1.0",
          "publisher": { "domain": "" },
          "licence": { "spdx": "Apache-2.0" },
          "identity": {
            "role": "a reader that answers one question about the files it can see, in text, and changes nothing",
            "byline": "the plain-spoken page reader",
            "tone": "direct"
          },
          "prompts": ["prompts/identity.md"],
          "capabilities": {
            "required": ["repo.read", "model.text"],
            "optional": [],
            "denied": ["repo.write", "files.write", "shell.run", "net.fetch", "deploy.invoke"]
          },
          "harness": { "requires": ["tool_allowlist", "structured_output"] },
          "placement": { "allowed": ["client", "server"] },
          "outputSchemas": { "default": "schemas/outcome.json" }
        }
        JSON
}

#| What the prompt package tells the model it is.
my sub prompt-package-identity(--> Str) {
    q:to/MD/;
        You answer the question in the work below by reading the repository you are given, and you reply in text only.

        You change nothing: no file is created, edited or deleted, and no command is run. If the question cannot be answered from what you can see, say what is missing instead of guessing.

        Put the whole answer in `summary`. When the work asks for a file's content, `summary` is that content and nothing else.
        MD
}

#| The shape the prompt package answers in.
my sub prompt-package-outcome-schema(--> Str) {
    q:to/JSON/;
        {
          "type": "object",
          "additionalProperties": false,
          "required": ["status", "summary"],
          "properties": {
            "status": {"type": "string", "enum": ["changed", "no_change", "blocked"]},
            "summary": {"type": "string", "description": "The whole answer, as text."},
            "blocked_on": {"type": "string", "description": "When status is blocked, the single thing that is missing."},
            "conditions": {"type": "array",
              "description": "One element per done condition, in the order they were given.",
              "items": {"type": "object", "required": ["met"],
                "properties": {"met": {"type": "boolean"}, "proof": {"type": "string"}}}}
          }
        }
        JSON
}

#| The packages built into the runtime, written out on request so a
#| caller with only the binary can use them by path.  `prompt` is the
#| prompt-only package (packages/prompt in the repository).
sub builtin-packages(--> Hash) {
    %( prompt => %(
        'agent.json' => prompt-package-manifest(),
        'prompts/identity.md' => prompt-package-identity(),
        'schemas/outcome.json' => prompt-package-outcome-schema(),
    ) );
}

#| Write a built-in package under $home/packages/<name> if it is not
#| already there, word for word, with its DIGEST; returns the directory.
sub materialise-builtin(Str $name, IO::Path $home --> IO::Path) is export {
    my %files = builtin-packages(){$name} // die "no built-in package named $name";
    my $dir = $home.add('packages').add($name);
    my $same = $dir.d && %files.kv.map(-> $rel, $text { $dir.add($rel).f && $dir.add($rel).slurp eq $text }).all.so;
    write-the-package(%files, $dir, $home) unless $same;
    $dir;
}

#| A built-in package's files written out word for word, then its DIGEST.
my sub write-the-package(%files, IO::Path $dir, IO::Path $home) {
    mkdir-private($home);
    mkdir-p($dir);
    for %files.kv -> $rel, $text {
        my $f = $dir.add($rel);
        mkdir-p($f.parent);
        $f.spurt($text);
    }
    write-digest-file($dir, compute($dir)[0]);
}

# ------------------------------------------------------------------- log

#| The number of days after --days, taken from the words left.
my sub days-said(@rest --> Int) {
    my $v = (@rest.shift // '').Str;
    X::Do321::Usage.new(message => "--days takes a number of days, not '$v'").throw
        unless $v ~~ / ^ \d+ $ / && $v.Int > 0;
    $v.Int;
}

#| The crew member after --agent, taken from the words left.
my sub agent-said(@rest --> Str) {
    my $agent = (@rest.shift // '').Str;
    X::Do321::Usage.new(message => 'say which crew member: 321 agents lists them').throw
        if $agent eq '' || $agent.starts-with('-');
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
sub cmd-log(Env $env, Global $g, @args --> Int) {
    my ($days, $agent, $json) = try log-options($g, @args);
    if $! { return usage-error($env, 'log', $!.message) }
    my $dir   = home-of($env).add('runs');
    # One reading opens at most this many receipts; the screen says so
    # when it stopped there, rather than letting a count look complete.
    constant CAP = 500;
    my @runs  = read-runs($dir, :$days, :$agent, :cap(CAP));
    my %tally = tally(@runs);
    my $capped = @runs.elems >= CAP;

    return say-log-as-records($env, @runs) if $g.brief;
    if $json { $env.stdout.say(log-json(@runs, %tally, :$days, :$agent, dir => $dir.Str)); return 0 }
    say-log-as-a-screen($env, @runs, %tally, $dir, :$days, :$agent, :$capped);
}

# ------------------------------------------------- value, outcomes, lessons

my sub learn-say(Env $env, @lines) { $env.stdout.say($_) for @lines }

my sub who-am-i(--> Str) { (%*ENV<USER> // 'someone') }

#| The place a command is typed in: the repository of --workspace, or of
#| this directory; '' when it is in none.
my sub place-here(Global $g --> Str) { place-of(resolve-workspace($g.workspace)[0]) }

#| What to say, and the one thing to do, where there is no repository.
my sub no-place(Env $env, Str $what, Str $then --> Int) {
    $env.stderr.say("321: this directory is in no repository, so $what");
    $env.stderr.say(next-text('work from inside the repository, or name it', "321 --workspace <repo> $then"));
    EXIT-USAGE;
}

my sub since-text(Int $days --> Str) { $days == 1 ?? 'the last day' !! "the last $days days" }

#| What a set of runs came to, as rows a person reads.
my sub sum-rows(%s --> List) {
    my @r;
    my $spend = %s<priced-runs>
        ?? money(%s<usd>) ~ ", reported by the harness for {many-of(%s<priced-runs>, 'run')}"
        !! 'nothing reported';
    $spend ~= "; {many-of(%s<unpriced-runs>, 'run')} reported no cost: unknown, not free" if %s<unpriced-runs>;
    $spend ~= "; {many-of(%s<modelless-runs>, 'run')} used no model" if %s<modelless-runs>;
    @r.append: row-lines('spent:', $spend);
    my $tokens = %s<token-runs>
        ?? count-text(%s<tokens>) ~ " over {many-of(%s<token-runs>, 'run')} that reported them"
        !! 'not reported';
    @r.append: row-lines('tokens:', $tokens);
    my $retries = %s<retries> ?? ", {many-of(%s<retries>, 'retry').subst('retrys', 'retries')}" !! '';
    @r.append: row-lines('time:', duration(%s<seconds>) ~ " of agent time over {many-of(%s<runs>, 'run')}" ~ $retries);
    my @said;
    @said.push("{%s<accepted>} accepted") if %s<accepted>;
    @said.push("{%s<corrected>} corrected") if %s<corrected>;
    @said.push("{%s<rejected>} rejected") if %s<rejected>;
    @said.push("{%s<unknown>} not yet said") if %s<unknown>;
    my $outcomes = @said ?? @said.join(', ') !! 'none';
    @r.append: row-lines('outcomes:', "{%s<finished>} of {%s<runs>} finished; " ~ $outcomes);
    # how often a person had to drive the work by hand, where a work
    # system said; the fewer the better, and only counted where known
    if %s<driven-runs> {
        @r.append: row-lines('stepped in:', "{many-of(%s<driven>, 'time')} on {%s<stepped-in-runs>} of the "
            ~ "{many-of(%s<driven-runs>, 'run')} a work system reported on"
            ~ sprintf(', %.1f a run', %s<driven> / %s<driven-runs>));
    }
    @r.List;
}

my sub sums-doc(%s --> Hash) {
    %(
        runs      => %s<runs>,
        finished  => %s<finished>,
        spend     => %(
            usd               => %s<usd>,
            runsReporting     => %s<priced-runs>,
            runsNotReporting  => %s<unpriced-runs>,
            runsWithoutAModel => %s<modelless-runs>,
        ),
        tokens    => (%s<token-runs>
            ?? %( total => %s<tokens>, runsReporting => %s<token-runs> )
            !! Nil),
        seconds   => %s<seconds>.Int,
        retries   => %s<retries>,
        outcomes  => %(
            accepted  => %s<accepted>,
            corrected => %s<corrected>,
            rejected  => %s<rejected>,
            unknown   => %s<unknown>,
        ),
        steppedIn => (%s<driven-runs> ?? stepped-in-doc(%s) !! Nil),
    );
}

#| How often a person stepped in, as the document says it.
my sub stepped-in-doc(%s --> Hash) {
    %(
        times        => %s<driven>,
        runs         => %s<stepped-in-runs>,
        runsReported => %s<driven-runs>,
    );
}

#| What `321 value` was asked, read from its words: the period, whose
#| runs, the form, and a baseline's figures; the exit code where a word
#| was wrong.
my sub value-options(Env $env, Global $g, @args) {
    my ($days, $agent, $here, $minutes, $rate) = 30, '', False, Any, Any;
    my $json = $g.json-out;
    my @rest = @args;
    my $sub = @rest && @rest[0] eq 'baseline' ?? @rest.shift !! '';
    # a word it cannot read: said, with the help, and the usage exit
    my sub misused(Str $why) { usage-error($env, 'value', $why) }
    while @rest {
        my $word = @rest.shift;
        my sub num(Str $what) {
            my $v = (@rest.shift // '').Str;
            $v ~~ / ^ \d+ [ '.' \d+ ]? $ / && $v > 0 ?? $v.Numeric !! Nil;
        }
        given $word {
            when '--json'    { $json = True }
            when '--brief'   { $g.brief = True }
            when '--plain'   { }
            when '--days'    { $days = (num('days') // return misused('--days takes a number of days')).Int }
            when '--minutes' { $minutes = num('minutes') // return misused('--minutes takes a number') }
            when '--rate'    { $rate = num('rate') // return misused('--rate takes dollars an hour, as a number') }
            when '--agent'   { $agent = (@rest.shift // '').Str; return misused('say which agent') if $agent eq '' }
            when '--here'    { $here = True }
            default { return misused("it takes --days N, --agent NAME, --here, --json and --brief, not '$word'") }
        }
    }
    %( :$sub, :$days, :$agent, :$here, :$minutes, :$rate, :$json );
}

#| `321 value baseline`: a person's own estimate, which every savings figure rests on.
my sub set-the-baseline(Env $env, Global $g, IO::Path $home, $minutes, $rate, Bool $json --> Int) {
    my $w = $env.stdout;
    unless $minutes.defined && $rate.defined {
        return usage-error($env, 'value', 'a baseline is --minutes N (a person\'s time for one accepted run) '
            ~ 'and --rate DOLLARS (an hour of it)');
    }
    my %b = set-baseline($home, $minutes, $rate);
    if $json { $w.say(encode-json(%( schema => SCHEMA-VALUE, baseline => %b ))); return 0 }
    if $g.brief { $w.say(brief-line('baseline', $minutes, $rate)); return 0 }
    learn-say($env, [header('value baseline', 'set'), '',
        |row-lines('baseline:', "$minutes minutes of a person's time for each accepted run, at \$$rate an hour"),
        |row-lines('it is:', 'your own estimate; every savings figure says it rests on it'), '',
        next-text('see what the work has cost and saved', '321 value')]);
    return 0;
}

#| The runs of a period added up: what they cost, what came of them, how
#| they compare with the period before, and what was saved where that
#| can be estimated; said as records, as a document or as a screen.
my class ValueReport {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has Int $.days;
    has Str $.agent;         # '' for every agent
    has Bool $.here;
    has Str $.place;         # the repository of --here; '' without it
    has Bool $.json;
    has $!w;
    has @!work;              # the runs of this period
    has @!compared;          # this period against the one before, like with like
    has $!first-try;
    has $!taught;
    has %!total;
    has $!base;
    has %!sv;                # what was saved, or why that cannot be said
    has %!by-agent;
    has %!by-harness;
    has %!by-place;

    submethod TWEAK {
        $!w = $!env.stdout;
        # this period and the one before it, for comparing like with like
        my @both = read-work($!home, days => $!days * 2);
        @both = @both.grep({ .who eq $!agent || .agent eq $!agent }) if $!agent ne '';
        @both = @both.grep({ .place eq $!place }) if $!here;
        my $split = DateTime.now.earlier(:days($!days));
        @!work = @both.grep({ .started >= $split });
        @!compared = compare-periods(@!work, @both.grep({ .started < $split }));
        $!first-try = @!work.grep({ .finished && .attempts <= 1 }).elems;
        $!taught = @!work.grep({ .lessons.elems }).elems;
        %!total = sums(@!work);
        $!base = baseline($!home);
        %!sv = savings(%!total, $!base);
        %!by-agent = @!work.classify(*.who).map({ .key => sums(.value) });
        %!by-harness = @!work.grep({ .harness ne '' && .harness ne 'none' })
            .classify(*.harness).map({ .key => sums(.value) });
        # by place: a run nothing here places is in none, and is not guessed into one
        %!by-place = @!work.grep({ .place ne '' }).classify(*.place).map({ .key => sums(.value) });
    }

    method answer(--> Int) {
        return self.say-a-record-a-group if $!g.brief;
        return self.say-the-document if $!json;
        self.say-the-screen;
    }

    method say-a-record-a-group(--> Int) {
        # one record a group: kind, name, runs, finished, usd or '?', runs
        # reporting cost, tokens or '?', seconds, accepted, rejected,
        # corrected, unknown
        my sub rec(Str $kind, Str $name, %x) {
            my $usd = %x<priced-runs> ?? sprintf('%.4f', %x<usd>) !! %x<unpriced-runs> ?? '?' !! '0';
            my $tokens = %x<token-runs> ?? %x<tokens> !! '?';
            $!w.say(brief-line($kind, $name, %x<runs>, %x<finished>, $usd, %x<priced-runs>, $tokens,
                %x<seconds>.Int, %x<accepted>, %x<rejected>, %x<corrected>, %x<unknown>));
        }
        rec('all', '-', %!total);
        rec('agent', .key, .value) for %!by-agent.sort(*.key);
        rec('harness', .key, .value) for %!by-harness.sort(*.key);
        rec('place', .key, .value) for %!by-place.sort(*.key);
        my $net = %!sv<known> ?? sprintf('%.2f', %!sv<net>) !! '?';
        $!w.say(brief-line('savings', $net, (%!sv<known> ?? %!sv<assumption> !! %!sv<why>)));
        return 0;
    }

    method say-the-document(--> Int) {
        $!w.say(encode-json(%(
            schema           => SCHEMA-VALUE,
            days             => $!days,
            agent            => ($!agent || Nil),
            place            => ($!place || Nil),
            total            => sums-doc(%!total),
            byAgent          => %( %!by-agent.map({ .key => sums-doc(.value) }) ),
            byHarness        => %( %!by-harness.map({ .key => sums-doc(.value) }) ),
            byPlace          => %( %!by-place.map({ .key => sums-doc(.value) }) ),
            baseline         => ($!base ~~ Associative ?? $!base !! Nil),
            firstTry         => %(
                finished   => %!total<finished>,
                oneAttempt => $!first-try,
            ),
            runsGivenLessons => $!taught,
            compared         => [ @!compared.map({ self.comparison-doc($_) }) ],
            comparedWith     => "the $!days days before, like with like: the same agent, harness and kind of work, "
                ~ "{MIN-SAMPLE} runs or more on each side",
            savings          => self.savings-doc,
        )));
        return 0;
    }

    #| One comparison as the document gives it, its figures as plain numbers.
    method comparison-doc(%c --> Hash) {
        %(
            |%c,
            before => %c<before>.Num,
            now    => %c<now>.Num,
            change => (%c<change>.defined ?? %c<change>.Num !! Nil),
        );
    }

    #| What was saved, as the document gives it: the estimate and what it
    #| rests on, or why there is none.
    method savings-doc(--> Hash) {
        unless %!sv<known> {
            return %(
                estimate      => False,
                why           => %!sv<why>,
                minimumSample => MIN-SAMPLE,
            );
        }
        %(
            estimate              => True,
            acceptedRuns          => %!sv<accepted>,
            minutesOfAPersonsTime => %!sv<minutes>,
            worthUsd              => %!sv<worth>,
            spendUsd              => %!sv<spend>,
            spendIsAFloor         => %!sv<spend-is-floor>,
            netUsd                => %!sv<net>,
            assumption            => %!sv<assumption>,
            minimumSample         => MIN-SAMPLE,
        );
    }

    method say-the-screen(--> Int) {
        my $what = since-text($!days)
            ~ ($!agent ne '' ?? ", $!agent" !! '')
            ~ ($!here ?? ", in {place-name($!place)}" !! '');
        my @l = header('value', $what), '';
        unless @!work {
            @l.append: 'No runs with a receipt in that time.', '',
                next-text('ask an agent for something', '321 agents');
            learn-say($!env, @l);
            return 0;
        }
        @l.append: self.rows-on-the-totals;
        @l.append: self.rows-on-what-was-saved;
        @l.append: self.rows-against-the-period-before;
        @l.append: self.rows-by('by agent', %!by-agent);
        @l.append: self.rows-by('by harness', %!by-harness);
        @l.append: self.rows-by('by place', %!by-place);
        @l.push: '';
        @l.push: self.next-step;
        learn-say($!env, @l);
        0;
    }

    #| The one next step: a baseline to rest savings on first, then the
    #| outcomes still to say, then the whole calculation.
    method next-step(--> Str) {
        unless $!base.defined {
            return next-text('say what accepted work would have taken you, and savings can be estimated',
                '321 value baseline --minutes 30 --rate 60');
        }
        if %!total<unknown> {
            return next-text('say what came of a run, so it can be counted', '321 outcome <run> accepted');
        }
        next-text('the whole calculation, for a program', '321 value --json');
    }

    method rows-on-the-totals(--> Array) {
        my @l;
        @l.append: sum-rows(%!total);
        if %!total<finished> {
            @l.append: row-lines('first try:', "$!first-try of {%!total<finished>} finished runs needed one attempt");
        }
        my $lessons = $!taught
            ?? "{many-of($!taught, 'run')} were given lessons learnt where they worked"
            !! 'no run was given a lesson yet';
        @l.append: row-lines('lessons:', $lessons);
        @l;
    }

    method rows-on-what-was-saved(--> Array) {
        my @l;
        if %!sv<known> {
            @l.append: row-lines('saved:', "about {money(%!sv<net>)}, an estimate: {%!sv<accepted>} accepted runs "
                ~ "at your baseline is {duration(%!sv<minutes> * 60)} of a person's time, "
                ~ "worth {money(%!sv<worth>)}, less the {money(%!sv<spend>)} spent"
                ~ (%!sv<spend-is-floor> ?? ' (at least: some runs reported no cost)' !! ''));
            @l.append: row-lines('rests on:',
                %!sv<assumption> ~ '; only accepted work is counted, and everything spent is set against it');
        }
        else {
            @l.append: row-lines('savings:', "none estimated: {%!sv<why>}");
        }
        @l;
    }

    #| This period against the one before, like with like, only where both have enough.
    method rows-against-the-period-before(--> Array) {
        my @l;
        @l.append: '', "compared with the $!days days before";
        unless @!compared {
            @l.push: "  nothing comparable yet: that needs {MIN-SAMPLE} finished runs of one agent, "
                ~ "harness and kind of work in each period";
            return @l;
        }
        my $was = '';
        for @!compared.head(8) -> %c {
            @l.push: "  {%c<group>}" if %c<group> ne $was;
            $was = %c<group>;
            @l.push: self.line-of-a-comparison(%c);
        }
        @l.push: '  time and cost say nothing of whether the work was right; acceptance does';
        @l;
    }

    #| One measure, before and now: which way it moved, by how much, and
    #| whether that is better, where better can be said.
    method line-of-a-comparison(%c --> Str) {
        my sub fig($v) {
            return (($v * 100).round ~ '%') if %c<rate>;
            return money($v) if %c<measure> eq 'median cost';
            duration($v.Int);
        }
        my $same = %c<before> == %c<now>;
        my $arrow = $same ?? '=' !! %c<now> < %c<before> ?? '↓' !! '↑';
        # shorter and cheaper say nothing of whether the work was right:
        # only acceptance and stepping in are called better or worse
        my $good = $same || !%c<rate> ?? ''
            !! (%c<now> < %c<before>) == (%c<better> eq 'lower') ?? ', better' !! ', worse';
        my $by = !$same && !%c<rate> && %c<change>.defined ?? ' ' ~ (abs(%c<change>) * 100).round ~ '%' !! '';
        sprintf('    %-12s %s%s: %s over %d runs, now %s over %d%s',
            %c<measure>, $arrow, $by, fig(%c<before>), %c<runsBefore>, fig(%c<now>), %c<runsNow>, $good);
    }

    #| The runs by agent, harness or place, most runs first; nothing where
    #| there is only one to show.
    method rows-by(Str $title, %g --> Array) {
        my @l;
        # a place is shown by its directory's name, and by its whole path
        # when two places here share that name
        my %named = %!by-place.keys.classify({ place-name($_) });
        return @l unless %g.elems > 1 || ($title eq 'by place' && %g && !$!here);
        @l.append: '', $title;
        for %g.sort({ -.value<runs> }) -> $p {
            my $name = $title ne 'by place' ?? $p.key.substr(0, 14)
                !! %named{place-name($p.key)}.elems > 1 ?? $p.key
                !! place-name($p.key);
            @l.push: self.line-of-a-group($name, $p.value);
        }
        @l;
    }

    #| One group's line: its name, its runs, what they cost, how long they
    #| took, and what was said of them.
    method line-of-a-group($name, %x --> Str) {
        my $cost = (%x<priced-runs> ?? money(%x<usd>) !! %x<unpriced-runs> ?? 'cost unknown' !! 'no model')
            ~ (%x<priced-runs> && %x<unpriced-runs> ?? '+' !! '');
        my $said = %x<accepted> + %x<rejected> + %x<corrected>;
        my $outcomes = $said ?? "{%x<accepted>} accepted of $said said" !! 'outcomes not said';
        sprintf('  %-14s %-10s %-13s %-9s %s',
            $name, many-of(%x<runs>, 'run'), $cost, duration(%x<seconds>), $outcomes);
    }
}

#| `321 value`: what the work cost and, where it can be shown, what it
#| saved.  Spend is what a harness reported; a run that reported nothing
#| is unknown.  Savings are an estimate against a stated baseline, and
#| are withheld until there is enough accepted work to rest them on.
sub cmd-value(Env $env, Global $g, @args --> Int) {
    my $asked = value-options($env, $g, @args);
    return $asked if $asked ~~ Int;
    my %o = $asked;
    my $home = home-of($env);
    return set-the-baseline($env, $g, $home, %o<minutes>, %o<rate>, %o<json>) if %o<sub> eq 'baseline';
    my $here = %o<here>;
    # --here: the runs that worked in the repository this is typed in
    my $place = $here ?? place-here($g) !! '';
    return no-place($env, 'there are no runs here to add up', 'value --here') if $here && $place eq '';
    ValueReport.new(
        :$env,
        :$g,
        :$home,
        days  => %o<days>,
        agent => %o<agent>,
        :$here,
        :$place,
        json  => %o<json>,
    ).answer;
}

#| What `321 outcome` was told beyond the run and the verdict, read from
#| its words; the exit code where an option was wrong.
my sub outcome-options(Env $env, @a) {
    # what a person had to do while it ran: --steer WORDS (each one value,
    # as often as they steered), --steered N (steers whose words stay with
    # whoever reports them) and --answered N (questions they answered)
    my (@steers, $answered, $steered);
    # what a judge says beyond the verdict: what went wrong, what kind of
    # judge it is, which conditions held and which did not, the rework
    my $cause = '';
    my %judge =
        kind   => (%*ENV<DO_321_OUTCOME_JUDGE> // '').Str,
        met    => [],
        unmet  => [],
        rework => '';
    my @pos;
    my $i = 0;
    my sub value(Str $flag) {
        usage-error($env, 'outcome', "$flag takes {what-it-takes($flag)}, as one value") if $i + 1 >= @a;
        $i + 1 < @a ?? @a[$i + 1] !! Str;
    }
    my sub count(Str $flag) {
        return @a[$i + 1].Int if $i + 1 < @a && @a[$i + 1] ~~ /^ \d+ $/;
        usage-error($env, 'outcome', "$flag takes {what-it-takes($flag)}, a whole number");
        Int;
    }
    while $i < @a {
        given @a[$i] {
            when '--cause'    { $cause = value('--cause') // return EXIT-USAGE; $i += 2 }
            when '--judge'    { %judge<kind> = value('--judge') // return EXIT-USAGE; $i += 2 }
            when '--met'      { %judge<met>.push(value('--met') // return EXIT-USAGE); $i += 2 }
            when '--unmet'    { %judge<unmet>.push(value('--unmet') // return EXIT-USAGE); $i += 2 }
            when '--rework'   { %judge<rework> = value('--rework') // return EXIT-USAGE; $i += 2 }
            when '--steer'    { @steers.push(value('--steer') // return EXIT-USAGE); $i += 2 }
            when '--steered'  { $steered = count('--steered') // return EXIT-USAGE; $i += 2 }
            when '--answered' { $answered = count('--answered') // return EXIT-USAGE; $i += 2 }
            default { @pos.push($_); $i++ }
        }
    }
    %( :@steers, :$answered, :$steered, :$cause, :%judge, :@pos );
}

#| What an option of `321 outcome` takes, as its usage error says it.
my sub what-it-takes(Str $flag --> Str) {
    given $flag {
        when '--cause'    { CAUSES.join('|') }
        when '--judge'    { JUDGES.join('|') }
        when '--met'      { 'a condition that held' }
        when '--unmet'    { 'a condition that did not' }
        when '--rework'   { 'what is still to do' }
        when '--steer'    { 'what the person told the run' }
        when '--steered'  { 'how many times a person steered it' }
        when '--answered' { 'how many questions a person answered' }
    }
}

#| The one run here whose id is, or ends in, what was typed; the exit
#| code, said, where that is none or several.
my sub run-called(Env $env, IO::Path $home, Str $ref) {
    my $n = $ref.uc;
    my $runs = $home.add('runs');
    my @m = $runs.d
        ?? $runs.dir.grep(*.d).map(*.basename).grep({ $_ eq $n || (.ends-with($n) && $n.chars >= 3) })
        !! ();
    if @m != 1 {
        $env.stderr.say(@m
            ?? "321: {@m.elems} runs end in $ref; give more of the id"
            !! "321: no run here is called $ref");
        $env.stderr.say(next-text('see your runs and their ids', '321 status'));
        return EXIT-USAGE;
    }
    @m[0];
}

#| An outcome that has been recorded: what it teaches the repository the
#| run worked in, and the answer in the form asked for.
my class OutcomeSaid {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has Str $.run;           # the run's id
    has Str $.word;          # accepted, rejected or corrected
    has Str $.by;
    has %.o;                 # the outcome as it was recorded
    has Bool $.json;
    has $!issuer;
    has $!place;             # where the run worked; '' where it teaches nothing here
    has %!lesson;            # the lesson made of what was said
    has @!steered;
    has @!moved;             # lessons the evidence moved
    has @!refused;
    has $!skipped;
    has @!taught;            # the steers that became lessons

    submethod TWEAK {
        # A run built on this machine teaches the repository it worked in:
        # what was said may be a lesson there, every time a person had to
        # steer it by hand is one, and the outcome is evidence for what that
        # repository was taught.  A run a work system issued teaches nothing
        # here: its place's lessons are the work system's to keep.
        $!issuer = run-issuer-kind($!home, $!run);
        $!place = $!issuer eq ISSUER-LOCAL ?? ((runs-applied($!home){$!run} // {})<place> // '').Str !! '';
        %!lesson = (try propose-from-outcome($!home, $!place, %!o)) // %();
        @!steered = (try propose-from-steers($!home, $!place, %!o)) // ();
        @!moved = $!place ne '' ?? ((try review-lessons($!place, read-work($!home, :days(365)))) // ()) !! ();
        # a copy of the lesson: it is emptied below where it was refused,
        # and the row that says so must still say why
        @!refused = (%!lesson.clone, |@!steered).grep({ .<refused>:exists });
        $!skipped = (%!lesson<skipped> // '').Str;
        %!lesson = %() if (%!lesson<refused>:exists) || (%!lesson<skipped>:exists);
        @!taught = @!steered.grep({ !(.<refused>:exists) });
    }

    method answer(--> Int) {
        return self.say-the-document if $!json;
        return self.say-a-record if $!g.brief;
        self.say-the-screen;
    }

    method say-the-document(--> Int) {
        my %lesson =
            id    => %!lesson<id>,
            state => %!lesson<state>,
            new   => !%!lesson<existing>;
        my @steer-lessons = @!taught.map({ %(
            id    => .<id>,
            state => .<state>,
            new   => !.<existing>,
            text  => .<text>,
        ) });
        my @reviewed = @!moved.map({ moved-lesson-doc($_) });
        $!env.stdout.say(encode-json(%(
            |%!o,
            |(%!lesson ?? (lesson => %lesson) !! ()),
            |(@!taught ?? (steerLessons => [ @steer-lessons ]) !! ()),
            |(@!moved ?? (reviewed => [ @reviewed ]) !! ()),
        )));
        0;
    }

    method say-a-record(--> Int) {
        $!env.stdout.say(brief-line($!run, $!word, (%!lesson ?? %!lesson<id> !! '')));
        0;
    }

    method say-the-screen(--> Int) {
        my @l = header('outcome', "{$!run.substr(*-3)} $!word"), '';
        @l.append: self.rows-on-what-was-said;
        @l.append: self.rows-on-what-it-taught;
        @l.append: '', self.next-step;
        learn-say($!env, @l);
        0;
    }

    #| The run, what was said of it, where that is kept, and who judged it.
    method rows-on-what-was-said(--> List) {
        my $had = $!home.add('runs').add($!run).add('receipt.json').e;
        my $note = %!o<note> ne '' ?? ": {%!o<note>}" !! '';
        my $kept-by = self.why-no-lesson-is-made-here;
        my @l;
        @l.append: row-lines('run:', $!run);
        @l.append: row-lines('said:', "$!word, by $!by" ~ $note);
        @l.append: row-lines('receipt:', $had
            ?? 'unchanged; the outcome is kept beside it'
            !! 'none yet; the outcome is kept for when there is');
        @l.append: row-lines('lessons:', $kept-by) if $kept-by ne '';
        @l.append: row-lines('lessons:', "none made from what was said: $!skipped") if $!skipped ne '';
        @l.append: self.rows-on-the-judge;
        @l.List;
    }

    #| Why nothing was learnt here, where something was said that could
    #| have been; '' where there is nothing to explain.
    method why-no-lesson-is-made-here(--> Str) {
        my $words = %!o<note> ne '' && $!word ne 'accepted' || @(%!o<steers> // []);
        if $!issuer ne '' && $!issuer ne ISSUER-LOCAL {
            return 'none made here: the work system that issued this run keeps its place\'s lessons';
        }
        return '' if !$words || $!place ne '';
        return 'none made: nothing here says who issued this run or where it worked' if $!issuer eq '';
        'none made: the run worked in no repository, so there is nowhere to keep one';
    }

    #| What kind of judge said it, and the conditions it found not met.
    method rows-on-the-judge(--> List) {
        my $judge = %!o<judge> // {};
        return () unless $judge<kind>;
        my @unmet = @($judge<unmet> // []);
        row-lines('judge:', "{$judge<kind>}" ~ (@unmet ?? "; not met: {@unmet.join('; ')}" !! ''));
    }

    #| The lesson made of what was said, how often a person stepped in, the
    #| steers kept as lessons or not, and the lessons the evidence moved.
    method rows-on-what-it-taught(--> List) {
        my @l;
        @l.append: self.rows-on-the-lesson if %!lesson;
        if (%!o<answered>:exists) {
            @l.append: row-lines('stepped in:', "{many-of(steers-of(%!o), 'steer')} and "
                ~ "{many-of(%!o<answered>, 'answer')} from a person while it ran");
        }
        for @!taught {
            @l.append: row-lines('steer:', .<existing>
                ?? "already a lesson as {.<id>} ({.<state>}): {.<text>}"
                !! "{.<id>}, on trial, so it need not be said again: {.<text>}");
        }
        @l.append: row-lines('not kept:', "{.<refused>}: {.<text>}") for @!refused;
        @l.append: row-lines('evidence:', "{.<id>} {.<was>} -> {.<state>}: {.<history>[*-1]<why>}") for @!moved;
        @l.List;
    }

    #| The lesson made of what was said: learnt before, or new and on trial.
    method rows-on-the-lesson(--> List) {
        if %!lesson<existing> {
            return row-lines('lesson:', "already learnt from this run as {%!lesson<id>} ({%!lesson<state>})");
        }
        row-lines('lesson:', "{%!lesson<id>}, on trial in {place-name($!place)}: "
            ~ "{scope-text(%!lesson)} is given what you said as advice from its next run there, "
            ~ "on any model or harness");
    }

    #| See a new lesson, to stop it if it is wrong; else see what the work
    #| has come to.
    method next-step(--> Str) {
        return next-text('see what the work has come to', '321 value') unless %!lesson && !%!lesson<existing>;
        my $workspace = place-here($!g) eq $!place ?? '' !! "--workspace $!place ";
        next-text('see it, and stop it if it is wrong', '321 ' ~ $workspace ~ "lessons show {%!lesson<id>}");
    }
}

#| A lesson the evidence moved, as a document gives it.
my sub moved-lesson-doc(%l --> Hash) {
    %(
        id   => %l<id>,
        from => %l<was>,
        to   => %l<state>,
        why  => (%l<history>[*-1]<why> // ''),
    );
}

#| `321 outcome <run> accepted|rejected|corrected [why...]`: what a person
#| or the calling work system says came of a run.  Kept beside the
#| receipt, which is never changed.
sub cmd-outcome(Env $env, Global $g, @args --> Int) {
    my $home = home-of($env);
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $said = outcome-options($env, @a);
    return $said if $said ~~ Int;
    my @steers = @($said<steers>);
    my ($answered, $steered, $cause) = $said<answered steered cause>;
    my %judge = $said<judge>;
    @a = @($said<pos>);
    return usage-error($env, 'outcome', 'say which run and what came of it: accepted, rejected or corrected') if @a < 2;
    my ($ref, $word) = @a[0], @a[1];
    unless is-in($word, OUTCOMES) {
        return usage-error($env, 'outcome', "an outcome is accepted, rejected or corrected, not '$word'");
    }
    my $run = run-called($env, $home, $ref);
    return $run if $run ~~ Int;
    if $cause ne '' && !($cause (elem) CAUSES) {
        return usage-error($env, 'outcome', "a cause is one of {CAUSES.join(', ')}");
    }
    if %judge<kind> ne '' && !(%judge<kind> (elem) JUDGES) {
        return usage-error($env, 'outcome', "a judge is one of {JUDGES.join(', ')}");
    }
    my $by = (%*ENV<DO_321_OUTCOME_BY> // '').Str;
    # typed here, by the person this machine runs as: a person's judgement.
    # Said for someone else, the judge is what the caller says it is, or
    # not said; a name is never taken for a person
    if $by eq '' { $by = who-am-i(); %judge<kind> ||= 'person' }
    my %o = (try record-outcome($home, $run, $word,
        note => @a[2 .. *].join(' '), :$by, :@steers, :$answered, :$steered, :$cause, :%judge)) // %();
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    OutcomeSaid.new(:$env, :$g, :$home, :$run, :$word, :$by, :%o, :$json).answer;
}

#| `321 resources`, asked once, with a method for each thing it can be asked.
my class ResourcesCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has @.a;                 # the words after the verb
    has Bool $.json;
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        given $sub {
            when 'list'   { self.list-them }
            when 'add'    { self.add-one }
            when 'remove' { self.remove-one }
            default { return usage-error($!env, 'resources', "resources has list, add and remove, not '$sub'") }
        }
    }

    method list-them(--> Int) {
        my @r = resources($!home);
        if $!json { $!w.say(encode-json(%( schema => SCHEMA-RESOURCES, resources => [ |@r ] ))); return 0 }
        if $!g.brief { $!w.say(brief-line(.<name>, .<kind>, .<path>, .<url> // '')) for @r; return 0 }
        unless @r {
            learn-say($!env, [header('resources', 'none yet'), '',
                'A resource is something a run can be given besides its own directory: '
                    ~ 'another repository, a directory, a file.', '',
                next-text('say where one is on this machine', '321 resources add NAME PATH')]);
            return 0;
        }
        my @lines = header('resources', many-of(+@r, 'resource') ~ ' on this machine'), '';
        for @r -> %r {
            @lines.append(row-lines(%r<name> ~ ':', "{kind-in-words(%r<kind>)} at {%r<path>}"));
            @lines.append(row-lines('', "known as {%r<url>}")) if (%r<url> // '') ne '';
        }
        my $name = @r[0]<name>;
        @lines.push('', next-text('give one to a run, to read, or to change',
            "321 --with {$name} <agent> <request...>   (--with {$name}:write to change it)"));
        learn-say($!env, @lines);
        return 0;
    }

    method add-one(--> Int) {
        my $url = '';
        my @p;
        while @!a {
            my $f = @!a.shift;
            if $f eq '--url' { $url = self.the-address-given // return EXIT-USAGE }
            elsif $f.starts-with('--') { return usage-error($!env, 'resources', "add takes --url, not '$f'") }
            else { @p.push($f) }
        }
        unless @p == 2 {
            return usage-error($!env, 'resources',
                'say its name and where it is: 321 resources add NAME PATH [--url ADDRESS]');
        }
        # a checkout says what it is known by; asked only when not told
        if $url eq '' && kind-at(@p[1]) eq 'git' {
            my $o = self.origin-of-the-checkout(@p[1]);
            $url = $o if $o ~~ Str && $o ne '' && address-problem($o) eq '';
        }
        my ($r, $why) = add-resource($!home, @p[0], @p[1], :$url);
        with $why { $!env.stderr.say("321: $why"); return 3 }
        if $!json { $!w.say(encode-json($r)); return 0 }
        if $!g.brief { $!w.say(brief-line($r<name>, $r<kind>, $r<path>, $r<url> // '')); return 0 }
        learn-say($!env, [header('resources add', $r<name>), '',
            |row-lines('resource:', "{kind-in-words($r<kind>)} at {$r<path>}"),
            |(($r<url> // '') ne '' ?? row-lines('known as:', $r<url>) !! ()),
            |row-lines('kept in:', '~/.321/resources.json; the path stays on this machine'), '',
            next-text('give it to a run', "321 --with {$r<name>} <agent> <request...>")]);
        return 0;
    }

    #| The address after --url, taken from the words left; Nil, said,
    #| where there is none.
    method the-address-given {
        my $url = (@!a.shift // '').Str;
        return $url if $url ne '';
        usage-error($!env, 'resources', '--url needs the address the repository is known by');
        Nil;
    }

    #| What a checkout says it is known by: its origin's address, '' where
    #| git says it has none, and nothing where git could not be asked.
    method origin-of-the-checkout($path) {
        try {
            my $p = run 'git', '-C', $path, 'remote', 'get-url', 'origin', :out, :err;
            my $t = $p.out.slurp(:close).trim;
            $p.err.slurp(:close);
            $p.exitcode == 0 ?? $t !! '';
        }
    }

    method remove-one(--> Int) {
        return usage-error($!env, 'resources', 'say which: 321 resources remove NAME') unless @!a == 1;
        unless remove-resource($!home, @!a[0]) {
            $!env.stderr.say("321: no resource here is called '{@!a[0]}'");
            return 3;
        }
        if $!json { $!w.say(encode-json(%( removed => @!a[0] ))); return 0 }
        if $!g.brief { $!w.say(brief-line(@!a[0], 'removed')); return 0 }
        learn-say($!env, [header('resources remove', @!a[0]), '',
            "321 no longer knows where {@!a[0]} is. Nothing at that place was touched.", '',
            next-text('see what is left', '321 resources')]);
        return 0;
    }
}

#| A resource's kind in a person's words.
my sub kind-in-words($kind) {
    my %words =
        git  => 'repository',
        dir  => 'directory',
        file => 'file';
    %words{$kind} // $kind;
}

#| `321 resources`: what a run can be given besides its workspace, and
#| where each is on this machine.
sub cmd-resources(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $sub = @a ?? @a.shift !! 'list';
    ResourcesCommand.new(:$env, :$g, home => home-of($env), :@a, :$json).answer($sub);
}

#| `321 operations` and `321 reports`: agent work in this repository, step by
#| step, and what each action left.  The screens are Do321::CLI::Operations.
my sub operation-flags(Global $g, @args --> List) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    my $brief = $g.brief || so @a.first('--brief');
    (@a.grep({ $_ ne '--json' && $_ ne '--brief' }).Array, $json, $brief);
}
sub cmd-operations(Env $env, Global $g, @args --> Int) {
    my ($a, $json, $brief) = operation-flags($g, @args);
    operations-command($env, place-here($g), @$a, :$json, :$brief, home => home-of($env));
}
sub cmd-issuers(Env $env, Global $g, @args --> Int) {
    my ($a, $json, $brief) = operation-flags($g, @args);
    issuers-command($env, @$a, :$json, :$brief, home => home-of($env));
}
sub cmd-reports(Env $env, Global $g, @args --> Int) {
    my ($a, $json, $brief) = operation-flags($g, @args);
    reports-command($env, place-here($g), home-of($env), @$a, :$json, :$brief);
}

#| `321 lessons`, asked once: the place it is asked in, the policy that
#| says what that place may draw on, the words after the verb, the form
#| to answer in, and a method for each thing it can be asked.
my class LessonsCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has Str $.place;         # the repository this is asked in; '' in none
    has %.policy;
    has @.a;                 # the words after the verb
    has Bool $.json;
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        return self.answer-where-there-is-no-repository($sub) if $!place eq '';
        given $sub {
            when 'list'   { self.list-them }
            when 'review' { self.let-the-runs-move-them }
            when 'add'    { self.add-one }
            when 'show' | 'keep' | 'revert' | 'remove' { self.with-the-one-named($sub) }
        }
    }

    method answer-where-there-is-no-repository(Str $sub --> Int) {
        return no-place($!env, 'there is nowhere to keep a lesson', 'lessons') unless $sub eq 'list';
        if $!json { $!w.say(encode-json(%( place => Nil, lessons => [] ))); return 0 }
        return 0 if $!g.brief;
        learn-say($!env, [header('lessons', 'no repository here'), '',
            'A lesson is kept in the repository it was learnt in, as a file under .321/lessons, '
                ~ 'and is told to work there. This directory is in no repository.', '',
            next-text('see a repository\'s lessons', '321 --workspace <repo> lessons')]);
        return 0;
    }

    method in-repo(Str $file --> Str) { $file.subst($!place ~ '/', '').subst(($*HOME // '').Str, '~') }

    method fail-line(Str $m, Str $advice, Str $cmd --> Int) {
        $!env.stderr.say("321 lessons: $m");
        $!env.stderr.say(next-text($advice, $cmd));
        EXIT-USAGE;
    }

    #| The lesson of that id, or nothing, said.
    method need-lesson(Str $id) {
        my $l = lessons-in-reach($!place, %!policy).first({ (.<id> // '') eq $id });
        without $l {
            $!env.stderr.say("321: no lesson in {place-name($!place)}, "
                ~ "or in a knowledge store it may draw on, is called '$id'");
            $!env.stderr.say(next-text('see the ones there are', '321 lessons'));
        }
        $l;
    }

    #| What the runs with a lesson and without it show, in a line.
    method verdict(%c --> Str) {
        unless %c<enough> {
            return "applied to {many-of(%c<with><runs>, 'run')}; {MIN-SAMPLE} with it and {MIN-SAMPLE} comparable "
                ~ "without are needed before anything can be said";
        }
        my sub rate(%x) { %x<runs> ?? (100 * %x<finished> / %x<runs>).round ~ '% finished' !! '' }
        my sub cost(%x) { %x<median-usd>.defined ?? 'median ' ~ money(%x<median-usd>) !! 'cost unknown' }
        "with it: {%c<with><runs>} runs, {rate(%c<with>)}, {cost(%c<with>)}, "
            ~ "median {duration(%c<with><median-seconds> // 0)}. "
            ~ "Without: {%c<without><runs>} runs, {rate(%c<without>)}, {cost(%c<without>)}, "
            ~ "median {duration(%c<without><median-seconds> // 0)}."
    }

    method list-them(--> Int) {
        my @ls = lessons-in-reach($!place, %!policy);
        my @stores = stores-for(%!policy, $!place).grep({ .<path> ne $!place });
        my @work = read-work($!home, :days(365));
        return self.list-as-a-document(@ls, @stores, @work) if $!json;
        if $!g.brief {
            $!w.say(brief-line(.<id>, .<state>, .<place>, scope-text($_), .<text>, (.<owner> // ''))) for @ls;
            return 0;
        }
        self.list-on-the-screen(@ls, @stores, @work);
    }

    method list-as-a-document(@ls, @stores, @work --> Int) {
        $!w.say(encode-json(%(
            place   => $!place,
            lessons => [ @ls.map({ self.lesson-doc($_, @work) }) ],
            stores  => [ @stores.map({ self.store-doc($_) }) ],
        )));
        return 0;
    }

    #| One lesson as the list's document gives it: whose it is, who may be
    #| told it, and what the runs with it and without it show.
    method lesson-doc(%l, @work --> Hash) {
        %(
            |%l,
            label      => lesson-label(%l),
            owner      => lesson-owner(%l),
            access     => lesson-access(%l, %!policy),
            comparison => compare-lesson(%l, @work),
        );
    }

    #| A knowledge store as the list's document gives it.
    method store-doc(%s --> Hash) {
        %(
            name   => %s<name>,
            path   => %s<path>,
            places => [ |@(%s<places>) ],
            |((%s<providers>:exists) ?? (providers => [ |@(%s<providers>) ]) !! ()),
        );
    }

    method list-on-the-screen(@ls, @stores, @work --> Int) {
        my $mine = @ls.grep({ (.<owner> // '') eq '' }).elems;
        my $more = @ls.elems > $mine ?? ", {@ls.elems - $mine} more it may draw on" !! '';
        my $kept = $mine ?? many-of($mine, 'lesson') !! 'none yet';
        my @l = header('lessons', $kept ~ " in {place-name($!place)}" ~ $more), '';
        for @ls -> %x { @l.append: self.lines-of-a-lesson(%x, @work) }
        @l.push: '' if @ls;
        for @stores -> %s { @l.append: self.rows-on-a-store(%s) }
        @l.push: '' if @stores;
        @l.append: self.a-skill-worth-making;
        @l.push: @ls
            ?? next-text('see whether one helps: the runs with it against the runs without',
                "321 lessons show {@ls[0]<id>}")
            !! next-text('add one; it is tried from the next run here that it applies to',
                '321 lessons add --agent <agent> <what was learnt...>');
        learn-say($!env, @l);
        return 0;
    }

    #| One lesson's line, with its words wrapped beneath it.
    method lines-of-a-lesson(%x, @work --> List) {
        my $n = @work.grep({ .place eq $!place && %x<id> (elem) .lessons }).elems;
        my $state = lesson-expired(%x) ?? 'expired' !! %x<state>;
        my $whose = (%x<owner> // '') ne '' ?? "of {%x<owner>}; " !! '';
        my $applied = "{scope-text(%x)}; applied to {many-of($n, 'run')}" ~ ($n ?? ' here' !! '');
        (sprintf('  %-7s %-9s %s', %x<id>, $state, $whose ~ $applied),
         |wrap-at(%x<text>, 66).map({ (' ' x 10) ~ $_ }));
    }

    #| A knowledge store this repository may draw on, and where a run told
    #| its lessons may be placed.
    method rows-on-a-store(%s --> List) {
        my $kept-in = %s<path>.subst(($*HOME // '').Str, '~');
        my $placed = (%s<providers>:exists)
            ?? "; a run told its lessons is placed only on {@(%s<providers> // []).join(', ') || 'no provider'}"
            !! '';
        row-lines("{%s<name>}:", "a knowledge store this repository may draw on, kept in {$kept-in}" ~ $placed);
    }

    #| Enough kept lessons for one agent to make a skill worth writing: the
    #| step that makes it, or nothing.
    method a-skill-worth-making(--> List) {
        my $ready = skill-ready($!place).sort(*.key).first;
        return () without $ready;
        (next-text("{$ready.value.elems} lessons {$ready.key.uc} learnt here are kept: "
                ~ 'make them a skill of yours, to use anywhere',
            "321 skills make {$ready.key}-ways {$ready.value.join(' ')}"),);
    }

    method let-the-runs-move-them(--> Int) {
        # let the runs move the lessons only the runs have decided
        my @moved = review-lessons($!place, read-work($!home, :days(365)));
        if $!json {
            my @reviewed = @moved.map({ %( |moved-lesson-doc($_), figures => (.<history>[*-1]<figures> // {}) ) });
            $!w.say(encode-json(%( place => $!place, reviewed => [ @reviewed ] )));
            return 0;
        }
        if $!g.brief { $!w.say(brief-line(.<id>, .<was>, .<state>)) for @moved; return 0 }
        my @rows = @moved
            ?? @moved.map({ |row-lines("{.<id>}:", "{.<was>} -> {.<state>}: {.<history>[*-1]<why>}") })
            !! row-lines('the runs:', "no lesson on trial here has {MIN-SAMPLE} judged runs either way yet; "
                ~ "a person's keep or revert is never moved");
        my $how-many = @moved ?? many-of(@moved.elems, 'lesson') ~ ' moved' !! 'nothing moved';
        learn-say($!env, [header('lessons review', $how-many), '',
            |@rows, '',
            next-text('see them all', '321 lessons')]);
        return 0;
    }

    #| The options before the words of `lessons add`, or the exit code where one was wrong.
    method options-of-add {
        my (%scope, $from);
        my ($when, $because, $to, $expires) = '', '', '', '';
        while @!a && @!a[0].starts-with('--') {
            my $f = @!a.shift;
            my $v = (@!a.shift // '').Str;
            return usage-error($!env, 'lessons', "$f needs a value") if $v eq '';
            given $f {
                when '--agent'   { %scope<agent> = $v }
                when '--skill'   { %scope<skill> = $v }
                when '--from'    { $from = $v }
                when '--when'    { $when = $v }
                when '--because' { $because = $v }
                when '--to'      { $to = $v }
                when '--expires' { $expires = $v }
                default { return self.not-an-option-of-add($f) }
            }
        }
        %( :%scope, :$from, :$when, :$because, :$to, :$expires );
    }

    #| A word `lessons add` does not take: said, with the help.
    method not-an-option-of-add($f --> Int) {
        usage-error($!env, 'lessons',
            "add takes --agent, --skill, --to, --expires, --from, --when and --because, not '$f'");
    }

    #| Where a lesson is kept and whose it then is: this repository, or
    #| the knowledge store named with --to; the exit code where that
    #| store may not be kept in from here.
    method where-to-keep(Str $to) {
        # a lesson for more than this repository is kept where its
        # scope's owner keeps it, and only by work in a place they listed
        return ($!place, '') if $to eq '';
        my $store = stores-for(%!policy, $!place).first({ .<name> eq $to });
        return self.no-store-to-keep-it-in($to) without $store;
        unless $store<path>.IO.d {
            return self.fail-line("the directory $to is kept in is not there: {$store<path>}",
                'see what this repository may draw on', '321 lessons');
        }
        ($store<path>, $to);
    }

    #| No knowledge store this repository may draw on has that name: say
    #| whether policy names one at all.
    method no-store-to-keep-it-in(Str $to --> Int) {
        my $known = knowledge-stores(%!policy)[0].first({ .<name> eq $to });
        my $why = $known.defined
            ?? "$to does not list this repository among the places that may draw on it, "
                ~ "so nothing learnt here is kept there"
            !! "policy names no knowledge store called '$to'";
        self.fail-line($why, 'see what this repository may draw on', '321 lessons');
    }

    method add-one(--> Int) {
        my $said = self.options-of-add;
        return $said if $said ~~ Int;
        my %scope = $said<scope>;
        my ($from, $when, $because, $to, $expires) = $said<from when because to expires>;
        unless @!a {
            return usage-error($!env, 'lessons', 'say what was learnt: 321 lessons add [--agent NAME] <words...>');
        }
        my $kept = self.where-to-keep($to);
        return $kept if $kept ~~ Int;
        my ($keep-in, $owner) = @$kept;
        my %provenance =
            from => ($from.defined ?? 'run' !! 'person'),
            |($from.defined ?? (runId => $from) !! ()),
            by   => who-am-i(),
            |($owner ne '' ?? (learntIn => place-name($!place)) !! ());
        my %l = (try add-lesson($keep-in, @!a.join(' '), %scope, %provenance,
            :$when, :$because, :$expires, :$owner)) // %();
        if $! {
            $!env.stderr.say("321: nothing was kept: {$!.message}");
            $!env.stderr.say(next-text('say it again without the secret', '321 lessons add [--agent NAME] <words...>'));
            return EXIT-USAGE;
        }
        if $!json { $!w.say(encode-json(%l)); return 0 }
        if $!g.brief { $!w.say(brief-line(%l<id>, 'trial')); return 0 }
        self.say-the-lesson-added(%l, $owner, $expires);
    }

    #| A lesson just added: what it says and applies to, its trial, where
    #| it is kept, and who may be told it.
    method say-the-lesson-added(%l, $owner, $expires --> Int) {
        my $applies = $owner ne '' ?? ", wherever $owner is drawn on" !! ", in {place-name($!place)}";
        my $runs = $owner ne '' ?? 'that may draw on it' !! 'here';
        my $kept-in = $owner ne ''
            ?? "{self.in-repo(%l<file>)}, which is {$owner}'s own; 321 commits nothing"
            !! "{self.in-repo(%l<file>)}, this repository's own; it reaches the people who work here "
                ~ "when it is committed, and 321 commits nothing";
        learn-say($!env, [header('lessons add', %l<id>), '', |row-lines('lesson:', %l<text>),
            |row-lines('applies to:', scope-text(%l) ~ $applies),
            |row-lines('state:', 'on trial: runs ' ~ $runs
                ~ ' that it applies to are given it as advice, and record that they were'),
            |row-lines('kept in:', $kept-in),
            |row-lines('who may be told:', lesson-access(%l, %!policy)),
            |($expires ne '' ?? row-lines('until:', "$expires; after that no run is told it") !! ()), '',
            next-text('after a few runs, see whether it helps', "321 lessons show {%l<id>}")]);
        return 0;
    }

    #| Show, keep, revert and remove each speak of one lesson, by its id.
    method with-the-one-named(Str $sub --> Int) {
        return usage-error($!env, 'lessons', "say which lesson: 321 lessons $sub ID") unless @!a;
        my %l = (self.need-lesson(@!a[0]) // return EXIT-USAGE).Hash;
        given $sub {
            when 'show'            { self.show-one(%l) }
            when 'keep' | 'revert' { self.keep-or-revert-one($sub, %l) }
            when 'remove'          { self.remove-one(%l) }
        }
    }

    method show-one(%l --> Int) {
        my @work = read-work($!home, :days(365));
        my %c = compare-lesson(%l, @work);
        return self.show-as-a-document(%l, %c) if $!json;
        if $!g.brief {
            my $enough = %c<enough> ?? 'comparable' !! 'too few';
            $!w.say(brief-line(%l<id>, %l<state>, %c<with><runs>, %c<without><runs>, $enough));
            return 0;
        }
        learn-say($!env, [header('lessons show', %l<id>), '', |row-lines('lesson:', %l<text>),
            |self.rows-on-what-it-is(%l),
            |row-lines('evidence:', self.verdict(%c)),
            |row-lines('the runs say:', judge-lesson(%l, @work)<why>),
            |self.rows-on-what-was-decided(%l),
            |row-lines('mind:', 'the runs are not a controlled trial: other things may differ between them'), '',
            next-text('yours to say', "321 lessons keep {%l<id>}    or    321 lessons revert {%l<id>}")]);
        return 0;
    }

    method show-as-a-document(%l, %c --> Int) {
        $!w.say(encode-json(%(
            |%l,
            comparison => %(
                enough        => %c<enough>,
                minimumSample => MIN-SAMPLE,
                with          => sums-doc(%c<with>),
                without       => sums-doc(%c<without>),
            ),
        )));
        return 0;
    }

    #| What a lesson is: what it applies to, its state, whose it is, who
    #| may be told it, where it is kept, where it came from, and the
    #| skills made of it.
    method rows-on-what-it-is(%l --> List) {
        my $owned = (%l<owner> // '') ne '';
        my $where = $owned ?? ", wherever {%l<owner>} is drawn on" !! ", in {place-name($!place)}";
        my %p = %l<provenance> // {};
        my @l;
        @l.append: row-lines('applies to:', scope-text(%l) ~ $where);
        @l.append: row-lines('state:', self.state-of(%l));
        @l.append: row-lines('owner:', lesson-owner(%l) ~ ($owned ?? ', a knowledge store' !! ', this repository'));
        @l.append: row-lines('label:', lesson-label(%l) ~ ' to its owner; '
            ~ 'what is made from it stays so unless a person makes a shared skill of it');
        @l.append: row-lines('who may be told:', lesson-access(%l, %!policy));
        @l.append: row-lines('kept in:', self.in-repo(%l<file>));
        @l.append: row-lines('came from:', came-from(%p));
        @l.append: row-lines('in skill:', @(%l<skills> // []).join(', ')) if @(%l<skills> // []);
        @l.List;
    }

    #| A lesson's state, and when it expires or expired.
    method state-of(%l --> Str) {
        return "{%l<state>}, and expired on {%l<expires>}: no run is told it" if lesson-expired(%l);
        %l<state> ~ ((%l<expires> // '') ne '' ?? ", until {%l<expires>}" !! '');
    }

    #| What people decided of a lesson, in the order they decided it.
    method rows-on-what-was-decided(%l --> List) {
        my @history = @(%l<history> // []);
        return () unless @history;
        row-lines('decided:', @history.map({ a-decision($_) }).join('; '));
    }

    method keep-or-revert-one(Str $sub, %l --> Int) {
        my %n = set-lesson-state(%l, ($sub eq 'keep' ?? 'kept' !! 'reverted'), @!a[1 .. *].join(' '), by => who-am-i());
        if $!json { $!w.say(encode-json(%n)); return 0 }
        if $!g.brief { $!w.say(brief-line(%n<id>, %n<state>)); return 0 }
        my $now = $sub eq 'keep'
            ?? 'kept: it goes on being given to the runs here that it applies to'
            !! 'reverted: no run is given it; it stays on record, and keep puts it back';
        learn-say($!env, [header("lessons $sub", %n<id>), '', |row-lines('lesson:', %n<text>),
            |row-lines('now:', $now), '',
            next-text('see them all', '321 lessons')]);
        return 0;
    }

    method remove-one(%l --> Int) {
        remove-lesson(%l);
        if $!json { $!w.say(encode-json(%( id => %l<id>, removed => True ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%l<id>, 'removed')); return 0 }
        learn-say($!env, [header('lessons remove', %l<id>), '', |row-lines('removed:', %l<text>),
            |row-lines('runs:', 'the runs that were given it still say so'),
            |row-lines('mind:', 'where its file was committed, the history of that repository still holds it'), '',
            next-text('see what is left', '321 lessons')]);
        return 0;
    }
}

#| Where a lesson came from, as its provenance says: what was said of a
#| run or what a person had to tell it, a run, or a person; then by whom,
#| and when.
my sub came-from(%p --> Str) {
    my $source = %p<from> eq 'outcome' | 'steer' ?? from-what-was-said-of-a-run(%p)
        !! %p<from> eq 'run' ?? "run {%p<runId>}"
        !! 'a person';
    $source ~ ", {%p<by> // '?'}, {%p<at> // '?'}";
}

#| A lesson made of what was said of a run, or of what a person had to
#| tell it: which run, how it ended, and what it ran on.
my sub from-what-was-said-of-a-run(%p --> Str) {
    my $said = %p<from> eq 'steer' ?? 'what a person had to tell run ' !! 'what was said of run ';
    my $model = (%p<model> // '') ne '' ?? " {%p<model>}" !! '';
    my $ran-on = (%p<harness> // '') ne '' ?? ", run on {%p<harness>}" ~ $model !! '';
    $said ~ "{%p<runId>} ({%p<outcome>}" ~ $ran-on ~ ')';
}

#| One decision on a lesson: what it became, who said so, when, and why.
my sub a-decision($d --> Str) {
    "{$d<state>} by {$d<by> // 'a person'}, {$d<at>}" ~ (($d<why> // '') ne '' ?? ": {$d<why>}" !! '');
}

#| `321 lessons`: what agents have learnt in this repository.  Add one,
#| see whether it helps, keep it or revert it.  A lesson is a file in the
#| repository it was learnt in, and is told to work there and nowhere else.
sub cmd-lessons(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $place = place-here($g);
    my %policy = (try trust-of($env).policy) // %();
    my $sub = @a ?? @a.shift !! 'list';
    unless $sub eq 'list' | 'add' | 'show' | 'keep' | 'revert' | 'remove' | 'review' {
        return usage-error($env, 'lessons', "it is add, show, keep, revert, remove or review, not '$sub'");
    }
    LessonsCommand.new(:$env, :$g, home => home-of($env), :$place, :%policy, :@a, :$json).answer($sub);
}

# ------------------------------------------------------- the registry, and skills

my sub age-text(Str $iso --> Str) {
    my $t = try DateTime.new($iso);
    return 'never' without $t;
    my $s = (now - $t.Instant).Int max 0;
    return 'just now' if $s < 120;
    return "{$s div 60} minutes ago" if $s < 7200;
    return "{$s div 3600} hours ago" if $s < 172800;
    "{$s div 86400} days ago";
}

#| `321 registry`, asked once, with a method for each thing it can be asked.
my class RegistryCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has @.a;                 # the words after the command
    has Bool $.json;
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        given $sub {
            when 'use'             { self.use-another }
            when 'token'           { self.take-a-token }
            when 'sync' | 'status' { self.read-or-say-where-it-stands($sub) }
            default { return usage-error($!env, 'registry', "it is sync, token or use, not '$sub'") }
        }
    }

    method use-another(--> Int) {
        if @!a < 2 || !(@!a[1] ~~ / ^ [ 'https://' | 'http://' | 'file://' ] /) {
            return usage-error($!env, 'registry', 'say which registry: 321 registry use URL');
        }
        set-registry-url($!home, @!a[1]);
        if $!json { $!w.say(encode-json(%( url => registry-url($!home) ))); return 0 }
        if $!g.brief { $!w.say(brief-line('registry', registry-url($!home))); return 0 }
        learn-say($!env, [header('registry use', registry-url($!home)), '',
            |row-lines('registry:', registry-url($!home)),
            |row-lines('copy:', 'the copy kept here is of the registry it was read from; sync reads this one'), '',
            next-text('read it', '321 registry sync')]);
        return 0;
    }

    method take-a-token(--> Int) {
        my $t = ($!env.stdin.next // '').trim;
        set-registry-token($!home, $t);
        if $!json { $!w.say(encode-json(%( token => ($t ne '' ?? 'set' !! 'removed') ))); return 0 }
        if $!g.brief { $!w.say(brief-line('token', $t ne '' ?? 'set' !! 'removed')); return 0 }
        my $kept = $t ne ''
            ?? 'kept in ~/.321/registry-token, readable by you alone; it is never shown'
            !! 'none: the registry is read as anyone may read it';
        learn-say($!env, [header('registry token', $t ne '' ?? 'set' !! 'removed'), '',
            |row-lines('token:', $kept), '',
            next-text('read what it lets you see', '321 registry sync')]);
        return 0;
    }

    #| sync reads the registry, and sends what this person shares; status
    #| says what the copy here was when it was last read.
    method read-or-say-where-it-stands(Str $sub --> Int) {
        my %s = try { $sub eq 'sync' ?? registry-sync($!home) !! registry-state($!home) } // %();
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
        my $failed = $sub eq 'sync' && (%s<error> // '') ne '';
        my $told = '';
        if $sub eq 'sync' && !$failed && sharing-on($!home) {
            $told = self.send-the-reports;
            %s<reports> = $told;
        }
        if $!json { $!w.say(encode-json(%( url => registry-url($!home), |%s ))); return $failed ?? EXIT-FAILED !! 0 }
        if $!g.brief {
            my $state = $failed ?? 'unreachable' !! (%s<syncedAt> // '') ne '' ?? 'synced' !! 'never';
            $!w.say(brief-line('registry', registry-url($!home), $state,
                (%s<syncedAt> // ''), (%s<agents> // ''), (%s<skills> // '')));
            return $failed ?? EXIT-FAILED !! 0;
        }
        self.say-where-it-stands($sub, %s, $failed, $told);
    }

    #| What this person shares, sent to the record: how many outcomes went
    #| and were signed, and what the registry would not count.
    method send-the-reports(--> Str) {
        my %r = try { send-reports($!home) } // %();
        return "not sent: {$!.message}" if $!;
        return 'nothing new to send' unless %r<sent>;
        "{many-of(%r<sent>, 'outcome')} sent to the record"
            ~ (%r<signed> ?? ", {%r<signed>} signed" !! '')
            ~ (%r<duplicateReceipt> ?? "; {%r<duplicateReceipt>} already counted from another account" !! '')
            ~ (%r<unknownAgent> ?? "; {%r<unknownAgent>} for agents the registry does not hold" !! '');
    }

    method say-where-it-stands(Str $sub, %s, Bool $failed, Str $told --> Int) {
        my $have = (%s<syncedAt> // '') ne '';
        my $read = $failed ?? 'not read' !! $have ?? "read {age-text(%s<syncedAt>)}" !! 'never read';
        my $you-are = registry-token($!home) ne ''
            ?? 'known to it by your token'
            !! 'anyone: no token, so public descriptions only';
        my @l = header("registry" ~ ($sub eq 'sync' ?? ' sync' !! ''), $read), '';
        @l.append: row-lines('registry:', registry-url($!home));
        @l.append: row-lines('you are:', $you-are);
        @l.append: row-lines('problem:', %s<error>) if (%s<error> // '') ne '' && ($failed || $sub eq 'status');
        @l.append: self.rows-on-the-copy-here(%s, $failed);
        @l.append: row-lines('your reports:', $told) if $told ne '';
        @l.append: row-lines('packages:',
            'never served by the registry: an agent runs from a package pinned in your trust file');
        @l.push: '';
        @l.push: self.next-step($failed, $have, %s);
        learn-say($!env, @l);
        return $failed ?? EXIT-FAILED !! 0;
    }

    #| The copy of the registry kept here: what it holds, and when it was read.
    method rows-on-the-copy-here(%s, Bool $failed --> List) {
        return row-lines('copy here:', 'none yet') unless (%s<syncedAt> // '') ne '';
        my $skills = (%s<skills>:exists) ?? ", {many-of(%s<skills>.Int, 'skill')}" !! '';
        my $in-use = $failed ?? '; still in use' !! '';
        my @l;
        @l.append: row-lines('copy here:',
            "{many-of((%s<agents> // 0).Int, 'agent')}" ~ $skills ~ ", read {age-text(%s<syncedAt>)}" ~ $in-use);
        @l.append: row-lines('skills:', "not listed by this registry ({%s<skillsNote>})")
            if (%s<skillsNote> // '') ne '';
        @l.List;
    }

    #| The one next step: try again where the registry could not be read;
    #| else see who to ask, or the skills it offers; else read it.
    method next-step(Bool $failed, Bool $have, %s --> Str) {
        if $failed {
            return next-text('321 goes on working from what is here; try again when it can be reached',
                '321 registry sync');
        }
        return next-text('see who you can ask on this machine', '321 agents') if $have && (%s<skillsNote> // '') ne '';
        return next-text('see the skills it offers you', '321 skills available') if $have;
        next-text('read what you may see, and keep a copy', '321 registry sync');
    }
}

#| `321 registry`: where agents and skills are described, the copy kept
#| here, and the token this person holds.
sub cmd-registry(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $sub = @a ?? @a[0] !! 'status';
    RegistryCommand.new(:$env, :$g, home => home-of($env), :@a, :$json).answer($sub);
}

#| `321 record share [on|off]`: whether this machine adds what its person
#| said of their runs to the record, what goes and what stays, and what
#| is waiting to be sent.
my sub record-share(Env $env, Global $g, IO::Path $home, @a, Bool $json --> Int) {
    my $w = $env.stdout;
    my $word = (@a[1] // '').Str;
    return usage-error($env, 'record', "it is on or off, not '$word'") unless $word eq '' | 'on' | 'off';
    my $done = try { set-sharing($home, $word eq 'on') if $word ne ''; True };
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    my $on = sharing-on($home);
    my @p = try { reports-pending($home) } // ();
    my $token = registry-token($home) ne '';
    if $json {
        $w.say(encode-json(%(
            sharing  => $on,
            since    => sharing-since($home),
            registry => registry-url($home),
            token    => $token,
            key      => report-key($home),
            pending  => [ |@p ],
        )));
        return 0;
    }
    return say-the-sharing-as-records($w, $on, @p) if $g.brief;
    say-the-sharing-as-a-screen($env, $home, $on, $token, @p);
}

#| Sharing for a tool: whether it is on and how many reports wait, then a
#| line a report.
my sub say-the-sharing-as-records($w, $on, @p --> Int) {
    $w.say(brief-line('share', $on ?? 'on' !! 'off', @p.elems));
    for @p {
        $w.say(brief-line('report', .<agent>, .<version>, .<outcome>, (.<tokens> // ''),
            ((.<signature>:exists) ?? 'signed' !! 'unsigned')));
    }
    return 0;
}

#| Sharing for a person: whether it is on, what goes and what stays, the
#| reports waiting to be sent, and the next step.
my sub say-the-sharing-as-a-screen(Env $env, IO::Path $home, $on, $token, @p --> Int) {
    my @l = header('record share', $on ?? 'on' !! 'off'), '';
    @l.append: row-lines('sharing:', $on
        ?? "on: 321 registry sync sends what you said of your runs to {registry-url($home)}"
        !! 'off: nothing about your runs leaves this machine');
    @l.append: row-lines('goes:', 'for a run you gave an outcome: the agent and its version, the harness, '
        ~ 'how it ended, your outcome, tokens, cost, time, attempts');
    @l.append: row-lines('stays:', 'the request, files, paths, lessons, your notes and the run id');
    @l.append: row-lines('to send:', @p ?? many-of(@p.elems, 'run') !! 'nothing: no run with an outcome is waiting');
    @l.append: row-lines('signed:', how-the-reports-are-signed($home, @p)) if @p;
    @l.append: row-lines('token:', 'none: the registry takes reports only from someone it knows') if $on && !$token;
    if @p {
        @l.push: '';
        @l.push: line-of-a-report($_) for @p.head(8);
        @l.push: "  and {@p.elems - 8} more" if @p.elems > 8;
    }
    @l.push: '';
    @l.push: next-step-for-sharing($on, $token, @p);
    learn-say($env, @l);
    return 0;
}

#| Whether the reports waiting carry the signature this 321 gave their
#| receipts, and why not where they do not.
my sub how-the-reports-are-signed(IO::Path $home, @p --> Str) {
    my $sg = @p.grep({ .<signature>:exists }).elems;
    return "$sg of them carry the signature this 321 gave their receipt; its public key goes too" if $sg;
    return 'none of them: their receipts were not signed by the key here now' if report-key($home);
    'none: this 321 has no key (321 key new makes one, for receipts from then on)';
}

#| One report waiting to be sent: the agent, its version, the outcome and
#| the tokens it used.
my sub line-of-a-report($r --> Str) {
    sprintf('  %-22s %-10s %-10s %s', $r<agent>, ($r<version> || '-'), $r<outcome>,
        ($r<tokens>.defined ?? count-text($r<tokens>) ~ ' tokens' !! 'tokens not reported'));
}

#| The one next step for sharing: turn it on, say who you are, send what
#| waits, or say what came of a run.
my sub next-step-for-sharing($on, $token, @p --> Str) {
    return next-text('add what you said of your runs to the record', '321 record share on') unless $on;
    return next-text('say who you are to the registry', '321 registry token') unless $token;
    return next-text('send them', '321 registry sync') if @p;
    next-text('say what came of a run, and it can be sent', '321 outcome accepted');
}

#| `321 record AGENT`: how that agent's versions have done, as reported.
my sub record-of-an-agent(Env $env, Global $g, IO::Path $home, @a, Bool $json --> Int) {
    my $w = $env.stdout;
    my %r = try { agent-record($home, @a[0]) } // %();
    if $! {
        $env.stderr.say("321: {$!.message}");
        $env.stderr.say(next-text('see the agents the registry holds', '321 registry sync'));
        return EXIT-FAILED;
    }
    if $json { $w.say(encode-json(%r)); return 0 }
    my @v = @(%r<versions> // []).grep(Associative);
    if $g.brief {
        $w.say(brief-line('record', (%r<agent> // ''), (.<version> // ''), (.<enough> ?? 'enough' !! 'few'),
            (.<reports> // ''), (.<accounts> // ''),
            ((.<outcomes> // {})<accepted> // ''), ((.<tokens> // {})<median> // ''))) for @v;
        return 0;
    }
    my $name = (%r<agent> // record-name(@a[0])).Str;
    my @l = header("record $name", @v ?? many-of(@v.elems, 'version') ~ ' reported' !! 'no reports yet'), '';
    for @v -> %v {
        my @t = version-lines(%v);
        @l.append: row-lines(@t[0] ~ ':', @t[1 .. *].join('; '));
    }
    my %min = (%r<minimum> // {}).Hash;
    my $shown-at = %min
        ?? "; a version shows its figures at {%min<reports> // '?'} reports from {%min<accounts> // '?'} accounts"
        !! '';
    @l.append: row-lines('basis:', (%r<basis> // 'reported by people who ran it').Str ~ $shown-at);
    if @v.first({ .<signed> ~~ Associative }) {
        @l.append: row-lines('signed:', 'a signed report carries the signature of a key its reporter registered: '
            ~ 'a receipt was written, which does not make its figures true');
    }
    @l.push: '';
    @l.push: sharing-on($home)
        ?? next-text('say what came of a run of yours, and it joins the record', '321 outcome accepted')
        !! next-text('add what you said of your runs to the record', '321 record share on');
    learn-say($env, @l);
    0;
}

#| `321 record`: how an agent's versions have done, as the people who ran
#| them reported; and whether this machine adds what its person said.
sub cmd-record(Env $env, Global $g, @args --> Int) {
    my $home = home-of($env);
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    return usage-error($env, 'record', 'name an agent, or say share: 321 record 1da') unless @a;
    return record-share($env, $g, $home, @a, $json) if @a[0] eq 'share';
    record-of-an-agent($env, $g, $home, @a, $json);
}

#| `321 skills`, asked once: the words after the verb, the form to answer
#| in, and a method for each thing it can be asked.
my class SkillsCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has @.a;                 # the words after the verb
    has Bool $.json;
    has Str $.version;       # --version, for install
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        given $sub {
            when 'list'      { self.list-the-skills-here }
            when 'available' { self.list-what-the-registry-offers }
            when 'install'   { self.install-one }
            when 'show' | 'rollback' | 'remove' { self.with-one-that-is-here($sub) }
            when 'make'      { self.make-one }
            when 'draft'     { self.draft-one-for-an-agent }
            when 'always'    { self.give-one-always }
            when 'publish'   { self.publish-one }
            when 'check'     { self.check-one }
            when 'export'    { self.export-one }
            default {
                return usage-error($!env, 'skills', 'it is available, install, show, rollback, remove, make, draft, '
                    ~ "always, publish, export or check, not '$sub'");
            }
        }
    }

    method fail-line(Str $m, Str $advice, Str $cmd --> Int) {
        $!env.stderr.say("321: $m");
        $!env.stderr.say(next-text($advice, $cmd));
        EXIT-FAILED;
    }

    #| What a skill asks of the run it is given to; it grants none of it.
    method asks(%m --> Str) {
        return 'nothing beyond the run\'s own grants' unless @(%m<requires> // []);
        @(%m<requires> // []).join(', ') ~ ' (it works only where the run is granted these; it grants none)';
    }

    #| Where a skill's words are kept, written as a person would type it.
    method where-its-words-are(%m --> Str) {
        skill-dir($!home, %m<id>).add('SKILL.md').Str.subst(($*HOME // '').Str, '~');
    }

    method list-the-skills-here(--> Int) {
        my @s = installed-skills($!home);
        if $!json {
            my @skills = @s.map({ %( |$_, news => skill-news($!home, $_) ) });
            $!w.say(encode-json(%( skills => [ @skills ] )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line(.<id>, .<version>, .<digest>, .<source>, skill-news($!home, $_),
                (.<always> ?? 'always' !! ''))) for @s;
            return 0;
        }
        my @always = @s.grep({ so .<always> });
        my $every-run = @always ?? ", {@always.elems} given to every run you start" !! '';
        my @l = header('skills', @s ?? "{many-of(@s.elems, 'skill')} here" ~ $every-run !! 'none here yet'), '';
        for @s -> %m { @l.push: self.line-of-a-skill-here(%m) }
        @l.push: '' if @s;
        @l.push: @s
            ?? next-text('give one to a run; it adds no permission', "321 --skill {@s[0]<id>} <agent> <request...>")
            !! next-text('see what the registry offers you', '321 skills available');
        learn-say($!env, @l);
        return 0;
    }

    #| One skill here: its id, version and what it is for, and whether every
    #| run is given it or something new is waiting for it.
    method line-of-a-skill-here(%m --> Str) {
        my @notes = (%m<always> ?? 'always' !! '', skill-news($!home, %m)).grep(* ne '');
        sprintf('  %-28s v%-5s %s', %m<id>, %m<version>, %m<description>.substr(0, 40))
            ~ (@notes ?? "   ({@notes.join('; ')})" !! '');
    }

    method list-what-the-registry-offers(--> Int) {
        my %st = registry-state($!home);
        my @s = registry-skills($!home);
        my %here = installed-skills($!home).map({ .<id> => .<version> });
        if $!json {
            my @skills = @s.map({ %( $_.grep({ .key ne 'instructions' }) ) });
            $!w.say(encode-json(%(
                syncedAt => (%st<syncedAt> // Nil),
                url      => registry-url($!home),
                skills   => [ @skills ],
            )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line(.<id>, .<version>, (.<sharing> // ''), (%here{.<id>} // ''), (.<description> // '')))
                for @s;
            return 0;
        }
        if (%st<syncedAt> // '') eq '' {
            learn-say($!env, [header('skills available', 'the registry has not been read yet'), '',
                next-text('read what you may see', '321 registry sync')]);
            return 0;
        }
        my $as-it-was = "as the registry was {age-text(%st<syncedAt>)}";
        my @l = header('skills available', "{many-of(@s.elems, 'skill')}, {$as-it-was}"), '';
        for @s -> %r { @l.push: self.line-of-a-skill-offered(%r, %here) }
        @l.push: '' if @s;
        @l.push: @s
            ?? next-text('install one by name', "321 skills install {@s[0]<id>}")
            !! next-text('read the registry again', '321 registry sync');
        learn-say($!env, @l);
        return 0;
    }

    #| One skill the registry offers: its id, version, who sees it and what
    #| it is for, and whether it is here already.
    method line-of-a-skill-offered(%r, %here --> Str) {
        my $mark = self.whether-it-is-here(%r, %here);
        sprintf('  %-28s v%-5s %-8s %s',
            %r<id>, (%r<version> // ''), (%r<sharing> // ''), (%r<description> // '').substr(0, 36))
            ~ ($mark ne '' ?? "   ($mark)" !! '');
    }

    #| Whether a skill the registry offers is here: not at all, at that
    #| version, or at another.
    method whether-it-is-here(%r, %here --> Str) {
        return '' unless (%here{%r<id>}:exists);
        return 'here' if %here{%r<id>} eq (%r<version> // '').Str;
        "here: v{%here{%r<id>}}";
    }

    method install-one(--> Int) {
        return usage-error($!env, 'skills', 'say which skill: 321 skills install PUBLISHER/NAME') unless @!a;
        my ($m, $what) = try install-skill($!home, @!a[0], :version($!version));
        return self.fail-line($!.message, 'see what the registry offers you', '321 skills available') if $!;
        my %m = $m.Hash;
        if $!json { $!w.say(encode-json(%( |%m, result => $what ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, %m<version>, $what, %m<digest>)); return 0 }
        my @kept = @(%m<previous> // []) && $what eq 'updated'
            ?? row-lines('kept:', "version {@(%m<previous> // []).tail}, which it replaced; "
                ~ "321 skills rollback {%m<id>} puts it back")
            !! ();
        learn-say($!env, [header('skills install', "{%m<id>} $what"), '',
            |row-lines('skill:', "{%m<id>} version {%m<version>}"),
            |row-lines('from:', %m<source>),
            |row-lines('checked:', "its text matches the digest the registry gave ({%m<digest>.substr(0, 19)}…)"),
            |@kept,
            |row-lines('it asks for:', self.asks(%m)), '',
            next-text('give it to a run; it adds no permission', "321 --skill {%m<id>} <agent> <request...>")]);
        return 0;
    }

    #| Show, rollback and remove each speak of a skill that is here.
    method with-one-that-is-here(Str $sub --> Int) {
        return usage-error($!env, 'skills', "say which skill: 321 skills $sub PUBLISHER/NAME") unless @!a;
        my $have = installed-skill($!home, @!a[0]);
        return self.fail-line("{@!a[0]} is not installed here", 'see what is', '321 skills') without $have;
        my %m = $have.Hash;
        given $sub {
            when 'show'     { self.show-one(%m) }
            when 'rollback' { self.roll-one-back(%m) }
            when 'remove'   { self.remove-one(%m) }
        }
    }

    method show-one(%m --> Int) {
        my $news = skill-news($!home, %m);
        if $!json { $!w.say(encode-json(%( |%m, news => $news ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, %m<version>, %m<digest>, %m<source>, %m<installedAt>)); return 0 }
        learn-say($!env, [header('skills show', %m<id>), '',
            |self.rows-on-a-skill-here(%m, $news), '',
            next-text('read its words', self.where-its-words-are(%m))]);
        return 0;
    }

    #| A skill here: its version and any news of it, what it is, where it
    #| came from, its digest and harnesses, what it asks for, and the
    #| versions kept.
    method rows-on-a-skill-here(%m, $news --> List) {
        my $harnesses = @(%m<harnesses> // [])
            ?? @(%m<harnesses> // []).join(', ') ~ ', by its publisher\'s word'
            !! 'not stated';
        my $kept = @(%m<previous> // [])
            ?? "earlier versions {@(%m<previous> // []).join(', ')}"
            !! 'no earlier version';
        (
            |row-lines('skill:', "{%m<id>} version {%m<version>}" ~ ($news ne '' ?? "; $news" !! '')),
            |row-lines('what:', %m<description> ~ (%m<purpose> ne '' ?? " {%m<purpose>}" !! '')),
            |row-lines('from:', self.where-it-came-from(%m)),
            |row-lines('digest:', %m<digest>),
            |row-lines('harnesses:', $harnesses),
            |row-lines('it asks for:', self.asks(%m)),
            |row-lines('kept:', $kept),
        );
    }

    #| Where a skill came from: its source and when it was installed, who
    #| made it, and what it was adopted from.
    method where-it-came-from(%m --> Str) {
        my %p = %m<provenance> ~~ Associative ?? %m<provenance>.Hash !! {};
        my $made-by = (%p<createdBy> // '') ne '' ?? "; made by {%p<createdBy>}" !! '';
        my $adopted = %p<adoptedFrom> ~~ Associative
            ?? "; adopted from {%p<adoptedFrom><id>} v{%p<adoptedFrom><version>}"
            !! '';
        "{%m<source>}, installed {age-text(%m<installedAt>)}" ~ $made-by ~ $adopted;
    }

    method roll-one-back(%m --> Int) {
        my $n = try rollback-skill($!home, %m<id>);
        return self.fail-line($!.message, 'see what is kept', "321 skills show {%m<id>}") if $!;
        if $!json { $!w.say(encode-json($n)); return 0 }
        if $!g.brief { $!w.say(brief-line($n<id>, $n<version>, 'rolled back', $n<digest>)); return 0 }
        learn-say($!env, [header('skills rollback', $n<id>), '',
            |row-lines('now:', "version {$n<version>}, the copy this machine kept"),
            |row-lines('was:', "version {$n<rolledBackFrom>}, kept too: installing it again brings it back"), '',
            next-text('see it', "321 skills show {$n<id>}")]);
        return 0;
    }

    method remove-one(%m --> Int) {
        remove-skill($!home, %m<id>);
        if $!json { $!w.say(encode-json(%( id => %m<id>, removed => True ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, 'removed')); return 0 }
        learn-say($!env, [header('skills remove', %m<id>), '',
            |row-lines('removed:', "{%m<id>} and the earlier versions kept with it"), '',
            next-text('see what is left', '321 skills')]);
        return 0;
    }

    method make-one(--> Int) {
        # a skill of this person's own: the words of a file they wrote,
        # or the kept lessons of the repository they are in, under a name
        my $describe = self.take-the-word-after('--describe') // '';
        my $from = self.take-the-word-after('--from');
        return usage-error($!env, 'skills', '--from takes the SKILL.md you wrote') if $from.defined && $from eq '';
        $from //= '';
        my @sharing = <private shared>.grep({ @!a.first("--$_", :k).defined });
        if @sharing > 1 {
            return usage-error($!env, 'skills', 'a skill made of lessons is --private or --shared, not both');
        }
        my $sharing = @sharing[0] // '';
        @!a.splice(@!a.first("--$sharing", :k), 1) if $sharing ne '';
        if $sharing ne '' && $from ne '' {
            return usage-error($!env, 'skills',
                "--$sharing is for a skill made of lessons; one you wrote yourself is yours to say");
        }
        my %policy = (try trust-of($!env).policy) // %();
        if @!a < 1 || ($from eq '' && @!a < 2) || ($from ne '' && @!a > 1) {
            return usage-error($!env, 'skills', 'say its name, and the kept lessons or the file that make it: '
                ~ '321 skills make NAME LESSON...   or   321 skills make NAME --from FILE');
        }
        my ($m, $what) = try {
            $from ne ''
                ?? skill-from-file($!home, @!a[0], $from.IO)
                !! skill-from-lessons($!home, place-here($!g), @!a[0], @!a[1 .. *],
                    description => $describe, :%policy, :$sharing, by => who-am-i())
        };
        if $! && $from ne '' {
            return self.fail-line($!.message, 'see the open skill format', 'agentskills.io/specification');
        }
        return self.fail-line($!.message, 'see the lessons and their states', '321 lessons') if $!;
        my %m = $m.Hash;
        if $!json { $!w.say(encode-json(%( |%m, result => $what ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, %m<version>, $what, %m<digest>)); return 0 }
        self.say-the-skill-made(%m, $what, $from);
    }

    #| The word after a flag, taken from the words with the flag itself;
    #| Nil where the flag was not given.
    method take-the-word-after(Str $flag) {
        my $i = @!a.first($flag, :k) // return Nil;
        my $word = (@!a[$i + 1] // '').Str;
        @!a.splice($i, 2);
        $word;
    }

    #| A skill made here: what it is made of, who it is for, where its
    #| words are, and how to give it to every run.
    method say-the-skill-made(%m, $what, Str $from --> Int) {
        my $confidential = (%m<provenance> // {})<confidential>;
        learn-say($!env, [header('skills make', "{%m<id>} $what"), '',
            |row-lines('skill:', "{%m<id>} version {%m<version>}, yours, on this machine"),
            |row-lines('made of:', self.what-it-is-made-of(%m, $from)),
            |row-lines('what:', %m<description>),
            |self.rows-on-who-it-is-for(%m, $from),
            |row-lines('its words:', self.where-its-words-are(%m)),
            |row-lines('use it:', "321 --skill {%m<id>} <agent> <request...>; it adds no permission"), '',
            ($confidential
                ?? next-text('give it to every run you start where it is allowed', "321 skills always {%m<id>}")
                !! next-text('give it to every run you start, in any repository', "321 skills always {%m<id>}"))]);
        return 0;
    }

    #| What a skill made here is made of: the file its maker wrote, or the
    #| kept lessons of this repository, which stay where they are.
    method what-it-is-made-of(%m, Str $from --> Str) {
        return "the words of $from, as you wrote them" if $from ne '';
        my @from = @((%m<provenance> // {})<lessons> // []);
        "{many-of(@from.elems, 'kept lesson')} of {place-name(place-here($!g))}: {@from.join(', ')}; "
            ~ "they stay there, and are still told to work there";
    }

    #| Who a skill made here is for: the place its confidential lessons
    #| belong to, or its maker anywhere; nothing is said of a file.
    method rows-on-who-it-is-for(%m, Str $from --> List) {
        if (%m<provenance> // {})<confidential> {
            return row-lines('who it is for:',
                "confidential to {(%m<provenance>)<owner>}: given only to runs there, and never published");
        }
        return () unless $from eq '';
        row-lines('who it is for:',
            "yours to use anywhere and to share: you, {who-am-i()}, took these lessons' words wider by making it");
    }

    method draft-one-for-an-agent(--> Int) {
        # what an agent's kept lessons here would make, for another program to offer; nothing is written
        return usage-error($!env, 'skills', 'say which agent: 321 skills draft AGENT') unless @!a;
        my %d = skill-draft(place-here($!g), @!a[0].Str);
        if $!json { $!w.say(encode-json(%d)); return 0 }
        unless %d<ready> {
            learn-say($!env, [header('skills draft', @!a[0]), '',
                |row-lines('not yet:', "{many-of(%d<kept>, 'kept lesson')} for {@!a[0]} in this repository; "
                    ~ "a skill takes {SKILL-SUGGEST-AT} that can be shared"), '',
                next-text('see the lessons and their states', '321 lessons')]);
            return 0;
        }
        $!w.print(%d<instructions>);
        return 0;
    }

    method give-one-always(--> Int) {
        # a skill this person gives to every run they start, in any repository
        unless @!a == 1 || (@!a == 2 && @!a[1] eq 'off') {
            return usage-error($!env, 'skills', 'say which skill: 321 skills always PUBLISHER/NAME [off]');
        }
        my $on = @!a == 1;
        if $on {
            # it must be usable before every run is made to carry it
            my $why = skill-unusable($!home, @!a[0]);
            return self.fail-line($why, 'see the skills here', '321 skills') if $why;
        }
        my $n = try set-skill-always($!home, @!a[0], $on);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
        if $!json { $!w.say(encode-json($n)); return 0 }
        if $!g.brief { $!w.say(brief-line($n<id>, $n<version>, ($on ?? 'always' !! 'off'))); return 0 }
        my $now = $on
            ?? 'given to every run you start on this machine, for every agent, as --skill would; it adds no permission'
            !! 'given only to the runs you name it for with --skill';
        learn-say($!env, [header('skills always', "{$n<id>} " ~ ($on ?? 'on' !! 'off')), '',
            |row-lines('skill:', "{$n<id>} version {$n<version>}"),
            |row-lines('now:', $now),
            |row-lines('never:', 'added to a package a work system issued: that package is run as it was issued'), '',
            $on
                ?? next-text('stop giving it to every run', "321 skills always {$n<id>} off")
                !! next-text('see the skills here', '321 skills')]);
        return 0;
    }

    method publish-one(--> Int) {
        return usage-error($!env, 'skills', "say which skill: 321 skills publish {LOCAL-PUBLISHER}/NAME") unless @!a;
        my $p = try publish-skill($!home, @!a[0]);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
        if $!json { $!w.say(encode-json($p)); return 0 }
        if $!g.brief {
            my $what = $p<created> ?? 'created' !! $p<changed> ?? 'updated' !! 'unchanged';
            $!w.say(brief-line($p<id>, $p<version>, $p<sharing>, $what));
            return 0;
        }
        my $which = $p<created> ?? 'new' !! $p<changed> ?? 'a new version' !! 'unchanged: it already says this';
        my $who = $p<sharing> eq 'public'
            ?? 'everyone: it is public'
            !! 'your account only; a person makes it public on the registry\'s site';
        learn-say($!env, [header('skills publish', "{@!a[0]} -> {$p<id>}"), '',
            |row-lines('at the registry:', "{$p<id>} version {$p<version>}, " ~ $which),
            |row-lines('who sees it:', $who), '',
            next-text('decide who may use it', $p<url> ne '' ?? $p<url> !! '321 registry')]);
        return 0;
    }

    method check-one(--> Int) {
        # the open Agent Skills format, checked here by a grammar: no other program
        unless @!a {
            return usage-error($!env, 'skills', 'say which skill or folder: 321 skills check PUBLISHER/NAME|FOLDER');
        }
        my $layers = try check-skill-layers($!home, @!a[0]);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
        my @p = (|@($layers<format>), |@($layers<bundle>));
        my @warnings = @($layers<warnings>);
        # format problems, bundle problems and warnings are different claims and stay apart
        if $!json {
            $!w.say(encode-json(%(
                skill    => @!a[0],
                valid    => !@p,
                problems => [ |@p ],
                format   => [ |@($layers<format>) ],
                bundle   => [ |@($layers<bundle>) ],
                warnings => [ |@warnings ],
            )));
            return @p ?? 1 !! 0;
        }
        if $!g.brief { $!w.say(brief-line(@!a[0], (@p ?? 'invalid' !! 'valid'), |@p)); return @p ?? 1 !! 0 }
        if @p {
            learn-say($!env, [header('skills check', "{@!a[0]} does not meet the open skill format"), '',
                |@p.map({ |row-lines('✗', $_) }), '', next-text('the format', 'agentskills.io/specification')]);
            return 1;
        }
        self.say-it-meets-the-format(@warnings);
    }

    #| A skill that meets the open format: what was checked, anything worth
    #| reading, and where to put it so other harnesses load it.
    method say-it-meets-the-format(@warnings --> Int) {
        my @look-at = @warnings
            ?? ('', |@warnings.map({ |row-lines('look at:', $_) }),
                |row-lines('', 'these are things to read, found by pattern; none found would not show a skill is safe'))
            !! ();
        my $put-it = skill-id-ok(@!a[0])
            ?? "321 skills export {@!a[0]} ~/.claude/skills"
            !! 'copy the folder into a harness\'s skills folder';
        learn-say($!env, [header('skills check', "{@!a[0]} meets the open skill format"), '',
            |row-lines('✓', 'frontmatter, name, description and fields as agentskills.io/specification asks'),
            |@look-at, '',
            next-text('put it where other harnesses load skills', $put-it)]);
        return 0;
    }

    method export-one(--> Int) {
        # the open Agent Skills folder, for any harness that reads it
        if @!a < 2 {
            return usage-error($!env, 'skills', 'say which skill and where: 321 skills export PUBLISHER/NAME FOLDER');
        }
        my $f = try export-skill($!home, @!a[0], @!a[1].IO);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
        if $!json { $!w.say(encode-json(%( id => @!a[0], file => $f.Str ))); return 0 }
        if $!g.brief { $!w.say(brief-line(@!a[0], $f.Str)); return 0 }
        learn-say($!env, [header('skills export', @!a[0]), '',
            |row-lines('written:', $f.Str.subst(($*HOME // '').Str, '~')),
            |row-lines('format:', 'Agent Skills (agentskills.io): a folder with SKILL.md, '
                ~ 'frontmatter naming it and saying when to use it'), '',
            next-text('a harness that reads skills loads it from its skills folder, e.g. Claude Code',
                '321 skills export ' ~ @!a[0] ~ ' ~/.claude/skills')]);
        return 0;
    }
}

#| `321 skills`: the skills on this machine and the ones the registry
#| offers.  Installing checks the text against its digest and keeps the
#| version it replaces.  A skill grants nothing.
sub cmd-skills(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $version = '';
    with @a.first('--version', :k) -> $i { $version = (@a[$i + 1] // '').Str; @a.splice($i, 2) }
    my $sub = @a ?? @a.shift !! 'list';
    SkillsCommand.new(:$env, :$g, home => home-of($env), :@a, :$json, :$version).answer($sub);
}

# ------------------------------------------------------------ upgrade

#| What `321 upgrade` says, in the form that was asked for: a screen,
#| a record or a document, and a failure on stderr.
my class UpgradeBeingAnswered {
    has Env $.env;
    has Global $.g;
    has Bool $.json;

    method failed(Str $m, Str $advice, Str $cmd --> Int) {
        $!env.stderr.say("321 upgrade: $m");
        $!env.stderr.say(next-text($advice, $cmd)) unless $!g.brief || $!json;
        EXIT-FAILED;
    }

    #| Nothing to replace: where this 321 stands beside the latest, or the one asked for.
    method say-where-it-stands(Str $sub, Str $want, Bool $ahead, %inst --> Int) {
        my $w = $!env.stdout;
        if $!json {
            $w.say(encode-json(%(
                schema    => '321-upgrade/1',
                current   => VERSION,
                latest    => $want,
                available => $ahead,
                upgraded  => False,
            )));
            return 0;
        }
        if $!g.brief { $w.say(brief-line($ahead ?? 'available' !! 'latest', VERSION, $want)); return 0 }
        my @l = header('upgrade' ~ ($sub eq 'check' ?? ' check' !! ''), $ahead ?? "$want is out" !! "nothing to do");
        @l.push: '';
        @l.append: row-lines('this is:', "321 {VERSION}, at {%inst<command>}");
        @l.append: row-lines('latest:', self!what-the-latest-is($sub, $want, $ahead));
        @l.push: '';
        @l.push: $ahead ?? next-text('put it where this one is; this one is kept beside it', '321 upgrade')
                        !! "{glyph('yes')} 321 {VERSION} is the latest: nothing to do.";
        learn-say($!env, @l);
        return 0;
    }

    #| What the screen says of the latest: the one asked for, or the latest beside this one.
    method !what-the-latest-is(Str $sub, Str $want, Bool $ahead --> Str) {
        return "not looked up: you asked for {$want}, which this is" if $sub eq 'to';
        return "321 $want" if $ahead;
        return "321 $want, which this is ahead of" if newer(VERSION, $want);
        "321 $want, which this is";
    }

    #| Where a release cannot replace this 321, it says so and gives the exit code; nothing where it can.
    method cannot-replace-it(%inst --> Int) {
        return self.failed(
            "this 321 is built in its own repository ({%inst<file>}), so a release does not replace it",
            'bring the repository up to date and build it there',
            'git pull',
        ) if %inst<kind> eq 'checkout';
        return self.failed(
            'this 321 runs from source, so there is no file for a release to replace',
            'bring the source up to date',
            'git pull',
        ) if %inst<kind> eq 'source';
        return self.failed(
            'on Windows a running program cannot be replaced by itself: '
                ~ 'download the new file and put it in place of this one',
            'the releases have it',
            RELEASES ~ '/latest',
        ) if $*DISTRO.is-win;
        Int;
    }

    #| Fetch it, check it and put it in place, with a line while it fetches; then say what is where.
    method replace-it(Str $want, %inst --> Int) {
        $!env.stderr.print("fetching 321 $want ...\r") if $!env.interactive && !$!g.brief && !$!json;
        # held as an item: a refusal leaves the try with nothing, which no hash can be made of
        my $u = try upgrade-to($want, VERSION, %inst);
        my $problem = $! ?? $!.message !! '';
        $!env.stderr.print("\e[2K\r") if $!env.interactive && !$!g.brief && !$!json;
        return self.failed($problem, 'this 321 is as it was', '321 version') if $problem ne '';
        self!say-it-was-replaced($want, %$u);
    }

    method !say-it-was-replaced(Str $want, %u --> Int) {
        my $w = $!env.stdout;
        if $!json {
            $w.say(encode-json(%(
                schema    => '321-upgrade/1',
                current   => VERSION,
                latest    => $want,
                available => False,
                upgraded  => True,
                path      => %u<path>,
                file      => %u<file>,
                kept      => %u<kept>,
                sha256    => %u<sha256>,
            )));
            return 0;
        }
        if $!g.brief { $w.say(brief-line('upgraded', VERSION, $want, %u<path>, %u<kept>)); return 0 }
        my @l = header('upgrade', "{VERSION} to $want"), '';
        @l.append: row-lines('now:', "321 $want, at {%u<path>}");
        @l.append: row-lines('kept:', "321 {VERSION}, at {%u<kept>}");
        @l.append: row-lines('checked:',
            "the file is the one release $want published (sha256), and it answers as 321 $want");
        @l.append: row-lines('not checked:', 'who built it: the sha256 comes from the same place as the file');
        @l.append: row-lines('runs:', 'any in flight go on as they are; the next one starts on the new 321');
        @l.push: '';
        @l.push: "{glyph('yes')} You are on 321 $want.";
        @l.push: next-text('to go back', "321 upgrade to {VERSION}");
        learn-say($!env, @l);
        0;
    }
}

#| `321 upgrade`: the latest released 321, put where this one is.  Only
#| when a person types it; `check` only looks.  The file is compared
#| with the sha256 its release publishes and run once to say which 321
#| it is before anything here changes, and the one replaced is kept.
sub cmd-upgrade(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $sub = @a ?? @a[0] !! 'now';
    return usage-error($env, 'upgrade',
        "it is 321 upgrade, 321 upgrade check or 321 upgrade to VERSION, not '$sub'",
    ) unless $sub eq 'now' | 'check' | 'to';
    return usage-error($env, 'upgrade', 'say which version: 321 upgrade to 0.9.0')
        if $sub eq 'to' && !(@a.elems == 2 && version-word(@a[1]));
    return usage-error($env, 'upgrade', "it takes no more words after '$sub'") if $sub ne 'to' && @a > 1;
    my $up = UpgradeBeingAnswered.new(:$env, :$g, :$json);
    my $want = $sub eq 'to' ?? @a[1].subst(/^ 'v'/, '') !! (try latest-version());
    return $up.failed(
        $!.message,
        'this 321 goes on working; try again when the releases can be reached',
        '321 upgrade check',
    ) without $want;
    my $ahead = newer($want, VERSION);
    my %inst = installed();
    my $nothing-to-replace = $sub eq 'check' || ($sub eq 'now' && !$ahead) || ($sub eq 'to' && $want eq VERSION);
    return $up.say-where-it-stands($sub, $want, $ahead, %inst) if $nothing-to-replace;
    with $up.cannot-replace-it(%inst) { return $_ }
    $up.replace-it($want, %inst);
}

# ------------------------------------------------------------ completion

#| `321 completion bash|zsh|fish` writes the script a shell sources;
#| `321 completion words -- <typed...>` is the seam that script calls on
#| every TAB.  Both read the one registry that dispatch and help read, so
#| no shell holds a list of its own and none can drift.  Completing
#| nothing runs, loads no package and asks for no authority
#| (loading-executes-nothing.cli.321.do): it reads trust.json and each
#| package's agent.json, and writes nothing anywhere.
sub cmd-completion(Env $env, Global $g, @args --> Int) {
    return usage-error($env, 'completion', 'say which shell: bash, zsh or fish') unless @args;
    my $what = @args[0];
    if $what eq 'words' {
        my @typed = @args[1 .. *];
        @typed.shift if @typed && @typed[0] eq '--';
        my $trust = $env.trust-path ne ''
            ?? $env.trust-path.IO
            !! home-of($env).add('trust.json');
        $env.stdout.say($_) for candidates(@typed, :$trust);
        return 0;
    }
    return usage-error($env, 'completion', "there is no completion for '$what'; it is bash, zsh or fish")
        unless so($what eq 'bash' | 'zsh' | 'fish');
    $env.stdout.print(script($what));
    0;
}

#| `321 packages builtin NAME`: a package 321 carries, written out; its path is the result.
my sub package-from-a-builtin(Env $env, Global $g, @args --> Int) {
    my $w = $env.stdout;
    my $dir = try materialise-builtin(@args[1], home-of($env));
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my ($m, $d) = try validate-package($dir);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    # The path is the result, and a tool (iz4's launcher among them)
    # reads this command's standard output as nothing but the path.
    # Into a pipe that is all it gets; the screen is for a terminal.
    if $g.brief || !pretty-on() { $w.say($dir.Str); return 0 }
    $w.say(header('packages builtin', @args[1]));
    $w.say('');
    $w.say($_) for flat row-lines('path:', $dir.Str), row-lines('package:', "{$m<id>} {$m<version>}");
    $w.say('');
    $w.say(next-text('run it by path, no trust file needed', "321 --package-dir $dir {@args[1]} <request...>"));
    return 0;
}

#| `321 packages validate DIR`: whether a directory is a package 321 would load.
my sub validate-a-package(Env $env, Global $g, @args --> Int) {
    my $w = $env.stdout;
    my ($m, $d) = try validate-package(@args[1].IO);
    if $! {
        # in pipeline mode a failure is one line on standard error and the exit code
        if $g.brief { $env.stderr.say("321 packages validate: {@args[1]}: {$!.message}"); return EXIT-FAILED }
        $w.say(header('packages validate', @args[1]));
        $w.say('');
        $w.say("{glyph('no')} invalid: {$!.message}");
        $w.say('');
        $w.say(next-text('fix what it names, then validate again', "321 packages validate {@args[1]}"));
        return EXIT-FAILED;
    }
    if $g.brief { $w.say(brief-line('valid', $m<id>, $m<version>, $d)); return 0 }
    $w.say(header('packages validate', @args[1]));
    $w.say('');
    $w.say("{glyph('yes')} valid: {$m<id>} {$m<version>}");
    $w.say('');
    $w.say($_) for flat row-lines('digest:', $d.Str);
    $w.say('');
    $w.say(next-text('pin it in the trust file so it can be asked by name', '321 help trust'));
    return 0;
}

#| `321 packages digest DIR [--write]`: the digest of a package's files.
my sub digest-a-package(Env $env, Global $g, @args --> Int) {
    my $w = $env.stdout;
    my ($d, $entries) = try compute(@args[1].IO);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    my $write = @args > 2 && @args[2] eq '--write';
    if $write {
        try write-digest-file(@args[1].IO, $d);
        if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    }
    if $g.brief { $w.say(brief-line($d, @$entries.elems, @args[1])); return 0 }
    $w.say(header('packages digest', @args[1]));
    $w.say('');
    my $files = many-of(@$entries.elems, 'file') ~ ($write ?? '; written to DIGEST' !! '');
    $w.say($_) for flat row-lines('digest:', $d.Str), row-lines('files:', $files);
    $w.say('');
    $w.say($write
        ?? next-text('validate the package', "321 packages validate {@args[1]}")
        !! next-text('write it into the package as its DIGEST file', "321 packages digest {@args[1]} --write"));
    return 0;
}

#| `321 packages show NAME`: a package the trust file names, as it loads.
my sub show-a-package(Env $env, Global $g, @args --> Int) {
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my $l = try load-resolved($cfg.resolve(@args[1]));
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-DENIED }
    my %m = $l.manifest;
    $env.stdout.say(header('packages show', "{%m<id>} {%m<version>}"));
    $env.stdout.say('');
    $env.stdout.say("digest:     {$l.digest}");
    $env.stdout.say("trust:      {$l.label}");
    my $licence = (%m<licence><spdx> ~ ' ' ~ %m<licence><url>).trim;
    $env.stdout.say("publisher:  {%m<publisher><domain>}   owner: {%m<owner><legalName>}   licence: $licence");
    $env.stdout.say("role:       {%m<identity><role>}");
    $env.stdout.say("requires:   {@(%m<capabilities><required> // []).join(', ')}");
    $env.stdout.say("optional:   {@(%m<capabilities><optional> // []).join(', ')}");
    $env.stdout.say("denied:     {@(%m<capabilities><denied> // []).join(', ')}");
    $env.stdout.say("enforce:    {@(%m<harness><requires> // []).join(', ')}");
    $env.stdout.say("placement:  {@(%m<placement><allowed> // []).join(', ')}");
    my @procs = @(%m<procedures> // []);
    $env.stdout.say("procedures: {@procs.map({ $_<name> }).join(', ')}") if @procs;
    $env.stdout.say('');
    $env.stdout.say(next-text('ask it', "321 {@args[1]} <request...>"));
    return 0;
}

sub cmd-packages(Env $env, Global $g, @args --> Int) {
    return usage-error($env, 'packages', @args ?? "'packages {@args.join(' ')}' needs more" !! 'say what to do')
        if @args < 2;
    given @args[0] {
        when 'builtin'  { return package-from-a-builtin($env, $g, @args) }
        when 'validate' { return validate-a-package($env, $g, @args) }
        when 'digest'   { return digest-a-package($env, $g, @args) }
        when 'show'     { return show-a-package($env, $g, @args) }
    }
    usage-error($env, 'packages', "there is no 'packages {@args[0]}'");
}

#| `321 trust show`: what the trust file pins.
my sub trust-show(Env $env, Global $g, Config $cfg, @args --> Int) {
    return say-the-trust-file-as-data($env, $cfg) if $g.json-out;
    return say-the-trust-file-briefly($env, $cfg) if $g.brief;
    $env.stdout.say(header('trust show', $cfg.path.Str));
    $env.stdout.say('');
    say-a-publisher($env, $_, $cfg.publishers{$_}) for $cfg.publishers.keys.sort;
    $env.stdout.say("local/$_ {$cfg.local{$_}<path>}") for $cfg.local.keys.sort;
    $env.stdout.say("alias $_ -> {$cfg.aliases{$_}}") for $cfg.aliases.keys.sort;
    $env.stdout.say('');
    $env.stdout.say(next-text('check that every agent named here loads', '321 trust check'));
    return 0;
}

#| What the trust file pins, as data: publishers' public keys and pins, and local packages.
my sub say-the-trust-file-as-data(Env $env, Config $cfg --> Int) {
    my %publishers = $cfg.publishers.map({
        .key => %(
            keys     => [ @(.value<keys> // []) ],
            packages => (.value<packages> // {}),
        )
    });
    my %local = $cfg.local.map({ .key => %( path => (.value<path> // '') ) });
    $env.stdout.say(encode-json(%(
        schema     => '321.trust-show.v1',
        path       => $cfg.path.Str,
        publishers => %publishers,
        local      => %local,
    )));
    return 0;
}

#| The trust file for a pipe: a line for each pin, the publishers' first and then the local ones.
my sub say-the-trust-file-briefly(Env $env, Config $cfg --> Int) {
    say-a-publishers-pins-briefly($env, $_, $cfg.publishers{$_}) for $cfg.publishers.keys.sort;
    $env.stdout.say(brief-line("local/$_", '', 'local', $cfg.local{$_}<path>)) for $cfg.local.keys.sort;
    return 0;
}

#| A line for each package one publisher pins; a pin that names no level is verified.
my sub say-a-publishers-pins-briefly(Env $env, $d, %p) {
    for (%p<packages> // {}).keys.sort -> $n {
        my %pin = %p<packages>{$n};
        my $level = %pin<trust> eq '' ?? LEVEL-VERIFIED !! %pin<trust>;
        $env.stdout.say(brief-line("$d/$n", %pin<version>, $level, %pin<path>));
    }
}

#| A publisher on the trust screen: its keys, then each package it pins and at what level.
my sub say-a-publisher(Env $env, $d, %p) {
    $env.stdout.say("publisher $d: {@(%p<keys> // []).elems} key(s)");
    $env.stdout.say("  key {$_<keyId>} {$_<note>}") for @(%p<keys> // []);
    for (%p<packages> // {}).keys.sort -> $n {
        my %pin = %p<packages>{$n};
        my $level = %pin<trust> eq '' ?? LEVEL-VERIFIED !! %pin<trust>;
        $env.stdout.say("  $d/$n {%pin<version>} $level {%pin<path>}");
    }
}

#| `321 trust project pin AGENT`: write the pin; the exit code, said, where it could not be.
my sub pin-for-the-project(Env $env, Global $g, Config $cfg, Str $root, IO::Path $home, @rest) {
    return usage-error($env, 'trust', 'name the agent to pin: 321 trust project pin b1ll') unless @rest[1].defined;
    my ($agent, $err) = load-agent-named($cfg, $g, @rest[1]);
    with $err { $env.stderr.say("321: $err"); return EXIT-USAGE }
    my $done = try { write-project-pins($root, $home, $agent, @($g.skill)); True };
    if $! { $env.stderr.say("321: {$!.message.trim}"); return EXIT-FAILED }
    Int;
}

#| A project's pins beside what is here: a row for each agent and skill it pins.
my sub project-pin-rows(Config $cfg, Global $g, IO::Path $home, %p --> Array) {
    my @rows;
    for (%p<agents> // {}).sort(*.key) -> $kv {
        my ($a, $e) = load-agent-named($cfg, $g, $kv.key);
        my $here = $a.defined ?? $a.digest !! '';
        @rows.push(%(
            kind    => 'agent',
            id      => $kv.key,
            version => ($kv.value<version> // ''),
            digest  => ($kv.value<digest> // ''),
            here    => ($a.defined ?? ($a.manifest<version> // '') !! ''),
            same    => $here eq ($kv.value<digest> // ''),
        ));
    }
    for (%p<skills> // {}).sort(*.key) -> $kv {
        my $d = (try installed-skill($home, $kv.key)) // Any;
        @rows.push(%(
            kind    => 'skill',
            id      => $kv.key,
            version => ($kv.value<version> // ''),
            digest  => ($kv.value<digest> // ''),
            here    => (($d // {})<version> // ''),
            same    => (($d // {})<digest> // '') eq ($kv.value<digest> // ''),
        ));
    }
    @rows;
}

my sub say-project-pins(Env $env, Str $root, @rows --> Int) {
    my @l = header('trust project', $root), '';
    @l.push: '  nothing is pinned for this project yet' unless @rows;
    for @rows -> %r {
        my $mark = %r<same> ?? glyph('yes') !! glyph('no');
        @l.push: sprintf('  %s %-6s %-26s %-8s %s', $mark, %r<kind>, %r<id>, %r<version>, how-the-pin-stands-here(%r));
    }
    @l.push: '';
    @l.push: after-the-project-pins(@rows);
    learn-say($env, @l);
    return 0;
}

#| What a pin's row says of the copy here: the same, missing, or other content.
my sub how-the-pin-stands-here(%r --> Str) {
    return 'the same here' if %r<same>;
    return 'not here' if %r<here> eq '';
    "here it is {%r<here>}, with other content";
}

#| The step after the pins: pin an agent, settle a pin that differs, or all is well.
my sub after-the-project-pins(@rows) {
    return next-text('pin the agent this project is worked on with', '321 trust project pin <agent>') unless @rows;
    return next-text(
        'get the pinned version here, or change the pin with the team: runs with it are refused until they agree',
        '321 trust show',
    ) if @rows.first({ !.<same> }).defined;
    all-well('pinned',
        "{many-of(@rows.elems, 'pin')} in .321/pins.json match what is here; commit the file to share them.");
}

#| `321 trust project [pin AGENT]`: what this project pins (.321/pins.json), beside what is here.
my sub trust-project(Env $env, Global $g, Config $cfg, @args --> Int) {
    my ($root, $kind) = resolve-workspace($g.workspace);
    if $root eq '' {
        $env.stderr.say('321: this is not inside a project: there is no directory to keep pins in');
        return EXIT-USAGE;
    }
    my $home = home-of($env);
    my @rest = @args[1 .. *].grep({ $_ ne '--plain' && $_ ne '--json' && $_ ne '--brief' });
    if @rest && @rest[0] eq 'pin' {
        my $refused = pin-for-the-project($env, $g, $cfg, $root, $home, @rest);
        return $refused if $refused.defined;
    }
    elsif @rest {
        return usage-error($env, 'trust', "it is project, or project pin AGENT, not 'project {@rest[0]}'");
    }
    my @rows = project-pin-rows($cfg, $g, $home, read-project-pins($root));
    if $g.json-out || so @args.first('--json') {
        $env.stdout.say(encode-json-pretty(%(
            schema  => 'project-pins-status.v1',
            project => $root,
            file    => project-pins-file($root).Str,
            pins    => [ |@rows ],
        )));
        return 0;
    }
    if $g.brief || so @args.first('--brief') {
        $env.stdout.say(brief-line('pin', .<kind>, .<id>, .<version>, (.<same> ?? 'same' !! 'differs'), .<here>))
            for @rows;
        return 0;
    }
    say-project-pins($env, $root, @rows);
}

#| `321 trust check`: whether every agent the trust file names loads as pinned.
my sub trust-check(Env $env, Global $g, Config $cfg, @args --> Int) {
    my $w = $env.stdout;
    my @rows; my @failed;
    for $cfg.configured -> $r {
        my $l = try load-resolved($r);
        if $! { @rows.push([ 'failed', $r.id.Str, $r.level, $!.message ]); @failed.push($r.id.Str); next }
        @rows.push([ 'loads', $r.id.Str, $r.level, 'as pinned' ]);
    }
    if $g.brief { $w.say(brief-line(|$_)) for @rows; return @failed ?? EXIT-FAILED !! 0 }
    $w.say(header('trust check', $cfg.path.Str));
    $w.say('');
    # each row says in words what its mark means, so no legend is needed
    my $wide = @rows.map({ .[1].chars }).max // 10;
    for @rows -> @r {
        my $loads = @r[0] eq 'loads';
        my $mark  = $loads ?? glyph('yes') !! glyph('no');
        my $said  = $loads ?? 'loads as pinned' !! "did not load: {@r[3]}";
        $w.say(sprintf('%s %-*s  %-12s %s', $mark, $wide, @r[1], @r[2], $said));
    }
    $w.say('');
    if @failed {
        my @fixes = @failed.map({ "fix the pin for $_ in {$cfg.path}; the digest or path is what usually moved" });
        $w.print(say-next(@fixes, :then('321 trust check')));
        return EXIT-FAILED;
    }
    $w.say(next-text('see them as a list', '321 agents'));
    $w.say('');
    $w.say(all-well('loaded', "{@rows.elems} of {many-of(@rows.elems, 'agent')} named here load as pinned.")) if @rows;
    return 0;
}

sub cmd-trust(Env $env, Global $g, @args --> Int) {
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    my $sub = @args ?? @args[0] !! 'show';
    given $sub {
        when 'show'    { return trust-show($env, $g, $cfg, @args) }
        when 'project' { return trust-project($env, $g, $cfg, @args) }
        when 'check'   { return trust-check($env, $g, $cfg, @args) }
        when 'network' { return trust-network($env, $g, $cfg, @args[1] // '') }
        when 'now'     { return trust-now($env, $g, $cfg, @args[1] // '') }
    }
    usage-error($env, 'trust', "there is no 'trust $sub'");
}

#| Write a trust document where the trust file is, whole or not at all,
#| and read it back; dies where it cannot.  The path it was written to.
my sub keep-trust-doc(Config $cfg, %doc --> IO::Path) {
    my $path = ($cfg.path ne '' ?? $cfg.path !! default-trust-path().Str).IO;
    $path.parent.mkdir unless $path.parent.d;
    $path.parent.chmod(0o700);
    my $tmp = $path.parent.add($path.basename ~ ".$*PID.tmp");
    $tmp.spurt(to-pretty('TrustConfig', %doc) ~ "\n");
    $tmp.chmod(0o600);
    $tmp.rename($path);
    load-trust($path);      # what was written reads back
    $path;
}

my sub network-standing(Str $n --> Str) { $n eq '' ?? NETWORK-PROVIDER-ONLY ~ ' (the default)' !! $n }
my sub network-meaning(Str $n --> Str) {
    given $n eq '' ?? NETWORK-PROVIDER-ONLY !! $n {
        when NETWORK-OPEN { 'an agent may use the network as it works' }
        when NETWORK-NONE { 'an agent reaches nothing, its model provider included' }
        default {
            'an agent reaches only its model provider; a shell it is granted cannot be kept off the network, '
                ~ 'so a run with shell.run needs a harness that can, or --network open'
        }
    }
}

#| `321 trust network [none|provider_only|open]`: the network every run
#| started here gets unless --network says otherwise.  Said, or set: the
#| one standing grant a person changes often enough to deserve a word.
#| A wider network is said as what it widens, in words, before the file
#| is named.
sub trust-network(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    my $was = ((($cfg.policy // {})<limits> // {})<network> // '').Str;
    return say-the-network-standing($env, $g, $cfg, $was) if $want eq '';
    return usage-error($env, 'trust', "network is none, provider_only or open, not '$want'")
        unless is-in($want, [NETWORK-NONE, NETWORK-PROVIDER-ONLY, NETWORK-OPEN]);
    return say-the-network-unchanged($env, $g, $cfg, $want) if $want eq $was;
    my %doc = $cfg.doc;
    %doc<schema> = SCHEMA-TRUST-CONFIG if (%doc<schema> // '') eq '';
    %doc<policy> = {} unless %doc<policy> ~~ Associative;
    %doc<policy><limits> = {} unless %doc<policy><limits> ~~ Associative;
    %doc<policy><limits><network> = $want;
    my $path = try keep-trust-doc($cfg, %doc);
    if $! { $env.stderr.say("321 trust: {$!.message}"); return EXIT-FAILED }
    if $g.brief { $w.say(brief-line('network', $want, 'set', $path.Str)); return 0 }
    my $agent = $cfg.aliases.keys.sort.head // '<agent>';
    $w.say(header('trust network', "$want, was {network-standing($was)}"));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', $want),
                        row-lines('means:', network-meaning($want)),
                        row-lines('file:', $path.Str);
    $w.say('');
    $w.say('Every run started here takes it: at the shell, with 321 start, and from Mission Control. '
        ~ 'One run is still narrowed with --network before the agent\'s name. '
        ~ 'A package another system issues carries its own.');
    $w.say('');
    $w.say(next-text('ask an agent, and it has the network', "321 $agent <request...>"));
    0;
}

#| `321 trust network` with no word after it: the network runs started here get, and what it means.
my sub say-the-network-standing(Env $env, Global $g, Config $cfg, Str $was --> Int) {
    my $w = $env.stdout;
    my ($network, $set) = $was eq '' ?? (NETWORK-PROVIDER-ONLY, 'default') !! ($was, 'set');
    if $g.brief { $w.say(brief-line('network', $network, $set, $cfg.display-path)); return 0 }
    $w.say(header('trust network', network-standing($was)));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', network-standing($was)),
                        row-lines('means:', network-meaning($was)),
                        row-lines('file:', $cfg.display-path);
    $w.say('');
    $w.say(next-text('widen it for every run started here, or narrow it', '321 trust network open'));
    return 0;
}

#| `321 trust network` set to what it already is: nothing is written.
my sub say-the-network-unchanged(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    if $g.brief { $w.say(brief-line('network', $want, 'unchanged', $cfg.display-path)); return 0 }
    $w.say(header('trust network', "$want already"));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', $want),
                        row-lines('means:', network-meaning($want)),
                        row-lines('file:', $cfg.display-path);
    return 0;
}

my sub now-standing(Int $n --> Str) { $n > 0 ?? "$n at once" !! 'no limit (the default)' }
my sub now-meaning(Int $n --> Str) {
    return 'an agent starts every run it is given at once; only two runs writing in one workspace wait for each other'
        unless $n > 0;
    "an agent works on $n thing{$n == 1 ?? '' !! 's'} at once here; "
        ~ 'a run started past that waits its turn, oldest first';
}

#| `321 trust now [N|none]`: how many runs of one agent work at once
#| here.  A run started past it waits its turn, oldest first; nothing is
#| refused and nothing chooses between pieces of work.
sub trust-now(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    my $was = ((($cfg.policy // {})<now>) // 0).Int;
    return say-how-many-at-once($env, $g, $cfg, $was) if $want eq '';
    return usage-error($env, 'trust', "now is a number of runs, 1 or more, or none; not '$want'")
        unless $want eq 'none' || ($want ~~ /^ \d+ $/ && $want.Int >= 1);
    my $n = $want eq 'none' ?? 0 !! $want.Int;
    return say-how-many-at-once-unchanged($env, $g, $cfg, $n) if $n == $was;
    my %doc = $cfg.doc;
    %doc<schema> = SCHEMA-TRUST-CONFIG if (%doc<schema> // '') eq '';
    %doc<policy> = {} unless %doc<policy> ~~ Associative;
    if $n > 0 { %doc<policy><now> = $n }
    else { %doc<policy><now>:delete }
    my $path = try keep-trust-doc($cfg, %doc);
    if $! { $env.stderr.say("321 trust: {$!.message}"); return EXIT-FAILED }
    if $g.brief { $w.say(brief-line('now', $n > 0 ?? $n.Str !! 'none', 'set', $path.Str)); return 0 }
    $w.say(header('trust now', "{now-standing($n)}, was {now-standing($was)}"));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', now-standing($n)),
                        row-lines('means:', now-meaning($n)),
                        row-lines('file:', $path.Str);
    $w.say('');
    $w.say('It holds for runs started here from now on: with 321 start and from Mission Control. '
        ~ 'A run already going is not touched, and a package another system issues is hosted as it stands.');
    $w.say('');
    $w.say(next-text('see who is working and who waits', '321 tui'));
    0;
}

#| `321 trust now` with no word after it: how many runs work at once here, and what that means.
my sub say-how-many-at-once(Env $env, Global $g, Config $cfg, Int $was --> Int) {
    my $w = $env.stdout;
    my ($limit, $set) = $was > 0 ?? ($was.Str, 'set') !! ('none', 'default');
    if $g.brief { $w.say(brief-line('now', $limit, $set, $cfg.display-path)); return 0 }
    $w.say(header('trust now', now-standing($was)));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', now-standing($was)),
                        row-lines('means:', now-meaning($was)),
                        row-lines('file:', $cfg.display-path);
    $w.say('');
    $w.say(next-text('have each agent finish one thing before the next', '321 trust now 1'));
    return 0;
}

#| `321 trust now` set to what it already is: nothing is written.
my sub say-how-many-at-once-unchanged(Env $env, Global $g, Config $cfg, Int $n --> Int) {
    my $w = $env.stdout;
    if $g.brief { $w.say(brief-line('now', $n > 0 ?? $n.Str !! 'none', 'unchanged', $cfg.display-path)); return 0 }
    $w.say(header('trust now', "{now-standing($n)} already"));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', now-standing($n)),
                        row-lines('means:', now-meaning($n)),
                        row-lines('file:', $cfg.display-path);
    return 0;
}

#| The standing policy in words, never as a document: what stands
#| approved, by whom, and whether any limit is set.
sub policy-text(%policy --> Str) {
    my @parts;
    for @(%policy<standingApprovals> // []) -> %sa {
        @parts.push("{%sa<action>} to {@(%sa<targets> // []).join(', ')} stands approved by {%sa<approvedBy>}");
    }
    @parts.push('no standing approvals') unless @parts;
    # a zero or an empty value is no limit, as the Limits shape reads it
    my @limits = (%policy<limits> // {}).pairs.grep({ .value.defined && .value ne '' && .value ne '0' }).sort(*.key);
    @parts.push(@limits ?? "limits: {@limits.map({ "{.key} {.value}" }).join(', ')}" !! 'no limits set');
    my @adapters = (%policy<adapters> // {}).keys.sort;
    @parts.push("adapter settings for {@adapters.join(', ')}") if @adapters;
    my ($stores, $bad) = knowledge-stores(%policy);
    my @knowledge = @$stores.map({ "{.<name>} for {many-of(@(.<places>).elems, 'place')}" });
    @parts.push("knowledge: " ~ @knowledge.join(', ')) if @$stores;
    @parts.push("knowledge not read: {@$bad.join('; ')}") if @$bad;
    @parts.join('; ');
}

#| `321 doctor --json`: the adapters, the tools and the trust file as a document.
my sub doctor-as-a-document(Env $env --> Int) {
    my $cfg = try trust-of($env);
    my %trust = $! ?? %( error => $!.message ) !! %(
        path     => $cfg.path,
        exists   => $cfg.path.IO.e,
        packages => $cfg.configured.elems,
        policy   => $cfg.policy,
    );
    my @bindings;
    with $env.adapters.get('procedure') -> $p { @bindings = $p.bindings if $p ~~ ProcedureAdapter }
    my %d = doctor-document($env.adapters, @bindings, %trust);
    # What each harness can do at each control, in the one vocabulary:
    # enforces (an answer can stop the thing), advises (text reaches the
    # model and nothing more) or none.
    for @(%d<adapters> // []) -> %rec {
        my $a = $env.adapters.get(%rec<name>);
        next unless $a.defined && $a.controls.elems > 0;
        %rec<controls> = %( controls().map({ $_ => control-strength($a.controls, $_) }) );
        %rec<headlessControls> = %( controls().map({ $_ => control-strength($a.headless-controls, $_) }) );
    }
    # Whether iz4 can really be driven is asked of iz4, not inferred from
    # a file being on PATH.
    my %probe = IZ4.new.probe;
    %d<iz4> = %(
        binary   => %probe<binary>,
        drivable => %probe<drivable>,
        applied  => %probe<drivable>,
        reason   => %probe<reason>,
        tool     => %probe<tool>,
    );
    $env.stdout.say(encode-json-pretty(%d));
    $! ?? EXIT-FAILED !! 0;
}

#| An adapter as doctor shows it: whether it is here, and what it enforces.
my sub how-an-adapter-stands($a --> Hash) {
    my $det = $a.detect;
    my %enf = holds-here($a);
    my @yes = features().grep({ enforces(%enf, $_) });
    my @no  = features().grep({ !enforces(%enf, $_) });
    my %c = $a.controls;
    my @ce = controls().grep({ control-strength(%c, $_) eq STRENGTH-ENFORCES });
    my @ca = controls().grep({ control-strength(%c, $_) eq STRENGTH-ADVISES });
    my @cn = controls().grep({ control-strength(%c, $_) eq STRENGTH-NONE });
    my $what = "enforces {@yes.elems} of {features().elems} features"
             ~ ($a.controls.elems > 0 ?? ", {@ce.elems} of {controls().elems} controls" !! '')
             ~ ($a.note ne '' ?? "; {$a.note}" !! '')
             ~ (features().map({ $a.lacks($_) }).grep(* ne '').unique.map({ "; $_" }).join);
    %(
        name      => $a.name,
        available => $det.available,
        where     => where-an-adapter-is($det),
        what      => $what,
        yes       => @yes,
        no        => @no,
        ce        => @ce,
        ca        => @ca,
        cn        => @cn,
        harness   => ($a.controls.elems > 0),
    );
}

#| Where doctor says an adapter is: its version, built in, or why it is not here.
my sub where-an-adapter-is($det) {
    return "not here: {$det.reason}" unless $det.available;
    $det.version eq 'built-in' ?? 'built in' !! $det.version;
}

#| A tool a procedure is bound to, as doctor shows it.
my sub how-a-tool-stands(Str $name, $t --> Hash) {
    my ($where, $what) = 'bound', '';
    if $t ~~ DP {
        $where = $t.bound ?? $t.bin !! 'not bound';
        $what = !$t.bound ?? 'set DP_BIN to the engine\'s explicit entry point'
            !! $t.exec ~~ EngineExecutor ?? "execute enabled on {$t.exec.allowed-targets.join(', ')} (DP_EXECUTE)"
            !! 'execute not enabled here (DP_EXECUTE unset)';
    }
    %(
        name  => $name,
        where => $where,
        what  => $what,
        ops   => $t.ops.map({ "{.name} ({.capability})" }).List,
    );
}

my sub the-tools-bound-here(Env $env --> List) {
    my $p = $env.adapters.get('procedure');
    return () unless $p.defined && $p ~~ ProcedureAdapter;
    registry-names($p.tools).map({ how-a-tool-stands($_, $p.tools{$_}) }).eager.List;
}

#| iz4 as doctor shows it: whether it can really be driven is asked of
#| iz4, not inferred from a file being on PATH.
my sub how-iz4-stands(%probe --> Hash) {
    %(
        name  => 'iz4',
        where => (%probe<binary> ne '' ?? %probe<binary> !! 'not on PATH'),
        what  => what-iz4-does-here(%probe),
        ops   => (),
    );
}

#| What doctor says of iz4 here: applied where it can be driven, otherwise only reported.
my sub what-iz4-does-here(%probe --> Str) {
    if %probe<drivable> {
        my $tool = %probe<tool>.subst(/^ 'iz4/' /, '');
        return "$tool, drivable: applied to model-driven runs in a workspace that keeps an IZ4";
    }
    return "cannot be driven: {%probe<reason>}; an IZ4 here is reported, not applied" if %probe<binary> ne '';
    'an IZ4 in a workspace is reported on the receipt, not applied';
}

#| What `321 doctor` found on this machine, looked at once: a row for
#| each adapter and each tool, then trust and policy in words.  What each
#| adapter enforces, feature by feature and control by control, is
#| --verbose.
my class DoctorSaid {
    has Env $.env;
    has Global $.g;
    has Bool $.verbose;
    has @!adapters;
    has @!tools;
    has %!probe;             # what iz4 said of itself
    has $!cfg;
    has $!trust-err;
    has $!wide;              # the name column, wide enough for adapters and tools
    has $!w;

    submethod TWEAK {
        $!w = $!env.stdout;
        @!adapters = $!env.adapters.all.map({ how-an-adapter-stands($_) });
        @!tools = the-tools-bound-here($!env);
        %!probe = IZ4.new.probe;
        @!tools.push(how-iz4-stands(%!probe));
        $!cfg = try trust-of($!env);
        $!trust-err = $! ?? $!.message !! '';
        $!wide = (@!adapters.map(*<name>.chars), @!tools.map(*<name>.chars)).flat.max // 10;
    }

    method answer(--> Int) {
        return self.say-the-records if $!g.brief;
        self.say-the-screen;
    }

    method say-the-records(--> Int) {
        $!w.say(brief-line('adapter', .<name>, (.<available> ?? 'available' !! 'unavailable'), .<where>, .<what>))
            for @!adapters;
        $!w.say(brief-line('tool', .<name>, .<where>, .<what>)) for @!tools;
        $!w.say($!trust-err ne ''
            ?? brief-line('trust', '', $!trust-err)
            !! brief-line('trust', $!cfg.path.Str, $!cfg.configured.elems));
        $!trust-err ne '' ?? EXIT-FAILED !! 0;
    }

    method say-the-screen(--> Int) {
        $!w.say(header('doctor'));
        $!w.say(subtitle(VERSION, $*KERNEL.hostname.Str));
        $!w.say('');
        self.say-the-adapters;
        self.say-the-tools;
        self.say-trust-and-what-next;
    }

    method say-the-adapters {
        my $here = @!adapters.grep(*<available>).elems;
        my $how-many = "$here of {@!adapters.elems} here; a harness runs a model, the rest run without one";
        $!w.say($_) for flat row-lines('adapters:', $how-many);
        # the version column is as wide as its longest entry, so a reason never runs into what follows
        my $where-wide = (@!adapters.map(*<where>.chars).max // 0) max 22;
        for @!adapters -> %a {
            $!w.say(sprintf('  %-*s  %-*s %s', $!wide, %a<name>, $where-wide, %a<where>, %a<what>));
            self.say-what-an-adapter-enforces(%a) if $!verbose;
        }
        $!w.say('');
    }

    method say-what-an-adapter-enforces(%a) {
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'enforces:', %a<yes>.join(', ') || 'nothing'));
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'not enforced:', %a<no>.join(', '))) if %a<no>;
        return unless %a<harness>;
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'controls:', %a<ce>.join(', ') || 'nothing'));
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'advises:', %a<ca>.join(', '))) if %a<ca>;
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'cannot:', %a<cn>.join(', '))) if %a<cn>;
    }

    method say-the-tools {
        $!w.say($_) for flat row-lines('tools:', 'bound by explicit path, never found by guessing');
        my $path-wide = @!tools.map(*<where>.chars).max // 10;
        for @!tools -> %t {
            $!w.say(sprintf('  %-*s  %-*s   %s', $!wide, %t<name>, $path-wide, %t<where>, %t<what>).trim-trailing);
            $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'operations:', %t<ops>.join(', ')))
                if $!verbose && %t<ops>;
        }
        $!w.say('');
    }

    method say-trust-and-what-next(--> Int) {
        if $!trust-err ne '' {
            $!w.say($_) for flat row-lines('trust:', $!trust-err);
            $!w.say('');
            $!w.say(next-text('mend the trust file, then look again', '321 doctor'));
            return EXIT-FAILED;
        }
        $!w.say($_) for flat row-lines('trust:', $!cfg.path.IO.e
            ?? "{$!cfg.path}, {many-of($!cfg.configured.elems, 'agent')} configured"
            !! "no file at {$!cfg.path}; only --package-dir packages can run");
        $!w.say($_) for flat row-lines('policy:', policy-text($!cfg.policy // {}));
        $!w.say('');
        $!w.say($!cfg.configured.elems
            ?? next-text('see who you can ask', '321 agents')
            !! next-text('configure an agent', '321 help trust'));
        my $then-verbose = next-text('what each adapter enforces, feature by feature', '321 doctor --verbose');
        $!w.say($then-verbose.subst(/^ 'next:'/, 'then:')) unless $!verbose;
        my @harness-here = @!adapters.grep({ .<harness> && .<available> });
        if @harness-here && %!probe<drivable> && $!cfg.configured.elems {
            my $harnesses = @harness-here.map(*<name>).join(', ');
            my $agents    = many-of($!cfg.configured.elems, 'agent');
            $!w.say('');
            $!w.say(all-well('here', "$harnesses to run a model, iz4 to hold it to an IZ4, and $agents to ask."));
        }
        0;
    }
}

sub cmd-doctor(Env $env, Global $g, @args --> Int) {
    my $json = is-in('--json', @args);
    my $verbose = is-in('--verbose', @args);
    for @args.grep({ $_ ne '--json' | '--verbose' }) -> $a {
        return usage-error($env, 'doctor', "it takes --verbose, --json and --brief, not '$a'");
    }
    return doctor-as-a-document($env) if $json;
    DoctorSaid.new(:$env, :$g, :$verbose).answer;
}

# -------------------------------------------------- harnesses, controllers

#| The harness adapters: the ones that say they have controls at all.
sub harness-adapters(Env $env --> List) {
    $env.adapters.all.grep({ .controls.elems > 0 }).List;
}

#| The harnesses here that a controller is not wired into, so a status can
#| say the gap rather than leave it out: a harness 321 runs but cannot
#| hook (Codex, and those driven through ACP).  Each with why.
sub unwired-harnesses(Env $env --> List) {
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
sub hook-self(--> Str) { %*ENV<DO_321_HOOK_SELF> // '321' }

sub parse-harness-options(Env $env, Global $g, @args, Str $what --> List) {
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

#| A harness as `321 harness detect` shows it: whether it is here, whether
#| this project is wired into it, and what it can do at each control.
my sub harness-as-detected($a, Str $workspace --> Hash) {
    my $det = $a.detect;
    my %c = $a.controls;
    my $path = $a.wiring-path;
    %(
        harness    => $a.name,
        detected   => $det.available,
        version    => $det.version,
        reason     => $det.reason,
        wiring     => $path,
        configured => ($path ne '' && $workspace.IO.add($path).e),
        controls   => %( controls().map({ $_ => control-strength(%c, $_) }) ),
        headless   => %( controls().map({ $_ => control-strength($a.headless-controls, $_) }) ),
    );
}

#| One row for a harness; the controls it offers a controller are --verbose.
my sub say-a-detected-harness($w, $wide, %r, $verbose) {
    my $wiring = %r<wiring> eq '' ?? '' !! %r<configured> ?? "wired at {%r<wiring>}" !! "{%r<wiring>} (none yet)";
    my $detected = %r<detected> ?? "detected {%r<version>}" !! 'not detected';
    $w.say(sprintf('  %-*s  %-22s %s', $wide, %r<harness>, $detected, $wiring).trim-trailing);
    $w.say(sprintf('  %-*s  %s', $wide, '', %r<reason>)) if !%r<detected> && %r<reason> ne '';
    return unless $verbose;
    my @yes = controls().grep({ %r<controls>{$_} eq STRENGTH-ENFORCES });
    my @adv = controls().grep({ %r<controls>{$_} eq STRENGTH-ADVISES });
    my @no  = controls().grep({ %r<controls>{$_} eq STRENGTH-NONE });
    $w.say(sprintf('  %-*s    %-10s %s', $wide, '', 'enforces:', @yes.join(', ') || 'nothing'));
    $w.say(sprintf('  %-*s    %-10s %s', $wide, '', 'advises:', @adv.join(', '))) if @adv;
    $w.say(sprintf('  %-*s    %-10s %s', $wide, '', 'cannot:', @no.join(', '))) if @no;
}

my sub say-harness-detect(Env $env, Str $workspace, @records, $verbose --> Int) {
    my $w = $env.stdout;
    $w.say(header('harness detect', $workspace.IO.absolute.Str));
    $w.say('');
    # one row per harness: whether it is here, and whether this project
    # is wired into it; the controls it offers are --verbose
    my $wide = @records.map({ .<harness>.chars }).max // 10;
    say-a-detected-harness($w, $wide, $_, $verbose) for @records;
    $w.say('  no harness with controls is known to this 321') unless @records;
    $w.say('');
    my @here = @records.grep(*<detected>);
    $w.say(@here
        ?? next-text('see what the IZ4 here is held by, harness by harness', '321 iz4 status')
        !! next-text('install a harness 321 knows, then look again', '321 harness detect'));
    my $then-verbose = next-text('the controls each harness offers a controller', '321 harness detect --verbose');
    $w.say($then-verbose.subst(/^ 'next:'/, 'then:')) unless $verbose;
    0;
}

sub cmd-harness(Env $env, Global $g, @args --> Int) {
    return cmd-mission($env, $g, ['harnesses', |@args[1 .. *]]) if @args && @args[0] eq 'can';
    return cmd-harness-versions($env, $g, @args) if @args && @args[0] eq 'check' | 'pin' | 'rollback';
    return cmd-harness-recommend($env, $g, @args[1 .. *]) if @args && @args[0] eq 'recommend';
    return cmd-harness-notes($env, $g, @args[1 .. *]) if @args && @args[0] eq 'notes';
    return usage-error($env, 'harness detect', @args
        ?? "there is no 'harness {@args[0]}'"
        !! 'say what to do: detect, can, notes, recommend, check, pin or rollback'
    ) if !@args || @args[0] ne 'detect';
    my ($workspace, $, $json, $, $verbose) = try parse-harness-options($env, $g, @args[1 .. *], 'harness detect');
    if $! { return usage-error($env, 'harness detect', $!.message) }
    my @records = harness-adapters($env).map({ harness-as-detected($_, $workspace) });
    if $json {
        $env.stdout.say(encode-json-pretty(%(
            schema    => 'harness-detect.v1',
            workspace => $workspace.IO.absolute,
            harnesses => @records,
        )));
        return 0;
    }
    my $w = $env.stdout;
    if $g.brief {
        $w.say(brief-line(
            .<harness>,
            (.<detected> ?? 'detected' !! 'not detected'),
            .<version>,
            .<wiring>,
            (.<configured> ?? 'wired' !! 'not wired'),
        )) for @records;
        return 0;
    }
    say-harness-detect($env, $workspace, @records, $verbose);
}


# ------------------------------------------------- models and the choice

#| A harness that runs a model, and the models it reaches, as `321 models` shows them.
my sub models-a-harness-reaches($a, @models --> Hash) {
    my %m = $a.manifest;
    my $d = $a.detect;
    my @reach = models-for(@models, @(%m<providers> // [])).grep({ .access eq %m<access> });
    %(
        harness       => $a.name,
        available     => $d.available,
        version       => $d.version,
        reason        => $d.reason,
        access        => %m<access>,
        efforts       => [ |@(%m<efforts> // []) ],
        reportsUsd    => so %m<reports><usd>,
        reportsTokens => so %m<reports><tokens>,
        spendCap      => so %m<spend-cap>,
        models        => [ @reach.map({ a-model-as-listed($_) }) ],
    );
}

#| One model a harness reaches, as `321 models` lists it.
my sub a-model-as-listed($m --> Hash) {
    %(
        provider      => $m.provider,
        id            => $m.id,
        name          => $m.label,
        tier          => $m.tier,
        contextTokens => $m.context-tokens,
        efforts       => [ |$m.efforts ],
        priceIn       => $m.price-in,
        priceOut      => $m.price-out,
        priceAsOf     => $m.price-as-of,
        source        => $m.source,
    );
}

my sub lines-on-a-harness-and-its-models(%r --> List) {
    my @l;
    my $version  = %r<version> ne '' ?? " {bare-version(%r<version>)}" !! '';
    my $not-here = %r<available> ?? '' !! "   not here: {%r<reason>}";
    @l.push: "  {harness-label(%r<harness>)}" ~ $version ~ $not-here;
    for @(%r<models> // []) -> %m {
        my $price = %m<priceIn>.defined
            ?? sprintf('$%.2f in, $%.2f out per million tokens', %m<priceIn>, %m<priceOut>)
            !! 'price not recorded';
        @l.push: sprintf('    %-9s %-7s %s', %m<name>, %m<tier>, $price);
    }
    @l.push: '    reports: '
        ~ (%r<reportsUsd> ?? 'what a run cost' !! 'tokens, and no cost: a run there is priced as unknown');
    @l.push: '';
    @l.List;
}

my sub say-models(Env $env, @rows, @skipped --> Int) {
    my @l = header('models', 'what a harness here can be asked for'), '';
    @l.append: lines-on-a-harness-and-its-models($_) for @rows;
    @l.push: '  no harness that runs a model is known to this 321', '' unless @rows;
    @l.append: row-lines('prices:',
        'list rates, for estimates only. What a run cost is on its receipt, as its harness reported it.');
    @l.append: row-lines('left out:', $_) for @skipped;
    @l.push: '';
    my $first = (try trust-of($env).aliases.keys.sort.head) // 'helper';
    @l.push: next-text('see what an agent would run a request on', "321 choose $first <request...>");
    learn-say($env, @l);
    0;
}

#| `321 models`: what a harness here can be asked for.  The harness is
#| the one that signs in and pays; 321 names a model to it and holds no
#| key.  A price is the provider's list rate on the day stated.
sub cmd-models(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    return usage-error($env, 'models', "there is no 'models {@a[0]}'") if @a;
    my $home = home-of($env);
    my ($models, $skipped) = catalogue($home);
    my @rows = $env.adapters.all
        .grep({ @(.manifest<providers> // []) })
        .map({ models-a-harness-reaches($_, @$models) });
    my $w = $env.stdout;
    if $json {
        $w.say(encode-json-pretty(%(
            schema    => 'models.v1',
            harnesses => [ |@rows ],
            skipped   => [ |@$skipped ],
        )));
        return 0;
    }
    return say-the-models-briefly($w, @rows) if $g.brief;
    say-models($env, @rows, @$skipped);
}

#| The models for a pipe: a line for each harness, then one for each model it reaches.
my sub say-the-models-briefly($w, @rows --> Int) {
    for @rows -> %r {
        $w.say(brief-line('harness', %r<harness>, (%r<available> ?? 'ready' !! 'not here'), %r<version>, %r<reason>));
        $w.say(brief-line('model', %r<harness>, .<name>, .<tier>, (.<priceIn> // '?'), (.<priceOut> // '?'), .<id>))
            for @(%r<models> // []);
    }
    return 0;
}

my sub say-the-notes-of-every-harness(Env $env, @l, @known, @notes --> Int) {
    for @known -> $h {
        my @n = @notes.grep({ .<harness> eq $h });
        @l.append: row-lines(harness-label($h) ~ ':', notes-in-a-line(@n));
    }
    @l.push: '';
    @l.append: row-lines('from:', 'harness documentation, the real harness asked made-up questions, and the benchmark. '
        ~ 'Never from a run of anyone\'s work.');
    @l.push: '';
    my $first-noted = @known.first({ my $h = $_; @notes.first({ .<harness> eq $h }) }) // 'claude_code';
    @l.push: next-text('read one harness\'s notes', "321 harness notes $first-noted");
    learn-say($env, @l);
    0;
}

#| One harness's notes in a line: how many, and how many of each kind.
my sub notes-in-a-line(@n --> Str) {
    return 'none yet' unless @n;
    my @kinds = NOTE-KINDS.map(-> $k { my $c = @n.grep({ .<kind> eq $k }).elems; $c ?? "$c $k" !! Empty });
    many-of(@n.elems, 'note') ~ ': ' ~ @kinds.join(', ');
}

my sub say-nothing-is-noted(Env $env, @l, Str $name --> Int) {
    @l.push: "nothing is noted about {harness-label($name)} in this release", '';
    @l.push: next-text('see what it can enforce', '321 harness can');
    learn-say($env, @l);
    0;
}

my sub say-the-notes-of-one-harness(Env $env, @l, @notes --> Int) {
    for @notes -> %n {
        @l.append: row-lines(%n<kind> ~ ':', %n<text>);
        @l.append: row-lines('', 'from ' ~ note-source-words(%n));
        @l.append: row-lines('', 'so ' ~ %n<acted>) if (%n<acted> // '') ne '';
        @l.push: '';
    }
    @l.push: next-text('see what it can enforce', '321 harness can');
    learn-say($env, @l);
    0;
}

#| `321 harness notes [NAME]`: what this release knows about driving
#| each harness, each note with where it came from.  Read from the
#| program itself: nothing is fetched and nothing is sent.
sub cmd-harness-notes(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    @a = @a.grep({ $_ ne '--json' });
    my $name = @a[0] // '';
    my @known = $env.adapters.all.grep({ !$env.adapters.hidden{.name} }).map(*.name);
    return usage-error($env, 'harness notes', "there is no harness '$name' ({@known.join(', ')})")
        if $name ne '' && $name ∉ @known;
    my @notes = harness-notes($name);
    if $json {
        $env.stdout.say(encode-json-pretty(%(
            schema  => SCHEMA-HARNESS-NOTES,
            release => VERSION,
            notes   => @notes,
        )));
        return 0;
    }
    if $g.brief {
        $env.stdout.say(brief-line(
            .<harness>, .<id>, .<kind>, .<source><kind>, (.<seen> // {})<version> // '', .<text>,
        )) for @notes;
        return 0;
    }
    my $title = 'harness notes' ~ ($name ne '' ?? " $name" !! '');
    my @l = header($title, many-of(@notes.elems, 'note') ~ " in 321 {VERSION}"), '';
    return say-the-notes-of-every-harness($env, @l, @known, @notes) if $name eq '';
    return say-nothing-is-noted($env, @l, $name) unless @notes;
    say-the-notes-of-one-harness($env, @l, @notes);
}

my sub say-the-recommendation(Env $env, Str $name, %r, @refused --> Int) {
    my @l = header("harness recommend $name", 'advice from your own judged runs; nothing is chosen for you'), '';
    if %r<pick> eq '' {
        @l.push: "{glyph('no')} no harness here may have this work";
        @l.push: "  $_" for @refused;
        @l.push: '', next-text('see what each harness can hold', '321 harness can');
        learn-say($env, @l);
        return EXIT-FAILED;
    }
    @l.append: row-lines('run it on:', harness-label(%r<pick>));
    @l.append: row-lines('why:', %r<why>);
    @l.push: '';
    for @(%r<harnesses> // []) -> %e {
        my $said = how-its-runs-were-judged(%e);
        my $cost = %e<pricedRuns> ?? 'about ' ~ usd-words(%e<medianUsd>) ~ ' a run'
                !! %e<runs>       ?? 'cost not reported'
                !!                   '';
        @l.append: row-lines(harness-label(%e<harness>) ~ ':', $said ~ ($cost ne '' ?? "; $cost" !! ''));
    }
    @l.append: row-lines('may not:', $_) for @refused;
    @l.push: '';
    @l.push: next-text('run it there', "321 --harness {%r<pick>} $name <request...>");
    @l.push: 'then:  say what came of a run, so the next advice has more to go on: '
        ~ '321 outcome <run> accepted|rejected|corrected';
    learn-say($env, @l);
    0;
}

#| What this agent's runs on one harness came to, in words: how many were judged, and how.
my sub how-its-runs-were-judged(%e) {
    return 'no runs of this agent' if %e<judged> == 0 && %e<runs> == 0;
    return many-of(%e<runs>, 'run') ~ ', none judged' if %e<judged> == 0;
    "%e<accepted> of %e<judged> judged accepted"
        ~ (%e<corrected> ?? ", %e<corrected> corrected" !! '')
        ~ (%e<rejected> ?? ", %e<rejected> rejected" !! '')
        ~ (%e<runs> > %e<judged> ?? "; {%e<runs> - %e<judged>} not judged" !! '');
}

#| `321 harness recommend AGENT [request...]`: which harness this
#| machine's own judged runs of the agent point to, among those that may
#| have the work.  Advice: nothing is run, recorded, sent or routed.
sub cmd-harness-recommend(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    @a = @a.grep({ $_ ne '--json' });
    return usage-error($env, 'harness recommend', 'name an agent: 321 harness recommend b1ll') if @a < 1;
    my $name = @a[0];
    my $request = @a[1 .. *].join(' ').trim || 'work';
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my ($agent, $err) = load-agent-named($cfg, $g, $name);
    with $err { $env.stderr.say("321: $err"); return EXIT-USAGE }
    my ($workspace, $kind) = resolve-workspace($g.workspace);
    ($workspace, $kind) = ('', 'none') unless touches-workspace($agent.manifest);
    my $home = home-of($env);
    my %wp = (try build-package($cfg, $agent, $g, $request, $workspace, $kind, :$home, :!learn)) // %();
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my @reqs = requirements($agent.manifest, %wp, @(%wp<capabilities><granted> // []));
    # what may have the work is settled first, by the grants and by policy
    my ($ok, $rejections) = $env.adapters.qualifying(@reqs, package-policy($cfg.policy<adapters> // {}, %wp));
    my @may = @$ok.grep({ .detect.available }).map(*.name);
    my @work = read-work($home, :days(90)).grep({ .agent eq $agent.id });
    my %r = recommend-harness(@may, @work);
    my @refused = @$rejections.map(*.Str);
    if $json {
        $env.stdout.say(encode-json-pretty(%( |%r, agent => $agent.id, refused => @refused )));
        return %r<pick> eq '' ?? EXIT-FAILED !! 0;
    }
    if $g.brief {
        $env.stdout.say(brief-line(%r<pick>, %r<basis>, %r<why>));
        return %r<pick> eq '' ?? EXIT-FAILED !! 0;
    }
    say-the-recommendation($env, $name, %r, @refused);
}

my sub say-nothing-here-can-run-it(Env $env, Bool $json, Str $name, Str $request, $agent, $rejections --> Int) {
    my $w = $env.stdout;
    if $json {
        $w.say(encode-json-pretty(%(
            schema   => 'choice.v1',
            agent    => $agent.id,
            plan     => Any,
            rejected => [ @$rejections.map(*.Str) ],
        )));
        return EXIT-FAILED;
    }
    my @l = header("choose $name", $request.subst(/\s+/, ' ', :g)), '';
    @l.push: "{glyph('no')} nothing here can run this as asked";
    @l.push: "  $_" for @$rejections.map(*.Str);
    @l.push: '';
    @l.push: next-text('see what each harness here can be asked for', '321 models');
    learn-say($env, @l);
    EXIT-FAILED;
}

#| What earlier runs on this plan cost, where any reported a cost.
my sub row-on-earlier-runs($evidence --> List) {
    return () without $evidence;
    my %e = %$evidence;
    return () unless %e<usdRuns> > 0;
    my $earlier = sprintf('about %s and %s a run, over %s that reported a cost',
        usd-words(%e<medianUsd>),
        duration-words(%e<medianSeconds>),
        many-of(%e<usdRuns>, 'comparable run'));
    row-lines('earlier:', $earlier).List;
}

my sub say-the-choice(Env $env, Global $g, Str $name, Str $request, $agent, %p --> Int) {
    my @l = header("choose $name", $request.subst(/\s+/, ' ', :g)), subtitle('nothing was run', $agent.id), '';
    @l.append: row-lines('would run on:', plan-words(%p) ~ profile-note(%p));
    my $version = (%p<harnessVersion> // '') ne '' ?? " {bare-version(%p<harnessVersion>)}" !! '';
    @l.append: row-lines('harness:', harness-label(%p<harness>) ~ $version);
    @l.append: row-lines('why:', $_) for @(%p<reasons> // []);
    @l.append: row-lines('set by you:', @(%p<overrides> // []).join(', ')) if @(%p<overrides> // []);
    @l.append: row-on-earlier-runs(%p<evidence>);
    @l.append: row-lines('if harder:', how-the-plan-climbs(%p));
    @l.append: row-lines('not used:', "{harness-label(.<harness>)}: {.<why>}") for @(%p<considered> // []);
    @l.push: '';
    @l.push: next-text('run it', ('321', |$g.asked.argv, $name, $request).join(' '));
    @l.push: 'then:  set it yourself with --profile, --model or --effort before the agent name' unless $g.asked.any;
    learn-say($env, @l);
    0;
}

#| What a run on this plan does when the work proves harder: climbs a step, or stays where it was put.
my sub how-the-plan-climbs(%p --> Str) {
    my @ladder = @(%p<ladder> // []);
    my $max = %p<maxEscalations> // 0;
    return 'it does not climb: the choice was made by hand' unless @ladder && $max > 0;
    my $when = @(%p<escalateOn> // []).first('unmet_conditions')
        ?? 'the harness fails or a done condition is unmet'
        !! 'the harness fails';
    my $how-far = $max == 1 ?? 'then it stops' !! "$max steps at most";
    "one step up to {@ladder[0]<profile>}, when $when; $how-far, and never past the budget";
}

#| `321 choose AGENT <request...>`: the plan a run would be pinned to,
#| and why.  Nothing is run and nothing is recorded.
sub cmd-choose(Env $env, Global $g, @args --> Int) {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    @a = @a.grep({ $_ ne '--json' });
    return usage-error($env, 'choose', 'name an agent and say the request: 321 choose b1ll fix the failing test')
        if @a < 2;
    my $name = @a[0];
    my $request = @a[1 .. *].join(' ').trim;
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my ($agent, $err) = load-agent-named($cfg, $g, $name);
    with $err { $env.stderr.say("321: $err"); return EXIT-USAGE }
    my ($workspace, $kind) = resolve-workspace($g.workspace);
    ($workspace, $kind) = ('', 'none') unless touches-workspace($agent.manifest);
    my $home = home-of($env);
    my %wp = (try build-package($cfg, $agent, $g, $request, $workspace, $kind, :$home, :!learn)) // %();
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my $want = try want-for($home, $agent, %wp, $g.asked);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my @reqs = requirements($agent.manifest, %wp, @(%wp<capabilities><granted> // []));
    my $policy = package-policy($cfg.policy<adapters> // {}, %wp);
    my ($chosen, $plan, $rejections) = pin-plan($env.adapters, @reqs, $policy, $g.adapter, $want, models-here($home));
    my $w = $env.stdout;
    return say-nothing-here-can-run-it($env, $json, $name, $request, $agent, $rejections) without $chosen;
    if $json {
        $w.say(encode-json-pretty(%(
            schema => 'choice.v1',
            agent  => $agent.id,
            plan   => parse-json(to-wire('ExecutionPlan', load('ExecutionPlan', $plan))),
        )));
        return 0;
    }
    say-the-choice($env, $g, $name, $request, $agent, %$plan);
}

my sub duration-words($seconds --> Str) {
    my $s = ($seconds // 0).Int;
    return sprintf('%dh %02dm', $s div 3600, ($s mod 3600) div 60) if $s >= 3600;
    return sprintf('%dm %02ds', $s div 60, $s mod 60) if $s >= 60;
    "{$s}s";
}


#| `321 harness check | pin | rollback`, asked once: the harnesses that
#| have a version to speak of, and a method for each thing asked.
my class HarnessVersions {
    has Env $.env;
    has Global $.g;
    has Str $.sub;               # check, pin or rollback
    has @.a;                     # the words after it
    has Bool $.json;
    has $!home;
    has $!w;
    has @!adapters;
    has %!now;                   # what stands promoted once pin or rollback has run

    submethod TWEAK {
        $!home = home-of($!env);
        $!w = $!env.stdout;
        @!adapters = $!env.adapters.all.grep({ .executable ne '' || @(.manifest<providers> // []) });
    }

    method named(Str $n) { @!adapters.first({ .name eq $n || harness-label(.name).lc eq $n.lc }) }

    method answer(--> Int) { $!sub eq 'check' ?? self.check !! self.promote-or-go-back }

    method check(--> Int) {
        return usage-error($!env, 'harness check', "there is no harness '{@!a[0]}' here")
            if @!a && !self.named(@!a[0]).defined;
        my @rows = (@!a ?? (self.named(@!a[0]),) !! @!adapters).map(-> $ad { self.how-it-fits($ad) });
        if $!json {
            $!w.say(encode-json-pretty(%( schema => 'harness-check.v1', harnesses => [ |@rows ] )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line('harness', .<harness>, .<verdict>, .<installed>, .<promoted>, @(.<changed>).join(',')))
                for @rows;
            return 0;
        }
        self.say-the-check(@rows);
    }

    #| An installed harness against what its adapter depends on, and
    #| against the version promoted here.
    method how-it-fits($ad --> Hash) {
        my %c = contract-check($ad);
        my %k = known-good($!home, $ad.name);
        %c<promoted> = (%k<version> // '').Str;
        %c<previous> = ((%k<previous> // {})<version> // '').Str;
        %c<held> = (%k<binary> // '') ne '' && (%k<binary> // '').IO.f;
        # only what its help has stopped naming since the promotion is news
        my %known = @(%k<undocumented> // []).map({ $_ => True });
        %c<changed> = [ @(%c<undocumented> // []).grep({ %c<promoted> eq '' || !%known{$_} }) ];
        %c<verdict> = self!verdict-on(%c);
        %c;
    }

    #| The check's one word on a harness: not ready, look, or how it fits.
    method !verdict-on(%c --> Str) {
        return 'not ready' unless %c<available>;
        return 'look' if @(%c<changed> // []);
        return 'fits, not promoted' if %c<promoted> eq '';
        %c<promoted> eq %c<installed> ?? 'fits, promoted' !! 'fits, newer than promoted';
    }

    method say-the-check(@rows --> Int) {
        my @l = header('harness check', 'the harnesses here against what 321 asks of them'), '';
        @l.append: self!lines-on-one-harness($_) for @rows;
        my $new = @rows.first({ .<verdict> eq 'fits, not promoted' | 'fits, newer than promoted' | 'look' });
        @l.push: $new.defined
            ?? next-text('after a run on it that you accepted, promote it', "321 harness pin {$new<harness>}")
            !! next-text('see what each can be asked for', '321 models');
        learn-say($!env, @l);
        0;
    }

    #| What the check says of one harness: its verdict, the flags its help
    #| names, what it stopped naming, and what stands promoted.
    method !lines-on-one-harness(%r --> List) {
        my @flags   = @(%r<flags> // []);
        my @changed = @(%r<changed> // []);
        my $mark = %r<verdict>.starts-with('fits') ?? glyph('yes')
                !! %r<verdict> eq 'look'           ?? glyph('unknown')
                !!                                    glyph('no');
        my $help = @flags
            ?? "{@flags.grep(*<documented>).elems} of {@flags.elems} flags 321 passes are in its help"
            !! 'its help could not be read';
        my @l;
        my $not-here = %r<available> ?? '' !! "   {%r<reason>}";
        @l.push: "  $mark {harness-label(%r<harness>)} {%r<installed>}".trim-trailing ~ $not-here;
        @l.push: '      ' ~ $help if %r<available> || @flags;
        @l.push: "      not in its help: {@changed.join(', ')} (a run may still take it; try one before promoting)"
            if @changed;
        @l.push: '      promoted: ' ~ self!what-stands-promoted(%r);
        @l.push: "      kept on disk: {%r<beside>.keys.sort.join(', ')}" if %r<beside>.elems > 1;
        @l.push: '';
        @l.List;
    }

    #| The version promoted for a harness, whether 321 holds it, and the one before.
    method !what-stands-promoted(%r --> Str) {
        return 'none yet' if %r<promoted> eq '';
        my $which = %r<held> ?? ', and 321 runs that one'
                 !! %r<promoted> eq %r<installed> ?? '' !! ', which is not what is installed now';
        my $before = %r<previous> ne '' ?? "; before it {%r<previous>}" !! '';
        %r<promoted> ~ $which ~ $before;
    }

    method promote-or-go-back(--> Int) {
        return usage-error($!env, "harness $!sub", 'name the harness: 321 harness ' ~ $!sub ~ ' claude_code')
            unless @!a;
        my $ad = self.named(@!a[0]);
        return usage-error($!env, "harness $!sub", "there is no harness '{@!a[0]}' here") without $ad;
        my $refused = $!sub eq 'pin' ?? self.promote-one($ad) !! self.go-back-one($ad);
        return $refused if $refused.defined;
        self.say-what-stands-promoted($ad);
    }

    #| The exit code where it could not be done; nothing where it was.
    method promote-one($ad) {
        my %c = contract-check($ad);
        my $version = (@!a[1] // %c<installed>).Str;
        if $version eq '' {
            $!env.stderr.say("321: {$ad.name} is not here, so there is no version to promote");
            return EXIT-FAILED;
        }
        my $binary = (%c<beside>{$version} // '').Str;
        if @!a[1].defined && $version ne %c<installed> && $binary eq '' {
            my $kept = %c<beside> ?? ", kept: {%c<beside>.keys.sort.join(', ')}" !! '';
            $!env.stderr.say("321: {$ad.name} $version is not on this machine; installed is {%c<installed>}" ~ $kept);
            return EXIT-FAILED;
        }
        %!now = promote($!home, $ad.name, $version, $binary, undocumented => @(%c<undocumented> // []));
        Int;
    }

    method go-back-one($ad) {
        %!now = (try roll-back($!home, $ad.name)) // %();
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
        Int;
    }

    method say-what-stands-promoted($ad --> Int) {
        my $held = (%!now<binary> // '') ne '' && %!now<binary>.IO.f;
        my $before = ((%!now<previous> // {})<version> // '');
        if $!json {
            $!w.say(encode-json-pretty(%(
                schema  => 'harness-pin.v1',
                harness => $ad.name,
                |%!now,
                held    => $held,
            )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line('promoted', $ad.name, %!now<version>, ($held ?? 'held' !! 'recorded'), $before));
            return 0;
        }
        my @l = header("harness $!sub", "{harness-label($ad.name)} {%!now<version>}"), '';
        @l.append: row-lines('promoted:', %!now<version> ~ ($!sub eq 'rollback' ?? ', the one promoted before' !! ''));
        @l.append: row-lines('runs on:', $held
            ?? "that version, from {%!now<binary>}, whatever the command on PATH moves to"
            !! "whatever version is installed: this harness keeps one version at a time, "
                ~ "so 321 records {%!now<version>} and cannot hold it. To have it, install that version");
        @l.append: row-lines('before it:', (%!now<previous> // {})<version>) if $before ne '';
        @l.push: '';
        @l.push: $before ne '' && $!sub eq 'pin'
            ?? next-text('go back to the one before, if this one disappoints', "321 harness rollback {$ad.name}")
            !! next-text('see it against what 321 asks of it', '321 harness check');
        learn-say($!env, @l);
        0;
    }
}

#| `321 harness check | pin | rollback`: which version of a harness is
#| trusted here.  check reads the installed harness against what its
#| adapter depends on, and calls no model.
sub cmd-harness-versions(Env $env, Global $g, @args --> Int) {
    my $sub = @args[0];
    my @a = @args[1 .. *].grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    HarnessVersions.new(:$env, :$g, :$sub, :@a, :$json).answer;
}

#| The harnesses a controller command acts on: the one named; with none
#| named, the ones that are here; and if none is here, every harness 321
#| knows, so that each is still reported on.
my sub harnesses-to-act-on(Env $env, Str $harness --> List) {
    my @adapters = harness-adapters($env);
    return @adapters.grep(*.name eq $harness).List if $harness ne '';
    my @here = @adapters.grep({ .detect.available });
    (@here || @adapters).List;
}

#| Wire the controller into each harness, take it out, or look: a status for each.
my sub wire-or-look(Str $sub, @adapters, $controller, IO::Path $ws, %found, Bool $advisory --> List) {
    my @statuses = do given $sub {
        when 'install' {
            %found ?? @adapters.map({ install-enforcement($_, $controller, $ws, hook-self(), :$advisory) })
                   !! @adapters.map({ enforcement-status($_, $controller, $ws) })
        }
        when 'remove'  { @adapters.map({ remove-enforcement($_, $controller, $ws) }) }
        default        { @adapters.map({ enforcement-status($_, $controller, $ws) }) }
    };
    @statuses.List;
}

#| What a controller command found, a status for each harness, said as a
#| document, as records, or on the screen: one verdict per harness.  The
#| detail, control by control, is --verbose; what the levels mean is 321
#| help enforcement.
my class EnforcementSaid {
    has Env $.env;
    has Global $.g;
    has Str $.name;              # the controller's name
    has Str $.sub;               # install, status or remove
    has IO::Path $.ws;
    has %.found;                 # what the controller found governing here
    has @.statuses;
    has Bool $.verbose;
    has Bool $.json;
    has $!wide;                  # the harness column
    has $!w;

    submethod TWEAK {
        $!w = $!env.stdout;
        $!wide = @!statuses.map({ .<harness>.chars }).max // 10;
    }

    method answer(--> Int) {
        if $!json       { self.say-the-document }
        elsif $!g.brief { self.say-the-records }
        else            { self.say-the-screen }
        @!statuses.grep({ (.<action> // '') eq 'failed' }) ?? EXIT-FAILED !! 0;
    }

    method say-the-document {
        $!env.stdout.say(encode-json-pretty(%(
            schema     => 'enforcement-report.v1',
            workspace  => $!ws.absolute,
            controller => $!name,
            harnesses  => [ |@!statuses ],
            unwired    => [ |(%!found ?? unwired-harnesses($!env) !! ()) ],
        )));
    }

    method say-the-records {
        $!env.stdout.say(brief-line(.<harness>, (.<action> // $!sub), (.<headline> // '').lc, verdict($_)))
            for @!statuses;
        $!env.stdout.say(brief-line(.<harness>, 'unwired', '', .<why>))
            for (%!found ?? unwired-harnesses($!env) !! ());
    }

    method say-the-screen {
        # One verdict per harness.  The detail, control by control, is
        # --verbose; what the levels mean is 321 help enforcement.
        $!w.say(header("$!name $!sub", $!ws.absolute.Str));
        $!w.say('');
        self.say-a-harness($_) for @!statuses;
        # what is not wired is said, not left out
        $!w.say(sprintf('  %-2s%-*s  %s', '', $!wide, .<harness>, .<why>))
            for (%!found ?? unwired-harnesses($!env) !! ());
        $!w.say('');
        self.say-the-next-step;
    }

    #| A row is marked ? when calls could not reach the controller: the
    #| one thing on this screen a person acts on.
    method unreached(%s --> Bool) { ((%s<exercised> // %())<unansweredSince> // 0) > 0 }

    method say-a-harness(%s) {
        my $mark = self.unreached(%s) ?? '?' !! '';
        $!w.say(sprintf('  %-2s%-*s  %s%s', $mark, $!wide, %s<harness>, self!what-was-done(%s), verdict(%s)));
        self!say-what-was-adopted(%s) if (%s<action> // '') eq 'adopted';
        $!w.say(sprintf('  %-2s%-*s  ! %s', '', $!wide, '', %s<error>)) if (%s<error> // '') ne '';
        if $!verbose { $!w.say(''); $!w.say($_) for status-lines(%s) }
    }

    #| What was done to a harness's wiring, and where, ahead of its verdict;
    #| nothing where only its status was asked or the controller does not apply.
    method !what-was-done(%s --> Str) {
        return '' if $!sub eq 'status' || !%s<applies>;
        return %s<action> ~ '; ' if %s<action> eq 'unchanged' | 'removed' | 'failed';
        %s<action> ~ (%s<wiring> ne '' ?? " ({%s<wiring>})" !! '') ~ '; ';
    }

    method !say-what-was-adopted(%s) {
        my $controls = @(%s<adopted> // []).map({ control-label($_) }).join(', ');
        $!w.say(sprintf('  %-2s%-*s  adopted the wiring an earlier %s wrote (%s): its commands are replaced by 321\'s',
            '', $!wide, '', $!name, $controls));
    }

    method say-the-next-step {
        my @live = @!statuses.grep({ .<applies> });
        my @weak = @live.grep({ !.<available> || .<headline> ne 'GUARDED' });
        my @legacy = @live.grep({ @(.<legacy> // []).elems });
        return $!w.say(next-text('an IZ4 here would say what the software is for; iz4 init starts one', 'iz4 init'))
            if !@live;
        return $!w.say(next-text(
            "{$!name} cannot be driven here; make it so, then install again",
            "321 $!name install",
        )) if @live.grep({ !.<available> });
        return $!w.say(next-text("adopt the wiring an earlier {$!name} wrote, so 321 drives it", "321 $!name install"))
            if @legacy;
        return $!w.say(next-text(
            "some checks could not reach {$!name}; doctor says whether it can be driven here",
            '321 doctor',
        )) if @live.grep({ self.unreached($_) });
        return $!w.say(next-text('wire it as strongly as the harness allows', "321 $!name install"))
            if @weak && $!sub ne 'remove';
        return $!w.say(next-text('wire it again when wanted', "321 $!name install")) if $!sub eq 'remove';
        self.say-it-is-wired(@live);
    }

    method say-it-is-wired(@live) {
        # when it last checked work, from the hooks' own records; nothing
        # is claimed where there are none (timestamps sort as text)
        my @when = @live.map({ (.<exercised> // %())<lastAnswered> // '' }).grep(* ne '').sort;
        my $when = @when ?? @when.tail.Str !! '';
        $!w.say(all-well('wired', "{$!name.uc} is guarded in {@live.map(*<harness>).join(', ')}"
            ~ ($when ne '' ?? ", and it last checked work {ago-words($when)}" !! '') ~ '.'));
    }
}

#| install | status | remove for one controller, in one harness or every
#| harness detected here.
sub cmd-controller(Env $env, Global $g, Str $name, @args --> Int) {
    return usage-error($env, $name, @args ?? "there is no '$name {@args[0]}'" !! 'say what to do')
        if !@args || !is-in(@args[0], <install status remove>);
    my $sub = @args[0];
    my ($workspace, $harness, $json, $advisory, $verbose)
        = try parse-harness-options($env, $g, @args[1 .. *], "$name $sub");
    if $! { return usage-error($env, "$name $sub", $!.message) }
    my $controller = controller-named($name);
    without $controller { $env.stderr.say("321: no controller \"$name\""); return EXIT-USAGE }
    my @adapters = harnesses-to-act-on($env, $harness);
    if $harness ne '' && !@adapters {
        $env.stderr.say("321 $name: no harness \"$harness\" (321 harness detect lists them)");
        return EXIT-USAGE;
    }
    unless @adapters {
        $env.stderr.say("321 $name: this 321 knows no harness it can wire a controller into");
        return EXIT-FAILED;
    }
    my $ws = $workspace.IO;
    my %found = $controller.discover($workspace);
    my @statuses = wire-or-look($sub, @adapters, $controller, $ws, %found, $advisory);
    # what the hooks really did here, beside what is wired
    my $key = exercised-key(%found, $ws.absolute.Str);
    with-exercised($_, exercised-summary(home-of($env), $key, .<harness>)) for @statuses;
    EnforcementSaid.new(:$env, :$g, :$name, :$sub, :$ws, :%found, :@statuses, :$verbose, :$json).answer;
}

#| One call of the glue: a harness, at one of its own events, asks a
#| controller about the work, and is answered in its own terms.  What
#| the harness can do at this control decides what a controller that
#| cannot be asked leads to: enforcing stops, advisory warns, and
#| nothing is let through quietly.
my class HookCall {
    has Env $.env;
    has Str $.harness;
    has Str $.name;              # the controller's name
    has Str $.control;
    has $.adapter;
    has $.controller;
    has %!native;                # the event, as the harness sent it
    has $!workspace;
    has $!headless;
    has %!found;                 # what the controller found governing here
    has $!strength;              # what this harness can do at this control, here
    has Verdict $!v;
    has Verdict $!said;          # what the controller itself said, where that differs from the answer given
    has $!code = 0;
    has $!out = '';
    has $!err = '';

    method answer(--> Int) {
        self.read-the-event;
        %!found = $!controller.discover($!workspace);
        return 0 unless %!found;                       # nothing governs here: stay out of the way
        $!strength = control-strength($!headless ?? $!adapter.headless-controls !! $!adapter.controls, $!control);
        self.ask-the-controller;
        self.never-let-it-through-unchecked;
        self.keep-what-happened;
        self.reply;
    }

    method read-the-event {
        my @lines;
        loop { my $l = $!env.stdin.next; last without $l; @lines.push($l) }
        my $parsed = try parse-json(@lines.join("\n"));
        %!native = $parsed ~~ Associative ?? %$parsed !! %();
        $!workspace = ((%!native<cwd> // '') ~~ Str && (%!native<cwd> // '') ne '') ?? %!native<cwd> !! $*CWD.Str;
        $!headless = (%*ENV<DO_321_HEADLESS> // '') eq '1';
    }

    method ask-the-controller {
        return self.at-a-turn-end-refused-once if $!control eq CTRL-POST-RUN && %!native<stop_hook_active>;
        return self.where-it-cannot-be-driven unless %!found<available>;
        given $!control {
            when CTRL-AUTHORITATIVE-CONTEXT { self.deliver-the-context }
            when CTRL-POST-RUN              { self.at-a-turn-end }
            default                         { self.before-an-action }
        }
    }

    method tell-the-harness {
        ($!code, $!out, $!err) = $!adapter.answer($!control, $!v,
            :headless($!headless),
            :strength($!strength),
            :controller($!name),
        );
    }

    #| The harness's own loop guard: this turn was already refused once,
    #| so it ends whatever is said now and an agent is never trapped.
    #| iz4 is still asked, because the agent may have put it right: its
    #| last word must not go on showing the refusal, and a pass moves
    #| the baseline as any allowed turn end does.
    method at-a-turn-end-refused-once {
        my $session = $!adapter.session-key(%!native);
        my $again = $!controller.verify($!workspace, %(
            summary => $!adapter.final-words(%!native),
            base    => read-baseline($!env, $!harness, $session, $!workspace),
        ));
        store-baseline($!env, $!harness, $session, $!workspace, tree-of($again)) if $again.ran && !$again.stops;
        $!said = $again;
        my $why = 'let through: this turn end was already refused once (the harness\'s loop guard)';
        $!v = $again.ran && !$again.stops ?? $again !! unavailable(POINT-VERIFY, $why);
    }

    method where-it-cannot-be-driven {
        $!v = unavailable('', "{$!name} cannot be driven here: {%!found<reason>}");
        self.tell-the-harness;
    }

    method deliver-the-context {
        my ($text, $why) = $!controller.context($!workspace);
        if $why.defined {
            # The context is told, never enforced: say, where the person will
            # see it, that it was not delivered.
            $!v = unavailable(POINT-CONTEXT, "the context could not be read: $why");
            ($!code, $!out, $!err) = $!adapter.answer($!control, $!v,
                :headless($!headless),
                :strength(STRENGTH-ADVISES),
                :controller($!name),
            );
        }
        else {
            $!v = Verdict.new(:point(POINT-CONTEXT), :result(RESULT-PASS), :reason('the context was delivered'));
            $!out = $text;
        }
        # The session starts here: the tree as it stands is the baseline
        # the first turn is measured from.  Dirt already in the tree is
        # not that turn's doing.
        my $session = $!adapter.session-key(%!native);
        store-baseline($!env, $!harness, $session, $!workspace, $!controller.baseline($!workspace));
    }

    method at-a-turn-end {
        my $session = $!adapter.session-key(%!native);
        if !$!adapter.turn-wrote(%!native) {
            # Nothing this turn could have changed a file: there is nothing
            # to verify and no report owed.  Said so in the log, not asked.
            $!v = Verdict.new(
                :point(POINT-VERIFY),
                :result(RESULT-PASS),
                :!asked,
                :reason('not asked: this turn used no tool that can change files'),
            );
        }
        else {
            my $base = read-baseline($!env, $!harness, $session, $!workspace);
            $!v = $!controller.verify($!workspace, %( summary => $!adapter.final-words(%!native), base => $base ));
            # A turn allowed to end moves the baseline to where it left the
            # tree; a refused one keeps it, so the same changes are measured
            # when the agent tries again.
            store-baseline($!env, $!harness, $session, $!workspace, tree-of($!v)) if $!v.ran && !$!v.stops;
        }
        self.tell-the-harness;
    }

    method before-an-action {
        my $action = $!adapter.translate-event($!control, %!native);
        if $action.defined { $!v = $!controller.check-action($!workspace, $action) }
        else               { $!v = unavailable(POINT-ACTION, "{$!harness} gave no action for $!control") }
        self.tell-the-harness;
    }

    #| The rule holds whatever an adapter's translation does or forgets: a
    #| control that can stop the thing never lets it through unchecked, and
    #| an unchecked pass-through is never silent.
    method never-let-it-through-unchecked {
        my $asked = !($!control eq CTRL-POST-RUN && %!native<stop_hook_active>);
        return unless $asked && !$!v.ran;
        my @can-stop = CTRL-FILESYSTEM-GUARD, CTRL-SHELL-GUARD, CTRL-PRE-TOOL, CTRL-PRE-ACTION, CTRL-POST-RUN;
        my $stops = $!strength eq STRENGTH-ENFORCES && is-in($!control, @can-stop);
        if $stops && $!code == 0 {
            $!code = 2;
            $!out = '';
            $!err = "321: {$!name.uc} enforcement could not be performed: {$!v.reason}\n";
        }
        elsif !$stops && $!out eq '' && $!err eq '' {
            $!err = "321: {$!name.uc} did NOT check this: {$!v.reason}. The work was let through unchecked.\n";
        }
    }

    method keep-what-happened {
        hook-log($!name, $!harness, $!control, $!v, $!out ~ $!err);
        # What really happened here, for `321 iz4 status`: never in the way
        # of the answer, and nothing when the controller was asked nothing.
        record-exercised(
            home-of($!env),
            exercised-key(%!found, $!workspace),
            $!harness,
            $!adapter.session-key(%!native),
            $!control,
            exercised-outcome($!control, $!said // $!v),
        );
    }

    method reply(--> Int) {
        $!env.stdout.print($!out) if $!out ne '';
        $!env.stderr.print($!err) if $!err ne '';
        $!code;
    }
}

#| The glue a harness calls at one of its own events.  It reads the
#| native event on stdin, translates it, asks the controller, and answers
#| in the harness's terms.  Each call is appended to DO_321_HOOK_LOG when
#| that is set, which is how a run proves its hooks really fired.
sub cmd-hook(Env $env, @args --> Int) {
    return usage-error($env, 'hook', 'it takes a harness, a controller and a control, and is called by a harness')
        if @args != 3;
    my ($harness, $name, $control) = @args;
    return status-line($env) if $control eq STATUS-LINE && $name eq 'iz4';
    my $adapter = $env.adapters.get($harness);
    my $controller = controller-named($name);
    without $adapter { $env.stderr.say("321 hook: no harness \"$harness\""); return EXIT-USAGE }
    without $controller { $env.stderr.say("321 hook: no controller \"$name\""); return EXIT-USAGE }
    unless is-in($control, controls()) { $env.stderr.say("321 hook: no control \"$control\""); return EXIT-USAGE }
    HookCall.new(:$env, :$harness, :$name, :$control, :$adapter, :$controller).answer;
}

#| What a project's exercised records are filed under: its IZ4, so the
#| hooks and a status run from any directory of the project agree; the
#| workspace itself when the controller names no subject.
sub exercised-key(%found, Str $workspace --> Str) {
    (%found<subject> // '') ne '' ?? %found<subject>.Str !! $workspace;
}

#| Where a session's baseline lives: the tree the current turn began
#| from, under ~/.321/sessions/<harness>/<session>.json with the workspace
#| it belongs to.  No session name, no baseline: verify measures from HEAD
#| as it always did.
sub baseline-file(Env $env, Str $harness, Str $session --> IO::Path) {
    return IO::Path if $session eq '';
    home-of($env).add('sessions').add($harness).add("$session.json");
}
sub read-baseline(Env $env, Str $harness, Str $session, Str $workspace --> Str) {
    my $f = baseline-file($env, $harness, $session);
    return '' without $f;
    return '' unless $f.f;
    my $doc = try parse-json($f.slurp);
    return '' unless $doc ~~ Associative && ($doc<workspace> // '') eq $workspace.IO.absolute;
    my $tree = ($doc<tree> // '').Str;
    $tree ~~ / ^ <[0..9a..f]> ** 40 $ / ?? $tree !! '';
}
sub store-baseline(Env $env, Str $harness, Str $session, Str $workspace, Str $tree) {
    return if $tree eq '';
    my $f = baseline-file($env, $harness, $session);
    return without $f;
    try {
        mkdir-private(home-of($env));
        mkdir-p($f.parent);
        $f.spurt(encode-json(%(
            workspace => $workspace.IO.absolute.Str,
            tree      => $tree,
            at        => now-stamp(),
        )) ~ "\n");
    }
}

sub hook-log(Str $controller, Str $harness, Str $control, Verdict $v, Str $reply = '') {
    my $path = %*ENV<DO_321_HOOK_LOG> // '';
    return if $path eq '';
    my %line =
        controller => $controller,
        harness    => $harness,
        control    => $control,
        point      => $v.point,
        result     => $v.result,
        reason     => $v.reason,
        invariants => [ |$v.invariants.map(*.Str) ];
    # A turn that owed nothing was never put to the controller: the line
    # says so, and a receipt counts it as no hook answered.
    %line<asked> = False unless $v.asked;
    # what the hook said back to the harness, by hash: the run counts it as input it delivered
    %line<reply> = %( sha256 => sha256-hex($reply.encode), bytes => $reply.encode.elems ) if $reply ne '';
    try {
        my $fh = $path.IO.open(:a);
        $fh.say(encode-json(%line));
        $fh.close;
    }
}

# ----------------------------------------------------------------- hooks

#| The status line: iz4's last word on the workspace Claude Code is in,
#| as iz4 wrote it, or nothing.  It runs every few seconds and its output
#| is the line itself, so it never fails loudly.
sub status-line(Env $env --> Int) {
    my @lines;
    loop { my $l = $env.stdin.next; last without $l; @lines.push($l) }
    my $parsed = try parse-json(@lines.join("\n"));
    my %in = $parsed ~~ Associative ?? %$parsed !! %();
    my $ws = (%in<workspace> ~~ Associative ?? %in<workspace><current_dir> !! Nil) // %in<cwd> // $*CWD.Str;
    my $line = iz4-last-line($ws ~~ Str ?? $ws !! $*CWD.Str);
    $env.stdout.say($line) if $line ne '';
    0;
}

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

sub cmd-hooks(Env $env, Global $g, @args --> Int) {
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

# -------------------------------------------------------------- operator

# Operator approval: the CLI invocation IS the human approval.
#
# A deployment's execution boundary requires an approval bound to the
# exact plan being executed.  In the delegated flow that approval is a
# person's reaction in the app, minted long after the plan was seen, so
# the boundary re-plans and compares.  At a terminal there is no gap: a
# person typing `321 1da go <svc> <target>` IS exercising the authority.
# So the standalone runner, for an interactive operator, plans first
# (read-only), mints an approval bound to that exact proposal, attaches
# it, and runs the go.  Nothing here widens the boundary: execution
# remains gated by DP_EXECUTE, and a plan that does not come back
# `planned` mints no approval at all.  A server-issued package never
# enters here.
#
# Unattended (no terminal, or --non-interactive) there is no person to
# exercise the authority, so a go is approved only by a standing approval
# the administrator wrote into local policy (policy.standingApprovals),
# matching the planned service@target.  The administrator is the
# approver: the approval names them, carries a standing/ ref, and is
# bound to the exact plan like any other.  No standing approval, no
# approval: an agent's own text never grants one.

sub is-operator-deploy-go(Env $env, Global $g, Loaded $agent, Str $request --> Str) {
    return Str unless is-in(CAP-DEPLOY-INVOKE, @($agent.manifest<capabilities><optional> // []));
    my @fields = $request.words;
    return Str unless @fields && @fields[0] eq 'go';
    @fields[0] = 'plan';
    @fields.join(' ');
}

sub mint-operator-approval(%p, Str $by, Str :$kind = 'operator' --> Hash) {
    my %params = approval-params(%p);
    doc('Approval',
        proposalRef => 'operator/' ~ %p<proposalId>,
        approvalRef => $kind ~ '/' ~ new-ulid(),
        approvedBy  => $by,
        action      => 'deploy',
        target      => %p<service> ~ '@' ~ %p<target>,
        params      => %params,
        paramsHash  => params-hash(%params),
        proposal    => %p,
    );
}

sub operator-plan(Env $env, Global $g, Config $cfg, Loaded $agent, Str $plan-request --> Hash) {
    my %plan-wp = (try build-package($cfg, $agent, $g, $plan-request, '', 'none', :!learn)) // %();
    return Hash if $!;
    my $raw = to-wire('WorkPackage', %plan-wp).encode('utf-8');
    my $options = Options.new(
        :sink(SinkFunc.new(:f(-> % {}))),
        :policy($cfg.policy),
        :adapter($g.adapter),
        :package-raw($raw),
    );
    my %receipt = runner-of($env).run(Cancel.new, %plan-wp, $agent, $options);
    %receipt<evidence><proposal> // Hash;
}

#| When this is an interactive operator `go`, plan read-only and, if a
#| concrete plan comes back, mint an operator approval bound to it and
#| attach it (granting deploy.invoke within local policy).  Returns the
#| approval: row of the run header, or Str when nothing was assumed; it
#| never prints, so the title stays the first line a person reads.
sub assume-operator-approval(Env $env, Global $g, Config $cfg, Loaded $agent, %wp, Str $request --> Str) {
    my $plan-request = is-operator-deploy-go($env, $g, $agent, $request);
    return Str without $plan-request;
    with $cfg.policy<capabilityCeiling> -> $ceiling { return Str unless is-in(CAP-DEPLOY-INVOKE, @$ceiling) }
    my $attended = $env.interactive && !$g.non-interactive;
    return Str unless $attended || @(($cfg.policy // {})<standingApprovals> // []);
    my $proposal = operator-plan($env, $g, $cfg, $agent, $plan-request);
    return Str unless $proposal.defined && $proposal<status> eq 'planned';
    my ($by, $kind, $how);
    if $attended {
        $by = %*ENV<USER> // '';
        my $host = (try qx{hostname}.trim) // '';
        $by ~= "@$host" if $host ne '';
        ($kind, $how) = 'operator', 'assumed, you typed the command';
    }
    else {
        my $sa = standing-approval-for($cfg, $proposal<service> // '', $proposal<target> // '');
        return Str without $sa;
        $by = "{$sa<approvedBy>} (standing approval in local policy)";
        ($kind, $how) = 'standing', "standing, in local policy (approved by {$sa<approvedBy>})";
    }
    %wp<approval> = mint-operator-approval($proposal, $by, :$kind);
    %wp<capabilities><granted>.push(CAP-DEPLOY-INVOKE) unless is-in(CAP-DEPLOY-INVOKE, %wp<capabilities><granted>);
    if validate-work-package(%wp) {
        %wp<approval>:delete;
        return Str;
    }
    my $sha = ($proposal<revision> // {})<sha>; $sha = '' unless $sha ~~ Str;
    "$how: deploy {$proposal<service>} to {$proposal<target>} at {short-sha($sha)}; "
        ~ 'executes only where DP_EXECUTE enables it';
}

#| The first standing approval in local policy that covers service@target
#| (either side of a pattern may be *), or Hash when none does.
sub standing-approval-for(Config $cfg, Str $service, Str $target --> Hash) {
    return Hash if $service eq '' || $target eq '';
    for @(($cfg.policy // {})<standingApprovals> // []) -> %sa {
        next unless %sa<action> eq 'deploy';
        return %sa if @(%sa<targets> // []).first({ a-target-pattern-covers($_, $service, $target) }).defined;
    }
    Hash;
}

#| Whether one service@target pattern of a standing approval covers this deploy.
my sub a-target-pattern-covers($pattern, Str $service, Str $target) {
    my ($s, $tg) = $pattern.split('@', 2);
    ($s eq '*' || $s eq $service) && ($tg eq '*' || $tg eq $target);
}

# -------------------------------------------------------------- standalone

#| Whether a package could read or write files at all: only then does
#| the enclosing repository become its workspace.
sub touches-workspace(%m --> Bool) {
    for |@(%m<capabilities><required> // []), |@(%m<capabilities><optional> // []) -> $c {
        return True if is-in($c, [CAP-REPO-READ, CAP-REPO-WRITE, CAP-FILES-READ, CAP-FILES-WRITE, CAP-SHELL-RUN]);
    }
    False;
}

#| The git repository enclosing dir, or none.  Returns (path, kind).
sub resolve-workspace(Str $flag --> List) is export {
    my $dir = $flag ne '' ?? $flag.IO !! $*CWD;
    my $abs = try $dir.absolute.IO;
    return ('', 'none') without $abs;
    my $p = $abs;
    loop {
        my $git = $p.add('.git');
        return ($p.Str, 'git') if $git.d || $git.f;
        last if $p.parent.Str eq $p.Str;
        $p = $p.parent;
    }
    $flag ne '' ?? ($abs.Str, 'none') !! ('', 'none');
}

#| A standalone WorkPackage as it is made from what a person typed: each
#| method adds one part, or refuses the run with the reason before
#| anything starts.  Nothing here adds a grant or moves a limit beyond
#| what the package, the person and local policy each allow.
my class PackageInTheMaking {
    has Config $.cfg;
    has Loaded $.agent;
    has Global $.g;
    has Str $.request;
    has Str $.workspace;
    has Str $.kind;
    has IO::Path $.home;
    has Bool $.learn;
    has Str $.harness;
    has %!m;                    #= the agent's manifest
    has @!optional;
    has @!grants;
    has %!wp;
    has @!skills;
    has @!carried;              #= the providers what the package carries may go to
    has Bool $!narrowed = False;
    has Str $!place = '';
    has @!lesson-ids;
    has %!dossier;
    has Str $!step-place = '';

    method build(--> Hash) {
        self.take-the-grants;
        self.hold-the-grants-to-the-ceiling;
        self.begin-the-package;
        self.attach-the-files;
        self.name-the-resources;
        self.gather-the-skills;
        self.keep-the-skills-that-may-go-here;
        self.keep-the-skills-it-holds-the-needs-of;
        self.narrow-to-where-the-skills-may-go;
        self.pin-the-skills;
        self.tell-what-is-known;
        self.say-where-its-words-may-go;
        self.tell-the-step;
        self.name-the-output-schema;
        self.name-the-team;
        self.check-it;
        self.write-down-what-it-was-told;
        %!wp;
    }

    #| Refuse the run, with the reason, before anything starts.
    method !refuse($why) { X::Do321::Usage.new(message => $why).throw }

    #| The agent as a refusal names it.
    method !its-name { %!m<displayName> // $!agent.id }

    #| What the package holds so far and what else it may be given, as a refusal says it.
    method !what-it-may-be-given(--> Str) { "required: {@!grants.join(', ')}; optional: {@!optional.join(', ')}" }

    method take-the-grants {
        %!m = $!agent.manifest;
        @!optional = @(%!m<capabilities><optional> // []);
        @!grants = @(%!m<capabilities><required> // []);
        for $!g.grant -> $c {
            self!refuse("--grant $c: the package does not list it as optional ({self!what-it-may-be-given})")
                unless is-in($c, @!optional);
            @!grants.push($c);
        }
        # what a slash command requires: held already, granted where the
        # package allows it, refused otherwise; the command adds nothing
        for $!g.wants -> $c {
            next if is-in($c, @!grants);
            self!refuse("the command requires $c, which {self!its-name} may not be given ({self!what-it-may-be-given})")
                unless is-in($c, @!optional);
            @!grants.push($c);
        }
    }

    method hold-the-grants-to-the-ceiling {
        my $ceiling = $!cfg.policy<capabilityCeiling> // return;
        for @!grants -> $c {
            self!refuse("local policy does not allow $c (policy.capabilityCeiling in {$!cfg.path})")
                unless is-in($c, @$ceiling);
        }
    }

    method begin-the-package {
        my $placement = $!g.placement ne '' ?? $!g.placement !! PLACEMENT-CLIENT;
        my %limits = load('Limits', $!cfg.policy<limits>);
        # Network authority is separate and explicit: shell.run does not imply
        # it.  The person states it with --network, or local policy does;
        # otherwise the default provider_only stands.
        if $!g.network ne '' {
            self!refuse('--network must be none, provider_only or open')
                unless is-in($!g.network, [NETWORK-NONE, NETWORK-PROVIDER-ONLY, NETWORK-OPEN]);
            %limits<network> = $!g.network;
        }
        my $user = %*ENV<USER> // '';
        my $host = (try qx{hostname}.trim) // '';
        %!wp = doc('WorkPackage',
            schema       => SCHEMA-WORK-PACKAGE,
            packageId    => new-ulid(),
            issuer       => {
                kind => 'local',
                id   => "$user@$host",
            },
            issuedAt     => now-stamp(),
            agent        => {
                id      => $!agent.id,
                version => %!m<version>,
                digest  => $!agent.digest,
            },
            placement    => $placement,
            workspace    => {
                kind      => $!kind,
                path      => $!workspace,
                ownership => 'caller',
            },
            objective    => $!request,
            completion   => { conditions => [ |$!g.done ] },
            capabilities => {
                granted => [ |@!grants ],
                limits  => %limits,
            },
        );
    }

    method attach-the-files {
        my @attachments;
        for $!g.attach -> $a {
            my $abs = $a.IO.absolute.IO;
            my $b = try $abs.slurp(:bin);
            self!refuse("--attach $a: {$!.message}") if $!;
            @attachments.push(doc('Attachment',
                name   => $abs.basename,
                sha256 => sha256-hex($b),
                uri    => 'file://' ~ $abs.Str,
            ));
        }
        %!wp<context><attachments> = @attachments if @attachments;
    }

    # The resources this task is given, and no others: each named as the
    # machine knows it, to read unless it is said to be changed.  The
    # package carries the name and the address; where it is stays here.
    method name-the-resources {
        return unless $!g.with;
        my @known = resources($!home);
        my @refs;
        @refs.push(self!the-resource-given($_, @known, @refs)) for $!g.with;
        %!wp<resources> = @refs;
    }

    #| One --with NAME or NAME:write, as the package names it; refused
    #| where it is not known here, or may not be given as asked.
    method !the-resource-given($w, @known, @refs) {
        my ($name, $access) = $w.contains(':')
            ?? ($w.substr(0, $w.rindex(':')), $w.substr($w.rindex(':') + 1))
            !! ($w, ACCESS-READ);
        self!refuse("--with {$w}: a resource is given to read or to write (--with $name or --with {$name}:write)")
            unless $access eq ACCESS-READ | ACCESS-WRITE;
        my $hit = @known.first({ .<name> eq $name });
        self!refuse("no resource here is called '$name'; say where it is: 321 resources add $name <path>") without $hit;
        self!refuse("--with {$name}:write: {self!its-name} is granted nothing that changes files, "
            ~ "so it is given '$name' to read: --with $name")
            if $access eq ACCESS-WRITE && !@!grants.first({ $_ eq CAP-REPO-WRITE | CAP-FILES-WRITE | CAP-SHELL-RUN });
        self!refuse("--with $name is said twice") if @refs.first({ .<name> eq $name });
        doc('ResourceRef', :$name, :$access, |(($hit<url> // '') ne '' ?? (url => $hit<url>.Str) !! ()));
    }

    # The skills this run is given: those named for it, and those this
    # person marked for every run they start.  Each is words in the
    # package, checked against the digest it was installed with, and no
    # grant.
    method gather-the-skills {
        @!skills = (|$!g.skill, |always-skills($!home)).unique;
    }

    # A skill confidential to a scope goes only where that scope does.
    # One named for this run is refused with the reason; one marked for
    # every run is left out here, since the mark was not made for this place.
    method keep-the-skills-that-may-go-here {
        my $here = place-of($!workspace);
        my @kept;
        for @!skills -> $id {
            my $why = skill-scope-refusal(installed-skill($!home, $id), $here, $!cfg.policy // {});
            @kept.push($id) if $why eq '';
            self!refuse("--skill $id: $why") if $why ne '' && $id eq any($!g.skill);
        }
        @!skills = @kept;
    }

    # A skill is given only to a run that holds what it requires.  It
    # is never given without it to do what it can: one named for this
    # run is refused with the reason, and one marked for every run is
    # left out, since the mark was not made for this agent.
    method keep-the-skills-it-holds-the-needs-of {
        my @kept;
        for @!skills -> $id {
            my $needs = skill-needs(installed-skill($!home, $id), skill-text($!home, $id));
            my $why = skill-needs-refusal($id, $needs, @(%!wp<capabilities><granted> // []), capabilities());
            @kept.push($id) if $why eq '';
            next unless $why ne '' && $id eq any($!g.skill);
            my $how = $why.contains('not granted')
                ?? ' (an agent that lists it as optional takes it with --grant)'
                !! '';
            self!refuse("--skill $id: $why" ~ $how);
        }
        @!skills = @kept;
    }

    # where a confidential skill's words may go, the package says
    method narrow-to-where-the-skills-may-go {
        for @!skills -> $id {
            my $p = skill-providers(installed-skill($!home, $id), $!cfg.policy // {});
            next without $p;
            self!narrow-the-carried-to(@$p);
        }
    }

    #| Where what the package carries may go: only to the providers every
    #| narrowing so far allows.
    method !narrow-the-carried-to(@providers) {
        @!carried = $!narrowed ?? @!carried.grep({ $_ ∈ @providers }) !! @providers;
        $!narrowed = True;
    }

    method pin-the-skills {
        return unless @!skills;
        # Each skill is pinned in the package: which release, exactly.  The
        # run is handed it a part at a time where its harness can be, and
        # whole where it cannot; the receipt says which.
        %!wp<skills> = @!skills.map(-> $id {
            my $why = skill-unusable($!home, $id);
            self!refuse($why) if $why;
            my $m = installed-skill($!home, $id);
            doc('PackageSkill',
                :$id,
                version      => $m<version>.Str,
                bundleDigest => $m<bundleDigest>.Str,
                why          => ($id eq any($!g.skill) ?? 'named' !! 'always'),
            );
        }).eager.List;      # now: a skill that cannot be used is refused here, in words, not later in a crash
    }

    # What is already known: the lessons of the repository this run works
    # in, and of no other place.  They go in as known things, beside the
    # task and under it; nothing here adds a grant or moves a limit.
    method tell-what-is-known {
        $!place = place-of($!workspace);
        return unless $!learn;
        my ($lines, $ids, $only) = known-lines($!place,
            agent  => $!agent.id,
            policy => ($!cfg.policy // {}),
            skills => self!the-skills-by-name,
        );
        %!wp<context><lines> = [ |@$lines ] if @$lines;
        @!lesson-ids = @$ids;
        self!narrow-the-carried-to(@$only) with $only;
    }

    #| Every skill this run has, by the names a lesson may give it: the
    #| agent's own by the name before their last part, and those given to
    #| this run both whole and by their last part.
    method !the-skills-by-name(--> List) {
        my @its-own = @(%!m<skills> // []).grep(Str).map({ my @p = .split('/'); @p > 1 ?? @p[*-2] !! @p[0] });
        (|@its-own, |@!skills, |@!skills.map(*.split('/').tail)).List;
    }

    method say-where-its-words-may-go {
        %!wp<context><providers> = [ |@!carried.unique.sort ] if $!narrowed;
    }

    # The step this run acts on: its dossier, compiled now and not before,
    # goes in as more of what is already known, and the run is asked to end
    # with a report.  It grants nothing and moves no limit.
    method tell-the-step {
        self!refuse('--recall names reports for a step: give --step too') if $!g.step eq '' && $!g.recall;
        return if $!g.step eq '';
        # an agent that touches no files acts on a step of the place it was asked in
        $!step-place = $!place || place-of(resolve-workspace($!g.workspace)[0]);
        self!refuse("--step {$!g.step}: an operation lives in a repository, and this run works in none")
            if $!step-place eq '';
        %!dossier = compile-dossier($!step-place, $!g.step, named => $!g.recall.List);
        self!refuse("--step {$!g.step}: {%!dossier<error>}") if %!dossier<error>;
        self!refuse("--recall: {%!dossier<manifest><problems>.join('; ')}")
            if %!dossier<manifest><problems>.first({
                !.contains('has left no report yet') && !.contains('over the budget')
            });
        %!wp<context><lines> = [ |@(%!wp<context><lines> // []), |%!dossier<lines> ];
        my $told-before = (%!wp<instructions> // '') ne '' ?? "{%!wp<instructions>}\n\n" !! '';
        %!wp<instructions> = $told-before ~ %!dossier<instruction>;
    }

    # An output schema the package itself names for this kind of work: the
    # run answers in that shape.  Only a file the package lists is used.
    method name-the-output-schema {
        return if $!g.schema eq '';
        my %by = (%!m<outputSchemas> // {})<byProcedure> // {};
        self!refuse("{$!agent.id} names no output schema '{$!g.schema}'"
            ~ (%by ?? "; it names {%by.keys.sort.join(', ')}" !! '')) unless %by{$!g.schema}:exists;
        %!wp<outputSchema> = ~%by{$!g.schema};
    }

    # An agent that delegates is given what it may hand on and to whom:
    # what this person could give each agent by asking it directly, and
    # no more (team-of).  Its own grants are unchanged.
    method name-the-team {
        return unless %!m<delegates> ~~ Associative;
        my ($team, $delegable) = team-of($!cfg, $!agent.id);
        %!wp<capabilities><delegable> = [ |@$delegable ];
        %!wp<context><team> = [ |@$team ];
    }

    method check-it {
        my $ps = validate-work-package(%!wp);
        self!refuse($ps.Str) if $ps;
    }

    method write-down-what-it-was-told {
        return unless $!learn;
        stage-dossier($!step-place, %!wp<packageId>, %!dossier, :home($!home)) if %!dossier;
        # What a run was told is relied on afterwards (a project's pins are
        # checked against its skills), so that is written or the run does
        # not start.  Where it worked, alone, is a note: a home that
        # cannot take it leaves the place unknown and the run as it was.
        if @!lesson-ids || @!skills {
            record-applied($!home, %!wp<packageId>,
                agent   => $!agent.id,
                :place($!place),
                :harness($!harness),
                lessons => @!lesson-ids,
                skills  => @!skills,
            )
        }
        else {
            try record-applied($!home, %!wp<packageId>, agent => $!agent.id, :place($!place), :harness($!harness))
        }
    }
}

#| A standalone WorkPackage.  Grants are the package's required set plus
#| explicitly requested optional ones, all inside the policy ceiling;
#| anything outside is refused up front with the reason.
sub build-package(Config $cfg, Loaded $agent, Global $g, Str $request, Str $workspace, Str $kind,
                  IO::Path :$home = (%*ENV<DO_321_HOME> ?? %*ENV<DO_321_HOME>.IO !! $*HOME.add('.321')),
                  Bool :$learn = True,
                  Str :$harness = $g.adapter
                  --> Hash) is export {
    PackageInTheMaking.new(:$cfg, :$agent, :$g, :$request, :$workspace, :$kind, :$home, :$learn, :$harness).build;
}

#| The agents a delegating agent may hand work to, and what they may be
#| given: each configured agent but those that delegate themselves (one
#| level, never a chain), and of those only the ones whose required
#| capabilities local policy allows, so that what it may hand on is what
#| this person could grant by asking each agent directly.  Returns
#| (team, delegable).
sub team-of(Config $cfg, $self-id --> List) is export {
    my $ceiling = ($cfg.policy // {})<capabilityCeiling>;
    my (@team, @caps);
    for $cfg.configured -> $r {
        next if $r.id.Str eq $self-id.Str;
        my $a = try load-resolved($cfg.resolve($r.alias ne '' ?? $r.alias !! $r.id.Str));
        next without $a;
        my %m = $a.manifest;
        next if %m<delegates> ~~ Associative;
        my @need = @((%m<capabilities> // {})<required> // []);
        next if $ceiling.defined && @need.first({ !is-in($_, @$ceiling) }).defined;
        my $identity = %m<identity> // {};
        @team.push(%(
            agent => ($r.alias ne '' ?? $r.alias !! $r.id.Str),
            role  => ($identity<byline> // $identity<role> // '').Str,
            needs => [ |@need ],
        ));
        @caps.append(@need);
    }
    (@team.List, @caps.unique.List);
}

sub local-directive(Str $package-id, Int $seq, Str $kind, Str $text, Str $reason, Str $issuer --> Hash) {
    my $user = %*ENV<USER> // '';
    my %d = doc('WorkDirective',
        schema      => SCHEMA-WORK-DIRECTIVE,
        directiveId => 'local-' ~ new-ulid(),
        packageId   => $package-id,
        seq         => $seq,
        issuer      => {
            kind => 'local',
            id   => "$user/$issuer",
        },
        issuedAt    => now-stamp(),
        kind        => $kind,
        payload     => {
            text   => $text,
            reason => $reason,
        },
    );
    %d<digest> = directive-digest(%d);
    %d;
}

#| Terminal lines as local directives.
sub read-steering(Cancel $ctx, LineSource $in, Mailbox $ch, Str $package-id) {
    my $seq = 0;
    loop {
        last if $ctx.done;
        my $l = $in.next;
        last without $l;
        my $line = $l.trim;
        next if $line eq '';
        $seq++;
        my %d = the-directive-typed($package-id, $seq, $line);
        $ch.send(%d, :cancel($ctx));
    }
}

#| What a line typed at the terminal asks for: a pause, a resume, a stop,
#| or words to steer the run by.
my sub the-directive-typed(Str $package-id, Int $seq, Str $line --> Hash) {
    my %d = do given $line {
        when '/pause'  { local-directive($package-id, $seq, DIRECTIVE-PAUSE, '', '', 'terminal') }
        when '/resume' { local-directive($package-id, $seq, DIRECTIVE-RESUME, '', '', 'terminal') }
        when '/stop'   { local-directive($package-id, $seq, DIRECTIVE-STOP, '', 'stopped at the terminal', 'terminal') }
        default        { local-directive($package-id, $seq, DIRECTIVE-STEER, $line, '', 'terminal') }
    };
    %d;
}

#| The run as it happens: one dotted line per thing the runtime did, so
#| a person can follow along without reading a log.  The verdict and its
#| details come once, in the receipt block, not here.
sub render-event($w, %e --> Bool) {
    my $said = what-an-event-says(%e);
    return False without $said;
    $w.say($said);
    True;
}

#| The one line an event is said in as the run goes, or nothing for an
#| event the screen leaves out.
my sub what-an-event-says(%e) {
    my %p = %e<payload> // {};
    my $d = glyph('dot');
    given %e<kind> {
        when EVENT-PROGRESS           { return what-progress-says(%p, $d) }
        when EVENT-TOOL-CALL          { return what-a-tool-call-says(%p, $d) }
        when EVENT-TOOL-RESULT        { return what-a-tool-result-says(%p, $d) }
        when EVENT-ADAPTER-SELECTED   { return "  $d running in {%p<adapter>}" }
        when EVENT-PROCEDURE-SELECTED { return "  $d procedure {%p<procedure>} (no model)" }
        when EVENT-ATTEMPT-STARTED    { return (%p<attempt> // 0) > 1 ?? "  $d attempt {%p<attempt>}" !! Str }
        when EVENT-DIRECTIVE-APPLIED  { return "  $d applied {%p<directiveId>}" }
        when EVENT-DIRECTIVE-REJECTED { return "  $d could not apply {%p<directiveId>}: {%p<reason>}" }
        when EVENT-PAUSED             { return "  $d paused" }
        when EVENT-RESUMED            { return "  $d resumed" }
        when EVENT-STOPPING           { return "  $d stopping" }
        # a denial is the run's last word: it is said once, in the receipt block
        when EVENT-DENIED             { return Str }
    }
    Str;
}

#| Progress in words: the agent's own text, a notice, or an instruction applied.
my sub what-progress-says(%p, $d) {
    return %p<text> if %p<text> ~~ Str && %p<text> ne '';
    return "  $d {%p<notice>}" if %p<notice> ~~ Str && %p<notice> ne '';
    return "  {glyph('note')} instruction applied: " ~ %p<instruction> if %p<instruction> ~~ Str;
    Str;
}

my sub what-a-tool-call-says(%p, $d) {
    return "  $d tool {%p<tool>} {%p<op>} {encode-json(%p<params> // {})}" if %p<op>:exists;
    "  $d {%p<tool>} {%p<target>}";
}

#| A tool's result is said with only what its event carries.
my sub what-a-tool-result-says(%p, $d) {
    return Str unless %p<op>:exists;
    my $exit = %p<exitCode>.defined ?? " exit={%p<exitCode>}" !! '';
    "  $d tool {%p<tool>} {%p<op>}: ok={(so %p<ok>).Str.lc}" ~ $exit;
}

#| An event's words for a pipeline record: what render-event would say,
#| without its mark or indent, on one line; empty for an event it does
#| not say.
my class Collector { has @.lines; method say($s) { @!lines.push($s.Str) } }
sub brief-event-text(%e --> Str) {
    my $c = Collector.new;
    render-event($c, %e);
    $c.lines.join(' ').subst(/ ^ \h* ['·' | '-' | '›' | '»' | '>'] \h+ /, '').trim;
}

#| What the run came to, in chunks a person can take in: the last word
#| with its mark and one line of summary; what it needs or what stopped
#| it, indented beneath; the conditions; then the rows a person comes back
#| for (changed, proposal, cost when a model was used, receipt); then the
#| next step.  The tool calls and a cost of none are --verbose.  The words
#| are the receipt's own; nothing here says the work is right.
my sub harness-label(Str $n --> Str) { harness-display($n) }
#| A harness's version as a bare number: its own name is said beside it.
my sub bare-version(Str $v --> Str) { ($v ~~ / (\d+ [ '.' \d+ ]+ <[\w.-]>*) / ?? ~$0 !! $v).Str }
#| The profile a plan ran on, in brackets; a model named by hand is said so instead.
my sub profile-note(%p --> Str) {
    return ' (the model you named)' if @(%p<overrides> // []).first(*.starts-with('model '));
    my $what = (%p<task> // '') ne '' ?? " for {%p<task>} work" !! '';
    (%p<profile> // '') ne '' ?? " ({%p<profile>}$what)" !! '';
}

#| What a run's receipt says on the screen when the run ends: the
#| verdict, what stands in its way, what changed, the plan it ran on,
#| what it cost, where the receipt is and what to do next.  A method
#| says one chunk; each says nothing when the receipt has nothing there.
my class ReceiptSaid {
    has $.w;                    #= where it is said
    has %.r;                    #= the receipt
    has IO::Path $.run-dir;
    has Str $.invocation = '';
    has Str $.prefix = '';
    has Str $.workspace = '';
    has Bool $.lead = True;
    has Bool $.verbose = False;
    has $!status;

    method say {
        self.say-the-verdict;
        self.say-why-it-failed;
        self.say-what-stands-in-its-way;
        $!w.say('');
        self.say-what-changed;
        self.say-the-tool-calls;
        self.say-the-proposal;
        self.say-what-it-ran-on;
        self.say-the-cost;
        self.row('receipt:', $!run-dir.add('receipt.json').Str);
        $!w.say('');
        self.say-what-next;
    }

    method row(Str $k, Str $v) { $!w.say($_) for flat row-lines($k, $v) }
    method detail(Str $line) { my @w = wrap-at($line, 72); $!w.say("  {@w[0]}"); $!w.say("    $_") for @w[1..*] }

    method say-the-verdict {
        $!status = %!r<status>;
        my $summary = %!r<summary> // '';
        $summary .= subst(/ ^ 'denied: ' /, '') if $!status eq STATUS-DENIED;
        # that no --done was given is not news; the receipt keeps the phrase
        $summary .= subst(' (no conditions were declared)', '');
        $!w.say('') if $!lead;
        $!w.say("{status-glyph($!status)} {last-word($!status)}: $summary");
    }

    method say-why-it-failed {
        return unless $!status eq STATUS-FAILED || $!status eq STATUS-DENIED;
        self.detail($_) for @(%!r<evidence><errors> // []);
        with %!r<denied> { self.detail($_) for @(.<details> // []) }
    }

    method say-what-stands-in-its-way {
        self.row('blocked on:', %!r<blockedOn>) if %!r<blockedOn> ne '';
        # what it said it needs: never granted by asking; each says what a person may do
        my $needs = %!r<evidence><needs> // {};
        for (|@($needs<capabilities> // []), |@($needs<skills> // [])) -> %n {
            self.row('needs:', "{%n<name>}: {%n<why>}");
        }
        for @(%!r<conditions> // []).kv -> $i, %c {
            $!w.say("  {%c<met> ?? glyph('yes') !! glyph('no')} {$i + 1}. {%c<proof>}");
        }
    }

    method say-what-changed {
        my @files = @(%!r<evidence><filesChanged> // []);
        self.row('changed:', @files.join(', ')) if @files;
        # what it was given besides its own directory, and what it left there
        for @(%!r<evidence><resources> // []) -> %e {
            my @c = @(%e<filesChanged> // []);
            my $where = (%e<worktreeOf> // '') ne ''
                ?? "a worktree of {%e<worktreeOf>} in {%e<path>}"
                !! (%e<path> // '').Str;
            my $said = %e<changedThoughReadOnly> ?? "given to read, and changed: {@c.join(', ')}"
                    !! @c ?? "changed {@c.join(', ')}" !! (%e<access> eq 'write' ?? 'nothing changed' !! 'read');
            self.row("{%e<name>}:", "$said; $where");
        }
    }

    method say-the-tool-calls {
        return unless $!verbose;
        for @(%!r<evidence><toolCalls> // []) -> %c {
            my $state = %c<unavailable> ne '' ?? 'not performed' !! (%c<ok> ?? 'ok' !! "exit {%c<exitCode>}");
            self.row('tool:', (%c<tool>, %c<op>, |@(%c<argv> // []), "($state)").grep(* ne '').join(' '));
        }
    }

    method say-the-proposal {
        my %p = (%!r<evidence><proposal> // return);
        self.row('proposal:', "{%p<proposalId>} {%p<status>} ({%p<operation>}) {%p<proposalDigest>}");
        if %p<status> eq 'planned' {
            my $sha = (%p<revision> // {})<sha>; $sha = '' unless $sha ~~ Str;
            self.detail("{%p<service>} -> {%p<target>} at $sha; not run: {@(%p<unperformed> // []).join(', ')}");
        }
        my $note = %!r<evidence><externalAction>.defined
            ?? ((%!r<evidence><externalAction><outcome> // '') eq 'failed'
                ?? "the plan that was approved, executed, and failed (see the receipt's externalAction)"
                !! "the plan that was approved and executed (see the receipt's externalAction)")
            !! 'it is a plan, not an approval, and nothing was deployed';
        self.detail("written to {$!run-dir.add('proposal.json')}; $note");
    }

    # What the run was pinned to, in a line; the reasons are a step away.
    method say-what-it-ran-on {
        my %p = (%!r<plan> // return);
        return unless (%p<modelName> // '') ne '' || (%p<profile> // '') ne '';
        my @climbed = @(%p<escalated> // []);
        my $first = @climbed ?? @climbed[0]<from> !! plan-words(%p);
        self.row('ran on:', $first ~ (@climbed ?? '' !! profile-note(%p)));
        self.row('', "then {.<to>}, from attempt {.<attempt> + 1}: {.<why>}") for @climbed;
        self.say-why-it-ran-on-that(%p) if $!verbose;
    }

    method say-why-it-ran-on-that(%p) {
        my $version = (%p<harnessVersion> // '') ne '' ?? " {bare-version(%p<harnessVersion>)}" !! '';
        self.row('harness:', harness-label(%p<harness>) ~ $version);
        self.row('why:', $_) for @(%p<reasons> // []);
        self.row('set by you:', @(%p<overrides> // []).join(', ')) if @(%p<overrides> // []);
        self.row('not used:', "{.<harness>}: {.<why>}") for @(%p<considered> // []);
    }

    method say-the-cost {
        my $attempts = @(%!r<attempts> // []).elems;
        my $spent = usd-words(%!r<cost><usd>) ~ ', '
                  ~ many-of(%!r<cost><turns>.Int, 'turn') ~ ', '
                  ~ many-of($attempts, 'attempt');
        given %!r<cost><basis> {
            when COST-NONE { self.row('cost:', 'none (no model was used)') if $!verbose }
            when COST-HARNESS { self.row('cost:', "$spent, as the harness reported") }
            when COST-UNREPORTED {
                self.row('cost:', "unknown (a harness ran and reported none), {many-of($attempts, 'attempt')}")
            }
            when '' { self.row('cost:', "$spent; no basis was recorded, so this is unknown, not free") }
            default { self.row('cost:', "$spent ({%!r<cost><basis>})") }
        }
    }

    method say-what-next {
        return if $!invocation eq '';
        $!w.say(next-after-run(%!r,
            :invocation($!invocation),
            :prefix($!prefix),
            :workspace($!workspace),
            :dp-bound((%*ENV<DP_BIN> // '') ne ''),
            :dp-execute((%*ENV<DP_EXECUTE> // '').Str),
        ));
        # the whole transcript is one step away, and the screen says where
        my $verbose-invocation = $!invocation.subst(/ ^ '321 ' /, '321 --verbose ');
        $!w.say("then:  $verbose-invocation   (every event and tool call)") unless $!verbose;
    }
}

sub render-receipt($w, %r, IO::Path $run-dir,
                   Str :$invocation = '', Str :$prefix = '', Str :$workspace = '',
                   Bool :$lead = True, Bool :$verbose = False) {
    ReceiptSaid.new(:$w, :%r, :$run-dir, :$invocation, :$prefix, :$workspace, :$lead, :$verbose).say;
}

#| A run asked for at the terminal, from the words typed to the receipt
#| said: each method is a stage, and a stage that ends the command
#| returns its exit code.
my class RunAtTheTerminal {
    has Env $.env;
    has Global $.g;
    has Str $.name;             #= the agent, as the person typed it
    has @.words;                #= the request, as typed
    has Str $!request;
    has $!cfg;
    has $!agent;
    has $!workspace;
    has $!kind;
    has %!wp;
    has $!want;
    has $!approval-row;
    has $!home;
    has $!run-dir;
    has $!raw-package;
    has $!steering;
    has $!ctx;
    has $!directives;
    has $!signals;
    has $!out;
    has $!shown = 0;            #= the events said on the screen so far
    has $!live;
    has $!sink;
    has %!receipt;
    has $!report;

    method answer(--> Int) {
        self.take-the-request;
        my $ended = self.load-the-agent // self.hand-it-on-if-it-delegates // self.need-a-request
                 // self.build-the-package // self.ask-what-it-wants // self.hold-to-the-project-pins;
        return $ended with $ended;
        self.assume-the-approval;
        $ended = self.make-the-run-folder;
        return $ended with $ended;
        self.say-the-header;
        self.listen-for-steering-and-signals;
        self.choose-how-to-show-it;
        self.run-it;
        self.keep-what-it-left;
        self.say-how-it-ended;
        exit-for(%!receipt<status>);
    }

    method take-the-request {
        $!request = @!words.join(' ').trim;
        # a lone "-" takes the request from standard input, to the end, so a
        # caller can hand over a long prompt without argv or a shell; steering
        # is then off, since stdin has been consumed
        return unless @!words == 1 && @!words[0] eq '-';
        my @lines;
        loop { my $l = $!env.stdin.next; last without $l; @lines.push($l) }
        $!request = @lines.join("\n").trim;
        $!g.non-interactive = True;
    }

    method load-the-agent(--> Int) {
        $!cfg = try trust-of($!env);
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
        my ($loaded, $err) = load-agent-named($!cfg, $!g, $!name);
        with $err {
            $!env.stderr.say("321: $err");
            $!env.stderr.say($!cfg.configured.elems
                ?? next-text('see who is configured here', '321 agents')
                !! next-text('configure an agent first', '321 help trust'));
            return EXIT-DENIED;
        }
        $!agent = $loaded;
        Int;
    }

    # An agent that delegates is not run here: its answer is a plan, which
    # an orchestration of its own checks and runs.
    # A run asked for another kind of answer (--schema) is one run, not a plan.
    method hand-it-on-if-it-delegates(--> Int) {
        return Int unless $!agent.manifest<delegates> ~~ Associative && $!request ne '' && $!g.schema eq '';
        cmd-mission($!env, $!g, ['orchestrate', $!name, |@!words]);
    }

    # Only a name that resolves is asked what it should do; an unknown
    # name was answered above, so no '321 status status' is ever suggested.
    method need-a-request(--> Int) {
        if $!request eq '' {
            $!env.stderr.say("321: what should $!name do? Give the request after the agent name.");
            $!env.stderr.say(next-text('say it in plain words', "321 $!name status"));
            return EXIT-USAGE;
        }
        Int;
    }

    method build-the-package(--> Int) {
        ($!workspace, $!kind) = resolve-workspace($!g.workspace);
        # A package that can never read or write files gets no workspace:
        # whatever repository the terminal happens to be in is not evidence
        # of anything the run did.
        ($!workspace, $!kind) = ('', 'none') unless touches-workspace($!agent.manifest);
        %!wp = (try build-package($!cfg, $!agent, $!g, $!request, $!workspace, $!kind,
                                  home => home-of($!env))) // %();
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-USAGE }

        Int;
    }

    # What the agent asks the runtime for, for this request: read from its
    # own curation and what was recorded here, and from what was set by hand.
    method ask-what-it-wants(--> Int) {
        $!want = try want-for(home-of($!env), $!agent, %!wp, $!g.asked);
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
        Int;
    }

    # What the project pins: a run on another version of the agent or of a
    # skill is refused before anything starts, and told what differs.
    method hold-to-the-project-pins(--> Int) {
        if package-pin-problems(home-of($!env), $!agent, %!wp) -> @differs {
            $!env.stderr.say("{glyph('no')} 321 $!name: $_") for @differs;
            $!env.stderr.say(next-text('see what this project pins beside what is here', '321 trust project'));
            return EXIT-DENIED;
        }
        Int;
    }

    # The CLI invocation is itself the human approval: for an interactive
    # operator `go`, plan first and attach an approval bound to that plan.
    # What was assumed is a row of the header below, never a line above it.
    method assume-the-approval {
        $!approval-row = assume-operator-approval($!env, $!g, $!cfg, $!agent, %!wp, $!request);
    }

    method make-the-run-folder(--> Int) {
        $!home = home-of($!env);
        $!run-dir = $!home.add('runs').add(%!wp<packageId>);
        # the runs directory is made private as a hosted start makes it, so a
        # foreground run under a group-writable umask leaves none a later
        # start must refuse
        try { private-dir($!home.add('runs')); mkdir-p($!run-dir); $!run-dir.chmod(0o700) };
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
        $!raw-package = to-wire('WorkPackage', %!wp);
        try $!run-dir.add('work-package.json').spurt($!raw-package ~ "\n");

        Int;
    }

    # The header a person reads before anything happens.  By default it is
    # the title and the byline, and the rows that are theirs to know about:
    # where the agent may edit and what was approved in their name.  The
    # trust label, the warnings, the grants and how to steer are --verbose.
    # It goes to standard error so a pipe on standard output gets the run
    # alone; on a terminal it is dressed like every other 321 screen.
    method say-the-header {
        my @grants = @(%!wp<capabilities><granted> // []);
        # The title, then a byline: a page says who wrote it, a run says who is
        # answering.  The identity is the publisher's domain and the agent's name;
        # the version stands beside it and is never part of it
        # (identity-outlives-the-model.cli.321.do).  One word says whether the
        # package is signed; the rest of the trust story is --verbose.
        my $version = (%!wp<agent><version> // '').Str;
        my $signed  = $!agent.verified ?? ', signed' !! ', unsigned';
        my $who     = $!agent.id ~ ($version ne '' ?? " $version" !! '') ~ $signed;
        my @header = header($!name, $!request.subst(/\s+/, ' ', :g).trim),
                     byline("{$!agent.manifest<displayName>}, {agent-byline($!agent.manifest)}", $who);
        my @rows;
        my sub row(Str $k, Str $v) { @rows.append(row-lines($k, $v)) }
        if $!g.verbose {
            row('trust:', $!agent.label);
            row('note:', $_) for $!agent.warnings;
        }
        row('workspace:', "$!workspace (git); you commit, the agent only edits") if $!kind eq 'git';
        row('grants:', @grants ?? @grants.join(', ') !! 'none') if $!g.verbose;
        row('approval:', $!approval-row) if $!approval-row.defined;
        $!steering = $!env.interactive && !$!g.non-interactive;
        row('steer:', 'type to steer; /pause, /resume, /stop; Ctrl-C stops') if $!steering && $!g.verbose;
        @header.append('', |@rows) if @rows;    # the rows are their own chunk, when there are any
        my $text = @header.join("\n") ~ "\n\n";
        # in pipeline mode there is no screen to open: the records are the run
        $!env.stderr.print(pretty-on-err() ?? "\n" ~ pretty($text, :on) !! $text) unless $!g.brief;
        air-begun();
    }

    method listen-for-steering-and-signals {
        my $ctx = Cancel.new;
        my $directives = Mailbox.new(:capacity(64));
        if $!steering {
            my $in = $!env.stdin;
            my $pid = %!wp<packageId>;
            start { read-steering($ctx, $in, $directives, $pid) }
        }
        my Mailbox $signals;
        if $!env.signals {
            my $pid = %!wp<packageId>;
            $signals = Mailbox.new(:capacity(8));
            signal(SIGTERM, SIGINT).tap(-> $s {
                $signals.try-send(local-directive($pid, 1 +< 30, DIRECTIVE-STOP, '', "signal {$s.Str}", 'signal'))
            });
        }
        ($!ctx, $!directives, $!signals) = $ctx, $directives, $signals;
    }

    method choose-how-to-show-it {
        $!out = $!env.stdout;
        $!live = Live.new(:w($!out), :width(screen-cols()));
        # What a person sees while it runs: on a terminal, one live line under
        # the header, turning while a step runs, rewritten per event and wiped before the verdict; with
        # --verbose (or DO_321_PROGRESS=1 in a pipe) one line per event, kept;
        # into a pipe otherwise, nothing until the verdict.
        $!sink = self!the-sink-for-this-screen;
    }

    #| Where each event goes: a record, a line kept, the live line, or nowhere.
    method !the-sink-for-this-screen {
        return SinkFunc.new(:f(-> %e { $!out.say(to-wire('RunEvent', %e)) })) if $!g.json-out;
        return SinkFunc.new(:f(-> %e { $!out.say(brief-line(%e<kind>, brief-event-text(%e))) })) if $!g.brief;
        return SinkFunc.new(:f(-> %e { $!shown += render-event($!out, %e) ?? 1 !! 0 }))
            if $!g.verbose || progress-on();
        return SinkFunc.new(:f(-> %e { my $t = brief-event-text(%e); $!live.say($t) if $t ne '' }))
            if pretty-on();
        SinkFunc.new(:f(-> % {}));
    }

    method run-it {
        my ($found, $absent) = resolve-resources(home-of($!env), @(%!wp<resources> // []));
        my $options = Options.new(
            :directives($!directives),
            :signals($!signals),
            :sink($!sink),
            :history-dir($!run-dir.Str),
            :resources(@$found),
            :resource-problems(@$absent),
            :skills-home(home-of($!env)),
            :policy($!cfg.policy),
            :adapter($!g.adapter),
            :package-raw($!raw-package.encode('utf-8')),
            :want($!want),
            :models(models-here(home-of($!env))),
        );
        %!receipt = runner-of($!env).run($!ctx, %!wp, $!agent, $options);
    }

    method keep-what-it-left {
        $!ctx.cancel;
        $!live.stop;
        %!receipt = sign-receipt-if-keyed(%!receipt, home-of($!env));
        # the report before the receipt file, as a hosted run does
        $!report = (try leave-step-report(%!receipt, %!wp, home => home-of($!env))) // '';
        try $!run-dir.add('receipt.json').spurt(to-pretty('RunReceipt', %!receipt) ~ "\n");
        with %!receipt<evidence><proposal> {
            try $!run-dir.add('proposal.json').spurt(to-pretty('DeploymentProposal', $_) ~ "\n")
        }
    }

    method say-how-it-ended {
        if $!g.json-out { $!out.say(to-wire('RunReceipt', %!receipt)); return }
        # the receipt's record, last: the verdict word first, then what a caller
        # comes back for
        if $!g.brief {
            $!out.say(brief-line(
                outcome-of(%!receipt<status>),
                %!wp<packageId>,
                %!receipt<summary> // '',
                $!run-dir.add('receipt.json').Str,
                %!receipt<blockedOn> // '',
            ));
            return;
        }
        my $prefix = '321 ' ~ ($!g.package-dir ne '' ?? "--package-dir {$!g.package-dir} " !! '') ~ $!name;
        my $invocation = $prefix ~ ' ' ~ ($!request.contains("\n") ?? '-' !! $!request);
        # the block opens with air only when a run's lines came before it
        render-receipt($!out, %!receipt, $!run-dir,
            :$invocation,
            :$prefix,
            :workspace($!workspace),
            :lead($!shown > 0),
            :verbose($!g.verbose),
        );
        return if $!report eq '';
        my $report = $!report.subst('local/operation/', '');
        $!out.say(row-lines('report:', "left on {$report}: 321 reports show $report").join("\n"));
    }
}

#| `321 <agent> <request…>`: build a WorkPackage under local policy and
#| run it through exactly the path a delegated package takes.  Nothing
#| here is a blanket approval.
sub cmd-agent(Env $env, Global $g, Str $name, @words --> Int) {
    RunAtTheTerminal.new(:$env, :$g, :$name, :@words).answer;
}
