# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Codex;

#| Drives OpenAI's `codex` CLI non-interactively (`codex exec --json`).
#|
#| What it enforces, and how; checked against codex-cli 0.164.0 on Linux:
#|   network_deny       the sandbox: in read-only and workspace-write a
#|                      command cannot resolve or reach a host (tried with
#|                      `codex sandbox`)
#|   structured_output  --output-schema FILE; the last agent message is
#|                      the document
#|   timeout            the runner's cancellation plus SIGTERM
#|   event_stream       --json is read line by line
#|   session_continue   `codex exec resume <thread>` on a later attempt
#|   graceful_stop      SIGTERM, then SIGKILL after a wait
#|   tool_allowlist     for the grant sets cannot-hold() accepts, by two
#|                      means together.  A permission profile written for
#|                      the run: commands and the patch tool read and
#|                      write the workspace and the resources given, and
#|                      nothing else of the machine is there to read (seen
#|                      on 0.164.0: a file under the home directory, the
#|                      harness's own login and another harness's state
#|                      were not found; a patch outside was rejected).
#|                      And the tools no grant covers taken away: web
#|                      search, apps, browser and computer use, image
#|                      generation, plugins, other agents, and the
#|                      person's own MCP servers (their config is not
#|                      loaded).  Without shell.run the shell goes too.
#|   repo_scope         the same profile
#| What it does not enforce, and says so: turn_limit, spend_limit (it
#| says what it used only when a turn ends), live_steer, pause.
#|
#| It has no network to grant, so a grant set with net.fetch is not held
#| and is refused.  Its view_image tool is held by the profile too (seen:
#| it could not open a file outside the workspace).

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Run::Tool;
use Do321::Harness::Adapter;
use Do321::Harness::Reading;
use Do321::Harness::Words;
use Do321::Words;

#| The sandbox that confines a grant set exactly, or '' when none does.
sub codex-sandbox(@grants --> Str) is export {
    my %g = @grants.map({ $_ => True });
    return '' unless %g{CAP-SHELL-RUN};
    return '' if %g{CAP-NET-FETCH};             # its sandbox has no network to grant
    my @known = CAP-REPO-READ, CAP-REPO-WRITE, CAP-FILES-READ, CAP-FILES-WRITE, CAP-SHELL-RUN, CAP-MODEL-TEXT;
    return '' if %g.keys.grep({ $_ !(elem) @known });
    %g{CAP-REPO-WRITE} || %g{CAP-FILES-WRITE} ?? 'workspace-write' !! 'read-only';
}

#| Why Codex cannot hold an agent to exactly these grants, or ''.
sub codex-cannot-hold(@grants --> Str) is export {
    my %g = @grants.map({ $_ => True });
    return phrase('harness.its-sandbox-has-no-network') if %g{CAP-NET-FETCH};
    my @known = CAP-REPO-READ, CAP-REPO-WRITE, CAP-FILES-READ, CAP-FILES-WRITE, CAP-SHELL-RUN, CAP-MODEL-TEXT;
    if %g.keys.sort.first({ $_ !(elem) @known }) -> $c {
        return phrase('harness.it-has-no-way-to-hold', capability => $c)
    }
    my $files = %g{CAP-REPO-READ} || %g{CAP-REPO-WRITE} || %g{CAP-FILES-READ} || %g{CAP-FILES-WRITE};
    return phrase('harness.it-reads-only-through-its-shell') if $files and not %g{CAP-SHELL-RUN};
    '';
}

my sub toml-str(Str $s --> Str) { '"' ~ $s.subst('\\', '\\\\', :g).subst('"', '\\"', :g) ~ '"' }

#| Where the codex program itself is, which its sandbox must be able to
#| read to start a command: the package it was installed as, or the
#| directory of the file.
sub codex-program-dir(Str $bin --> Str) is export {
    my $f = $bin.contains('/') ?? $bin.IO !! (on-path($bin) // IO::Path);
    return '' without $f;
    $f = (try $f.resolve) // $f;
    ($f.extension eq 'js' && $f.parent.basename eq 'bin' ?? $f.parent.parent !! $f.parent).Str;
}

#| The permission profile for one run, as the -c arguments that define
#| and select it.  What may be read: the paths a command needs to run at
#| all, the program itself, the workspace when reading is granted, and
#| each resource.  What may be written: the workspace when writing is
#| granted, each resource given to change, and a temporary directory of
#| the run's own.  Nothing else, and no network.
sub codex-profile(@grants, @resources, Str :$program-dir = '', Str :$tmp = '', Bool :$workspace = True, :@readable
                  --> List) is export {
    my %g = @grants.map({ $_ => True });
    my $write = so (%g{CAP-REPO-WRITE} || %g{CAP-FILES-WRITE});
    my $read = so ($write || %g{CAP-REPO-READ} || %g{CAP-FILES-READ} || %g{CAP-SHELL-RUN});
    my @fs = '":minimal"="read"';
    @fs.push(toml-str($program-dir) ~ '="read"') if $program-dir ne '';
    @fs.push(toml-str($tmp) ~ '="write"') if $tmp ne '';
    @fs.push(toml-str($_) ~ '="read"') for @readable.grep(* ne '');
    for @resources -> %r {
        my $path = %r<path> // '';
        next if $path eq '';
        @fs.push(toml-str($path) ~ '="' ~ ((%r<access> // '') eq 'write' && $write ?? 'write' !! 'read') ~ '"');
    }
    @fs.push('":workspace_roots"={"."="' ~ ($write ?? 'write' !! 'read') ~ '"}') if $workspace and $read;
    ('-c', 'default_permissions="p321"',
     '-c', 'permissions.p321.filesystem={' ~ @fs.join(',') ~ '}',
     '-c', 'permissions.p321.network={enabled=false}').List;
}

#| The tools no grant covers, taken away for the run.
sub codex-tool-switches(@grants --> List) is export {
    my @off = <apps browser_use computer_use image_generation plugins memories multi_agent multi_agent_v2 goals>;
    @off.append(<shell_tool unified_exec>) unless is-in(CAP-SHELL-RUN, @grants);
    ('-c', 'web_search="disabled"', '-c', 'agents.enabled=false', |@off.map({ |('--disable', $_) })).List;
}

#| A result schema in the form Codex's provider accepts (seen refused
#| otherwise on 0.164.0): every object lists all its properties as
#| required and allows no others.  A property the package left optional
#| stays optional in meaning: it may be null.
sub codex-strict-schema($s) is export {
    return $s.map({ codex-strict-schema($_) }).Array if $s ~~ Positional;
    return $s unless $s ~~ Associative;
    my %o = $s.map({ .key => (.key eq 'properties' && .value ~~ Associative
        ?? %( .value.map({ .key => codex-strict-schema(.value) }) ) !! codex-strict-schema(.value)) });
    return %o unless %o<properties> ~~ Associative;
    my %was = @(%o<required> // []).map({ $_ => True });
    for %o<properties>.keys -> $k {
        next if %was{$k};
        next unless %o<properties>{$k} ~~ Associative;
        %o<properties>{$k} = may-be-null(%o<properties>{$k});
    }
    %o<required> = %o<properties>.keys.sort.Array;
    %o<additionalProperties> = False;
    %o;
}

#| A property the package left optional, as one that is required and may
#| be null: its type and any list of values it allows take null too.
my sub may-be-null($p) {
    my $t = $p<type>;
    my $q = $p;
    if $t ~~ Str { $q = %( |$p, type => [$t, 'null'] ) }
    elsif $t ~~ Positional and not $t.first('null') { $q = %( |$p, type => [|$t, 'null'] ) }
    $q<enum> = [ |$q<enum>, Any ] if $q<enum> ~~ Positional and $t.defined;
    $q;
}

#| The model a Codex thread ran on, as Codex recorded it in the thread's
#| own session file; '' when that file cannot be found or does not say.
#| Codex's --json stream never names the model, so this is the only
#| place it is told.  Only the model is read from the file.
sub codex-thread-model(Str $thread, Str :$home = (%*ENV<CODEX_HOME> // "{%*ENV<HOME> // ''}/.codex")
                       --> Str) is export {
    return '' if $thread eq '' or $thread.contains('/');
    my $sessions = $home.IO.add('sessions');
    return '' unless $sessions.d;
    # A thread is written under the local day it began: look at the last few.
    for (0..2).map({ Date.today - $_ }) -> $d {
        my $dir = $sessions.add(sprintf('%04d/%02d/%02d', $d.year, $d.month, $d.day));
        next unless $dir.d;
        my $file = $dir.dir(test => *.ends-with("-$thread.jsonl")).head or next;
        return model-recorded-in($file);
    }
    '';
}

#| The model a session file records for its turns, or ''.
my sub model-recorded-in($file --> Str) {
    for $file.lines -> $l {
        next unless $l.contains('"turn_context"');
        my $o = try parse-json($l);
        my $m = $o ~~ Associative && $o<payload> ~~ Associative ?? $o<payload><model> !! Any;
        return $m if $m ~~ Str and $m ne '';
    }
    '';
}

#| Reads `codex exec --json`, one line at a time, into 321's events.
class CodexStream is export {
    has Control $.ctl;
    has Str $.thread = '';
    has @.said;                  # the agent's messages, in order
    has Int $.tokens = 0;
    has Int $.turns = 0;
    has Str $.failure = '';      # turn.failed, or a final error
    has Bool $.completed = False;
    has @.notices;

    method !emit(Str $kind, %p) { $!ctl.emit.($kind, %p) with $!ctl }

    method line(Str $line) {
        return if $line.trim eq '';
        my $ev = try parse-json($line);
        return if $! or $ev !~~ Associative;
        given str-of($ev<type>) {
            when 'thread.started' { $!thread = str-of($ev<thread_id>) }
            when 'turn.started'   { $!turns++ }
            when 'turn.completed' {
                $!completed = True;
                self!count-the-tokens($ev<usage>);
            }
            when 'turn.failed' {
                $!failure = str-of(($ev<error> // {})<message>) || phrase('harness.the-turn-failed');
            }
            when 'error' {
                # Codex says when it retries; that is a notice, not the end
                my $m = str-of($ev<message>);
                @!notices.push($m);
                self!emit(EVENT-PROGRESS, %( notice => first-line($m, 160) ));
            }
            when 'item.started' { self!item($ev<item>, :started) }
            when 'item.completed' { self!item($ev<item>) }
        }
    }

    #| The tokens a finished turn used, going in and coming out.
    method !count-the-tokens($u) {
        return unless $u ~~ Associative;
        $!tokens += ($u<input_tokens> // 0).Int + ($u<output_tokens> // 0).Int;
    }

    #| One item of the turn, as it starts or as it completes.  Only a
    #| command is reported as it starts; the rest when they are done.
    method !item($item, Bool :$started = False) {
        return unless $item ~~ Associative;
        my $type = str-of($item<type>);
        if $started {
            self!emit(EVENT-TOOL-CALL, %( tool => 'shell', target => first-line(str-of($item<command>), 60) ))
                if $type eq 'command_execution';
            return;
        }
        given $type {
            when 'command_execution' { self!a-command-ended($item) }
            when 'file_change' {
                my @paths = @($item<changes> // []).grep(Associative).map({ str-of(.<path>).IO.basename });
                self!emit(EVENT-TOOL-CALL, %( tool => 'edit', target => @paths.join(', ') ));
            }
            when 'mcp_tool_call' {
                self!emit(EVENT-TOOL-CALL, %( tool => "{str-of($item<server>)}.{str-of($item<tool>)}", target => '' ));
            }
            when 'web_search' {
                self!emit(EVENT-TOOL-CALL, %( tool => 'web_search', target => first-line(str-of($item<query>), 60) ));
            }
            when 'agent_message' { self!its-words($item) }
            when 'error' {
                self!emit(EVENT-PROGRESS, %( notice => first-line(str-of($item<message>), 160) ));
            }
        }
    }

    #| A command that ended: said only where it failed.
    method !a-command-ended($item) {
        return unless ($item<exit_code> // 0) ~~ Numeric;
        return if ($item<exit_code> // 0) == 0;
        self!emit(EVENT-TOOL-RESULT, %(
            tool     => 'shell',
            ok       => False,
            exitCode => $item<exit_code>,
        ));
    }

    #| What the agent said: kept in order, and said as progress.
    method !its-words($item) {
        my $t = str-of($item<text>).trim;
        return if $t eq '';
        @!said.push($t);
        self!emit(EVENT-PROGRESS, %( text => cap-tail($t, 500) ));
    }
}

class Codex does Adapter is export {
    has Str $.binary = '';           # '' means "codex"; DO_321_CODEX_BINARY sets it
    has Numeric $.kill-wait = 15;
    has $.stderr;
    has %.env;                       # replaces the environment when given (tests)

    method name(--> Str) { 'codex' }
    method label(--> Str) { 'Codex' }
    method note(--> Str) { phrase('harness.what-codex-is') }

    method !binary(--> Str) { $!binary ne '' ?? $!binary !! 'codex' }
    method executable(--> Str) {
        my $bin = self!binary;
        my $path = $bin.contains('/') ?? ($bin.IO.f ?? $bin.IO !! IO::Path) !! on-path($bin);
        $path.defined ?? $path.Str !! '';
    }
    method command-name(--> Str) { 'codex' }
    method help-argv(--> List) { ('exec', '--help') }
    method flags-used(--> List) {
        <--json --model --config --output-schema --skip-git-repo-check --disable --ignore-user-config --add-dir>
    }

    method detect(--> Detection) {
        my $bin = self!binary;
        my $path = $bin.contains('/') ?? ($bin.IO.f ?? $bin.IO !! IO::Path) !! on-path($bin);
        return Detection.new(:reason("$bin is not on PATH")) without $path;
        my $p = try run $path.Str, '--version', :out, :err;
        return Detection.new(:available, :version<unknown>) if $! or not $p.defined;
        my $out = $p.out.slurp(:close); $p.err.slurp(:close);
        my $version = $p.exitcode == 0 ?? $out.trim !! 'unknown';
        # without a login every turn fails at the provider: not available
        my $l = try run $path.Str, 'login', 'status', :out, :err;
        if $l.defined {
            $l.out.slurp(:close); $l.err.slurp(:close);
            return Detection.new(:$version, :reason(phrase('harness.not-logged-in'))) if $l.exitcode != 0;
        }
        Detection.new(:available, :$version);
    }

    method enforcement(--> Hash) {
        %( FEAT-NETWORK-DENY, True, FEAT-STRUCTURED-OUTPUT, True, FEAT-TIMEOUT, True, FEAT-EVENT-STREAM, True,
           FEAT-SESSION-CONTINUE, True, FEAT-GRACEFUL-STOP, True,
           FEAT-TOOL-ALLOWLIST, True, FEAT-REPO-SCOPE, True,
           FEAT-TURN-LIMIT, False, FEAT-SPEND-LIMIT, False, FEAT-LIVE-STEER, False, FEAT-PAUSE, False );
    }

    method standing(--> Str) { 'supported' }
    method seen-on-harness(--> Hash) {
        # a command in read-only and in workspace-write could not resolve a host
        # the profile by t/52 on an installed Codex; the rest by runs through 321:
        # a result document, a session taken up again, a live run stopped
        # with its command, each on a signed receipt
        my @features = FEAT-NETWORK-DENY, FEAT-TOOL-ALLOWLIST, FEAT-REPO-SCOPE, FEAT-STRUCTURED-OUTPUT,
                       FEAT-EVENT-STREAM, FEAT-SESSION-CONTINUE, FEAT-GRACEFUL-STOP;
        %( @features.map({ $_ => %( version => '0.164.0', on => '2026-12-02' ) }) )
    }

    method manifest(--> Hash) {
        # Codex reports tokens and no money, and holds no spend limit itself.
        %(
            providers  => ['openai'],
            access     => 'harness',
            sets-model => True,
            efforts    => [<low medium high>],
            reports    => %( usd => False, tokens => True ),
            spend-cap  => False,
        )
    }

    #| Whether its sandbox holds the agent to exactly these grants.
    method confines(@grants --> Bool) { codex-sandbox(@grants) ne '' }
    method cannot-hold(@grants --> Str) { codex-cannot-hold(@grants) }

    #| The invocation, without a process, so it can be tested.  The prompt
    #| goes on standard input ('-'), never on the command line.
    method args(Spec $spec, Str :$schema-file = '', Str :$tmp = '' --> List) {
        # No sandbox_mode and no --sandbox: either would make Codex set the
        # profile aside.  The person's own config is not loaded: it could
        # set one, and it names MCP servers no grant covers.  Their login
        # is not in that file and still stands.
        my @profile = codex-profile($spec.grants, $spec.resources,
            :program-dir(codex-program-dir(self!binary)),
            :$tmp,
            :workspace($spec.workspace ne ''),
            :readable($spec.readable));
        my @common = '--json', '--ignore-user-config', '-c', 'approval_policy="never"',
                     |@profile,
                     |codex-tool-switches($spec.grants);
        @common.push('--output-schema', $schema-file) if $schema-file ne '';
        @common.push('--skip-git-repo-check') if $spec.workspace eq '' or not $spec.workspace.IO.add('.git').e;
        my $model = $spec.model ne '' ?? $spec.model !! self!model-the-overlay-names($spec.overlay);
        @common.push('--model', $model) if $model ne '';
        @common.push('-c', "model_reasoning_effort=\"{$spec.effort}\"") if $spec.effort ne '';
        $spec.session-ref ne ''
            ?? ('exec', 'resume', |@common, $spec.session-ref, '-').List
            !! ('exec', |@common, '-').List;
    }

    #| The model a package's own overlay names, or '' where it names none:
    #| the older way, standing only when no plan named one.
    method !model-the-overlay-names($overlay --> Str) {
        return '' without $overlay;
        my $o = try parse-json($overlay);
        return '' if $! or $o !~~ Associative or $o<model> !~~ Str;
        $o<model>;
    }

    #| The shape its answer must have, in a file of the run's own, as Codex
    #| wants a shape written; '' where none was asked for.
    method !schema-file-of-its-own(Spec $spec --> Str) {
        return '' if $spec.output-schema eq '';
        my $schema-file = $*TMPDIR.add("321-codex-schema-{$*PID}-{now.Num.Int}-{(^1e6).pick}.json").Str;
        my $strict = try encode-json(codex-strict-schema(parse-json($spec.output-schema)));
        $schema-file.IO.spurt($strict // $spec.output-schema);
        $schema-file.IO.chmod(0o600);
        $schema-file;
    }

    #| A temporary directory of the run's own: the machine's shared one
    #| is not in the profile, and most builds and tests want somewhere
    method !tmp-of-its-own(--> IO::Path) {
        my $tmp = $*TMPDIR.add("321-codex-tmp-{$*PID}-{now.Num.Int}-{(^1e6).pick}");
        $tmp = (try { $tmp.mkdir(0o700); $tmp }) // IO::Path;
        $tmp;
    }

    #| Wait for the harness to end, and end it where the run is stopped first; its exit code.
    method !wait-for-its-end($proc, $started, Cancel $cancel --> Int) {
        my $done = Promise.new;
        start { my $r = try await $started; $done.keep($r // Any) }
        await Promise.anyof($done, $cancel.promise);
        unless $done.status ~~ Kept {
            try $proc.kill(SIGTERM);
            await Promise.anyof($done, Promise.in($!kill-wait));
            try $proc.kill(SIGKILL) unless $done.status ~~ Kept;
            # the wait for the end is the await below: a bare await here would
            # sink the Proc, and a Proc that ended badly throws when sunk
        }
        my $result = await $done;
        my $exit = $result.defined ?? $result.exitcode !! -1;
        $exit;
    }

    #| The last message is the structured result when a schema was asked
    #| for.  Gives it, where its last message is one; else that message's
    #| first line is the summary.
    method !take-its-answer(Outcome $out, $said) {
        my $doc = $said.elems ?? (try parse-json($said.tail)) !! Any;
        if $doc ~~ Associative {
            $out.summary = str-of($doc<summary>);
            $out.blocked-on = str-of($doc<blocked_on>);
            $out.needs = needs-of($doc);
            my @conditions = @($doc<conditions> // []).grep(Associative);
            $out.conditions = [ @conditions.map({ %( met => so .<met>, proof => str-of(.<proof>) ) }) ];
        }
        else { $out.summary = first-line(($said.tail // ''), 300) }
        $doc;
    }

    #| How the attempt ended, by the first of these that is so: it was
    #| stopped; the harness said it failed; its turn never finished; it
    #| stopped to ask; nothing to change; done.
    method !say-how-it-ended(Outcome $out, $doc, Str $failure, $completed, Int $exit, Str $err, Cancel $cancel) {
        if $cancel.done {
            $out.status = STATUS-STOPPED; $out.end-reason = 'cancelled';
            $out.summary = phrase('harness.stopped-before-the-harness-finished') if $out.summary eq '';
        }
        elsif $failure ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push("codex: $failure");
        }
        elsif not $completed {
            $out.status = STATUS-FAILED; $out.end-reason = $exit != 0 ?? 'process_failed' !! 'no_result';
            $out.errors.push($exit != 0 ?? phrase('harness.exited-with', :$exit, its-last-words => cap-tail($err, 2048))
                                        !! phrase('harness.exited-without-finishing-its-turn'));
        }
        elsif $doc ~~ Associative and str-of($doc<status>) eq 'blocked' {
            $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked';
        }
        elsif $doc ~~ Associative and str-of($doc<status>) eq 'no_change' {
            $out.status = STATUS-NO-CHANGE; $out.end-reason = 'no_change';
        }
        else { $out.status = STATUS-COMPLETED; $out.end-reason = 'completed' }
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $start = now;
        my $schema-file = self!schema-file-of-its-own($spec);
        my $tmp = self!tmp-of-its-own;
        LEAVE {
            try $schema-file.IO.unlink if $schema-file ne '';
            with $tmp { my $rm = try run 'rm', '-rf', '--', .Str, :err; try $rm.err.slurp(:close) with $rm }
        }
        my %more = |$spec.hook-env, |($tmp.defined ?? (TMPDIR => $tmp.Str) !! ());
        my @argv = self.args($spec, :$schema-file, :tmp($tmp.defined ?? $tmp.Str !! ''));
        my $proc = Proc::Async.new(:w, |launch-argv(self!binary, @argv, %!env, %more,
            unset => foreign-keys(self.manifest<providers>)));
        my $stream = CodexStream.new(:$ctl);
        my $err = '';
        my $lock = Lock.new;
        $proc.stdout.lines.tap(-> $l { $lock.protect({ $stream.line($l) }) });
        $proc.stderr.tap(-> $s { $err ~= $s; with $!stderr { .print($s) } });
        my $started = try $proc.start(|($spec.workspace ne '' ?? (:cwd($spec.workspace)) !! ()));
        return self!did-not-start($!) if $!;
        $ctl.delivered.('stdin', $spec.prompt);
        try { await $proc.write($spec.prompt.encode); $proc.close-stdin };
        my $exit = self!wait-for-its-end($proc, $started, $cancel);
        my ($thread, $said, $failure, $completed, $tokens, $turns) = $lock.protect({
            ($stream.thread, $stream.said.List, $stream.failure, $stream.completed, $stream.tokens, $stream.turns)
        });
        my $out = self!take-what-it-said($thread, $said, $turns, $tokens);
        my $doc = self!take-its-answer($out, $said);
        self!say-how-it-ended($out, $doc, $failure, $completed, $exit, $err, $cancel);
        $ctl.emit.(EVENT-COST, %(
            turns      => $turns,
            tokens     => $tokens,
            durationMs => ((now - $start) * 1000).Int,
        ));
        $out;
    }

    #| The outcome as far as its stream tells it: the session, the model
    #| the session recorded, its last words and the cost.
    method !take-what-it-said($thread, $said, $turns, $tokens --> Outcome) {
        my $out = Outcome.new(:session-ref($thread));
        # Codex writes its sessions under the home it was given.
        my %e = %!env || %*ENV;
        $out.model = codex-thread-model($thread, home => (%e<CODEX_HOME> // "{%e<HOME> // ''}/.codex"));
        $out.final-words = cap-tail($said.join("\n\n"), 32 * 1024);
        # Codex reports tokens, not money: the cost says so.
        $out.cost = doc('Cost',
            usd    => 0,
            turns  => $turns,
            tokens => $tokens,
            basis  => COST-UNREPORTED,
        );
        $out;
    }

    #| A harness that did not start.
    method !did-not-start($e --> Outcome) {
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push(phrase('harness.process-did-not-start', harness => 'codex', why => $e.message));
        $out;
    }
}
