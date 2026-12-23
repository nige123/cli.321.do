# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP::Talk;

use Do321::JSON;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Harness::Reading;
use Do321::Words;
use Do321::Harness::ACP::Grants;

#| The conversation 321 has with an ACP agent, as messages in and
#| messages out.

constant ACP-PROTOCOL is export = 1;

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
        return () if $!session eq '' or $!cancelled;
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
        return () if $line.trim eq '' or $!stage eq 'done';
        my $m = try parse-json($line);
        # a line that is not a message is the agent's fault and nobody's instruction
        return () if $! or $m !~~ Associative;
        my $has-id = $m<id>:exists;
        my $has-method = $m<method>:exists;
        return self!response($m) if $has-id and not $has-method;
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
        if $problem eq '' or $!asked-again { $!stage = 'done'; return () }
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
        @!denials.push(phrase('harness.offered-no-way-to-allow-it-once', :$kind, :$title))
            if $allow and not $pick.defined;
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
        $!current ~= str-of($c<text>) if $c ~~ Associative and str-of($c<type>) eq 'text';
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
        return if $status eq 'pending' or acp-covered($kind, @!grants);
        $!outside = "$kind: $title" if $!outside eq '';
    }

    #| What the session has cost, where the agent says so in dollars.
    method !hear-what-it-cost($u) {
        my $c = $u<cost>;
        $!usd = $c<amount> if $c ~~ Associative and $c<amount> ~~ Numeric and str-of($c<currency>).uc eq 'USD';
    }

    method !after-told(--> List) { $!outside ne '' ?? self.cancel !! () }
}
