# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Grants;

#| What a run may do.  The caller's grants are narrowed by local policy and
#| by the agent package's own restrictions, once, before anything runs; an
#| operation that needs an exact approval is checked against the one the
#| package carries; and for each thing the agent said it needs and was not
#| given, the receipt says what a person may do about it.  Nothing here
#| widens what was granted.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Run::Session::Refusal;
use Do321::Words;

class Grants is export {
    has %.wp;
    has $.agent;
    has %.policy;       # this machine's
    has @.held;         # what the run may use, once settled

    #| What the caller asked for, in order.
    method asked(--> List) { @(%!wp<capabilities><granted> // []).map(*.Str).sort.List }

    method holds(Str $capability --> Bool) { is-in($capability, @!held) }
    #| To change a resource is to change files: one of these lets a run do that.
    method may-change-files(--> Bool) { so @!held.first({ $_ eq CAP-REPO-WRITE | CAP-FILES-WRITE | CAP-SHELL-RUN }) }

    #| Settle what the run holds: the caller's grants intersected with
    #| local policy and the package's own restrictions.  A refusal where
    #| what is left is not enough, or cannot be given; the run then holds
    #| nothing.
    method settle(--> Refusal) {
        my %granted = @(%!wp<capabilities><granted> // []).map({ $_ => True });
        with %!policy<capabilityCeiling> -> $ceiling {
            my %c = @$ceiling.map({ $_ => True });
            for %granted.keys -> $g { %granted{$g}:delete unless %c{$g} }
        }
        %granted{$_}:delete for @($!agent.manifest<capabilities><denied> // []);
        my @missing = @($!agent.manifest<capabilities><required> // []).grep({ !%granted{$_} });
        return Refusal.because(phrase('session.required-capabilities-are-not-granted'),
            [phrase('session.the-capabilities-missing', capabilities => @missing.join(', '))]) if @missing;
        return Refusal.because(phrase('session.net-fetch-needs-an-open-network'))
            if %granted{CAP-NET-FETCH} && effective-network(%!wp) ne NETWORK-OPEN;
        with self!why-a-browser-is-not-given(%granted) { return Refusal.because($_) }
        @!held = %granted.keys.sort;
        Refusal;
    }

    #| Why the browser the run is granted cannot be given to it, or Str where it can.
    method !why-a-browser-is-not-given(%granted --> Str) {
        # A browser reaches the web, keeps what it visits and holds the
        # person's sign-ins: no harness can hold one to less, so a run
        # that must be held to less is not given one.
        # Acting on a page is granted apart from reading it, and never
        # without it: a run cannot act on a page it may not open.
        return phrase('session.browser-act-needs-browser-read')
            if %granted{CAP-BROWSER-ACT} && !%granted{CAP-BROWSER-READ};
        return Str unless %granted{CAP-BROWSER-READ};
        return phrase('session.a-browser-needs-an-open-network')
            if effective-network(%!wp) ne NETWORK-OPEN;
        my %ap = (%!policy<adapters> // {}).Hash;
        return phrase('session.a-browser-reaches-beyond-the-workspace')
            if reach-workspace(%ap);
        return phrase('session.a-browser-keeps-what-it-visits')
            if state-none(%ap);
        Str;
    }

    #| For each thing an agent said it needs, what a person may do: a
    #| capability its package accepts and policy allows may be granted to
    #| a run again ('ask'); one it holds already is 'held'; any other is
    #| 'refused', with why.  A skill may be given to a run again; whether
    #| it fits that run's grants is checked then.  Nothing is widened here.
    method what-a-person-may-do-about(%needs, @skills-given --> Hash) {
        my @c = @(%needs<capabilities> // []).map(-> $c { self!what-may-be-done-for-a-capability($c) });
        my @s = @(%needs<skills> // []).map(-> $s { what-may-be-done-for-a-skill($s, @skills-given) });
        %( capabilities => [ |@c ], skills => [ |@s ] );
    }

    #| What a person may do about one capability the agent said it needs.
    method !what-may-be-done-for-a-capability($c --> Hash) {
        my %caps = $!agent.manifest<capabilities> // {};
        my @accepts = (|@(%caps<required> // []), |@(%caps<optional> // []));
        my $ceiling = %!policy<capabilityCeiling>;
        my ($path, $why) = do {
            if $c ∉ capabilities()                { 'refused', phrase('session.not-a-capability-known-here') }
            elsif $c ∈ @!held                     { 'held', phrase('session.the-run-was-granted-it') }
            elsif $c ∈ @(%caps<denied> // [])     { 'refused', phrase('session.the-package-denies-it') }
            elsif $c ∉ @accepts                   { 'refused', phrase('session.the-package-does-not-accept-it') }
            elsif $ceiling.defined && $c ∉ @$ceiling { 'refused', phrase('session.local-policy-does-not-allow-it') }
            else                                  {
                'ask', phrase('session.a-person-may-grant-it-again', capability => $c)
            }
        };
        %( name => $c, :$path, :$why );
    }

    #| What a person may do about one skill the agent said it needs.
    my sub what-may-be-done-for-a-skill($s, @given --> Hash) {
        unless $s ~~ /^ <[\w.-]>+ '/' <[\w.-]>+ $/ {
            return %(name => $s,
                path => 'refused', why => phrase('session.not-publisher-slash-name'));
        }
        if $s ∈ @given {
            return %(name => $s,
                path => 'held', why => phrase('session.the-run-was-given-it'));
        }
        %(
            name => $s,
            path => 'ask',
            why  => phrase('session.a-person-may-give-it-again', skill => $s)
        );
    }

    #| Check an operation against the package's exact approval: the
    #| recomputed params hash, and the action, target and params
    #| themselves.  Returns (ApprovalCheck, error or Str).
    method approval(Str $action, Str $target, $params --> List) {
        my $a = %!wp<approval>;
        return (doc('ApprovalCheck', detail => phrase('session.no-approval-on-the-package')),
            no-approval-error().message) without $a;
        my %check = doc('ApprovalCheck');
        %check<paramsHashMatched> = params-hash($a<params>) eq $a<paramsHash>;
        my $want = canonical($a<params> // {});
        my $got = canonical($params // {});
        %check<operationMatched> = $action eq $a<action> && $target eq ($a<target> // '') && $want eq $got;
        if !%check<paramsHashMatched> {
            %check<detail> = phrase('session.the-params-hash-does-not-match');
            return (%check, phrase('session.the-approval-does-not-hold', detail => %check<detail>));
        }
        if !%check<operationMatched> {
            %check<detail> = phrase('session.the-operation-is-not-the-one-approved',
                :$action, :$target, approved-action => $a<action>, approved-target => $a<target>);
            return (%check, phrase('session.the-approval-does-not-hold', detail => %check<detail>));
        }
        %check<detail> = phrase('session.the-operation-matches-the-approval', approval-ref => $a<approvalRef>);
        (%check, Str);
    }
}
