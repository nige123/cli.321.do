# Copyright Nige Ltd. Author: Nigel Hamilton.
# What an execution plan says, in its own words: why a harness cannot run
# what was asked, what had to give when a model or an effort stood in for
# the one asked for, and the configuration in a few words.  The sentences
# live here, apart from the logic that chooses them, so they can be read
# and rewritten as writing: lib/Do321/Run/Plan.rakumod decides which is
# said, and when.  A sentence with something in it is a sub named for the
# moment it is said; a sentence that never changes is a constant.
#
# They are written on the plan a receipt carries: its reasons, the
# harnesses it passed over, and each step it climbed.
unit module Do321::Run::Plan::Words;

# ------------------------------------------------------------ why a harness cannot run it

#| A model was named, and this harness runs none.
sub it-runs-no-model(Str $named --> Str) is export { "it runs no model, and '$named' was asked for" }

#| A model was named that this harness has no provider for.
sub it-cannot-reach-the-model(Str $named, @providers --> Str) is export {
    "it cannot reach '$named' (it reaches {@providers.join(', ')})";
}

#| The harness takes no model for a single run: it uses its own.
constant IT-TAKES-NO-MODEL-FOR-ONE-RUN is export = 'it cannot be given a model for one run';

#| A size class was asked for, and no model of any class is known for this harness.
constant NO-MODEL-IS-KNOWN-FOR-IT is export = "no model is known for it";

# ------------------------------------------------------------ what had to give

#| No model of the class asked for is known for this harness: which one stands in.
sub another-model-stands-in(Str $tier, Str $harness, $model, $its-tier --> Str) is export {
    "no $tier model is known for $harness; $model ($its-tier) stands in";
}

#| The effort asked for is not offered: the nearest below it is used.
sub a-lower-effort-is-used(Str $asked, $given --> Str) is export {
    "effort $asked is not offered there; $given is used";
}

#| The harness takes no effort at all.
constant EFFORT-CANNOT-BE-SET-THERE is export = "effort cannot be set there; its own is used";

# ------------------------------------------------------------ a procedure's plan

#| The one reason on the plan of a run no model drives.
constant A-PROCEDURE-USES-NO-MODEL is export = 'a procedure of the package matched the request: no model is used';

# ------------------------------------------------------------ the configuration, for a person

#| The effort, said after the model.
sub at-this-effort($effort --> Str) is export { $effort ~ ' effort' }

#| The configuration of a plan that names neither a model nor an effort.
constant THE-HARNESS-OWN-MODEL is export = 'its own model';

#| A step climbed: the configuration before it, and after.
sub from-one-to-the-next(Str $from, Str $to --> Str) is export { "$from to $to" }
