# Copyright Nige Ltd. Author: Nigel Hamilton.
# What a receipt's view says, in its own words: the value of each row a
# person reads in `321 receipt show` and on Mission Control's evidence
# pane.  The sentences live here, apart from the logic that chooses them,
# so they can be read and rewritten as writing:
# lib/Do321/Run/Evidence.rakumod decides which one is said, and when.  A
# sentence with something in it is a sub named for the moment it is said;
# a sentence that never changes is a constant.  The section titles and the
# row labels stay beside the logic: they are the keys of the view's layout,
# and a screen reads some of them.
unit module Do321::Run::Evidence::Words;

# ------------------------------------------------------------ ASKED, and a run with no receipt

#| The request, or the time a run took, is not in any record kept.
constant NOT-RECORDED is export = 'not recorded';

#| The run is still going, or ended without leaving a receipt to show.
constant NO-RECEIPT-YET-THE-RUN-HAS-NOT-ENDED is export = 'no receipt yet: the run has not ended';

# ------------------------------------------------------------ RAN

#| After the model's name, the effort it was asked for.
sub and-the-effort-asked-of-it($effort --> Str) is export { ", $effort effort" }

#| After the reason a harness was chosen, how many others were passed over.
sub and-so-many-passed-over($harnesses --> Str) is export { "; $harnesses passed over" }

#| The earlier runs the plan rested on, and what makes them comparable.
sub the-plan-rested-on-these-runs($comparable, $judged, $accepted, $basis --> Str) is export {
    "$comparable comparable runs, $judged judged, $accepted accepted: $basis";
}

# ------------------------------------------------------------ CHANGED

#| The files that changed in the workspace while the run was on: how many,
#| the first few by name, and how many more there are.
sub files-changed-while-it-ran($files, Str $the-first-few, Str $and-more --> Str) is export {
    "$files in its workspace while it ran: " ~ $the-first-few ~ $and-more;
}

#| After the first few files, how many more changed.
sub and-so-many-more-files($files --> Str) is export { ", and $files more" }

#| Nothing changed in the workspace while the run was on.
constant NONE-CHANGED-IN-ITS-WORKSPACE is export = 'none in its workspace';

# ------------------------------------------------------------ CHECKED

#| No controller, bound check or condition says anything of this work.
constant NOTHING-CHECKED-THIS-WORK is export = 'nothing checked this work as it ran';

#| After a bound check's result, the condition the package tied it to.
sub it-decides-the-condition($condition --> Str) is export { " (decides condition $condition)" }

#| A condition the package did not keep the words of, by its number.
sub the-condition-numbered($number --> Str) is export { "condition $number" }

#| A condition and the agent's own answer to it.
sub the-agent-says-of-the-condition($met, $condition --> Str) is export {
    "{$met ?? 'met' !! 'not met'}, the agent says: $condition";
}

#| After the agent's answer, where every check bound to the condition passed.
constant AND-ITS-CHECK-PASSED is export = '; its check passed';

#| After the agent's answer, where a check bound to the condition did not pass.
constant AND-ITS-CHECK-DID-NOT-PASS is export = '; its check did not pass';

# ------------------------------------------------------------ NOT ESTABLISHED

#| No person, agent or check has said what came of the run.
constant NOBODY-HAS-SAID-WHETHER-IT-DID-IT is export = 'whether it did what was asked: nobody has said';

#| Nothing on the receipt is the result of a test.
constant NO-TEST-RESULT-IS-RECORDED is export = 'no test result is recorded in the receipt';

#| The conditions have answers, and no check of 321's decided any of them.
constant THE-AGENTS-ANSWERS-UNCHECKED is export = "the agent's answers, which 321 did not check";

# ------------------------------------------------------------ AUTHORITY

#| The run was granted no capability.
constant NOTHING-WAS-GRANTED is export = 'nothing';

#| One limit the run was held to, and what held it there.
sub held-to-it-by($guarantee, $holder --> Str) is export { "$guarantee by $holder" }

# ------------------------------------------------------------ TIME AND COST

#| The cost, where the harness gave a figure for it.
sub cost-as-the-harness-reported-it($usd --> Str) is export {
    sprintf('$%.2f, as the harness reported it', $usd);
}

#| The cost of a run that called no model.
constant NO-COST-FOR-NO-MODEL-WAS-CALLED is export = 'none: no model was called';

#| The cost of a run whose harness gave no figure.
constant COST-NOT-REPORTED-AND-NONE-GUESSED is export = 'not reported: the harness gave no figure, and none is guessed';

#| After the tokens used, how many turns they were used over.
sub over-so-many-turns($turns --> Str) is export { " over $turns turns" }

# ------------------------------------------------------------ LESSONS

#| The lessons the run was told, as advice: how many, and which.
sub lessons-given-as-advice($lessons, Str $their-ids --> Str) is export { "$lessons as advice: " ~ $their-ids }

# ------------------------------------------------------------ SAID SINCE

#| What a person said was behind the outcome.
sub the-cause-that-was-said($cause --> Str) is export { "the $cause" }

#| After a cause that is not the agent's doing.
constant IT-TEACHES-THE-AGENT-NOTHING is export = ': not the agent\'s, so it teaches the agent nothing';

#| The outcome said of the run, who said it, and what kind of judge they are.
sub the-outcome-and-who-said-it($outcome, $by, $judge-kind --> Str) is export {
    "$outcome, said by {$by || 'someone unnamed'} ($judge-kind)";
}

#| The last row under what was said since: where it is kept.
constant KEPT-BESIDE-THE-RECEIPT is export = 'kept beside the receipt; the receipt is unchanged';

# ------------------------------------------------------------ SIGNATURE

#| The receipt's signature verifies under this machine's own key.
sub it-holds-under-this-key($key-id --> Str) is export { "holds under this 321's key $key-id" }

#| The receipt was signed by a key this machine does not hold: how to check it.
sub signed-by-a-key-not-held-here($key-id --> Str) is export {
    "by key $key-id, not this 321's: 321 receipt verify FILE --key B64";
}

#| The signature is this machine's key's and does not verify: why.
sub the-signature-does-not-hold($why --> Str) is export { "does not hold: $why" }

#| The receipt carries no signature: how later runs get one.
constant NO-KEY-SIGNED-IT is export = 'no key signed it: 321 key new makes one for later runs';

#| The last row of the view: what a signature does and does not say.
constant WHAT-A-SIGNATURE-SAYS is export =
    'a signature says who recorded these claims and that they are unchanged, not that they are true';
