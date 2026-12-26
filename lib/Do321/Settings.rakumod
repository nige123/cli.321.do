# Copyright Nige Ltd. Author: Nigel Hamilton.
#| How 321 paces itself and how much it holds: the numbers, in one place.
#|
#| Each one is a judgement about people, machines and the work, not a
#| law, so it is named and explained here rather than buried in the code
#| that uses it.  Times are in seconds unless the name or its line says
#| otherwise; the welcome keeps its own time, in milliseconds.
#|
#| What is not here: the numbers a contract fixes (exit codes, signal
#| numbers, a protocol's version, the limits the skill format sets on a
#| skill).  Those are not ours to tune, and they stay with the code that
#| speaks the contract.
unit module Do321::Settings;

# --- a run and its host -------------------------------------------------------

#| How old a heartbeat may be before a living host is called quiet.
constant HEARTBEAT-STALE is export = 10;

#| How long a delivered stop may take before the host signals the runtime.
constant STOP-GRACE is export = 30;

#| How long a stopped process gets between SIGTERM and SIGKILL.
constant KILL-GRACE is export = 5;

#| How large a run's log may grow, in bytes, before the agent's words are dropped.
constant RUN-LOG-CAP is export = 64 * 1_048_576;

#| How many conversation lines a run's state keeps in memory.
constant KEEP-LINES is export = 2000;

#| How long a tool a procedure runs may take, when its step sets no time of its own.
constant TOOL-TIMEOUT is export = 120;

#| How much a tool may say, in bytes, when its step sets no size of its own.
constant TOOL-MAX-OUTPUT is export = 256 * 1024;

# --- the wire: a work system reading a run as it happens ------------------------

#| How many events may wait for a slow reader.
constant EVENT-BUFFER is export = 4096;

#| How long exit waits for stdout after the run.
constant DRAIN-TIMEOUT is export = 5;

#| How long a commit of finished work may take before it is given up: a
#| repository's own checks on a commit can run for minutes.
constant MOST-SECONDS-FOR-A-COMMIT is export = 900;

#| How many times the work goes back to the agent when a check 321 ran
#| itself says it is not done, before the run ends blocked for a person.
constant MOST-TIMES-SENT-BACK is export = 2;

#| How far the commit a target's work starts from may measure from what
#| the package expected of it, as a share of that, where the package
#| does not say: further off, and the two are not measuring the same thing.
constant BASELINE-TOLERANCE is export = 0.1;

#| A thing is said to keep being done again when it was seen in this
#| many pieces of work: a heuristic, and `321 value repeats --at-least`
#| says another.
constant REPEATS-AT-LEAST is export = 3;

#| A paired comparison says which way it went only where a split that
#| lopsided would come up by chance less often than this (the sign
#| test), and says no difference was seen only over this many pairs.
#| Both are heuristics, shown with every comparison they decide.
constant COMPARE-MOST-CHANCE  is export = 0.05;
constant COMPARE-FEWEST-PAIRS is export = 6;

# --- orchestration: one agent handing work to others ------------------------------

#| 321's own bounds, under whatever the agent's package asks for: a plan
#| never fans out past them.  The most units of work one plan may hold...
constant MAX-UNITS is export = 8;

#| ...the most of them at work at once...
constant MAX-CONCURRENT is export = 4;

#| ...and the most times one unit is tried again.
constant MAX-RETRIES is export = 2;

#| How often the orchestrator looks to see whether a unit has finished.
constant ORCHESTRATE-POLL is export = 0.5;

# --- learning: what counts as evidence ----------------------------------------

#| Fewer judged comparable runs than this changes no choice of harness or model.
constant MIN-JUDGED is export = 3;

#| Fewer runs than this of one arm on one task is not evidence, in a bench.
constant BENCH-MIN-SAMPLE is export = 3;

#| The fewest kept lessons for one agent before a skill is suggested.
constant SKILL-SUGGEST-AT is export = 3;

#| The longest correction kept as a lesson's words, in characters.
constant LESSON-TEXT-MAX is export = 1000;

#| How many outcome reports go to a registry in one request.
constant REPORT-BATCH is export = 200;

# --- operations, reports and the dossier -----------------------------------------

#| The longest headline a report keeps, in characters: the rest is cut with an ellipsis.
constant HEADLINE-MAX is export = 120;

#| How much a dossier may hold when nobody says: an estimate, in tokens.
constant DOSSIER-BUDGET is export = 1200;

#| Mandatory understanding beyond this many times the budget is not
#| compiled at all: the action is refused with the reason, never handed a
#| context it cannot hold, and nothing mandatory is dropped in silence.
constant DOSSIER-CEILING-FACTOR is export = 8;

#| How many left-out reports a dossier names before it says "…".
constant MAX-OMITTED-SHOWN is export = 8;

#| An action compiled this long ago, with no run started for it, is called abandoned.
constant NEVER-STARTED is export = 600;

#| A foreground run keeps no host to ask, so only its receipt, or this
#| long without one (a day), settles what became of it.
constant FOREGROUND-GIVE-UP is export = 86400;

# --- what is kept on disk, and for how long ---------------------------------------

#| A log of the screen or of the command line starts again past this
#| many bytes, keeping the one before.
constant LOG-MAX is export = 1_000_000;

#| One reading of the runs opens at most this many receipts; the screen
#| says so when it stopped there, rather than letting a count look complete.
constant RECEIPTS-READ-CAP is export = 500;

#| The record of what the controllers were asked: entries older than
#| this many days are pruned (the window a status reports)...
constant EXERCISED-DAYS is export = 7;

#| ...and past this size, in bytes, only the newest lines are kept, whatever their age...
constant EXERCISED-BYTES is export = 400_000;

#| ...this many of them.
constant EXERCISED-KEEP is export = 2000;

# --- Mission Control ------------------------------------------------------------

#| An activity beat stops this long after a run's last event.
constant BEAT-QUIET is export = 20;

#| A living run with no event for this long is called quiet.
constant QUIET-WARN is export = 300;

#| A control with no acknowledgement in this long is called unconfirmed.
constant ACK-TIMEOUT is export = 5;

#| The Terrain view reads the place again once what it holds is this old.
constant TERRAIN-REFRESH is export = 2e0;

#| The tracklines keep a side panel on a screen at least this many columns wide...
constant PANEL-FROM is export = 140;

#| ...and the panel is this many columns.
constant PANEL-WIDTH is export = 26;

# --- the welcome: when each part of the story begins, in milliseconds ---------------
#
# Unhurried, as 123's is: each part has time to be seen before the next begins.

#| How long a rocket takes to leave the screen.
constant ROCKET-RISE is export = 1800;

#| The last of them is away: rocket 1 lights at 1700.
constant ROCKETS-AWAY is export = 1700 + ROCKET-RISE;

#| How long a rocket takes to come down onto its pad.
constant ROCKET-LAND is export = 1600;

#| The first comes back, once the sky has been empty a moment.
constant ROCKETS-BACK is export = ROCKETS-AWAY + 300;

#| The last is down on its pad.
constant ROCKETS-LANDED is export = ROCKETS-BACK + 800 + ROCKET-LAND;

#| When the count beside the rockets says do.
constant COUNT-SAYS-DO is export = 1700 + 900;

#| The rockets are down again, and the brand begins to grow in the middle...
constant WELCOME-HERO is export = 7000;

#| ...its name is said...
constant WELCOME-WORDS is export = WELCOME-HERO + 500;

#| ...it is grown...
constant WELCOME-GROWN is export = WELCOME-HERO + 600;

#| ...its strapline is said...
constant WELCOME-PROMISE is export = WELCOME-HERO + 850;

#| ...and the person is welcomed by name.
constant WELCOME-NAMED is export = WELCOME-HERO + 1200;

#| The heartbeat of the grown mark: one slow cycle of light.
constant WELCOME-BEAT is export = 2200;

#| Two beats, then the brand goes small again.
constant WELCOME-SHRINK is export = WELCOME-GROWN + 2 * WELCOME-BEAT;

#| From here Mission Control is drawn, and the mark goes to its place on it.
constant WELCOME-ARRIVE is export = WELCOME-SHRINK + 400;

#| The welcome is over.
constant WELCOME-END is export = WELCOME-ARRIVE + 700;

#| With motion turned down: the brand alone, this long.
constant WELCOME-STILL-END is export = 2500;

#| One slow pulse of an agent's light, at a rocket's window.
constant CREW-PULSE is export = 2600;

# --- the welcome: its proportions ---------------------------------------------------

#| The agents in the window: the same six in every rocket.
constant ROCKET-CREW is export = 6;

#| Where the sea meets the sky, as a part of the screen's height.
constant WELCOME-HORIZON is export = 0.56e0;

#| How long a plume grows, as a part of the screen's height.
constant PLUME-TRAIL is export = 0.25e0;

#| The grown mark is at most this many cells high: heroic, not
#| overbearing.  123's welcome holds its lens to the same.
constant MARK-TALLEST is export = 9;

#| Under this many cells high the square breaks up, so the mark is drawn as it is held.
constant MARK-LEAST is export = 5;
