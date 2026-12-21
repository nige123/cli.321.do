# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Options;

#| What a caller hands a run besides its package: where its events go, the
#| boxes its directives and signals arrive in, the policy of this machine,
#| an earlier receipt to go on from, and what this machine found for it
#| (its resources, its skills, the models known here).

use Do321::Async;

#| Receives run events in order.  Implementations must not block for
#| long: the wire layer buffers and coalesces; tests collect.
role Sink is export {
    method emit(%event) { ... }
}

#| A Sink that can report how many events it dropped.
role CoalescingSink does Sink is export {
    method coalesced(--> Int) { ... }
}

class SinkFunc does Sink is export {
    has &.f;
    method emit(%e) { &!f(%e) }
}

#| A sink for a caller that listens to nothing.
sub null-sink() is export { SinkFunc.new(:f(-> % {})) }

#| One run's options.
class Options is export {
    has Mailbox $.directives;
    #| Stops raised by signals.  Their own box, because the caller's closes
    #| when stdin does, and a signal must still reach the run after that.
    has Mailbox $.signals;
    has $.sink;
    has Str $.run-id = '';
    has Str $.history-dir = '';
    has %.policy;                   # a Policy document
    has Str $.adapter = '';         # restrict selection to one adapter name
    #| The caller already holds a stop for this run: wait for it before
    #| anything is attempted, so the run ends stopped having done nothing.
    has Bool $.stop-first = False;
    #| The terminal receipt of an earlier run of the SAME package that
    #| this run continues.  Cost and attempt numbering carry forward; the
    #| old receipt is untouched and linked from the new one.
    has $.continue;
    #| The terminal receipt of an earlier run of the same agent package
    #| whose conversation this run goes on from: a new package (the
    #| person's next words), its own budget, and the harness session
    #| resumed where the harness can, so the agent remembers.
    has $.follows;
    #| What this place's operations tell an issued package a person linked to
    #| one: the step it runs on, the lines of its dossier, and the ask for
    #| a report.  Told beside the package, after everything the package
    #| says, and never part of it: the package digest is of the package
    #| as issued.  It grants nothing.
    has %.told;
    #| The package exactly as received.  The receipt's packageDigest is
    #| computed over these bytes canonicalised, never over a re-marshalled
    #| document, so the issuer can compare it with what it sent.
    has Blob $.package-raw;
    has &.now;
    has &.list-changed-files;
    #| The controllers to drive (an IZ4 driver, say).  Unset means the
    #| defaults; an empty list means none.
    has $.controllers;
    #| What the agent's curation asks for this run (Do321::Run::Plan::Want);
    #| undefined asks for nothing, and the harness's own model is used.
    has $.want;
    #| The models known here (Do321::Harness::Models), for pinning the plan.
    has @.models;
    #| The resources the package names, found on this machine by whoever
    #| started the run (Do321::Run::Resources): name, kind, path, access.  The
    #| package says what; only this machine knows where.
    has @.resources;
    #| Why a resource the package names could not be found here.
    has @.resource-problems;
    #| Where this machine keeps the skill releases a package may pin
    #| (the home whose skills/ holds them); undefined means it keeps none.
    has $.skills-home;
}
