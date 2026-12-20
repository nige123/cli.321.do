<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Skills, capabilities and the harness that facilitates them

An agent is who. A skill is what the agent knows how to do. A tool lets
it act. A harness facilitates the work. 321 finds, selects, equips and
governs the harness, and the IZ4 says what must stay true whatever is
chosen.

321 is not a lowest common denominator over harnesses. Where a harness
has something of its own that does a job well, 321 turns it on for the
run that is granted it, and for no other. The first such thing is a
browser: Claude Code's own Chrome integration, under two grants,
`browser.read` to open and read pages and `browser.act` to act on
them.

## The chain

    skill requires a capability
      -> the run must hold that capability as a grant
        -> only a harness that can facilitate it, and hold the run to
           exactly its grants, may have the work
          -> 321 turns on the harness's own means for that run

Nothing in the chain names a harness. A skill says `browser.read`; it
does not say Claude Code. A work system that hands 321 a package says
what is granted and nothing about how it is carried out.

## A skill says what it needs

A skill may name capabilities it cannot be carried out without, and
ones it is carried out better with. In its own frontmatter, which the
open skill format allows:

    ---
    name: check-the-page
    description: Open a page in the browser and check what a person would see.
    metadata:
      requires: browser.read
      prefers: repo.read
    ---

or in its description on a registry (`skill.json`): `"requires":
["browser.read"]`, `"prefers": [...]`. The names are capabilities, the
same words grants are made of.

- A skill is words and adds no permission. Saying what it requires asks
  for nothing.
- A skill named for a run (`--skill`) that requires a capability the
  run does not hold is refused, with the capability named. It is never
  given without it to do what it can.
- A skill marked for every run is left out of a run that does not hold
  what it requires.
- A requirement that is no capability this 321 knows is refused: a need
  that cannot be read cannot be shown to be met.
- `prefers` is read and kept; nothing is refused for it. It does not
  yet change which harness is chosen (see "Not built").

A whole example is `examples/check-the-page/SKILL.md`: it requires
`browser.read` and nothing more, so it reads a page and may not act on
it. Named for a run granted `browser.read` with the network open, it
goes to a harness that has a browser. Named for a run without the
grant, it is refused. On a machine where no harness has a browser, the
run is denied and the receipt says which guarantee could not be had.

A skill is a whole folder, kept and sent byte for byte, and a run is
handed it a part at a time where its harness can be watched reading:
`skill-bundles.md`.

## What a harness has of its own

Each adapter says what its harness has that no tool of 321's does
(`native`), and whether that can be used on this machine now
(`native-here`). `321 harness can` shows it, and `--json` carries it
under `native`, with five things kept apart because each is a
different claim:

| | means |
|---|---|
| advertised | the adapter says the harness has it |
| discovered | something of it was found on this machine |
| available | it can be used here now; `reason` says why not |
| authorised | never said by a report: a run may use it only under the grant named in `grant` |
| verified | a run through 321 used it on the real harness, with the version and the day |

A harness advertising a capability authorises nothing. A report about
a machine is not a grant.

## Whether an agent can use it here

`321 agents <name>` says, for each capability the agent's package asks
for or accepts that some harness has a means of its own for, whether a
harness on this machine has it usable now and can hold what the agent
requires:

    here:         what a harness on this machine has of its own for it
      ✓ browser.read by Claude in Chrome on Claude Code; a run needs the grant
      ✗ browser.act by Claude in Chrome on Claude Code: not here: <why>

`321 --brief agents <name>` carries the same as its last field: the
capabilities that are usable here, joined by commas, and nothing when
there are none. A program that offers work to an agent reads that
field: "can this agent drive a browser here" is `browser.act` being in
it.

- An agent whose package neither asks for nor accepts a capability is
  said nothing of it. It could not be granted it.
- This reports a machine. It grants nothing, and a run is still placed
  by its grants and policy: the network must be open, and policy may
  refuse a browser where runs are held to their workspace.

## How a harness is chosen

Selection is what it was, with one more thing to hold:

1. Policy first: where the work may be sent, what may be kept, what may
   be reached, which harnesses a person prefers or denies.
2. Whether the harness is here and ready.
3. Whether it enforces every feature the package and its grants need.
4. Whether it can hold the run to exactly its grants. A harness with no
   means for a granted capability says so and is passed over.
5. Among those left, the order policy and the registry give. Evidence
   of earlier runs (`321 harness recommend`) is advice a person reads;
   it does not route work.

If no harness is left the run is denied with each harness's reason. It
is never given to one that can do less.

## The first slice: a local browser, by Claude in Chrome

The browser is the one on the person's own machine, with the sign-ins
it holds. Two grants cover it, so an agent may be let look without
being let touch:

| grant | lets a run | Claude in Chrome tools |
|---|---|---|
| `browser.read` | open a page and read it | the tab tools (context, create, close), navigate, read page, page text, find, console messages, network requests, window size |
| `browser.act` | click, type, fill in forms and run the page's JavaScript | the pointer and keyboard, form input, the page's JavaScript |

- `browser.act` is never given without `browser.read`: a run granted
  the one and not the other is denied before any harness starts.
- Reading is not acting, and it is not nothing: opening an address
  sends a request with the person's sign-ins, and a site may change
  something on that alone.
- The picture of a page comes from the same tool as the pointer and
  keyboard, so a run that only reads has the page's words and no
  picture of it.

What 321 does:

- Starts Claude Code with `--chrome` only for a run granted
  `browser.read`, and with `--no-chrome` for every other run. Off is
  said outright: a person may have the browser on for all their own
  sessions, and that choice was not made for a run.
- Allows the run the tools of its browser grants and no others.
- Tells the run in its brief what each browser grant means. A grant is
  a word of 321's and no tool carries its name: a run told only
  `browser.read, browser.act` looked for tools called that, found none
  and stopped.
- Does not allow under either grant: the two tools that send a file
  from the machine to a site, the batch tool (it runs the others
  unlisted), the tools that choose another browser, and the screen
  recorder.
- Refuses the grants unless the package's network is `open`: a browser
  reaches the web.
- Refuses them where policy holds runs to their workspace (`reach:
  workspace`) or keeps nothing of the work (`state: none`): a browser
  reaches beyond the one and keeps what it visits.
- Refuses the run when the extension is not registered with a browser
  on this machine, when Claude Code would run on an API key (it keeps
  its browser off then), and on Windows Subsystem for Linux.
- Every other harness has no means for either and says so.

### Seen on the real harness, 2026-12-03

Claude Code 2.1.335 and 2.1.336, signed in, the Claude in Chrome
extension installed:

- Started with `--chrome` and no terminal, it listed twenty browser
  tools and its browser server answered. Started with `--no-chrome`, it
  listed none. Its documentation does not say whether the browser works
  without a terminal.
- A run through 321 granted reading alone opened
  `https://example.com`, searched and read the page, and closed its
  tab. The run cost $0.28 as the harness reported it.
- A run granted reading alone, asked to make one click, had that call
  refused by Claude Code ("Permission to use
  mcp__claude-in-chrome__computer has been denied") and went on to
  close its tab ($0.30).
- A run granted reading and acting clicked the page's link with the
  pointer and read the page it reached ($0.01). Form input and the
  page's JavaScript were not used.
- The same package was denied with the network not open, denied when
  another harness was asked for, and denied with the browser said to be
  absent. None of those started a harness.
- Started with `--chrome` it also connected the account's other
  connectors. None of their tools is on the list a run is allowed, so
  a call to one is denied.

### Not verified

- What happens at a sign-in page, a CAPTCHA or a JavaScript dialog when
  nobody is at the terminal. The documentation says it waits for a
  person.
- The extension's own per-site approval when nobody is there to answer.
  The page used in the probe needed none.
- Any browser but Chrome, and any system but Linux.
- That a run granted neither cannot reach the browser was seen in
  what Claude Code lists when started, not by a run that tried.
- Filling in a form and running a page's JavaScript under
  `browser.act`.

## When a run finds it needs more

A run does not always know at the start what it will need. An agent that
finds part way that it needs a capability it was not granted, or a skill
it was not given, is told to stop. It ends blocked, says what the thing is
for in `blocked_on`, and names each one in `needs`. 321 adds `needs` to
every agent's result schema, so the field is the same under every
harness. Asking grants nothing.

The receipt keeps what was asked under `evidence.needs`. For each name it
says what a person may do:

| path | means |
|---|---|
| `ask` | the package accepts it and policy allows it: a person may grant it, or give the skill, to a run again |
| `held` | the run had it already |
| `refused` | the package denies it, does not accept it, policy does not allow it, or it is not a capability or a skill name. The receipt says which |

The run's screen lists each one under `needs:`, and the next step is the
same request again with `--grant` and `--skill`. Mission Control offers
"Run it again with ..." first, and that runs `/restart --grant ... --skill
...`, which asks before it starts anything. `321 restart RUN --grant CAP
--skill ID` does the same on the command line. A grant added like this is
checked like any other: a capability the package denies cannot be added by
restarting.

A session is not carried from one harness to another. The new run starts
from the request again, with its own budget, in the same workspace, and
picks up whatever the first run left there.

## What is known about a harness, and what is learnt in a place

Two kinds of knowledge are kept apart:

- **Harness notes** (`321 harness notes`) say how a harness is set up,
  driven, limited and recovered. They come only from documentation, a
  probe, a benchmark or a stand-in, each with its version and day, and
  ship with 321. Nothing from a run, a receipt, a lesson or a customer
  may become one.
- **Lessons** belong to the place they were learnt in and stay there
  (`docs/confidential-learning.md`).

What a browser run saw of a page is part of that run and is nobody's
harness note.

## Not built

- `prefers` does not order harnesses. Automatic routing waits on
  comparative evidence; today a preference is recorded and nothing more.
- No rule holds a browser run to named sites. Claude Code's permission
  rules cannot scope its browser tools to a site.
- No other native capability is described yet: other harnesses'
  browsers, sandboxes of their own, extensions and MCP servers a person
  installed.
- A run does not record which native capability it used beyond the tool
  calls already in its events.
- Sending a file to a site through the browser.
- Holding one act on a page to a person's exact approval. `browser.act`
  lets a run click whatever is on the page, a Send button included;
  nothing tells preparing a draft from sending it.
- Saying what was observed of a site apart from what the agent reported.
  A receipt has the browser calls a run made, and no statement such as
  "seen as sent" that 321 established itself.

## Decisions that are a person's

- Whether a browser run may ever be allowed under `reach: workspace`.
  It is refused today.
- Whether evidence of earlier runs should ever choose a harness without
  a person. It does not today.
- Which agent may be granted a browser. Neither published agent's
  package accepts `browser.read` or `browser.act`, so none can be given
  browser work today.
- What sending means under approval: whether a run may ever press Send,
  and what a person approves when it may.
- Which sites a browser run may visit, if that is to be held: it would
  need a means outside Claude Code.
