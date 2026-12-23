# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ClaudeCode;

#| The Claude Code adapter: how 321 starts it, what it may touch, and how
#| what it reports becomes a run's events and outcome.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Run::Tool;
use Do321::Controller;
use Do321::Controller::ClaudeHooks;
use Do321::Harness::Adapter :DEFAULT, :parts;
use Do321::Harness::ClaudeCode::Stream;

#| The tools of Claude Code's own browser integration, as Claude Code
#| 2.1.335 names them, in two lists: what a run granted browser.read is
#| given, to open a page and read it, and what browser.act adds, to
#| act on it.  The pointer and keyboard are one tool with the picture
#| of the page, so a run that only reads has the page's words and no
#| picture.  The page's JavaScript can do whatever a click can, so it
#| is among the acts.
constant CLAUDE-CHROME-READ-TOOLS is export = <
    tabs_context_mcp tabs_create_mcp tabs_close_mcp navigate read_page get_page_text find
    read_console_messages read_network_requests resize_window
>.map({ 'mcp__claude-in-chrome__' ~ $_ }).List;

constant CLAUDE-CHROME-ACT-TOOLS is export = <
    computer form_input javascript_tool
>.map({ 'mcp__claude-in-chrome__' ~ $_ }).List;

constant CLAUDE-CHROME-TOOLS is export = (|CLAUDE-CHROME-READ-TOOLS, |CLAUDE-CHROME-ACT-TOOLS).List;

#| Neutral grants onto Claude Code tool names.  It is the whole policy:
#| under dontAsk anything not listed is denied.
constant CLAUDE-CODE-TOOLS is export = %(
    CAP-REPO-READ,   ['Read', 'Glob', 'Grep'],
    CAP-FILES-READ,  ['Read', 'Glob', 'Grep'],
    CAP-REPO-WRITE,  ['Edit', 'Write'],
    CAP-FILES-WRITE, ['Edit', 'Write'],
    CAP-SHELL-RUN,   ['Bash'],
    CAP-NET-FETCH,   ['WebFetch', 'WebSearch'],
    # Claude in Chrome: its tools for one tab group of the person's
    # browser.  Left out on purpose: the two that send a file from this
    # machine to a site (file_upload, upload_image), which would carry
    # files out under a grant that is not about files; browser_batch,
    # which runs any of the others unlisted; the tools that choose
    # another browser; and the recorder, which captures the whole screen.
    CAP-BROWSER-READ, CLAUDE-CHROME-READ-TOOLS,
    CAP-BROWSER-ACT,  CLAUDE-CHROME-ACT-TOOLS,
);

#| Drives the `claude` CLI in non-interactive print mode.
#|
#| What it enforces and how:
#|   tool_allowlist     --permission-mode dontAsk --allowedTools <mapped grants>
#|   structured_output  --json-schema; the result carries structured_output
#|   turn_limit         --max-turns
#|   spend_limit        --max-budget-usd
#|   timeout            the runner's cancellation plus SIGTERM
#|   event_stream       --output-format stream-json is read line by line
#|   session_continue   --resume <session id> on a later attempt
#|   graceful_stop      SIGTERM, then SIGKILL after a wait
#| What it does not enforce, and says so: repo_scope, network_deny,
#| live_steer, pause.
class ClaudeCode does Adapter is export {
    has Str $.binary = '';           # '' means "claude"; the CLI sets it from DO_321_CLAUDE_BINARY
    has Numeric $.kill-wait = 15;
    has $.stderr;                    # where the harness's stderr is teed; Any discards
    has $.transcript;                # readable transcript of the stream; Any discards
    has %.env;                       # replaces the environment when given (tests)

    method name(--> Str) { 'claude_code' }
    method label(--> Str) { 'Claude Code' }
    method standing(--> Str) { 'supported' }
    method seen-on-harness(--> Hash) {
        # t/51-live-claude repeats these on an installed harness
        %(
            FEAT-NO-STATE,     %( version => '2.1.334', on => '2026-12-02' ),
            FEAT-REPO-SCOPE,   %( version => '2.1.334', on => '2026-12-02' ),
            FEAT-NETWORK-DENY, %( version => '2.1.334', on => '2026-12-02' ),
        )
    }
    method manifest(--> Hash) {
        %(
            providers  => ['anthropic'],
            access     => 'harness',
            sets-model => True,
            efforts    => [<low medium high xhigh max>],
            reports    => %( usd => True, tokens => True ),
            spend-cap  => True,
        )
    }

    method !binary(--> Str) { $!binary ne '' ?? $!binary !! 'claude' }
    #| Where its binary is: a path as given, where it names a file, or
    #| else found on PATH.
    method !where-it-is {
        my $bin = self!binary;
        return on-path($bin) if not $bin.contains('/') and not $bin.contains('\\');
        $bin.IO.f ?? $bin.IO !! IO::Path;
    }
    method executable(--> Str) {
        my $path = self!where-it-is;
        $path.defined ?? $path.Str !! '';
    }
    method command-name(--> Str) { 'claude' }
    method help-argv(--> List) { ('--help',) }
    method flags-used(--> List) {
        <--chrome --no-chrome --print --output-format --json-schema --model --effort --max-budget-usd --max-turns
         --permission-mode --resume --settings --verbose --no-session-persistence --setting-sources --strict-mcp-config>
    }

    method detect(--> Detection) {
        my $bin = self!binary;
        my $path = self!where-it-is;
        return Detection.new(:reason("$bin is not on PATH")) without $path;
        my $p = try run $path.Str, '--version', :out, :err;
        return Detection.new(:available, :version<unknown>) if $! or not $p.defined;
        my $out = $p.out.slurp(:close); $p.err.slurp(:close);
        return Detection.new(:available, :version<unknown>) unless $p.exitcode == 0;
        Detection.new(:available, :version($out.trim));
    }

    method enforcement(--> Hash) {
        %(
            FEAT-TOOL-ALLOWLIST,    True,
            FEAT-STRUCTURED-OUTPUT, True,
            FEAT-TURN-LIMIT,        True,
            FEAT-SPEND-LIMIT,       True,
            FEAT-TIMEOUT,           True,
            FEAT-EVENT-STREAM,      True,
            FEAT-SESSION-CONTINUE,  True,
            FEAT-GRACEFUL-STOP,     True,
            FEAT-NO-STATE,          True,
            FEAT-REPO-SCOPE,        True,
            FEAT-NETWORK-DENY,      True,
            FEAT-LIVE-STEER,        False,
            FEAT-PAUSE,             False,
        );
    }

    #| What Claude Code's sandbox for shell commands needs here, or ''
    #| when it can start.  Without it Claude Code says so and runs the
    #| command unconfined (seen on 2.1.334), so 321 looks for itself.
    #| DO_321_CLAUDE_SANDBOX=on|off says it outright, for tests.
    method sandbox-missing(--> Str) {
        my %e = %!env ?? %!env !! %*ENV;
        given (%e<DO_321_CLAUDE_SANDBOX> // '') {
            when 'on'  { return '' }
            when 'off' { return 'its sandbox is switched off here' }
        }
        return 'it has no sandbox on Windows' if $*DISTRO.is-win;
        return '' if $*KERNEL.name.lc eq 'darwin';
        my @need = <bwrap socat>.grep({ !on-path($_) });
        @need ?? "its sandbox needs {@need.join(' and ')}, not installed here" !! '';
    }
    method lacks(Str $feature --> Str) {
        $feature eq FEAT-REPO-SCOPE | FEAT-NETWORK-DENY ?? self.sandbox-missing !! '';
    }

    method native(--> Hash) {
        # a run through 321 granted browser.read alone opened a page in
        # the person's browser, read it and closed the tab, and its one
        # try at a click was refused; a run granted browser.act as well
        # clicked a link and read the page it reached
        %(
            CAP-BROWSER-READ, %(
                means => 'Claude in Chrome',
                how   => '--chrome',
                tools => CLAUDE-CHROME-READ-TOOLS,
                seen  => %( version => '2.1.336', on => '2026-12-03' ),
            ),
            CAP-BROWSER-ACT, %(
                means => 'Claude in Chrome',
                how   => '--chrome',
                tools => CLAUDE-CHROME-ACT-TOOLS,
                seen  => %( version => '2.1.336', on => '2026-12-03' ),
            ),
        )
    }
    #| Claude in Chrome needs the extension's messaging host registered
    #| with a browser, and a sign-in of the person's own: Claude Code
    #| keeps it off under an API key, whatever it is started with.
    #| DO_321_CLAUDE_CHROME=on|off says it outright, for tests.
    method native-here(Str $capability --> Str) {
        unless $capability eq CAP-BROWSER-READ | CAP-BROWSER-ACT {
            return 'not found: this harness has nothing of its own for it';
        }
        my %e = %!env ?? %!env !! %*ENV;
        given (%e<DO_321_CLAUDE_CHROME> // '') {
            when 'on'  { return '' }
            when 'off' { return 'not found: the Claude in Chrome extension is not registered with a browser here' }
        }
        return 'not supported on Windows Subsystem for Linux' if (%e<WSL_DISTRO_NAME> // '') ne '';
        my $host = 'com.anthropic.claude_code_browser_extension.json';
        my @dirs = self!where-browsers-keep-messaging-hosts;
        if not $*DISTRO.is-win and not @dirs.first({ .add($host).f }) {
            return 'not found: the Claude in Chrome extension is not registered with a browser here '
                ~ '(run claude, then /chrome)';
        }
        if (%e<ANTHROPIC_API_KEY> // '') ne '' or (%e<ANTHROPIC_AUTH_TOKEN> // '') ne '' {
            return 'Claude Code keeps its browser off when it runs on an API key (ANTHROPIC_API_KEY is set); '
                ~ 'it needs the sign-in of /login';
        }
        '';
    }

    #| The directories where the browsers Claude in Chrome works with keep
    #| the messaging hosts they know, on this system; none are looked for
    #| on Windows.
    method !where-browsers-keep-messaging-hosts(--> List) {
        return () if $*DISTRO.is-win;
        if $*KERNEL.name.lc eq 'darwin' {
            my $support = $*HOME.add('Library/Application Support');
            my @browsers = 'Google/Chrome', 'Microsoft Edge', 'BraveSoftware/Brave-Browser', 'Chromium';
            return @browsers.map({ $support.add($_).add('NativeMessagingHosts') }).List;
        }
        my $config = $*HOME.add('.config');
        my @browsers = <google-chrome microsoft-edge BraveSoftware/Brave-Browser chromium>;
        @browsers.map({ $config.add($_).add('NativeMessagingHosts') }).List;
    }
    #| Every grant has a tool here; the browser's are its own, and are
    #| held to only where they can be used.
    method cannot-hold(@grants --> Str) {
        my $cap = (CAP-BROWSER-READ, CAP-BROWSER-ACT).first({ is-in($_, @grants) });
        return '' unless $cap;
        my $why = self.native-here($cap);
        return '' if $why eq '';
        "$cap is granted and its browser cannot be used here: {$why.subst(/^ 'not found: ' /, '')}";
    }

    #| The settings that hold one run, or an empty hash when none are
    #| called for.  The shell runs in Claude Code's sandbox, which must
    #| start or the run does not, and cannot be stepped out of.  Its
    #| network is closed unless the package opens it and the run is not
    #| confined.  A confined run reads the system's own directories, its
    #| workspace, its resources and what policy names, and nothing else of
    #| the machine; the file tools are held to the same directories.
    #| Claude Code reads files with a tool of its own and reports every
    #| call in its event stream, so a run that may read files is given a
    #| skill's folder and told its name and description alone; what it
    #| reads of the folder is seen.  A run granted no reading has no tool
    #| to read it with, and is given the skill whole.
    method skill-mode(@grants --> Hash) {
        if not is-in(CAP-REPO-READ, @grants) and not is-in(CAP-FILES-READ, @grants) {
            return %(
                mode => SKILL-MODE-EAGER,
                why  => 'this run is granted nothing that reads files, so the skill is given whole at the start',
            );
        }
        %(
            mode  => SKILL-MODE-MANAGED,
            reads => ('Read',),
            runs  => ('Bash',),
            why   => "the skill's folder is laid out for the run and each read of it is seen "
                   ~ "in Claude Code's event stream",
        );
    }

    method sandbox-settings(Spec $spec, Str :$tmp = '' --> Hash) {
        my $shell = is-in(CAP-SHELL-RUN, $spec.grants);
        my $closed = effective-network($spec.package) ne NETWORK-OPEN;
        my $has-a-shell-and-no-network = $shell && $closed;
        return %() if not $spec.confined and not $has-a-shell-and-no-network;
        return %() if not $spec.confined and self.sandbox-missing ne '';
        my %s;
        %s<sandbox> = self!its-sandbox($spec, $tmp) if $shell;
        if $spec.confined {
            %s<permissions> = %(
                blockReadsOutsideWorkingDirectories  => True,
                blockWritesOutsideWorkingDirectories => True,
            );
        }
        %s;
    }

    #| The sandbox its shell runs in: it must start, and cannot be stepped
    #| out of.  A confined run's files are held to what it was given, and
    #| a temporary directory of its own is writable.
    method !its-sandbox(Spec $spec, Str $tmp --> Hash) {
        my %fs = $spec.confined ?? self!confined-files($spec, $tmp) !! %();
        %fs<allowWrite> = [$tmp] if $tmp ne '';
        %(
            enabled                  => True,
            failIfUnavailable        => True,
            allowUnsandboxedCommands => False,
            |(%fs ?? (filesystem => %fs) !! ()),
        );
    }

    #| What a confined run's shell may read: the system's own directories,
    #| its workspace, its resources, what policy names, the folders of its
    #| skills and its temporary directory.  What it may not write: the
    #| resources it was not given to change, the skills' folders, and the
    #| workspace when writing is not granted.
    method !confined-files(Spec $spec, Str $tmp --> Hash) {
        my $write = is-in(CAP-REPO-WRITE, $spec.grants) || is-in(CAP-FILES-WRITE, $spec.grants);
        my @skill-dirs = $spec.skills.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED }).map({ .<dir>.Str });
        my @read-only = $spec.resources.grep({ (.<access> // '') ne 'write' || !$write });
        my %fs;
        %fs<denyRead> = ['/'];
        %fs<allowRead> = [
            |<usr bin sbin lib lib64 etc dev proc sys opt run>.map({ "/$_" }),
            |($spec.workspace ne '' ?? ($spec.workspace,) !! ()),
            |$spec.resources.map({ (.<path> // '').Str }).grep(* ne ''),
            |$spec.readable,
            |@skill-dirs,
            |($tmp ne '' ?? ($tmp,) !! ()),
        ].unique.Array;
        my @no-write = |@read-only.map({ (.<path> // '').Str }).grep(* ne ''),
            |@skill-dirs,
            |(!$write && $spec.workspace ne '' ?? ($spec.workspace,) !! ());
        %fs<denyWrite> = @no-write.Array if @no-write;
        %fs;
    }

    #| Claude Code runs hooks at a session's start, around every tool call
    #| and at a turn's end.  A hook before a tool call can refuse it, so
    #| writes, shell commands and any other action that is a tool call can
    #| be intercepted; a hook after one can only comment.  A commit is a
    #| shell command there, so it is caught as one and not at a commit hook
    #| of the harness's own.  Network use from inside a shell command is
    #| invisible to it.  A hook can ask the person at an interactive
    #| session to decide; a headless run has nobody to ask, which is what
    #| headless-controls reports.
    method controls(--> Hash) {
        # The context is told to the model at session start: text reaches it
        # and nothing can be refused there, so that control advises.  It is
        # never reported as interception.
        %( CTRL-AUTHORITATIVE-CONTEXT, STRENGTH-ADVISES, CTRL-PRE-ACTION, STRENGTH-ENFORCES,
           CTRL-PRE-TOOL, STRENGTH-ENFORCES, CTRL-FILESYSTEM-GUARD, STRENGTH-ENFORCES,
           CTRL-SHELL-GUARD, STRENGTH-ENFORCES, CTRL-POST-RUN, STRENGTH-ENFORCES,
           CTRL-HUMAN-APPROVAL, STRENGTH-ENFORCES,
           CTRL-POST-TOOL, STRENGTH-ADVISES, CTRL-POST-ACTION, STRENGTH-ADVISES,
           CTRL-NETWORK-GUARD, STRENGTH-NONE, CTRL-PRE-COMMIT, STRENGTH-NONE, CTRL-POST-COMMIT, STRENGTH-NONE );
    }
    method headless-controls(--> Hash) {
        my %c = self.controls;
        %c{CTRL-HUMAN-APPROVAL} = STRENGTH-NONE;
        %c;
    }
    method can-register-hooks(--> Bool) { True }

    method wiring-path(--> Str) { CLAUDE-SETTINGS }
    method install-controller(IO::Path $workspace, Str $self, Str $controller, @controls --> Str) {
        claude-install($workspace, $self, $controller, @controls);
    }
    method remove-controller(IO::Path $workspace, Str $controller --> Str) { claude-remove($workspace, $controller) }
    method verify-controller(IO::Path $workspace, Str $controller, @controls --> Hash) {
        claude-verify($workspace, $controller, @controls)
    }
    method translate-event(Str $control, %native --> Action) {
        my ($event) = claude-event($control);
        ($event // '') eq 'PreToolUse' || ($event // '') eq 'PostToolUse' ?? claude-action(%native) !! Action;
    }
    method answer(Str $control, Verdict $v, Bool :$headless = False, Str :$strength = STRENGTH-ENFORCES,
                  Str :$controller = 'the controller' --> List) {
        claude-answer($control, $v, :$headless, :$strength, :$controller)
    }
    method final-words(%native --> Str) { claude-last-words((%native<transcript_path> // '').Str) }
    method turn-wrote(%native --> Bool) { claude-turn-may-have-changed((%native<transcript_path> // '').Str) }
    method session-key(%native --> Str) {
        my $id = (%native<session_id> // '') ~~ Str ?? %native<session_id> // '' !! '';
        $id.subst(/ <-[A..Za..z0..9._-]> /, '', :g);
    }

    #| The way it is called, the tools it may use, its browser on or off, and the shape of its answer.
    method !how-it-is-asked(Spec $spec --> List) {
        my @tools = tool-names($spec.grants, CLAUDE-CODE-TOOLS);
        @tools.push('TodoWrite');
        # The prompt goes on stdin (see run): on the command line it is
        # readable by every user of the machine through the process list.
        my @args = '-p', '--output-format', 'stream-json', '--verbose',
            '--permission-mode', 'dontAsk', '--allowedTools', @tools.join(',');
        # Its browser is on only for a run granted it.  Off is said
        # outright: a person may have it on for every session of their
        # own, and that choice was not made for this run.
        my $browser = is-in(CAP-BROWSER-READ, $spec.grants) || is-in(CAP-BROWSER-ACT, $spec.grants);
        @args.push($browser ?? '--chrome' !! '--no-chrome');
        @args.push('--json-schema', $spec.output-schema) if $spec.output-schema ne '';
        @args.List;
    }

    #| The turns and the money it may spend, where the package limits them.
    method !its-limits(Spec $spec --> List) {
        my @args;
        @args.push('--max-turns', ($spec.limits<maxTurns> // 0).Str) if ($spec.limits<maxTurns> // 0) > 0;
        @args.push('--max-budget-usd', sprintf('%.2f', $spec.limits<maxUsd>)) if ($spec.limits<maxUsd> // 0) > 0;
        @args.List;
    }

    #| Nothing, where policy says so; else the session it goes on in.
    method !what-it-keeps(Spec $spec --> List) {
        my @args;
        if $spec.no-state {
            # nothing of the work is saved, and only what the repository
            # holds is loaded: not the person's instructions for every
            # project, their settings, or their MCP servers.  A session
            # that was never saved cannot be taken up again.
            @args.push('--no-session-persistence', '--setting-sources', 'project,local', '--strict-mcp-config');
        }
        elsif $spec.session-ref ne '' { @args.push('--resume', $spec.session-ref) }
        @args.List;
    }

    #| The directories the run was given besides its own: a file names
    #| the directory it is in
    method !where-else-it-may-look(Spec $spec --> List) {
        my @args;
        for $spec.resources -> %r { @args.push('--add-dir', %r<kind> eq 'file' ?? %r<path>.IO.parent.Str !! %r<path>) }
        # the folders of the skills pinned for the run, to read a part at a time
        for $spec.skills.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED }) -> %sk {
            @args.push('--add-dir', %sk<dir>.Str);
        }
        @args.List;
    }

    #| Hooks for this run only: handed to the harness on its command
    #| line, so the caller's settings file is not written.
    method !its-settings(Spec $spec, Str :$tmp = '' --> List) {
        my @args;
        my %settings = self.sandbox-settings($spec, :$tmp);
        if $spec.hook-controls and $spec.hook-self ne '' {
            my $hooks = claude-run-settings($spec.hook-self, $spec.hook-controls);
            my $doc = $hooks ne '' ?? (try parse-json($hooks)) !! Any;
            %settings<hooks> = $doc<hooks> if $doc ~~ Associative and $doc<hooks>.defined;
        }
        @args.push('--settings', encode-json(%settings)) if %settings;
        @args.List;
    }

    #| The pinned plan names the model; a package's own overlay is the
    #| older way and stands only when no plan named one.
    method !its-model(Spec $spec --> List) {
        my @args;
        my $model = $spec.model ne '' ?? $spec.model !! self!model-the-overlay-names($spec.overlay);
        @args.push('--model', $model) if $model ne '';
        @args.push('--effort', $spec.effort) if $spec.effort ne '';
        @args.List;
    }

    #| The model a package's own overlay names, or '' where it names none.
    method !model-the-overlay-names($overlay --> Str) {
        return '' without $overlay;
        my $o = try parse-json($overlay);
        return '' if $! or $o !~~ Associative or $o<model> !~~ Str;
        $o<model>;
    }

    #| The whole invocation, exported so the surface is testable without a
    #| process.
    method args(Spec $spec, Str :$tmp = '' --> List) {
        (
            |self!how-it-is-asked($spec),
            |self!its-limits($spec),
            |self!what-it-keeps($spec),
            |self!where-else-it-may-look($spec),
            |self!its-settings($spec, :$tmp),
            |self!its-model($spec),
        ).List;
    }

    #| A temporary directory of the run's own when its shell is held:
    #| the one Claude Code would use is shared by every session of the
    #| person, in every repository
    method !tmp-of-its-own(Spec $spec --> IO::Path) {
        my $tmp = IO::Path;
        if self.sandbox-settings($spec) {
            $tmp = $*TMPDIR.add("321-claude-tmp-{$*PID}-{now.Num.Int}-{(^1e6).pick}");
            $tmp = (try { $tmp.mkdir(0o700); $tmp }) // IO::Path;
        }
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

    #| What the harness said in its result, copied onto the outcome.  Gives the tokens it used, by kind.
    method !take-what-it-said(Outcome $out, $env --> Hash) {
        my %usage;
        with $env {
            $out.summary = redact(.summary);
            $out.session-ref = .session-ref if .session-ref ne '';
            $out.cost = doc('Cost',
                usd    => .cost-usd,
                turns  => .turns,
                tokens => (([+] .usage.values) // 0),
                basis  => COST-HARNESS,
            );
            %usage = .usage;
            $out.denials = [ |.denials ];
            $out.errors = [ |.errors ];
            $out.conditions = [ |.conditions ];
            $out.delegation = [ |.units ];
            $out.needs = .needs;
            $out.blocked-on = .blocked-on;
        }
        %usage;
    }

    #| Claude Code names a limit it stopped at in the result's
    #| subtype (error_max_turns, error_max_budget_usd): the run ended
    #| there, and the receipt says which limit, and how far it got.
    method !note-the-limit-it-stopped-at(Outcome $out, $env, Spec $spec) {
        my $hit = limit-hit($env.subtype ~ ' ' ~ $env.terminal-reason);
        return without $hit;
        my $turns = $hit eq FEAT-TURN-LIMIT;
        $out.end-reason = $hit;
        $out.stop = %(
            reason  => $hit,
            limit   => $turns ?? ($spec.limits<maxTurns> // 0) !! ($spec.limits<maxUsd> // 0),
            reached => $turns ?? $env.turns !! $env.cost-usd,
        );
    }

    #| How the attempt ended, by the first of these that is so: it was stopped; it left no result and a bad
    #| exit; it stopped to ask; the harness called it an error; nothing to change; no result; done.
    method !say-how-it-ended(Outcome $out, $env, Int $exit, Str $err, Cancel $cancel, Spec $spec) {
        if $cancel.done {
            $out.status = STATUS-STOPPED; $out.end-reason = 'cancelled';
            $out.summary = 'stopped before the harness finished' if $out.summary eq '';
        }
        elsif not $env.defined and $exit != 0 {
            $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
            $out.errors.push("exit $exit: " ~ cap-tail($err, 2048));
        }
        elsif $env.defined and $env.blocked { $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked' }
        elsif $env.defined and $env.is-error {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            self!note-the-limit-it-stopped-at($out, $env, $spec);
            $out.errors.push('the harness stopped: ' ~ $env.terminal-reason)
                if not $out.errors and $env.terminal-reason ne '';
        }
        elsif $env.defined and $env.no-change { $out.status = STATUS-NO-CHANGE; $out.end-reason = 'no_change' }
        elsif not $env.defined {
            $out.status = STATUS-FAILED; $out.end-reason = 'no_result';
            $out.errors.push('the harness exited without a result object');
        }
        else { $out.status = STATUS-COMPLETED; $out.end-reason = 'completed' }
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $start = now;
        my $tmp = self!tmp-of-its-own($spec);
        LEAVE { with $tmp { my $rm = try run 'rm', '-rf', '--', .Str, :err; try $rm.err.slurp(:close) with $rm } }
        my %more = |$spec.hook-env, |($tmp.defined ?? (CLAUDE_CODE_TMPDIR => $tmp.Str) !! ());
        my @argv = self.args($spec, :tmp($tmp.defined ?? $tmp.Str !! ''));
        my $proc = Proc::Async.new(:w, |launch-argv(self!binary, @argv, %!env, %more,
            unset => foreign-keys(self.manifest<providers>)));
        my $consumer = StreamConsumer.new(:transcript($!transcript), :$ctl);
        my $err = '';
        my $lock = Lock.new;
        $proc.stdout.lines.tap(-> $l { $lock.protect({ $consumer.line($l) }) });
        $proc.stderr.tap(-> $s { $err ~= $s; with $!stderr { .print($s) } });
        my $started = try $proc.start(|($spec.workspace ne '' ?? (:cwd($spec.workspace)) !! ()));
        return self!did-not-start($!) if $!;
        $ctl.delivered.('stdin', $spec.prompt);
        try { await $proc.print($spec.prompt); $proc.close-stdin };
        my $exit = self!wait-for-its-end($proc, $started, $cancel);
        my ($env, $session, $said, $model) = $lock.protect({
            ($consumer.envelope, $consumer.session, $consumer.said.join("\n\n"), $consumer.model)
        });
        my $out = Outcome.new(:cost(doc('Cost', basis => COST-UNREPORTED)), :session-ref($session), :$model);
        # What the model said in its messages, not only the short summary
        # field: a controller looks there for what it asked the agent to say.
        $out.final-words = cap-tail($said, 32 * 1024);
        my %usage = self!take-what-it-said($out, $env);
        self!say-how-it-ended($out, $env, $exit, $err, $cancel, $spec);
        $ctl.emit.(EVENT-COST, %(
            usd        => $out.cost<usd>,
            turns      => $out.cost<turns>,
            durationMs => ((now - $start) * 1000).Int,
            |(%usage ?? (tokens => %usage) !! ()),
        ));
        $out;
    }

    #| A harness that did not start.
    method !did-not-start($e --> Outcome) {
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push("claude_code: process did not start: {$e.message}");
        $out;
    }
}
