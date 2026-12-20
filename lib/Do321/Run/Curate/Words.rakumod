# Copyright Nige Ltd. Author: Nigel Hamilton.
# What curation says, in its own words: what is wrong with an agent's
# curation document, why a kind of work or a profile a person named is not
# one the agent has, and each reason for the profile it chose.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing: lib/Do321/Run/Curate.rakumod decides
# which one is said, and when.  A sentence with something in it is a sub
# named for the moment it is said; a sentence that never changes is a
# constant.  What a person set by hand ('profile deep', 'model NAME')
# stays beside the logic: a screen reads those by their first word.
unit module Do321::Run::Curate::Words;

# ------------------------------------------------------------ a curation document that is not sound

#| The document does not carry the curation schema.
sub the-curation-schema-must-be(Str $schema --> Str) is export { "schema must be $schema" }

#| The document has no profiles at all.
constant PROFILES-MUST-NAME-A-PROFILE is export = 'profiles must name at least one profile';

#| A profile is something other than an object.
sub a-profile-must-be-an-object($name --> Str) is export { "profiles.$name must be an object" }

#| A profile's tier is not a size class 321 knows: the ones it does.
sub a-profiles-tier-must-be-one-of($name, Str $tiers --> Str) is export {
    "profiles.$name.tier must be one of $tiers";
}

#| A profile's effort is not one 321 knows: the ones it does.
sub a-profiles-effort-must-be-one-of($name, Str $efforts --> Str) is export {
    "profiles.$name.effort must be one of $efforts";
}

#| A profile names a vendor's model, which would tie the agent to it.
sub a-profile-names-a-model($name --> Str) is export {
    "profiles.$name names a model: a profile asks for a class, never a vendor's model";
}

#| The document does not say which profile is cheapest and which dearest.
constant ORDER-MUST-LIST-THE-PROFILES is export = 'order must list the profiles, least first';

#| The order names a profile the document does not have.
sub the-order-names-no-such-profile($profile --> Str) is export { "order: no profile is called '$profile'" }

#| The default names a profile the document does not have.
sub the-default-names-no-such-profile($profile --> Str) is export { "default: no profile is called '$profile'" }

#| A kind of work is something other than an object.
sub a-task-must-be-an-object($i --> Str) is export { "tasks[$i] must be an object" }

#| A kind of work has no name, or one that is not short and lower-case.
sub a-tasks-type-must-be-a-short-name($i --> Str) is export { "tasks[$i].type must be a short lower-case name" }

#| A kind of work asks for a profile the document does not have.
sub a-task-names-no-such-profile($i, $profile --> Str) is export {
    "tasks[$i].profile: no profile is called '$profile'";
}

#| A kind of work lists no words to know it by.
sub a-task-must-list-its-words($i --> Str) is export {
    "tasks[$i].words must list the words that mark this kind of work";
}

#| The number of times a run may climb is not a whole number from 0 to 3.
constant MAX-ESCALATIONS-MUST-BE-UP-TO-THREE is export = 'maxEscalations must be 0, 1, 2 or 3';

#| A reason to climb is not one of the two a run can have.
sub not-a-reason-to-escalate($reason --> Str) is export {
    "escalateOn: '$reason' is not harness_failure or unmet_conditions";
}

#| The document tries to carry a grant or a limit, which curation never does.
sub it-has-no-place-in-curation($key --> Str) is export {
    "$key has no place in curation: it grants nothing and moves no limit";
}

#| The text an agent's package ships as its curation cannot be used: why.
sub the-curation-cannot-be-used($why --> Str) is export { "curation: $why" }

#| The text an agent's package ships as its curation is JSON, and not an object.
constant THE-CURATION-MUST-BE-A-JSON-OBJECT is export = 'curation: must be a JSON object';

# ------------------------------------------------------------ what a person named, and the agent has not

#| A person stated a kind of work the agent does not tell apart: the kinds it does.
sub no-such-kind-of-work-for-this-agent(Str $stated, Str $kinds --> Str) is export {
    "no kind of work is called '$stated' for this agent (it tells apart: $kinds)";
}

#| A person named a profile the agent does not have: the ones it does.
sub no-such-profile-for-this-agent(Str $profile, Str $profiles --> Str) is export {
    "no profile is called '$profile' for this agent (it has: $profiles)";
}

#| A person named an effort 321 does not know: the ones it does.
sub the-effort-must-be-one-of(Str $efforts --> Str) is export { "--effort must be one of $efforts" }

# ------------------------------------------------------------ where the choice starts

#| A person said what kind of work this is.
sub you-said-what-work-this-is($type, $usual --> Str) is export {
    "you said this is $type work: {$usual} is what the agent uses for it";
}

#| The kind of work was read from a word of the request.
sub the-request-reads-as-such-work($type, $word, $usual --> Str) is export {
    "the request reads as $type work (it says '$word'): {$usual} is what the agent uses for it";
}

#| No word of the request marks a kind of work the agent tells apart.
sub the-request-names-no-kind-of-work($usual --> Str) is export {
    "the request names no kind of work the agent tells apart: its usual, {$usual}, is used";
}

# ------------------------------------------------------------ what moved the choice

#| A person named the profile, so nothing else chose it.
sub you-asked-for-the-profile(Str $profile --> Str) is export { "you asked for $profile" }

#| The words a count of comparable runs on a profile is known by.  The
#| three sentences below that give such a count say them, and the choice
#| looks for them so the count is given once.
sub comparable-runs-on-it-were($profile --> Str) is export { "comparable runs on $profile were" }

#| Most comparable runs on the profile in hand were not accepted: one step up.
sub most-were-not-accepted-so-step-up($not-accepted, $judged, $chosen, $up --> Str) is export {
    "$not-accepted of $judged {comparable-runs-on-it-were($chosen)} "
        ~ "not accepted: $up is used";
}

#| Four in five comparable runs on the cheaper profile were accepted: one step down.
sub the-cheaper-one-was-accepted-so-step-down($accepted, $judged, $down --> Str) is export {
    "$accepted of $judged {comparable-runs-on-it-were($down)} accepted: "
        ~ "the cheaper configuration is used";
}

#| Comparable runs on the profile in hand cost more than the job may spend: one step down.
sub it-costs-more-than-the-limit($chosen, $median-usd, $max-usd, $down --> Str) is export {
    sprintf('comparable runs on %s cost about $%.2f and the limit is $%.2f: %s is used',
        $chosen, $median-usd, $max-usd, $down);
}

# ------------------------------------------------------------ what the choice rests on

#| Enough comparable runs on the chosen profile had a word said of them.
sub so-many-comparable-runs-were-accepted($accepted, $judged, $chosen --> Str) is export {
    "$accepted of $judged {comparable-runs-on-it-were($chosen)} accepted";
}

#| No earlier run on the chosen profile is comparable.
sub no-comparable-run-yet($chosen --> Str) is export { "no comparable run on $chosen yet" }

#| There are comparable runs on the chosen profile, with too little said of them.
sub too-few-comparable-runs-to-weigh($comparable, $judged, $chosen --> Str) is export {
    my $runs = "$comparable comparable run{$comparable == 1 ?? '' !! 's'}";
    "$runs on $chosen, $judged with a word said of {$judged == 1 ?? 'it' !! 'them'}: too few to weigh";
}

# ------------------------------------------------------------ what makes an earlier run comparable

#| No kind of work was read from the request.
constant NO-EARLIER-RUN-IS-COMPARABLE is export = 'no kind of work was read, so no earlier run is comparable';

#| The basis of the evidence: the same agent doing the same kind of work.
sub the-same-agent-on-such-work($type --> Str) is export { 'the same agent on ' ~ $type ~ ' work' }

#| Added to that basis when the run has a place: the place's own name.
sub in-the-same-place($place --> Str) is export { " in $place" }
