# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Registry;

#| The harness registry: the adapters installed here, and the choice of
#| one for a run, with the reason each other was passed over.

use Do321::Protocol;
use Do321::Controller;
use Do321::Harness::Adapter :DEFAULT, :parts;
use Do321::Harness::Procedure;

#| The installed adapters in registration order.  Hidden adapters (the
#| procedure executor and the fake) are never chosen by selection on
#| their own merits: only by name, through the caller's explicit adapter
#| choice or the policy's preferred list.
class Registry is export {
    has @.adapters;
    has %.hidden;

    method register(Adapter $a) {
        remember-harness-label($a.name, $a.label);
        @!adapters.push($a);
        self;
    }
    method register-hidden(Adapter $a) {
        remember-harness-label($a.name, $a.label);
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
            next if $only ne '' and $a.name ne $only;
            next if %!hidden{$a.name} and $only ne $a.name and not %preferred{$a.name};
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
        return () if $only eq '' or self.get($only);
        (Rejection.new(:adapter($only), :unavailable('no such adapter')),);
    }

    method !ordered(@preferred --> List) {
        my %rank = @preferred.kv.map(-> $i, $p { $p => $i });
        my @ranked = @!adapters.grep({ %rank{.name}:exists }).sort({ %rank{.name} });
        my @rest = @!adapters.grep({ !(%rank{.name}:exists) });
        (|@ranked, |@rest);
    }
}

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
