# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Placement;

#| Where a run is placed: on the procedure its request names, or on the
#| first harness here that can hold it to what it is granted.  The
#| harness must enforce the package first, and then be able to run what
#| was asked: never the other way about.  One that cannot is passed over,
#| and where none can the run is refused: there is no falling back to a
#| harness that holds it to less.
#|
#| The placement also says what its harness enforces for this run, and
#| climbs one step of the plan's own ladder when a check showed the work
#| needs more than this configuration gave.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Harness::Registry;
use Do321::Run::Plan;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::Receipt;
use Do321::Run::Session::Telling;
use Do321::Run::Session::Grants;
use Do321::Run::Session::Placement::Guarantees;
use Do321::Words;

class Placement is export {
    has Registry $.adapters;            # the harnesses installed here
    has %.wp;
    has $.agent;
    has %.policy;                       # this machine's policy for harnesses
    has Str $.asked-for = '';           # the harness the caller asked for by name, if any
    has $.want;                         # what the agent's curation asked of the runtime
    has @.models;                       # the models known here
    has Grants $.grants;
    has Receipt $.receipt;
    has Telling $.telling;

    has $.adapter is rw;                # the harness, or the procedure executor, that runs it
    has %.plan is rw;                   # the execution plan the run is pinned to
    has $.procedure;                    # the procedure its request names, where it names one
    has %.captures;                     # what that procedure's pattern caught of the request

    method harness(--> Str) { $!adapter.defined ?? $!adapter.name !! '' }
    method is-a-procedure(--> Bool) { $!procedure.defined }

    # ------------------------------------------------------------ choosing

    #| Choose what runs the package, or refuse.
    method choose(--> Refusal) {
        my ($procedure, $captures) = self!the-procedure-it-names;
        %!captures = %$captures;
        return self!take-the-procedure-executor($procedure) with $procedure;
        self!choose-a-harness;
    }

    #| The first procedure whose predicate matches the objective, with the
    #| named groups it captured.
    method !the-procedure-it-names(--> List) {
        for @($!agent.manifest<procedures> // []) -> %p {
            my $pattern = %p<matches><objectiveRegex>;
            my $m = try { %!wp<objective> ~~ m:P5/$pattern/ };
            next if $! or not $m;
            my %captures;
            for $m.hash.kv -> $k, $v { %captures{$k} = $v.Str if $v.defined }
            return (%p, %captures);
        }
        (Any, {});
    }

    method !take-the-procedure-executor($procedure --> Refusal) {
        my $executor = $!adapters.get('procedure');
        return Refusal.because(phrase('runner.no-procedure-executor-is-registered')) without $executor;
        %!plan = procedure-plan($executor);
        $!telling.tell(EVENT-PROCEDURE-SELECTED, %( procedure => $procedure<name> ));
        $!adapter = $executor;
        $!procedure = $procedure;
        Refusal;
    }

    #| The agent's curation asked; here the runtime answers.
    method !choose-a-harness(--> Refusal) {
        my @requirements = requirements($!agent.manifest, %!wp, $!grants.held);
        my ($chosen, $plan, $rejections) = pin-plan($!adapters, @requirements, package-policy(%!policy, %!wp),
            $!asked-for, $!want // Want.new, @!models);
        return self!refuse-for-want-of-a-harness(@requirements, @$rejections) without $chosen;
        %!plan = %$plan;
        $!adapter = $chosen;
        self!say-who-holds-it(@requirements);
        Refusal;
    }

    #| No harness here can hold the run to what it is granted: the refusal,
    #| naming each thing that could not be held and the step that most
    #| often puts it right.
    method !refuse-for-want-of-a-harness(@requirements, @rejections --> Refusal) {
        my @details = @rejections.map(*.Str);
        my @lacking = what-nobody-could-hold(@requirements, @rejections);
        $!receipt.guarantees-are(@lacking.map({ unheld-guarantee($_, @rejections) }).List) if @lacking;
        if @requirements {
            @details.push(phrase('runner.enforcement-that-was-required',
                features => (@requirements.map(*.feature).List).join(', ')));
        }
        # the one step that most often puts it right: a shell with
        # the network shut needs a harness none installed is
        my $network-must-be-shut = so @requirements.first(*.feature eq FEAT-NETWORK-DENY);
        @details.push(phrase('runner.open-the-network-to-run-it-here'))
            if $network-must-be-shut and @rejections.first({ .Str.contains(FEAT-NETWORK-DENY) });
        Refusal.because(phrase('runner.no-adapter-can-enforce-it'), @details);
    }

    #| Each thing that had to be held, and who holds it.  A harness
    #| that could not was passed over, so every row here is enforced;
    #| how far that claim has been taken is said beside it.
    method !say-who-holds-it(@requirements) {
        my %by = $!adapter.enforced-by;
        my %seen = $!adapter.seen-on-harness;
        $!receipt.guarantees-are(@requirements.map({ held-guarantee($_, %by, %seen) }).List);
        my @because = why-this-harness($!adapter.name, $!asked-for, package-policy(%!policy, %!wp));
        @because.push(phrase('runner.earlier-runs-chose-nothing'));
        my @over = @(%!plan<considered> // []);
        $!receipt.selection-is(doc('Selection', harness => $!adapter.name, because => [ |@because ],
            |(@over ?? (passedOver => [ |@over ]) !! ())));
        $!telling.tell(EVENT-ADAPTER-SELECTED, %(
            adapter => $!adapter.name,
            version => %!plan<harnessVersion>,
            |self.model-and-effort,
            |((%!plan<profile> // '') ne '' ?? (profile => %!plan<profile>) !! ())
        ));
    }

    #| The model and the effort the plan names, for an event; nothing for either it leaves to the harness.
    method model-and-effort(--> Hash) {
        %(
            |((%!plan<modelName> // '') ne '' ?? (model => %!plan<modelName>) !! ()),
            |((%!plan<effort> // '') ne '' ?? (effort => %!plan<effort>) !! ())
        );
    }

    #| The harness the run is placed on, on the receipt, with what policy
    #| held it to: that goes under the receipt's signature.
    method say-where-it-is-placed() {
        my %held = |(self.keeps-no-state ?? (state => STATE-NONE) !! ()),
                   |(self.is-confined ?? (reach => REACH-WORKSPACE) !! ());
        $!receipt.placed-on($!adapter.name, $!adapter.detect.version, $!procedure,
            self.is-a-procedure ?? %() !! %held);
    }

    # ------------------------------------------- what the harness is held to

    #| Whether policy says the harness keeps nothing of this work.
    method keeps-no-state(--> Bool) { state-none(%!policy) }
    #| Whether policy says the run reads and writes its workspace and resources, and nothing else.
    method is-confined(--> Bool) { reach-workspace(%!policy) }

    #| What the harness enforces for this run: one that keeps no session
    #| has none to continue.
    method enforcement(--> Hash) {
        my %live = $!adapter.enforcement;
        %live{FEAT-SESSION-CONTINUE} = False if self.keeps-no-state;
        %live;
    }

    method can(Str $feature --> Bool) { enforces(self.enforcement, $feature) }
    method can-continue-a-session(--> Bool) { self.can(FEAT-SESSION-CONTINUE) }

    # ------------------------------------------------------------- climbing

    #| Why the attempt that just ended calls for a stronger configuration,
    #| or '' when it does not.  Only what 321 saw counts: the harness
    #| failing or ending with no result, or the agent itself reporting a
    #| done condition unmet.  An attempt that acted outside the workspace
    #| is never followed by another on its account, and a blocked attempt
    #| is a question for a person, not for a larger model.
    method gap-after(Outcome $out --> Str) {
        return '' unless %!plan;
        return '' unless @(%!plan<ladder> // []);
        return '' if self.is-a-procedure or $out.external-action.defined or $out.denials;
        # What a climb may answer is the plan's own list.  A harness that
        # failed is the default and the only one: an unmet condition is as
        # often something missing on the machine as a model too small, and a
        # larger model cannot install it.  An agent's curation may add it.
        my %on = @(%!plan<escalateOn> // ['harness_failure']).map({ $_ => True });
        if $out.status eq STATUS-FAILED {
            return phrase('runner.the-harness-stopped-before-a-result')
                if %on<harness_failure> and $out.end-reason eq 'harness_error' | 'no_result';
            return '';
        }
        return '' unless %on<unmet_conditions>;
        return '' unless is-in($out.status, [STATUS-COMPLETED, STATUS-NO-CHANGE]);
        my @wanted = @(%!wp<completion><conditions> // []);
        my @unmet = @wanted.keys.grep({ !(($out.conditions[$_] // {})<met>) });
        return '' unless @wanted;
        return '' unless @unmet;
        phrase('runner.conditions-were-not-met', unmet => +@unmet, conditions => +@wanted);
    }

    #| Climb one step of the plan's own ladder, on the same harness: the
    #| words of what changed, or '' when there is no step left to take.
    method climb(Int $attempt, Str $gap --> Str) {
        escalate-plan(%!plan, $!adapter, @!models, $attempt, $gap);
    }
}
