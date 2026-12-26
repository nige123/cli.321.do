<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Changelog

What changed in 321, newest first. Each entry says what a person or a
calling program will notice. Why a choice was made is in
[`docs/decisions/`](docs/decisions/).

## Unreleased

### Added

- A package can set a target for a measure of its work
  (`completion.target`): the line to cross, the commit to start from,
  the check that measures it and when to stop. 321 tries the work in a
  copy, measures the baseline and every attempt itself, keeps the best
  candidate that passes every check, and stops at the target, the
  budget or when nothing more is gained. Work that meets the target is
  brought into the workspace as edits nobody has committed; work that
  misses it stays in the copy. The receipt's `target` says
  what was measured and why it stopped. `321 --json version` lists
  `completion.target` under `understands`.
- `321 value repeats` says what keeps being done again in this
  repository: the same thing looked up, the same question asked, the
  same correction given, in three pieces of work or more. It is made
  when asked, from what the runs here recorded; it says what it could
  not see, names an experiment for each and changes nothing. `show ID`
  gives the runs behind one, `dismiss ID` puts one aside.
- `tools/bench compare` takes one optional thing away and looks at the
  same work both ways, a pair at a time: with `--stand-in`, made-up
  tasks done by rule with a lesson and without it, and a step's dossier
  against all the earlier work, at no cost; with `--with` and
  `--without`, results of runs already made. It says helpful, harmful,
  redundant, inconclusive or not supplied, with the pairs counted and
  the chance of the split.
- `321 lessons why` says which work is told each lesson and why not;
  `321 lessons scope ID` says what a lesson is for (`--path`,
  `--operation`, `--everywhere`); `321 lessons restore ID` puts a
  reverted lesson back as it was. `lessons add` takes `--path` and
  `--operation`.
- The finished work of each unit of an orchestration is a commit of its
  own: the files that unit changed, on the branch that is checked out,
  in your own name. Your work in progress is never committed, the
  repository's hooks run and decide, and nothing is pushed. The
  orchestration's receipt names each commit, or says why none was made.
- Units that write work at once. When an agent that delegates divides
  work, each unit that will write a git workspace works in a copy of it,
  begun as the workspace stands, and 321 brings what each changed into
  the workspace when it ends. Work that no longer fits what is there is
  done again alone, by its agent, so no person is left a mess of changes
  to sort out. A workspace git does not keep is worked in turn, as
  before.
- A run tries to finish its own work before it asks a person. When the
  agent says it is done and a check 321 ran itself fails, the work goes
  back to the agent with what the check said, at most twice and only
  while the budget lasts. Only then does the run end blocked. A check
  that only observes, one whose pinned file changed and one that could
  not run still go straight to a person. Why:
  `docs/decisions/0020-a-failed-check-sends-the-work-back.md`.
- A dictionary for what 321 says to a person. A sentence is asked for by
  a dotted key, `phrase('packages.no-such-word', word => 'frob')`, and
  is a template with named slots in a catalogue, one for each part of
  321 in each language. The language is the person's (`DO_321_LANG`,
  else the terminal's), looked up in the place's variant, then the
  language, then English. Every part of 321 speaks from it, and says
  what it said before: 37 catalogues in `lib/Do321/Words/EN/`. A counted
  sentence has a form for one and for many, and for none where none has
  words of its own. `docs/decisions/0011-words-by-key.md` has the design.

### Fixed

- `321 reports check` says a file that is numbered as a report or a
  digest and does not read as one, and goes on to the rest. It stopped
  there with an error about a hash.
- The reference no longer lists a registry and receipt signing among what
  is not built, and the architecture notes no longer say that nothing
  compiles reports into what a run is told: all three are built, and the
  pages said so further on.

### Changed

- A lesson made of a person's correction is for where its run worked:
  the operation of the step it acted on, or else the files it changed.
  It was for all of that agent's work in the repository. Lessons
  already kept read as they did; `321 lessons scope` narrows one.
- Only a person's words become a lesson: an outcome judged by an agent
  or a check proposes none.
- A lesson reverted while a run is under way is not told to the run's
  later attempts as known; they are told it was withdrawn.
- The promise `never-commits-or-lands` is now `never-pushes`. The agent
  in a run still never commits. 321 may land the finished work of its
  runs in your workspace and commit it there, and only that work. It
  never pushes, never changes a commit that was there, and never skips
  the repository's own checks on a commit.
- Inside, a run's session is modelled as the things a run keeps: its
  receipt, grants, budget, placement, governance, pinned skills, given
  resources, checks and attempts are each an object that owns its state,
  where they were eight roles sharing one class's. A run does what it
  did: every receipt, event and history line is the same. A program that
  made a `Session` itself asks its parts by name now
  (`$session.governance.apply` where it was `$session.apply-controllers`).
  `docs/decisions/0012-the-session-is-modelled.md` has the design.
- Inside, Mission Control's model is its parts: the field a person
  types on, the lens, the palette, what stands over the work, and the
  question being asked are each an object, where they were some forty
  attributes that ten modules set one by one. The keys of each mode are
  a class of their own. Every key does what it did.
  `docs/decisions/0013-mission-control-is-its-parts.md` has the design.
- Inside, Mission Control's words at the shell (`start`, `stop`, `steer`,
  `runs`, `harness can` and the rest) are a module each, where they were
  one of 821 lines, and what was asked is an object with a name for each
  option. Every word says what it said.
- Inside, the store of operations is a module for each idea, where it
  was one of 722 lines: how things are named, what a place keeps and in
  which folders, what is kept by digest, what an address names, shaping
  a report, reading the reports, and the check. The place's store, an
  operation's folder, a step's folder and an address being resolved are
  objects. `use Do321::Operations` gives every name it gave, and each
  does what it did. `docs/decisions/0014-the-store-of-operations.md` has
  the design.
- Inside, what is learnt is a module for each idea, where it was one of
  457 lines: the fixed terms, the place, one lesson and its rules, where
  a place keeps its lessons, a knowledge store, what a run is told, the
  guard on words, what was applied, and a run as the sums need it. A
  lesson, a place's lesson folder and a knowledge store are objects.
  `use Do321::Learn` gives every name it gave, and each does what it
  did; the file helpers it gave under `:parts` are
  `Do321::Learn::Files`. `docs/decisions/0015-a-lesson-is-an-object.md`
  has the design.
- Inside, the agent registry and the skills kept from it are a module
  for each idea, where they were one of 527 lines whose thirty routines
  each took this 321's home first. The registry as it is asked
  (`RegistryClient`), the copy kept here (`RegistryCopy`), one skill
  kept on this machine (`InstalledSkill`) and all of them (`SkillShelf`)
  are objects made from the home. `use Do321::Registry` gives every name
  it gave, and each does what it did.
  `docs/decisions/0016-the-registry-and-the-skills-kept-here.md` has the
  design.
- Inside, the issuers a person trusts are a module for each idea, where
  they were one of 443 lines: what an issuer signs, the issuers as they
  are kept (`IssuersKept`), a person's word on an issuer and its keys,
  one reading of the issuer's key document, and what a package's
  signature shows. Each condition a key or a signature must meet is a
  line that leaves early. `use Do321::Trust::Issuers` gives every name
  it gave, and each does what it did.
  `docs/decisions/0017-the-issuers-as-they-are-kept.md` has the design.
- Inside, the harnesses driven through the Agent Client Protocol are a
  module for each idea, where they were one of 891 lines: which grants
  cover a kind of tool, one conversation, one harness, how Gemini CLI,
  OpenCode and Copilot CLI are each held to their grants, and the three
  as 321 drives them. The text moved as it was. `use Do321::Harness::ACP`
  gives every name it gave.
  `docs/decisions/0018-a-harness-through-the-protocol.md` has the design
  and what was left.
- Inside, a condition reads as a sentence: `and`, `or` and `not` where
  `&&`, `||` and `!` stood at the top of an `if`, an `unless` or a
  `while`; an `unless` of several tests is the `if` it means, or an
  early exit for each test. About 800 lines in 161 files, and nothing
  does anything it did not do: each rewritten condition was compared
  with the one it replaced over every answer its tests can give.
- Inside, the conditions a rewrite could not safely touch were read one
  by one: about eighty have a name for what they ask (`$is-a-time-of-day`,
  `$could-be-kept-waiting`, `is-news`) or leave early a test at a time,
  so no `unless` is negative or compound and no `&&` or `||` is left at
  the top of a condition. `docs/decisions/0019-a-condition-reads-as-a-sentence.md`
  says what was done, how it was proved, and what was left.

### Fixed

- The README's build command works in a fresh clone. It writes to
  `dist/321`, the clone had no `dist/` and Raku++ does not make one, so
  the build stopped with "Cannot write dist/321.rakupp.ast.cpp". The
  folder is now kept in the repository.

## 0.26.3, 2026-12-20

### Added

- `321 hal <request>` opens the demo where nobody has set up an agent
  called hal. At a terminal it plays the welcome, says first that this
  is the demo and that no agent runs, and sends Hal out on the words
  you typed; `321 tui demo hal <request...>` is the same thing by its
  own name. An agent of your own called `hal` always answers instead.
  In a pipe, or with `--brief` or `--json`, Hal is refused as before,
  and on Linux the next step names the demo.

### Changed

- A key that ends the welcome brings the demo's story forward, so its
  first line and its missions follow at once, not after the welcome's
  full length.

## 0.26.2, 2026-12-20

### Fixed

- `321` and `321 tui` no longer print a warning before Mission Control
  opens. Since 0.25.0 a line beginning `===WARNING=== Module Do321::Deck
  EXPORT failed` was written to the terminal, and was still there when
  you left the screen. Nothing else was affected.

### Changed

- The README has first steps for someone new: `321 tui demo`, a first
  real run with the reader 321 carries, and where Mission Control runs.
  It also says how long `rakupp install Do321` takes, and how to skip
  its tests.

## 0.26.1, 2026-12-20

### Fixed

- The package raku.land carries passes its own tests when it is
  installed. One check of the bench reached for `tools/bench.raku`,
  which the package leaves out; it is skipped where the runner is not
  there, as its neighbour already was. Nothing in the `321` command
  changes.

## 0.26.0, 2026-12-20

### Added

- `321 tui demo` has a story for the rest of the year. Launch day at a
  shop plays from 7 January to 30 November: a crew getting release 2.4
  out, one of them waiting on an answer, and `/start hal ship release
  2.4`. Christmas Eve plays from 1 December to 6 January, as before.
  `321 tui demo launch` and `321 tui demo christmas` play one whatever
  the day. No agent, harness or model runs in either.

### Changed

- Every file that can carry one starts with its copyright notice,
  `Copyright Nige Ltd. Author: Nigel Hamilton.`: each module, test,
  script, workflow and page of the docs. A test fails for a new file
  that comes without it, and `tools/new-harness` writes it into the
  files it makes. Data with no comment form, the licence, the IZ4 and
  the agent packages are as they were.

### Fixed

- A host's heartbeat that fails is missed, and the next one is tried.
  Before, one beat that threw would have ended the heartbeat for the
  rest of the run, and with it the noting of the processes a force
  stop has to find.
- A program that loads 321's library with its modules in another order
  than `321` does can draw a run's row. The harness names asked for a
  `Registry`, a name two classes answer to under Raku++, and got
  whichever was loaded last. The `321` command was not affected.

## 0.25.1, 2026-12-20

### Changed

- `Do321::Harness::Adapter` is the contract every adapter keeps, and
  nothing else. What it also held has modules of its own: the Claude
  Code adapter is `Do321::Harness::ClaudeCode` (reading its stream,
  `Do321::Harness::ClaudeCode::Stream`), the procedure adapter that
  runs work with no model is `Do321::Harness::Procedure`, and the
  registry of installed harnesses is `Do321::Harness::Registry`. A
  program that loads one of those from the library names its module;
  the `321` command is untouched.

### Fixed

- A harness's result is no longer refused for a value its schema
  allows when that value is 0, false or an empty string. Where a
  schema listed the values a field may take, such a value was said to
  be "none of the values the schema allows", and the run was asked to
  answer again or failed. It affected the ACP and command harnesses,
  which check a result against the schema themselves.

## 0.25.0, 2026-12-19

Nothing a person types or a program reads has changed in this release
but the welcome's colour: every screen, `--brief` record, `--json`
document, receipt, exit code and file is as it was in 0.24.0. What
changed is how the code is laid out, for the people who read it. Why,
and what it cost, is in
[`docs/decisions/0010-small-modules.md`](docs/decisions/0010-small-modules.md).

### Changed

- The library's modules have a namespace of parts. A module lives in
  the directory of the part of 321 it belongs to (`Harness/`, `Run/`,
  `Operations/`, `Trust/`, `Skill/`, `Controller/`, `Deck/`, `CLI/`,
  `Screen/`, `Protocol/`, `Learn/`, `Bench/`), and its name says so:
  `Do321::Adapter` is `Do321::Harness::Adapter`, `Do321::RunDir` is
  `Do321::Run::Dir`, `Do321::Acp` is `Do321::Harness::ACP`. A program
  that loads a 321 module by name needs the new name; `SOURCE-MAP.md`
  lists every one. The `321` command is untouched.
- Each idea has a module of its own: 222 modules where there were
  79. Each command of the front door is a module under `CLI/Command/`
  and `Do321::CLI` is the dispatch (271 lines, from 5,303); each part
  of Mission Control's screen is a module under `Deck/`; the run's
  session is a class with a role for each thing it does; hosting a
  run, learning, the operations' commands and the run's directives
  have a module for each part.
- What 321 says is apart from when it says it: 67 words modules hold
  its sentences, each beside the module that chooses among them, and
  `Do321::Settings` holds every number it paces or limits itself by.
- 321 run from source starts in about a second, where 0.24.0 takes
  two: a command's module is read when the command is asked for. The
  compiled `321` starts in 0.17 seconds, as before.
- `OUTCOMES` in `Do321::Learn`, what a person may say came of a run, is
  `OUTCOMES-A-PERSON-SAYS`; `Do321::Screen::Result` keeps `OUTCOMES`
  for what a run can end on. Every exported constant now has one home.
- The welcome writes its count, `3 · 2 · 1 · do`, in the brand's blue,
  as `321·do` is under the mark. It was amber beside the rockets, and
  plain bold on a screen too small for them.

## 0.24.0, 2026-12-16

### Added

- `321 tui demo`: Christmas Eve at the North Pole, for the Raku advent
  calendar. Mission Control opens, after the welcome, on an evening of
  its own: the reindeer out delivering, Comet waiting on an answer.
  The missions go on by themselves; `/start hal ...` sends Hal to
  light the way, and words to an ended mission carry it on. No agent,
  harness or model runs: the demo writes each mission's events from its
  story into a home of its own, a small `sleep` stands in for each
  mission's host, and the home is gone when you leave. Seasonal: it
  comes out after the advent.

### Changed

- In the welcome the six agents sit together in one window at the top
  of each rocket, on dark glass, each glowing in its own colour as it
  pulses; the name, number and ❮▣❯ are under it. The mark grows in the
  middle of the screen again, as it did before 0.23.0, and goes onto
  Mission Control from there. Under it, `Launch Agent Missions` takes
  the place of `Drive agents that learn while they work.`.
- The welcome names the brand `321·do`, with the middle dot, as Mission
  Control's header does. The rockets are two cells wider, so the
  window has glass about every agent; the scene needs 74 columns, and
  under that the count is said alone.
- The rockets come back. Once all three have flown off the top of the
  screen and the sky has been empty a moment, they come down again in
  the same order, 3, 2, 1, each on a short burn and slowing as it comes,
  and stand on their pads before the mark grows. The climb is a little
  quicker; the welcome is about thirteen seconds, and any key ends it.

## 0.23.0, 2026-12-15

### Changed

- The welcome is the launch the site opens on: three rockets on the sea
  at night, each a harness with its name down its side (Claude Code,
  Codex, Gemini), 321's mark ❮▣❯ on its body, and the same six agents at
  its windows, pulsing out of step. A countdown: rocket 3 goes first,
  then 2, then 1, each flying clean off the top of the screen, while
  `3 · 2 · 1 · do` is said at the left. Then the mark grows large where
  the rockets stood, with its words and its heartbeat as before, and
  goes small from there onto Mission Control. It replaces the hourglass of
  work, agents, harnesses and results. A screen's cells can now carry a
  ground colour (`on#rrggbb`) where the terminal has 256 colours or more.
- 321 speaks the agents' vernacular. A track is an **operation**, a trail a
  **report**, the horizon and handoff the **dossier**, and the Careometer
  **need to know**: `321 operations`, `321 reports`, `321 operations
  dossier`, addresses `local/operation/NAME/STEP/REPORT`, kept under
  `.321/operations`. A receipt names what was told as `dossier {step,
  digest}` (was `told {step, handoffDigest}`), and a run keeps it as
  `dossier.json`. A work system's own words are untouched: `--link-kind
  track` and a reference such as `track:123/abc` read as before. A
  `.321/tracks` an earlier 321 kept is carried over the first time
  anything looks at it, its links with it; ids and what each report says
  do not change. The words: `docs/terrain.md`. Why: `docs/decisions/0009-the-agents-vernacular.md`.
- A receipt's `cost.usd` is null when its basis is `unreported`, on the
  run and on each attempt: money nobody reported is unknown, and a zero
  read as free. `run-receipt.v1` allows the null.

### Added

- `321 operations` and `321 reports`: agent work in this repository, step by
  step, and what each action left. An operation (`local/operation/NAME`) has
  numbered steps, and each step has reports (`NAME/STEP/REPORT`), kept under
  `.321/operations` and written once. `321 reports show ADDRESS#summary` gives
  one part; `find` searches by words; `related` follows typed links;
  `check` says whether everything is as written. `321 reports record RUN`
  leaves a report from a run's receipt, which it refers to by digest.
  Their `--brief` records are pinned by t/82-operations-cli.rakutest. Why: `docs/decisions/0007-tracks-and-trails.md`.
- `321 --step OPERATION/STEP <agent> <request>` (and `321 start --step`)
  tells the run that step's dossier as more of what it already knows:
  what the steps it waits on found, what they left open, what waits on
  it, and any report named with `--recall`. The run is asked to end its
  summary with a report block, and when it ends its report is left on the
  step, with the dossier and a manifest of what was chosen and why.
  `321 operations dossier STEP` shows that choice without running anything.
- An agent that delegates, given `--step`, plans knowing the step's
  dossier. Each unit of its plan becomes a step on the same operation, waiting
  on the step and on the units it follows, and leaves its report there. The
  orchestration's end is a report on the step, linked to each unit's.
- Scheduled steps: `321 operations step OPERATION WORDS --agent A` with `--at
  TIME` or `--every day --time HH:MM --tz ZONE`. `321 operations due` says
  where each stands (held, waiting, claimed, blocked, running or due).
  `321 operations wake` starts what is due, once per occurrence, under the
  trust of that moment; a missed day is not made up. `321 operations wake
  install --yes` adds one crontab line so this machine wakes every five
  minutes; without it nothing wakes 321. `operations hold` and `release`.
- `321 restart` keeps a run's step. `321 start --lease NAME` (and
  `--lease` on a scheduled step) holds a port, database or deployment
  target. Another run that needs it waits, and a holder that dies
  releases it. A wake records a report for any action on a step whose run
  died or never started.
- `321 reports sweep [OPERATION]` consolidates an operation's reports into a digest
  (`NAME/digest/N`), with no model: each item names its reports, findings
  keep their basis, and superseded reports and contradictions are kept
  apart. A run on a step takes the digest in place of the reports it
  covers. `--sweep` on a step runs it on a schedule.
- `--schema NAME` asks an agent for an answer in an output schema its
  package names (`outputSchemas.byProcedure`), on `321`, `start`,
  `restart` and scheduled steps. An agent that delegates, asked so, runs
  once and plans nothing. The work package's `outputSchema` is now
  honoured.
- Mission Control has an operations view (`/view mind`, `t`): operations and
  steps with where each stands, and the dossier of the step
  under the lens, IZ4 at its centre. `Enter` says why each report was
  taken; `o` opens its report.
- A step waiting on a sweep is told the digests it made, whole: a report
  can name digests, `--recall` takes one, and a digest the action must
  have is never left out.
- What a step must have is never past its budget in silence: the
  dossier says so, and past eight times the budget the action is
  refused with what to do (name fewer reports, or sweep).
- A run on a step writes its report before its receipt, so whatever
  waits on the receipt finds the report there (an orchestration under
  load did not).
- A start that fails after its action was compiled takes the action
  back: the step no longer looks in flight.
- The runner check in t/53 skips where tools/ is absent, as in the
  package raku.land carries.
- t/09's stop under a full stdout waits for the runtime to say it is
  coalescing, instead of a fixed sleep that failed under load.
- An orchestration and a foreground run on a step also write the report
  before the receipt.
- The operations view says at a glance what is done, in hand, next and
  waiting on you, opens on what needs you, and says what it asks.
- What earlier work is told: a waited-on step's routine reports are
  ranked after the operation's digest, as headlines; a digest is told whole
  when it fits; a report's line says what it contradicts or supersedes
  and where a finding's evidence is; the budget counts the whole line.
- A finding written as `[ %h ]` keeps its basis (the hash was read as
  two findings, and the basis lost).
- An issuer a person trusts once (`321 issuers trust NAME --key BASE64
  --link-kind KIND --place DIR`) brings its signed work into Terrain
  without anyone linking each piece. A package it signed (`321 start
  --package FILE --signature FILE`) gets an operation of its own the first
  time and joins it after. It never joins an operation something else made,
  and never one a person unlinked. Unsigned, a signature that does not
  hold, or an issuer not trusted: it runs as issued, told nothing, and
  says why. `321 issuers` lists, suspends, resumes and forgets. It grants
  nothing (docs/decisions/0008-issuers-join-terrain.md). Signatures take
  the form 321.do/package-signature/v1 that api.123.do signs with: over
  the issuer's name and the package's digest, so none carries to another
  issuer or package. An issuer holds several keys (`321 issuers key NAME
  --add KEY`, `--revoke KEYID`). A signature that fails is refused, never
  run as if unsigned; `--require-signature` refuses unsigned work naming
  that issuer too. `321 issuers refresh NAME --from FILE` reads the
  issuer's key document: a revocation signed by the key itself or a key
  trusted here revokes it for good (trusting the issuer again never
  brings it back); a new key it endorses is offered, and trusted only
  when a person accepts it (`--accept KEYID`); a key that merely appears
  is trusted for nothing. A key past its `validUntil` verifies nothing;
  a refresh may shorten its life, never lengthen it.
- Each attempt on a receipt says what 321 itself put before the harness
  (`attempts[].input`: a digest salted per run, the deliveries counted,
  and any gap named), with the hashes in order in `input-N.log` beside
  the run. The words are kept only when the person sets
  `DO_321_KEEP_INPUT=1`, beside the run and readable by them alone. A
  hash shows that material matched, not what it said.
- `321 operations release` lets go an occurrence whose run could not start,
  so the next wake tries it again. A step set to run once that someone
  has since completed shows as done, and no wake starts it again.
- The dossier tells what superseded a report it would tell, in its place
  and as much a must; says a report left out as superseded is so, not
  short of room; tells a question earlier work left open as `OPEN`, the
  action's to settle, never as someone else's `NEXT`. A sweep's digest
  marks a decision contradicted since. Found by the paid Terrain bench
  (docs/terrain-measurement.md): the dossier went from 9 of 12 accepted to
  12 of 12, matching whole history on a fifth of the words.
- `321 operations show OPERATION` no longer fails on an operation with steps.
- A run refused because no harness can hold its spend limit says that,
  and no longer advises opening the network.
- Accumulated understanding is called Terrain (`docs/terrain.md`), no
  longer Mindspace. The Mission Control view is `/view terrain`;
  `/view mind` and `DO_321_VIEW=mind` still open it. Nothing stored
  changes.
- Work issued elsewhere joins an operation only through a link a person
  makes: `321 operations link OPERATION KIND:ID` (and `links`, `unlink`,
  `suspend`, `resume`). A package carrying a linked reference runs on a
  new step there, is told that step's dossier beside the package (kept
  byte for byte as issued), and leaves its report there; its receipt has
  `told` (the step and the dossier's digest), never what was told. An
  unlinked package is told nothing of the place.
- A step's dossier follows what it waits on all the way back, so a
  question an earlier step left open reaches the step that settles it;
  a report that did not complete says how it ended.
- A foreground run makes the runs directory private: under a
  group-writable umask a later `321 start` refused it.
- `t/92-end-to-end.rakutest`: one piece of work across claude_code and
  codex, a run killed and recovered, a sweep, the operations view, and a
  linked issued package.
- `bench/terrain.raku` measures, without a model, what reaches an
  agent's context three ways (conventional, dossier, dossier after a
  sweep): docs/terrain-measurement.md has the results, the negatives,
  and a costed plan for paid runs.
- A completion check with `observe: true` is run and recorded like any
  other, with `observe` on its result, and decides nothing: the run ends
  as it would without it, the condition it names included.
- The receipt names the agent's own IZ4 as facts, in `agent.iz4`: the
  file's `sha256` and, read by `iz4 discover`, its `namespace` and the
  ids of its own `promises`. Never a claim they were kept: none is listed
  under `guarantees` unless a controller holds it. Where iz4 cannot be
  asked, `read` is false and the receipt says why. A package whose IZ4
  iz4 reads as invalid is refused before any harness starts.
- When a limit ends a run, the receipt's `stop` says so: `reason`
  (`turn_limit`, `spend_limit` or `timeout`), `limit`, `reached`, and
  `issuer` (the harness that stopped at it, or the runtime between
  attempts). That limit's guarantee is then `observed`. Claude Code's
  `error_max_turns` and `error_max_budget_usd` end an attempt as
  `turn_limit` or `spend_limit`, no longer as `harness_error`. Claude Code
  counts the turn that crosses `--max-turns`, so `reached` can be one over.
- `321 start --package NEW --follows RECEIPT` hosts a new package as the follow-up of an earlier run, such as the next turn of one talk with an agent. The run keeps the new package's id and its own budget; the receipt says which run it follows, and on the same harness, in the same workspace, the earlier harness session is taken on. A receipt of the same package is a continuation and takes `--continue`; the two are not given together.

### Fixed

- On Windows every run ended "Cannot locate symbol 'lstat'": the check
  that a run's folder is private asked for owner and mode bits Windows
  has no call for. There it checks what Windows can say, that the folder
  is there, is a folder and is not a link.
- `tools/bench.raku run --ceiling-gbp` let a `direct:claude_code` arm run
  with no spend limit in flight: the arm passed the check that every run
  have a limit its harness holds, but Claude Code was never told the
  limit. It is now given `--max-budget-usd`, as 321 gives it, and the
  result says `spendCapped`.
- In Mission Control, a field holding only a new line (Alt+Enter on an
  empty prompt), then Down, said "that went wrong" with a Raku error. It
  names nobody, and the keys go on.
- `321 upgrade to VERSION` for a release whose file does not match its
  sha256, or a version never released, ended in a Raku error ("Odd
  number of elements") instead of saying why. Nothing was replaced then
  either; now it says why, and that this 321 is as it was.
- A steer or clarify directive with no words in its payload, or any
  directive or document missing a required field (or holding a number
  where words belong), stopped whatever was reading it with a type
  error. It is now refused, and says which field.
- `321 receipt verify FILE --json` read `--json` as the receipt file and
  said it was "not a receipt". An option it does not take is now a
  usage error that names it.
- `321 --skill NAME agent request`, for a skill not installed here,
  ended in a backtrace. It is refused in words, with the command that
  installs it.
- In Mission Control, Enter on the list of words with the lens past its
  end wrote a Raku warning into the screen's log. It writes nothing.
- A procedure's `shell` step that names a command and no file failed
  the run ("adapter_error"). It runs, said by its command.
- A skill made with `321 skills make`, whose words name what they
  require, was described as requiring nothing. A run named with it
  without the grant was refused only after it was built, and one where
  it is marked for every run was refused outright rather than left out.
  The description now says what the words require.
- A deployment that was approved, reached the engine, and failed is said
  as that: `executed under approval …, and it failed` (and that the engine
  rolled back, when it says so). The approval check stays matched, nothing
  is listed as denied, and `evidence.externalAction` records the attempt
  with `outcome: failed` and `rolledBack`. A performed one has `outcome:
  performed`. "not executed" is kept for an action never attempted.
- A Codex attempt names the model it ran on, read from the session file
  Codex keeps for the thread; its `--json` stream never says.
- A Claude Code attempt names the model it ran on, as its init event
  says, where none was pinned. Before, `attempts[].model` was empty.
- Help and Mission Control name n1on as the agent that divides work in
  321. d1on is 123.do's agent and divides work with people in mind; the
  runtime knows no planner by name and reads `delegates`.
- A relative `DO_321_HOME` is made absolute when 321 starts, so the
  sandbox and every process it starts see the same home. Before, every
  check run in the sandbox failed.
- A run on Gemini CLI, OpenCode or Copilot CLI no longer prints the harness's own log lines under the screen. An ACP agent's standard output is the protocol, so its standard error is its log; it is still kept, and its end goes into the run's errors when the harness fails.
- `321 --harness NAME <agent> ...` runs on that harness, as `start`, `restart`, slash commands and the advice already said; it was refused as an unknown option. `--adapter` stays the same flag.
- The completion-check tests skip where there is no bwrap (macOS, and CI runners without it) instead of failing: Raku++ 5.12.0 allows `plan :skip-all` only in a subtest that is a sub. 0.22.0's release files were not built because of this.

## 0.22.0, 2026-12-12

### Added

- Orchestration. An agent whose package says it `delegates` (d1on) answers an objective with a plan of units: an agent and a request each, what each waits for, and an independent review where it asks for one. 321 refuses the plan whole if any unit is for an agent off its team, needs more than may be handed on (`capabilities.delegable`: what the person could grant each agent directly), waits in a circle or makes the plan too long. Each unit then runs as an ordinary run, granted what its agent would be on its own and spending from what is left of the whole budget. Units with nothing between them run at once; a failed unit is tried again within the agent's limit. The orchestration has a host of its own, keeps going after the terminal closes, and `321 orchestration stop` stops every run under it. It ends with `orchestration-receipt.v1`, which names each run's receipt by digest and says what was not established. `321 <agent that delegates> <objective>` starts one; `321 orchestration [list|show|follow|stop|resume]` reads and controls them. Why: `docs/decisions/0006-orchestration.md`.
- Mission Control shows an orchestration's runs together, each unit hanging under its plan, and says which orchestration and unit a run belongs to.
- agent-package.v1 `delegates`; work-package.v1 `capabilities.delegable` and `context.team`; run-receipt.v1 `evidence.delegation`; new `orchestration-receipt.v1`.
- Slash commands. Type `/` in Mission Control and a palette finds every command as you type: ↑↓ choose, Tab completes, Enter does it, Esc closes. Native ones are 321 itself and call no model (`/skills`, `/agents`, `/harnesses`, `/runs`, `/cost`, `/doctor`, `/commands` and the run words); their answer opens over the work. Agent ones are a request written once and run as an ordinary run: `/review`, `/test`, `/security` and `/explain` come with 321, and more are Markdown files with a short frontmatter in `.321/commands` (this repository) or `~/.321/commands` (yours). An installed skill is a command by its own name. A nearer one shadows a name and the other is reached by scope (`/builtin:review`); 321's own words cannot be taken. What a command `requires` is asked for as the run's grants and refused, before anything runs, where the package or the trust file does not allow it. `321 /NAME ...` does the same on the command line; `321 commands [list|show|check]` lists, explains and checks them. How to write one: `docs/commands.md`.
- A run that finds it needs more says so, and nothing is widened. An agent that needs a capability it was not granted, or a skill it was not given, ends blocked and names them in `needs`, a field 321 adds to every agent's result schema under every harness. The receipt records each under `evidence.needs` with what a person may do about it: `ask` (the package accepts it and policy allows it), `held`, or `refused` with the reason. The run's screen lists them and gives, as the next step, the same request with `--grant` and `--skill`. Mission Control offers "Run it again with ..." first. `321 restart RUN --grant CAP --skill ID` restarts with them, and checks each grant like any other. run-receipt.v1 `evidence.needs`.
- The welcome shows work being planned: each objective falls first to the agent here that delegates, named from its own package (or "plans" when there is none), which hands it to one agent or splits it among a few, before the agents take it on.

### Changed

- A run that only reads no longer waits for the workspace. The queue looks at what the run was granted, not at what its agent might be.
- A work package may bind checks to its work before it starts: `completion.checks`, each a name, the done condition it decides, files pinned to their digest, and a command that must exit 0. 321 runs them after the agent has stopped, never the agent, and records each on the receipt under `checks` by `runtime`: `passed`, `failed`, `tampered` (a pinned file changed or went, and its command was not run) or `not_run` (never a pass). A command runs only where the run was granted `shell.run`, and only inside a confinement 321 builds with bwrap: no network, the person's home hidden, the workspace the one writable place. A package whose checks cannot be run here is refused before anything starts. A condition with a check is decided by the check, whatever the agent answered; a check that did not pass blocks the run. The agent's own answers stay on the receipt as given.
- `321 receipt show` lists each bound check, says a condition's answer is the agent's, and says so again under NOT ESTABLISHED when no check decided any condition.
- Built with Raku++ 5.12.0, locally and in CI (CI was on 5.8.0).

### Fixed

- `321 run` refuses a pinned skill whose requirement the package is not granted, as the people-facing route already did (found by the IZ4 Core Test, ST04-004; the fix had been left on a branch).
- An outcome the agent gave its own run (`--judge self`) no longer counts: it moves no lesson, no harness recommendation and no plan, proposes no lesson from its words or steers, and does not displace a person's word said before it. It is still kept and shown.
- A list a document leaves out is read as empty everywhere. Raku++ 5.12.0 reads a missing one as Rakudo does, as one undefined item, which would have shown a harness whose flags all checked out as one to look at, and the like.
- A regex that names a hyphenated list is written so Raku++ 5.12.0 parses it (ash/rakupp#324).

## 0.21.0, 2026-12-10

### Added

- `321 version --json`, `321 agents --json` and `321 trust --json` give a document (`321.version.v1`, `321.agents.v1`, `321.trust-show.v1`); `--json` after `agents`, `key`, `trust` and `version` means what it means before them. The human forms are unchanged.

### Fixed

- `321 help more` listed `321 enforcement` and `321 options`, which are help topics; typing them was read as an agent's name. They are listed as `321 help enforcement` and `321 help options`.
- A harness's record no longer counts a run that failed for its request, what it was given to know, or the authority it held.

, 2026-12-10

### Added

- `321 outcome` takes a judgement, not only a verdict: `--judge person|agent|deterministic|self`, `--cause request|context|skill|harness|model|authority|strategy`, `--met` and `--unmet` for each condition, and `--rework`. A work system may set `DO_321_OUTCOME_JUDGE` as it sets `DO_321_OUTCOME_BY`. All of it is kept beside the receipt and shown in `321 receipt show`.
- A run that went wrong because of the request, the harness, the model or the authority it held teaches the agent nothing: no lesson is made from what was said of it, and it is no evidence for or against the agent's lessons.
- `321 value` compares this period with the one before, like with like (the same agent, harness and kind of work), only where each side has three finished runs or more, with both figures and how many runs each rests on. Time and cost are said to be up or down, never better: only acceptance and stepping in are. It also says how many finished runs needed one attempt and how many runs were given lessons. `--json` carries `compared`, `firstTry` and `runsGivenLessons`.
- Mission Control's agent view says how the agent compares with its 30 days before, on the same terms.

### Changed

- An outcome typed at this machine is a person's; one said for someone else (`DO_321_OUTCOME_BY`) is from the judge the caller names, or from a judge not said. A name alone is never taken for a person.

, 2026-12-10

### Added

- `321 receipt show <run>` reads a run's receipt back: what was asked and what happened, the agent, harness and model and why that harness was chosen, what changed in its workspace while it ran, what checked the work, what nothing established, the authority granted and held, the time and the cost with its basis, the lessons given and learnt, what was said of it since and by what kind of judge, and the signature. `--json` is the `321.run-evidence.v1` document, the receipt whole inside it; `--brief` a record a row.
- In Mission Control's flow, `e` on a run shows the same in the lens's window; on a run still going, its live evidence.
- The flow's footer says what can be done with what the lens is on: a run, an agent or a harness.

### Changed

- The flow takes only the rows it needs, up to nine twentieths of the screen; the rest is the lens's window.

, 2026-12-10

### Added

- Mission Control's flow shows INCOMING at the top: work waiting its turn, by where it came from.
- Every harness found here stays named in the flow, busy or not, and the lens can rest on one. The window below then says its version, what it holds to and what it cannot, and its runs of the last 30 days.
- With the lens on an agent, the window below says what the record on this machine shows: runs and median time in the last 30 days, cost where it was reported, outcomes said, how often a person stepped in, lessons kept, on trial or reverted in the places it worked, and the harnesses it ran on. Nothing is shown that no receipt or outcome records.
- Tab and Shift-Tab go from part to part of the flow (incoming, agents, harnesses, done) and on to the field.
- The window below the flow has a title bar in reverse, naming what the lens is on.

### Changed

- Marks in the flow stand three columns apart, so the lens fits about any one without touching the next.
- The screen's log keeps the word of a /word and only the length of anything else typed; what a person says to a run is not written there.

### Fixed

- A pft note is written to pft.log again, and says so only once written; one that cannot be written says that instead.

, 2026-12-10

### Changed

- In Mission Control's field, and on the 3 2 1, left and right no longer
  move the lens between runs: the arrows are the field's, and the runs
  hold still behind it.
- A run that waits on you says `◧ NEEDS YOU` first, with its question.
- A finished run says its receipt, signed or unsigned, and what the
  agent said of its work, as its word.
- On an agent, its role as your synced registry gives it.

## 0.16.3, 2026-12-10

### Changed

- The line under the strapline is `Drive agents that learn while they
  work.`

## 0.16.2, 2026-12-10

### Changed

- Under the strapline, what 321 is: `Agents that learn where they work.`
  In the welcome, under `Ready. Set. Do.`, and on the first help screen.

## 0.16.1, 2026-12-10

### Changed

- The hourglass loses its drawn sides, in Mission Control and the
  welcome; a blank row now parts the agents, the harnesses and the pile.

## 0.16.0, 2026-12-10

### Changed

- The flow is an hourglass, top to bottom: the agents across the top,
  the harnesses at work in the neck, and what is done piling up at the
  bottom by the field. Finished runs keep their agent's colour; the
  shape says how each ended, and what did not happen stays red.
- The lens walks the agents too. On one, Enter keeps that agent's runs
  alone, and Esc brings every agent back.
- The pile has every run of the last day and scrolls as the lens goes
  down it. From 120 columns the hourglass is a pane beside the
  conversation.
- The welcome falls the same way: work drops to the agents, through the
  harnesses, into a pile over your lens.

## 0.15.0, 2026-12-10

### Changed

- Mission Control opens on the flow, as the welcome shows it, drawn from
  your runs: what waits its turn at the right, then the agents, the
  harnesses with what is at work on each, and what is done at the left.
  The lens walks every run with the arrows; the run under it is said in
  full underneath, with its conversation live under that.
- `t` goes from the flow to the lines to the table and round. `/view
  flow` is a word, and `DO_321_VIEW=lines` opens on the tracklines.

## 0.14.6, 2026-12-09

### Changed

- In the welcome, finished results queue up behind your lens, to its
  left, as done things do on 123, in place of a count under it.

## 0.14.5, 2026-12-09

### Changed

- The welcome flows right to left, as new things come in on 123: work
  comes in from the right, and the results reach your lens at the left.
- The welcome's agents have names and colours: the agents named in your
  trust file first, then those in the registry you synced. With none,
  they are coloured marks as before.

## 0.14.4, 2026-12-09

### Changed

- In the welcome the fourth harness is WildMunkAI, standing for every
  other harness there is or will be.

## 0.14.3, 2026-12-09

### Changed

- The welcome's work comes in slowly at first, then in a burst; faint
  lanes show its way (not on sixteen colours, where they could not be
  faint); and an agent glows brighter the more it has in hand.

## 0.14.2, 2026-12-09

### Changed

- The welcome's flow is livelier: what moves leaves a short tail of
  light, each harness row has a peak cap that falls back as a meter's
  does, and your lens lights a moment as each result lands in it.

## 0.14.1, 2026-12-09

### Changed

- The welcome tells what 321 does: work comes in, agents take it on
  (several pieces at once), each sends its work to a harness that can
  do it, where the runs rise and fall like an equalizer, and the
  results come back to your lens. Then your lens comes to the middle
  and grows into the mark. A screen too small for it has the lens alone.

## 0.14.0, 2026-12-09

### Changed

- The welcome opens on an orchestra, not a focusing in: agents side by
  side, each a column of its runs, rising and falling like an equalizer
  as runs start, work, wait on you and finish, several at once. Then
  the columns settle and the brackets close about all of them.
- Mission Control frames the 3 2 1 and the field in one lens of heavy
  lines, as 123 frames its NOW: headed by the run they act on and the
  ways the arrows go, faint while the keys are on the lines, bold once
  they are in it. What is said back stands in its foot.
- A choice the arrows are on reads `❮1❯`, its bracket where the point
  was, as on 123.
- The footer says about three things that can be done now.

## 0.13.3, 2026-12-09

### Changed

- Mission Control's field is `❮DO❯`, as 123 draws it: its lens in the
  column of the 3 2 1's numbers, lit blue while the field has the
  keys. Empty, it says whose run the words go to. Only one lens is lit
  at a time: the run's goes dim while the keys are in the field.
- Enter with nothing typed says what it waits for, rather than nothing.

## 0.13.2, 2026-12-09

### Changed

- The strapline is `Ready. Set. Do.`, in `321 help`, at the right of
  Mission Control's header, and in the welcome.

## 0.13.1, 2026-12-09

### Changed

- Mission Control has one selection, the lens: `❮ ❯` about the run's
  own mark on the table, the rail and the strip as on the track lines,
  and about the number of the lit choice (`❮1.❯`). No row is painted
  behind any more.
- Marks no longer blink or change shape. The run under the lens is lit
  by its own state: a slow blue heartbeat while its host and events
  say it is worked on, a gentle amber one while it waits on you, one
  green pulse as it finishes. Other runs stay steady.

## 0.13.0, 2026-12-09

### Added

- A welcome, the first time Mission Control opens on a machine:
  capability brought under command, the 321 mark grown large with a
  slow heartbeat of light, then the mark settling onto the screen as
  its lens. Any key ends it and reaches nothing under it.
  `321 tui welcome` plays it again; `DO_321_MOTION=0` shows it still.

### Changed

- The strapline is `Just. Go. Do.`: under the name in `321 help`, at
  the right of Mission Control's header, and in the welcome.

## 0.12.5, 2026-12-08

### Changed

- `321 start @b1ll ...` still names the agent `b1ll`: a mention is a
  label. An `@` in front of an id (`@321.do/b1ll`) is no longer taken
  off and the id is refused as typed, so an `@` is never silently
  dropped from an address.

## 0.12.4, 2026-12-08

### Added

- `321 outcome <run> WORD --steered N` says how many times a person
  steered a run without giving the words, for a work system that keeps
  them itself. They are counted with the times a person stepped in, and
  no lesson is made of them. The JSON gains `steered`.

## 0.12.3, 2026-12-07

### Added

- `321 agents <name>` says what a harness on this machine has of its own
  for the agent, a browser being the first: usable here, or not and why.
- `321 --brief agents <name>` gains a sixth field at the end: the
  capabilities usable here by such a means, joined by commas, empty when
  there are none. The first five fields are unchanged
  ([`docs/skill-driven-harnesses.md`](docs/skill-driven-harnesses.md)).

## 0.12.2, 2026-12-06

### Fixed

- **OpenCode can run.** No run on it could start: the providers it
  reaches were not passed to the configuration 321 gives it, so it had
  no model and refused every prompt. It has now been seen held to its
  grants on the real harness ([`docs/acp.md`](docs/acp.md)).
- OpenCode signed in to its own hosted models (`opencode auth login`)
  is counted as signed in. Before, only their key in the environment
  counted.

### Added

- A model can be named for a run on OpenCode (`--model`, or the size
  class an agent asks for). `321 models` lists a short built-in list for
  OpenCode's own hosted models; add the ones you use in `~/.321/models/`.
- The small model OpenCode titles a session with is the model of the
  run, so no model nobody named is billed beside it.

## 0.12.1, 2026-12-06

The first release of the 0.12 line: 0.12.0 was tagged and never
published, because its macOS build failed its tests.

### Fixed

- A knowledge store's places are matched as the system names them, links
  followed. On macOS a repository under a temporary directory (`/var`,
  kept under `/private/var`) was not recognised as a listed place, so
  its lessons were not kept in the store or told to its runs.

## 0.12.0, 2026-12-06 (tagged, not published)

### Changed

- **A skill is a whole folder, and that is its only form.** 321 installs,
  keeps, publishes, exports and pins releases described by
  `skill-bundle.v1` ([`docs/skill-bundles.md`](docs/skill-bundles.md)).
  The earlier form, a skill that was only its words, is gone:
  - `321 skills install` needs a registry that serves the folder, and
    checks a skill's description before it fetches or keeps any file.
  - `321 skills publish` always sends the folder to
    `POST /api/skills/bundle`.
  - `321 skills export` writes the folder as it was released and adds
    nothing of 321's (no `.321-skill` marker).
  - A work package lists its skills under `skills` (id, version, bundle
    digest, why) and never carries a skill's words in `instructions`.
  - A manifest has no `legacyDigest`.

### Added

- `321 skills make NAME --from FOLDER` keeps a folder a person wrote.
- `321 skills check` keeps format problems, bundle problems and warnings
  apart, on the screen and in `--json`.
- Progressive disclosure on Claude Code: a run that may read files is
  told a skill's name and description and reads the folder on demand.
  The receipt's `skills` list says how each skill was given (`mode`) and
  what was seen (`activation`, files read by path and digest).
- Run events `skill_available`, `skill_activated`, `skill_resource_read`,
  `skill_script_invoked`, `skill_activation_refused` and
  `skill_integrity_failed`.
- A run is refused when a pinned release is not kept here, is kept under
  another digest, or was altered since it was installed.
- `schemas/skill-bundle.v1.json`.

### For programs that read 321

- `work-package.v1`: optional `skills`.
- `run-receipt.v1`: optional `skills`.
- `run-event.v1`: the six event kinds above.
- `321 --json skills check`: adds `format`, `bundle` and `warnings`.

## 0.11.0 and earlier

Not recorded here. See the commit history and the release notes of each
tag.
