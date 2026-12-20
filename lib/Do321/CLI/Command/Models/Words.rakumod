# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 models`, `321 choose` and the `321 harness` notes, advice and
# versions say, in their own words.  The sentences live here, apart from the
# logic that chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Command/Models.rakumod finds out what is so and decides
# which one is said, and when.  A sentence with something in it is a sub
# named for the moment it is said; a sentence that never changes is a
# constant.
unit module Do321::CLI::Command::Models::Words;

use Do321::Screen::Look;

# --------------------------------------------------------------- 321 models

#| Under the title of `321 models`.
constant WHAT-A-HARNESS-CAN-BE-ASKED-FOR is export = 'what a harness here can be asked for';

#| Beside a harness that is known and not installed, with its own reason.
sub not-here-because($reason --> Str) is export { "   not here: $reason" }

#| A model's list price, as its row says it.
sub list-price-per-million($in, $out --> Str) is export {
    sprintf('$%.2f in, $%.2f out per million tokens', $in, $out);
}

#| A model row where the catalogue holds no price.
constant PRICE-NOT-RECORDED is export = 'price not recorded';

#| What a harness reports after a run: its cost, or only its tokens.
constant REPORTS-WHAT-A-RUN-COST    is export = 'what a run cost';
constant REPORTS-TOKENS-AND-NO-COST is export = 'tokens, and no cost: a run there is priced as unknown';

#| Said in place of the list when no adapter here names a provider.
constant NO-HARNESS-RUNS-A-MODEL is export = 'no harness that runs a model is known to this 321';

#| The row that keeps a list price from being read as a bill.
constant PRICES-ARE-LIST-RATES is export
    = 'list rates, for estimates only. What a run cost is on its receipt, as its harness reported it.';

#| The step after reading the models: ask what one agent would run on.
constant SEE-WHAT-AN-AGENT-WOULD-RUN-ON is export = 'see what an agent would run a request on';

#| A word after `321 models` that it does not know.
sub there-is-no-models-word($word --> Str) is export { "there is no 'models $word'" }

# --------------------------------------------------------------- 321 harness notes

#| Under the title: how many notes this release carries.
sub notes-in-this-release(Int $notes, Str $version --> Str) is export {
    many-of($notes, 'note') ~ " in 321 $version";
}

#| A harness named that is not one of these.
sub there-is-no-such-harness($name, @known --> Str) is export {
    "there is no harness '$name' ({@known.join(', ')})";
}

#| One harness's row in the list of them all: how many notes, and how
#| many of each kind ('2 flag', '1 limit').
sub notes-by-kind(Int $notes, @kinds-counted --> Str) is export {
    many-of($notes, 'note') ~ ': ' ~ @kinds-counted.join(', ');
}

#| That row, for a harness nothing is noted about.
constant NO-NOTES-YET is export = 'none yet';

#| Where every note comes from, so nobody wonders whether their work was read.
constant WHERE-THE-NOTES-COME-FROM is export
    = 'harness documentation, the real harness asked made-up questions, and the benchmark. '
    ~ 'Never from a run of anyone\'s work.';

#| The step after the list of every harness.
constant READ-ONE-HARNESS-NOTES is export = 'read one harness\'s notes';

#| One harness asked for, and this release notes nothing about it.
sub nothing-is-noted-about(Str $harness --> Str) is export {
    "nothing is noted about $harness in this release";
}

#| Under a note: where it came from, and what 321 does because of it.
sub noted-from(Str $source --> Str) is export { 'from ' ~ $source }
sub so-it-acted($acted --> Str)     is export { 'so ' ~ $acted }

#| The step after one harness's notes, or after none.
constant SEE-WHAT-IT-CAN-ENFORCE is export = 'see what it can enforce';

# --------------------------------------------------------------- 321 harness recommend

#| No agent was named.
constant NAME-AN-AGENT-TO-RECOMMEND-FOR is export = 'name an agent: 321 harness recommend b1ll';

#| Under the title: this is advice, and whose evidence it rests on.
constant ADVICE-FROM-YOUR-OWN-RUNS is export = 'advice from your own judged runs; nothing is chosen for you';

#| The grants or the policy rule out every harness here; the refusals follow.
sub no-harness-may-have-this-work(--> Str) is export {
    "{glyph('no')} no harness here may have this work";
}

#| The step after that refusal.
constant SEE-WHAT-EACH-HARNESS-CAN-HOLD is export = 'see what each harness can hold';

#| The label of the row that names the harness advised.
constant RUN-IT-ON is export = 'run it on:';

#| What this agent's runs on one harness came to: how many were judged, and how.
sub how-its-runs-were-judged(%e) is export {
    return 'no runs of this agent' if %e<judged> == 0 && %e<runs> == 0;
    return many-of(%e<runs>, 'run') ~ ', none judged' if %e<judged> == 0;
    "%e<accepted> of %e<judged> judged accepted"
        ~ (%e<corrected> ?? ", %e<corrected> corrected" !! '')
        ~ (%e<rejected> ?? ", %e<rejected> rejected" !! '')
        ~ (%e<runs> > %e<judged> ?? "; {%e<runs> - %e<judged>} not judged" !! '');
}

#| Beside that: what a run there has cost, where its runs reported one.
sub about-so-much-a-run($usd --> Str) is export { 'about ' ~ usd-words($usd) ~ ' a run' }

#| It has runs, and none of them said what it cost.
constant COST-NOT-REPORTED is export = 'cost not reported';

#| The step that takes the advice.
constant RUN-IT-THERE is export = 'run it there';

#| And the one after it, which is what makes the next advice better.
constant THEN-SAY-WHAT-CAME-OF-A-RUN is export
    = 'then:  say what came of a run, so the next advice has more to go on: '
    ~ '321 outcome <run> accepted|rejected|corrected';

# --------------------------------------------------------------- 321 choose

#| The agent or the request is missing.
constant NAME-AN-AGENT-AND-SAY-THE-REQUEST is export
    = 'name an agent and say the request: 321 choose b1ll fix the failing test';

#| No harness and model here fit what was asked; the refusals follow.
sub nothing-here-can-run-this(--> Str) is export {
    "{glyph('no')} nothing here can run this as asked";
}

#| The step after that refusal.
constant SEE-WHAT-EACH-HARNESS-CAN-BE-ASKED-FOR is export = 'see what each harness here can be asked for';

#| Under the title of a choice: it is a plan, and nothing has happened.
constant NOTHING-WAS-RUN is export = 'nothing was run';

#| The labels of the rows that say where the run would go, and what the
#| person set by hand.
constant WOULD-RUN-ON is export = 'would run on:';
constant SET-BY-YOU   is export = 'set by you:';

#| What earlier runs on this plan cost, where any reported a cost.
sub what-earlier-runs-cost($usd, Str $duration, $runs --> Str) is export {
    sprintf('about %s and %s a run, over %s that reported a cost',
        usd-words($usd),
        $duration,
        many-of($runs, 'comparable run'));
}

#| The plan stays where it was put: there is no ladder, or no step allowed.
constant IT-DOES-NOT-CLIMB is export = 'it does not climb: the choice was made by hand';

#| What a run on this plan does when the work proves harder: where it
#| climbs to, what makes it, and how far it may go.
sub it-climbs-one-step($profile, $steps-at-most, Bool :$on-an-unmet-condition --> Str) is export {
    my $when = $on-an-unmet-condition
        ?? 'the harness fails or a done condition is unmet'
        !! 'the harness fails';
    my $how-far = $steps-at-most == 1 ?? 'then it stops' !! "$steps-at-most steps at most";
    "one step up to $profile, when $when; $how-far, and never past the budget";
}

#| The step that runs what was chosen.
constant RUN-IT is export = 'run it';

#| Said after it when the person set nothing: they can.
constant THEN-SET-IT-YOURSELF is export
    = 'then:  set it yourself with --profile, --model or --effort before the agent name';

# --------------------------------------------------------------- 321 harness check

#| A harness named that this machine's adapters do not know.
sub there-is-no-harness-here($name --> Str) is export { "there is no harness '$name' here" }

#| Under the title of the check.
constant HARNESSES-AGAINST-WHAT-IS-ASKED is export = 'the harnesses here against what 321 asks of them';

#| How many of the flags 321 passes a harness still names in its help.
sub flags-in-its-help(Int $documented, Int $passed --> Str) is export {
    "$documented of $passed flags 321 passes are in its help";
}

#| Its help gave nothing to read.
constant ITS-HELP-COULD-NOT-BE-READ is export = 'its help could not be read';

#| Flags its help has stopped naming since the promotion: worth a look,
#| not a failure.
sub not-in-its-help(@flags --> Str) is export {
    "not in its help: {@flags.join(', ')} (a run may still take it; try one before promoting)";
}

#| The version promoted for a harness, whether 321 holds it, and the one before.
sub the-version-promoted(Str $promoted, Str $previous, Bool :$held, Bool :$is-installed --> Str) is export {
    my $which = $held         ?? ', and 321 runs that one'
             !! $is-installed ?? ''
             !!                  ', which is not what is installed now';
    my $before = $previous ne '' ?? "; before it $previous" !! '';
    $promoted ~ $which ~ $before;
}

#| Nothing has been promoted for this harness.
constant NONE-PROMOTED-YET is export = 'none yet';

#| The versions of a harness kept side by side on this machine.
sub kept-on-disk(@versions --> Str) is export { "kept on disk: {@versions.join(', ')}" }

#| The step after the check: promote what fits, or look at the models.
constant PROMOTE-IT-AFTER-AN-ACCEPTED-RUN is export = 'after a run on it that you accepted, promote it';
constant SEE-WHAT-EACH-CAN-BE-ASKED-FOR   is export = 'see what each can be asked for';

# --------------------------------------------------------------- 321 harness pin and rollback

#| pin or rollback, and no harness named.
sub name-the-harness-to(Str $pin-or-rollback --> Str) is export {
    'name the harness: 321 harness ' ~ $pin-or-rollback ~ ' claude_code';
}

#| The harness is not installed, so nothing can be promoted.
sub not-here-so-no-version-to-promote($harness --> Str) is export {
    "$harness is not here, so there is no version to promote";
}

#| A version asked for that is neither installed nor kept beside it.
sub that-version-is-not-on-this-machine($harness, $version, $installed, @kept --> Str) is export {
    "$harness $version is not on this machine; installed is $installed"
        ~ (@kept ?? ", kept: {@kept.join(', ')}" !! '');
}

#| The version that now stands promoted.
sub promoted-now($version, Bool :$rolled-back --> Str) is export {
    $version ~ ($rolled-back ?? ', the one promoted before' !! '');
}

#| What a run goes to from now on: the binary 321 holds, or, for a harness
#| that keeps one version at a time, whatever is installed.
sub runs-the-version-held($binary --> Str) is export {
    "that version, from $binary, whatever the command on PATH moves to";
}

sub runs-whatever-is-installed($version --> Str) is export {
    "whatever version is installed: this harness keeps one version at a time, "
        ~ "so 321 records $version and cannot hold it. To have it, install that version";
}

#| The step after a promotion: the way back, or the check.
constant GO-BACK-IF-THIS-ONE-DISAPPOINTS is export = 'go back to the one before, if this one disappoints';
constant SEE-IT-AGAINST-WHAT-IS-ASKED    is export = 'see it against what 321 asks of it';
