# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Operator;

#| An operator's own command to deploy: the approval it carries is the
#| person having typed it, and it is said so.
#|
#| The CLI invocation IS the human approval.
#|
#| A deployment's execution boundary requires an approval bound to the
#| exact plan being executed.  In the delegated flow that approval is a
#| person's reaction in the app, minted long after the plan was seen, so
#| the boundary re-plans and compares.  At a terminal there is no gap: a
#| person typing `321 1da go <svc> <target>` IS exercising the authority.
#| So the standalone runner, for an interactive operator, plans first
#| (read-only), mints an approval bound to that exact proposal, attaches
#| it, and runs the go.  Nothing here widens the boundary: execution
#| remains gated by DP_EXECUTE, and a plan that does not come back
#| `planned` mints no approval at all.  A server-issued package never
#| enters here.
#|
#| Unattended (no terminal, or --non-interactive) there is no person to
#| exercise the authority, so a go is approved only by a standing approval
#| the administrator wrote into local policy (policy.standingApprovals),
#| matching the planned service@target.  The administrator is the
#| approver: the approval names them, carries a standing/ ref, and is
#| bound to the exact plan like any other.  No standing approval, no
#| approval: an agent's own text never grants one.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Trust;
use Do321::Run::Tool;
use Do321::Run;
use Do321::CLI::Env;
use Do321::CLI::Package;

sub is-operator-deploy-go(Env $env, Global $g, Loaded $agent, Str $request --> Str) {
    return Str unless is-in(CAP-DEPLOY-INVOKE, @($agent.manifest<capabilities><optional> // []));
    my @fields = $request.words;
    return Str unless @fields;
    return Str unless @fields[0] eq 'go';
    @fields[0] = 'plan';
    @fields.join(' ');
}

sub mint-operator-approval(%p, Str $by, Str :$kind = 'operator' --> Hash) {
    my %params = approval-params(%p);
    doc('Approval',
        proposalRef => 'operator/' ~ %p<proposalId>,
        approvalRef => $kind ~ '/' ~ new-ulid(),
        approvedBy  => $by,
        action      => 'deploy',
        target      => %p<service> ~ '@' ~ %p<target>,
        params      => %params,
        paramsHash  => params-hash(%params),
        proposal    => %p,
    );
}

sub operator-plan(Env $env, Global $g, Config $cfg, Loaded $agent, Str $plan-request --> Hash) {
    my %plan-wp = (try build-package($cfg, $agent, $g, $plan-request, '', 'none', :!learn)) // %();
    return Hash if $!;
    my $raw = to-wire('WorkPackage', %plan-wp).encode('utf-8');
    my $options = Options.new(
        :sink(SinkFunc.new(:f(-> % {}))),
        :policy($cfg.policy),
        :adapter($g.adapter),
        :package-raw($raw),
    );
    my %receipt = runner-of($env).run(Cancel.new, %plan-wp, $agent, $options);
    %receipt<evidence><proposal> // Hash;
}

#| When this is an interactive operator `go`, plan read-only and, if a
#| concrete plan comes back, mint an operator approval bound to it and
#| attach it (granting deploy.invoke within local policy).  Returns the
#| approval: row of the run header, or Str when nothing was assumed; it
#| never prints, so the title stays the first line a person reads.
sub assume-operator-approval(Env $env, Global $g, Config $cfg, Loaded $agent, %wp, Str $request --> Str) is export {
    my $plan-request = is-operator-deploy-go($env, $g, $agent, $request);
    return Str without $plan-request;
    with $cfg.policy<capabilityCeiling> -> $ceiling { return Str unless is-in(CAP-DEPLOY-INVOKE, @$ceiling) }
    my $attended = $env.interactive && !$g.non-interactive;
    return Str if not $attended and not @(($cfg.policy // {})<standingApprovals> // []);
    my $proposal = operator-plan($env, $g, $cfg, $agent, $plan-request);
    return Str unless $proposal.defined;
    return Str unless $proposal<status> eq 'planned';
    my ($by, $kind, $how);
    if $attended {
        $by = %*ENV<USER> // '';
        my $host = (try qx{hostname}.trim) // '';
        $by ~= "@$host" if $host ne '';
        ($kind, $how) = 'operator', 'assumed, you typed the command';
    }
    else {
        my $sa = standing-approval-for($cfg, $proposal<service> // '', $proposal<target> // '');
        return Str without $sa;
        $by = "{$sa<approvedBy>} (standing approval in local policy)";
        ($kind, $how) = 'standing', "standing, in local policy (approved by {$sa<approvedBy>})";
    }
    %wp<approval> = mint-operator-approval($proposal, $by, :$kind);
    %wp<capabilities><granted>.push(CAP-DEPLOY-INVOKE) unless is-in(CAP-DEPLOY-INVOKE, %wp<capabilities><granted>);
    if validate-work-package(%wp) {
        %wp<approval>:delete;
        return Str;
    }
    my $sha = ($proposal<revision> // {})<sha>; $sha = '' unless $sha ~~ Str;
    "$how: deploy {$proposal<service>} to {$proposal<target>} at {short-sha($sha)}; "
        ~ 'executes only where DP_EXECUTE enables it';
}

#| The first standing approval in local policy that covers service@target
#| (either side of a pattern may be *), or Hash when none does.
sub standing-approval-for(Config $cfg, Str $service, Str $target --> Hash) {
    return Hash if $service eq '' or $target eq '';
    for @(($cfg.policy // {})<standingApprovals> // []) -> %sa {
        next unless %sa<action> eq 'deploy';
        return %sa if @(%sa<targets> // []).first({ a-target-pattern-covers($_, $service, $target) }).defined;
    }
    Hash;
}

#| Whether one service@target pattern of a standing approval covers this deploy.
my sub a-target-pattern-covers($pattern, Str $service, Str $target) {
    my ($s, $tg) = $pattern.split('@', 2);
    ($s eq '*' || $s eq $service) && ($tg eq '*' || $tg eq $target);
}
