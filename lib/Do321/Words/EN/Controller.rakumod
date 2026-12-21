# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Controller;

# What 321 says under the key 'controller.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== controller.command ====================

    # The controller's name with nothing after it.
    'controller.command.say-what-to-do-with-it' =>
        'say what to do',

    # A word after the controller's name that is not install, status or remove.
    'controller.command.no-such-controller-word' =>
        'there is no \'{name} {word}\'',

    # The name is no controller 321 knows.
    'controller.command.no-controller-is-called' =>
        '321: no controller "{name}"',

    # `--harness` named one 321 does not know.
    'controller.command.no-harness-is-called' =>
        '321 {name}: no harness "{harness}" (321 harness detect lists them)',

    # There is no harness at all to wire a controller into.
    'controller.command.no-harness-to-wire-into' =>
        '321 {name}: this 321 knows no harness it can wire a controller into',

    # Nothing governs this workspace: there is no IZ4 to hold anything to.
    'controller.command.an-iz4-here-would-say-what-it-is-for' =>
        'an IZ4 here would say what the software is for; iz4 init starts one',

    # The controller is not installed, or could not be driven.
    'controller.command.make-it-drivable-then-install-again' =>
        '{name} cannot be driven here; make it so, then install again',

    # A harness still carries wiring an earlier version of the controller wrote.
    'controller.command.adopt-the-earlier-wiring' =>
        'adopt the wiring an earlier {name} wrote, so 321 drives it',

    # Some calls from a harness never reached the controller.
    'controller.command.some-checks-could-not-reach' =>
        'some checks could not reach {name}; doctor says whether it can be driven here',

    # A harness is wired less strongly than it could be.
    'controller.command.wire-it-as-strongly-as-allowed' =>
        'wire it as strongly as the harness allows',

    # After a remove.
    'controller.command.wire-it-again-when-wanted' =>
        'wire it again when wanted',

    # Under a harness whose wiring an earlier version of the controller wrote
    # itself: 321 took it over, and which controls.
    'controller.command.adopted-the-earlier-wiring' =>
        'adopted the wiring an earlier {name} wrote ({controls}): its commands are replaced by 321\'s',

    # Said last, when every harness here is guarded; when it last checked work
    # follows only where the hooks' own records say so.
    'controller.command.all-wired-and-guarded' =>
        'All wired: {name} is guarded in {harnesses}.',

    # The same, where the hooks' own records say when it last checked work.
    'controller.command.all-wired-and-guarded.last-checked' =>
        'All wired: {name} is guarded in {harnesses}, and it last checked work {last-checked}.',

    # ==================== controller ====================

    # ---- who is asked

    # How a controller is spoken of where nobody said which one it is.
    'controller.the-controller-unnamed' =>
        'the controller',

    # ---- a question it has no answer for

    # A controller that checks no single action was asked about one.
    'controller.offers-no-action-check' =>
        '{controller} offers no action check',

    # A controller that checks no change was asked about one.
    'controller.offers-no-change-check' =>
        '{controller} offers no change check',

    # A controller that verifies no finished run was asked to.
    'controller.offers-no-verification' =>
        '{controller} offers no verification',

    # ---- iz4 could not be asked

    # There is no iz4 on PATH, and none was named.
    'controller.iz4-is-not-installed' =>
        'iz4 is not installed',

    # A command could not be started at all: the system's reason, a line of it.
    'controller.the-command-could-not-start' =>
        'could not start: {why}',

    # A command could not be started: the shell found nothing of that name.
    'controller.the-command-was-not-found' =>
        'could not start: not found',

    # A command ran past the time it was given.
    'controller.the-command-timed-out' =>
        'timed out after {seconds}s',

    # A command was ended by a signal.
    'controller.the-command-was-killed' =>
        'was killed by signal {signal}',

    # `iz4 discover` did not run to its own end: how it did not.
    'controller.iz4-discover-did-not-run' =>
        'iz4 discover {how}',

    # `iz4 discover` ran and did not answer with its document: this iz4 is too old.
    'controller.this-iz4-offers-no-machine-interface' =>
        'this iz4 offers no machine interface (iz4 discover: {it-said}); iz4 0.15.0 or later has it',

    # `iz4 context` did not run to its own end: how it did not.
    'controller.iz4-context-did-not-run' =>
        'iz4 context {how}',

    # `iz4 context` ran, gave no text, and said nothing of why.
    'controller.iz4-context-exited-with' =>
        'iz4 context exited {code}',

    # ---- a check that gave no verdict

    # iz4 itself said the check could not run (exit 1): its first line of why.
    'controller.the-check-could-not-run' =>
        '{command} could not run (exit 1): {it-said}',

    # In that line's place of a reason, where iz4 gave none.
    'controller.no-reason-was-given' =>
        'no reason given',

    # What came back is no iz4-check document: the exit code, and what iz4 said instead.
    'controller.the-check-gave-no-result' =>
        '{command} (exit {code}): {it-said}',

    # In that line's place of what iz4 said, where it said nothing.
    'controller.no-result-document-came' =>
        'no result document',

    # The document says one thing and the exit code another, so neither is believed.
    'controller.the-result-and-exit-do-not-agree' =>
        '{command} answered "{result}" with exit {code}, which do not agree; treated as not run',

    # The document's result is a word outside the four a controller may answer with.
    'controller.iz4-answered-an-unknown-result' =>
        'iz4 answered an unknown result "{result}"',

    # ---- what iz4 said, on a receipt

    # A line of the agent's own report of what may be broken, as the
    # receipt's uncertain list carries it.
    'controller.iz4-was-told' =>
        'IZ4 {line}',

    # iz4's reason, named as iz4's: on the uncertain list after a warning or
    # a block, and as the first line of what a person is asked to agree to.
    'controller.iz4-gives-as-its-reason' =>
        'IZ4: {reason}',

    # An invariant as a person is shown it, from a document that still gives a number.
    'controller.an-invariant-by-its-number' =>
        'Invariant {number}',

    # ---- what a person is asked to agree to

    # Under a proposed change to what is promised: the command that agrees to it.
    'controller.to-agree-a-person-runs' =>
        '  to agree, a person runs: {command}',

    # Under that: the digest of the proposal, so the yes is to exactly this.
    'controller.the-digest-of-the-proposal' =>
        '  proposal digest: {digest}',

    # ---- iz4's last line

    # iz4's own last line with a notice beside it, never in it: results nobody has seen yet.
    'controller.with-results-nobody-has-seen' =>
        '{line} · {unseen} unseen',

    # ---- a project's settings that cannot be read

    # Installing or removing hooks found a settings file that is not a JSON object.
    'controller.the-settings-are-not-a-json-object' =>
        "\{file\} is not a JSON object; fix it, then install again\n",

    # Removing the older direct wiring found a settings file that does not parse.
    'controller.the-settings-are-not-valid-json' =>
        '{file} is not valid JSON; fix it by hand, nothing was changed',

    # ---- a hook's answer, at the session

    # After the fact nothing can be stopped: what the controller found, shown to the person.
    'controller.what-the-controller-found' =>
        '321: {who}: {reason}',

    # A warning lets the work through: what the controller warns of, shown to the person.
    'controller.the-controller-warns' =>
        '321: {who} warns: {reason}',

    # The controller could not be asked, and this control can only advise:
    # the work goes through, and the person is told nobody checked it.
    'controller.it-was-let-through-unchecked' =>
        '321: {who} did NOT check this: {reason}. The work was let through unchecked.',

    # The controller could not be asked, and this control enforces: the
    # action or the end of the turn is refused.  First what could not be done
    # and why, then what the agent is to do about it, then what a person can.
    'controller.it-was-stopped-unchecked' =>
        "321: \{who\} enforcement could not be performed: \{reason\}\n\{what-to-do\}\nA person can put it"
            ~ " right (restore \{controller\}) or take the wiring out: 321 \{controller\} remove\n",

    # What the agent is to do when the check at the end of a turn did not run.
    'controller.the-turn-may-not-end-unchecked' =>
        'The finished work was not checked, so this turn was not allowed to end as if it had been. Say'
            ~ ' plainly to the person that {who} could not check the work, and why.',

    # What the agent is to do when the guard before a tool call did not run.
    'controller.the-action-was-stopped-unchecked' =>
        'This action was stopped because the check that guards it did not run; that is not a finding'
            ~ ' about the action. Do not work around it: tell the person.',

    # A person's yes is needed and the run is headless: said to the agent
    # after what is proposed.
    'controller.nobody-can-be-asked-from-here' =>
        'Nobody can be asked from here. Stop this part of the work and put the proposal to a person.',

    # ---- what the hooks really did

    # Less than a minute since.
    'controller.only-just-now' =>
        'just now',

    # Minutes, hours or days since, in whole ones.
    'controller.so-long-ago' => %(
        one   => '{n} {unit} ago',
        other => '{n} {unit}s ago',
    ),

    # Added to a status row: calls since the last answer that could not reach the controller.
    'controller.but-checks-could-not-reach' => %(
        one   => ', but {n} check could not reach {controller}',
        other => ', but {n} checks could not reach {controller}',
    ),

    # Added to a status row: when the controller last answered.
    'controller.last-checked-so-long-ago' =>
        ', last checked {ago}',

    # In the row of counts: the calls the controller answered and let go on.
    'controller.so-many-checked' =>
        '{n} checked',

    # In the row of counts: the calls where it kept the work back.
    'controller.so-many-kept-back' =>
        '{n} kept back',

    # In the row of counts: the calls that could not reach it.
    'controller.so-many-unanswered' =>
        '{n} unanswered',

    # The row of counts itself, over the days the records are kept for.
    'controller.counted-in-the-last-days' =>
        '{counts} in the last {days} days',

    # Ends that row: when the newest record was written.
    'controller.the-latest-was' =>
        '; latest {ago}',

    # ---- the older direct wiring

    # The note on each harness's record: what a wired hook can and cannot do.
    'controller.a-hook-is-as-strong-as-its-harness' =>
        'a wired hook is only as strong as the harness: pre-edit and stop can refuse, session-start can'
            ~ ' only inject',
;

#| The English catalogue of the part 'controller': each key, and its words.
sub controller-in-english(--> Hash) is export { %in-english }
