# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Doctor;

# What 321 says under the key 'doctor.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== doctor ====================

    # A word after `321 doctor` that is none of its own.
    'doctor.doctor-does-not-take' =>
        'it takes --verbose, --json and --brief, not \'{word}\'',

    # The row over the adapters: how many are on this machine, and what the
    # two kinds of adapter are.
    'doctor.adapters-here-of-all' =>
        '{here} of {all} here; a harness runs a model, the rest run without one',

    # An adapter that is not on this machine, and why.
    'doctor.the-adapter-is-not-here' =>
        'not here: {why}',

    # An adapter that comes with 321, in place of a version.
    'doctor.the-adapter-is-built-in' =>
        'built in',

    # What an adapter enforces, as a count of the features there are.
    'doctor.enforces-this-many-features' =>
        'enforces {enforced} of {features} features',

    # The same for a harness's controls; it follows the features on one line.
    'doctor.and-this-many-controls' =>
        ', {enforced} of {controls} controls',

    # The row over the tools: how a tool comes to be used at all.
    'doctor.tools-are-bound-by-explicit-path' =>
        'bound by explicit path, never found by guessing',

    # A tool that is bound, where there is no path worth showing.
    'doctor.the-tool-is-bound' =>
        'bound',

    # The deploy engine with no binary named for it.
    'doctor.the-tool-is-not-bound' =>
        'not bound',

    # What to do about the deploy engine not being bound.
    'doctor.set-dp-bin-to-the-engine' =>
        'set DP_BIN to the engine\'s explicit entry point',

    # The deploy engine may really carry a deploy out, and on which targets.
    'doctor.execute-is-enabled-on' =>
        'execute enabled on {targets} (DP_EXECUTE)',

    # The deploy engine is bound and may only plan.
    'doctor.execute-is-not-enabled' =>
        'execute not enabled here (DP_EXECUTE unset)',

    # iz4 is not installed where 321 can find it.
    'doctor.iz4-is-not-on-path' =>
        'not on PATH',

    # iz4 answered for itself: it can be driven, so an IZ4 is applied.
    'doctor.iz4-is-drivable' =>
        '{tool}, drivable: applied to model-driven runs in a workspace that keeps an IZ4',

    # iz4 is here and could not be driven, with its own reason.
    'doctor.iz4-cannot-be-driven' =>
        'cannot be driven: {why}; an IZ4 here is reported, not applied',

    # There is no iz4: an IZ4 is only ever reported.
    'doctor.an-iz4-is-reported-not-applied' =>
        'an IZ4 in a workspace is reported on the receipt, not applied',

    # The trust file, and how many agents it names.
    'doctor.the-trust-file-and-its-agents' => %(
        one   => '{path}, {n} agent configured',
        other => '{path}, {n} agents configured',
    ),

    # No trust file where one is looked for, and what can still run.
    'doctor.no-trust-file-at' =>
        'no file at {path}; only --package-dir packages can run',

    # The next step when the trust file could not be read.
    'doctor.mend-the-trust-file' =>
        'mend the trust file, then look again',

    # The next step when there are agents to ask.
    'doctor.see-who-you-can-ask' =>
        'see who you can ask',

    # The next step when the trust file names nobody.
    'doctor.configure-an-agent' =>
        'configure an agent',

    # The step after that, for whoever wants every feature and control.
    'doctor.what-each-adapter-enforces' =>
        'what each adapter enforces, feature by feature',

    # Said last, only when a harness, a drivable iz4 and an agent are all here.
    'doctor.all-here-to-run-and-to-ask' => %(
        one   => 'All here: {harnesses} to run a model, iz4 to hold it to an IZ4, and {n} agent to ask.',
        other => 'All here: {harnesses} to run a model, iz4 to hold it to an IZ4, and {n} agents to ask.',
    ),
;

#| The English catalogue of the part 'doctor': each key, and its words.
sub doctor-in-english(--> Hash) is export { %in-english }
