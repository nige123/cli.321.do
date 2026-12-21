# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP;

#| Drives any agent that speaks the Agent Client Protocol (ACP): JSON-RPC
#| 2.0, one message a line, over the agent's standard input and output.
#| One class serves every such harness; an instance says only its name,
#| its label and the command that starts it as an ACP agent.
#|
#| Checked against the protocol as published at agentclientprotocol.com
#| on 2026-12-02 (protocol version 1): initialize, session/new,
#| session/prompt, session/cancel, session/update and
#| session/request_permission.  321 offers the agent no file or terminal
#| service of its own, so the agent uses its own tools.
#|
#| What it enforces, and how:
#|   structured_output  321 reads the agent's last message itself: it
#|                      must be a JSON document with every field the
#|                      package's schema requires, each of the type the
#|                      schema gives it.  One that is not is asked for
#|                      once more in the same session; then the attempt
#|                      fails.  The model is not constrained to the
#|                      schema as Claude Code's is: the document is
#|                      checked after it is written.
#|   timeout            the runner's cancellation: session/cancel, then
#|                      SIGTERM, then SIGKILL
#|   event_stream       session/update is read as it comes
#|   graceful_stop      session/cancel first, so the agent ends its turn
#| What it does not enforce, and says so: repo_scope, network_deny,
#| turn_limit, spend_limit, session_continue, live_steer, pause.
#|
#| The protocol is not a security boundary.  An agent asks permission
#| for the tools it chooses to ask about; nothing makes it ask.  So the
#| protocol alone never earns tool_allowlist, and a harness with nothing
#| else is never given a package that grants tools.  A harness that can
#| be held to a list of tools by its own configuration says how (`hold`):
#| 321 writes that configuration for the run, from the grants, and only
#| then is tool_allowlist claimed.  The two checks 321 makes in the
#| protocol stay, beside it: a permission request for a tool outside the
#| grants is refused, and a tool seen in use outside the grants ends the
#| attempt as failed.  Those are checks on what the agent showed, not a
#| confinement of what it could do.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Harness::Reading;
use Do321::Harness::Words;
use Do321::Words;

constant ACP-PROTOCOL is export = 1;

#| The grant a kind of tool needs: any one of those listed.  A kind that
#| changes nothing and reaches nothing needs none; one 321 does not know
#| is covered by no grant.
sub acp-kind-grants(Str $kind --> List) is export {
    given $kind {
        when 'read' | 'search'          { (CAP-REPO-READ, CAP-FILES-READ) }
        when 'edit' | 'delete' | 'move' { (CAP-REPO-WRITE, CAP-FILES-WRITE) }
        when 'execute'                  { (CAP-SHELL-RUN,) }
        when 'fetch'                    { (CAP-NET-FETCH,) }
        default                         { () }
    }
}

#| Whether these grants cover a tool of this kind.
sub acp-covered(Str $kind, @grants --> Bool) is export {
    return True if $kind eq 'think' | 'switch_mode';
    so acp-kind-grants($kind).first({ is-in($_, @grants) });
}

#| The grants Gemini CLI has a tool for, as its tools.  Names as its
#| tools reference gives them at 0.72.0.
constant GEMINI-TOOLS is export = %(
    CAP-REPO-READ,   ['read_file', 'read_many_files', 'glob', 'grep_search', 'list_directory'],
    CAP-FILES-READ,  ['read_file', 'read_many_files', 'glob', 'grep_search', 'list_directory'],
    CAP-REPO-WRITE,  ['replace', 'write_file'],
    CAP-FILES-WRITE, ['replace', 'write_file'],
    CAP-SHELL-RUN,   ['run_shell_command'],
    CAP-NET-FETCH,   ['web_fetch'],
);

#| The grants OpenCode has a permission for, as its permissions.  `edit`
#| is its one permission for edit, write and apply_patch.
constant OPENCODE-TOOLS is export = %(
    CAP-REPO-READ,   ['read', 'grep', 'glob', 'list'],
    CAP-FILES-READ,  ['read', 'grep', 'glob', 'list'],
    CAP-REPO-WRITE,  ['edit'],
    CAP-FILES-WRITE, ['edit'],
    CAP-SHELL-RUN,   ['bash'],
    CAP-NET-FETCH,   ['webfetch'],
);

#| The grants GitHub Copilot CLI has a tool for, as its tools.  Names as
#| its command reference gives them at 1.0.119.
constant COPILOT-TOOLS is export = %(
    CAP-REPO-READ,   ['view', 'glob', 'grep'],
    CAP-FILES-READ,  ['view', 'glob', 'grep'],
    CAP-REPO-WRITE,  ['create', 'edit', 'apply_patch'],
    CAP-FILES-WRITE, ['create', 'edit', 'apply_patch'],
    CAP-SHELL-RUN,   ['bash', 'list_bash', 'read_bash', 'stop_bash', 'write_bash'],
    CAP-NET-FETCH,   ['web_fetch'],
);

my sub toml-str(Str $s --> Str) { '"' ~ $s.subst('\\', '\\\\', :g).subst('"', '\\"', :g) ~ '"' }

#| How Gemini CLI is held to these grants for one run: what to add to its
#| command.  A policy file at the admin tier (--admin-policy), which is
#| above anything the person, an extension or the repository has set:
#| it allows the list and denies every other tool, an MCP server's
#| included.  It is written into $dir, which is the run's own.
#|
#| Its other means, a system settings file naming tools.core, is not
#| used: 0.72.0 skips one whose directory root does not own.
sub gemini-hold(@grants, IO::Path $dir, *% --> Hash) is export {
    my @tools = tool-names(@grants, GEMINI-TOOLS);
    my $policy = $dir.add('321.toml');
    my $allow = "[[rule]]\ntoolName = [{@tools.map({ toml-str($_) }).join(', ')}]\n"
        ~ "decision = \"allow\"\npriority = 900\n\n";
    my $deny = "[[rule]]\ntoolName = \"*\"\ndecision = \"deny\"\npriority = 100\n"
        ~ "denyMessage = \"{phrase('harness.no-such-tool-for-this-run')}\"\n";
    $policy.spurt((@tools ?? $allow !! '') ~ $deny);
    %( argv => [ '--admin-policy', $policy.Str ], env => %() );
}

#| Why Gemini CLI's own means would not hold here, or ''.  Its
#| documentation says a policy directory of the machine's replaces the
#| one named on the command line.
sub gemini-lacks(--> Str) is export {
    my $d = '/etc/gemini-cli/policies'.IO;
    ($d.d && (try $d.dir.first({ .extension eq 'toml' })).defined)
        ?? phrase('harness.the-machine-has-policies-of-its-own', directory => $d) !! '';
}

#| How OpenCode is held to these grants for one run.  Its configuration
#| is given whole in the environment (OPENCODE_CONFIG_CONTENT): every
#| permission denied, then those the grants cover allowed.  So that
#| nothing loosens it: the repository's own configuration, agents and
#| plugins are not read (OPENCODE_DISABLE_PROJECT_CONFIG, --pure), the
#| person's configuration directory is replaced by an empty one of the
#| run's own, and Claude Code's skills are not borrowed.  Where it keeps
#| its sign-in is left alone.
sub opencode-hold(@grants, IO::Path $dir, :@providers, Str :$model = '', *% --> Hash) is export {
    my @allow = tool-names(@grants, OPENCODE-TOOLS);
    my $config = $dir.add('config');
    $config.mkdir(0o700);
    # the order is kept and the last rule that matches wins: the denial of everything comes first
    my @rules = '"*":"deny"',
        |@allow.map({ encode-json($_) ~ ':"allow"' }),
        '"todowrite":"allow"',
        '"external_directory":"deny"';
    my $permission = '{' ~ @rules.join(',') ~ '}';
    # only the providers it is signed in to: left alone it also offers
    # hosted models of its own that nobody chose
    my @enabled = @providers.map({ %OPENCODE-PROVIDER-ID{$_} // $_ });
    my $enabled = '[' ~ (@enabled || ('321-no-provider',)).map({ encode-json($_) }).join(',') ~ ']';
    my $configuration = '{"share":"disabled",' ~ opencode-model($model)
        ~ '"enabled_providers":' ~ $enabled
        ~ ',"permission":' ~ $permission
        ~ ',"agent":{"build":{"permission":' ~ $permission ~ '}}}';
    %(
        argv => [ '--pure' ],
        env  => %(
            OPENCODE_CONFIG_CONTENT         => $configuration,
            OPENCODE_DISABLE_PROJECT_CONFIG => '1',
            OPENCODE_DISABLE_CLAUDE_CODE    => '1',
            XDG_CONFIG_HOME                 => $config.Str,
        ),
    );
}

#| The model of one run, as OpenCode's configuration names it; nothing
#| when none was named, and it takes its own.  Its small model, which
#| titles a session, is named the same: left alone it is another model
#| of OpenCode's choosing, billed beside the one asked for.
sub opencode-model(Str $model --> Str) {
    return '' if $model eq '';
    '"model":' ~ encode-json($model) ~ ',"small_model":' ~ encode-json($model) ~ ',';
}

#| A run's model as a harness reaching several providers names it:
#| `provider/model`, by the name the harness has for the provider.  A
#| name already written so is left as it is.
sub held-model($spec --> Str) is export {
    my $model = $spec.model;
    return $model if $model eq '' || $model.contains('/') || $spec.model-provider eq '';
    (%OPENCODE-PROVIDER-ID{$spec.model-provider} // $spec.model-provider) ~ '/' ~ $model;
}

#| How GitHub Copilot CLI is held to these grants for one run: the tools
#| that exist for the model are named when it starts (--available-tools),
#| which its documentation says is fixed for the life of an ACP server.
#| Its built-in MCP servers and the repository's instructions are left
#| out, it is not let ask the person, and it does not update itself
#| mid-run.  Granted no tools it is given a name that is no tool, since
#| an empty list would not be a list.
sub copilot-hold(@grants, IO::Path $dir, *% --> Hash) is export {
    my @tools = tool-names(@grants, COPILOT-TOOLS);
    %(
        argv => [
            '--no-auto-update',
            '--available-tools=' ~ (@tools ?? @tools.join(',') !! '321-no-tools'),
            '--disable-builtin-mcps',
            '--no-custom-instructions',
            '--no-ask-user',
        ],
        env  => %( COPILOT_AUTO_UPDATE => 'false' ),
    );
}

#| The providers OpenCode names differently from 321.
constant %OPENCODE-PROVIDER-ID = %( github => 'github-copilot' );

#| Whose models OpenCode reaches on this machine now: the providers it
#| lists models for, which are those it holds a credential or a key for.
#| It is asked for model names alone; no credential is read.  Its own
#| hosted models are listed whether or not anyone signed in to them, so
#| they count only when their key is in the environment or its own list
#| of sign-ins names them.
sub opencode-reaches(Str $path --> List) is export {
    my $said = said-by($path, 'models');
    return () without $said;
    my %name = %OPENCODE-PROVIDER-ID.antipairs;
    my @listed = $said.lines.map(*.trim).grep(/^ <[a..z0..9_.-]>+ '/' \S/).map({ .split('/')[0] }).unique;
    return () unless @listed;
    my $own = @listed.first('opencode') && opencode-own-signed-in($path);
    @listed.grep({ $_ ne 'opencode' || $own }).map({ %name{$_} // $_ }).sort.List;
}

#| Whether anyone signed in to OpenCode's own hosted models: their key
#| is in the environment, or `opencode auth list` names the sign-in.
#| That list gives names and kinds and never a credential.
sub opencode-own-signed-in(Str $path --> Bool) {
    return True if (%*ENV<OPENCODE_API_KEY> // '') ne '';
    my $said = said-by($path, 'auth', 'list') // '';
    so $said.subst(/ \e '[' <[0..9;]>* 'm' /, '', :g).lines.first(/^ \s* '●' \s+ 'OpenCode' >> /);
}

#| What a command printed, or nothing when it could not be run or failed.
sub said-by(Str $path, *@args --> Str) {
    my $p = try run $path, |@args, :out, :err;
    return Str without $p;
    my $said = $p.out.slurp(:close); $p.err.slurp(:close);
    $p.exitcode == 0 ?? $said !! Str;
}

#| Why OpenCode, installed, still cannot run: it reaches no provider
#| anyone signed it in to.
sub opencode-ready(Str $path --> Str) is export {
    opencode-reaches($path) ?? '' !! phrase('harness.opencode-is-not-signed-in');
}

#| Why a harness with these tools cannot hold a set of grants, or ''.
my sub table-cannot-hold(@grants, %table --> Str) {
    my @known = |%table.keys, CAP-MODEL-TEXT;
    if @grants.sort.first({ $_ !(elem) @known }) -> $c { return phrase('harness.it-has-no-tool-for', capability => $c) }
    '';
}

#| One ACP conversation, as messages in and messages out.  It holds no
#| process: `line` takes what the agent wrote and returns what to write
#| back, so the whole exchange is tested without one.
class ACPTalk is export {
    has Control $.ctl;
    has Str $.cwd = '';
    has Str $.prompt = '';
    has Str $.schema = '';
    has @.grants;
    has Str $.label = phrase('harness.an-agent-with-no-name');

    has Int $!next = 0;
    has %!waiting;               # our request id => what it was
    has Str $.session = '';
    has Str $.stage = 'new';     # new | initialize | session | prompt | done
    has Str $!current = '';      # the message being written
    has @.said;                  # the agent's messages, a turn each
    has Int $.turns = 0;
    has Bool $.asked-again = False;
    has Str $.stop-reason = '';
    has Str $.failure = '';
    has Str $.outside = '';      # a tool seen in use that no grant covers
    has @.denials;
    has @.pending;               # permission requests not yet answered: their ids
    has %!seen;                  # tool calls already reported
    has $.usd;                   # the agent's own figure, when it gives one
    has Str $.agent-name = '';
    has Bool $.cancelled = False;

    method finished(--> Bool) { $!stage eq 'done' }

    method !emit(Str $kind, %p) { $!ctl.emit.($kind, %p) with $!ctl }
    method !request(Str $method, %params, Str $what --> Str) {
        my $id = ++$!next;
        %!waiting{$id} = $what;
        encode-json(%( jsonrpc => '2.0', :$id, :$method, :%params ));
    }
    method !fail(Str $why) { $!failure = $why if $!failure eq ''; $!stage = 'done' }

    #| What opens the conversation.
    method open(--> List) {
        $!stage = 'initialize';
        my %params =
            protocolVersion    => ACP-PROTOCOL,
            clientCapabilities => %(
                fs       => %( readTextFile => False, writeTextFile => False ),
                terminal => False,
            ),
            clientInfo         => %(
                name    => '321',
                title   => '321',
                version => '1',
            );
        (self!request('initialize', %params, phrase('harness.asked-to-initialize')),);
    }

    #| What to send to end the turn in progress: the cancel, and a
    #| 'cancelled' for every permission request still open, as the
    #| protocol requires.
    method cancel(--> List) {
        return () if $!session eq '' || $!cancelled;
        $!cancelled = True;
        my @out = @!pending.map({
            encode-json(%(
                jsonrpc => '2.0',
                id      => $_,
                result  => %( outcome => %( outcome => 'cancelled' ) ),
            ))
        });
        @!pending = ();
        @out.push: encode-json(%(
            jsonrpc => '2.0',
            method  => 'session/cancel',
            params  => %( sessionId => $!session ),
        ));
        @out.List;
    }

    #| One line the agent wrote; what to write back.
    method line(Str $line --> List) {
        return () if $line.trim eq '' || $!stage eq 'done';
        my $m = try parse-json($line);
        # a line that is not a message is the agent's fault and nobody's instruction
        return () if $! || $m !~~ Associative;
        my $has-id = $m<id>:exists;
        my $has-method = $m<method>:exists;
        return self!response($m) if $has-id && !$has-method;
        return self!asked($m) if $has-id;
        self!told($m);
        self!after-told;
    }

    method !response($m --> List) {
        my $what = %!waiting{$m<id>}:delete // return ();
        return self!refused($what, $m<error>) if $m<error> ~~ Associative;
        my %r = $m<result> ~~ Associative ?? %($m<result>) !! %();
        given $what {
            when phrase('harness.asked-to-initialize')     { return self!initialized(%r) }
            when phrase('harness.asked-for-a-new-session') { return self!session-opened(%r) }
            when phrase('harness.asked-the-prompt')        { return self!prompt-answered(%r) }
        }
        ();
    }

    #| The agent refused what was asked: most often because nobody has
    #| signed it in.
    method !refused(Str $what, $error --> List) {
        my $text = str-of($error<message>) || phrase('harness.an-error-with-no-message');
        my $auth = ($error<code> // 0) == -32000 || $text.lc.contains('auth');
        self!fail($auth
            ?? phrase('harness.is-not-signed-in', label => $!label, said => $text)
            !! phrase('harness.refused-what-was-asked', label => $!label, :$what, said => $text));
        ();
    }

    #| The agent is ready, where it speaks this version of the protocol:
    #| a session is asked for next.
    method !initialized(%r --> List) {
        my $v = %r<protocolVersion> // 0;
        if $v != ACP-PROTOCOL {
            self!fail(phrase('harness.speaks-another-version',
                label => $!label, theirs => $v,
                ours => ACP-PROTOCOL));
            return ();
        }
        $!agent-name = str-of((%r<agentInfo> // {})<name>);
        $!stage = 'session';
        (self!request('session/new', %( cwd => $!cwd, mcpServers => [] ), phrase('harness.asked-for-a-new-session')),);
    }

    #| A session is open: the prompt goes next.
    method !session-opened(%r --> List) {
        $!session = str-of(%r<sessionId>);
        if $!session eq '' { self!fail(phrase('harness.opened-no-session', label => $!label)); return () }
        $!stage = 'prompt';
        (self!prompt($!prompt),);
    }

    #| The turn the prompt began is over.
    method !prompt-answered(%r --> List) {
        $!stop-reason = str-of(%r<stopReason>);
        self!close-message;
        self!turn-ended;
    }

    method !prompt(Str $text --> Str) {
        $!turns++;
        my %params =
            sessionId => $!session,
            prompt    => [ %( type => 'text', text => $text ), ];
        self!request('session/prompt', %params, phrase('harness.asked-the-prompt'));
    }

    method !close-message() {
        my $t = $!current.trim;
        $!current = '';
        return if $t eq '';
        @!said.push($t);
        self!emit(EVENT-PROGRESS, %( text => cap-tail($t, 500) ));
    }

    #| The turn ended: the conversation is over, unless the result is not
    #| the document asked for and it has not been asked for again.
    method !turn-ended(--> List) {
        my $nothing-to-check = $!outside ne '' || $!cancelled || $!stop-reason ne 'end_turn' || $!schema eq '';
        if $nothing-to-check { $!stage = 'done'; return () }
        my $problem = result-problem(@!said.tail // '', $!schema);
        if $problem eq '' || $!asked-again { $!stage = 'done'; return () }
        $!asked-again = True;
        self!emit(EVENT-PROGRESS, %( notice => phrase('harness.not-the-document-asking-once-more', :$problem) ));
        (self!prompt(phrase('harness.reply-with-the-document-alone', :$problem, schema => $!schema)),);
    }

    #| The agent asks 321 for something.
    method !asked($m --> List) {
        my $id = $m<id>;
        my %p = $m<params> ~~ Associative ?? %($m<params>) !! %();
        unless str-of($m<method>) eq 'session/request_permission' {
            # 321 offered no file, terminal or other service
            my %error = code => -32601, message => phrase('harness.does-not-provide',
                method => str-of($m<method>));
            return (encode-json(%( jsonrpc => '2.0', :$id, :%error )),);
        }
        my %tool = %p<toolCall> ~~ Associative ?? %(%p<toolCall>) !! %();
        my $kind = str-of(%tool<kind>) || 'other';
        my $title = first-line(str-of(%tool<title>) || $kind, 80);
        my @options = @(%p<options> // []).grep(Associative);
        my $allow = acp-covered($kind, @!grants);
        # one call at a time: never an 'always', which would stop the asking
        my $pick = @options.first({ str-of(.<kind>) eq ($allow ?? 'allow_once' !! 'reject_once') });
        unless $allow {
            my $said = "$kind: $title";
            @!denials.push($said);
            self!emit(EVENT-DENIED, %(
                tool   => $kind,
                target => $title,
                reason => phrase('harness.no-grant-covers-it'),
            ));
        }
        my %outcome = $pick.defined
            ?? %( outcome => 'selected', optionId => $pick<optionId> )
            !! %( outcome => 'cancelled' );
        @!denials.push(phrase('harness.offered-no-way-to-allow-it-once', :$kind, :$title)) if $allow && !$pick.defined;
        my %result = outcome => %outcome;
        (encode-json(%( jsonrpc => '2.0', :$id, :%result )),);
    }

    #| The agent tells 321 something.
    method !told($m) {
        return unless str-of($m<method>) eq 'session/update';
        my $u = ($m<params> // {})<update>;
        return unless $u ~~ Associative;
        given str-of($u<sessionUpdate>) {
            when 'agent_message_chunk'           { self!hear-more-words($u) }
            when 'tool_call' | 'tool_call_update' { self!see-a-tool-at-work($u) }
            when 'usage_update'                  { self!hear-what-it-cost($u) }
        }
    }

    #| More of the message it is writing.
    method !hear-more-words($u) {
        my $c = $u<content>;
        $!current ~= str-of($c<text>) if $c ~~ Associative && str-of($c<type>) eq 'text';
    }

    #| A tool it calls, or news of one: the message before it is over,
    #| the call is reported once, and a failure is said.
    method !see-a-tool-at-work($u) {
        self!close-message;
        my $id = str-of($u<toolCallId>);
        my $status = str-of($u<status>);
        my $first-news = $id ne '' && !%!seen{$id} && (($u<kind>:exists) || ($u<title>:exists));
        self!report-a-tool-call($u, $id, $status) if $first-news;
        self!emit(EVENT-TOOL-RESULT, %( tool => str-of($u<kind>) || 'other', ok => False )) if $status eq 'failed';
    }

    #| A tool call seen for the first time.  One seen at work, or done,
    #| that no grant covers did not ask, or was not held: the first such
    #| is kept, and ends the attempt.
    method !report-a-tool-call($u, Str $id, Str $status) {
        %!seen{$id} = True;
        my $kind = str-of($u<kind>) || 'other';
        my $title = first-line(str-of($u<title>), 60);
        self!emit(EVENT-TOOL-CALL, %( tool => $kind, target => $title ));
        return if $status eq 'pending' || acp-covered($kind, @!grants);
        $!outside = "$kind: $title" if $!outside eq '';
    }

    #| What the session has cost, where the agent says so in dollars.
    method !hear-what-it-cost($u) {
        my $c = $u<cost>;
        $!usd = $c<amount> if $c ~~ Associative && $c<amount> ~~ Numeric && str-of($c<currency>).uc eq 'USD';
    }

    method !after-told(--> List) { $!outside ne '' ?? self.cancel !! () }
}

class ACP does Adapter is export {
    has Str $.id is required;        # its name in 321: how --harness and trust files spell it
    has Str $.title = '';            # how a person reads it
    has Str $.about = '';            # a few words on what it is
    has @.argv is required;          # the command that starts it as an ACP agent, then its arguments
    has Str $.model-flag = '';       # the argument that names a model for one run, '' when it has none
    has Bool $.model-held = False;   # its model for one run is named in what holds it, not by an argument
    # features seen to hold on the harness itself: feature => %( version, on )
    has %.seen;
    method seen-on-harness(--> Hash) { %!seen }
    has @.providers;                 # whose models it reaches, when that is one provider
    has Str $.binary = '';           # replaces the command (tests, or a pinned path)
    has @.prefix;                    # arguments before the agent's own (tests)
    has Numeric $.kill-wait = 15;
    has $.stderr;
    has %.env;                       # replaces the environment when given (tests)
    # how its own configuration holds it to a set of grants:
    # (@grants, IO::Path $dir, :@providers, :$model) --> %( argv, env )
    has &.hold;
    has %.tools;                     # the grants it has a tool for, when it can be held
    has &.ready;                     # why it is installed and still cannot run, or '': ($path) --> Str
    has @.hold-flags;                # the arguments that means adds, for the check against its --help
    has &.lacking;                   # why that means would not hold on this machine now, or ''
    has &.reaches;                   # whose models it reaches when that follows its sign-in: ($path) --> List
    has $!reached;

    #| Whose models it reaches: the one provider it is made for, or those
    #| it is signed in to on this machine, asked once.
    method reached(--> List) {
        return @!providers.List if @!providers || !&!reaches.defined;
        $!reached //= do { my $path = self.executable; $path ne '' ?? &!reaches($path).List !! () };
    }

    method name(--> Str) { $!id }
    method label(--> Str) { $!title ne '' ?? $!title !! $!id }
    method note(--> Str) {
        return $!about if $!about ne '';
        phrase((&!hold.defined)
            ?? 'harness.through-the-agent-client-protocol.held'
            !! 'harness.through-the-agent-client-protocol.not-held');
    }

    method !bin(--> Str) { $!binary ne '' ?? $!binary !! @!argv[0] }
    method executable(--> Str) {
        my $bin = self!bin;
        my $path = $bin.contains('/') ?? ($bin.IO.f ?? $bin.IO !! IO::Path) !! on-path($bin);
        $path.defined ?? $path.Str !! '';
    }
    method command-name(--> Str) { @!argv[0] }
    method help-argv(--> List) { ('--help',) }
    method flags-used(--> List) {
        (|@!argv[1 .. *].grep(*.starts-with('-')), |($!model-flag ne '' ?? ($!model-flag,) !! ()), |@!hold-flags).List
    }

    method detect(--> Detection) {
        my $path = self.executable;
        return Detection.new(:reason("{self!bin} is not on PATH")) if $path eq '';
        return Detection.new(:available, :version<unknown>) if @!prefix;
        my $p = try run $path, '--version', :out, :err;
        return Detection.new(:available, :version<unknown>) if $! || !$p.defined;
        my $out = $p.out.slurp(:close); $p.err.slurp(:close);
        my $version = $p.exitcode == 0 && $out.trim ne '' ?? first-line($out.trim, 80) !! 'unknown';
        my $why = &!ready.defined ?? &!ready($path) !! '';
        return Detection.new(:$version, :reason($why)) if $why ne '';
        Detection.new(:available, :$version);
    }

    method enforcement(--> Hash) {
        my @held = FEAT-STRUCTURED-OUTPUT, FEAT-TIMEOUT, FEAT-EVENT-STREAM, FEAT-GRACEFUL-STOP;
        @held.push(FEAT-TOOL-ALLOWLIST) if &!hold.defined;
        my %yes = @held.map({ $_ => True });
        %( features().map({ $_ => so %yes{$_} }) );
    }
    method cannot-hold(@grants --> Str) { &!hold.defined ?? table-cannot-hold(@grants, %!tools) !! '' }
    method lacks(Str $feature --> Str) { $feature eq FEAT-TOOL-ALLOWLIST && &!lacking.defined ?? &!lacking() !! '' }

    method via(--> Str) { 'acp' }
    # the result document is read and checked by 321 after it is written
    method enforced-by(--> Hash) { %( FEAT-STRUCTURED-OUTPUT, '321' ) }

    method manifest(--> Hash) {
        # The protocol carries a session's cost when the agent chooses to
        # say it, and no count of tokens spent: neither is promised.
        %(
            providers  => [ |self.reached ],
            access     => 'harness',
            sets-model => ($!model-flag ne '' || $!model-held),
            efforts    => [],
            reports    => %( usd => False, tokens => False ),
            spend-cap  => False,
        )
    }

    #| The harness's own configuration for this run, in a directory of the
    #| run's own: the directory and what holds the harness there, or, where
    #| it could not be written, the outcome of a run never started.
    method !hold-it-for-this-run(Spec $spec --> List) {
        return (IO::Path, %()) unless &!hold.defined;
        my $dir = $*TMPDIR.add("321-{$!id}-{$*PID}-{now.Num.Int}-{(^1e6).pick}");
        my %held = (try {
            $dir.mkdir(0o700);
            &!hold($spec.grants, $dir, :providers(self.reached), :model(held-model($spec)))
        }) // %();
        return ($dir, %held) if %held;
        # never run unheld what was placed here because it would be held
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push($!
            ?? phrase('harness.its-configuration-could-not-be-written.why', harness => self.name, why => $!.message)
            !! phrase('harness.its-configuration-could-not-be-written', harness => self.name));
        with $dir { my $rm = try run 'rm', '-rf', '--', .Str, :err; try $rm.err.slurp(:close) with $rm }
        ($dir, $out);
    }

    #| A harness that did not start.
    method !did-not-start($e --> Outcome) {
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push(phrase('harness.process-did-not-start', harness => self.name, why => $e.message));
        $out;
    }

    #| Wait for the conversation to be over and the harness to leave; ask
    #| it to stop, then end it, where the run is stopped first.  Gives its
    #| exit code.
    method !wait-for-its-end($proc, $started, Promise $over, Cancel $cancel, &ask-it-to-stop --> Int) {
        my $done = Promise.new;
        start { my $r = try await $started; $done.keep($r // Any) }
        await Promise.anyof($over, $done, $cancel.promise);
        # a stop is asked for in the protocol's own words first, so the agent ends its turn
        if $cancel.done && $done.status !~~ Kept {
            ask-it-to-stop();
            await Promise.anyof($over, $done, Promise.in($!kill-wait));
        }
        unless $done.status ~~ Kept {
            # the conversation is over: closing its input is how an agent is told to leave
            try $proc.close-stdin;
            await Promise.anyof($done, Promise.in(2));
            try $proc.kill(SIGTERM) unless $done.status ~~ Kept;
            await Promise.anyof($done, Promise.in($!kill-wait));
            try $proc.kill(SIGKILL) unless $done.status ~~ Kept;
        }
        my $result = await $done;
        my $exit = $result.defined ?? $result.exitcode !! -1;
        $exit;
    }

    #| What the agent said, the tools it was refused, and what it cost, on a fresh outcome.
    method !take-what-it-said($said, $denials, $turns, $usd --> Outcome) {
        # no session is handed on: whether one can be taken up again is the
        # agent's to say, and is not claimed
        my $out = Outcome.new;
        $out.final-words = cap-tail($said.join("\n\n"), 32 * 1024);
        $out.denials = [ |$denials ];
        # Money is the agent's own figure or it is unreported: never a guess.
        my $reported = $usd.defined;
        $out.cost = doc('Cost',
            usd    => $reported ?? $usd !! 0,
            turns  => $turns,
            tokens => 0,
            basis  => $reported ?? COST-HARNESS !! COST-UNREPORTED,
        );
        $out;
    }

    #| Its last message, as the answer in the shape asked for where it is
    #| one; else that message's first line is the summary.  Gives the
    #| answer and what is wrong with it.
    method !take-its-answer(Outcome $out, $said, Spec $spec --> List) {
        my $last = $said.tail // '';
        my $problem = $spec.output-schema ne '' ?? result-problem($last, $spec.output-schema) !! '';
        my $doc = try parse-json($last.trim);
        if $doc ~~ Associative && $problem eq '' {
            $out.summary = str-of($doc<summary>);
            $out.blocked-on = str-of($doc<blocked_on>);
            my @conditions = @($doc<conditions> // []).grep(Associative);
            $out.conditions = [ @conditions.map({ %( met => so .<met>, proof => str-of(.<proof>) ) }) ];
        }
        else { $out.summary = first-line($last, 300) }
        ($doc, $problem);
    }

    #| How the attempt ended, by the first of these that is so: it used a
    #| tool no grant covers; it was stopped; the harness said it failed; it
    #| left before its turn finished; the turn ended other than as
    #| finished; it gave no answer in the shape asked for; it stopped to
    #| ask; nothing to change; done.
    method !say-how-it-ended(Outcome $out, $doc, Str $problem, Str $outside, Cancel $cancel, Str $failure, $finished,
                             Str $stop, Int $exit, Str $err) {
        if $outside ne '' {
            # before a stop of 321's own making is read as the person's
            $out.status = STATUS-FAILED; $out.end-reason = 'outside_grants';
            $out.errors.push(phrase('harness.used-a-tool-no-grant-covers', harness => self.name, tool => $outside));
        }
        elsif $cancel.done {
            $out.status = STATUS-STOPPED; $out.end-reason = 'cancelled';
            $out.summary = phrase('harness.stopped-before-the-harness-finished') if $out.summary eq '';
        }
        elsif $failure ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push("{self.name}: $failure");
        }
        elsif !$finished {
            $out.status = STATUS-FAILED; $out.end-reason = $exit != 0 ?? 'process_failed' !! 'no_result';
            $out.errors.push($exit != 0 ?? phrase('harness.exited-with', :$exit, its-last-words => cap-tail($err, 2048))
                                        !! phrase('harness.left-before-finishing-its-turn'));
        }
        elsif $stop ne 'end_turn' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push(the-turn-ended-otherwise(self.name, $stop));
        }
        elsif $problem ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'no_result';
            $out.errors.push(phrase('harness.no-result-document.asked-twice', harness => self.name, :$problem));
        }
        elsif $doc ~~ Associative && str-of($doc<status>) eq 'blocked' {
            $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked';
        }
        elsif $doc ~~ Associative && str-of($doc<status>) eq 'no_change' {
            $out.status = STATUS-NO-CHANGE; $out.end-reason = 'no_change';
        }
        else { $out.status = STATUS-COMPLETED; $out.end-reason = 'completed' }
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $start = now;
        my $talk = self!conversation-for($spec, $ctl);
        my ($dir, $held) = self!hold-it-for-this-run($spec);
        return $held if $held ~~ Outcome;
        LEAVE { with $dir { my $rm = try run 'rm', '-rf', '--', .Str, :err; try $rm.err.slurp(:close) with $rm } }
        my %more = |$spec.hook-env, |%($held<env> // {});
        my $proc = Proc::Async.new(:w, |launch-argv(self!bin, self!argv-for($spec, $held), %!env, %more,
            # one that does not say whose models it reaches is left the keys it may need
            unset => (self.reached ?? foreign-keys(self.reached) !! ())));
        my $err = '';
        my $lock = Lock.new;
        my $over = Promise.new;
        my sub send(@lines) { for @lines -> $l { $ctl.delivered.('acp', $l ~ "\n"); try $proc.print($l ~ "\n") } }
        $proc.stdout.lines.tap(-> $l {
            $lock.protect({
                send($talk.line($l));
                $over.keep(True) if $talk.finished && $over.status ~~ Planned;
            });
        });
        # An ACP agent's standard output is the protocol, so its standard
        # error is its log: kept for the run's errors when it fails, never
        # printed under the screen while it works.
        $proc.stderr.tap(-> $s { $err ~= $s });
        my $started = try $proc.start(|($spec.workspace ne '' ?? (:cwd($spec.workspace)) !! ()));
        return self!did-not-start($!) if $!;
        $lock.protect({ send($talk.open) });
        my $exit = self!wait-for-its-end($proc, $started, $over, $cancel, -> { $lock.protect({ send($talk.cancel) }) });
        my ($session, $said, $failure, $finished, $stop, $outside, $denials, $turns, $usd) = $lock.protect({
            ($talk.session, $talk.said.List, $talk.failure, $talk.finished, $talk.stop-reason, $talk.outside,
             $talk.denials.List, $talk.turns, $talk.usd)
        });
        my $out = self!take-what-it-said($said, $denials, $turns, $usd);
        my ($doc, $problem) = self!take-its-answer($out, $said, $spec);
        self!say-how-it-ended($out, $doc, $problem, $outside, $cancel, $failure, $finished, $stop, $exit, $err);
        self!say-what-it-cost($ctl, $turns, $usd, $start);
        $out;
    }

    #| The run's cost as the agent gave it, and how long it took.  The
    #| protocol counts no tokens, and the money is there only where the
    #| agent said it.
    method !say-what-it-cost(Control $ctl, $turns, $usd, $start) {
        $ctl.emit.(EVENT-COST, %(
            turns      => $turns,
            tokens     => 0,
            durationMs => ((now - $start) * 1000).Int,
            |($usd.defined ?? (:$usd) !! ()),
        ));
    }

    #| The conversation this run will have with the agent.
    method !conversation-for(Spec $spec, Control $ctl --> ACPTalk) {
        ACPTalk.new(
            :$ctl,
            :cwd($spec.workspace ne '' ?? $spec.workspace !! $*CWD.Str),
            :prompt($spec.prompt),
            :schema($spec.output-schema),
            :grants($spec.grants),
            :label(self.label),
        );
    }

    #| Its arguments for this run: its own, what holds it to the grants,
    #| and the model asked for where it takes one by argument.
    method !argv-for(Spec $spec, $held) {
        my @model = $!model-flag ne '' && $spec.model ne '' ?? ($!model-flag, $spec.model) !! ();
        [ |@!prefix, |@!argv[1 .. *], |@($held<argv> // []), |@model ];
    }
}

#| The harnesses 321 drives through the protocol, each by the command
#| its own documentation gives for starting it as an ACP agent.
#| DO_321_GEMINI_BINARY, DO_321_OPENCODE_BINARY and DO_321_COPILOT_BINARY
#| name the executables,
#| as their fellows do for Claude Code and Codex: an isolated run, or a
#| test that must not reach the one installed.
sub acp-harnesses($stderr --> List) is export {
    (gemini-through-acp($stderr), opencode-through-acp($stderr), copilot-through-acp($stderr));
}

#| Gemini CLI, held by a policy file of its own.
my sub gemini-through-acp($stderr --> ACP) {
    ACP.new(
        :id<gemini>,
        :title('Gemini CLI'),
        :argv(<gemini --acp>),
        :model-flag<--model>,
        :providers(['google']),
        # a run through 321: the session, the stream, and the result document asked for again and given
        :seen(%(
            FEAT-STRUCTURED-OUTPUT, %( version => '0.72.0', on => '2026-12-02' ),
            FEAT-EVENT-STREAM,      %( version => '0.72.0', on => '2026-12-02' ),
            # granted reading only, its tools for writing and for commands were not there to call
            FEAT-TOOL-ALLOWLIST,    %( version => '0.72.0', on => '2026-12-03' ),
        )),
        :binary(%*ENV<DO_321_GEMINI_BINARY> // ''),
        :$stderr,
        :hold(&gemini-hold),
        :hold-flags(['--admin-policy']),
        :tools(GEMINI-TOOLS),
        :lacking(&gemini-lacks),
    );
}

#| OpenCode, held by the configuration it is given, with the model named there.
my sub opencode-through-acp($stderr --> ACP) {
    ACP.new(
        :id<opencode>,
        :title('OpenCode'),
        :argv(<opencode acp>),
        :binary(%*ENV<DO_321_OPENCODE_BINARY> // ''),
        :$stderr,
        # a run through 321: granted reading only it had no tool to write or run with; granted more it mended a test
        :seen(%(
            FEAT-TOOL-ALLOWLIST,    %( version => '1.19.6', on => '2026-12-06' ),
            FEAT-STRUCTURED-OUTPUT, %( version => '1.19.6', on => '2026-12-06' ),
            FEAT-EVENT-STREAM,      %( version => '1.19.6', on => '2026-12-06' ),
        )),
        :hold(&opencode-hold),
        :hold-flags(['--pure']),
        :model-held,
        :ready(&opencode-ready),
        :reaches(&opencode-reaches),
        :tools(OPENCODE-TOOLS),
    );
}

#| GitHub Copilot CLI, held by the flags it is started with.
my sub copilot-through-acp($stderr --> ACP) {
    ACP.new(
        :id<copilot>,
        :title('Copilot CLI'),
        :argv(<copilot --acp --stdio>),
        :model-flag<--model>,
        :providers(['github']),
        :about(phrase('harness.what-copilot-is')),
        # a run through 321: granted reading only it had no tool to write or run with; granted more it mended a test
        :seen(%(
            FEAT-TOOL-ALLOWLIST,    %( version => '1.0.119', on => '2026-12-03' ),
            FEAT-STRUCTURED-OUTPUT, %( version => '1.0.119', on => '2026-12-03' ),
            FEAT-EVENT-STREAM,      %( version => '1.0.119', on => '2026-12-03' ),
        )),
        :binary(%*ENV<DO_321_COPILOT_BINARY> // ''),
        :$stderr,
        :hold(&copilot-hold),
        :hold-flags(<--no-auto-update --available-tools --disable-builtin-mcps --no-custom-instructions --no-ask-user>),
        :tools(COPILOT-TOOLS),
    );
}
