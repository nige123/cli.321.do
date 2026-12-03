# Skills, capabilities and the harness that facilitates them

An agent is who. A skill is what the agent knows how to do. A tool lets
it act. A harness facilitates the work. 321 finds, selects, equips and
governs the harness, and the IZ4 says what must stay true whatever is
chosen.

321 is not a lowest common denominator over harnesses. Where a harness
has something of its own that does a job well, 321 turns it on for the
run that is granted it, and for no other. The first such thing is a
browser: Claude Code's own Chrome integration, under the grant
`browser.local`.

## The chain

    skill requires a capability
      -> the run must hold that capability as a grant
        -> only a harness that can facilitate it, and hold the run to
           exactly its grants, may have the work
          -> 321 turns on the harness's own means for that run

Nothing in the chain names a harness. A skill says `browser.local`; it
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
      requires: browser.local
      prefers: repo.read
    ---

or in its description on a registry (`skill.json`): `"requires":
["browser.local"]`, `"prefers": [...]`. The names are capabilities, the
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

`browser.local` is acting in the browser on the person's own machine,
with the sign-ins it holds.

What 321 does:

- Starts Claude Code with `--chrome` only for a run granted
  `browser.local`, and with `--no-chrome` for every other run. Off is
  said outright: a person may have the browser on for all their own
  sessions, and that choice was not made for a run.
- Allows the run these tools of the integration and no others: the tab
  tools (context, create, close), navigate, read page, page text, find,
  the pointer and keyboard, form input, the page's JavaScript, console
  messages, network requests and window size.
- Does not allow: the two tools that send a file from the machine to a
  site, the batch tool (it runs the others unlisted), the tools that
  choose another browser, and the screen recorder.
- Refuses the grant unless the package's network is `open`: a browser
  reaches the web.
- Refuses it where policy holds runs to their workspace (`reach:
  workspace`) or keeps nothing of the work (`state: none`): a browser
  reaches beyond the one and keeps what it visits.
- Refuses the run when the extension is not registered with a browser
  on this machine, when Claude Code would run on an API key (it keeps
  its browser off then), and on Windows Subsystem for Linux.
- Every other harness has no means for `browser.local` and says so.

### Seen on the real harness, 2026-12-03

Claude Code 2.1.335, signed in, the Claude in Chrome extension
installed:

- Started with `--chrome` and no terminal, it listed twenty browser
  tools and its browser server answered. Started with `--no-chrome`, it
  listed none. Its documentation does not say whether the browser works
  without a terminal.
- A run through 321 granted `browser.local` alone opened
  `https://example.com`, searched and read the page, and closed its
  tab. The run cost $0.28 as the harness reported it.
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
- That a run not granted `browser.local` cannot reach the browser was
  seen in what Claude Code lists when started, not by a run that tried.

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

## Decisions that are a person's

- Whether `browser.local` should be one grant or split (reading pages
  against acting on them). It is one today.
- Whether a browser run may ever be allowed under `reach: workspace`.
  It is refused today.
- Whether evidence of earlier runs should ever choose a harness without
  a person. It does not today.
- Which sites a browser run may visit, if that is to be held: it would
  need a means outside Claude Code.
