# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Refusal;

#| Why a package is not run.  Each part of a run that can refuse one says
#| so with a Refusal: the reason in a line, the details under it, and an
#| event to tell first where the refusal is itself something that was seen
#| (a pinned skill whose copy here is not the release).
#|
#| A part that has nothing against the package answers with the type
#| itself, which is undefined: `$door.refusal // $grants.settle // ...`
#| reads on to the first part that refuses.

class Refusal is export {
    has Str $.reason is required;
    has @.details;
    has Str $.event = '';       # the kind of event to tell before the denial, where there is one
    has %.seen;                 # what that event says

    #| A refusal for this reason, with these details under it.
    method because(Str $reason, @details = [], Str :$event = '', :%seen --> Refusal) {
        Refusal.new(:$reason, details => [ |@details ], :$event, :%seen);
    }
}
