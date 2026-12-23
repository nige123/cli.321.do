# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::ACP::Harnesses;

use Do321::Protocol;
use Do321::Words;
use Do321::Harness::ACP::Harness;
use Do321::Harness::ACP::Gemini;
use Do321::Harness::ACP::OpenCode;
use Do321::Harness::ACP::Copilot;

#| The harnesses 321 drives through the protocol: Gemini CLI, OpenCode
#| and GitHub Copilot CLI.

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
