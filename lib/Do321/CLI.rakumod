# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI;

#| The front door: `321 <agent> <request>` for people and `321 run` for
#| machines, plus the small inspection commands.
#|
#| Reserved first words are RESERVED in Do321::Trust (run, agents, status,
#| help and the rest).  Anything else is an agent alias or a canonical id.  A request
#| is the remaining words joined by single spaces; it becomes the objective
#| of a WorkPackage and is never handed to a shell.

use Do321::Protocol;
use Do321::Trust;
use Do321::CLI::Interactions;
use Do321::Run::Words :parse;     # the parser alone: this module has a run-word of its own
use Do321::CLI::Wire;
use Do321::CLI::Help;
use Do321::Screen::Look;
use Do321::Screen::Catalogue;
use Do321::CLI::Env;
use Do321::CLI::Command::Mission;

#| Run the CLI and return the exit code.
#|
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
    return ('agent', $word, @args.elems, ()) if not is-in($word, RESERVED) and not $word.starts-with('-');
    ($word, '', 0, @args);
}

#| After 'start' or 'steer' the request is the person's own: counted, not
#| kept.  The agent is named on its own; what remains is the options.
my sub words-of-a-run-word(Str $word, @typed --> List) {
    my @args = @typed;
    my $free = 0;
    my $agent = '';
    my %r = parse-run-words($word, @args);
    if not %r<error> and %r<words> ne '' {
        $free = %r<words>.words.elems;
        @args = @args.head(* - $free);
    }
    if $word eq 'start' and (%r<agent> // '') ne '' {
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
        if is-in(@rest[0], RESERVED) and @rest[0] ne 'start' | 'steer';
    # these read no --json of their own: after the command it means what it means before
    if is-in(@rest[0], <agents key trust version>) and is-in('--json', @rest[1 .. *]) {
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

#| The words Mission Control answers: runs that outlive the terminal, and
#| the screen that watches them.
my constant MISSION-WORDS = <tui start stop attach restart steer hold resume host orchestration>;

#| The routine that answers a command word, from the module that holds
#| it.  A module is read when its word is asked for and not before, so
#| 321 starts by reading the one command it was asked and not all of them.
my sub routine-for(Str $word) {
    given $word {
        when 'help'       { require Do321::CLI::Command::Help <&cmd-help>;             &cmd-help }
        when 'version'    { require Do321::CLI::Command::Key <&cmd-version>;           &cmd-version }
        when 'key'        { require Do321::CLI::Command::Key <&cmd-key>;               &cmd-key }
        when 'run'        { require Do321::CLI::Command::Run <&cmd-run>;               &cmd-run }
        when 'agents'     { require Do321::CLI::Command::Agents <&cmd-agents>;         &cmd-agents }
        when 'whois'      { require Do321::CLI::Command::Agents <&cmd-whois>;          &cmd-whois }
        when 'packages'   { require Do321::CLI::Command::Packages <&cmd-packages>;     &cmd-packages }
        when 'trust'      { require Do321::CLI::Command::Trust <&cmd-trust>;           &cmd-trust }
        when 'doctor'     { require Do321::CLI::Command::Doctor <&cmd-doctor>;         &cmd-doctor }
        when 'status'     { require Do321::CLI::Command::Status <&cmd-status>;         &cmd-status }
        when 'log'        { require Do321::CLI::Command::Log <&cmd-log>;               &cmd-log }
        when 'value'      { require Do321::CLI::Command::Value <&cmd-value>;           &cmd-value }
        when 'outcome'    { require Do321::CLI::Command::Value <&cmd-outcome>;         &cmd-outcome }
        when 'lessons'    { require Do321::CLI::Command::Lessons <&cmd-lessons>;       &cmd-lessons }
        when 'operations' { require Do321::CLI::Command::Terrain <&cmd-operations>;    &cmd-operations }
        when 'issuers'    { require Do321::CLI::Command::Terrain <&cmd-issuers>;       &cmd-issuers }
        when 'reports'    { require Do321::CLI::Command::Terrain <&cmd-reports>;       &cmd-reports }
        when 'resources'  { require Do321::CLI::Command::Terrain <&cmd-resources>;     &cmd-resources }
        when 'skills'     { require Do321::CLI::Command::Skills <&cmd-skills>;         &cmd-skills }
        when 'registry'   { require Do321::CLI::Command::Registry <&cmd-registry>;     &cmd-registry }
        when 'record'     { require Do321::CLI::Command::Registry <&cmd-record>;       &cmd-record }
        when 'models'     { require Do321::CLI::Command::Models <&cmd-models>;         &cmd-models }
        when 'choose'     { require Do321::CLI::Command::Models <&cmd-choose>;         &cmd-choose }
        when 'completion' { require Do321::CLI::Command::Upgrade <&cmd-completion>;    &cmd-completion }
        when 'upgrade'    { require Do321::CLI::Command::Upgrade <&cmd-upgrade>;       &cmd-upgrade }
        when 'receipt'    { require Do321::CLI::Command::Receipt <&cmd-receipt>;       &cmd-receipt }
        when 'hooks'      { require Do321::CLI::Command::Hooks <&cmd-hooks>;           &cmd-hooks }
        when 'harness'    { require Do321::CLI::Command::Harness <&cmd-harness>;       &cmd-harness }
        when 'hook'       { require Do321::CLI::Command::Hook <&cmd-hook>;             &cmd-hook }
        when 'commands'   { require Do321::CLI::Command::Commands <&cmd-commands>;     &cmd-commands }
        # A controller by name.  Another controller is one more line here.
        when 'iz4'        { require Do321::CLI::Command::Controller <&cmd-controller>; &cmd-controller }
        default           { Callable }
    }
}

#| The command word a first word means: the help and the version are
#| asked for as options too.
my sub command-word-of(Str $typed --> Str) {
    given $typed {
        when '-h' | '--help' { 'help' }
        when '--version'     { 'version' }
        default              { $typed }
    }
}

#| The command a reserved word names, answered; nothing where the first
#| word is no command, and so an agent's name.
my sub answer-a-command(Env $env, Global $g, @rest --> Int) {
    my $word = command-word-of(@rest[0]);
    return cmd-mission($env, $g, @rest) if is-in($word, MISSION-WORDS);
    my $command = routine-for($word);
    return Int without $command;
    my @after = @rest[1 .. *];
    given $word {
        when 'help' | 'hook' { $command($env, @after) }              # no form to choose: the words alone
        when 'version'       { $command($env, $g) }
        when 'iz4'           { $command($env, $g, 'iz4', @after) }   # the controller is named to its command
        default              { $command($env, $g, @after) }
    }
}

#| The first word is no command, so it names an agent and the rest is
#| what is asked of it.
my sub ask-the-agent(Env $env, Global $g, @rest --> Int) {
    require Do321::CLI::Command::Agent <&cmd-agent>;
    cmd-agent($env, $g, @rest[0], @rest[1 .. *]);
}

#| '321 /review src/' as the words it stands for: an exit code where the
#| slash command answered there and then, and the words otherwise.
my sub words-of-the-slash-command(Env $env, Global $g, @rest --> List) {
    require Do321::CLI::Command::Commands <&slash-to-words>;
    slash-to-words($env, $g, @rest[0].substr(1), @rest[1 .. *].join(' '));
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
    return cmd-mission($env, $g, ['tui']) if not @rest and screen-wanted($env, $g);
    unless @rest { $env.stdout.print(help-index(help-ctx($env))); return EXIT-USAGE }
    @rest = take-the-form-asked-for($g, @rest);
    my $json-is-asked-for = $g.json-out || is-in('--json', @rest);
    return two-forms-were-asked-for($env) if $g.brief and $json-is-asked-for;
    # '321 status --help' is '321 help status'
    return routine-for('help')($env, [@rest[0]]) if is-in(@rest[0], RESERVED) and @rest.grep('--help' | '-h');
    # '321 /review src/': a slash command, as Mission Control takes it
    if @rest[0].starts-with('/') and @rest[0].chars > 1 {
        my ($code, @to) = words-of-the-slash-command($env, $g, @rest);
        return $code if $code.defined;
        @rest = @to;
    }
    answer-a-command($env, $g, @rest) // ask-the-agent($env, $g, @rest);
}
