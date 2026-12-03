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
| | Claude Code | Codex | Pi | Gemini CLI | OpenCode | Copilot CLI |
|---|---|---|---|---|---|---|
| `--harness` | `claude_code` | `codex` | `pi` | `gemini` | `opencode` | `copilot` |
| standing | supported | supported | experimental | experimental | experimental | experimental |
| driven through | its own interface | its own interface | its own interface | ACP | ACP | ACP |
| `tool_allowlist` | yes | yes, seen on 0.164.0 | yes | yes, seen on 0.72.0 | yes | yes, seen on 1.0.119 |
| `repo_scope` | yes, seen on 2.1.334 | yes, seen on 0.164.0 | no | no | no | no |
| `network_deny` | yes, seen on 2.1.334 | yes, seen on 0.164.0 | no | no | no | no |
| `structured_output` | yes | yes, seen on 0.164.0 | yes, by 321 | yes, by 321, seen on 0.72.0 | yes, by 321 | yes, by 321, seen on 1.0.119 |
| `turn_limit` | yes | no | no | no | no | no |
| `spend_limit` | yes | no | no | no | no | no |
| `timeout` | yes | yes | yes | yes | yes | yes |
| `event_stream` | yes | yes, seen on 0.164.0 | yes | yes, seen on 0.72.0 | yes | yes, seen on 1.0.119 |
| `live_steer` | no | no | no | no | no | no |
| `pause` | no | no | no | no | no | no |
| `session_continue` | yes | yes, seen on 0.164.0 | yes | no | no | no |
| `graceful_stop` | yes | yes, seen on 0.164.0 | yes | yes | yes | yes |
| `keeps_no_state` | yes, seen on 2.1.334 | no | no | no | no | no |
| reports cost | yes | not promised | yes | not promised | not promised | not promised |
| reports tokens | yes | yes | yes | not promised | not promised | not promised |
<!-- /matrix -->

A plain `yes` is the adapter's claim. `seen on VERSION` means the feature
was seen to hold on that version of the harness itself. A claim tested
only against a stand-in shows that 321 drives the harness as written,
not that the harness does what it says.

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
running commands) needs `tool_allowlist`: the harness must hold the
agent to exactly its grants. Two harnesses claim it, by different means.

**Claude Code** has a list of tools, and is given the ones the grants
name. Its shell can also be put in a sandbox, which 321 writes for the
run where it is needed:

- With `shell.run` and the network shut (the default), commands run in
  the sandbox: no network, and writes only to the workspace and a
  temporary directory of the run's own. Reading is not narrowed.
- Under `policy.adapters.reach: workspace`, reading is narrowed too:
  the system's own directories, the workspace, the resources the run
  was given and what policy names as `readable`, and nothing else of
  the machine. The file tools are held to the same directories.
- The sandbox must start or the run does not, and a command cannot
  step out of it.

On Linux the sandbox needs `bwrap` and `socat`. Where either is missing
Claude Code would run commands unconfined, so 321 looks first:
`repo_scope` and `network_deny` then do not hold on that machine, work
that needs them is refused, and `321 doctor` says what to install.

Seen on Claude Code 2.1.334 on Linux, 2026-12-02 (`t/51-live-claude`
repeats it with `DO_321_LIVE_CLAUDE=1`, for about a cent): a file under
the home directory was not read by the shell or the file tools; nothing
was written outside the workspace by either; a host was not reached;
the work inside was done. Through 321, an agent asked to copy in a file
from outside its repository did so without the policy and could not
with it.

What it does not do: a held shell has no network even when the package
opens it; MCP servers and hooks are not inside the sandbox; a toolchain
kept under a home directory is unreadable until policy names it.

**Codex** has no list of tools. It is held by two things together:

- A permission profile written for the run. Its commands and its patch
  tool read and write the workspace and the resources the run was
  given, a temporary directory of the run's own, and nothing else: the
  rest of the machine is not there to read. No network.
- The tools no grant covers are taken away: web search, apps, browser
  and computer use, image generation, plugins, other agents. The
  person's Codex config is not loaded, so neither are the MCP servers it
  names. Without `shell.run` the shell goes too.

So Codex is given work only where that holds the grants exactly:
reading, writing and a shell, in any combination that includes the
shell, or no tools at all. A grant set with `net.fetch`, or any grant it
has no means for, is refused, and the refusal says which.

Seen on Codex 0.164.0 on Linux, 2026-12-02 (`t/52-live-codex.rakutest`
repeats it with `DO_321_LIVE_CODEX=1`, calling no model): a file under
the home directory, Codex's own login and another harness's state were
not readable; writes outside the workspace, to the shared temporary
directory and to `.git` were refused; a patch outside was rejected; its image tool
could not open a file outside; a host could not be resolved. An agent run through 321 mended a failing
test in a small repository and its receipt names Codex and the tokens
used.

What Codex does not do, so work that needs it is not placed there:

- `turn_limit` and `spend_limit`. It says what it used only when a turn
  ends, in tokens and not money. An agent whose package requires either
  (B1LL does) is refused.
- `keeps_no_state`. Its instructions for every project
  (`~/.codex/AGENTS.md`) reach a run whatever flag is given.

Also seen there, through 321: a workspace under `/tmp`; a session taken
up again, which knew what it had done before; a run interrupted while
its command was going, which left no process, no file and a signed
receipt saying stopped. On that evidence Codex is supported, for the
work it can hold.

**Pi** has a list of tools (`--tools`), and is given the ones the grants
name: reading, writing, a shell. Its extensions, skills and prompt
templates are not loaded, so nothing adds a tool the list does not
name. It has no schema for a result, so 321 reads the last message
itself and asks once more, in the same session, when it is not the
document.

What Pi does not do, so work that needs it is not placed there:

- `repo_scope` and `network_deny`. It has no sandbox. An agent granted
  a shell with the network shut (the default), or any work under
  `reach: workspace`, is refused.
- `turn_limit` and `spend_limit`.
- `keeps_no_state` is not claimed. It has `--no-session` and
  `--no-context-files`, and 321 passes them when asked; nothing is
  claimed until that is seen on the real Pi.
- It does not say whose models it reaches before it runs: under a
  provider policy it is refused.

Pi is experimental. Its adapter is tested against a stand-in that prints
the events Pi's own documentation describes (0.73.1). No run on the real
Pi has been made here.

An ACP agent asks permission for the tools it chooses to ask about, so
the protocol holds nothing to a list. Gemini CLI, OpenCode and Copilot
CLI are each held by a means of their own that 321 sets for the run,
from the grants: a policy file at Gemini CLI's admin tier, OpenCode's
permissions with the repository's and the person's configuration left
unread, and the tools Copilot CLI is started with. Gemini CLI and
Copilot CLI have been seen held that way on the real harness; OpenCode
has been seen to resolve the tools it should and has not yet run here,
being signed in to nothing. None is held by a sandbox: a package that
grants `shell.run` runs on them only where the network is open, and
none is held to its workspace. `docs/acp.md` has the detail.

## What 321 knows about driving a harness

```
321 harness notes codex
```

321 gets better at driving harnesses without learning what people did
with them. A harness note is knowledge of a harness: how its flags
behave, what it does when something is missing, what it keeps. Each
says where it came from, and there are four places it may:

| Source | What it is |
|---|---|
| documentation | the harness's own published documentation |
| probe | the real harness, asked made-up questions in a made-up place |
| benchmark | a task of the benchmark, all of which are made up |
| stand-in | a stand-in that behaves as the harness is documented to |

A run of somebody's work is not a source. Something noticed in one
becomes a note only when it has been made to happen again in one of
those four ways, and it is that which is written down. A note from
anywhere else is refused (`t/56-harness-notes`).

The notes are part of the release: `lib/Do321/HarnessNotes.rakumod`,
reviewed and committed like any other file, compiled into the program.
Nothing is fetched and nothing is sent. A note grants nothing and
changes no policy. Most say what 321 already does about them.

A harness updates itself. `tools/bench versions FILE...` sets the same
benchmark tasks side by side across the versions they were run on, and
says where a later version did worse, given three runs on each. That is
where a new note starts; it is a candidate until someone understands it.

What this cannot learn: a quirk that shows only on real work stays
unknown until it is reproduced on made-up work.

## Which harness to use

```
321 harness recommend b1ll
```

Advice, never a choice made for you. 321 goes on taking harnesses in
its own order, and `--harness` names another; nothing routes work by
itself.

- Only harnesses that may have the work are weighed. The grants and
  policy (provider, state, reach) are settled first, and no record
  brings back a harness they refused.
- It reads this machine's own runs of the agent and what you said came
  of them (`321 outcome`). Nothing is sent, and nothing is read from
  anywhere else.
- A finished run nobody judged is not evidence. Fewer than three judged
  runs on a harness is not evidence. One harness with a record and
  another with none is not a comparison. In each case it says so and
  gives the order 321 takes them in.
- With enough on two, it advises the one whose work was accepted more
  often, shows the counts, and calls it a lean when there are few. Cost
  is shown beside and never outranks whether the work was accepted.

## Where the work goes

A harness sends the work to whoever runs its model. Policy can name the
providers work may go to, and it is applied before a harness is chosen:
`docs/confidential-learning.md`.

## Not built

| Harness | State |
|---|---|
| Pi | planned: it has no ACP mode of its own, only a third-party bridge |
| Goose | planned: read against its documentation (1.61.1), not installed here. Its one tool for reading is its shell, so it could not be held to reading alone |
| Cursor | planned: its command line is now documented as Grok Build (`grok agent stdio`); not installed here |

A harness with a command-line interface can be taught to 321 in one
short class: `docs/harness-authors.md`.
