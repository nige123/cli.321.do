<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# Source map

Where to go to change a thing. Read this before you search the code.
`t/97-source-map.rakutest` keeps it true: every path named here is in the
repo, and every source file under `lib/`, `bin/` and `tools/` is named here.

The words (operation, step, mission, dossier, report, Terrain) are defined
once, in `docs/terrain.md`.

## To change...

Keyed by what someone wants to change. Open the first file named.

| To change | Go to | Its tests | Changes with it |
|---|---|---|---|
| a command's name, its sub-words or its flags | `lib/Do321/CLI/Commands.rakumod`, then its own module under `lib/Do321/CLI/Command/` (the dispatch is `lib/Do321/CLI.rakumod`; the global options are `lib/Do321/CLI/Env.rakumod`) | `t/10-cli.rakutest`, `t/22-completion.rakutest` | `lib/Do321/CLI/Help.rakumod`, `docs/commands.md` |
| a help screen | `lib/Do321/CLI/Help.rakumod` | `t/18-help.rakutest` | |
| a sentence 321 says to a person: a refusal, a next step, a row's words | its part's catalogue under `lib/Do321/Words/EN/` (search for the words): a dotted key to a template with named slots; the code asks with `phrase('packages.no-such-word', word => ...)` | `t/70-words.rakutest`, and the tests of the module that says it | a key the code asks for and no catalogue has fails that test, and so does a slot the code never fills, or a sentence nobody asks for |
| a part of 321 in another language, or English as one place says it | a new catalogue beside `lib/Do321/Words/EN/Packages.rakumod`, in a folder named for the language (`FR`, `EN-GB`) and holding only what differs, and its line in `lib/Do321/Words/Catalogues.rakumod` | `t/70-words.rakutest` | a key English does not have, or a slot English does not fill, fails that test; the person's language is `DO_321_LANG`, else the terminal's |
| which sentence is said, where there is a choice (one of several, a count, a mark) | the routine named for that moment in the `Words.rakumod` beside the module that says it (`lib/Do321/Trust/Words.rakumod` for `lib/Do321/Trust.rakumod`; Mission Control's are all in `lib/Do321/Deck/Words.rakumod`) | the tests of the module that says it | its pieces are keys in the part's catalogue; a key is written out where it is asked for, so `t/70-words.rakutest` can find it |
| a new command | a module under `lib/Do321/CLI/Command/`, one arm in `routine-for` in `lib/Do321/CLI.rakumod`, its line in `lib/Do321/CLI/Commands.rakumod` | `t/22-completion.rakutest`, `t/98-starts-light.rakutest` | `lib/Do321/CLI/Help.rakumod`, `lib/Do321/CLI/Complete.rakumod` |
| how 321 paces itself or how much it holds: a timeout, a limit, a size, the welcome's timing | `lib/Do321/Settings.rakumod` | the tests of the module that uses the number | |
| how every screen looks: title, rows, next step, marks | `lib/Do321/Screen/Look.rakumod`, `lib/Do321/Screen.rakumod` | `t/21-screen.rakutest` | `tools/snapshot-screens` |
| a colour | `lib/Do321/Screen/Palette.rakumod` | `t/33-palette.rakutest` | |
| what a command prints for a program (`--brief`, `--json`) | `lib/Do321/Screen/Result.rakumod`, then the command itself | `t/20-brief.rakutest`, `t/72-json-everywhere.rakutest` | its readers: see Seams |
| what a receipt says | `lib/Do321/Run/Session/Receipt.rakumod` (each thing a run says on it, from begun to sealed), `lib/Do321/Run/Session.rakumod` (when each is said), `lib/Do321/Protocol/Shape.rakumod` (its fields and their order) | `t/06-run.rakutest`, `t/60-authority-on-the-receipt.rakutest` | `schemas/run-receipt.v1.json`, `docs/reference.md` |
| how a receipt is shown to a person | `lib/Do321/Run/Evidence.rakumod` | `t/71-receipt-view.rakutest` | |
| what a work package may say | `lib/Do321/Protocol.rakumod`, `lib/Do321/Protocol/Shape.rakumod` | `t/01-protocol.rakutest`, `t/00-canonical.rakutest` | `schemas/work-package.v1.json` |
| what a run may do: grants, approvals, what is enforced | `lib/Do321/Run/Session/Grants.rakumod`, `lib/Do321/Run/Session/Door.rakumod`, `lib/Do321/Run/Session/Placement.rakumod`, `lib/Do321/Harness/Enforcement.rakumod`, `lib/Do321/Controller.rakumod` | `t/13-controls.rakutest`, `t/14-controller.rakutest`, `t/16-enforce-cli.rakutest` | `docs/reference.md` |
| a completion check | `lib/Do321/Run/Session/CompletionChecks.rakumod` (running one), `lib/Do321/Run/Session/DoneConditions.rakumod` (what the conditions decide), `lib/Do321/Run/Session/Attempts.rakumod` (a failed one sends the work back) | `t/73-completion-checks.rakutest`, `t/101-a-failed-check-sends-the-work-back.rakutest` | |
| a target for a measure of the work | `lib/Do321/Run/Session/Target.rakumod` (the line and its arithmetic), `lib/Do321/Run/Session/Improvement.rakumod` (each attempt measured, the best kept, when it stops), `lib/Do321/Run/Session/Attempts.rakumod` (another attempt follows), `lib/Do321/Run/WorkspaceCopy.rakumod` (the copy the work is tried in), `lib/Do321/Protocol.rakumod` (what makes one valid) | `t/104-a-run-toward-a-target.rakutest` | `schemas/work-package.v1.json`, `schemas/run-receipt.v1.json`, `docs/reference.md`, `docs/decisions/0023-a-run-toward-a-target.md` |
| how a harness is driven | `lib/Do321/Harness/Adapter.rakumod` (the contract every adapter keeps), `lib/Do321/Harness/ClaudeCode.rakumod`, `lib/Do321/Harness/ClaudeCode/Stream.rakumod`, `lib/Do321/Harness/Procedure.rakumod` (steps 321 runs itself), `lib/Do321/Harness/Registry.rakumod` (which adapter a run goes to), `lib/Do321/Harness/Codex.rakumod`, `lib/Do321/Harness/ACP.rakumod`, `lib/Do321/Harness/Pi.rakumod`, `lib/Do321/Harness/Command.rakumod` | `t/05-adapter.rakutest`, `t/08-claudecode.rakutest`, `t/28-codex.rakutest`, `t/49-acp.rakutest`, `t/55-pi.rakutest`, `t/43-command-harness.rakutest` | `docs/harnesses.md` (`tools/harness-matrix` writes its table) |
| adding a harness | `tools/new-harness`, `docs/harness-authors.md` | `t/15-harness.rakutest` | `lib/Do321/Harness/Names.rakumod` |
| which harness and model a run goes to | `lib/Do321/Run/Choose.rakumod`, `lib/Do321/Run/Curate.rakumod`, `lib/Do321/Run/Plan.rakumod`, `lib/Do321/Harness/Recommend.rakumod` | `t/41-choose.rakutest`, `t/40-plan.rakutest`, `t/54-recommend.rakutest` | |
| a procedure that runs with no model | `lib/Do321/Run/Tool.rakumod` | `t/04-tool.rakutest`, `t/07-run-tool.rakutest` | `docs/decisions/0004-work-with-no-harness.md` |
| how a run is hosted, stopped, restarted and recovered | `lib/Do321/Run/Host.rakumod` (the doors, and restart), `lib/Do321/Run/Host/HostOfARun.rakumod`, `lib/Do321/Run/Host/Stopping.rakumod`, `lib/Do321/Run/Dir.rakumod`, `lib/Do321/Run/Fold.rakumod` | `t/26-host.rakutest`, `t/24-rundir.rakutest`, `t/25-fold.rakutest`, `t/86-reliability.rakutest` | |
| Mission Control: what is drawn, and what a key does | `lib/Do321/Deck/Frame.rakumod` (where each part goes), `lib/Do321/Deck/Keys.rakumod` and the class for each mode under `lib/Do321/Deck/Keys/` (each key), `lib/Do321/Deck/Actions.rakumod`, `lib/Do321/Deck/Line.rakumod` (a typed line); `lib/Do321/Deck.rakumod` is the loop | `t/27-deck.rakutest`, `t/57-tui-help.rakutest` | `docs/mission-control.md` |
| Mission Control's Terrain view | `lib/Do321/Deck/Terrain.rakumod` | `t/88-terrain.rakutest` | |
| the welcome a person sees first | `lib/Do321/Deck/Welcome.rakumod` | `t/67-welcome.rakutest` | |
| the demo, `321 tui demo`, and its stories | `lib/Do321/Deck/Demo.rakumod` plays a story; each story is a module under `lib/Do321/Deck/Demo/` | `t/68-demo.rakutest` | a new story: a module that returns a `Story`, its word in `story-named`, in `not-a-story-of-the-demo` and in `docs/mission-control.md`; which story plays on which day is `story-for` |
| a slash command, or a word that acts on a run | `lib/Do321/CLI/Slash.rakumod`, `lib/Do321/Run/Words.rakumod` | `t/75-slash.rakutest`, `t/30-run-words.rakutest` | |
| how operations, steps and reports are kept | `lib/Do321/Operations/Store.rakumod` (what a place keeps), `lib/Do321/Operations/Folder.rakumod` (where, and how a document is published), `lib/Do321/Operations/Report.rakumod` (what a report may say) | `t/81-operations.rakutest`, `t/100-store-checks.rakutest` | `docs/terrain.md` |
| what an address names | `lib/Do321/Operations/Resolve.rakumod`, `lib/Do321/Operations/Address.rakumod` | `t/81-operations.rakutest` | |
| the `321 operations` and `321 reports` commands | `lib/Do321/CLI/Command/Operations.rakumod`, `lib/Do321/CLI/Command/Reports.rakumod` | `t/82-operations-cli.rakutest` | `lib/Do321/CLI/Help.rakumod` |
| what an agent is told for a step (its dossier) | `lib/Do321/Operations/NeedToKnow.rakumod` (what is chosen, and why), `lib/Do321/Operations/Dossier.rakumod` (how it is worded and kept) | `t/83-dossier.rakutest`, `t/89-understanding.rakutest` | `docs/terrain-measurement.md` |
| what a sweep consolidates | `lib/Do321/Operations/Sweep.rakumod` | `t/87-sweep.rakutest` | |
| steps set to run later, and the wake | `lib/Do321/Operations/Schedule.rakumod` | `t/85-schedule.rakutest` | |
| how an agent that delegates divides work | `lib/Do321/Orchestrate.rakumod` | `t/74-orchestrate.rakutest`, `t/84-orchestrate-steps.rakutest` | `docs/decisions/0006-orchestration.md` |
| what 321 commits of finished work, and what it never does in a caller's repository | `lib/Do321/Run/CommitOfWork.rakumod`, `lib/Do321/Orchestrate.rakumod` | `t/103-commits-finished-work.rakutest`, `t/61-never-commits.rakutest` | `IZ4` (`never-pushes.cli.321.do`), `docs/decisions/0022-321-commits-finished-work.md`, `docs/reference.md` |
| units that write at once, and bringing their work together | `lib/Do321/Run/WorkspaceCopy.rakumod`, `lib/Do321/Orchestrate.rakumod`, `lib/Do321/Run/Host/RunBeingLaunched.rakumod` | `t/102-units-write-at-once.rakutest` | `docs/decisions/0021-units-that-write-work-at-once.md`, `docs/reference.md` |
| how work issued elsewhere joins an operation | `lib/Do321/Operations/WorkLinks.rakumod`, `lib/Do321/Trust/Issuers/Trusting.rakumod` (a person's word on an issuer), `lib/Do321/Trust/Issuers/KeyDocument.rakumod` (what the issuer says of its keys), `lib/Do321/Trust/Issuers/Signed.rakumod` (whether a signature holds) | `t/91-work-links.rakutest`, `t/94-issuers.rakutest`, `t/95-package-signature-vectors.rakutest` | `docs/decisions/0008-issuers-join-terrain.md` |
| what is learnt from a run, and who is told it | `lib/Do321/Learn/Lesson.rakumod` (one lesson and its rules), `lib/Do321/Learn/Lessons.rakumod` (where a place keeps them), `lib/Do321/Learn/KnowledgeStore.rakumod` (a scope wider than a repository), `lib/Do321/Learn/Told.rakumod` (what a run is told), `lib/Do321/Learn/Proposals.rakumod` (proposed, on trial, judged), `lib/Do321/Learn/Outcomes.rakumod` | `t/35-learn.rakutest`, `t/58-scoped-learning.rakutest`, `t/50-confidential.rakutest` | `docs/compounding-value.md`, `docs/confidential-learning.md` |
| which work a lesson is for, and why a run was told it or not | `lib/Do321/Learn/Lesson.rakumod` (the scope it states), `lib/Do321/Learn/WorkAsked.rakumod` (the work asked of), `lib/Do321/Learn/Told.rakumod` (the one place it is decided), `lib/Do321/Learn/Proposals.rakumod` (where a correction's lesson is for), `lib/Do321/CLI/Command/Lessons/Reach.rakumod` (`why`, `scope`, `restore`) | `t/105-where-a-lesson-applies.rakutest` | `docs/reference.md`, `docs/decisions/0024-where-a-lesson-applies.md`, `lib/Do321/CLI/Help.rakumod` |
| making a skill of kept lessons | `lib/Do321/Skill/Promote.rakumod` | `t/46-skills-from-lessons.rakutest` | |
| how a skill folder is read, checked and carried | `lib/Do321/Skill/Bundle.rakumod`, `lib/Do321/Skill/Format.rakumod` | `t/62-skill-bundles.rakutest`, `t/47-skill-format.rakutest` | `docs/skill-bundles.md` |
| a skill kept on this machine: installed, put back, removed, given to a run | `lib/Do321/Skill/Installed.rakumod` (one skill), `lib/Do321/Skill/Shelf.rakumod` (all of them), `lib/Do321/Skill/FromRegistry.rakumod` (fetched and installed), `lib/Do321/Skill/Needs.rakumod` (what it says it needs) | `t/37-registry.rakutest`, `t/62-skill-bundles.rakutest`, `t/59-skill-driven-harnesses.rakutest` | `docs/skill-bundles.md` |
| which package an agent's name loads, and whether it is trusted | `lib/Do321/Trust.rakumod`, `lib/Do321/Trust/Digest.rakumod` | `t/03-trust.rakutest`, `t/02-digest.rakutest` | `schemas/trust-config.v1.json` |
| talking to the agent registry, and an agent's record | `lib/Do321/Registry/Client.rakumod` (asking it), `lib/Do321/Registry/Copy.rakumod` (the copy kept here), `lib/Do321/Learn/Record.rakumod` | `t/37-registry.rakutest`, `t/38-record.rakutest` | |
| how IZ4 is wired into a harness's hooks | `lib/Do321/Controller/ClaudeHooks.rakumod`, `lib/Do321/Controller/Hooks.rakumod` | `t/11-hooks.rakutest`, `t/12-iz4-policy.rakutest`, `t/32-exercised.rakutest` | |
| what a calling program sends and reads (NDJSON) | `lib/Do321/CLI/Wire.rakumod` | `t/09-wire.rakutest` | `schemas/run-event.v1.json`, `schemas/work-directive.v1.json` |
| `321 upgrade` | `lib/Do321/CLI/Upgrade.rakumod` | `t/48-upgrade.rakutest` | |
| the benchmark | `lib/Do321/Bench.rakumod`, `lib/Do321/Bench/Terrain.rakumod`, `tools/bench.raku` | `t/53-bench.rakutest`, `t/90-terrain-bench.rakutest` | `bench/README.md` |
| a paired comparison: one optional thing taken away | `lib/Do321/Bench/Compare.rakumod` (the pairs and what they say), `lib/Do321/Bench/StandIn.rakumod` (made-up tasks done by rule), `tools/bench.raku` (`compare`), `bench/compare/` (the tasks and their sets) | `t/106-bench-compare.rakutest` | `bench/README.md`, `docs/decisions/0025-a-paired-comparison.md`, `lib/Do321/Settings.rakumod` (the lines drawn) |
| what keeps being done again in a repository | `lib/Do321/Learn/Repeats.rakumod` (what repeats, and what was not seen), `lib/Do321/CLI/Command/Value/Repeats.rakumod` (`321 value repeats`) | `t/107-what-repeats.rakutest` | `docs/reference.md`, `docs/decisions/0026-what-keeps-being-done-again.md`, `lib/Do321/Settings.rakumod` (the line drawn), `lib/Do321/CLI/Help.rakumod` |
| what ships in a release | `META6.json` | `t/39-dist.rakutest` | `CHANGELOG.md` |

## Every module

One line each: the one idea it holds.

| Module | Holds |
|---|---|
| `bin/321` | the command: hands its arguments to `Do321::CLI`, untouched |
| `lib/Do321/Async.rakumod` | the two concurrency primitives the runtime is built on |
| `lib/Do321/Bench.rakumod` | the benchmark: the same work from the same start, compared |
| `lib/Do321/Bench/Compare.rakumod` | a paired comparison: wins, losses, ties and invalid pairs, the chance of the split, and what it says |
| `lib/Do321/Bench/StandIn.rakumod` | the benchmark's stand-in for a model: a task done by rule, with its lesson kept or not |
| `lib/Do321/Bench/Terrain.rakumod` | what an agent is told of earlier work, measured without a model |
| `lib/Do321/Bench/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Bench.rakumod` |
| `lib/Do321/CLI.rakumod` | the front door: which command was asked for, and the module that answers it |
| `lib/Do321/CLI/AgentNamed.rakumod` | loading the agent a person named, and its byline |
| `lib/Do321/CLI/Command/Agent.rakumod` | 321 AGENT REQUEST, a run typed by hand |
| `lib/Do321/CLI/Command/Agents.rakumod` | 321 agents, whois and an agent profile; built-in packages |
| `lib/Do321/CLI/Command/Agents/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Agents.rakumod` |
| `lib/Do321/CLI/Command/Commands.rakumod` | 321 commands, and slash words from a harness |
| `lib/Do321/CLI/Command/Commands/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Commands.rakumod` |
| `lib/Do321/CLI/Command/Controller.rakumod` | 321 controller |
| `lib/Do321/CLI/Command/Controller/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Controller.rakumod` |
| `lib/Do321/CLI/Command/Doctor.rakumod` | 321 doctor |
| `lib/Do321/CLI/Command/Harness.rakumod` | 321 harness |
| `lib/Do321/CLI/Command/Help.rakumod` | 321 help, the command |
| `lib/Do321/CLI/Command/Hook.rakumod` | 321 hook, the seam a harness calls |
| `lib/Do321/CLI/Command/Hooks.rakumod` | 321 hooks |
| `lib/Do321/CLI/Command/Issuers.rakumod` | 321 issuers |
| `lib/Do321/CLI/Command/Issuers/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Issuers.rakumod` |
| `lib/Do321/CLI/Command/Key.rakumod` | 321 key and 321 version |
| `lib/Do321/CLI/Command/Lessons.rakumod` | 321 lessons |
| `lib/Do321/CLI/Command/Lessons/Reach.rakumod` | `321 lessons why`, `scope` and `restore`: which work a lesson reaches, said and changed by a person |
| `lib/Do321/CLI/Command/Lessons/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Lessons.rakumod` |
| `lib/Do321/CLI/Command/Log.rakumod` | 321 log |
| `lib/Do321/CLI/Command/Mission.rakumod` | when the full screen is wanted, and opening Mission Control |
| `lib/Do321/CLI/Command/Models.rakumod` | 321 models, choose, and the harness notes |
| `lib/Do321/CLI/Command/Models/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Models.rakumod` |
| `lib/Do321/CLI/Command/Operations.rakumod` | 321 operations: the dispatch, and list, new, use and show |
| `lib/Do321/CLI/Command/Operations/Answer.rakumod` | how an operations, reports or issuers command takes its options and says its answer |
| `lib/Do321/CLI/Command/Operations/Dossier.rakumod` | 321 operations dossier |
| `lib/Do321/CLI/Command/Operations/Links.rakumod` | 321 operations link, links, unlink, suspend and resume |
| `lib/Do321/CLI/Command/Operations/Links/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Operations.rakumod` |
| `lib/Do321/CLI/Command/Operations/Steps.rakumod` | 321 operations step |
| `lib/Do321/CLI/Command/Operations/Wake.rakumod` | 321 operations due, hold, release and wake |
| `lib/Do321/CLI/Command/Operations/Wake/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Operations.rakumod` |
| `lib/Do321/CLI/Command/Operations/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Operations.rakumod` |
| `lib/Do321/CLI/Command/Packages.rakumod` | 321 packages |
| `lib/Do321/CLI/Command/Receipt.rakumod` | 321 receipt |
| `lib/Do321/CLI/Command/Receipt/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Receipt.rakumod` |
| `lib/Do321/CLI/Command/Registry.rakumod` | 321 registry and 321 record |
| `lib/Do321/CLI/Command/Registry/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Registry.rakumod` |
| `lib/Do321/CLI/Command/Reports.rakumod` | 321 reports |
| `lib/Do321/CLI/Command/Reports/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Reports.rakumod` |
| `lib/Do321/CLI/Command/Run.rakumod` | 321 run --package |
| `lib/Do321/CLI/Command/Skills.rakumod` | 321 skills |
| `lib/Do321/CLI/Command/Skills/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Skills.rakumod` |
| `lib/Do321/CLI/Command/Status.rakumod` | 321 status |
| `lib/Do321/CLI/Command/Status/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Status.rakumod` |
| `lib/Do321/CLI/Command/Terrain.rakumod` | 321 resources, operations, issuers, reports: the doors |
| `lib/Do321/CLI/Command/Trust.rakumod` | 321 trust |
| `lib/Do321/CLI/Command/Trust/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Trust.rakumod` |
| `lib/Do321/CLI/Command/Upgrade.rakumod` | 321 upgrade and completion |
| `lib/Do321/CLI/Command/Upgrade/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Upgrade.rakumod` |
| `lib/Do321/CLI/Command/Value.rakumod` | 321 value and 321 outcome |
| `lib/Do321/CLI/Command/Value/Repeats.rakumod` | `321 value repeats`: what repeats here, the runs behind one, and putting one aside |
| `lib/Do321/CLI/Command/Value/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Value.rakumod` |
| `lib/Do321/CLI/Commands.rakumod` | the command registry: everything 321 can be asked |
| `lib/Do321/CLI/Complete.rakumod` | what a shell offers when somebody presses TAB |
| `lib/Do321/CLI/Env.rakumod` | what every command is handed: Env, the global options, the home, trust and runner |
| `lib/Do321/CLI/HarnessOptions.rakumod` | which harnesses can be wired, and the options for wiring |
| `lib/Do321/CLI/Help.rakumod` | every help screen |
| `lib/Do321/CLI/Interactions.rakumod` | 321's own record of how it is used |
| `lib/Do321/CLI/Learnt.rakumod` | what the learning commands share: who, where, and the sums |
| `lib/Do321/CLI/Learnt/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Learning.rakumod` |
| `lib/Do321/CLI/Mission.rakumod` | the front of Mission Control's words at the shell: what was asked is read and handed to its word; `tui` and the help |
| `lib/Do321/CLI/Mission/Asked.rakumod` | what was asked of Mission Control at the shell: how the answer is wanted and the options before the word, read from the arguments |
| `lib/Do321/CLI/Mission/Control.rakumod` | hold, resume, steer and attach: a word said to one run, and whether the run took it |
| `lib/Do321/CLI/Mission/Orchestration.rakumod` | an agent that delegates, at the shell: starting an orchestration, following it, listing, showing, stopping and carrying on |
| `lib/Do321/CLI/Mission/Runs.rakumod` | runs and harnesses: every run here with its phase, and the engines this machine has |
| `lib/Do321/CLI/Mission/Saying.rakumod` | how Mission Control's words say what came of them: a title, a usage error, a record for a pipe, a live line, a result |
| `lib/Do321/CLI/Mission/Screen.rakumod` | whether the full screen may open, and opening it |
| `lib/Do321/CLI/Mission/Start.rakumod` | start and restart: a run that outlives the terminal, and saying what was started |
| `lib/Do321/CLI/Mission/Stop.rakumod` | stop: asking a run to stop or stopping it by force, and what came of it from the run's own log |
| `lib/Do321/CLI/Mission/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Mission.rakumod` |
| `lib/Do321/CLI/Operator.rakumod` | the approval an operator command carries |
| `lib/Do321/CLI/Package.rakumod` | how typed words become a work package |
| `lib/Do321/CLI/Package/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Loading.rakumod` |
| `lib/Do321/CLI/Render.rakumod` | how a run and its receipt are printed |
| `lib/Do321/CLI/Render/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Render.rakumod` |
| `lib/Do321/CLI/Slash.rakumod` | slash commands |
| `lib/Do321/CLI/Steering.rakumod` | steering typed during a run |
| `lib/Do321/CLI/Upgrade.rakumod` | `321 upgrade` |
| `lib/Do321/CLI/Upgrade/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Upgrade.rakumod` |
| `lib/Do321/CLI/Wire.rakumod` | the machine-facing invocation: NDJSON in, NDJSON out |
| `lib/Do321/CLI/Workspace.rakumod` | which workspace a command works in |
| `lib/Do321/Clock.rakumod` | the time now, as 321 writes it in the records people read: to the second |
| `lib/Do321/Controller.rakumod` | controllers: things outside a harness that say what must hold |
| `lib/Do321/Controller/ClaudeHooks.rakumod` | what 321 knows about Claude Code's hooks |
| `lib/Do321/Controller/Exercised.rakumod` | what the hooks really did for a project |
| `lib/Do321/Controller/Hooks.rakumod` | the older direct wiring of a controller's own hook command |
| `lib/Do321/Deck.rakumod` | Mission Control's loop: read a key, change the model, draw the frame; and please-fix-this notes |
| `lib/Do321/Deck/Actions.rakumod` | what a key or word does to a run or to the view |
| `lib/Do321/Deck/Choices.rakumod` | the 3 2 1: the choices offered for a run, and doing one |
| `lib/Do321/Deck/Comms.rakumod` | a run's conversation, as lines and as drawn |
| `lib/Do321/Deck/Crew.rakumod` | a run as Mission Control holds it: its state, what it needs, its zone |
| `lib/Do321/Deck/Demo.rakumod` | `321 tui demo`: plays a story in a home of its own, writing each mission's events as 321 would; picks the story for the day, or the one named |
| `lib/Do321/Deck/Demo/Story.rakumod` | what a demo story is: its crew, the missions under way, and what a mission the person starts does |
| `lib/Do321/Deck/Demo/ChristmasEve.rakumod` | the story told from 1 December to 6 January: the reindeer delivering, Comet waiting, Hal lighting the way |
| `lib/Do321/Deck/Demo/LaunchDay.rakumod` | the story told the rest of the year: a shop's release 2.4 going out, Cal waiting, Hal shipping it |
| `lib/Do321/Deck/Detail.rakumod` | the few rows that say what the lens is on |
| `lib/Do321/Deck/Evidence.rakumod` | a run's evidence and receipt as the screen shows them |
| `lib/Do321/Deck/Field.rakumod` | the line a person types on: its words, the cursor, and each edit of it |
| `lib/Do321/Deck/Flow.rakumod` | the flow view: how the lens walks it and how it is drawn |
| `lib/Do321/Deck/Flow/Board.rakumod` | where each run, agent and harness sits on the flow's board |
| `lib/Do321/Deck/Frame.rakumod` | one frame of the screen: where each part goes at this size, and its drawing |
| `lib/Do321/Deck/Help.rakumod` | the screen's own help: its words and keys |
| `lib/Do321/Deck/Input.rakumod` | the typed line laid out, and the agent a half-typed name means |
| `lib/Do321/Deck/Keys.rakumod` | what a key does: the few keys that mean the same anywhere, then the keys of the mode the screen is in |
| `lib/Do321/Deck/Keys/AnsweringAQuestion.rakumod` | a key while a question stands: y is a yes, anything else a no |
| `lib/Do321/Deck/Keys/InTheField.rakumod` | a key while the person is on the field: typing, sending, finishing a word, the palette |
| `lib/Do321/Deck/Keys/MovesTheLens.rakumod` | how the arrows and Tab move the lens over the runs, by the layout shown |
| `lib/Do321/Deck/Keys/OnTheChoices.rakumod` | a key while the arrows walk the 3 2 1 |
| `lib/Do321/Deck/Keys/OnTheRuns.rakumod` | a key while the person is on the runs: moving, choosing, changing the view |
| `lib/Do321/Deck/Keys/Pressed.rakumod` | one key pressed, the model it is applied to and the run the lens was on; what a key can do in more than one mode |
| `lib/Do321/Deck/Keys/WhileFinding.rakumod` | a key while a find has the field |
| `lib/Do321/Deck/Lens.rakumod` | where a person is looking: a run, or in the flow an agent or a harness; one run or one agent alone |
| `lib/Do321/Deck/Line.rakumod` | what a typed line does when Enter is pressed |
| `lib/Do321/Deck/Log.rakumod` | Mission Control's own record of a session |
| `lib/Do321/Deck/Marks.rakumod` | a run's state as a mark, a word, a tone and a light |
| `lib/Do321/Deck/Model.rakumod` | what the screen knows between keys: the crew, what is shown, and its parts (field, lens, palette, overlay, question); moving the lens and asking a question |
| `lib/Do321/Deck/Overlay.rakumod` | what stands over the work until a key is pressed: the help, or a native command's answer |
| `lib/Do321/Deck/Palette.rakumod` | the slash commands a person can say here, and which of those shown the lens is on |
| `lib/Do321/Deck/Prompt.rakumod` | the prompt, its hint, and where the cursor is |
| `lib/Do321/Deck/Question.rakumod` | what a person is asked before something is done: the words, and what a yes does |
| `lib/Do321/Deck/Slash.rakumod` | the slash palette, running a slash command, and the sheet its answer is shown on |
| `lib/Do321/Deck/Table.rakumod` | the table view (a row a run) and the rail |
| `lib/Do321/Deck/Terminal.rakumod` | the terminal, owned for a full-screen session and given back |
| `lib/Do321/Deck/Terrain.rakumod` | Mission Control's view of operations, steps and dossiers |
| `lib/Do321/Deck/Tracklines.rakumod` | the tracklines view (a line an agent) and its panel |
| `lib/Do321/Deck/Welcome.rakumod` | the welcome shown the first time Mission Control opens |
| `lib/Do321/Deck/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Deck.rakumod` |
| `lib/Do321/Figures.rakumod` | the sums 321 does on a list of figures: the median |
| `lib/Do321/Harness/ACP.rakumod` | the front of the harnesses driven through the Agent Client Protocol: what is enforced and how, and every name, each from the module under `ACP/` that owns it |
| `lib/Do321/Harness/ACP/Copilot.rakumod` | GitHub Copilot CLI as an ACP agent: the grants it has tools for, and the flags that hold it to them |
| `lib/Do321/Harness/ACP/Gemini.rakumod` | Gemini CLI as an ACP agent: the grants it has tools for, and the policy file that holds it to them |
| `lib/Do321/Harness/ACP/Grants.rakumod` | which grants cover a kind of tool, as the protocol names kinds |
| `lib/Do321/Harness/ACP/Harness.rakumod` | one harness driven through the protocol: detecting it, holding it for a run, running it and saying how it ended |
| `lib/Do321/Harness/ACP/Harnesses.rakumod` | the three harnesses 321 drives through the protocol, each as it is started |
| `lib/Do321/Harness/ACP/OpenCode.rakumod` | OpenCode as an ACP agent: the configuration that holds it, how it names a model, whose models it reaches |
| `lib/Do321/Harness/ACP/Talk.rakumod` | one ACP conversation, as messages in and messages out, with no process: permission asked, tools seen, turns ended |
| `lib/Do321/Harness/Adapter.rakumod` | the contract: what a harness adapter is, what it is handed and hands back, and what it may claim to enforce |
| `lib/Do321/Harness/ClaudeCode.rakumod` | driving Claude Code: its command line, its permissions, and what it reports |
| `lib/Do321/Harness/ClaudeCode/Stream.rakumod` | reading Claude Code's stream: each line into an event, the last into a summary |
| `lib/Do321/Harness/Codex.rakumod` | driving OpenAI's codex CLI |
| `lib/Do321/Harness/Command.rakumod` | a harness taught by describing its command line |
| `lib/Do321/Harness/Enforcement.rakumod` | what actually protects a piece of work on one harness |
| `lib/Do321/Harness/Enforcement/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Harness.rakumod` |
| `lib/Do321/Harness/Models.rakumod` | what the runtime knows about the models a harness can be asked for |
| `lib/Do321/Harness/Names.rakumod` | harnesses as Mission Control names and shows them |
| `lib/Do321/Harness/Notes.rakumod` | what 321 has learnt about driving each harness |
| `lib/Do321/Harness/Pi.rakumod` | driving the Pi coding agent |
| `lib/Do321/Harness/Procedure.rakumod` | a deterministic procedure: steps 321 runs itself, with no model |
| `lib/Do321/Harness/Reading.rakumod` | reading what a harness says: a field that may not be text, a first line cut to length |
| `lib/Do321/Harness/Recommend.rakumod` | which harness to run an agent on, as advice |
| `lib/Do321/Harness/Recommend/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Harness.rakumod` |
| `lib/Do321/Harness/Registry.rakumod` | the harness registry: which adapters are installed, and which one a run goes to |
| `lib/Do321/Harness/Versions.rakumod` | which version of a harness is trusted here |
| `lib/Do321/Harness/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Harness.rakumod` |
| `lib/Do321/JSON.rakumod` | JSON for the runtime: reading, writing, the canonical form |
| `lib/Do321/JSON/Document.rakumod` | a JSON document kept in a file of its own, read or not there |
| `lib/Do321/Learn.rakumod` | the front of what is learnt: every name of it, each from the module under `Learn/` that owns it |
| `lib/Do321/Learn/Applied.rakumod` | what a run was started knowing: its place, its lessons and its skills, a line for each run |
| `lib/Do321/Learn/Files.rakumod` | how what is learnt is read and written: a document in a file, a line added to a file that only grows |
| `lib/Do321/Learn/Guard.rakumod` | words that should not be written where others read them: a path, an address, a secret |
| `lib/Do321/Learn/KnowledgeStore.rakumod` | a knowledge store: the places it serves, its lessons, where its knowledge may go, and who may be told a lesson |
| `lib/Do321/Learn/Lesson.rakumod` | one lesson: whose it is, whether it applies to a piece of work, its changes of state |
| `lib/Do321/Learn/Lessons.rakumod` | where a place keeps its lessons: reading them, and adding one on trial |
| `lib/Do321/Learn/Measures.rakumod` | the work done, read from the runs' receipts and summed |
| `lib/Do321/Learn/Outcomes.rakumod` | what came of a run: the outcome a person or a check gave it, kept beside the lessons |
| `lib/Do321/Learn/Place.rakumod` | the place work is done in: the repository a directory is in |
| `lib/Do321/Learn/Proposals.rakumod` | a lesson proposed from an outcome or a steer, put on trial, judged and kept or reverted |
| `lib/Do321/Learn/Record.rakumod` | an agent's record, and the outcome reports a person may share |
| `lib/Do321/Learn/Repeats.rakumod` | what keeps being done again in a place: the same thing looked up, asked or corrected in piece after piece of work, and what was not seen |
| `lib/Do321/Learn/Terms.rakumod` | the fixed terms of what is learnt: schemas, a lesson's states and label, what may be said of a run |
| `lib/Do321/Learn/Told.rakumod` | what a run is told of what is known: which lessons, in what order, and where they may go |
| `lib/Do321/Learn/WorkAsked.rakumod` | a piece of work as a lesson asks of it: who does it, its operation, its harness and the files it names |
| `lib/Do321/Learn/Value.rakumod` | 321 value: periods compared, the baseline a person states, and savings said with their basis |
| `lib/Do321/Learn/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Learning.rakumod` |
| `lib/Do321/Learn/Work.rakumod` | one run as the sums need it |
| `lib/Do321/Operations.rakumod` | the front of the store of operations: every name of it, each from the module under `Operations/` that owns it |
| `lib/Do321/Operations/Address.rakumod` | how an operation, a step and a report are named, and the parts an address can ask for |
| `lib/Do321/Operations/Check.rakumod` | is everything a place keeps as it was written: each report where it says, each link, each digest |
| `lib/Do321/Operations/Dossier.rakumod` | a step's dossier, worded, kept by digest and told beside the package |
| `lib/Do321/Operations/Dossier/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Operations.rakumod` |
| `lib/Do321/Operations/Earlier.rakumod` | carrying over a store an earlier 321 kept as tracks |
| `lib/Do321/Operations/Folder.rakumod` | the folders of an operation and of a step: reading what was written, and publishing a step or a report once |
| `lib/Do321/Operations/NeedToKnow.rakumod` | need to know: which reports a step's dossier takes, and why |
| `lib/Do321/Operations/NeedToKnow/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Operations.rakumod` |
| `lib/Do321/Operations/Objects.rakumod` | what a place keeps by digest: a dossier, a manifest |
| `lib/Do321/Operations/Reading.rakumod` | reading the reports: one part of one, those about some words, how one stands to the others |
| `lib/Do321/Operations/Report.rakumod` | a report shaped from what was written (checked, made safe) and published on its step |
| `lib/Do321/Operations/Report/OfARun.rakumod` | the report a run leaves on its step, from its receipt |
| `lib/Do321/Operations/Resolve.rakumod` | what an address names in a place, or why it names nothing |
| `lib/Do321/Operations/Schedule.rakumod` | steps set to run later, and what is due |
| `lib/Do321/Operations/Store.rakumod` | what one place keeps of its operations: each one's folder, the actions not yet ended, the operation in use |
| `lib/Do321/Operations/Sweep.rakumod` | sweep: an operation's reports consolidated into a digest |
| `lib/Do321/Operations/Sweep/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Operations.rakumod` |
| `lib/Do321/Operations/WorkLinks.rakumod` | links from a work system's references to operations here |
| `lib/Do321/Orchestrate.rakumod` | an orchestration: one objective, divided, run and brought back |
| `lib/Do321/Protocol.rakumod` | the public protocols: schema names, vocabularies, identities |
| `lib/Do321/Protocol/Shape.rakumod` | the protocol documents as field tables, in their order |
| `lib/Do321/Registry.rakumod` | the front of the agent registry and the skills kept from it: every name of them, each from the module that owns it |
| `lib/Do321/Registry/Client.rakumod` | the registry as it is asked: which one, as whom, and one question at a time through curl |
| `lib/Do321/Registry/Copy.rakumod` | the copy of the registry kept here: syncing it, and the agents and skills it lists |
| `lib/Do321/Registry/Refusal.rakumod` | what cannot be done with the registry or a skill kept from it, said and thrown |
| `lib/Do321/Run.rakumod` | the front door of a run: the runner, which has the harnesses a run may be placed on, and the names a caller of a run needs |
| `lib/Do321/Run/Choose.rakumod` | the one place a run's curation is asked for |
| `lib/Do321/Run/Cost.rakumod` | what a run cost, as a receipt says it: a cost carries its basis, and two costs add as one |
| `lib/Do321/Run/Curate.rakumod` | how an agent decides what a piece of work needs |
| `lib/Do321/Run/Curate/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Run.rakumod` |
| `lib/Do321/Run/Dir.rakumod` | one directory a run, one writer a file |
| `lib/Do321/Run/Directives.rakumod` | directives to a run under way: taken in order, applied once, summarised on the receipt |
| `lib/Do321/Run/Evidence.rakumod` | what a receipt shows, in the order a person asks |
| `lib/Do321/Run/Evidence/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Run.rakumod` |
| `lib/Do321/Run/Fold.rakumod` | a run's state, folded from its events |
| `lib/Do321/Run/Fold/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Run.rakumod` |
| `lib/Do321/Run/History.rakumod` | what the crew has done, read from the receipts |
| `lib/Do321/Run/Host.rakumod` | hosting a run: the doors to launch a run or a package under a host of its own, and restart |
| `lib/Do321/Run/Host/HostOfARun.rakumod` | the host of one run: it waits its turn, runs the session, keeps the log and the heartbeat |
| `lib/Do321/Run/Host/PackageBeingHosted.rakumod` | a work package being hosted: checked, given a run directory, handed to a host |
| `lib/Do321/Run/Host/RunBeingLaunched.rakumod` | a run typed by a person, being launched under a host |
| `lib/Do321/Run/Host/Spawn.rakumod` | starting the host process of a run, detached from the terminal |
| `lib/Do321/Run/Host/Stopping.rakumod` | stopping a run's host, and sweeping up what a host that is gone left behind |
| `lib/Do321/Run/Host/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Host.rakumod` |
| `lib/Do321/Run/Options.rakumod` | what a caller hands a run besides its package, and where its events go |
| `lib/Do321/Run/Plan.rakumod` | the execution plan a run is pinned to before it begins |
| `lib/Do321/Run/Prompt.rakumod` | what an agent is told before an attempt, in the order it is told |
| `lib/Do321/Run/Prompt/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Prompt.rakumod` |
| `lib/Do321/Run/Resources.rakumod` | what a piece of work may be given besides its workspace |
| `lib/Do321/Run/CommitOfWork.rakumod` | one commit of finished work in a caller's workspace: those files and nothing else, the repository's own checks deciding |
| `lib/Do321/Run/WorkspaceCopy.rakumod` | a copy of a workspace for one run among several to write in, and bringing what it changed back |
| `lib/Do321/Run/Resources/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Run.rakumod` |
| `lib/Do321/Run/Runner/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Runner.rakumod` |
| `lib/Do321/Run/Session.rakumod` | one run of one package, from the door to its sealed receipt: the story, told with the parts under `Run/Session/` |
| `lib/Do321/Run/Session/Attempt.rakumod` | one attempt of a run: what the harness was handed, what it answered, and what is said of it |
| `lib/Do321/Run/Session/Attempts.rakumod` | the attempts of one run, made in turn until it ends |
| `lib/Do321/Run/Session/Budget.rakumod` | what a run may spend and has spent: money and turns across attempts, and its time |
| `lib/Do321/Run/Session/CompletionChecks.rakumod` | the checks a package binds to its work, which 321 runs itself, confined, once the agent has stopped |
| `lib/Do321/Run/Session/Deliveries.rakumod` | what 321 put before the harness in an attempt: hashed, logged, and one salted digest on the receipt |
| `lib/Do321/Run/Session/DoneConditions.rakumod` | the done conditions decide whether the work is done, not the agent's word |
| `lib/Do321/Run/Session/Improvement.rakumod` | a run toward a target: each attempt checked and measured, the best that passed kept, and why the attempts stop |
| `lib/Do321/Run/Session/Door.rakumod` | what stops a package at the door: the package itself, and the agent's own IZ4 |
| `lib/Do321/Run/Session/EarlierRun.rakumod` | the run this one continues or follows: what carries on from it, and why it may not |
| `lib/Do321/Run/Session/GivenResources.rakumod` | what a run is given besides its workspace: found here, or refused, and how each was left |
| `lib/Do321/Run/Session/Governance.rakumod` | controllers on a run: their context in the prompt, the hooks that report back, the finished work put to each |
| `lib/Do321/Run/Session/Governance/Governing.rakumod` | one controller's standing on one run, and the evidence the receipt gets of it |
| `lib/Do321/Run/Session/Governance/HookLog.rakumod` | where one run's hooks report back |
| `lib/Do321/Run/Session/Grants.rakumod` | what a run may do: its effective grants, the exact approval, and what a person may do about a need |
| `lib/Do321/Run/Session/InstructionHistory.rakumod` | everything a run was told, in order, written beside it and digested on the receipt |
| `lib/Do321/Run/Session/PinnedSkills.rakumod` | the skills pinned for one run: found, given, seen in use, and accounted for |
| `lib/Do321/Run/Session/PinnedSkills/Release.rakumod` | finding the release of a skill a package pins, or refusing |
| `lib/Do321/Run/Session/PinnedSkills/Seen.rakumod` | what a run saw of one skill, and the receipt's account of it |
| `lib/Do321/Run/Session/Placement.rakumod` | where a run is placed: the procedure its request names, or the first harness that can hold it to its grants |
| `lib/Do321/Run/Session/Placement/Guarantees.rakumod` | what a receipt says of each thing a run had to be held to, and why its harness was chosen |
| `lib/Do321/Run/Session/Receipt.rakumod` | the receipt of one run as it is written: each thing a run says on it, and its sealing |
| `lib/Do321/Run/Session/Refusal.rakumod` | why a package is not run: the reason, its details, and an event to tell first |
| `lib/Do321/Run/Session/Target.rakumod` | the target a package sets for a measure of its work: the line, which of two figures is better, and how samples become one |
| `lib/Do321/Run/Session/Telling.rakumod` | the events of one run, told in order, and the tools 321 saw fail |
| `lib/Do321/Run/Session/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Session.rakumod` |
| `lib/Do321/Run/Tool.rakumod` | the bounded interface between a procedure and an outside tool |
| `lib/Do321/Run/Tool/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Tool.rakumod` |
| `lib/Do321/Run/Words.rakumod` | the words that act on runs, the same at the terminal and in Mission Control |
| `lib/Do321/Screen.rakumod` | what a command says, as values, before it is text |
| `lib/Do321/Screen/Catalogue.rakumod` | each screen built from facts: one function a screen, nothing printed |
| `lib/Do321/Screen/Look.rakumod` | how 321 speaks to a person: every command's words pass through it |
| `lib/Do321/Screen/Palette.rakumod` | the colours the family shares |
| `lib/Do321/Screen/Result.rakumod` | what a command says, for a program |
| `lib/Do321/Settings.rakumod` | how 321 paces itself and how much it holds: every such number, named and explained |
| `lib/Do321/Skill/Bundle.rakumod` | a skill as a whole folder |
| `lib/Do321/Skill/Format.rakumod` | the open Agent Skills format, checked |
| `lib/Do321/Skill/Format/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Skills.rakumod` |
| `lib/Do321/Skill/FromRegistry.rakumod` | a skill fetched from the registry and installed, each file checked; and whether the registry has a newer one |
| `lib/Do321/Skill/Installed.rakumod` | one skill kept on this machine: its text, what it is a copy of, the versions kept before it; installed, put back, removed, marked for every run |
| `lib/Do321/Skill/Needs.rakumod` | what a skill says it needs of a run, and why a run's grants do not meet it |
| `lib/Do321/Skill/Promote.rakumod` | a person's own skills, made from kept lessons |
| `lib/Do321/Skill/Promote/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Skills.rakumod` |
| `lib/Do321/Skill/Shelf.rakumod` | the skills kept on this machine: all of them, the ones for every run, and their text as a run is given it |
| `lib/Do321/Sys.rakumod` | the operating-system facts Mission Control rests on |
| `lib/Do321/Trust.rakumod` | resolving an agent's name to a pinned package, and loading it |
| `lib/Do321/Trust/Digest.rakumod` | a package directory's digest, and checking its signature |
| `lib/Do321/Trust/Ed25519.rakumod` | Ed25519 signatures in plain Raku |
| `lib/Do321/Trust/Issuers.rakumod` | the front of the issuers a person trusts: every name of them, each from the module under `Issuers/` that owns it |
| `lib/Do321/Trust/Issuers/Kept.rakumod` | the issuers as they are kept in issuers.json, and the keys revoked here, which outlive them |
| `lib/Do321/Trust/Issuers/KeyDocument.rakumod` | one reading of an issuer's key document against the keys held: revocations, the key list, endorsements offered |
| `lib/Do321/Trust/Issuers/Messages.rakumod` | what an issuer signs, byte for byte: a package, a revocation, an endorsement |
| `lib/Do321/Trust/Issuers/Signed.rakumod` | who signed a package, or why its signature is refused; whether an issuer wants signatures; where its work may join |
| `lib/Do321/Trust/Issuers/Trusting.rakumod` | a person's word on an issuer: trusting it, adding, accepting and revoking its keys, suspending and forgetting it |
| `lib/Do321/Trust/Keys.rakumod` | the runtime's own signing key |
| `lib/Do321/Trust/Words.rakumod` | the sentences beside it that take choosing (one of several, a count, a mark the terminal decides); their words are in `lib/Do321/Words/EN/Trust.rakumod` |
| `lib/Do321/Words.rakumod` | `phrase` and `phrases`: what 321 says to a person, asked for by dotted key and said in their language |
| `lib/Do321/Words/Catalogues.rakumod` | which module holds each part's words in each language; read when the part first speaks |
| `lib/Do321/Words/Dictionary.rakumod` | the dictionary: a key looked up in the place's variant, then the language, then English; counted sentences and lines |
| `lib/Do321/Words/EN/Agents.rakumod` | in English, by key: what `321 agents` and `321 whois` say around the package's own words |
| `lib/Do321/Words/EN/Bench.rakumod` | in English, by key: what the offline measurement of Terrain says: the title of its table and the words to read it by; what the benchmark says: a task or arm that is not well made, the history an arm is told, the reports of results and of harness versions |
| `lib/Do321/Words/EN/Commands.rakumod` | in English, by key: what `321 commands` says, and a slash word at the shell that cannot be carried out |
| `lib/Do321/Words/EN/Controller.rakumod` | in English, by key: what `321 iz4 install`, `status` and `remove` say: refusals, adopted wiring, the next step, all wired; what 321 says of a controller and for one: why iz4 could not be asked, what a hook tells the agent and the person, what the hooks' records come to |
| `lib/Do321/Words/EN/Deck.rakumod` | in English, by key: what Mission Control says: the header, the lens, a run's evidence, the terrain, the 3 2 1, the palette, what is said back, and its own log |
| `lib/Do321/Words/EN/Doctor.rakumod` | in English, by key: what `321 doctor` says: the adapters, the tools, iz4, trust and what next |
| `lib/Do321/Words/EN/Harness.rakumod` | in English, by key: what a status of enforcement says: its lines, the one-row verdict, the warnings, what an install came to; what is said of a harness where it is named and shown: a steer, what it was held to, its native capabilities, why it cannot be asked for, the matrix cells; why a harness is the advice: the why of a harness recommendation; what the harness adapters say (ACP, Command, Codex, Pi): what a harness is, why it cannot hold a set of grants, a refusal in the protocol, the result asked for again, how an attempt ended |
| `lib/Do321/Words/EN/Hook.rakumod` | in English, by key: what `321 hook` says of its own: the reason kept with a verdict, and work that went unchecked |
| `lib/Do321/Words/EN/Host.rakumod` | in English, by key: what hosting a run says (shared by the modules under `Run/Host/`): why a run cannot be launched or a package hosted, what the host says of itself, why a request was refused, how a run was stopped |
| `lib/Do321/Words/EN/Issuers.rakumod` | in English, by key: what `321 issuers` says: the list, trusting one, its keys, a refresh, and forget, suspend and resume; what is said about issuers: why an issuer, a key or a key document is not taken, who revoked a key, why a signed package is told nothing or refused |
| `lib/Do321/Words/EN/Learning.rakumod` | in English, by key: what the learning commands say alike: no repository here, how far back, and what a set of runs came to; what learning says: a lesson or knowledge store that cannot be kept, who may be told a lesson, a lesson as a run is told it, what the runs say of one, what a saving rests on, and an agent's record (Learn and the modules under Learn/) |
| `lib/Do321/Words/EN/Lessons.rakumod` | in English, by key: what `321 lessons` says: the list, adding, the evidence for one, keeping, reverting, removing, and its refusals |
| `lib/Do321/Words/EN/Loading.rakumod` | in English, by key: why a run is refused before it starts: grants, network, resources, skills, step, output schema |
| `lib/Do321/Words/EN/Mission.rakumod` | in English, by key: what Mission Control's words say at the shell: tui, start, stop, restart, hold, resume, steer, harness can, orchestration |
| `lib/Do321/Words/EN/Models.rakumod` | in English, by key: what `321 models`, `321 choose` and the `321 harness` notes, advice and versions say; what is wrong with a model connector: the problems a connector document is checked for |
| `lib/Do321/Words/EN/Operations.rakumod` | in English, by key: what `321 operations dossier` says: what a step would be told, and what the dossier weighed; what `321 operations link`, `links`, `unlink`, `suspend` and `resume` say; what `321 operations step` says: what a new step needs, when it runs, and what to do next; what `321 operations due`, `hold`, `release` and `wake` say, and the report a sweep leaves on its step; what `321 operations` says: the list, new, use and show, and their refusals; what a step's dossier says: the lines an action is told, the closing instruction, why a package joins no step, and what is said of an action whose run never ended it; what need to know says: how a report reads to an action, why a thing was left out, a name that is no report here, and what comes next; what a schedule says: a time or zone not taken, why a step set to run stands where it does, and what the crontab said; what a sweep says: the digest as a run is told it in short and whole, why none was made, and what a look over the digests found; what the store of operations says: why an operation, a step, a report or an address is refused, what a look over the store found, and why a work reference joins no operation (Operations, WorkLinks, and a few said by Sweep) |
| `lib/Do321/Words/EN/Orchestrate.rakumod` | in English, by key: what an orchestration says: why a plan is refused, its host's notes, what a unit's agent is told, what its receipt established |
| `lib/Do321/Words/EN/Packages.rakumod` | what `321 packages` says, in English: verdicts, the files digested, next steps |
| `lib/Do321/Words/EN/Prompt.rakumod` | in English, by key: what a run is told before it starts: the prompt a harness is handed, heading by heading |
| `lib/Do321/Words/EN/Protocol.rakumod` | in English, by key: what the protocol says of a document that is not sound: the validators' findings, bad identities, times and durations, and the shapes' type errors |
| `lib/Do321/Words/EN/Receipt.rakumod` | in English, by key: what `321 receipt` says: a run to show, a file verified or not |
| `lib/Do321/Words/EN/Registry.rakumod` | in English, by key: what `321 registry` and `321 record` say: the copy here, the token, sharing, a record, and how long ago; what 321 says of the agent registry and the skills kept here: why one cannot be reached, installed, put back or given to a run |
| `lib/Do321/Words/EN/Render.rakumod` | in English, by key: what a run says on a person's screen: a line for each event, and the receipt's rows |
| `lib/Do321/Words/EN/Reports.rakumod` | in English, by key: what `321 reports` says: showing a report or a digest, the sweep, leaving a report, find, related and the check |
| `lib/Do321/Words/EN/Run.rakumod` | in English, by key: what curation says: what is wrong with a curation document, a kind of work or a profile the agent does not have, and each reason for the profile it chose; what a run's directory says: why a directory or file cannot be used, why a run cannot be found by the name given, why a request to a run is not sent or believed, where a run stands; why a directive to a run under way is rejected; what a receipt's view says: the value of each row in `321 receipt show` and on Mission Control's evidence pane; what a run's conversation says of the run itself: its notes, the mark on a thing you sent, its tokens, model and cost; what an execution plan says: why a harness cannot run what was asked, what stood in, the configuration in a few words; what is said of a resource: why an address cannot be kept, a resource added or found, or a worktree made of one |
| `lib/Do321/Words/EN/Runner.rakumod` | in English, by key: what the session and the runner say of a run: why a package is refused, what a completion check came to, the guarantees, why this harness |
| `lib/Do321/Words/EN/Session.rakumod` | in English, by key: what a run's session says (shared by the parts under `Run/Session/`): why a package is refused, what may not be granted, what its controllers did, which limit ended it, why it ends blocked |
| `lib/Do321/Words/EN/Skills.rakumod` | in English, by key: what `321 skills` says: the lists, installing, making, always, publishing, checking, exporting, and its refusals; what is said about a skill as a whole folder: why a path, a manifest, a kept copy or an archive is refused; what is wrong with a skill against the open Agent Skills format, in the reference validator's words; what is said about a person's own skills: check warnings, the text of a skill made of lessons, why one is not made, given or published |
| `lib/Do321/Words/EN/Slash.rakumod` | in English, by key: what is wrong with a command file, what an agent is told when a command gives nothing else, and why no agent could be chosen |
| `lib/Do321/Words/EN/Status.rakumod` | in English, by key: what `321 status` says: how long ago, the workspace and its IZ4, agents, deploy, receipts, the last runs and the next step |
| `lib/Do321/Words/EN/Sys.rakumod` | in English, by key: why a file was not read as ours, and why a directory is not safe to hold control files |
| `lib/Do321/Words/EN/Terrain.rakumod` | in English, by key: what `321 resources` says: the list, one added, one removed |
| `lib/Do321/Words/EN/Tool.rakumod` | in English, by key: what a bound tool says: why an approval does not hold, why a call to dp is refused, a status or a plan in a line, what the engine did |
| `lib/Do321/Words/EN/Trust.rakumod` | in English, by key: what `321 trust` says: the trust file, a project's pins, the check, the network, how many runs at once, the policy in words; what the digest and signature checks say: why a package folder, its DIGEST, its SIGNATURE or a public key does not hold; what trust says: why a trust file, a name, a package or a key is refused, what a loaded package is labelled; shared by Trust, Trust::Keys and Trust::Ed25519 |
| `lib/Do321/Words/EN/Upgrade.rakumod` | in English, by key: what `321 upgrade` and `321 completion` say: where this 321 stands, what was replaced, usage errors; why an upgrade was refused: the release, its sha256, the file fetched, the link |
| `lib/Do321/Words/EN/Value.rakumod` | in English, by key: what `321 value` and `321 outcome` say: the totals, what was saved and what it rests on, the comparison, an outcome and what it taught |
| `lib/Do321/Words/EN/Wire.rakumod` | in English, by key: the prose of the machine-facing invocation: protocol error messages, a run refused before it began, two stderr lines |
| `lib/Do321/Words/Locale.rakumod` | the person's locale from their environment, where its words are looked for, and how it counts |
| `lib/Do321/Words/Template.rakumod` | a sentence with named slots, and filling them |
| `tools/bench` | the benchmark runner's command |
| `tools/bench.raku` | the benchmark runner, and its spending ledger |
| `tools/demo` | the local demonstration's command: a target, a refusal, a lesson retired, a paired comparison and what repeats, on stand-ins |
| `tools/demo.raku` | the local demonstration, scene by scene |
| `tools/harness-matrix` | prints the harness table `docs/harnesses.md` carries |
| `tools/new-harness` | the files a new harness adapter starts from |
| `tools/raku-land` | makes the package raku.land carries |
| `tools/snapshot-screens` | every screen in the design, rendered from the fixtures |

## Seams and traps

What reads this repo from outside, and what must not move without telling its reader.

- **Programs read `--brief` and `--json`, never a screen.** The `--brief`
  records are pinned by `t/20-brief.rakutest` and
  `t/82-operations-cli.rakutest`. A field is added at the end; none is
  reordered or removed without telling each reader.
- **`321 packages builtin NAME` prints a path and nothing else** whenever it
  is read by a program. iz4 reads it.
- **`schemas/run-receipt.v1.json` and `schemas/work-package.v1.json` are the
  contract with work systems.** A work system reads a receipt's `dossier`
  field. Change a field there only with its reader.
- **A package signature has one form**, shared with whoever signs:
  `testdata/package-signature/v1.json` holds the vectors both sides test
  against (`t/95-package-signature-vectors.rakutest`).
- **A work system's own words are never read or renamed**: its Track, its
  Step, a reference such as `track:123/abc`. They are carried as written.
- **`lib/Do321/Operations/Earlier.rakumod` is the only code that reads an
  earlier store.** Nothing else should learn the earlier names.
- **Tests that protect a promise say so in their opening comment**, by the
  promise's name (it ends `.cli.321.do`). Changing an assertion in one
  needs the owner's signed yes before it can be committed. `IZ4` holds
  the promises.
- **A module is read when it is asked for.** `lib/Do321/CLI.rakumod` names a
  command's module by a `require` in `routine-for`, `bin/321` hands Mission
  Control in as a loader, and the screen is read only for `321 tui`. A
  `use` of a command's module in the dispatch makes every start read it:
  321 from source then takes seconds, and the commit gate's tests time
  out. `t/98-starts-light.rakutest` keeps the door light. A `require`
  goes in a named routine: one in a block is left out of the compiled
  binary (ash/rakupp#356), so run a new binary from another directory.
- **Every file starts with its copyright notice**, on the first line, or
  the second under a `#!` line; Markdown carries it as a comment.
  `t/69-copyright.rakutest` fails for a new file without one, and says
  which files cannot carry one. `tools/new-harness` writes it into the
  files it makes.
- **An exported name has one home.** Two modules that export a constant
  of one name each see the other's, by the order they load
  (ash/rakupp#357); an exported class answers to the last part of its
  name too, so the agent registry's exception and the harness registry
  both answer to `Registry`, and a test that loads both names the
  harness registry in full. `t/99-one-name-one-constant.rakutest` keeps
  the constants apart.
- **Mission Control's tracklines** (a row an agent) are a drawing in
  `lib/Do321/Deck/Tracklines.rakumod`, not an operation, and keep that name.
