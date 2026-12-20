# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 doctor` says, in its own words.  The sentences live here, apart
# from the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/CLI/Command/Doctor.rakumod looks at the adapters, the
# tools, iz4 and the trust file, and decides which sentence is said, and
# when.  A sentence with something in it is a sub named for the moment it is
# said; a sentence that never changes is a constant.
unit module Do321::CLI::Command::Doctor::Words;

use Do321::Screen::Look;

# ---- doctor: a word it could not read

#| A word after `321 doctor` that is none of its own.
sub doctor-does-not-take($word --> Str) is export { "it takes --verbose, --json and --brief, not '$word'" }

# ---- the adapters

#| The row over the adapters: how many are on this machine, and what the
#| two kinds of adapter are.
sub adapters-here-of-all($here, $all --> Str) is export {
    "$here of $all here; a harness runs a model, the rest run without one";
}

#| An adapter that is not on this machine, and why.
sub the-adapter-is-not-here($why --> Str) is export { "not here: $why" }

#| An adapter that comes with 321, in place of a version.
constant THE-ADAPTER-IS-BUILT-IN is export = 'built in';

#| What an adapter enforces, as a count of the features there are.
sub enforces-this-many-features($enforced, $features --> Str) is export {
    "enforces $enforced of $features features";
}

#| The same for a harness's controls; it follows the features on one line.
sub and-this-many-controls($enforced, $controls --> Str) is export { ", $enforced of $controls controls" }

# ---- the tools

#| The row over the tools: how a tool comes to be used at all.
constant TOOLS-ARE-BOUND-BY-EXPLICIT-PATH is export = 'bound by explicit path, never found by guessing';

#| A tool that is bound, where there is no path worth showing.
constant THE-TOOL-IS-BOUND is export = 'bound';

#| The deploy engine with no binary named for it.
constant THE-TOOL-IS-NOT-BOUND is export = 'not bound';

#| What to do about the deploy engine not being bound.
constant SET-DP-BIN-TO-THE-ENGINE is export = 'set DP_BIN to the engine\'s explicit entry point';

#| The deploy engine may really carry a deploy out, and on which targets.
sub execute-is-enabled-on(@targets --> Str) is export {
    "execute enabled on {@targets.join(', ')} (DP_EXECUTE)";
}

#| The deploy engine is bound and may only plan.
constant EXECUTE-IS-NOT-ENABLED is export = 'execute not enabled here (DP_EXECUTE unset)';

# ---- iz4

#| iz4 is not installed where 321 can find it.
constant IZ4-IS-NOT-ON-PATH is export = 'not on PATH';

#| iz4 answered for itself: it can be driven, so an IZ4 is applied.
sub iz4-is-drivable($tool --> Str) is export {
    "$tool, drivable: applied to model-driven runs in a workspace that keeps an IZ4";
}

#| iz4 is here and could not be driven, with its own reason.
sub iz4-cannot-be-driven($why --> Str) is export {
    "cannot be driven: $why; an IZ4 here is reported, not applied";
}

#| There is no iz4: an IZ4 is only ever reported.
constant AN-IZ4-IS-REPORTED-NOT-APPLIED is export =
    'an IZ4 in a workspace is reported on the receipt, not applied';

# ---- trust, and what next

#| The trust file, and how many agents it names.
sub the-trust-file-and-its-agents($path, Int $agents --> Str) is export {
    "$path, {many-of($agents, 'agent')} configured";
}

#| No trust file where one is looked for, and what can still run.
sub no-trust-file-at($path --> Str) is export {
    "no file at $path; only --package-dir packages can run";
}

#| The next step when the trust file could not be read.
constant MEND-THE-TRUST-FILE is export = 'mend the trust file, then look again';

#| The next step when there are agents to ask.
constant SEE-WHO-YOU-CAN-ASK is export = 'see who you can ask';

#| The next step when the trust file names nobody.
constant CONFIGURE-AN-AGENT is export = 'configure an agent';

#| The step after that, for whoever wants every feature and control.
constant WHAT-EACH-ADAPTER-ENFORCES is export = 'what each adapter enforces, feature by feature';

#| Said last, only when a harness, a drivable iz4 and an agent are all here.
sub all-here-to-run-and-to-ask(Str $harnesses, Int $agents --> Str) is export {
    my $agents-to-ask = many-of($agents, 'agent');
    all-well('here', "$harnesses to run a model, iz4 to hold it to an IZ4, and $agents-to-ask to ask.");
}
