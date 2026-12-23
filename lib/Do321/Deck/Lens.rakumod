# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Lens;

#| Where a person is looking: the run the lens is on, or, in the flow,
#| an agent or a harness; and how narrowly, one run or one agent alone.

class Lens is export {
    has Int $.at is rw = 0;           # which of the runs shown it is on
    has Str $.agent is rw = '';       # in the flow: on an agent, not a run
    has Str $.harness is rw = '';     # in the flow: on a harness
    has Str $.only is rw = '';        # in the flow: one agent's runs alone
    has Bool $.zoom is rw = False;    # on tracklines: the run it is on alone, its conversation the rest

    method is-on-a-run(--> Bool)     { $!agent eq '' && $!harness eq '' }
    method is-on-an-agent(--> Bool)  { $!agent ne '' }
    method is-on-a-harness(--> Bool) { $!harness ne '' }

    #| Off the agents and harnesses of the flow: on the run it is at.
    method back-on-the-runs() {
        $!agent = '';
        $!harness = '';
    }

    method on-the-agent(Str $name) {
        $!agent = $name;
        $!harness = '';
    }

    method on-the-harness(Str $name) {
        $!agent = '';
        $!harness = $name;
    }

    #| Everything in view again: no run alone, no agent's runs alone.
    method take-in-everything() {
        $!zoom = False;
        $!only = '';
        self.back-on-the-runs;
    }
}
