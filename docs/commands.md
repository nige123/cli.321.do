<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Slash commands

Type `/` in Mission Control and the palette shows every command here, best
match nearest the prompt. `↑` and `↓` move the lens, Tab completes, Enter
does it and Esc closes the palette. On the command line the same commands
are `321 /NAME ...`, and `321 commands` lists them.

A command is what you ask 321 to do. A skill is what an agent knows about
how to do it, the agent does the work, a harness gives it the means, and 321
resolves the command, grants what it needs, runs it and watches it. A command
is only words and a few names, and it grants nothing.

## Two kinds

**Native** commands are 321 itself and call no model: `/help`, `/skills`,
`/agents`, `/harnesses`, `/runs`, `/cost`, `/doctor`, `/commands`, and
Mission Control's own run words (`/start`, `/steer`, `/hold`, `/resume`,
`/stop`, `/restart`, `/attach` and the rest). Each one's answer opens over
the work until you press a key. It is the same text as the CLI command it
names, for example `321 harness can` for `/harnesses`.

`/skills` takes `list`, `search WORD`, `show NAME` and `improve AGENT`.
`improve` drafts a skill from that agent's kept lessons in this repository
and changes nothing; making it a skill is `321 skills make`, and that step is
yours.

**Agent** commands are a request written once, which an agent carries out
as an ordinary run. 321 brings four: `/review`, `/test`, `/security` and
`/explain`. You can add your own as Markdown files.

## Writing one

```markdown
---
name: changelog
description: write the changelog entry for what changed
argument-hint: "[version]"
agent: b1ll
skills: [acme/changelog]
requires: [repo.read, repo.write]
invocation: user
context: current
---

Write the CHANGELOG.md entry for $ARGUMENTS from what changed since the
last tag.
```

| Field | Meaning |
|---|---|
| `name` | lower-case letters, digits and hyphens. Without it, the file's name is used |
| `description` | required: what the palette and `321 commands` say it does |
| `argument-hint` | what it takes, shown as you type. `<...>` means it needs words before Enter runs it |
| `agent` | who does it. Without it: the agent named with `@NAME`, else the one the lens is on, else the only one configured |
| `skills` | installed skills (`PUBLISHER/NAME`) given to the run, as `--skill` would give them |
| `requires` | capabilities the run needs. These are asked for: the agent's package and the trust file grant them or refuse them, exactly as for `--grant` |
| `invocation` | `user` (the default), `agent` or `both`. Only `user` and `both` are offered in the palette |
| `context` | `current` (the default), or `isolated` for a git worktree of its own |

In the body, `$ARGUMENTS` is everything typed after the command, and `$1` to
`$9` are its words. Any words the body does not place are added at the end,
so nothing you typed is lost. Before the words you can put `@NAME` to choose
the agent and `--harness NAME` to choose the harness, for example
`/review @b1ll --harness codex src/`. A harness that cannot hold the run to
its grants is refused by the runtime, as for any run.

`321 commands check` reads every command file here and says what is wrong
with each one. `321 commands show NAME` says what a command asks for and
where it comes from.

## Where commands come from

When two commands share a name, the nearer one wins:

1. **native**: 321's own words. No file can take one of these names.
2. **project**: `.321/commands/*.md` in this repository. Commit them to share them with whoever works here.
3. **personal**: `~/.321/commands/*.md`, which are yours on this machine.
4. **builtin**: the agent commands 321 brings.
5. **skill**: every installed skill, by its own name. Running one gives the agent that skill and asks for what the skill requires.

A command that loses to a nearer one is still there under its scope, for
example `/builtin:review` or `/project:help`.

To share with an organisation, make a skill and publish it to the registry,
private to your account (`321 skills publish`). Once it is installed it is a
command by its name. Command files themselves are never sent anywhere: 321
reads them from the two folders above and from nowhere else. A repository's
commands are seen only inside that repository.

## What a command cannot do

- Grant anything. `requires` is checked against the agent's package (what it
  requires, plus what it lists as optional) and against the trust file's
  ceiling. Anything outside those is refused before a run starts, with the
  reason.
- Run shell. The body is words for the agent. The agent's tools are what its
  grants allow, enforced by the harness and checked by the runtime.
- Approve. Exact-action approvals stay where they are.
