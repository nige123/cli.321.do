<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 321

**Mission control for agents.** You give the order. 321 launches the work
on a harness, such as Claude Code or Codex, and keeps you in command:
steer, hold, stop. [321.do](https://321.do)

## Why use it

- **Agent tools change every month. Your agents should not.** An agent is
  the same whichever harness runs it. 321 places it on one that can
  enforce what it needs, and refuses one that cannot.
- **You stay in command.** Watch every run on one screen, and steer, hold
  or stop any of them while it works.
- **Proof, not promises.** Every run ends with a receipt you can check:
  what ran, what changed and what it cost.
- **Your machine, your server, your repository.** No account, no service.
  Free, Apache-2.0.

## What it does

```
321 <agent> <request...>        hand an agent the work; the receipt says what happened
321                             Mission Control: every run on one screen
321 start <agent> <request...>  a run that keeps going when you close the terminal
321 steer <run> <words...>      say something to it while it works
321 stop <run>                  ask it to stop, and wait for its own word
321 value                       what the work cost, and what it saved
```

Agents get better with use: `321 help learning` covers the lessons a
repository keeps for the work done in it, which you can try and take
back, what came of each run, your own skills and those from the
registry, and each agent's record there: how its versions have done, as
the people who ran them reported. Adding your own reports is off until
you turn it on.

Inside Mission Control the same words start with a slash: `/start`,
`/steer`, `/hold`, `/stop`. Anything else you type goes to the run you are on.
The agents are listed at [321.do/agents](https://321.do/agents).

## Install

Download the file for your system from
[321.do/download](https://321.do/download) or the
[releases](https://github.com/nige123/cli.321.do/releases). Check it,
then put it on your `PATH`:

```
sha256sum -c 321-linux-x86_64.sha256
chmod +x 321-linux-x86_64 && mv 321-linux-x86_64 ~/.local/bin/321
321 doctor
```

Later, `321 upgrade` fetches the latest release, checks it against the
sha256 published beside it, puts it where this one is and keeps the one
it replaced; `321 upgrade check` only looks. 321 never looks for a newer
version by itself.

Each file stands alone. To build one from source, use
[Raku++](https://github.com/ash/rakupp):

```
rakupp -I lib --aot --standalone bin/321 -o dist/321
```

With Raku++ already installed, its installer fetches 321 by name from
[Raku.land](https://raku.land):

```
rakupp install Do321
```

That runs 321's whole test suite before it installs, which takes about
half an hour. `rakupp install --no-test Do321` skips the tests.

321 needs Raku++. It does not run on Rakudo, so `zef install` refuses it.

## First steps

See Mission Control at work before you set anything up. No agent,
harness or model runs:

```
321 tui demo
```

Hal is the demo's agent. Until you set up an agent of that name,
`321 hal <request>` at a terminal opens the demo and sends Hal out on
your words.

For a first real run, 321 carries one agent of its own: a reader that
answers a question about the files in the directory you are in, and
changes nothing. It needs a harness on your `PATH`, such as Claude Code;
`321 doctor` says which are here:

```
321 --package-dir "$(321 packages builtin prompt)" prompt "what is in this directory?"
```

The run ends with a receipt: what ran, on which harness and model, and
what it cost. An agent of your own is a package named in the trust
file, and then it is `321 <agent> <request>`: see "Trust and aliases"
and "Agent packages" in [docs/reference.md](docs/reference.md).

Mission Control and its demo run on Linux for now. On macOS and Windows
321 runs an agent in the terminal.

## More

`321 help` shows the commands. The details are in
[docs/reference.md](docs/reference.md) and
[docs/mission-control.md](docs/mission-control.md).
