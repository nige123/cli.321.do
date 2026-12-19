unit module Do321::Harness::Adapter;

#| What a harness adapter is, what it may honestly claim to enforce, and
#| how one is chosen for a package.
#|
#| An adapter is a way of executing an attempt.  It receives the effective
#| grants and limits, a rendered prompt or a procedure, a directive
#| mailbox it may or may not be able to act on live, and an approval gate
#| for any external action.  It returns an outcome.  It never decides
#| authority: the runner computed the grants before the adapter saw them,
#| and an adapter that cannot enforce a required restriction is never
#| selected.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Run::Tool;
use Do321::Trust;
use Do321::Controller;
use Do321::Controller::ClaudeHooks;

#| Whether an adapter can run here at all.
class Detection is export {
    has Bool $.available = False;
    has Str $.version = '';
    has Str $.reason = '';
}

#| An adapter's own account of which features it enforces: a Hash of
#| feature => Bool.  A feature absent is not enforced.
sub enforces(%e, Str $feature --> Bool) is export { so %e{$feature} }

#| One attempt's input.
class Spec is export {
    has %.package;
    has $.agent;                 # Do321::Trust::Loaded
    has Int $.attempt = 0;
    has Str $.workspace = '';    # absolute path, or '' when the package has none
    has Str $.prompt = '';
    has @.instructions;
    has @.grants;
    has %.limits;                # remaining for this attempt (a Limits document)
    has Str $.session-ref = '';
    has Str $.output-schema = '';
    has $.procedure;             # a Procedure document, or Any
    has %.captures;
    has Str $.overlay;           # adapter-specific tuning, or Str
    # the model this attempt is pinned to, as the harness names it; '' is its own default
    has Str $.model = '';
    has Str $.model-provider = ''; # whose model that is, for a harness that reaches more than one provider
    has Str $.effort = '';       # the effort setting pinned for this attempt; '' is the harness's own
    has %.hook-controls;         # controller name => the controls to register for this run
    has Str $.hook-self = '';    # the 321 command the harness should call back
    has %.hook-env;              # extra environment for the harness, so its hooks can report back
    has @.resources;             # what the run is given besides its workspace: name, kind, path, access
    has Bool $.no-state = False; # policy says the harness keeps nothing of this work and loads nothing global
    has Bool $.confined = False; # policy says the run reads and writes its workspace and resources, and no further
    # paths policy lets a confined run read besides (a toolchain kept under a home directory)
    has @.readable;
    # the skills pinned for the run: id, name, version, description, dir, mode, why, and words when given whole
    has @.skills;
}

#| What the adapter can say and hear while it runs.
class Control is export {
    has &.emit = -> $, % {};              # emit(kind, payload)
    has Mailbox $.directives;             # live directives, for adapters that enforce live_steer or pause
    has &.applied = -> $ {};
    has &.rejected = -> $, $ {};
    # saw-tool(tool, input): a tool call as the harness reported it, whole, for what 321 watches for
    has &.saw-tool = -> $, $ {};
    has &.approval;                       # approval(action, target, params) -> (ApprovalCheck, error or Str)
    # delivered(kind, Str|Blob): material 321 put before the harness (provenance: hashed, never kept)
    has &.delivered = -> $, $ {};
}

#| What one attempt produced.
class Outcome is export {
    has Str $.status is rw = '';
    has Str $.end-reason is rw = '';
    has Str $.summary is rw = '';
    has Str $.blocked-on is rw = '';
    has @.conditions is rw;      # ConditionProof documents
    has Str $.session-ref is rw = '';
    has %.stop is rw;            # when a limit ended it: reason (turn_limit, spend_limit), limit, reached
    has Str $.model is rw = '';  # the model the harness said it ran on; '' when it did not say
    has %.cost is rw;            # a Cost document
    has @.denials is rw;
    has @.errors is rw;
    has $.external-action is rw;
    has $.approval-check is rw;
    has @.tool-calls is rw;
    has $.proposal is rw;
    has @.delegation is rw;      # the units a delegating agent proposed, as it gave them
    # capabilities and skills the agent said it needs and was not given: asking grants nothing
    has %.needs is rw;
    has Str $.final-words is rw = '';   # what the agent said in its own messages, when the harness shows them
}

#| Why a harness with no means to hand a skill over a part at a time is
#| given it whole: said by every such adapter in the same words.
my constant WHY-A-SKILL-IS-GIVEN-WHOLE = 'this harness is given a skill whole at the start: '
    ~ '321 has no means yet to hand it one a part at a time and see what it reads';

role Adapter is export {
    method name(--> Str) { ... }
    method detect(--> Detection) { ... }
    method enforcement(--> Hash) { ... }
    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) { ... }
    #| The name a person reads, where the adapter's own name reads badly,
    #| and a few words on what kind of thing it is.  Said here, by the
    #| adapter, so no screen keeps a list of harnesses.
    method label(--> Str) { self.name }
    method note(--> Str) { '' }
    #| True only for an adapter that calls no model at all, so the work it
    #| is given goes to no provider.  Said outright, never assumed: an
    #| adapter that says nothing is taken to send the work somewhere.
    method sends-nowhere(--> Bool) { False }
    #| How far this adapter has been proved: 'supported' once real runs
    #| on the harness itself have been accepted, 'experimental' until
    #| then.  Said by the adapter, and by default the modest one.
    method standing(--> Str) { 'experimental' }
    #| How the harness is driven: its own interface ('native'), or a
    #| protocol many harnesses speak ('acp').
    method via(--> Str) { 'native' }
    #| Of the features it enforces, those 321 holds by itself and not the
    #| harness: feature => '321'.  A feature not named here is the
    #| harness's own doing.
    method enforced-by(--> Hash) { %() }
    #| Why this harness cannot hold an agent to exactly these grants, or
    #| '' when it can.  Asked only of an adapter that claims
    #| tool_allowlist: one that holds any set says nothing here; one whose
    #| means fit some sets and not others (a sandbox with no network to
    #| grant, say) names what it cannot hold, and is not given that work.
    method cannot-hold(@grants --> Str) { '' }
    #| How this harness is given a skill under these grants: `mode`, why,
    #| and for a managed one the tools whose calls show a file being read
    #| (`reads`) and a command being run (`runs`).  A harness with no
    #| means to be handed a skill a part at a time, and watched, is given
    #| it whole and says so.
    method skill-mode(@grants --> Hash) {
        %( mode => SKILL-MODE-EAGER, why => WHY-A-SKILL-IS-GIVEN-WHOLE );
    }
    #| Why a feature this adapter claims cannot be held on this machine
    #| now, or '' when it can: a harness whose means need something that
    #| is not installed says so here, and is not given work that needs it.
    method lacks(Str $feature --> Str) { '' }
    #| Of the features it claims, those seen to hold on the harness
    #| itself, each with the version it was seen on and the day:
    #| feature => %( version, on ).  A feature not named here is the
    #| adapter's claim and no more: it may be tested against a stand-in,
    #| which shows that 321 drives it as written, not that the harness
    #| does what it says.
    method seen-on-harness(--> Hash) { %() }

    #| What the harness has of its own that facilitates a capability no
    #| tool of 321's does: capability => %( means, how, tools, seen? ).
    #| `means` names the native feature in a person's words, `how` the
    #| way it is turned on, `tools` what the model is then given, and
    #| `seen` (version, on) says a run through 321 used it for real.
    #| Saying it here advertises it and no more: whether it is on this
    #| machine is native-here's to say, and whether a run may use it is
    #| the grants'.
    method native(--> Hash) { %() }
    #| Why a native capability cannot be used on this machine now, or ''.
    #| The first word of a reason says how far it got: 'not found' when
    #| nothing of it is here, anything else when it is here and not usable.
    method native-here(Str $capability --> Str) { 'not found: this harness has nothing of its own for it' }
    #| What this harness can be asked for, beyond what it enforces: whose
    #| models it reaches and how, whether a model and an effort can be
    #| named for one run, and what it reports of a run's cost.  Claim only
    #| what it really does: a run is placed by these words.
    #|   providers   the model providers it reaches (model-connector.v1)
    #|   access      'harness' when it signs in and calls the provider itself
    #|   sets-model  a model can be named for one run
    #|   efforts     the effort settings it can be given, least first
    #|   reports     usd and tokens: whether a run's own figures come back
    #|   spend-cap   a money limit is held by the harness itself
    method manifest(--> Hash) {
        %(
            providers  => [],
            access     => 'none',
            sets-model => False,
            efforts    => [],
            reports    => %( usd => False, tokens => False ),
            spend-cap  => False,
        )
    }
    #| The harness's executable as found here ('' when there is none), how
    #| its help is asked for, and the flags this adapter passes it: what
    #| `321 harness check` reads to see a new version still fits.
    method executable(--> Str) { '' }
    method command-name(--> Str) { '' }
    method help-argv(--> List) { () }
    method flags-used(--> List) { () }
    #| Which controls this harness lets a controller operate, and how
    #| strongly: a Hash of control => strength.  Absent means none.  Claim
    #| only what the harness really does.
    method controls(--> Hash) { %() }
    #| The same, for a run 321 launches itself with nobody at the harness's
    #| own prompt: usually the controls less asking a person.
    method headless-controls(--> Hash) { self.controls }
    #| Whether hooks handed over in a Spec are registered with the harness
    #| for that run.
    method can-register-hooks(--> Bool) { False }

    # What 321 knows about wiring a controller into this harness.  An
    # adapter whose harness has no hook mechanism leaves these as they
    # are: nothing can be installed, and that is what is reported.

    #| Where this harness keeps the wiring in a project, for a person to
    #| look at; '' when it keeps none.
    method wiring-path(--> Str) { '' }
    #| Wire a controller in for the given controls.  $self is the 321
    #| command the harness should call.  Returns 'installed', 'updated' or
    #| 'unchanged'; dies with a reason when it cannot.
    method install-controller(IO::Path $workspace, Str $self, Str $controller, @controls --> Str) {
        die "{self.name} has no hook mechanism 321 can install into\n";
    }
    #| Take only that controller's wiring out: 'removed' or 'unchanged'.
    method remove-controller(IO::Path $workspace, Str $controller --> Str) { 'unchanged' }
    #| What is really there: control => 'installed' | 'missing' (or a
    #| harness-specific word such as 'legacy').
    method verify-controller(IO::Path $workspace, Str $controller, @controls --> Hash) {
        %( @controls.map({ $_ => 'missing' }) )
    }
    #| A native hook event as a generic action, or Action:U when the event
    #| is not an action.
    method translate-event(Str $control, %native --> Action) { Action }
    #| A verdict in the harness's own terms: (exit code, stdout, stderr).
    #| :strength is what this harness can do at this control here (enforces
    #| or advises), which decides what a controller that could not be asked
    #| leads to: an enforcing control stops, an advisory one warns.
    method answer(Str $control, Verdict $v, Bool :$headless = False, Str :$strength = STRENGTH-ENFORCES,
                  Str :$controller = 'the controller' --> List) {
        (0, '', '')
    }
    #| The agent's last words, from the harness's own end-of-turn event.
    method final-words(%native --> Str) { '' }
    #| Whether the turn that is ending used any tool that can change
    #| files.  A harness that cannot tell says yes, and the controller is
    #| asked.
    method turn-wrote(%native --> Bool) { True }
    #| The harness's own name for the session a hook event belongs to, or
    #| '' when it gives none; what a per-session baseline is kept under.
    method session-key(%native --> Str) { '' }
}

#| One feature the package or its grants make mandatory.
class Requirement is export {
    has Str $.feature;
    has Str $.reason;
    has @.grants;      # for tool_allowlist: the grants the harness must hold the agent to
}

#| The package's network mode with the default applied: unspecified means
#| the agent may reach nothing beyond the harness's own model provider.
sub effective-network(%wp --> Str) is export {
    my $n = %wp<capabilities><limits><network> // '';
    $n eq '' ?? NETWORK-PROVIDER-ONLY !! $n;
}

#| What must be enforced for this package under these effective grants.
#| Package requirements are taken as stated; the rest follow from what the
#| grants make reachable.
sub requirements(%m, %wp, @grants --> List) is export {
    my @reqs;
    my sub add(Str $f, Str $why) {
        return if @reqs.first(*.feature eq $f);
        @reqs.push(Requirement.new(:feature($f), :reason($why)));
    }
    add($_, 'the package requires it') for @(%m<harness><requires> // []);
    my sub holds(Str $c) { is-in($c, @grants) }
    my $toolish = holds(CAP-REPO-READ) || holds(CAP-REPO-WRITE) || holds(CAP-SHELL-RUN) || holds(CAP-NET-FETCH)
        || holds(CAP-FILES-READ) || holds(CAP-FILES-WRITE) || holds(CAP-BROWSER-READ) || holds(CAP-BROWSER-ACT);
    add(FEAT-TOOL-ALLOWLIST, 'tools are granted, so the harness must confine them to the grant') if $toolish;
    # whichever asked for it, the harness is held to these grants exactly
    with @reqs.first(*.feature eq FEAT-TOOL-ALLOWLIST) -> $r {
        @reqs[@reqs.first(* === $r, :k)] = Requirement.new(:feature($r.feature), :reason($r.reason), :grants(@grants));
    }
    add(FEAT-STRUCTURED-OUTPUT, 'the package declares an output schema');
    add(FEAT-TURN-LIMIT, 'a turn limit is set') if (%wp<capabilities><limits><maxTurns> // 0) > 0;
    add(FEAT-SPEND-LIMIT, 'a spend limit is set') if (%wp<capabilities><limits><maxUsd> // 0) > 0;
    my $network = effective-network(%wp);
    add(FEAT-NETWORK-DENY, "shell.run is granted but agent network access is $network, "
            ~ "so an unrestricted shell would bypass it")
        if $network ne NETWORK-OPEN && holds(CAP-SHELL-RUN);
    @reqs.List;
}

#| Why one adapter was not chosen.
class Rejection is export {
    has Str $.adapter;
    has Str $.unavailable = '';
    has @.missing;
    has Bool $.denied = False;
    has Str $.unfit = '';        # it enforces enough, and cannot run what the plan asks
    # why policy does not let this harness have the work: where it sends it, or what it keeps of it
    has Str $.provider = '';
    method Str {
        return "$!adapter: denied by policy" if $!denied;
        return "$!adapter: denied by policy: $!provider" if $!provider ne '';
        return "$!adapter: $!unfit" if $!unfit ne '';
        return "$!adapter: unavailable: $!unavailable" if $!unavailable ne '';
        "$!adapter: cannot enforce {@!missing.join(', ')}";
    }
}

#| The adapter policy a package is placed under: local policy, narrowed
#| by what the package itself says of where its contents may go
#| (context.providers).  Whoever built the package set that for the
#| confidential knowledge in it: this runtime for a knowledge store's
#| lessons, a work system for its own.  It can only narrow: a provider
#| policy does not allow is not let in by a package naming it.
sub package-policy(%policy, %wp --> Hash) is export {
    my $ctx = %wp<context>;
    return %policy unless $ctx ~~ Associative && ($ctx<providers>:exists);
    my @theirs = @($ctx<providers> // []).map(*.Str);
    my $both = %policy<providers>:exists;
    my @allowed = $both ?? @theirs.grep({ is-in($_, @(%policy<providers> // [])) }) !! @theirs;
    %(
        |%policy,
        providers   => @allowed.Array,
        providersOf => ($both ?? 'policy and what this work carries allow together' !! 'what this work carries'),
    );
}

#| Why policy does not let work go to this harness's model provider, or ''
#| when it may.  A harness sends the work, with everything the agent is
#| told and reads, to whoever runs its model: `providers` names the only
#| providers allowed, `deniedProviders` those never allowed.  A harness
#| that does not say whose models it reaches is refused wherever either
#| is set: what cannot be shown to stay inside the boundary is outside it.
#| One that calls no model (a procedure) sends the work nowhere.
sub provider-refusal($a, %policy --> Str) is export {
    my @allowed = @(%policy<providers> // []);
    my @never = @(%policy<deniedProviders> // []);
    my $whose = (%policy<providersOf> // '') ne '' ?? %policy<providersOf> !! 'policy';
    return '' unless (%policy<providers>:exists) || @never;
    return '' if $a.sends-nowhere;
    my %m = $a.manifest;
    my @reaches = @(%m<providers> // []);
    return 'it does not say whose models it reaches, and policy names where work may go' unless @reaches;
    if @reaches.first({ is-in($_, @never) }) -> $p { return "it sends the work to $p, which policy never allows" }
    return '' unless %policy<providers>:exists;
    if @reaches.first({ !is-in($_, @allowed) }) -> $p {
        return "it sends the work to $p, which is not among the providers $whose allows "
            ~ "({@allowed.join(', ') || 'none'})";
    }
    '';
}

#| What an adapter enforces on this machine now: its claims, less any
#| whose means are not installed here.
sub holds-here($a --> Hash) is export {
    my %enf = $a.enforcement;
    %( %enf.keys.map({ $_ => (so %enf{$_}) && $a.lacks($_) eq '' }) );
}

#| The word policy gives for reach: nothing written is 'machine', as it was.
sub reach-word(%policy --> Str) is export { ((%policy<reach> // '').Str.trim) || REACH-MACHINE }
sub reach-workspace(%policy --> Bool) is export { reach-word(%policy) eq REACH-WORKSPACE }

#| Why policy does not let this harness have the work on account of what
#| it could reach, or '' when it may.  An agent granted a shell or the
#| file tools can otherwise read whatever the person running it can:
#| another repository, another customer's work, a key.  With
#| `reach: workspace` only a harness that holds a run to its workspace
#| and the resources it was given, here and now, is given work.
sub reach-refusal($a, %policy --> Str) is export {
    my $reach = reach-word(%policy);
    return '' if $reach eq REACH-MACHINE;
    unless $reach eq REACH-WORKSPACE {
        return "policy.adapters.reach is '$reach', which is not a word 321 knows ({REACH-MACHINE}, {REACH-WORKSPACE})";
    }
    unless enforces($a.enforcement, FEAT-REPO-SCOPE) {
        return 'it cannot hold a run to its workspace, and policy says a run reaches no further';
    }
    my $lacks = $a.lacks(FEAT-REPO-SCOPE);
    return '' if $lacks eq '';
    "it cannot hold a run to its workspace here ($lacks), and policy says a run reaches no further";
}

#| Does policy say a harness keeps nothing of the work?
#| The word policy gives for state: nothing written is 'kept', as it was.
sub state-word(%policy --> Str) is export { ((%policy<state> // '').Str.trim) || STATE-KEPT }
sub state-none(%policy --> Bool) is export { state-word(%policy) eq STATE-NONE }

#| Why policy does not let this harness have the work on account of what
#| it would keep of it, or '' when it may.  A harness keeps its own
#| record of what it was asked and what it read, in the home directory of
#| whoever runs it, where work in another repository can reach it.  With
#| `state: none` only a harness that can be run leaving no such record,
#| and loading nothing kept for every project, is given work.  A word
#| 321 does not know is refused for every harness: an unreadable rule
#| is not a permission.
sub state-refusal($a, %policy --> Str) is export {
    my $state = state-word(%policy);
    return '' if $state eq STATE-KEPT || $a.sends-nowhere;
    unless $state eq STATE-NONE {
        return "policy.adapters.state is '$state', which is not a word 321 knows ({STATE-KEPT}, {STATE-NONE})";
    }
    return '' if enforces($a.enforcement, FEAT-NO-STATE);
    'it keeps its own record of the work, and policy says a harness keeps none';
}

#| A harness's name as a person reads it: what its adapter said when it
#| was registered, else the name itself.
my %LABELS = claude_code => 'Claude Code', codex => 'Codex';
sub harness-display(Str $name --> Str) is export { %LABELS{$name} // $name }

#| The installed adapters in registration order.  Hidden adapters (the
#| procedure executor and the fake) are never chosen by selection on
#| their own merits: only by name, through the caller's explicit adapter
#| choice or the policy's preferred list.
class Registry is export {
    has @.adapters;
    has %.hidden;

    method register(Adapter $a) {
        %LABELS{$a.name} = $a.label;
        @!adapters.push($a);
        self;
    }
    method register-hidden(Adapter $a) {
        %LABELS{$a.name} = $a.label;
        %!hidden{$a.name} = True;
        @!adapters.push($a);
        self;
    }
    method register-all(@a) { self.register($_) for @a; self }
    method get(Str $name) { @!adapters.first(*.name eq $name) }
    method all(--> List) { @!adapters.List }

    #| The first adapter, in policy preference order, that is available
    #| and enforces every requirement, with the rejections so a denial
    #| can say exactly why nothing qualified.  %policy is an AdapterPolicy
    #| document.
    method select(@reqs, %policy, Str $only = '' --> List) {
        my @rejections;
        for self!candidates(%policy, $only) -> $a {
            my $rejection = self!why-not($a, @reqs, %policy);
            return ($a, @rejections) without $rejection;
            @rejections.push($rejection);
        }
        @rejections.append(self!no-such-adapter($only));
        (Adapter, @rejections);
    }

    #| Every adapter that select could have returned, in the same order,
    #| with the rejections: a plan is pinned to the first of them that can
    #| also run the model it asks for.
    method qualifying(@reqs, %policy, Str $only = '' --> List) {
        my (@ok, @rejections);
        for self!candidates(%policy, $only) -> $a {
            my $rejection = self!why-not($a, @reqs, %policy);
            @ok.push($a) without $rejection;
            @rejections.push($rejection) with $rejection;
        }
        @rejections.append(self!no-such-adapter($only));
        (@ok.List, @rejections.List);
    }

    #| The adapters to weigh, in policy preference order: only the one
    #| asked for, where one is, and a hidden one only by name or by
    #| preference.  Nothing here asks an adapter anything.
    method !candidates(%policy, Str $only --> List) {
        my @preferred = @(%policy<preferred> // []);
        my %preferred = @preferred.map({ $_ => True });
        my @candidates;
        for self!ordered(@preferred) -> $a {
            next if $only ne '' && $a.name ne $only;
            next if %!hidden{$a.name} && $only ne $a.name && !%preferred{$a.name};
            @candidates.push($a);
        }
        @candidates.List;
    }

    #| Why this adapter may not have the work, or Rejection:U when it may.
    #| Where the work may be sent comes before whether it is installed,
    #| and long before how well it does.
    method !why-not(Adapter $a, @reqs, %policy) {
        my %denied = @(%policy<denied> // []).map({ $_ => True });
        return Rejection.new(:adapter($a.name), :denied) if %denied{$a.name};
        my $why = provider-refusal($a, %policy) || state-refusal($a, %policy) || reach-refusal($a, %policy);
        return Rejection.new(:adapter($a.name), :provider($why)) if $why;
        my $det = $a.detect;
        return Rejection.new(:adapter($a.name), :unavailable($det.reason)) unless $det.available;
        my @missing = self!features-it-does-not-hold($a, @reqs);
        return Rejection.new(:adapter($a.name), :@missing) if @missing;
        Rejection;
    }

    #| The required features this adapter does not hold here, each with
    #| why: not claimed at all; claimed, and not to be had on this machine
    #| now; or, for a tool allowlist, not for this set of grants.
    method !features-it-does-not-hold(Adapter $a, @reqs --> List) {
        my %enf = $a.enforcement;
        my @missing = @reqs.grep({ !enforces(%enf, .feature) }).map({ "{.feature} ({.reason})" });
        for @reqs.grep({ enforces(%enf, .feature) }) -> $r {
            my $l = $a.lacks($r.feature);
            @missing.push("{$r.feature} ({$r.reason}; $l)") if $l ne '';
        }
        # a harness that holds some sets of grants and not others says which
        for @reqs.grep({ .feature eq FEAT-TOOL-ALLOWLIST && enforces(%enf, .feature) }) -> $r {
            my $why = $a.cannot-hold($r.grants);
            @missing.push("{$r.feature} ($why)") if $why ne '';
        }
        @missing.List;
    }

    #| A rejection for a name asked for that no adapter has; none otherwise.
    method !no-such-adapter(Str $only --> List) {
        return () if $only eq '' || self.get($only);
        (Rejection.new(:adapter($only), :unavailable('no such adapter')),);
    }

    method !ordered(@preferred --> List) {
        my %rank = @preferred.kv.map(-> $i, $p { $p => $i });
        my @ranked = @!adapters.grep({ %rank{.name}:exists }).sort({ %rank{.name} });
        my @rest = @!adapters.grep({ !(%rank{.name}:exists) });
        (|@ranked, |@rest);
    }
}

#| The argument vector for a harness: with a replacement environment when
#| one is given (tests), and with extra variables added to the inherited
#| one otherwise, through env so the result does not depend on how the
#| runtime's own process passes an environment on.
sub launch-argv(Str $bin, @argv, %replace, %extra, :@unset --> List) is export {
    if %replace.elems {
        my %env = |%replace, |%extra;
        %env{$_}:delete for @unset;
        return spawn-argv($bin, @argv, %env);
    }
    my @drop = @unset.grep({ %*ENV{$_}:exists }).sort;
    return ($bin, |@argv) unless %extra.elems || @drop;
    my $env-bin = on-path('env') // '/usr/bin/env'.IO;
    ($env-bin.Str, |@drop.map({ |('-u', $_) }), |%extra.keys.sort.map({ "$_={%extra{$_}}" }), $bin, |@argv);
}

#| The API keys each provider reads from the environment.  A harness is
#| launched without the keys of providers it does not use, so a customer
#| who brought an OpenAI key for one agent never hands it to another
#| provider's harness, and a key reaches only the process that needs it.
constant %PROVIDER-KEYS is export = %(
    anthropic => <ANTHROPIC_API_KEY ANTHROPIC_AUTH_TOKEN>,
    openai    => <OPENAI_API_KEY CODEX_API_KEY>,
    google    => <GEMINI_API_KEY GOOGLE_API_KEY GOOGLE_GENAI_API_KEY>,
);
sub foreign-keys(@providers --> List) is export {
    %PROVIDER-KEYS.keys.grep({ $_ ∉ @providers }).map({ |%PROVIDER-KEYS{$_} }).sort.List;
}

#| Why a text is not the result document a schema asks for, or '' when it
#| is.  The schema's own top level is what is checked: each required
#| field present, each field it types of that type.
sub result-problem(Str $text, Str $schema --> Str) is export {
    my $doc = try parse-json($text.trim);
    return 'the last message is not a JSON document' unless $doc ~~ Associative;
    my $s = $schema ne '' ?? (try parse-json($schema)) !! Any;
    return '' unless $s ~~ Associative;
    for @($s<required> // []) -> $k { return "the document has no '$k'" unless $doc{$k}:exists }
    my %p = ($s<properties> // {}) ~~ Associative ?? %($s<properties>) !! %();
    for %p.kv -> $k, $def {
        next unless ($doc{$k}:exists) && $def ~~ Associative && $def<type> ~~ Str;
        my $v = $doc{$k};
        my $ok = is-of-schema-type($v, $def<type>);
        return "'$k' is not {$def<type> eq 'array' | 'object' | 'integer' ?? 'an' !! 'a'} {$def<type>}" unless $ok;
        return "'$k' is none of the values the schema allows"
            if $def<enum> ~~ Positional && !$def<enum>.first({ $_ eqv $v });
    }
    '';
}

#| Whether a value is of the type a schema names it; a type this does
#| not know is taken to hold.
my sub is-of-schema-type($v, Str $type --> Bool) {
    given $type {
        when 'string'             { $v ~~ Str }
        when 'array'              { $v ~~ Positional }
        when 'object'             { $v ~~ Associative }
        when 'boolean'            { $v ~~ Bool }
        when 'number' | 'integer' { $v ~~ Numeric && $v !~~ Bool }
        default                   { True }
    }
}

#| Neutral grants mapped onto an adapter's tool vocabulary: each tool
#| once, in the order the grants give them.  Unknown grants map to
#| nothing, which is the safe direction.
sub tool-names(@grants, %table --> List) is export {
    @grants.map({ |@(%table{$_} // []) }).unique.eager.List;
}

# ------------------------------------------------------------ procedures

class X::Do321::Harness::Adapter is Exception is export {
    has Str $.message;
}

sub no-approval-error() is export {
    X::Do321::Harness::Adapter.new(message => 'no approval is attached to this package')
}

#| A path inside the workspace, or an error.  Refuses escapes, including
#| through a symlinked parent.
sub inside-workspace(Str $ws, Str $rel --> IO::Path) is export {
    my sub refuse(Str $why) { X::Do321::Harness::Adapter.new(message => "path \"$rel\" $why").throw }
    refuse('is not a safe relative path') unless safe-rel-path($rel);
    my $abs = $ws.IO.absolute.IO;
    my $full = $abs.add($rel);
    refuse('escapes the workspace') unless within($full, $abs);
    # the nearest parent that is there, short of the workspace itself or
    # the root, must resolve inside the workspace too
    my $parent = $full.parent;
    until $parent.e || $parent.Str eq $abs.Str || $parent.parent.Str eq $parent.Str {
        $parent = $parent.parent;
    }
    return $full unless $parent.e;
    refuse('resolves outside the workspace') unless within($parent.resolve, $abs.resolve);
    $full;
}

sub all-met(@conds --> Bool) { so @conds.map({ $_<met> }).all }

#| {{name}} replaced with the capture of that name; an unknown or empty
#| capture yields the empty string, which the caller drops.
sub substitute(Str $s, %captures --> Str) is export {
    return $s unless $s.contains('{{');
    my $out = $s;
    for %captures.kv -> $name, $val { $out = $out.subst('{{' ~ $name ~ '}}', $val // '', :g) }
    $out.contains('{{') ?? '' !! $out;
}

sub cap-tail(Str $s, Int $n --> Str) is export {
    $s.chars <= $n ?? $s !! '[…truncated…]' ~ $s.substr(*-$n);
}

#| The deterministic executor for package procedures, and (with a script)
#| the fake adapter tests and dry runs use.  It enforces everything it
#| claims by construction: the only operations it performs are the ones
#| its steps name, each checked against the grants, the workspace
#| boundary and the approval gate before it happens.
class ProcedureAdapter does Adapter is export {
    has Str $.adapter-name = 'procedure';
    has $.script;               # a list of ProcedureStep documents: fake mode
    has %.tools;                # name => Tool
    has %.fake-controls;        # fake mode: the controls a stand-in harness claims
    has Bool $.fake-install-fails = False;
    has %.fake-manifest;        # fake mode: what a stand-in harness says it can be asked for
    has %.fake-skill-mode;      # fake mode: how a stand-in harness says it is given skills
    method skill-mode(@grants --> Hash) {
        %!fake-skill-mode ?? %!fake-skill-mode !! %( mode => SKILL-MODE-EAGER, why => WHY-A-SKILL-IS-GIVEN-WHOLE );
    }

    method name(--> Str) { $!adapter-name }
    method label(--> Str) {
        given $!adapter-name {
            when 'fake'      { 'a stand-in harness' }
            when 'procedure' { 'a procedure' }
            default          { $!adapter-name }
        }
    }
    method note(--> Str) {
        given $!adapter-name {
            when 'fake'      { 'a stand-in for tests' }
            when 'procedure' { 'runs a package procedure; no model' }
            default          { '' }
        }
    }
    method manifest(--> Hash) {
        return %!fake-manifest if %!fake-manifest;
        %(
            providers  => [],
            access     => 'none',
            sets-model => False,
            efforts    => [],
            reports    => %( usd => False, tokens => False ),
            spend-cap  => False,
        )
    }
    # a procedure's steps are run here, and no model is called
    method sends-nowhere(--> Bool) { !%!fake-manifest }
    method detect(--> Detection) { Detection.new(:available, :version<built-in>) }
    method enforcement(--> Hash) { %( features().map({ $_ => True }) ) }
    #| Deterministic steps have no model, so there is no tool call, write or
    #| turn end of a model's to intercept: every control is none unless a
    #| fake stands in for a harness and says otherwise.
    method controls(--> Hash) { %!fake-controls }

    # A fake stands in for a harness in tests: it keeps its wiring in a
    # file of its own and supports exactly the controls it was given.
    method wiring-path(--> Str) { %!fake-controls ?? '.fake-harness.json' !! '' }
    method can-register-hooks(--> Bool) { False }
    method install-controller(IO::Path $workspace, Str $self, Str $controller, @controls --> Str) {
        die "{self.name} has no hook mechanism 321 can install into\n" unless %!fake-controls;
        die "the fake harness refused the wiring\n" if $!fake-install-fails;
        my $f = $workspace.add('.fake-harness.json');
        my %w = $f.e ?? %(parse-json($f.slurp)) !! %();
        my @have = @(%w{$controller} // []);
        my @want = @controls.grep({ control-strength(%!fake-controls, $_) ne STRENGTH-NONE }).sort;
        return 'unchanged' if @have.sort.join(',') eq @want.join(',') && $f.e;
        %w{$controller} = [ |@want ];
        $f.spurt(encode-json(%w));
        @have ?? 'updated' !! 'installed';
    }
    method remove-controller(IO::Path $workspace, Str $controller --> Str) {
        my $f = $workspace.add('.fake-harness.json');
        return 'unchanged' unless $f.e;
        my %w = %(parse-json($f.slurp));
        return 'unchanged' unless %w{$controller}:exists;
        %w{$controller}:delete;
        $f.spurt(encode-json(%w));
        'removed';
    }
    method verify-controller(IO::Path $workspace, Str $controller, @controls --> Hash) {
        my $f = $workspace.add('.fake-harness.json');
        my %w = $f.e ?? %(parse-json($f.slurp)) !! %();
        my @have = @(%w{$controller} // []);
        %( @controls.map({ $_ => (is-in($_, @have) ?? 'installed' !! 'missing') }) );
    }

    #| The bound tools, for `321 doctor`.
    method bindings(--> List) {
        my @out;
        for registry-names(%!tools) -> $name {
            my $t = %!tools{$name};
            my $state = $t ~~ DP ?? self!how-the-engine-is-bound($t) !! 'bound';
            my @ops = $t.ops.map({ "{.name} ({.capability})" });
            @out.push("$name: $state; operations: {@ops.join(', ')}");
        }
        @out.List;
    }

    #| The deployment engine: where it is, and whether it may execute.
    method !how-the-engine-is-bound($t) {
        my $state = $t.bound ?? $t.bin !! 'not configured (set DP_BIN to the engine\'s explicit entry point)';
        if $t.exec ~~ EngineExecutor {
            return $state ~ "; execute ENABLED on {$t.exec.allowed-targets.join(', ')} (DP_EXECUTE)";
        }
        return $state ~ '; execute unavailable' unless $t.exec.defined;
        $state;
    }

    #| The steps to take (the package's procedure, the script a test gave,
    #| or the stand-in's own), and a clean slate to take them on.
    method !steps-in-hand(Cancel $cancel, Spec $spec, Control $ctl --> StepsInHand) {
        my (@steps, $name);
        if $spec.procedure.defined { @steps = @($spec.procedure<steps>); $name = $spec.procedure<name> }
        elsif $!script.defined { @steps = @$!script }
        else { @steps = default-script($spec.package) }
        # .Str: a constant bound into an rw attribute is read-only under Raku++
        my $out = Outcome.new(:status(STATUS-COMPLETED.Str), :end-reason<completed>, :summary('procedure completed'));
        $out.summary = "procedure $name completed" if $name;
        my $declared = @($spec.package<completion><conditions> // []).elems;
        my @conds = (^$declared).map({ %( met => False, proof => '' ) });
        my %grants = $spec.grants.map({ $_ => True });
        StepsInHand.new(:$cancel, :$spec, :$ctl, :@steps, :$out, :@conds, :%grants);
    }

    #| Before each step: a stop, what a person has said meanwhile, and the turn limit.
    #| Gives the outcome where the run ends here.
    method !before-a-step($hand --> Outcome) {
        return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) if $hand.cancel.done;
        my ($n, $ok) = self!drain-directives($hand.cancel, $hand.ctl, False);
        return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) unless $ok;
        $hand.arrived += $n;
        $hand.turns++;
        if ($hand.spec.limits<maxTurns> // 0) > 0 && $hand.turns > $hand.spec.limits<maxTurns> {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'turn_limit';
            $hand.out.stop = %(
                reason  => FEAT-TURN-LIMIT,
                limit   => $hand.spec.limits<maxTurns>,
                reached => $hand.turns - 1,
            );
            $hand.out.errors.push("turn limit {$hand.spec.limits<maxTurns>} reached");
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        Outcome;
    }

    #| One step, by its kind.  Gives the outcome where the step ended the run.
    method !take-a-step($hand, %step --> Outcome) {
        given %step<kind> {
            when 'emit'               { return self!say-a-thing($hand, %step) }
            when 'read' | 'shell'     { return self!report-a-tool-call($hand, %step) }
            when 'sleep'              { return self!sleep-a-while($hand, %step) }
            when 'await_directive'    { return self!await-a-directive($hand, %step) }
            when 'write'              { return self!write-a-file($hand, %step) }
            when 'assert'             { return self!assert-a-condition($hand, %step) }
            when 'blocked'            { return self!stop-to-ask($hand, %step) }
            when 'no_change'          { return self!find-nothing-to-change($hand, %step) }
            when 'fail'               { return self!fail-here($hand, %step) }
            when 'tool'               { return self!use-a-tool($hand, %step) }
            when 'external_action'    { return self!act-outside($hand, %step) }
            default { return failed($hand.out, $hand.conds, "unknown step kind \"{%step<kind>}\"") }
        }
    }

    #| A word of progress.
    method !say-a-thing($hand, %step --> Outcome) {
        $hand.ctl.emit.(EVENT-PROGRESS, %( text => %step<text> ));
        Outcome;
    }

    #| A stand-in's tool call, reported as a harness reports
    #| one: a file of a skill it was given (`skill`, `path`),
    #| or any path or command as it stands
    method !report-a-tool-call($hand, %step --> Outcome) {
        my $sk = $hand.spec.skills.first({ (.<id> // '') eq (%step<skill> // '') });
        my $at = $sk ?? $sk<dir>.IO.add(%step<path> // 'SKILL.md').Str !! (%step<path> // '').Str;
        my $reads = %step<kind> eq 'read';
        my %input = $reads ?? %( file_path => $at ) !! %( command => (%step<command> // "sh $at").Str );
        # what it is on: the file where there is one, else the command's first line
        my $target = $at ne '' ?? $at.IO.basename !! (%input<command> // '').lines.head // '';
        my $tool = (%step<tool> // ($reads ?? 'Read' !! 'Bash')).Str;
        $hand.ctl.emit.(EVENT-TOOL-CALL, %( :$tool, :$target ));
        $hand.ctl.saw-tool.($tool, %input);
        Outcome;
    }

    #| Wait, unless the run is stopped first.
    method !sleep-a-while($hand, %step --> Outcome) {
        my $d = (try parse-duration(%step<duration>)) // 0;
        return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) unless $hand.cancel.sleep($d);
        Outcome;
    }

    #| Wait for a word from a person: one that came already, or the next.
    method !await-a-directive($hand, %step --> Outcome) {
        if $hand.arrived > 0 { $hand.arrived-- }
        else {
            my ($, $ok2) = self!drain-directives($hand.cancel, $hand.ctl, True);
            return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) unless $ok2;
        }
        Outcome;
    }

    #| Write a file in the workspace, where the run is granted that and the path stays inside it.
    method !write-a-file($hand, %step --> Outcome) {
        unless $hand.grants{CAP-REPO-WRITE} || $hand.grants{CAP-FILES-WRITE} {
            $hand.out.denials.push('write ' ~ %step<path>);
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'denied';
            $hand.out.errors.push("write to {%step<path>} is not granted");
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        if $hand.spec.workspace eq '' {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'no_workspace';
            $hand.out.errors.push('write requires a workspace');
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        my $full = try inside-workspace($hand.spec.workspace, %step<path>);
        if $! {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'denied';
            $hand.out.errors.push($!.message);
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        try { mkdir-p($full.parent); $full.spurt(%step<content>) };
        return failed($hand.out, $hand.conds, $!.message) if $!;
        $hand.touched = True;
        $hand.ctl.emit.(EVENT-TOOL-RESULT, %( tool => 'write', path => %step<path> ));
        Outcome;
    }

    #| Say whether one done condition is met, and the proof.
    method !assert-a-condition($hand, %step --> Outcome) {
        my $i = %step<condition>;
        $hand.conds[$i - 1] = %( met => so %step<met>, proof => %step<proof> ) if 1 <= $i <= $hand.conds;
        Outcome;
    }

    #| Stop here with a question.
    method !stop-to-ask($hand, %step --> Outcome) {
        $hand.out.status = STATUS-BLOCKED; $hand.out.end-reason = 'blocked';
        $hand.out.blocked-on = %step<question>;
        $hand.out.summary = 'stopped to ask: ' ~ %step<question>;
        return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| End having found nothing to change.
    method !find-nothing-to-change($hand, %step --> Outcome) {
        $hand.out.status = STATUS-NO-CHANGE; $hand.out.end-reason = 'no_change';
        $hand.out.summary = %step<text> if %step<text> ne '';
        return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| End as failed, with the reason.
    method !fail-here($hand, %step --> Outcome) {
        $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'failed';
        $hand.out.errors.push(%step<text>);
        return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| Reach a bound program; it may end the run.
    method !use-a-tool($hand, %step --> Outcome) {
        my ($done, $stopped) = self!run-tool($hand.cancel, $hand.spec, $hand.ctl, %step, $hand.out);
        if $done {
            return self!stopped($hand.out, $hand.conds, $hand.touched, $hand.turns) if $stopped;
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        Outcome;
    }

    #| An action outside the run: only through the approval gate, and only as approved.
    method !act-outside($hand, %step --> Outcome) {
        without $hand.ctl.approval {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'denied';
            $hand.out.errors.push('external action with no approval gate');
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        my ($check, $err) = $hand.ctl.approval.(%step<action>, %step<target>, %step<params>);
        $hand.out.approval-check = $check;
        with $err {
            $hand.out.status = STATUS-FAILED; $hand.out.end-reason = 'approval_mismatch';
            $hand.out.denials.push('external_action ' ~ %step<action>);
            $hand.out.errors.push($err);
            return finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
        }
        $hand.out.external-action = doc('ExternalAction',
            proposalRef => $hand.spec.package<approval><proposalRef>,
            approvalRef => $hand.spec.package<approval><approvalRef>,
            action      => %step<action>,
            target      => %step<target>,
            params      => %step<params>,
            performedAt => now-stamp(),
            result      => 'recorded by the procedure executor',
        );
        $hand.ctl.emit.(EVENT-TOOL-RESULT, %(
            tool   => 'external_action',
            action => %step<action>,
            target => %step<target>,
        ));
        Outcome;
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $hand = self!steps-in-hand($cancel, $spec, $ctl);
        for $hand.steps -> %step {
            with self!before-a-step($hand) { return $_ }
            with self!take-a-step($hand, %step) { return $_ }
        }
        finish($hand.out, $hand.conds, $hand.touched, $hand.turns);
    }

    #| Apply live directives and report how many were handled.  With
    #| block set it waits for exactly one.  A pause holds here until
    #| resume or cancellation; instructions received while paused are
    #| applied as they arrive but do not count as arrivals for await.
    #| Returns (count, ok); ok False means cancelled.
    method !drain-directives(Cancel $cancel, Control $ctl, Bool $block --> List) {
        my $box = $ctl.directives;
        without $box {
            return (0, False) if $block && !$cancel.wait-for($cancel.promise) || $block;
            return (0, True);
        }
        if $block {
            my $d = $box.receive(:$cancel);
            return (0, False) without $d;
            return (1, self!handle-a-directive($d, $box, $cancel, $ctl));
        }
        my $n = 0;
        loop {
            return ($n, False) if $cancel.done;
            my $d = $box.poll;
            return ($n, True) without $d;
            $n++;
            return ($n, False) unless self!handle-a-directive($d, $box, $cancel, $ctl);
        }
    }

    #| One directive, as it comes.  False only where a pause ended with the
    #| run stopped, or the mailbox closed, instead of a resume.
    method !handle-a-directive(%d, $box, Cancel $cancel, Control $ctl --> Bool) {
        given %d<kind> {
            when DIRECTIVE-PAUSE                     { return self!hold-while-paused(%d, $box, $cancel, $ctl) }
            when DIRECTIVE-RESUME                    { $ctl.rejected.(%d<directiveId>, 'not paused') }
            when DIRECTIVE-CLARIFY | DIRECTIVE-STEER { self!pass-on-an-instruction(%d, $ctl) }
            default { $ctl.rejected.(%d<directiveId>, 'unsupported live directive ' ~ %d<kind>) }
        }
        True;
    }

    #| Paused: hold here, taking each word as it comes, until a resume
    #| (True), or until the run is stopped or the mailbox closed (False).
    method !hold-while-paused(%d, $box, Cancel $cancel, Control $ctl --> Bool) {
        $ctl.emit.(EVENT-PAUSED, %( directiveId => %d<directiveId> ));
        $ctl.applied.(%d<directiveId>);
        loop {
            my $r = $box.receive(:$cancel);
            # cancelled or closed
            return False without $r;
            return True if self!resumed-by($r, $ctl);
        }
    }

    #| One word while paused: a resume ends the pause; a second pause is
    #| refused; anything else is passed on as an instruction, and counts
    #| as no arrival.
    method !resumed-by($r, Control $ctl --> Bool) {
        given $r<kind> {
            when DIRECTIVE-RESUME {
                $ctl.applied.($r<directiveId>);
                $ctl.emit.(EVENT-RESUMED, %( directiveId => $r<directiveId> ));
                return True;
            }
            when DIRECTIVE-PAUSE { $ctl.rejected.($r<directiveId>, 'already paused') }
            default              { self!pass-on-an-instruction($r, $ctl) }
        }
        False;
    }

    #| A word from a person, passed on to the run as an instruction.
    method !pass-on-an-instruction($d, Control $ctl) {
        $ctl.emit.(EVENT-PROGRESS, %( instruction => $d<payload><text>, directiveId => $d<directiveId> ));
        $ctl.applied.($d<directiveId>);
    }

    method !stopped(Outcome $out, @conds, Bool $touched, Int $turns --> Outcome) {
        $out.cost<basis> = COST-NONE;
        $out.status = STATUS-STOPPED;
        $out.end-reason = 'cancelled';
        $out.summary = 'stopped before the procedure finished';
        finish($out, @conds, $touched, $turns);
    }

    # A `tool` step reaches an externally bound program through the
    # bounded tool interface.  The runtime checks the grant the OPERATION
    # needs (never the tool as a whole), substitutes the procedure's
    # captures into the declared parameters, and lets the tool validate
    # them and build its own argument vector.  Returns (done, stopped).
    method !run-tool(Cancel $cancel, Spec $spec, Control $ctl, %step, Outcome $out --> List) {
        my $t = %!tools{%step<tool>};
        return self!tool-failed($out, 'tool_unavailable', "tool \"{%step<tool>}\" is not bound in this runtime")
            without $t;
        my $op = $t.op-of(%step<op>);
        without $op {
            return self!tool-failed($out, 'unsupported_operation',
                "tool \"{%step<tool>}\" has no operation \"{%step<op>}\"");
        }

        my $granted = is-in($op.capability, $spec.grants);
        # An operation this build never performs ends the procedure here,
        # whatever the grants: nothing runs, the call is recorded as not
        # performed, and the answer says both facts.
        return self!never-performed($ctl, %step, $op, $granted, $out) if $op.unavailable ne '';
        unless $granted {
            $out.denials.push(%step<tool> ~ '.' ~ %step<op>);
            return self!tool-failed($out, 'denied',
                "{%step<tool>} {%step<op>} needs {$op.capability}, which is not granted");
        }

        # THE EXECUTION BOUNDARY.  A mutating operation with an executor
        # bound is performed only under an approval that names exactly
        # this plan, checked against a fresh observation taken by the
        # preceding plan step.
        if $op.mutates && $t.can('executor') && $t.executor.defined {
            return self!run-boundary($spec, $ctl, %step, $op, $t.executor, $out);
        }
        self!call-the-tool($cancel, $spec, $ctl, %step, $t, $op, $out);
    }

    #| A tool step that failed, for the reason given: the run ends there.
    method !tool-failed(Outcome $out, Str $reason, Str $msg --> List) {
        $out.status = STATUS-FAILED; $out.end-reason = $reason; $out.summary = $msg;
        $out.errors.push($msg);
        (True, False);
    }

    #| An operation this build never performs: the call is recorded as not
    #| performed, and the run stops there, saying why and whether it was
    #| granted either.
    method !never-performed(Control $ctl, %step, Op $op, $granted, Outcome $out --> List) {
        $out.tool-calls.push(doc('ToolCall',
            tool        => %step<tool>,
            op          => %step<op>,
            capability  => $op.capability,
            ok          => False,
            exitCode    => -1,
            unavailable => $op.unavailable,
        ));
        $ctl.emit.(EVENT-TOOL-RESULT, %(
            tool        => %step<tool>,
            op          => %step<op>,
            ok          => False,
            exitCode    => -1,
            unavailable => $op.unavailable,
        ));
        $out.status = STATUS-BLOCKED; $out.end-reason = 'execution_unavailable';
        $out.blocked-on = $op.unavailable;
        $out.blocked-on ~= "; {$op.capability} is not granted either" unless $granted;
        $out.blocked-on ~= " ({self!which-proposal($out.proposal)})" with $out.proposal;
        $out.summary = 'prepared, not executed: ' ~ $op.unavailable;
        (True, False);
    }

    #| A proposal as a person can find it again: its id and its digest.
    method !which-proposal($proposal --> Str) {
        "proposal {$proposal<proposalId>}, digest {$proposal<proposalDigest>}";
    }

    #| The call itself: the procedure's captures put into its parameters,
    #| the tool run, and what it did recorded and read.
    method !call-the-tool(Cancel $cancel, Spec $spec, Control $ctl, %step, $t, $op, Outcome $out --> List) {
        my %params = self!params-with-captures(%step<params> // {}, $spec.captures);
        $ctl.emit.(EVENT-TOOL-CALL, %(
            tool       => %step<tool>,
            op         => %step<op>,
            params     => %params,
            capability => $op.capability,
        ));

        my $res = try $t.run($cancel, %step<op>, %params);
        my %call = doc('ToolCall',
            tool       => %step<tool>,
            op         => %step<op>,
            capability => $op.capability,
            params     => %params,
        );
        return self!refused-call($cancel, %call, $!, $out) if $!;
        self!record-the-call($ctl, %step, %call, $res, $out);

        return (True, True) if $cancel.done;
        return self!not-executed($out, $res.unavailable) if $res.unavailable ne '';
        my $problem = self!what-is-wrong-with-the-answer(%step<op>, $res);
        return self!tool-failed($out, 'engine_error', $problem) if $problem ne '';
        return (True, False) if %step<op> eq 'plan' && !self!take-the-plan(%call, $res, $spec, $ctl, $out);
        $out.summary = %call<summary>;
        (False, False);
    }

    #| A tool step's parameters with the procedure's captures put in; one
    #| that comes out empty is left out.
    method !params-with-captures($given, %captures --> Hash) {
        my %params;
        for $given.kv -> $k, $v {
            my $val = substitute($v ~~ Str ?? $v !! '', %captures);
            %params{$k} = $val if $val ne '';
        }
        %params;
    }

    #| A refused call: nothing ran.  The refusal is the whole answer,
    #| unless the run was stopped meanwhile.
    method !refused-call(Cancel $cancel, %call, $refusal, Outcome $out --> List) {
        my $msg = $refusal.message;
        %call<ok> = False; %call<exitCode> = -1;
        $out.tool-calls.push(%call);
        return (True, True) if $cancel.done && !$cancel.deadline-exceeded;
        my $not-bound = $msg.contains('not configured') || $msg.contains('not bound');
        return self!tool-failed($out, 'tool_unavailable', $msg) if $not-bound;
        self!tool-failed($out, 'invalid_parameters', $msg);
    }

    #| What the call did, on its record and to whoever is watching.
    method !record-the-call(Control $ctl, %step, %call, $res, Outcome $out) {
        %call<argv> = [ |$res.argv ];
        %call<ok> = $res.ok; %call<exitCode> = $res.exit-code;
        %call<durationMs> = ($res.duration * 1000).Int;
        %call<unavailable> = $res.unavailable;
        %call<outputSha256> = $res.output-digest;
        %call<summary> = summarise(%step<op>, $res.data);
        $out.tool-calls.push(%call);
        $ctl.emit.(EVENT-TOOL-RESULT, %(
            tool      => %step<tool>,
            op        => %step<op>,
            ok        => $res.ok,
            exitCode  => $res.exit-code,
            argv      => [ |$res.argv ],
            output    => cap-tail($res.output, 4000),
            truncated => $res.truncated,
        ));
    }

    #| The engine prepared the work and did not execute it, and says why.
    method !not-executed(Outcome $out, $why --> List) {
        $out.status = STATUS-BLOCKED; $out.end-reason = 'execution_unavailable';
        $out.blocked-on = $why;
        $out.blocked-on ~= " ({self!which-proposal($out.proposal)})" with $out.proposal;
        $out.summary = 'prepared, not executed: ' ~ $why;
        (True, False);
    }

    #| Why the engine's answer to this operation will not do, or '' when it
    #| will: a plan needs its document; a status must succeed and give
    #| one; anything else must succeed.
    method !what-is-wrong-with-the-answer($op, $res --> Str) {
        my $said = cap-tail($res.output, 1000);
        given $op {
            when 'plan' {
                return 'the engine returned no plan document: ' ~ $said without $res.data;
            }
            when 'status' {
                return 'status failed: ' ~ $said unless $res.ok;
                return 'the engine returned no status document: ' ~ $said without $res.data;
            }
            default {
                return $op ~ ' failed: ' ~ $said unless $res.ok;
            }
        }
        '';
    }

    #| The engine's plan, kept as the proposal and said.  False where the
    #| engine could not plan: the run stops there with its question.
    method !take-the-plan(%call, $res, Spec $spec, Control $ctl, Outcome $out --> Bool) {
        my %prop = build-proposal($spec, $res.data);
        $out.proposal = %prop;
        $ctl.emit.(EVENT-PROGRESS, %(
            text           => "proposal {%prop<proposalId>} ({%prop<status>}): {%call<summary>}",
            proposalId     => %prop<proposalId>,
            proposalDigest => %prop<proposalDigest>,
        ));
        return True if %prop<status> eq 'planned';
        $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked';
        $out.blocked-on = %prop<question>;
        $out.summary = 'no plan: ' ~ %prop<question>;
        False;
    }

    method !run-boundary(Spec $spec, Control $ctl, %step, Op $op, $ex, Outcome $out --> List) {
        my %call = doc('ToolCall',
            tool       => %step<tool>,
            op         => %step<op>,
            capability => $op.capability,
            ok         => False,
            exitCode   => -1,
        );
        my $approval = $spec.package<approval>;
        return self!no-approval(%call, $out) if !$approval.defined || !$approval<proposal>.defined;
        my $approved = $approval<proposal>;
        my $fresh = $out.proposal;
        return self!no-fresh-plan(%call, $out) without $fresh;
        my %check = doc('ApprovalCheck', paramsHashMatched => params-hash($approval<params>) eq $approval<paramsHash>);
        my $err = self!plan-mismatch($fresh, $approved);
        # the target already carries the approved revision: there is
        # nothing to deploy.  Said as what it is, a no-op, not as a
        # refusal to retry; nothing executes, and the approval stands
        my $want = self!approved-revision($approved);
        if !$err.defined && $want ne '' && self!deployed-revision($fresh) eq $want {
            return self!already-there(%check, $approved, $want, $out);
        }
        my ($result, $failed) = '', Any;
        ($result, $failed, $err) = self!deploy-under-approval($ctl, $approved, $approval, $fresh, $ex) without $err;
        return self!refused-at-the-boundary(%check, %call, $approved, $err, $out) with $err;
        %check<operationMatched> = True;
        %check<detail> = "the fresh plan matches the approved proposal {$approved<proposalId>} "
            ~ "and the approval {$approval<approvalRef>}";
        $out.approval-check = %check;
        my $deployment = Deployment.new(:%step, :%call, :$approval, :$approved, :executor($ex), :$ctl, :$out);
        return $deployment.failed($failed) with $failed;
        $deployment.performed($result);
    }

    #| No approval bound to a proposal: nothing executes, and the run
    #| waits for a person's.
    method !no-approval(%call, Outcome $out --> List) {
        %call<unavailable> = 'no approval bound to a proposal is attached to this package';
        $out.tool-calls.push(%call);
        $out.status = STATUS-BLOCKED; $out.end-reason = 'approval_required';
        $out.blocked-on = "executing needs a person's approval bound to a deployment proposal; "
            ~ "none is attached to this package";
        $out.blocked-on ~= " (a fresh plan was prepared: {self!which-proposal($out.proposal)})" with $out.proposal;
        $out.summary = 'prepared, not executed: no approval';
        (True, False);
    }

    #| No plan of the same target was taken just before: nothing executes.
    method !no-fresh-plan(%call, Outcome $out --> List) {
        %call<unavailable> = 'no fresh plan preceded the execution';
        $out.tool-calls.push(%call);
        $out.status = STATUS-FAILED; $out.end-reason = 'no_fresh_plan';
        $out.errors.push('execution needs a fresh plan of the same target immediately before it');
        (True, False);
    }

    #| Why the fresh plan is not of what was approved, or Str:U when it is.
    method !plan-mismatch($fresh, $approved) {
        return Str if $fresh<service> eq $approved<service> && $fresh<target> eq $approved<target>;
        "the fresh plan is for {$fresh<service> ~ '@' ~ $fresh<target>}, "
            ~ "the approval for {$approved<service> ~ '@' ~ $approved<target>}";
    }

    #| The revision the approval names, or '' when it names none.
    method !approved-revision($approved --> Str) {
        my $want = ($approved<revision> // {})<sha>;
        $want ~~ Str ?? $want !! '';
    }

    #| The revision the fresh plan saw on the target, or '' when it saw none.
    method !deployed-revision($fresh --> Str) {
        my $at = ($fresh<observed> // {})<deployedRevision>;
        $at ~~ Str ?? $at !! '';
    }

    #| The target already carries the approved revision: nothing to do.
    method !already-there(%check, $approved, Str $want, Outcome $out --> List) {
        my $where = $approved<service> ~ '@' ~ $approved<target>;
        %check<operationMatched> = False;
        %check<detail> = "$where is already at {$want.substr(0, 7)}; nothing to deploy";
        $out.approval-check = %check;
        $out.status = STATUS-NO-CHANGE; $out.end-reason = 'already_deployed';
        $out.summary = "$where is already at {$want.substr(0, 7)}; nothing to do";
        (True, False);
    }

    #| The deployment itself, through the engine's gate: (what it said,
    #| how it failed where it ran and did not succeed, why it was refused).
    method !deploy-under-approval(Control $ctl, $approved, $approval, $fresh, $ex --> List) {
        # the long step, and a silent one: say it has begun
        $ctl.emit.(EVENT-PROGRESS, %(
            notice => "checking the approval, then deploying {$approved<service>} to {$approved<target>}",
        ));
        my $result = try gate($approved, $approval, state-from($fresh, $approved), $ex);
        # the engine ran and did not succeed: attempted, not refused
        return ($result, $!, Str) if $! ~~ X::Do321::EngineFailed;
        return ($result, Any, $!.message) if $!;
        ($result, Any, Str);
    }

    #| The approval does not hold for this plan: refused, and nothing executed.
    method !refused-at-the-boundary(%check, %call, $approved, $err, Outcome $out --> List) {
        %check<operationMatched> = False; %check<detail> = $err;
        $out.approval-check = %check;
        $out.denials.push('execute ' ~ $approved<service> ~ '@' ~ $approved<target>);
        %call<unavailable> = 'refused: ' ~ $err;
        $out.tool-calls.push(%call);
        $out.status = STATUS-FAILED; $out.end-reason = 'approval_mismatch';
        $out.errors.push('approval: ' ~ $err);
        $out.summary = 'not executed: ' ~ $err;
        (True, False);
    }
}

#| What the fake adapter does with no script: it asserts every condition
#| met with a labelled proof and completes.
sub default-script(%wp --> List) {
    my @steps = %( kind => 'emit', text => 'fake adapter: starting' ),;
    for @(%wp<completion><conditions> // []).kv -> $i, $ {
        @steps.push(%(
            kind      => 'assert',
            condition => $i + 1,
            met       => True,
            proof     => 'fake adapter: asserted without evidence',
        ));
    }
    @steps.List;
}

sub finish(Outcome $out, @conds, Bool $touched, Int $turns --> Outcome) {
    $out.conditions = @conds;
    $out.cost<turns> = $turns;
    $out.cost<basis> = COST-NONE;      # deterministic: no model was used
    if !$touched && $out.status eq STATUS-COMPLETED && !$out.external-action.defined && all-met(@conds) && @conds == 0 {
        $out.summary = ($out.summary ~ ' (no conditions were declared)').trim;
    }
    $out;
}

sub failed(Outcome $out, @conds, Str $err --> Outcome) {
    $out.status = STATUS-FAILED; $out.end-reason = 'failed';
    $out.errors.push($err);
    $out.conditions = @conds;
    $out;
}

#| The engine's plan document wrapped as a deployment-proposal.v1, the
#| engine-owned sections carried verbatim.
sub build-proposal(Spec $spec, %data --> Hash) is export {
    my sub str($m, Str $k) { my $v = $m ~~ Associative ?? $m{$k} !! Any; $v ~~ Str ?? $v !! '' }
    my sub obj(Str $k) { my $v = %data{$k}; $v ~~ Associative ?? %($v) !! Any }
    my sub arr(Str $k) { my $v = %data{$k}; $v ~~ Positional ?? [ |@$v ] !! Any }
    my sub strs(Str $k) { [ |(@(%data{$k} ~~ Positional ?? %data{$k} !! []).grep(Str)) ] }
    my $svc = obj('service');
    my %p = doc('DeploymentProposal',
        schema              => SCHEMA-DEPLOYMENT-PROPOSAL,
        proposalId          => new-ulid(),
        packageId           => $spec.package<packageId>,
        supersedesPackageId => $spec.package<supersedesPackageId>,
        operation           => 'deploy',
        status              => str(%data, 'status'),
        question            => str(%data, 'question'),
        service             => str($svc, 'name'),
        target              => str($svc, 'target'),
        targetHost          => obj('targetHost'),
        repository          => obj('repository'),
        revision            => obj('revision'),
        manifest            => obj('manifest'),
        engine              => obj('engine'),
        observed            => obj('observed'),
        operations          => arr('operations'),
        checks              => arr('checks'),
        unperformed         => strs('unperformed'),
        blockers            => strs('blockers'),
        health              => obj('health'),
        rollback            => obj('rollback'),
        engineCommands      => arr('commands'),
        observedAt          => str(%data, 'observedAt'),
    );
    %p<agent> = agent-ref($spec.agent) with $spec.agent;
    %p<status> = 'blocked' if %p<status> eq '';
    %p<question> = 'the engine could not plan and gave no reason' if %p<status> eq 'blocked' && %p<question> eq '';
    %p<observedAt> = now-stamp() if %p<observedAt> eq '';
    %p<proposalDigest> = proposal-digest(%p);
    %p;
}

#| The agent a proposal was made for: its id, version and digest.
my sub agent-ref($agent --> Hash) {
    doc('AgentRef',
        id      => $agent.id,
        version => $agent.manifest<version>,
        digest  => $agent.digest,
    );
}

#| The steps of a procedure in hand: what the run was given, and how
#| far it has come.
my class StepsInHand {
    has Cancel $.cancel;
    has Spec $.spec;
    has Control $.ctl;
    has @.steps;
    has Outcome $.out;
    has @.conds;                    #= what has been said of each done condition so far
    has %.grants;
    has Bool $.touched is rw = False;   #= true once a file has been written
    has Int $.turns is rw = 0;
    has Int $.arrived is rw = 0;    #= words from a person that came and have not been waited for
}

#| A deployment through the execution boundary, its approval checked
#| against the fresh plan: how it ended, said on the receipt and to
#| whoever is watching.
my class Deployment {
    has %.step;
    has %.call;
    has $.approval;
    has $.approved;
    has $.executor;
    has Control $.ctl;
    has Outcome $.out;

    #| Executed, and it failed: the approval held, nothing was denied,
    #| and the attempt is on the receipt as an attempt.
    method failed($f --> List) {
        %!call<summary> = $f.message;
        $!out.tool-calls.push(%!call);
        $!out.external-action = self!as-an-action("{$f.message} (executor: {$!executor.name})",
            outcome    => 'failed',
            rolledBack => $f.rolled-back,
        );
        self!say-it-ended(False, $f.message);
        $!out.status = STATUS-FAILED; $!out.end-reason = 'deploy_failed';
        $!out.errors.push($f.message);
        $!out.summary = "executed under approval {$!approval<approvalRef>}, and it failed"
            ~ ($f.rolled-back ?? '; the engine rolled back to the earlier release' !! '; the engine said why, below');
        (True, False);
    }

    #| Executed under the approval, and done.
    method performed($result --> List) {
        %!call<ok> = True; %!call<exitCode> = 0; %!call<summary> = $result;
        $!out.tool-calls.push(%!call);
        $!out.external-action = self!as-an-action("$result (executor: {$!executor.name})", outcome => 'performed');
        self!say-it-ended(True, $result);
        $!out.summary = "executed under approval {$!approval<approvalRef>}: $result";
        (False, False);
    }

    #| The deployment as an action outside the run, for the receipt.
    method !as-an-action(Str $result, *%how --> Hash) {
        doc('ExternalAction',
            proposalRef => $!approval<proposalRef>,
            approvalRef => $!approval<approvalRef>,
            action      => 'deploy',
            target      => $!approved<service> ~ '@' ~ $!approved<target>,
            params      => $!approval<params>,
            performedAt => now-stamp(),
            result      => $result,
            |%how,
        );
    }

    #| The tool step's result, for whoever is watching.
    method !say-it-ended(Bool $ok, $result) {
        $!ctl.emit.(EVENT-TOOL-RESULT, %(
            tool     => %!step<tool>,
            op       => %!step<op>,
            ok       => $ok,
            executor => $!executor.name,
            result   => $result,
        ));
    }
}

#| The built-in procedure executor.
sub new-procedure(:%tools --> ProcedureAdapter) is export { ProcedureAdapter.new(:adapter-name<procedure>, :%tools) }

#| The deterministic fake adapter with an optional script.
sub new-fake($script = Any, :%controls, Bool :$install-fails = False, Str :$name = 'fake', :%manifest, :%skill-mode
              --> ProcedureAdapter) is export {
    ProcedureAdapter.new(
        :adapter-name($name),
        :$script,
        :fake-controls(%controls),
        :fake-install-fails($install-fails),
        :fake-manifest(%manifest),
        :fake-skill-mode(%skill-mode),
    );
}

# ------------------------------------------------------------ claude code

#| The tools of Claude Code's own browser integration, as Claude Code
#| 2.1.335 names them, in two lists: what a run granted browser.read is
#| given, to open a page and read it, and what browser.act adds, to
#| act on it.  The pointer and keyboard are one tool with the picture
#| of the page, so a run that only reads has the page's words and no
#| picture.  The page's JavaScript can do whatever a click can, so it
#| is among the acts.
constant CLAUDE-CHROME-READ-TOOLS is export = <
    tabs_context_mcp tabs_create_mcp tabs_close_mcp navigate read_page get_page_text find
    read_console_messages read_network_requests resize_window
>.map({ 'mcp__claude-in-chrome__' ~ $_ }).List;
constant CLAUDE-CHROME-ACT-TOOLS is export = <
    computer form_input javascript_tool
>.map({ 'mcp__claude-in-chrome__' ~ $_ }).List;
constant CLAUDE-CHROME-TOOLS is export = (|CLAUDE-CHROME-READ-TOOLS, |CLAUDE-CHROME-ACT-TOOLS).List;

#| Neutral grants onto Claude Code tool names.  It is the whole policy:
#| under dontAsk anything not listed is denied.
constant CLAUDE-CODE-TOOLS is export = %(
    CAP-REPO-READ,   ['Read', 'Glob', 'Grep'],
    CAP-FILES-READ,  ['Read', 'Glob', 'Grep'],
    CAP-REPO-WRITE,  ['Edit', 'Write'],
    CAP-FILES-WRITE, ['Edit', 'Write'],
    CAP-SHELL-RUN,   ['Bash'],
    CAP-NET-FETCH,   ['WebFetch', 'WebSearch'],
    # Claude in Chrome: its tools for one tab group of the person's
    # browser.  Left out on purpose: the two that send a file from this
    # machine to a site (file_upload, upload_image), which would carry
    # files out under a grant that is not about files; browser_batch,
    # which runs any of the others unlisted; the tools that choose
    # another browser; and the recorder, which captures the whole screen.
    CAP-BROWSER-READ, CLAUDE-CHROME-READ-TOOLS,
    CAP-BROWSER-ACT,  CLAUDE-CHROME-ACT-TOOLS,
);

#| The harness's own account of a run, read off its result object.
class Summary is export {
    has Str $.summary = '';
    has Str $.stop-reason = '';
    has Str $.terminal-reason = '';
    has Str $.subtype = '';
    has Bool $.is-error = False;
    has Str $.session-ref = '';
    has Numeric $.cost-usd = 0;
    has Int $.turns = 0;
    #| Tokens as the harness counted them, by kind; empty when it said nothing.
    has %.usage;
    has @.denials;
    has Bool $.blocked = False;
    has Str $.blocked-on = '';
    has @.errors;
    has Bool $.no-change = False;
    has @.conditions;
    has @.units;
    has %.needs;
}

sub str-of($v --> Str) { $v ~~ Str ?? $v !! '' }

#| Which limit a harness says it stopped at, from its own words for it;
#| Str:U when it names none.
sub limit-hit(Str $said --> Str) is export {
    return FEAT-TURN-LIMIT if $said ~~ /max_turns/;
    return FEAT-SPEND-LIMIT if $said ~~ /max_budget/;
    Str;
}

#| The tools the harness says it would not let the agent use, by name where it gives one.
sub denials-it-names($env --> Array) {
    my @denials;
    for @($env<permission_denials> // []) -> $d {
        if $d ~~ Str { @denials.push($d) }
        elsif $d ~~ Associative && $d<tool_name> ~~ Str && $d<tool_name> ne '' { @denials.push($d<tool_name>) }
        else { @denials.push(encode-json($d)) }
    }
    @denials;
}

#| Each kind of token, by 321's name for it and Claude Code's.
my constant TOKEN-KINDS = (
    input      => 'input_tokens',
    output     => 'output_tokens',
    cacheRead  => 'cache_read_input_tokens',
    cacheWrite => 'cache_creation_input_tokens',
);

#| The harness's own count of tokens, when its result carries one: what
#| went in, what came out, and what was read from or written to its cache.
sub tokens-it-counted($env --> Hash) {
    my %usage;
    return %usage unless $env<usage> ~~ Associative;
    for TOKEN-KINDS -> $p {
        my $v = $env<usage>{$p.value};
        %usage{$p.key} = $v.Int if $v ~~ Numeric;
    }
    %usage;
}

#| What the agent answered in the shape it was asked for, added to what
#| the result says: its own summary, whether it stopped to ask or found
#| nothing to change, each condition, a plan of work, and what it needs.
sub note-its-answer(%args, $o) {
    %args<summary> = $o<summary> if $o<summary> ~~ Str && $o<summary> ne '';
    %args<blocked> = str-of($o<status>) eq 'blocked';
    %args<blocked-on> = str-of($o<blocked_on>);
    %args<no-change> = str-of($o<status>) eq 'no_change';
    my @conditions = @($o<conditions> // []).grep(Associative);
    %args<conditions> = [ @conditions.map({ %( met => so $_<met>, proof => str-of($_<proof>) ) }) ];
    # a plan of work, from an agent that delegates: kept as it was given,
    # in the shape the receipt has room for, and nothing more
    %args<units> = [ @($o<units> // []).grep(Associative).map({ unit-as-given($_) }) ];
    %args<needs> = needs-of($o);
}

#| One unit of a delegating agent's plan, as it gave it.
sub unit-as-given($u --> Hash) {
    %(
        id      => str-of($u<id>),
        agent   => str-of($u<agent>),
        request => str-of($u<request>),
        |(($u<after> // []) ~~ Positional ?? (after => [ @($u<after>).grep(Str) ]) !! ()),
        |(str-of($u<reviews>) ne '' ?? (reviews => str-of($u<reviews>)) !! ()),
    );
}

#| A result object read out of one line; Summary:U for anything that is
#| not one.
sub parse-envelope(Str $line --> Summary) is export {
    my $env = try parse-json($line);
    return Summary if $! || $env !~~ Associative || $env<type> ne 'result';
    my @denials = denials-it-names($env);
    my %args =
        summary         => str-of($env<result>),
        stop-reason     => str-of($env<stop_reason>),
        terminal-reason => str-of($env<terminal_reason>),
        subtype         => str-of($env<subtype>),
        is-error        => so $env<is_error>,
        session-ref     => str-of($env<session_id>),
        cost-usd        => ($env<total_cost_usd> ~~ Numeric ?? $env<total_cost_usd> !! 0),
        turns           => ($env<num_turns> ~~ Numeric ?? $env<num_turns>.Int !! 0),
        denials         => @denials,
        errors          => [ |@($env<errors> // []).grep(Str) ];
    my %usage = tokens-it-counted($env);
    note-its-answer(%args, $env<structured_output>) if $env<structured_output> ~~ Associative;
    # The list attributes are passed from @ variables, not through %args: a
    # hash value is an item, and an item bound to an @ attribute is one
    # element (Rakudo and Raku++ 5.1 agree; 4.0.1 flattened it).
    my @d = @(%args<denials>:delete);
    my @e = @(%args<errors>:delete);
    my @c = @(%args<conditions>:delete // []);
    my @u = @(%args<units>:delete // []);
    my %n = (%args<needs>:delete) // %();
    Summary.new(|%args, :denials(@d), :errors(@e), :conditions(@c), :units(@u), :needs(%n), :%usage);
}

#| What an agent said it needs and was not given, from its result: the
#| names of capabilities and of skills.  Asking grants nothing: the
#| runtime says, on the receipt, what a person may do about each.
sub needs-of($doc --> Hash) is export {
    return %() unless $doc ~~ Associative && $doc<needs> ~~ Associative;
    my sub names($v) {
        return () unless $v ~~ Positional;
        @($v).grep(Str).map(*.trim).grep(/^ <[\w./-]> ** 1..80 $/).unique.List;
    }
    my @c = names($doc<needs><capabilities>);
    my @s = names($doc<needs><skills>);
    (@c || @s) ?? %( capabilities => @c, skills => @s ) !! %();
}

sub first-line(Str $s, Int $max --> Str) {
    my $l = $s.contains("\n") ?? $s.substr(0, $s.index("\n")) !! $s;
    $l.chars > $max ?? $l.substr(0, $max) ~ '…' !! $l;
}

sub tool-target($input --> Str) {
    return '' unless $input ~~ Associative;
    return $input<file_path>.IO.basename if $input<file_path> ~~ Str && $input<file_path> ne '';
    return first-line($input<command>, 60) if $input<command> ~~ Str && $input<command> ne '';
    return first-line($input<pattern>, 40) if $input<pattern> ~~ Str && $input<pattern> ne '';
    '';
}

#| Read the harness's event stream, one line at a time: writes a readable
#| transcript, emits tool events, and returns (envelope or Summary:U,
#| session id from the init event).
class StreamConsumer is export {
    has $.transcript;          # an IO::Handle or Any
    has Control $.ctl;
    has Summary $.envelope;
    has Str $.session = '';
    has Str $.model = '';      # the model the init event names, as Claude Code names it
    has @.said;                # the assistant's own text, in order
    has %!tool-names;          # tool_use id => tool name, to name a result

    method line(Str $line) {
        return if $line.trim eq '';
        with parse-envelope($line) { $!envelope = $_; return }
        my $ev = try parse-json($line);
        return if $! || $ev !~~ Associative;
        given str-of($ev<type>) {
            when 'system'           { self!note-where-it-starts($ev) }
            when 'rate_limit_event' { self!say-it-is-rate-limited }
            when 'user'             { self!note-the-tools-that-failed($ev) }
            when 'assistant'        { self!hear-what-it-says($ev) }
        }
    }

    #| Where the session starts: its id, to take it up again, and the model as the harness names it.
    method !note-where-it-starts($ev) {
        return unless str-of($ev<subtype>) eq 'init';
        $!session = $ev<session_id> if str-of($ev<session_id>) ne '';
        $!model = str-of($ev<model>);
    }

    method !say-it-is-rate-limited {
        self!say("  · rate limited, waiting");
        # the runtime's own note about the run, not the agent's words
        $!ctl.emit.(EVENT-PROGRESS, %( notice => 'rate limited, waiting' )) with $!ctl;
    }

    #| Tool results come back as the user's turn.  Only a failure
    #| is recorded: it is something 321 saw, not the agent's
    #| word.  A success is left out to keep the log small.
    method !note-the-tools-that-failed($ev) {
        my $msg = $ev<message>;
        for @(($msg ~~ Associative ?? $msg<content> !! []) // []) -> $c {
            next unless $c ~~ Associative && str-of($c<type>) eq 'tool_result' && $c<is_error>;
            self!note-a-tool-that-failed($c);
        }
    }

    #| One failure: which tool, and the first of what it said, kept short.
    method !note-a-tool-that-failed($c) {
        my $tool = %!tool-names{str-of($c<tool_use_id>)} // '';
        my $parts = $c<content> ~~ Positional ?? $c<content> !! [];
        my $text = $c<content> ~~ Str ?? $c<content>
            !! @($parts // []).grep(Associative).map({ str-of(.<text>) }).join("\n");
        $text = $text.trim.subst(/\s+/, ' ', :g);
        $text = $text.substr(0, 200) ~ '…' if $text.chars > 200;
        self!say('  · ' ~ ($tool || 'a tool') ~ ' failed' ~ ($text ne '' ?? ": {first-line($text, 100)}" !! ''));
        $!ctl.emit.(EVENT-TOOL-RESULT, %(
            tool  => $tool,
            ok    => False,
            error => $text,
        )) with $!ctl;
    }

    #| What the assistant says, a part at a time: a tool it calls, or its own words.
    method !hear-what-it-says($ev) {
        my $msg = $ev<message>;
        for @(($msg ~~ Associative ?? $msg<content> !! []) // []) -> $c {
            next unless $c ~~ Associative;
            self!hear-a-part($c);
        }
    }

    method !hear-a-part($c) {
        given str-of($c<type>) {
            when 'tool_use' { self!note-a-tool-call($c) }
            when 'text'     { self!note-its-words($c) }
        }
    }

    #| A tool it calls: named for the result that follows, and reported, unless it is only the shape of its answer.
    method !note-a-tool-call($c) {
        %!tool-names{str-of($c<id>)} = str-of($c<name>) if str-of($c<id>) ne '';
        return if str-of($c<name>) eq 'StructuredOutput';
        my $target = tool-target($c<input>);
        self!say('  · ' ~ (str-of($c<name>) ~ ' ' ~ $target).trim);
        $!ctl.emit.(EVENT-TOOL-CALL, %( tool => str-of($c<name>), target => $target )) with $!ctl;
        $!ctl.saw-tool.(str-of($c<name>), $c<input>) with $!ctl;
    }

    #| Its own words: kept in order, written to the transcript, and said as progress.
    method !note-its-words($c) {
        my $t = str-of($c<text>).trim;
        return if $t eq '';
        @!said.push($t);
        self!say($t);
        $!ctl.emit.(EVENT-PROGRESS, %( text => redact(cap-tail($t, 500)) )) with $!ctl;
    }

    method !say(Str $s) { with $!transcript { .say($s) } }
}

sub consume-stream(@lines, $transcript, Control $ctl --> List) is export {
    my $c = StreamConsumer.new(:$transcript, :$ctl);
    $c.line($_) for @lines;
    ($c.envelope, $c.session);
}

#| Drives the `claude` CLI in non-interactive print mode.
#|
#| What it enforces and how:
#|   tool_allowlist     --permission-mode dontAsk --allowedTools <mapped grants>
#|   structured_output  --json-schema; the result carries structured_output
#|   turn_limit         --max-turns
#|   spend_limit        --max-budget-usd
#|   timeout            the runner's cancellation plus SIGTERM
#|   event_stream       --output-format stream-json is read line by line
#|   session_continue   --resume <session id> on a later attempt
#|   graceful_stop      SIGTERM, then SIGKILL after a wait
#| What it does not enforce, and says so: repo_scope, network_deny,
#| live_steer, pause.
class ClaudeCode does Adapter is export {
    has Str $.binary = '';           # '' means "claude"; the CLI sets it from DO_321_CLAUDE_BINARY
    has Numeric $.kill-wait = 15;
    has $.stderr;                    # where the harness's stderr is teed; Any discards
    has $.transcript;                # readable transcript of the stream; Any discards
    has %.env;                       # replaces the environment when given (tests)

    method name(--> Str) { 'claude_code' }
    method label(--> Str) { 'Claude Code' }
    method standing(--> Str) { 'supported' }
    method seen-on-harness(--> Hash) {
        # t/51-live-claude repeats these on an installed harness
        %(
            FEAT-NO-STATE,     %( version => '2.1.334', on => '2026-12-02' ),
            FEAT-REPO-SCOPE,   %( version => '2.1.334', on => '2026-12-02' ),
            FEAT-NETWORK-DENY, %( version => '2.1.334', on => '2026-12-02' ),
        )
    }
    method manifest(--> Hash) {
        %(
            providers  => ['anthropic'],
            access     => 'harness',
            sets-model => True,
            efforts    => [<low medium high xhigh max>],
            reports    => %( usd => True, tokens => True ),
            spend-cap  => True,
        )
    }

    method !binary(--> Str) { $!binary ne '' ?? $!binary !! 'claude' }
    #| Where its binary is: a path as given, where it names a file, or
    #| else found on PATH.
    method !where-it-is {
        my $bin = self!binary;
        return on-path($bin) unless $bin.contains('/') || $bin.contains('\\');
        $bin.IO.f ?? $bin.IO !! IO::Path;
    }
    method executable(--> Str) {
        my $path = self!where-it-is;
        $path.defined ?? $path.Str !! '';
    }
    method command-name(--> Str) { 'claude' }
    method help-argv(--> List) { ('--help',) }
    method flags-used(--> List) {
        <--chrome --no-chrome --print --output-format --json-schema --model --effort --max-budget-usd --max-turns
         --permission-mode --resume --settings --verbose --no-session-persistence --setting-sources --strict-mcp-config>
    }

    method detect(--> Detection) {
        my $bin = self!binary;
        my $path = self!where-it-is;
        return Detection.new(:reason("$bin is not on PATH")) without $path;
        my $p = try run $path.Str, '--version', :out, :err;
        return Detection.new(:available, :version<unknown>) if $! || !$p.defined;
        my $out = $p.out.slurp(:close); $p.err.slurp(:close);
        return Detection.new(:available, :version<unknown>) unless $p.exitcode == 0;
        Detection.new(:available, :version($out.trim));
    }

    method enforcement(--> Hash) {
        %(
            FEAT-TOOL-ALLOWLIST,    True,
            FEAT-STRUCTURED-OUTPUT, True,
            FEAT-TURN-LIMIT,        True,
            FEAT-SPEND-LIMIT,       True,
            FEAT-TIMEOUT,           True,
            FEAT-EVENT-STREAM,      True,
            FEAT-SESSION-CONTINUE,  True,
            FEAT-GRACEFUL-STOP,     True,
            FEAT-NO-STATE,          True,
            FEAT-REPO-SCOPE,        True,
            FEAT-NETWORK-DENY,      True,
            FEAT-LIVE-STEER,        False,
            FEAT-PAUSE,             False,
        );
    }

    #| What Claude Code's sandbox for shell commands needs here, or ''
    #| when it can start.  Without it Claude Code says so and runs the
    #| command unconfined (seen on 2.1.334), so 321 looks for itself.
    #| DO_321_CLAUDE_SANDBOX=on|off says it outright, for tests.
    method sandbox-missing(--> Str) {
        my %e = %!env ?? %!env !! %*ENV;
        given (%e<DO_321_CLAUDE_SANDBOX> // '') {
            when 'on'  { return '' }
            when 'off' { return 'its sandbox is switched off here' }
        }
        return 'it has no sandbox on Windows' if $*DISTRO.is-win;
        return '' if $*KERNEL.name.lc eq 'darwin';
        my @need = <bwrap socat>.grep({ !on-path($_) });
        @need ?? "its sandbox needs {@need.join(' and ')}, not installed here" !! '';
    }
    method lacks(Str $feature --> Str) {
        $feature eq FEAT-REPO-SCOPE | FEAT-NETWORK-DENY ?? self.sandbox-missing !! '';
    }

    method native(--> Hash) {
        # a run through 321 granted browser.read alone opened a page in
        # the person's browser, read it and closed the tab, and its one
        # try at a click was refused; a run granted browser.act as well
        # clicked a link and read the page it reached
        %(
            CAP-BROWSER-READ, %(
                means => 'Claude in Chrome',
                how   => '--chrome',
                tools => CLAUDE-CHROME-READ-TOOLS,
                seen  => %( version => '2.1.336', on => '2026-12-03' ),
            ),
            CAP-BROWSER-ACT, %(
                means => 'Claude in Chrome',
                how   => '--chrome',
                tools => CLAUDE-CHROME-ACT-TOOLS,
                seen  => %( version => '2.1.336', on => '2026-12-03' ),
            ),
        )
    }
    #| Claude in Chrome needs the extension's messaging host registered
    #| with a browser, and a sign-in of the person's own: Claude Code
    #| keeps it off under an API key, whatever it is started with.
    #| DO_321_CLAUDE_CHROME=on|off says it outright, for tests.
    method native-here(Str $capability --> Str) {
        unless $capability eq CAP-BROWSER-READ | CAP-BROWSER-ACT {
            return 'not found: this harness has nothing of its own for it';
        }
        my %e = %!env ?? %!env !! %*ENV;
        given (%e<DO_321_CLAUDE_CHROME> // '') {
            when 'on'  { return '' }
            when 'off' { return 'not found: the Claude in Chrome extension is not registered with a browser here' }
        }
        return 'not supported on Windows Subsystem for Linux' if (%e<WSL_DISTRO_NAME> // '') ne '';
        my $host = 'com.anthropic.claude_code_browser_extension.json';
        my @dirs = self!where-browsers-keep-messaging-hosts;
        unless $*DISTRO.is-win || @dirs.first({ .add($host).f }) {
            return 'not found: the Claude in Chrome extension is not registered with a browser here '
                ~ '(run claude, then /chrome)';
        }
        if (%e<ANTHROPIC_API_KEY> // '') ne '' || (%e<ANTHROPIC_AUTH_TOKEN> // '') ne '' {
            return 'Claude Code keeps its browser off when it runs on an API key (ANTHROPIC_API_KEY is set); '
                ~ 'it needs the sign-in of /login';
        }
        '';
    }

    #| The directories where the browsers Claude in Chrome works with keep
    #| the messaging hosts they know, on this system; none are looked for
    #| on Windows.
    method !where-browsers-keep-messaging-hosts(--> List) {
        return () if $*DISTRO.is-win;
        if $*KERNEL.name.lc eq 'darwin' {
            my $support = $*HOME.add('Library/Application Support');
            my @browsers = 'Google/Chrome', 'Microsoft Edge', 'BraveSoftware/Brave-Browser', 'Chromium';
            return @browsers.map({ $support.add($_).add('NativeMessagingHosts') }).List;
        }
        my $config = $*HOME.add('.config');
        my @browsers = <google-chrome microsoft-edge BraveSoftware/Brave-Browser chromium>;
        @browsers.map({ $config.add($_).add('NativeMessagingHosts') }).List;
    }
    #| Every grant has a tool here; the browser's are its own, and are
    #| held to only where they can be used.
    method cannot-hold(@grants --> Str) {
        my $cap = (CAP-BROWSER-READ, CAP-BROWSER-ACT).first({ is-in($_, @grants) });
        return '' unless $cap;
        my $why = self.native-here($cap);
        return '' if $why eq '';
        "$cap is granted and its browser cannot be used here: {$why.subst(/^ 'not found: ' /, '')}";
    }

    #| The settings that hold one run, or an empty hash when none are
    #| called for.  The shell runs in Claude Code's sandbox, which must
    #| start or the run does not, and cannot be stepped out of.  Its
    #| network is closed unless the package opens it and the run is not
    #| confined.  A confined run reads the system's own directories, its
    #| workspace, its resources and what policy names, and nothing else of
    #| the machine; the file tools are held to the same directories.
    #| Claude Code reads files with a tool of its own and reports every
    #| call in its event stream, so a run that may read files is given a
    #| skill's folder and told its name and description alone; what it
    #| reads of the folder is seen.  A run granted no reading has no tool
    #| to read it with, and is given the skill whole.
    method skill-mode(@grants --> Hash) {
        unless is-in(CAP-REPO-READ, @grants) || is-in(CAP-FILES-READ, @grants) {
            return %(
                mode => SKILL-MODE-EAGER,
                why  => 'this run is granted nothing that reads files, so the skill is given whole at the start',
            );
        }
        %(
            mode  => SKILL-MODE-MANAGED,
            reads => ('Read',),
            runs  => ('Bash',),
            why   => "the skill's folder is laid out for the run and each read of it is seen "
                   ~ "in Claude Code's event stream",
        );
    }

    method sandbox-settings(Spec $spec, Str :$tmp = '' --> Hash) {
        my $shell = is-in(CAP-SHELL-RUN, $spec.grants);
        my $closed = effective-network($spec.package) ne NETWORK-OPEN;
        return %() unless $spec.confined || ($shell && $closed && self.sandbox-missing eq '');
        my %s;
        %s<sandbox> = self!its-sandbox($spec, $tmp) if $shell;
        if $spec.confined {
            %s<permissions> = %(
                blockReadsOutsideWorkingDirectories  => True,
                blockWritesOutsideWorkingDirectories => True,
            );
        }
        %s;
    }

    #| The sandbox its shell runs in: it must start, and cannot be stepped
    #| out of.  A confined run's files are held to what it was given, and
    #| a temporary directory of its own is writable.
    method !its-sandbox(Spec $spec, Str $tmp --> Hash) {
        my %fs = $spec.confined ?? self!confined-files($spec, $tmp) !! %();
        %fs<allowWrite> = [$tmp] if $tmp ne '';
        %(
            enabled                  => True,
            failIfUnavailable        => True,
            allowUnsandboxedCommands => False,
            |(%fs ?? (filesystem => %fs) !! ()),
        );
    }

    #| What a confined run's shell may read: the system's own directories,
    #| its workspace, its resources, what policy names, the folders of its
    #| skills and its temporary directory.  What it may not write: the
    #| resources it was not given to change, the skills' folders, and the
    #| workspace when writing is not granted.
    method !confined-files(Spec $spec, Str $tmp --> Hash) {
        my $write = is-in(CAP-REPO-WRITE, $spec.grants) || is-in(CAP-FILES-WRITE, $spec.grants);
        my @skill-dirs = $spec.skills.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED }).map({ .<dir>.Str });
        my @read-only = $spec.resources.grep({ (.<access> // '') ne 'write' || !$write });
        my %fs;
        %fs<denyRead> = ['/'];
        %fs<allowRead> = [
            |<usr bin sbin lib lib64 etc dev proc sys opt run>.map({ "/$_" }),
            |($spec.workspace ne '' ?? ($spec.workspace,) !! ()),
            |$spec.resources.map({ (.<path> // '').Str }).grep(* ne ''),
            |$spec.readable,
            |@skill-dirs,
            |($tmp ne '' ?? ($tmp,) !! ()),
        ].unique.Array;
        my @no-write = |@read-only.map({ (.<path> // '').Str }).grep(* ne ''),
            |@skill-dirs,
            |(!$write && $spec.workspace ne '' ?? ($spec.workspace,) !! ());
        %fs<denyWrite> = @no-write.Array if @no-write;
        %fs;
    }

    #| Claude Code runs hooks at a session's start, around every tool call
    #| and at a turn's end.  A hook before a tool call can refuse it, so
    #| writes, shell commands and any other action that is a tool call can
    #| be intercepted; a hook after one can only comment.  A commit is a
    #| shell command there, so it is caught as one and not at a commit hook
    #| of the harness's own.  Network use from inside a shell command is
    #| invisible to it.  A hook can ask the person at an interactive
    #| session to decide; a headless run has nobody to ask, which is what
    #| headless-controls reports.
    method controls(--> Hash) {
        # The context is told to the model at session start: text reaches it
        # and nothing can be refused there, so that control advises.  It is
        # never reported as interception.
        %( CTRL-AUTHORITATIVE-CONTEXT, STRENGTH-ADVISES, CTRL-PRE-ACTION, STRENGTH-ENFORCES,
           CTRL-PRE-TOOL, STRENGTH-ENFORCES, CTRL-FILESYSTEM-GUARD, STRENGTH-ENFORCES,
           CTRL-SHELL-GUARD, STRENGTH-ENFORCES, CTRL-POST-RUN, STRENGTH-ENFORCES,
           CTRL-HUMAN-APPROVAL, STRENGTH-ENFORCES,
           CTRL-POST-TOOL, STRENGTH-ADVISES, CTRL-POST-ACTION, STRENGTH-ADVISES,
           CTRL-NETWORK-GUARD, STRENGTH-NONE, CTRL-PRE-COMMIT, STRENGTH-NONE, CTRL-POST-COMMIT, STRENGTH-NONE );
    }
    method headless-controls(--> Hash) {
        my %c = self.controls;
        %c{CTRL-HUMAN-APPROVAL} = STRENGTH-NONE;
        %c;
    }
    method can-register-hooks(--> Bool) { True }

    method wiring-path(--> Str) { CLAUDE-SETTINGS }
    method install-controller(IO::Path $workspace, Str $self, Str $controller, @controls --> Str) {
        claude-install($workspace, $self, $controller, @controls);
    }
    method remove-controller(IO::Path $workspace, Str $controller --> Str) { claude-remove($workspace, $controller) }
    method verify-controller(IO::Path $workspace, Str $controller, @controls --> Hash) {
        claude-verify($workspace, $controller, @controls)
    }
    method translate-event(Str $control, %native --> Action) {
        my ($event) = claude-event($control);
        ($event // '') eq 'PreToolUse' || ($event // '') eq 'PostToolUse' ?? claude-action(%native) !! Action;
    }
    method answer(Str $control, Verdict $v, Bool :$headless = False, Str :$strength = STRENGTH-ENFORCES,
                  Str :$controller = 'the controller' --> List) {
        claude-answer($control, $v, :$headless, :$strength, :$controller)
    }
    method final-words(%native --> Str) { claude-last-words((%native<transcript_path> // '').Str) }
    method turn-wrote(%native --> Bool) { claude-turn-may-have-changed((%native<transcript_path> // '').Str) }
    method session-key(%native --> Str) {
        my $id = (%native<session_id> // '') ~~ Str ?? %native<session_id> // '' !! '';
        $id.subst(/ <-[A..Za..z0..9._-]> /, '', :g);
    }

    #| The way it is called, the tools it may use, its browser on or off, and the shape of its answer.
    method !how-it-is-asked(Spec $spec --> List) {
        my @tools = tool-names($spec.grants, CLAUDE-CODE-TOOLS);
        @tools.push('TodoWrite');
        # The prompt goes on stdin (see run): on the command line it is
        # readable by every user of the machine through the process list.
        my @args = '-p', '--output-format', 'stream-json', '--verbose',
            '--permission-mode', 'dontAsk', '--allowedTools', @tools.join(',');
        # Its browser is on only for a run granted it.  Off is said
        # outright: a person may have it on for every session of their
        # own, and that choice was not made for this run.
        my $browser = is-in(CAP-BROWSER-READ, $spec.grants) || is-in(CAP-BROWSER-ACT, $spec.grants);
        @args.push($browser ?? '--chrome' !! '--no-chrome');
        @args.push('--json-schema', $spec.output-schema) if $spec.output-schema ne '';
        @args.List;
    }

    #| The turns and the money it may spend, where the package limits them.
    method !its-limits(Spec $spec --> List) {
        my @args;
        @args.push('--max-turns', ($spec.limits<maxTurns> // 0).Str) if ($spec.limits<maxTurns> // 0) > 0;
        @args.push('--max-budget-usd', sprintf('%.2f', $spec.limits<maxUsd>)) if ($spec.limits<maxUsd> // 0) > 0;
        @args.List;
    }

    #| Nothing, where policy says so; else the session it goes on in.
    method !what-it-keeps(Spec $spec --> List) {
        my @args;
        if $spec.no-state {
            # nothing of the work is saved, and only what the repository
            # holds is loaded: not the person's instructions for every
            # project, their settings, or their MCP servers.  A session
            # that was never saved cannot be taken up again.
            @args.push('--no-session-persistence', '--setting-sources', 'project,local', '--strict-mcp-config');
        }
        elsif $spec.session-ref ne '' { @args.push('--resume', $spec.session-ref) }
        @args.List;
    }

    #| The directories the run was given besides its own: a file names
    #| the directory it is in
    method !where-else-it-may-look(Spec $spec --> List) {
        my @args;
        for $spec.resources -> %r { @args.push('--add-dir', %r<kind> eq 'file' ?? %r<path>.IO.parent.Str !! %r<path>) }
        # the folders of the skills pinned for the run, to read a part at a time
        for $spec.skills.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED }) -> %sk {
            @args.push('--add-dir', %sk<dir>.Str);
        }
        @args.List;
    }

    #| Hooks for this run only: handed to the harness on its command
    #| line, so the caller's settings file is not written.
    method !its-settings(Spec $spec, Str :$tmp = '' --> List) {
        my @args;
        my %settings = self.sandbox-settings($spec, :$tmp);
        if $spec.hook-controls && $spec.hook-self ne '' {
            my $hooks = claude-run-settings($spec.hook-self, $spec.hook-controls);
            my $doc = $hooks ne '' ?? (try parse-json($hooks)) !! Any;
            %settings<hooks> = $doc<hooks> if $doc ~~ Associative && $doc<hooks>.defined;
        }
        @args.push('--settings', encode-json(%settings)) if %settings;
        @args.List;
    }

    #| The pinned plan names the model; a package's own overlay is the
    #| older way and stands only when no plan named one.
    method !its-model(Spec $spec --> List) {
        my @args;
        my $model = $spec.model ne '' ?? $spec.model !! self!model-the-overlay-names($spec.overlay);
        @args.push('--model', $model) if $model ne '';
        @args.push('--effort', $spec.effort) if $spec.effort ne '';
        @args.List;
    }

    #| The model a package's own overlay names, or '' where it names none.
    method !model-the-overlay-names($overlay --> Str) {
        return '' without $overlay;
        my $o = try parse-json($overlay);
        return '' if $! || $o !~~ Associative || $o<model> !~~ Str;
        $o<model>;
    }

    #| The whole invocation, exported so the surface is testable without a
    #| process.
    method args(Spec $spec, Str :$tmp = '' --> List) {
        (
            |self!how-it-is-asked($spec),
            |self!its-limits($spec),
            |self!what-it-keeps($spec),
            |self!where-else-it-may-look($spec),
            |self!its-settings($spec, :$tmp),
            |self!its-model($spec),
        ).List;
    }

    #| A temporary directory of the run's own when its shell is held:
    #| the one Claude Code would use is shared by every session of the
    #| person, in every repository
    method !tmp-of-its-own(Spec $spec --> IO::Path) {
        my $tmp = IO::Path;
        if self.sandbox-settings($spec) {
            $tmp = $*TMPDIR.add("321-claude-tmp-{$*PID}-{now.Num.Int}-{(^1e6).pick}");
            $tmp = (try { $tmp.mkdir(0o700); $tmp }) // IO::Path;
        }
        $tmp;
    }

    #| Wait for the harness to end, and end it where the run is stopped first; its exit code.
    method !wait-for-its-end($proc, $started, Cancel $cancel --> Int) {
        my $done = Promise.new;
        start { my $r = try await $started; $done.keep($r // Any) }
        await Promise.anyof($done, $cancel.promise);
        unless $done.status ~~ Kept {
            try $proc.kill(SIGTERM);
            await Promise.anyof($done, Promise.in($!kill-wait));
            try $proc.kill(SIGKILL) unless $done.status ~~ Kept;
            # the wait for the end is the await below: a bare await here would
            # sink the Proc, and a Proc that ended badly throws when sunk
        }
        my $result = await $done;
        my $exit = $result.defined ?? $result.exitcode !! -1;
        $exit;
    }

    #| What the harness said in its result, copied onto the outcome.  Gives the tokens it used, by kind.
    method !take-what-it-said(Outcome $out, $env --> Hash) {
        my %usage;
        with $env {
            $out.summary = redact(.summary);
            $out.session-ref = .session-ref if .session-ref ne '';
            $out.cost = doc('Cost',
                usd    => .cost-usd,
                turns  => .turns,
                tokens => (([+] .usage.values) // 0),
                basis  => COST-HARNESS,
            );
            %usage = .usage;
            $out.denials = [ |.denials ];
            $out.errors = [ |.errors ];
            $out.conditions = [ |.conditions ];
            $out.delegation = [ |.units ];
            $out.needs = .needs;
            $out.blocked-on = .blocked-on;
        }
        %usage;
    }

    #| Claude Code names a limit it stopped at in the result's
    #| subtype (error_max_turns, error_max_budget_usd): the run ended
    #| there, and the receipt says which limit, and how far it got.
    method !note-the-limit-it-stopped-at(Outcome $out, $env, Spec $spec) {
        my $hit = limit-hit($env.subtype ~ ' ' ~ $env.terminal-reason);
        return without $hit;
        my $turns = $hit eq FEAT-TURN-LIMIT;
        $out.end-reason = $hit;
        $out.stop = %(
            reason  => $hit,
            limit   => $turns ?? ($spec.limits<maxTurns> // 0) !! ($spec.limits<maxUsd> // 0),
            reached => $turns ?? $env.turns !! $env.cost-usd,
        );
    }

    #| How the attempt ended, by the first of these that is so: it was stopped; it left no result and a bad
    #| exit; it stopped to ask; the harness called it an error; nothing to change; no result; done.
    method !say-how-it-ended(Outcome $out, $env, Int $exit, Str $err, Cancel $cancel, Spec $spec) {
        if $cancel.done {
            $out.status = STATUS-STOPPED; $out.end-reason = 'cancelled';
            $out.summary = 'stopped before the harness finished' if $out.summary eq '';
        }
        elsif !$env.defined && $exit != 0 {
            $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
            $out.errors.push("exit $exit: " ~ cap-tail($err, 2048));
        }
        elsif $env.defined && $env.blocked { $out.status = STATUS-BLOCKED; $out.end-reason = 'blocked' }
        elsif $env.defined && $env.is-error {
            $out.status = STATUS-FAILED; $out.end-reason = 'harness_error';
            self!note-the-limit-it-stopped-at($out, $env, $spec);
            $out.errors.push('the harness stopped: ' ~ $env.terminal-reason)
                if !$out.errors && $env.terminal-reason ne '';
        }
        elsif $env.defined && $env.no-change { $out.status = STATUS-NO-CHANGE; $out.end-reason = 'no_change' }
        elsif !$env.defined {
            $out.status = STATUS-FAILED; $out.end-reason = 'no_result';
            $out.errors.push('the harness exited without a result object');
        }
        else { $out.status = STATUS-COMPLETED; $out.end-reason = 'completed' }
    }

    method run(Cancel $cancel, Spec $spec, Control $ctl --> Outcome) {
        my $start = now;
        my $tmp = self!tmp-of-its-own($spec);
        LEAVE { with $tmp { my $rm = try run 'rm', '-rf', '--', .Str, :err; try $rm.err.slurp(:close) with $rm } }
        my %more = |$spec.hook-env, |($tmp.defined ?? (CLAUDE_CODE_TMPDIR => $tmp.Str) !! ());
        my @argv = self.args($spec, :tmp($tmp.defined ?? $tmp.Str !! ''));
        my $proc = Proc::Async.new(:w, |launch-argv(self!binary, @argv, %!env, %more,
            unset => foreign-keys(self.manifest<providers>)));
        my $consumer = StreamConsumer.new(:transcript($!transcript), :$ctl);
        my $err = '';
        my $lock = Lock.new;
        $proc.stdout.lines.tap(-> $l { $lock.protect({ $consumer.line($l) }) });
        $proc.stderr.tap(-> $s { $err ~= $s; with $!stderr { .print($s) } });
        my $started = try $proc.start(|($spec.workspace ne '' ?? (:cwd($spec.workspace)) !! ()));
        return self!did-not-start($!) if $!;
        $ctl.delivered.('stdin', $spec.prompt);
        try { await $proc.print($spec.prompt); $proc.close-stdin };
        my $exit = self!wait-for-its-end($proc, $started, $cancel);
        my ($env, $session, $said, $model) = $lock.protect({
            ($consumer.envelope, $consumer.session, $consumer.said.join("\n\n"), $consumer.model)
        });
        my $out = Outcome.new(:cost(doc('Cost', basis => COST-UNREPORTED)), :session-ref($session), :$model);
        # What the model said in its messages, not only the short summary
        # field: a controller looks there for what it asked the agent to say.
        $out.final-words = cap-tail($said, 32 * 1024);
        my %usage = self!take-what-it-said($out, $env);
        self!say-how-it-ended($out, $env, $exit, $err, $cancel, $spec);
        $ctl.emit.(EVENT-COST, %(
            usd        => $out.cost<usd>,
            turns      => $out.cost<turns>,
            durationMs => ((now - $start) * 1000).Int,
            |(%usage ?? (tokens => %usage) !! ()),
        ));
        $out;
    }

    #| A harness that did not start.
    method !did-not-start($e --> Outcome) {
        my $out = Outcome.new;
        $out.status = STATUS-FAILED; $out.end-reason = 'process_failed';
        $out.errors.push("claude_code: process did not start: {$e.message}");
        $out;
    }
}
