unit module Do321::Acp;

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
#| What it does not enforce, and says so: tool_allowlist, repo_scope,
#| network_deny, turn_limit, spend_limit, session_continue, live_steer,
#| pause.
#|
#| The protocol is not a security boundary.  An agent asks permission
#| for the tools it chooses to ask about; nothing makes it ask.  So a
#| package that grants tools is never placed here.  What 321 does do is
#| the two checks it can: a permission request for a tool outside the
#| grants is refused, and a tool seen in use outside the grants ends the
#| attempt as failed.  Those are checks on what the agent showed, not a
#| confinement of what it could do.

use Do321::JSON;
use Do321::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Adapter;

constant ACP-PROTOCOL is export = 1;

my sub str-of($v --> Str) { $v ~~ Str ?? $v !! '' }
my sub first-line(Str $s, Int $max --> Str) {
    my $l = $s.contains("\n") ?? $s.substr(0, $s.index("\n")) !! $s;
    $l.chars > $max ?? $l.substr(0, $max) ~ '…' !! $l;
}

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

#| Why a text is not the result document a schema asks for, or '' when it
#| is.  The schema's own top level is what is checked: each required
#| field present, each field it types of that type.
sub result-problem(Str $text, Str $schema --> Str) is export {
    my $doc = try parse-json($text.trim);
    return 'the last message is not a JSON document' unless $doc ~~ Associative;
    my $s = $schema ne '' ?? (try parse-json($schema)) !! Any;
    return '' unless $s ~~ Associative;
    for @($s<required> // []) -> $k { return "the document has no '$k'" unless $doc{$k}:exists }
    my %p = ($s<properties> // {}) ~~ Associative ?? %($s<properties>) !! %();
    for %p.kv -> $k, $def {
        next unless ($doc{$k}:exists) && $def ~~ Associative && $def<type> ~~ Str;
        my $v = $doc{$k};
        my $ok = do given $def<type> {
            when 'string'  { $v ~~ Str }
            when 'array'   { $v ~~ Positional }
            when 'object'  { $v ~~ Associative }
            when 'boolean' { $v ~~ Bool }
            when 'number' | 'integer' { $v ~~ Numeric && $v !~~ Bool }
            default { True }
        };
        return "'$k' is not {$def<type> eq 'array' | 'object' | 'integer' ?? 'an' !! 'a'} {$def<type>}" unless $ok;
        return "'$k' is none of the values the schema allows" if $def<enum> ~~ Positional && !$def<enum>.first({ $_ eqv $v });
    }
    '';
}

#| One ACP conversation, as messages in and messages out.  It holds no
#| process: `line` takes what the agent wrote and returns what to write
#| back, so the whole exchange is tested without one.
class AcpTalk is export {
    has Control $.ctl;
    has Str $.cwd = '';
    has Str $.prompt = '';
    has Str $.schema = '';
    has @.grants;
    has Str $.label = 'the agent';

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
        (self!request('initialize', %(
            protocolVersion => ACP-PROTOCOL,
            clientCapabilities => %( fs => %( readTextFile => False, writeTextFile => False ), terminal => False ),
            clientInfo => %( name => '321', title => '321', version => '1' ) ), 'initialize'),);
    }

    #| What to send to end the turn in progress: the cancel, and a
    #| 'cancelled' for every permission request still open, as the
    #| protocol requires.
    method cancel(--> List) {
        return () if $!session eq '' || $!cancelled;
        $!cancelled = True;
        my @out = @!pending.map({ encode-json(%( jsonrpc => '2.0', id => $_, result => %( outcome => %( outcome => 'cancelled' ) ) )) });
        @!pending = ();
        @out.push: encode-json(%( jsonrpc => '2.0', method => 'session/cancel', params => %( sessionId => $!session ) ));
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
        if $m<error> ~~ Associative {
            my $text = str-of($m<error><message>) || 'an error with no message';
            my $auth = ($m<error><code> // 0) == -32000 || $text.lc.contains('auth');
            self!fail($auth ?? "$!label is not signed in ($text); sign in with $!label itself, then run this again"
                            !! "$!label refused $what: $text");
            return ();
        }
        my %r = $m<result> ~~ Associative ?? %($m<result>) !! %();
        given $what {
            when 'initialize' {
                my $v = %r<protocolVersion> // 0;
                if $v != ACP-PROTOCOL { self!fail("$!label speaks version $v of the protocol and this 321 speaks {ACP-PROTOCOL}"); return () }
                $!agent-name = str-of((%r<agentInfo> // {})<name>);
                $!stage = 'session';
                return (self!request('session/new', %( cwd => $!cwd, mcpServers => [] ), 'a new session'),);
            }
            when 'a new session' {
                $!session = str-of(%r<sessionId>);
                if $!session eq '' { self!fail("$!label opened no session"); return () }
                $!stage = 'prompt';
                return (self!prompt($!prompt),);
            }
            when 'the prompt' {
                $!stop-reason = str-of(%r<stopReason>);
                self!close-message;
                return self!turn-ended;
            }
        }
        ();
    }

    method !prompt(Str $text --> Str) {
        $!turns++;
        self!request('session/prompt', %( sessionId => $!session, prompt => [ %( type => 'text', text => $text ), ] ), 'the prompt');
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
        if $!outside ne '' || $!cancelled || $!stop-reason ne 'end_turn' || $!schema eq '' { $!stage = 'done'; return () }
        my $problem = result-problem(@!said.tail // '', $!schema);
        if $problem eq '' || $!asked-again { $!stage = 'done'; return () }
        $!asked-again = True;
        self!emit(EVENT-PROGRESS, %( notice => "the result was not the document asked for ($problem); asking once more" ));
        (self!prompt("Your last message was not the result document: $problem. Reply with the JSON document alone, nothing before or after it, in this shape:\n{$!schema}"),);
    }

    #| The agent asks 321 for something.
    method !asked($m --> List) {
        my $id = $m<id>;
        my %p = $m<params> ~~ Associative ?? %($m<params>) !! %();
        unless str-of($m<method>) eq 'session/request_permission' {
            # 321 offered no file, terminal or other service
            return (encode-json(%( jsonrpc => '2.0', :$id, error => %( code => -32601, message => "321 does not provide {str-of($m<method>)}" ) )),);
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
            self!emit(EVENT-DENIED, %( tool => $kind, target => $title, reason => 'no grant covers it' ));
        }
        my %outcome = $pick.defined ?? %( outcome => 'selected', optionId => $pick<optionId> ) !! %( outcome => 'cancelled' );
        @!denials.push("$kind: $title (it offered no way to allow it once)") if $allow && !$pick.defined;
        (encode-json(%( jsonrpc => '2.0', :$id, result => %( outcome => %outcome ) )),);
    }

    #| The agent tells 321 something.
    method !told($m) {
        return unless str-of($m<method>) eq 'session/update';
        my $u = ($m<params> // {})<update>;
        return unless $u ~~ Associative;
        given str-of($u<sessionUpdate>) {
            when 'agent_message_chunk' {
                my $c = $u<content>;
                $!current ~= str-of($c<text>) if $c ~~ Associative && str-of($c<type>) eq 'text';
            }
            when 'tool_call' | 'tool_call_update' {
                self!close-message;
                my $id = str-of($u<toolCallId>);
                my $status = str-of($u<status>);
                if $id ne '' && !%!seen{$id} && (($u<kind>:exists) || ($u<title>:exists)) {
                    %!seen{$id} = True;
                    my $kind = str-of($u<kind>) || 'other';
                    my $title = first-line(str-of($u<title>), 60);
                    self!emit(EVENT-TOOL-CALL, %( tool => $kind, target => $title ));
                    # seen at work, or done, and no grant covers it: it did not ask, or was not held
                    if $status ne 'pending' && !acp-covered($kind, @!grants) {
                        $!outside = "$kind: $title" if $!outside eq '';
                    }
                }
                self!emit(EVENT-TOOL-RESULT, %( tool => str-of($u<kind>) || 'other', ok => False )) if $status eq 'failed';
            }
            when 'usage_update' {
                my $c = $u<cost>;
                $!usd = $c<amount> if $c ~~ Associative && $c<amount> ~~ Numeric && str-of($c<currency>).uc eq 'USD';
            }
        }
    }

    method !after-told(--> List) { $!outside ne '' ?? self.cancel !! () }
}

class Acp does Adapter is export {
    has Str $.id is required;        # its name in 321: how --harness and trust files spell it
    has Str $.title = '';            # how a person reads it
    has Str $.about = '';            # a few words on what it is
    has @.argv is required;          # the command that starts it as an ACP agent, then its arguments
    has Str $.model-flag = '';       # the argument that names a model for one run, '' when it has none
    has %.seen;                      # features seen to hold on the harness itself: feature => %( version, on )
    method seen-on-harness(--> Hash) { %!seen }
    has @.providers;                 # whose models it reaches, when that is one provider
    has Str $.binary = '';           # replaces the command (tests, or a pinned path)
    has @.prefix;                    # arguments before the agent's own (tests)
    has Numeric $.kill-wait = 15;
    has $.stderr;
    has %.env;                       # replaces the environment when given (tests)

    method name(--> Str) { $!id }
    method label(--> Str) { $!title ne '' ?? $!title !! $!id }
    method note(--> Str) { $!about ne '' ?? $!about !! 'through the Agent Client Protocol; it shows its tools, and nothing holds it to a list of them' }

    method !bin(--> Str) { $!binary ne '' ?? $!binary !! @!argv[0] }
    method executable(--> Str) {
        my $bin = self!bin;
        my $path = $bin.contains('/') ?? ($bin.IO.f ?? $bin.IO !! IO::Path) !! on-path($bin);
        $path.defined ?? $path.Str !! '';
    }
    method command-name(--> Str) { @!argv[0] }
    method help-argv(--> List) { ('--help',) }
    method flags-used(--> List) { (|@!argv[1 .. *].grep(*.starts-with('-')), |($!model-flag ne '' ?? ($!model-flag,) !! ())).List }

    method detect(--> Detection) {
        my $path = self.executable;
        return Detection.new(:reason("{self!bin} is not on PATH")) if $path eq '';
        return Detection.new(:available, :version<unknown>) if @!prefix;
        my $p = try run $path, '--version', :out, :err;
        return Detection.new(:available, :version<unknown>) if $! || !$p.defined;
        my $out = $p.out.slurp(:close); $p.err.slurp(:close);
        Detection.new(:available, :version($p.exitcode == 0 && $out.trim ne '' ?? first-line($out.trim, 80) !! 'unknown'));
    }

    method enforcement(--> Hash) {
        my %yes = (FEAT-STRUCTURED-OUTPUT, FEAT-TIMEOUT, FEAT-EVENT-STREAM, FEAT-GRACEFUL-STOP).map({ $_ => True });
        %( features().map({ $_ => so %yes{$_} }) );
    }

    method via(--> Str) { 'acp' }
    # the result document is read and checked by 321 after it is written
    method enforced-by(--> Hash) { %( FEAT-STRUCTURED-OUTPUT, '321' ) }

    method manifest(--> Hash) {
        # The protocol carries a session's cost when the agent chooses to
        # say it, and no count of tokens spent: neither is promised.
        %( providers => [ |@!providers ], access => 'harness', sets-model => $!model-flag ne '', efforts => [],
           reports => %( usd => False, tokens => False ), spend-cap => False )
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $start = now;
        my $talk = AcpTalk.new(:$ctl, :cwd($spec.workspace ne '' ?? $spec.workspace !! $*CWD.Str), :prompt($spec.prompt),
                               :schema($spec.output-schema), :grants($spec.grants), :label(self.label));
        my $proc = Proc::Async.new(:w, |launch-argv(self!bin, [ |@!prefix, |@!argv[1 .. *], |($!model-flag ne '' && $spec.model ne '' ?? ($!model-flag, $spec.model) !! ()) ], %!env, $spec.hook-env,
            # one that does not say whose models it reaches is left the keys it may need
            unset => (@!providers ?? foreign-keys(@!providers) !! ())));
        my $err = '';
        my $lock = Lock.new;
        my $over = Promise.new;
        my sub send(@lines) { for @lines -> $l { try $proc.print($l ~ "\n") } }
        $proc.stdout.lines.tap(-> $l {
            $lock.protect({
                send($talk.line($l));
                $over.keep(True) if $talk.finished && $over.status ~~ Planned;
            });
        });
        $proc.stderr.tap(-> $s { $err ~= $s; with $!stderr { .print($s) } });
        my $started = try $proc.start(|($spec.workspace ne '' ?? (:cwd($spec.workspace)) !! ()));
        if $! {
            my $out = Outcome.new;
            $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
            $out.errors.push("{self.name}: process did not start: {$!.message}");
            return $out;
        }
        $lock.protect({ send($talk.open) });
        my $done = Promise.new;
        start { my $r = try await $started; $done.keep($r // Any) }
        await Promise.anyof($over, $done, $cancel.promise);
        # a stop is asked for in the protocol's own words first, so the agent ends its turn
        if $cancel.done && $done.status !~~ Kept {
            $lock.protect({ send($talk.cancel) });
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
        my ($session, $said, $failure, $finished, $stop, $outside, $denials, $turns, $usd) =
            $lock.protect({ ($talk.session, $talk.said.List, $talk.failure, $talk.finished, $talk.stop-reason, $talk.outside, $talk.denials.List, $talk.turns, $talk.usd) });
        # no session is handed on: whether one can be taken up again is the agent's to say, and is not claimed
        my $out = Outcome.new;
        $out.final-words = cap-tail($said.join("\n\n"), 32 * 1024);
        $out.denials = [ |$denials ];
        # Money is the agent's own figure or it is unreported: never a guess.
        $out.cost = $usd.defined
            ?? doc('Cost', usd => $usd, turns => $turns, tokens => 0, basis => COST-HARNESS)
            !! doc('Cost', usd => 0, turns => $turns, tokens => 0, basis => COST-UNREPORTED);
        my $last = $said.tail // '';
        my $problem = $spec.output-schema ne '' ?? result-problem($last, $spec.output-schema) !! '';
        my $doc = try parse-json($last.trim);
        if $doc ~~ Associative && $problem eq '' {
            $out.summary = str-of($doc<summary>);
            $out.blocked-on = str-of($doc<blocked_on>);
            $out.conditions = [ @($doc<conditions> // []).grep(Associative).map({ %( met => so .<met>, proof => str-of(.<proof>) ) }) ];
        }
        else { $out.summary = first-line($last, 300) }
        if $outside ne '' {
            # before a stop of 321's own making is read as the person's
            $out.status = STATUS-FAILED; $out.end-reason = 'outside_grants';
            $out.errors.push("{self.name}: the agent used a tool no grant covers ($outside); the attempt was ended");
        }
        elsif $cancel.done {
            $out.status = STATUS-STOPPED; $out.end-reason = 'cancelled';
            $out.summary = 'stopped before the harness finished' if $out.summary eq '';
        }
        elsif $failure ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push("{self.name}: $failure");
        }
        elsif !$finished {
            $out.status = STATUS-FAILED; $out.end-reason = $exit != 0 ?? 'process_failed' !! 'no_result';
            $out.errors.push($exit != 0 ?? "exit $exit: " ~ cap-tail($err, 2048) !! 'the harness left before finishing its turn');
        }
        elsif $stop ne 'end_turn' {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            $out.errors.push("{self.name}: the turn ended as '{$stop || 'nothing'}', not as finished");
        }
        elsif $problem ne '' {
            $out.status = STATUS-FAILED; $out.end-reason = 'no_result';
            $out.errors.push("{self.name}: no result document: $problem, asked for twice");
        }
        elsif $doc ~~ Associative && str-of($doc<status>) eq 'blocked' { $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked' }
        elsif $doc ~~ Associative && str-of($doc<status>) eq 'no_change' { $out.status = STATUS-NO-CHANGE; $out.end-reason = 'no_change' }
        else { $out.status = STATUS-COMPLETED; $out.end-reason = 'completed' }
        $ctl.emit.(EVENT-COST, %( turns => $turns, tokens => 0, durationMs => ((now - $start) * 1000).Int, |($usd.defined ?? (:$usd) !! ()) ));
        $out;
    }
}

#| The harnesses 321 drives through the protocol, each by the command
#| its own documentation gives for starting it as an ACP agent.
#| DO_321_GEMINI_BINARY and DO_321_OPENCODE_BINARY name the executables,
#| as their fellows do for Claude Code and Codex: an isolated run, or a
#| test that must not reach the one installed.
sub acp-harnesses($stderr --> List) is export {
    (
        Acp.new(:id<gemini>, :title('Gemini CLI'), :argv(<gemini --acp>), :model-flag<--model>, :providers(['google']),
            # a run through 321: the session, the stream, and the result document asked for again and given
            :seen(%( (FEAT-STRUCTURED-OUTPUT, FEAT-EVENT-STREAM).map({ $_ => %( version => '0.72.0', on => '2026-12-02' ) }) )), :binary(%*ENV<DO_321_GEMINI_BINARY> // ''), :$stderr),
        Acp.new(:id<opencode>, :title('OpenCode'), :argv(<opencode acp>), :binary(%*ENV<DO_321_OPENCODE_BINARY> // ''), :$stderr),
    );
}
