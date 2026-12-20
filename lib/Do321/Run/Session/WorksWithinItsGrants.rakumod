# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::WorksWithinItsGrants;

#| What a run may do.  The caller's grants are narrowed by local policy and
#| by the agent package's own restrictions, once, before anything runs; an
#| operation that needs an exact approval is checked against the one the
#| package carries; and for each thing the agent said it needs and was not
#| given, the receipt says what a person may do about it.  Nothing here
#| widens what was granted.
#|
#| A part of Session (Do321::Run): it reads the session's package, agent,
#| options, grants and skills.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Run::Session::Words;

role WorksWithinItsGrants is export {
    #| For each thing an agent said it needs, what a person may do: a
    #| capability its package accepts and policy allows may be granted to
    #| a run again ('ask'); one it holds already is 'held'; any other is
    #| 'refused', with why.  A skill may be given to a run again; whether
    #| it fits that run's grants is checked then.  Nothing is widened here.
    method needs-paths(%n --> Hash) {
        my %caps = self.agent.manifest<capabilities> // {};
        my @accepts = (|@(%caps<required> // []), |@(%caps<optional> // []));
        my @denied = @(%caps<denied> // []);
        my $ceiling = self.opts.policy<capabilityCeiling>;
        my @known = capabilities();
        my @c = @(%n<capabilities> // []).map(-> $c {
            my ($path, $why) = do {
                if $c ∉ @known                        { 'refused', NOT-A-CAPABILITY-KNOWN-HERE }
                elsif $c ∈ self.grants                   { 'held', THE-RUN-WAS-GRANTED-IT }
                elsif $c ∈ @denied                    { 'refused', THE-PACKAGE-DENIES-IT }
                elsif $c ∉ @accepts                   { 'refused', THE-PACKAGE-DOES-NOT-ACCEPT-IT }
                elsif $ceiling.defined && $c ∉ @$ceiling { 'refused', LOCAL-POLICY-DOES-NOT-ALLOW-IT }
                else                                  { 'ask', a-person-may-grant-it-again($c) }
            };
            %( name => $c, :$path, :$why );
        });
        my @s = @(%n<skills> // []).map(-> $s { self!what-may-be-done-for-a-skill($s) });
        %( capabilities => [ |@c ], skills => [ |@s ] );
    }

    #| What a person may do about one skill the agent said it needs.
    method !what-may-be-done-for-a-skill($s --> Hash) {
        return %( name => $s, path => 'refused', why => NOT-PUBLISHER-SLASH-NAME )
            unless $s ~~ /^ <[\w.-]>+ '/' <[\w.-]>+ $/;
        return %( name => $s, path => 'held', why => THE-RUN-WAS-GIVEN-IT ) if $s ∈ self.skills.map({ .<id> // '' });
        %(
            name => $s,
            path => 'ask',
            why  => a-person-may-give-it-again($s)
        );
    }

    #| The caller's grants intersected with local policy and the package's
    #| own restrictions.  Returns (grants, reason, details).
    method effective-grants(--> List) {
        my %granted = @(self.wp<capabilities><granted> // []).map({ $_ => True });
        with self.opts.policy<capabilityCeiling> -> $ceiling {
            my %c = @$ceiling.map({ $_ => True });
            for %granted.keys -> $g { %granted{$g}:delete unless %c{$g} }
        }
        %granted{$_}:delete for @(self.agent.manifest<capabilities><denied> // []);
        my @missing = @(self.agent.manifest<capabilities><required> // []).grep({ !%granted{$_} });
        return ([], REQUIRED-CAPABILITIES-ARE-NOT-GRANTED, [the-capabilities-missing(@missing.join(', '))])
            if @missing;
        return ([], NET-FETCH-NEEDS-AN-OPEN-NETWORK, [])
            if %granted{CAP-NET-FETCH} && effective-network(self.wp) ne NETWORK-OPEN;
        with self!why-a-browser-is-not-given(%granted) { return ([], $_, []) }
        ([ |%granted.keys.sort ], '', []);
    }

    #| Why the browser the run is granted cannot be given to it, or Str where it can.
    method !why-a-browser-is-not-given(%granted --> Str) {
        # A browser reaches the web, keeps what it visits and holds the
        # person's sign-ins: no harness can hold one to less, so a run
        # that must be held to less is not given one.
        # Acting on a page is granted apart from reading it, and never
        # without it: a run cannot act on a page it may not open.
        return BROWSER-ACT-NEEDS-BROWSER-READ
            if %granted{CAP-BROWSER-ACT} && !%granted{CAP-BROWSER-READ};
        return Str unless %granted{CAP-BROWSER-READ};
        return A-BROWSER-NEEDS-AN-OPEN-NETWORK
            if effective-network(self.wp) ne NETWORK-OPEN;
        my %ap = (self.opts.policy<adapters> // {}).Hash;
        return A-BROWSER-REACHES-BEYOND-THE-WORKSPACE
            if reach-workspace(%ap);
        return A-BROWSER-KEEPS-WHAT-IT-VISITS
            if state-none(%ap);
        Str;
    }

    #| Check an operation against the package's exact approval: the
    #| recomputed params hash, and the action, target and params
    #| themselves.  Returns (ApprovalCheck, error or Str).
    method approval-gate(Str $action, Str $target, $params --> List) {
        my $a = self.wp<approval>;
        return (doc('ApprovalCheck', detail => NO-APPROVAL-ON-THE-PACKAGE), no-approval-error().message) without $a;
        my %check = doc('ApprovalCheck');
        %check<paramsHashMatched> = params-hash($a<params>) eq $a<paramsHash>;
        my $want = canonical($a<params> // {});
        my $got = canonical($params // {});
        %check<operationMatched> = $action eq $a<action> && $target eq ($a<target> // '') && $want eq $got;
        if !%check<paramsHashMatched> {
            %check<detail> = THE-PARAMS-HASH-DOES-NOT-MATCH;
            return (%check, the-approval-does-not-hold(%check<detail>));
        }
        if !%check<operationMatched> {
            %check<detail> = the-operation-is-not-the-one-approved($action, $target, $a<action>, $a<target>);
            return (%check, the-approval-does-not-hold(%check<detail>));
        }
        %check<detail> = the-operation-matches-the-approval($a<approvalRef>);
        (%check, Str);
    }
}
