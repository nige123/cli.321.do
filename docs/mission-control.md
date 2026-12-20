<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Mission Control

Mission Control runs on Linux for now. On macOS and Windows the rest of 321 works, and `321` on a terminal shows the help.

Runs that outlive the terminal, watched and steered from one screen.
Processes do the work. Files carry the messages. Mission Control presents the state.

Mission Control is part of `321`: its words are `321`'s own, in the
registry that help, typo suggestions and shell completion all read.

| Command | What it does |
|---|---|
| `321 tui`, or `321` alone | opens Mission Control (`321` alone in a pipe prints help, as before), only when stdin and stdout are terminals, without `--json` or `--brief` or `DO_321_BRIEF=1`, and with `TERM` not `dumb`; with `--brief` or `--json` it lists the runs as records instead |
| `321 start <agent> <request...>` | starts a run that keeps going when the terminal closes |
| `321 attach <run>` | opens Mission Control on one run; in a pipe, prints its phase |
| `321 stop <run>` | asks the run to stop through its inbox and waits for its own evidence |
| `321 stop <run> --force` | stops a run whose host is not answering, by process identity |
| `321 start --harness <name> --isolate <agent> <request...>` | the same, on the harness named, in a worktree of its own |
| `321 start --package <file> [--workspace <dir>] [--continue\|--follows <receipt>]` | hosts a work package something else issued, as it stands: the run id is its packageId; a continuation (`--continue`, the same package going on) gets an id of its own; a follow-up (`--follows`, a new package after another's run, such as the next turn of a talk) keeps its own id and budget, and takes the earlier run's harness session on when it runs on the same harness in the same workspace |
| `321 restart <run>` | a new run of an ended run's request, with its own id and budget; asks first on a terminal, and takes `--yes` in a pipe; `--harness` runs it on another engine |
| `321 harness can` | the harnesses this machine has, whether 321 drives each, and what each can enforce |
| `321 tui --brief` | one record per run: id, phase, outcome, agent, harness, request |

A run is named by its id or the last three characters of it.

Each Mission Control session writes `~/.321/logs/tui.log` (yours alone:
0600 in a 0700 directory; `DO_321_TUI_LOG` names another file): every key
and what it changed, every line sent, everything the screen said back,
and any error with its backtrace. A single character being typed is
logged as `typed`, never itself; a line sent is logged whole. Past 1 MB
the log starts again, keeping one before as `tui.log.1`.

Beside it, `~/.321/logs/cli.log` is 321's record of how it is used at the
shell: one JSON line per command a person types, with the command word,
its options and arguments, the form the answer took (screen, plain,
brief, json), whether a terminal was there and how wide, the exit code,
how long it took, and any usage help 321 had to show. A request to an
agent, a steer or words to find are counted (`free`), never kept. The
hooks a harness calls and the processes 321 runs for itself write
nothing. It is yours alone, never sent anywhere; `DO_321_INTERACTIONS=0`
keeps nothing, `DO_321_CLI_LOG` names another file. It is there so the
people who shape 321 can read back where its words helped and where they
got in the way.

## How a run is hosted

`start` builds the work package through the CLI's own builder, so trust,
grants and the policy ceiling are exactly those of `321 <agent> <request>`.
A run started here carries no approval. It then starts a host in a
session of its own with `setsid`. The host:

- records who it is in `host.json`: pid, start time, boot id;
- runs the unchanged runtime, `321 run --package FILE`, as its child, under
  `setpriv --pdeathsig TERM`;
- is the only writer of `events.jsonl`;
- takes requests from `inbox/`, numbers them in arrival order, and hands
  them to the runtime as directives;
- is the subreaper of everything below it. When the runtime ends, it stops
  whatever the agent left running and records each process.

The runtime writes the receipt, and nothing changes a receipt.

## The screen

Below 80 columns or 22 rows the crew folds into one line. From 150
columns the crew is a rail at the left, the conversation is in the middle,
and the selected run's evidence is at the right: harness, attempts, tools,
cost with its basis, the host and its heartbeat, the processes below it
with their CPU and memory, the open control, the receipt.

The screen is laid out as 123's is, so a person at home in one is at
home in the other. From the top: the mark and the name (`❮▣❯ 321·do`)
with how things stand, and `nothing waits on you` when nothing does;
the runs; what the run under the cursor has said, filling its space
from the bottom so the newest stands just over the choices; **the
3 2 1**; the prompt; a row for what is said back; and the keys, each in
brackets with its word, in the middle of the last row. The rule over
the section that has the keys is blue, and no other.

### The 3 2 1

Three things to do about the run under the cursor, counted down to the
prompt. 123 offers a Step's 1 2 3; here the count runs the other way,
so 1, the first thing offered, stands nearest the prompt.

        3. Stop it            /stop
        2. Hold it            /hold
        1. Watch b1ll alone
        b1ll KD2 ❯ Say something to b1ll, or / for a word

What they are follows the run's state: a run at work can be watched
alone, held or stopped; a held one carried on; a finished one looked at
(its evidence), asked for more, or run again; one that did not finish
run again. Beside a choice is the word that does the same at the
prompt, so the words are learnt by using the choices. A choice is as
careful as its word: stopping and running again still ask first, and
holding and carrying on do not, because either undoes the other. There
are always three rows for them, so nothing moves as the cursor goes
from run to run. The strip has none.

| Key | Does |
|---|---|
| `1` `2` `3` | does that choice: on the runs, and at an empty prompt (once something is typed, a digit is a character) |
| Enter | on the runs, does the first choice; at the prompt, sends what is typed to the run under the cursor: a steer while it works, and once it has ended the agent's next run, going on from that one |
| ↑ ↓ | at an empty prompt, Up walks the choices from 1, the blue `❯` before the one it is on and Enter doing it; Up past the last is back on the runs, and Down from the runs is the prompt |
| ← → | another run |
| Tab | the next run that needs you; with none, the next run |
| Esc | back one level: from a choice to the prompt, from the prompt to the runs, from one job alone to every line. At the top it stays |
| Alt-Enter | a new line in what you are typing; the input area grows with the text, up to eight rows or a third of the screen, then scrolls with the cursor and says how much is above |
| `/edit`, Ctrl-G | opens what you are typing in your own editor (`$VISUAL`, else `$EDITOR`, else `vi`); what you save comes back to the prompt, and nothing is sent until Enter |
| `e` `n` `t` `v` `h` `q` | on the runs: the evidence, a new run, the table or the lines, which runs are shown, help, leave |
| `/find` | finds words in the conversation; Enter again for the next older |

No letter does anything to a run, as none does on 123: `h` is help on
both. What is done to a run is a choice or a word.

### Please fix this

`/help`, or a slash alone, puts every word and key of the screen over
the work; so do `h` and `?` when the arrows are on the runs. Any key
puts it away and does nothing else.

A line with the word `pft` in it, anywhere, is a note for whoever mends
321 (`the footer is cut off pft`, or `/pft the footer is cut off`). It
is sent to no run. It is written to `~/.321/logs/pft.log` with where you
were, the last thirty lines of the screen's own log (`tui.log`: every
key and where it went, never the characters typed) and the screen as it
stood, so what was odd can be read back and not guessed at. The file
stays on this machine, readable by you alone; nothing is sent anywhere.

When a run finishes, or comes to wait on you, the row over the keys
says so once (`✓ b1ll KD2 is done: fix flaky t/19-status`). What ended
before the screen opened is not news and is not said.

A run that something else issued says where it came from, beside its
request and in the evidence: the issuer and the references its package
carried, word for word (`from api.123.do: track shop.example, step
200`). A run started here says only that. Nothing is said that the
package did not carry.

A control sent from the screen says its shell words once it is sent
(`stop requested for BEA K3F · CLI: 321 stop K3F`), so the words learnt
here work at the shell. Only words the shell takes get one;
`DO_321_HINTS=0` leaves them out. `DO_321_MOTION=0` keeps every mark
still: the words carry the state by themselves.

The first time Mission Control opens on a machine, a welcome plays
before it: the launch the site opens on. Three rockets stand on the sea
at night, each a harness with its name down its side (Claude Code,
Codex, Gemini), its number under the name and 321's mark ❮▣❯ under
that, and in the window at the top of each the same six agents
together, each in its own colour, pulsing in its own time and glowing
on the glass: your agents, whichever harness carries them. It is a countdown: rocket 3, nearest
the shore, lights first, then 2, then 1, and each climbs faster and
faster until it and its plume have left the top of the screen. When
the sky has been empty a moment they come back in the same order, each
on a short burn, slowing as it comes, until it stands on its pad again;
each plume lights the water under it. At the left the count is said as it goes (`3 · 2 · 1 ·
do`, in the brand's blue), then `Your agents. Your harness.`, and under that your agents by
name where you have them (the names in your trust file, then the
registry you synced; none is written into 321). On a screen too short
to write a name down its rocket, the name is written on the water under
its pad; on one too small for the scene, the count is said alone. Then
the scene fades and the mark grows large in the middle, `321·do`
and `Ready. Set. Do.` under it (Set is also what agents learn, set in
over time), then `Launch Agent Missions`, and the person by their login name; its
heart beats twice, a slow swell of light in the core, less in the ring,
least in the brackets, the shape never moving; then the mark goes small
onto the screen, where it is the lens. About thirteen seconds. Any key ends
it and is spent doing so: it reaches nothing under it. It starts,
approves and changes nothing, and is never shown to a pipe.
`321 tui welcome` plays it again; with `DO_321_MOTION=0` it is the mark
alone, still, for two and a half seconds. `~/.321/welcomed` records that
this machine has seen it.

`321 tui demo` shows Mission Control with work in it, and runs nothing:
the welcome, then a made-up day on which a crew is at work and one of
them waits on an answer. The missions go on by themselves, `/start hal`
sends Hal out, and an answer to the one who waits carries them on. No
agent, harness or model runs: every event is written from the demo's
story into a home of its own, which is removed when you leave, and your
own `~/.321` is not read or written.

It tells one of two stories, by the date:

- **Launch day**, for most of the year. A shop's release 2.4 is nearly
  out: Ada, Bea and Fin are finishing, Cal asks when to move the orders
  table, and `/start hal ship release 2.4` ships it.
- **Christmas Eve**, from 1 December to 6 January. The reindeer are out
  delivering, Comet has found no chimney in Sydney, and `/start hal
  light the way through the fog` sends Hal out. It was written for the
  Raku advent calendar of 2026.

`321 tui demo launch` and `321 tui demo christmas` play one whatever
the day.

Hal is the demo's agent, so asking for Hal where nobody has set up an
agent of that name opens the demo: at a terminal, `321 hal prepare the
sleigh` plays the welcome, says first that this is the demo and that no
agent runs, and sends Hal out on those words. It is `321 tui demo hal
<request...>` under another name. An agent of your own called `hal` is
always the one that answers; and in a pipe, or for a program asking for
records, Hal is refused as any name nobody set up is, with the demo as
the next step.

An agent is named on the input line by its short name, with or without
an `@`: `/start b1ll tidy the README` and `/start @b1ll tidy the README`
are the same, and a line that begins `@b1ll` is work for b1ll, a new run
of its own. Tab finishes a name being typed after `@` or after `/start`,
anywhere in what is typed; the row under the prompt lists who it could
be, under the `@`, and Tab takes the first, shown in bold, as on 123. The names are the ones in your trust file.

A run that said something since you last looked at it is marked new. A
steer is shown at once as sending, and as unconfirmed when its run has not
taken it within five seconds. A running run whose host has not written its
status for ten seconds says so; whether it is lost is still decided by
the kernel, not by the silence.

## Agents and harnesses

An agent is the crew: its name, role, character and package, installed
once. A harness is the engine a run uses: Claude Code, Codex, or 321's own
procedure executor. A run binds one agent package to one harness, one
workspace and one request:

    agent + harness + mission = run

So Bea on Claude Code and Bea on Codex are two runs, each with its own id,
log, inbox, receipt and controls, and stopping one never touches the
other. The screen leads with the agent and shows the harness beside it,
quieter: `BEA  claude` and `BEA  codex`. The evidence pane lists what that
harness can and cannot do.

**What a harness can do comes from its adapter.** Each adapter states
which features it enforces (tool allowlist, network off, turn and spend
limits, structured output, event stream, resume, graceful stop, live
steer, hold). Mission Control turns those claims into words ("steer
between steps", "keeps the network off", "no spend limit") and offers
only the controls that follow from them. Nothing on the screen is keyed
to a provider's name, so a new adapter is shown correctly as soon as it
is registered.

| | Claude Code | Codex |
|---|---|---|
| tools held to the grant | yes, by an allowlist | no: its sandbox limits effects, not tools; its web search and MCP servers run outside it |
| network off | no | yes, by its sandbox (tried: no host resolves) |
| turn and spend limits | yes | no |
| steer | between steps | between steps |
| hold | ends the step | ends the step |
| cost | dollars, as it reports them | tokens only, with the cost marked unreported |

**Choosing a harness.** `--harness` names one, and `bea on codex` in the
new-run line does the same. Without one, the runtime picks the first
harness able to enforce what the package needs. Either way, the runtime
checks the choice again: a harness that cannot enforce a requirement is
refused, never used with the requirement waived.

**Workspaces.** Two runs that can write never share a workspace. A second
one waits its turn (see *Waiting its turn*), or is started with
`--isolate`, which gives the run a git
worktree of the workspace at its last commit, under `~/.321/worktrees`.
Changes not yet committed are not in it. The run never commits. You
review what it did there, take it, and remove the worktree with
`git worktree remove`.

**Running again on another harness** makes a new run of the same request
with its own budget. It names the old run and that run's receipt
digest, gets a fresh worktree if the old run had one, and carries no
approval or grant. Nothing of the old harness's session moves across.

## The flow

The screen opens on the flow, an hourglass, drawn
from the runs on disk alone: what is coming in at the top, by where it
came from; the agents, many; the harnesses in the neck, every one that
is here, with what is at work on each; and what is done piling up at
the bottom, by the field where you are.

    INCOMING  123  □  □
    AGENTS    ❮■ 1da❯   ■ b1ll ×2   ■ m1ra   ■ t1na
    AT WORK   Claude Code  ▣  ▣    Codex  ▣  ◧    Gemini
    DONE      ■  ■  ■  ⊠  ■  ■  ■  ■  ■  ■  ■  ■
              ■  ■  ■  ■  ■  ■  ■
    ↓ 40

Every mark is a run, and every agent and harness a place, and the lens
walks them all: the arrows within a part, up and down between parts,
and in the pile through time, newest first; Tab and Shift-Tab go from
part to part and on to the field. Marks stand three columns apart, so
the lens fits about any one. A run keeps its agent's colour, at work
and done; the shape says its state, and what waits on you (`◧`, amber)
and what did not happen (`⊠`, red) keep their own tones. The pile has
every run of the last day and scrolls as the lens goes down it, what is
above and below counted. A harness is named whether or not anything is
on it: it is found when the screen opens, without holding it up.

On an agent, the 3 2 1 offers its runs alone: Enter keeps only that
agent's, its others still a step away along the top, and Esc brings
every agent back. That is how to find what one agent did.

The window under the flow is the lens's window: a title bar in reverse
names what the lens is on, and under it that one thing is said in full.

- **A run:** what it was asked, how it stands, its time, cost and
  harness, and its conversation, live, under that. A run that waits on
  you says `◧ NEEDS YOU` first, with its question; nothing goes on
  until you answer. A finished run says its receipt, signed or
  unsigned, and what the agent said of its work, as the agent's word
  and never as proof.
- **An agent:** its byline and its role as the registry you synced
  gives it, what it has in hand now, and what the record on this
  machine says of the last 30 days: runs, finished, median time, cost
  where a harness reported it, outcomes said, how often a person
  stepped in, lessons kept, on trial or reverted in the places it
  worked, and the harnesses it ran on. A figure nothing records is not
  shown.
- **A harness:** its version and whether it is here, what is at work on
  it, what it holds to and what it cannot, and its runs of the last 30
  days.

`e` on a run shows its receipt in the lens's window, section by
section: what was asked and what happened; the agent, harness and model,
and why that harness was chosen; what changed in its workspace while it
ran (by it or by anyone else working there: the runtime sees the
workspace, not the hand); what checked the work, and each condition the
package set with the agent's own answer; what nothing established; the
authority granted and held; the time and the cost with its basis; the
lessons; what was said of it since, by whom and what kind of judge; and
the signature, which says who recorded these claims and that they are
unchanged, never that they are true. `321 receipt show <run>` is the
same at the shell, and `--json` for a program. On a run still going,
`e` shows its live evidence.

In the field, left and right are the field's: the runs hold still
behind it. On a screen 120 columns wide or more the hourglass is a pane
at the left with the lens's window beside it. Nothing moves but the
light of the mark the lens is on.

## A line for each agent

`t` or `/view lines` shows tracklines: a row an agent, time running left to
right. The marks are squares, because these are bots; 123 draws a
person's steps as dots.

      CREW             DONE   NOW     NEXT
      1da               ■ ▪ │ ·     │
      b1ll   +3 ■ ■ ■ ⊠ ■ │ ▣❮▣❯◧ │ □ □
      m1ra                  │ ▣     │

     ▣ b1ll KD2  fix flaky t/19-status
       running a tool · bash · 3:40 · on Claude Code

    ■ done  ▪ no change  ⊟ stopped  ⊠ did not happen  ◧ waits on you  ▣ working  ◫ held  □ next

What an agent has done leads up to NOW, the newest nearest it and older
ones counted. Everything it has in hand stands side by side between two
blue bars, and the bars line up down the screen as one band: what is
happening now is a column the eye runs down. What waits its turn
follows. An agent with nothing in hand has a still point between its
bars. Agents are in name order, so each stays where it was.

A row is marks alone. What a job is, is said for the one under the
cursor, in the two lines beneath: the agent, the run and its request,
then how it stands, the time it has taken, what it has cost and the
harness it is on. What can be done to that job is the 3 2 1, over the
prompt. The key to the shapes sits
beside the headings on a wide, short screen, or on a row of its own on a tall
one. A large screen (140 columns by 30 rows, or more) has a panel at
the right instead: the shapes a row each, with the cursor's own picked
out, then the keys for where the person is and how
to move. The screen is kept quiet on purpose: no rules along the rows. A mark's shape says its state and its
colour says where on the operation it is: green for done, blue for now,
orange for next. What did not happen is red, so it is never read as
done. An agent's own colour is on its name. Every mark holds still
and keeps its shape. The one the lens is on is lit by what its run
says: a slow blue heartbeat of light while its host's heartbeat and
its events say it is worked on (none once they stop: the words say it
is quiet), a gentle amber one while it waits on you, one green pulse
as it finishes, then steady. One thing moves on the screen at most.
`DO_321_MOTION=0`, or a terminal of sixteen colours, keeps it steady.

The lens, `❮ ❯` in the family blue about the thing's own mark, is the
one selection on every layout: the operation lines, the table, the rail,
the strip, the 3 2 1 (`1.` lit is `❮1❯`) and the field (`❮DO❯`, in the same
column). One is lit at a time: where the keys have gone in, the place
they came from keeps its brackets dim. Nothing is painted behind a row.
The 3 2 1 and the field stand in a lens of heavy lines, as 123 frames
its NOW: headed by the run they act on and the ways the arrows can take
the keys (`┏━ b1ll 4W0 ━ ↓ ━┓`), faint blue while the keys are on the
lines and bold once they have gone in. What is said back stands in its
foot. The footer says about three things that can be done now; the rest
are under `h` and `/help`.

NOW is everything in hand: at work, held, and a run that ended waiting
on you, which is your move. It stays there until a run goes on from it;
then it has been answered and takes its place in DONE.

The cursor is 321's own mark closed on a job: `❮▣❯`. The first
choice for a run at work is to watch it alone: the other rows give
their room to that job's conversation. Esc shows every line again.

The screen opens on the lines, as 123 opens on its own. The arrows live
in three places, one above the other: the lines, the 3 2 1 and the
prompt. On the lines, ←→ move along one agent's line, through done, now
and next, and stop at its ends; ↑↓ go to the next agent, landing on
what it has in hand. Down from the last line goes to the prompt, which
names the job and says what it is for (`b1ll 7MY ❯ Say something to
b1ll, or / for a word`). Up from an empty prompt walks the choices and
then is back on the lines.
The conversation is the run under the cursor, and every control acts on
that run. Its evidence (phase, harness, attempts, cost, host, workspace,
receipt) is detail and is out of the way; a finished run's first
choice, `e` on the lines, or `/view evidence`, shows it beside the
conversation (in its place on a narrow screen) and puts it away again. The lines take at most two fifths of the screen; agents past that
are counted above and below, and follow the cursor. `t` goes from
the flow to the lines to a table with a row a run, and round; `/view
flow`, `/view lines` and `/view table` go straight there;
`DO_321_VIEW=lines` or `DO_321_VIEW=table` opens on that view. Below 80
columns the crew is one line, as before.

## The terrain: operations and their dossiers

`t` cycles to the fourth view, or `/view terrain` goes straight to it,
and `DO_321_VIEW=terrain` opens on it (`mind`, its first name, still
works for both). It shows the terrain agents work in, not the runs:

- **At the left, the operations in sight**: those of the repository the
  screen was opened in, of every place with something scheduled, and of
  places where runs on a step are working. A personal operation is `◇`
  (whose it is), a work operation `◆` (its title, and its latest digest).
  Under each operation are its steps, each with a mark and a word from
  evidence: `▣` in hand (an action compiled for it has not ended, with
  the agent), `□` due or with no report yet, `◷` scheduled, `◫` waiting
  on a step or held, `■` done, `⊠` failed or interrupted.
- **At the right, the dossier of the step under the lens**, with
  the IZ4 diamond `◈` at its centre:
  - IZ4: the promises it works under, told whole on every run;
  - DONE: the reports and digests it takes in, why each, and the tokens
    (said to be an estimate);
  - NOW: the action in hand on it, and what else is in flight here;
  - NEXT: what waits on it and what was left open, marked as to
    understand, not to do unless asked;
  - what was left out, and why in a word (a digest, superseded, the
    budget).

  On a narrow screen the dossier sits under the list.
- **Keys:** `↑↓` walk the steps. `Enter` shows why each report was taken
  or left out (`321 operations dossier`), and `o` the report the step last
  left (`321 reports show`), over the work, with no model.

The view reads the files again at most every two seconds, and computes
a dossier only for the step under the lens. Nothing on it is made up:
it is what the operations, reports, digests, claims and pending actions say.

## Waiting its turn

A run that cannot start yet is accepted and waits: phase `queued`. Two
things make a run wait. A run that writes waits for the workspace while
another run is at work there. And where `321 trust now N` stands, an
agent works on N things at once, and a run started past that waits for a
place. The oldest waiting run goes first.

Nothing schedules. Each run's own host waits, looking at the other runs'
evidence, and starts its runtime when nothing is ahead of it. 321 keeps
no queue of work and chooses between nothing: which work comes first is
still the word of whoever started it.

A waiting run is a run: it has its id, its package and its inbox.

- `321 stop <run>` ends it having done nothing. The runtime writes the
  receipt, `stopped`, with no attempt on it.
- `321 resume <run>`, or Go now on the screen, starts it at once, ahead
  of its turn.
- A steer is kept, and given to the agent when it starts.
- A package that expires while it waits is put to the runtime, which
  says so on the receipt.

`321 start` says when a run waits, behind which run, and how to let it
go. This holds for runs started here, at the shell or from Mission
Control. A package another system issues (`321 start --package`) is
hosted as it stands and does not wait: that would change what the
issuer is told, and is proposed to 123.do, not made.

## The run directory

`~/.321/runs/<run-id>/`, mode 0700. Each file has one writer.

| File | Writer | Meaning |
|---|---|---|
| `run.json` | launcher, once | what was launched; `continues` names the run it is again of, and that run's receipt digest |
| `work-package.json` | launcher, once | the package as issued |
| `host.json` | host, once | who is running it |
| `live` | host | exists from host start until the end is written |
| `events.jsonl` | host | what happened, in order, `seq` without gaps |
| `status.json` | host, atomic replace | a cache of the folded state, never proof, with `usage`: CPU and memory of the processes below the host, from `/proc` |
| `tree.json` | host, each heartbeat | the processes below the host, by identity |
| `inbox/` | any client | `<ULID>-<kind>.json`, written whole and renamed in |
| `queued` | host | exists while the run waits its turn; nothing has run |
| `receipt.json` | the runtime, once | the outcome |
| `ended.json` | first to prove it | an end the host could not record, with its basis |

The inbox carries `steer`, `clarify`, `hold`, `resume` and `stop`, and
nothing else. No file can approve, grant or widen anything. A directive is
read only when it is a regular file, owned by this user, private, well
formed, and addressed to this run. Anything else is moved to
`inbox/rejected/` and logged as `directive_refused`.

`~/.321/runs` must be on a local filesystem. On NFS, SMB or FUSE a
rename or an exclusive create may not mean the same thing to every
reader, so `start` refuses and says to set `DO_321_HOME`.

A run's log keeps everything up to 64 MB. Past that the agent's own words
are dropped and the log says so once (`log_truncated`); tool calls,
controls and the end are still recorded. A screen keeps the newest 2,000
lines of a conversation in memory and says how many earlier ones are only
in `events.jsonl`.

## Phase and outcome

`phase` says where a run is in its life: starting, queued, running, blocked, held,
stopping, ended, lost. `outcome` says how it ended: the receipt's word,
or `lost` when it ended and nobody knows how. A run is `running` only
while its host is that very process. A pid whose start time or boot
differs is not the host. A receipt always wins over `ended.json`.

`stop` and `attach` exit 6 for a lost run. `lost` and exit 6 are
Mission Control's own until they are agreed into the shared outcome
vocabulary.

## Talking to an agent whose run has ended

The prompt stays on an ended run. Words typed there begin a new run of
the same agent in the same workspace, and it goes on from the ended
run's receipt: the runtime resumes the agent's harness session where the
harness can (`session_continue`), so a question like "what did you
change, and why?" is answered with that work in mind. It is a run of its
own, with its own id and budget, a new package, and no approval carried
over; its receipt names the run it follows (`follows`) and the receipt
digest it read. Nothing asks first: the words are yours. A lost run has
no receipt to go on from; `/restart` runs its request again.

## What hold and steer do today

Today's Claude Code adapter has no live input. **Hold** ends the agent's
current step now and waits, and **resume** continues the same
conversation. **Steer** ends the current step, and the agent continues
with your words. The screen says "taken" when the runtime has applied a
steer. It never says the agent obeyed.

## Known gaps

- Codex is registered, and is chosen only where its claims cover the
  package. It has a sandbox, not a tool allowlist, so a package with tool
  grants is refused on it, and the receipt names what it cannot enforce.
  Whether a sandbox may count for some grants, per grant and with its
  basis in the receipt, is the owner's decision. Codex also needs
  `codex login`.
- 123.do cannot yet ask for or limit a harness. The owner's trust policy
  (`adapters.preferred` and `adapters.denied`) already can. A work
  package field for it is a change to the shared contract with 123.do,
  and is proposed rather than made.

- `321 run` ignores SIGTERM once its stdin has closed. When a host is
  killed outright, its runtime and harness keep running until
  `321 stop <run> --force` finds them through `tree.json`.
- The streaming Claude adapter is not built yet. It would give live
  steering, a true hold at the tool boundary, and interrupt.
- macOS has no `/proc`, subreaper or `setpriv`, so this is Linux first.
