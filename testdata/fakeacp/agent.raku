# Copyright Nige Ltd. Author: Nigel Hamilton.
# A stand-in for an agent that speaks the Agent Client Protocol: JSON-RPC,
# a message a line, on standard input and output.  No model.
#   FAKE_ACP_MODE  answer (default) | structured | prose-then-structured | prose |
#                  tool | ask | usage | auth | oldproto | noise | chatty | hang | deaf | crash | refusal
#   FAKE_ACP_LOG   where to write every message received, a line each
use Do321::JSON;

my $mode = %*ENV<FAKE_ACP_MODE> // 'answer';
my $log = %*ENV<FAKE_ACP_LOG> // '';
my $prompts = 0;
my $doc = '{"status":"changed","summary":"renamed the helper","conditions":[{"met":true,"proof":"the tests pass"}]}';

sub out(%m) { $*OUT.say(encode-json(%( jsonrpc => '2.0', |%m ))); $*OUT.flush }
sub update(%u) { out(%( method => 'session/update', params => %( sessionId => 's-1', update => %u ) )) }
sub say-text(Str $t) { update(%( sessionUpdate => 'agent_message_chunk', content => %( type => 'text', text => $_ ) )) for $t.comb(/ . ** 1..40 /) }
sub end-turn($id, Str $why = 'end_turn') { out(%( :$id, result => %( stopReason => $why ) )) }

my $prompt-id;
for $*IN.lines -> $line {
    $log.IO.spurt($line ~ "\n", :append) if $log ne '';
    my $m = try parse-json($line);
    next unless $m ~~ Associative;
    given ($m<method> // '') {
        when 'initialize' {
            $*OUT.say('starting up, pay no attention') if $mode eq 'noise';
            $*ERR.say('Skipping project agents due to untrusted folder.') if $mode eq 'chatty';
            out(%( id => $m<id>, result => %( protocolVersion => ($mode eq 'oldproto' ?? 99 !! 1),
                agentCapabilities => %( loadSession => False ), agentInfo => %( name => 'fake-acp', version => '0.0.1' ), authMethods => [] ) ));
        }
        when 'session/new' {
            if $mode eq 'auth' { out(%( id => $m<id>, error => %( code => -32000, message => 'Authentication required' ) )) }
            else { out(%( id => $m<id>, result => %( sessionId => 's-1' ) )) }
        }
        when 'session/prompt' {
            $prompts++;
            $prompt-id = $m<id>;
            given $mode {
                when 'hang' | 'deaf' { say-text('Working on it.') }
                when 'crash' { say-text('Starting.'); exit 3 }
                when 'refusal' { end-turn($m<id>, 'refusal') }
                when 'structured' { say-text($doc); end-turn($m<id>) }
                when 'prose' { say-text('I renamed the helper and the tests pass.'); end-turn($m<id>) }
                when 'prose-then-structured' { say-text($prompts == 1 ?? 'I renamed the helper and the tests pass.' !! $doc); end-turn($m<id>) }
                when 'tool' {
                    say-text('Looking.');
                    update(%( sessionUpdate => 'tool_call', toolCallId => 't-1', title => 'cat lib/Helper.pm', kind => 'read', status => 'in_progress' ));
                    update(%( sessionUpdate => 'tool_call_update', toolCallId => 't-1', status => 'completed' ));
                    say-text($doc); end-turn($m<id>);
                }
                when 'ask' {
                    update(%( sessionUpdate => 'tool_call', toolCallId => 't-2', title => 'prove t/', kind => 'execute', status => 'pending' ));
                    out(%( id => 900, method => 'session/request_permission', params => %( sessionId => 's-1',
                        toolCall => %( toolCallId => 't-2', title => 'prove t/', kind => 'execute' ),
                        options => [ %( optionId => 'always', name => 'Always allow', kind => 'allow_always' ), %( optionId => 'yes', name => 'Allow', kind => 'allow_once' ),
                                     %( optionId => 'no', name => 'Reject', kind => 'reject_once' ) ] ) ));
                }
                when 'usage' {
                    update(%( sessionUpdate => 'usage_update', used => 5200, size => 200000, cost => %( amount => 0.0125, currency => 'USD' ) ));
                    say-text($doc); end-turn($m<id>);
                }
                default { say-text("The build runs prove over t/.\nNothing else is needed."); end-turn($m<id>) }
            }
        }
        when 'session/cancel' { end-turn($prompt-id, 'cancelled') if $mode ne 'deaf' && $prompt-id.defined }
        default {
            # the answer to our permission request
            if ($m<id> // 0) == 900 {
                my $o = ($m<result> // {})<outcome> // {};
                if ($o<outcome> // '') eq 'selected' && ($o<optionId> // '') eq 'yes' {
                    update(%( sessionUpdate => 'tool_call_update', toolCallId => 't-2', status => 'completed' ));
                    say-text($doc);
                }
                else { say-text('{"status":"blocked","summary":"could not run the tests","blocked_on":"I was not allowed to run them"}') }
                end-turn($prompt-id);
            }
        }
    }
}
