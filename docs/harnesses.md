# Harnesses: what 321 drives, and what each is held to

An agent is who; a harness is how. 321 runs a named agent on any harness
it has an adapter for, and places a piece of work only on a harness that
can enforce what the work needs. This page is the published account of
that: the table is written from the adapters' own claims
(`tools/harness-matrix`), and a test fails when the two differ.

`321 harness can` says the same for the harnesses on your machine, with
which are installed and ready; `321 harness can --json` is the document
(`321.harness-capabilities.v1`).

<!-- matrix -->
| | Claude Code | Codex | Gemini CLI | OpenCode |
|---|---|---|---|---|
| `--harness` | `claude_code` | `codex` | `gemini` | `opencode` |
| standing | supported | experimental | experimental | experimental |
| driven through | its own interface | its own interface | ACP | ACP |
| `tool_allowlist` | yes | no | no | no |
| `repo_scope` | no | no | no | no |
| `network_deny` | no | yes | no | no |
| `structured_output` | yes | yes | yes, by 321 | yes, by 321 |
| `turn_limit` | yes | no | no | no |
| `spend_limit` | yes | no | no | no |
| `timeout` | yes | yes | yes | yes |
| `event_stream` | yes | yes | yes | yes |
| `live_steer` | no | no | no | no |
| `pause` | no | no | no | no |
| `session_continue` | yes | yes | no | no |
| `graceful_stop` | yes | yes | yes | yes |
| `keeps_no_state` | yes | no | no | no |
| reports cost | yes | not promised | not promised | not promised |
| reports tokens | yes | yes | not promised | not promised |
<!-- /matrix -->

## Reading it

- **standing.** `supported`: real runs on the harness itself have been
  accepted. `experimental`: the adapter is built and tested against a
  stand-in that behaves as the harness is documented to, and a real run
  on it has not yet been accepted here. Nothing is called supported on
  the strength of its documentation.
- **yes** means 321 will place work that needs the feature on this
  harness. **yes, by 321** means 321 holds it itself and not the
  harness. **no** means work that needs it is refused there before it
  starts: a guarantee is never weakened to fit a harness.
- **A claim is the adapter's.** The proof kept on a machine is the
  version a person promoted after accepting work from it
  (`321 harness pin`); `321 harness check` reads an installed version
  against the flags 321 passes it.

## What this means today

Work that grants an agent tools (reading or changing a repository,
running commands) needs `tool_allowlist`, and only Claude Code holds
one. So such work runs on Claude Code. Codex has a sandbox and not a
list of tools; an ACP agent asks permission for the tools it chooses to
ask about. Either could come to run that work, and how is a decision
recorded in `docs/acp.md`, not a claim made here.

## Where the work goes

A harness sends the work to whoever runs its model. Policy can name the
providers work may go to, and it is applied before a harness is chosen:
`docs/confidential-learning.md`.

## Not built

| Harness | State |
|---|---|
| Pi | planned: it has no ACP mode of its own, only a third-party bridge |
| GitHub Copilot CLI | planned: its ACP server is a public preview |
| Goose, Cursor | planned: not yet checked against their own documentation |

A harness with a command-line interface can be taught to 321 in one
short class: `docs/harness-authors.md`.
