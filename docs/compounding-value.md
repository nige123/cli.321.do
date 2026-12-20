<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Agents, skills and lessons: who owns what

How agent work gets better over time without anything confidential
leaving the place it was learnt. This is the part the 321 runtime plays;
the command reference is `docs/reference.md`, under "Getting better".

## The four things

| Thing | What it is | Who owns it |
|---|---|---|
| **Agent** | An identity that does work. The same agent wherever it works. | Its publisher |
| **Skill** | Know-how a person wrote: how to do a kind of work. It has versions. | The publisher, organisation or person who wrote it |
| **Place** | Where work is done: a repository, or a place a work system keeps. | Whoever keeps it |
| **Lesson** | What an agent learnt from doing work in one place. | That place |

A skill and a lesson differ in where they came from, not in how secret
they are. A person writes a skill. Work teaches a lesson.

## The three rules

1. **Everything has one owner for life.** A skill belongs to whoever
   wrote it. A lesson belongs to the scope it was learnt in, and is kept
   only where that scope's owner keeps it: the repository, or a knowledge
   store named in policy for more than one. Nothing is
   moved, shared onward or widened.
2. **Knowledge goes in with the agent; nothing comes out by itself.** An
   agent at work is told its own skills, the skills it is given, and the
   lessons of the place it is working in. Whatever the work teaches is
   kept in that place and nowhere else.
3. **Going wider is authorship.** A person who may read a lesson can
   write a skill from it, in words they have read, for a wider audience.
   The lesson stays where it is. Nothing sends words wider that a person
   has not read and kept.

A lesson is advice. Neither a lesson nor a skill grants a permission or
changes an IZ4 promise.

## Who keeps what

| System | Keeps | Never keeps |
|---|---|---|
| **A registry** | Agents and skills: their versions and who published them | Lessons, what came of a lesson, or anything about a place of work |
| **The 321 runtime** | A repository's own lessons, in that repository; a person's own skills; its record of runs on this machine | Lessons that follow a person from one repository to another |
| **A work system** | Its places, their members, their lessons and what came of them | |

321 does not know what a work system's place is, and needs no work
system. It asks a registry for agents and skills and for nothing about a
lesson.

## How lessons reach the agent

- **Through a work system.** The work system puts the place's lessons,
  and the skills it gives the agent, in the work package it issues. The
  runtime tells them to the agent and keeps no copy. It adds nothing of
  this machine's to that package, and learns nothing from the run: what
  a person says of the result is recorded as an outcome, and the work
  system keeps the place's lessons.
- **With no work system.** The runtime reads the lessons in the
  repository the run works in (`<repo>/.321/lessons`). They are files,
  reviewed and committed like any other there. A run in one repository
  is never told another repository's lessons, and outside a repository
  there are none.

What a person wants an agent to do everywhere is not a lesson. It is a
skill they wrote, kept as one: `321 skills always mine/NAME` gives it to
every run they start.

## Work issued elsewhere

Terrain, the accumulated understanding of a place, is defined in
`docs/terrain.md`.

A work system (123.do, or any other) supplies the work and its
authority; 321 supplies the working understanding of the place the work
is done in; IZ4 governs both.

Issued packages join the local Terrain only through an
authorised relationship. Retrieved understanding may inform execution
but never expand authority.

The relationship is a link a person makes (`321 operations link OPERATION
KIND:ID`), or one an issuer a person trusted once makes for each piece of
its signed work (`321 issuers trust`, `docs/decisions/0008-issuers-join-terrain.md`):
the work reference, opaque
and compared whole, tied to a local operation. A package carrying a linked
reference runs on a new step of that operation, is told the step's dossier
beside the package (never in it: the package stays byte for byte as
issued, and its objective, authority and done conditions with it), and
leaves its report there. Its receipt names the step and the digest of
what it was told, not what was told. A package with no link, or whose
link is suspended, is told nothing of the place. It teaches no lesson
here either way. The design and its tests: `docs/decisions/0007-tracks-and-trails.md`,
`t/91-work-links.rakutest`.

## An agent's own skills, and the harness it is on

An agent has skills: the ones its package ships. They come with the agent
from its publisher, so the runtime tells them to the harness on every run,
whoever issued the work. Each is told as words that add no permission.

A skill may say which harnesses it is for, in its `SKILL.md` frontmatter:

    metadata:
      harness: claude_code

A skill that names a harness is told only on a run placed on it. A skill
that names none is told on every harness. So an agent can carry one skill
for driving any harness well, and one for each harness it knows.

## An agent's own IZ4

An agent is software, so it may carry an ordinary IZ4 at the root of its
package: what it is for, who for, and what it promises wherever it works.
The package's digest covers the file, so the promises are bound to the
version that was pinned.

The runtime hands the agent its IZ4 word for word on every run, beside the
IZ4 of the project the work is in. Neither loosens the other. Where the two
cannot both be kept, the agent does not do that part and reports blocked,
naming the promises, so a person decides. The runtime parses neither file:
iz4 is the reader of an IZ4.

## How it improves

**Work teaches the place.** A person accepts a result, corrects it,
rejects it or steers the run. A correction, a rejection or a steer, in
the person's own words, becomes a lesson on trial in the repository the
run worked in (`321 outcome`). It is told to the next work there. What
people say of those results is its evidence: enough accepted results and
it is kept, enough that were not and it is reverted. A person can keep,
revert or remove a lesson at any time, and the evidence never moves what
a person decided. A run that merely finished is not evidence.

**A kept lesson can become a skill.** `321 skills make NAME LESSON...`
writes a skill from kept lessons the person names, refuses words that
show a path, an address or a secret, and shows where the words are to be
read. `321 skills draft AGENT --json` gives another program the same
draft to offer a person. The lessons stay where they are.

**A skill can go wider.** `321 skills publish mine/NAME` sends a
person's own skill to the registry, private to their account; making it
public is a person's act there.

Each place is measured by itself: `321 value` counts, place by place,
how many results were accepted and how often a person had to step in. A
figure with too little behind it is shown as unknown, never as zero, and
savings are estimated only against a baseline a person stated.

## What is deliberately not built

- Nothing crosses between places automatically, not even counts.
- The runtime sends a registry nothing about a lesson or a place.
- No model is asked to write a lesson: only a person's words become one.
