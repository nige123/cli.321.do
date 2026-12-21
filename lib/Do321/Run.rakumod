# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::Async;
use Do321::Harness::Registry;
use Do321::Trust;
use Do321::Run::Options;
use Do321::Run::Prompt;
use Do321::Run::Cost;
use Do321::Run::Session;
use Do321::Run::Session::Receipt;
use Do321::Run::Session::CompletionChecks;

#| What `use Do321::Run` gives besides the Runner: the names a caller of a
#| run needs, each from the module that owns it.
sub EXPORT {
    %(
        'Options'            => Options,
        'Sink'               => Sink,
        'CoalescingSink'     => CoalescingSink,
        'SinkFunc'           => SinkFunc,
        'Session'            => Session,
        '&render-prompt'     => &render-prompt,
        '&with-needs'        => &with-needs,
        '&skill-brief-entry' => &skill-brief-entry,
        '&priced'            => &priced,
        '&add-cost'          => &add-cost,
        '&promises-words'    => &promises-words,
        '&check-confinement' => &check-confinement,
    );
}

unit module Do321::Run;

#| Executes one WorkPackage: checks the package against the loaded agent
#| and local policy, computes effective grants, selects a procedure or a
#| capable adapter, drives attempts while applying ordered directives, and
#| produces the immutable receipt.
#|
#| The run itself is a Session (Do321::Run::Session), which tells the
#| story from the door to the sealed receipt; each thing it keeps on the
#| way is an object of its own under Run/Session.  Here is the front
#| door: the Runner, which has the harnesses a run may be placed on.

#| Executes packages with a registry of adapters.
class Runner is export {
    has Registry $.adapters;

    #| Execute %wp with $agent; always returns a receipt, even for a
    #| denial.  The receipt's digest is set; its signature is not.
    method run(Cancel $ctx, %wp, Loaded $agent, Options $opts --> Hash) {
        Session.make(self, %wp, $agent, $opts).run($ctx);
    }

    #| A denial receipt for a package whose agent could not be loaded at
    #| all, so the caller still gets a receipt naming the package.
    method deny(%wp, Str $reason, @details, Options $opts --> Hash) {
        Session.make(self, %wp, Any, $opts).deny-unloaded($reason, @details);
    }
}
