# Copyright Nige Ltd. Author: Nigel Hamilton.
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
use Do321::Controller;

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
constant WHY-A-SKILL-IS-GIVEN-WHOLE is export(:parts) = 'this harness is given a skill whole at the start: '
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
        if $network ne NETWORK-OPEN and holds(CAP-SHELL-RUN);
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
    return %policy unless $ctx ~~ Associative;
    return %policy unless ($ctx<providers>:exists);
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
    return '' if not (%policy<providers>:exists) and not @never;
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
    return '' if $state eq STATE-KEPT or $a.sends-nowhere;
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

#| The registry tells this module what an adapter calls itself, as it
#| registers it.
sub remember-harness-label(Str $name, Str $label) is export(:parts) { %LABELS{$name} = $label }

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
    return ($bin, |@argv) if not %extra.elems and not @drop;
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
        next unless ($doc{$k}:exists);
        next unless $def ~~ Associative;
        next unless $def<type> ~~ Str;
        my $v = $doc{$k};
        my $ok = is-of-schema-type($v, $def<type>);
        return "'$k' is not {$def<type> eq 'array' | 'object' | 'integer' ?? 'an' !! 'a'} {$def<type>}" unless $ok;
        return "'$k' is none of the values the schema allows"
            if $def<enum> ~~ Positional and not is-among($v, $def<enum>);
    }
    '';
}

#| Whether a value is one of those allowed.  Asked by where it is found,
#| not by the value found: 0, false and '' are choices like any other.
my sub is-among($v, @allowed --> Bool) {
    @allowed.first({ $_ eqv $v }, :k).defined;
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

# ------------------------------------------------------------ claude code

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

#| Which limit a harness says it stopped at, from its own words for it;
#| Str:U when it names none.
sub limit-hit(Str $said --> Str) is export {
    return FEAT-TURN-LIMIT if $said ~~ /max_turns/;
    return FEAT-SPEND-LIMIT if $said ~~ /max_budget/;
    Str;
}

#| What an agent said it needs and was not given, from its result: the
#| names of capabilities and of skills.  Asking grants nothing: the
#| runtime says, on the receipt, what a person may do about each.
sub needs-of($doc --> Hash) is export {
    return %() unless $doc ~~ Associative;
    return %() unless $doc<needs> ~~ Associative;
    my sub names($v) {
        return () unless $v ~~ Positional;
        @($v).grep(Str).map(*.trim).grep(/^ <[\w./-]> ** 1..80 $/).unique.List;
    }
    my @c = names($doc<needs><capabilities>);
    my @s = names($doc<needs><skills>);
    (@c || @s) ?? %( capabilities => @c, skills => @s ) !! %();
}

