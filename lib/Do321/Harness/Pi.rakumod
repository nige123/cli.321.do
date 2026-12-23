# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Pi;

#| Pi (pi.dev), the coding agent, driven in its JSON mode: a prompt in,
#| a stream of events out, one JSON object a line.
#|
#| What holds it to a package's grants is its own list of tools
#| (`--tools`), with its extensions, skills and prompt templates left
#| unloaded so nothing adds a tool the list does not name.  It has no
#| sandbox: a shell it is given can read and reach whatever the person
#| can, so it claims neither repo_scope nor network_deny, and work that
#| needs either is not placed on it.  It has no schema for a result, so
#| 321 reads the last message itself and asks once more when it is not
#| the document (structured_output, by 321).
#|
#| It reaches whichever provider the person signed it in to, and does
#| not say which before it runs: under a provider policy it is refused.

use Do321::JSON;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Harness::Command;
use Do321::Harness::Words;
use Do321::Words;

#| The grants Pi has a tool for, as its tools.
constant PI-TOOLS is export = %(
    CAP-REPO-READ,   ['read', 'grep', 'find', 'ls'],
    CAP-FILES-READ,  ['read', 'grep', 'find', 'ls'],
    CAP-REPO-WRITE,  ['edit', 'write'],
    CAP-FILES-WRITE, ['edit', 'write'],
    CAP-SHELL-RUN,   ['bash'],
);

#| Why Pi cannot hold a set of grants to exactly what they allow, or ''.
sub pi-cannot-hold(@grants --> Str) is export {
    my @known = |PI-TOOLS.keys, CAP-MODEL-TEXT;
    if @grants.sort.first({ $_ !(elem) @known }) -> $c { return phrase('harness.it-has-no-tool-for', capability => $c) }
    '';
}

class Pi is CommandHarness is export {
    method name(--> Str)    { 'pi' }
    method label(--> Str)   { 'Pi' }
    method command(--> Str) { 'pi' }
    method note(--> Str)    { phrase('harness.what-pi-is') }
    method help-argv(--> List)  { ('--help',) }
    method flags-used(--> List) {
        <--print --mode --tools --no-tools --no-extensions --no-skills --no-prompt-templates --no-themes
         --offline --session --no-session --no-context-files --model --thinking>
    }
    #| Pi lists no models until it is signed in to a provider.
    method ready(Str $path --> Str) {
        my %env = |%*ENV, PI_OFFLINE => '1', PI_TELEMETRY => '0';
        my $p = try run $path, '--offline', '--list-models', :out, :err, :%env;
        return '' without $p;
        my $said = $p.out.slurp(:close) ~ $p.err.slurp(:close);
        $said.contains('No models available') ?? phrase('harness.pi-is-not-signed-in') !! '';
    }
    method needs-finish(--> Bool) { True }
    method asks-again(--> Bool)   { True }
    method cannot-hold(@grants --> Str) { pi-cannot-hold(@grants) }

    method enforcement(--> Hash) {
        self.claims(FEAT-TOOL-ALLOWLIST, FEAT-STRUCTURED-OUTPUT, FEAT-TIMEOUT, FEAT-EVENT-STREAM,
                    FEAT-SESSION-CONTINUE, FEAT-GRACEFUL-STOP);
    }
    method manifest(--> Hash) {
        %(
            providers  => [],
            access     => 'harness',
            sets-model => False,
            efforts    => [],
            reports    => %( usd => True, tokens => True ),
            spend-cap  => False,
        )
    }
    #| No startup calls home, and no install telemetry.
    method extra-env(Spec $spec --> Hash) { %( PI_OFFLINE => '1', PI_TELEMETRY => '0' ) }

    method args(Spec $spec --> List) {
        my @tools = tool-names($spec.grants, PI-TOOLS);
        my @a = '--print', '--mode', 'json', '--offline',
            # nothing the person installed adds a tool, a prompt or an instruction to the run
            '--no-extensions', '--no-skills', '--no-prompt-templates', '--no-themes',
            |(@tools ?? ('--tools', @tools.join(',')) !! ('--no-tools',));
        if $spec.no-state { @a.push('--no-session', '--no-context-files') }
        elsif $spec.session-ref ne '' { @a.push('--session', $spec.session-ref) }
        @a.append(self.model-args($spec, '--model'));
        @a.append(self.effort-args($spec, '--thinking'));
        @a.List;
    }

    method read(Str $line, Reading $r) {
        my $e = try parse-json($line);
        return unless $e ~~ Associative;
        given ($e<type> // '').Str {
            when 'session' { $r.session-is(($e<id> // '').Str) }
            when 'tool_execution_start' {
                my $args = $e<args> ~~ Associative ?? $e<args> !! {};
                $r.tool(($e<toolName> // '').Str, (($args<command> // $args<path> // $args<pattern> // '')).Str);
            }
            when 'message_end' { self!its-message($e<message>, $r) }
            when 'auto_retry_end' {
                $r.failed(($e<finalError> // phrase('harness.the-model-call-failed')).Str) unless $e<success>
            }
            when 'agent_end' { $r.finish }
        }
    }

    #| A message ended: where it is the agent's, its words, the turn,
    #| what it used, and whether the model call failed.
    method !its-message($m, Reading $r) {
        return unless $m ~~ Associative;
        return unless ($m<role> // '') eq 'assistant';
        my @text = @($m<content> // []).grep({ $_ ~~ Associative && (.<type> // '') eq 'text' });
        $r.said-text(@text.map({ (.<text> // '').Str }).join);
        $r.add-turn;
        self!count-what-it-used($m<usage>, $r);
        $r.failed(($m<errorMessage> // phrase('harness.the-model-call-failed')).Str)
            if ($m<stopReason> // '') eq 'error';
    }

    #| The tokens a message used, every kind of them, and its cost where
    #| Pi gives one.
    method !count-what-it-used($u, Reading $r) {
        return unless $u ~~ Associative;
        $r.add-tokens(([+] <input output cacheRead cacheWrite>.map({ ($u{$_} // 0).Int })));
        $r.cost-usd($u<cost><total>) if $u<cost> ~~ Associative and $u<cost><total> ~~ Numeric;
    }
}
