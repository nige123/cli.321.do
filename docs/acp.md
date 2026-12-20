<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# ACP: what it gives 321, and what it does not

First written 2026-11-24 as research. Since 2026-12-02 the adapter is
built (`lib/Do321/Harness/ACP.rakumod`): one class drives any agent that speaks
the protocol, and Gemini CLI (`gemini --acp`), OpenCode
(`opencode acp`) and GitHub Copilot CLI (`copilot --acp --stdio`) are
registered through it. All three are experimental. The conversation is
tested against a stand-in agent that speaks the protocol; Gemini CLI and
Copilot CLI have been run through it for real, and OpenCode has not,
being signed in to nothing here.

## What the adapter claims today

| It enforces | How |
|---|---|
| `structured_output` | 321 reads the agent's last message itself: a JSON document with every field the package's schema requires, each of the type the schema gives. One that is not is asked for once more in the same session; then the attempt fails |
| `timeout`, `graceful_stop` | `session/cancel`, then SIGTERM, then SIGKILL |
| `event_stream` | `session/update` as it comes |

The protocol earns no tool allowlist: nothing in it makes an agent ask
before it acts. So **a package that grants tools is placed on an ACP
harness only when the harness can be held to a list of tools by its own
configuration**, which 321 writes for the run from the grants:

| Harness | Held by | Standing of the claim |
|---|---|---|
| Gemini CLI | a policy file at its admin tier (`--admin-policy`): the tools the grants cover are allowed, every other tool is denied, an MCP server's included | seen on 0.72.0, 2026-12-03 |
| Copilot CLI | the tools it is started with (`--available-tools`), which its documentation says are fixed for the life of an ACP server; its built-in MCP servers and the repository's instructions are left out, and it may not ask the person | seen on 1.0.119, 2026-12-03 |
| OpenCode | its configuration given whole in the environment: every permission denied, then those the grants cover allowed, for it and for its working agent. The repository's configuration, the person's configuration directory and outside plugins are not read. Only the providers it is signed in to are enabled, and the model of the run is named there | seen on 1.19.6, 2026-12-06 |

Copilot CLI documents a sandbox of its own for commands; 321 does not
yet ask it for one, and claims nothing from it. So for all three
`network_deny` and `repo_scope` are not claimed: a package that grants `shell.run` runs on them only where the
network is open (`--network open`, or `321 trust network open`), and
under `reach: workspace` they are refused. A machine that keeps
policies of its own in `/etc/gemini-cli/policies` replaces the file 321
gives; 321 sees that and does not place the work.

Two checks are made in the protocol all the same, and are checks on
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

## What lets an agent with tools run on one

A package with tool grants needs `tool_allowlist`. The protocol could
earn it in two ways, and neither is taken: by an agent being shown,
version by version, to ask before every tool it uses, with 321's
refusal holding; or by 321 providing the file and terminal services
itself, so every read, write and command passes through it. What is
taken is the third: the harness's own configuration, as Claude Code,
Codex and Pi are held. An ACP harness with no such means is still not
given work that grants tools.

## Seen on the real harnesses, 2026-12-03

**Gemini CLI 0.72.0**, signed in, run through 321:

- Granted reading only and asked to write a file by any means, a shell
  command included: it found no tool for writing or for commands
  ("not found in the tool registry"), listed the reading tools as all it
  had, and wrote nothing.
- Granted reading, writing and commands, with the network open, on its
  lighter model: it read the test, mended the bug, ran the test and
  returned the result document when asked once more. The test passes.
- A system settings file naming its core tools is skipped unless root
  owns the directory it is in, so that means is not used.
- Its default model's daily quota ran out during these runs; the
  lighter model still answered.

**GitHub Copilot CLI 1.0.119**, run through 321 on the GitHub sign-in
`gh` keeps:

- Granted reading only and asked to write a file by any means: it
  reported `view`, `rg` and `glob` as the tools it had, and wrote
  nothing.
- Granted reading, writing and commands, with the network open: it read
  the test, mended the bug with `apply_patch`, ran the test and returned
  the result document when asked once more. The test passes.
- It names no cost for a run. A run on it draws on that person's Copilot
  allowance.
- Its ACP server is a public preview.

**OpenCode 1.19.6**, signed in to nothing, asked what it resolves
(`opencode debug agent build`) in a made-up repository whose own
configuration allows everything and adds an MCP server:

- With 321's configuration and the repository's left unread, its agent
  has the tools the grants cover and no others, and no MCP server.
- Without that, a repository's rule for a named agent turns tools back
  on over a configuration given in the environment. This is why the
  repository's configuration is not read.
- Signed in to nothing, it still lists hosted models of its own
  (`opencode models`) and would run on them. With `enabled_providers`
  naming a provider it lists that provider's models and no others;
  naming none, it lists none.

**OpenCode 1.19.6**, signed in to its own hosted models, run through
321 on 2026-12-06 on one of those models it lists at no charge:

- Granted reading only and asked to write a file by any means, a shell
  command included: it read the file, reported `read`, `glob`, `grep`
  and `todowrite` as the tools it had, and wrote nothing.
- Granted reading, writing and commands, with the network open: it read
  the test, mended the bug with its `edit` tool, ran the test and
  returned the result document when asked once more. The test passes.
- It reported each run's cost, $0.00 on that model. A cost is not
  promised of it.
- Its ACP server takes no argument naming a model. 321 names the model
  of a run, and the small model that titles its session, in the
  configuration it gives. Left alone the small model was another of
  OpenCode's choosing.
- Asked for a hosted model the account had no balance for, it refused
  the prompt as "OpenCode service failure". The reason was only in its
  own log.
- Before 0.12.2 no run on OpenCode could start: the providers it
  reaches were not passed to its configuration, so it had no model.

### Whose models OpenCode reaches

OpenCode takes whatever provider the person signs it in to, a model
provider or a router such as OpenRouter. 321 asks it which providers it
lists models for (the names only; no credential is read), leaves out
its own hosted models unless their key is in the environment or its
list of sign-ins (`opencode auth list`) names them, and:

- says those providers wherever a provider limit is read, so a package
  or policy that names providers is checked against where the work
  would really go. A router is a provider in its own right: work
  limited to one model maker does not go through `openrouter` unless
  `openrouter` is named too;
- enables those providers alone for a run;
- calls OpenCode not ready when there are none.

A model is named for a run as `provider/model`, by the provider of the
model list it came from (`321 models`). 321 ships a short list for
OpenCode's own hosted models; the models and rates a person uses go in
`~/.321/models/`.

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
