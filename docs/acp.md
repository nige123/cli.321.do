# ACP: what it gives 321, and what it does not

First written 2026-11-24 as research. Since 2026-12-02 the adapter is
built (`lib/Do321/Acp.rakumod`): one class drives any agent that speaks
the protocol, and Gemini CLI (`gemini --acp`) and OpenCode
(`opencode acp`) are registered through it. Both are experimental: the
conversation is tested against a stand-in agent that speaks the
protocol, and neither real harness has been run through it yet.

## What the adapter claims today

| It enforces | How |
|---|---|
| `structured_output` | 321 reads the agent's last message itself: a JSON document with every field the package's schema requires, each of the type the schema gives. One that is not is asked for once more in the same session; then the attempt fails |
| `timeout`, `graceful_stop` | `session/cancel`, then SIGTERM, then SIGKILL |
| `event_stream` | `session/update` as it comes |

It claims no tool allowlist, so **a package that grants tools is never
placed on an ACP harness**: nothing in the protocol makes an agent ask
before it acts. Two checks are made all the same, and are checks on
what the agent showed, never a confinement of what it could do: a
permission request for a tool no grant covers is refused (and an
allowed one is allowed once, never always), and a tool seen in use that
no grant covers ends the attempt as failed. 321 offers the agent no
file or terminal service, signs nobody in, and hands no session on.

A cost the agent reports for its session is recorded as its own figure.
The context size it reports is not counted as tokens spent.

The rest of this page is the research the adapter was built from.

## What ACP is

The Agent Client Protocol is JSON-RPC 2.0 over a child process's stdin and
stdout, made for editors that drive coding agents. A client starts the
agent, calls `initialize`, `session/new` (or `session/load`), then
`session/prompt`; the agent streams `session/update` notifications (text,
tool calls, plans) and may call back into the client for file reads and
writes, terminals and `session/request_permission`. `session/cancel` ends
the turn in progress.

Agents that speak it: Claude Code and Codex through adapters published by
Zed, Gemini CLI natively, Google's Antigravity through `agy acp`, and
several others.

## What it would give 321

- **One adapter for many harnesses.** A single `acp` adapter could run any
  agent that speaks the protocol, where today each harness is its own
  class.
- **A permission callback.** `session/request_permission` reaches the
  client before a tool runs, so 321 could refuse a tool call outside the
  package's grants without a harness-specific hook. That is real
  enforcement of the tool allowlist.
- **File and terminal calls through the client.** When an agent asks the
  client to read, write or run, 321 sees the path and the command. That is
  a natural place for the workspace boundary.
- **A structured stream** of updates, which maps onto 321's run events.

## What it would not give

- **No steer and no pause in the middle of a turn.** The protocol has
  prompt and cancel. A steer stays what it is today: end the turn, start
  the next one with the instruction. Codex's own app-server protocol has
  `turn/steer` and `turn/interrupt`; ACP does not.
- **No network control.** A command the agent runs in its own terminal, or
  a fetch it makes itself, is not visible to the client. `network: none`
  with a shell stays unenforceable, so it stays denied.
- **No guarantee every agent routes files and commands through the
  client.** An adapter may advertise the client capabilities and the
  agent may still act on its own. What 321 can claim depends on each
  agent, and must be tested per agent before it is claimed.
- **No cost or usage report** in the protocol. Spend caps and cost on the
  receipt would come from each agent's own flags, or be unreported.
- **No structured final answer.** 321's done conditions need the agent to
  say, per condition, met or not, with proof. Over ACP that is a prompt
  convention parsed from text, weaker than Claude Code's `--json-schema`.

## Keys and terms

ACP carries no credentials. Each agent reads its own provider's key or
login, so the provider-key scoping 321 does for Claude Code (an agent is
launched without other providers' keys) applies unchanged. Using Claude
Code through ACP is still using Claude Code: the same terms apply to whose
credentials it runs on.

## What would let an agent with tools run on one

A decision, not more code. Today a package with tool grants needs
`tool_allowlist`, and only Claude Code claims it. An ACP agent could
earn it one of two ways: by being shown, agent by agent and version by
version, to ask before every tool it uses, with 321's refusal holding;
or by 321 providing the file and terminal services itself, so every
read, write and command passes through it. Until one of those is agreed
and tested per agent, the claim is not made.

## Seen on the real harnesses, 2026-12-02

**Gemini CLI 0.72.0**, signed in, run through 321 with an agent granted
no tools:

- It answers at protocol version 1, opens a session and streams its
  reply. 321 asked once more for the result document and was given it.
- A provider error (a daily quota used up) came back as a refusal with
  the provider's words, and the run failed saying so.
- Asked to read a file and run a command, it used a search tool without
  asking permission. 321 saw the tool in use, ended the attempt and said
  which tool; the command never ran. This is the protocol working as
  documented, and it is why an ACP agent is not given work that grants
  tools: 321 learns of a tool when it is already in use.
- It keeps each session under `~/.gemini/tmp/<place>/chats/`, so it is
  refused under `state: none`.
- A model can be named for a run (`--model`); its default model's quota
  is separate from its lighter ones.

**OpenCode 1.19.6**: answers at protocol version 1. Not signed in here,
so nothing further was tried.
