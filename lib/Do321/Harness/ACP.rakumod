# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::Harness::ACP::Grants;
use Do321::Harness::ACP::Talk;
use Do321::Harness::ACP::Gemini;
use Do321::Harness::ACP::OpenCode;
use Do321::Harness::ACP::Copilot;
use Do321::Harness::ACP::Harness;
use Do321::Harness::ACP::Harnesses;

#| What `use Do321::Harness::ACP` gives: every name of the harnesses
#| driven through the protocol, each from the module that owns it.
sub EXPORT {
    %(
        # Grants and Talk
        '&acp-kind-grants' => &acp-kind-grants, '&acp-covered' => &acp-covered,
        'ACP-PROTOCOL' => ACP-PROTOCOL,         'ACPTalk' => ACPTalk,
        # Gemini, OpenCode and Copilot
        'GEMINI-TOOLS' => GEMINI-TOOLS,           '&gemini-hold' => &gemini-hold,
        '&gemini-lacks' => &gemini-lacks,         'OPENCODE-TOOLS' => OPENCODE-TOOLS,
        '&opencode-hold' => &opencode-hold,       '&held-model' => &held-model,
        '&opencode-reaches' => &opencode-reaches, '&opencode-ready' => &opencode-ready,
        'COPILOT-TOOLS' => COPILOT-TOOLS,         '&copilot-hold' => &copilot-hold,
        # Harness and Harnesses
        'ACP' => ACP, '&acp-harnesses' => &acp-harnesses,
    );
}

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
#|
#| This is the front.  Each idea has a module under ACP/: Grants (which
#| grants cover a kind of tool), Talk (one conversation, as messages in
#| and out), Harness (one harness driven through the protocol), Gemini,
#| OpenCode and Copilot (how each agent is held to its grants by its own
#| configuration) and Harnesses (the three as 321 drives them).
