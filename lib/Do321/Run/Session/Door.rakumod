# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Door;

#| The door a package comes in by.  A package the runtime must not execute
#| at all is refused here: one that is invalid, has expired, names another
#| agent or is placed where its agent may not run; and one whose agent's
#| own IZ4 does not read as valid.  Nothing has run when any of these is
#| said.

use Data::Native;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Controller;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::Receipt;
use Do321::Words;

class Door is export {
    has %.wp;
    has $.agent;
    has &.now is required;
    has @.controllers;      # those that drive this run

    #| Why the package itself may not run here, or nothing where it may.
    method refusal(--> Refusal) {
        my $problems = validate-work-package(%!wp);
        return Refusal.because(phrase('session.the-work-package-is-invalid'), $problems.list.map(*.Str).List)
            if $problems;
        return Refusal.because(phrase('session.the-work-package-has-expired'), ['expiresAt ' ~ %!wp<expiresAt>])
            if self!has-expired;
        self!why-it-is-not-for-this-agent // self!why-it-may-not-be-placed-here;
    }

    #| Whether the package's time to start has passed.
    method !has-expired(--> Bool) {
        return False if %!wp<expiresAt> eq '';
        my $expires = try parse-time(%!wp<expiresAt>);
        my $now = try parse-time(&!now());
        so $expires && $now && $now > $expires;
    }

    #| The package names an agent, and may pin its version and digest: each must be the one loaded.
    method !why-it-is-not-for-this-agent(--> Refusal) {
        my %wanted = %!wp<agent>;
        return a-different(phrase('session.the-package-names-a-different-agent'), %wanted<id>, $!agent.id)
            if %wanted<id> ne $!agent.id;
        return a-different(phrase('session.the-pinned-version-does-not-match'),
            %wanted<version>, $!agent.manifest<version>)
            if %wanted<version> ne '' and %wanted<version> ne $!agent.manifest<version>;
        return a-different(phrase('session.the-pinned-digest-does-not-match'), %wanted<digest>, $!agent.digest)
            if %wanted<digest> ne '' and %wanted<digest> ne $!agent.digest;
        Refusal;
    }

    #| A refusal that says what the package wants beside what was loaded.
    my sub a-different(Str $reason, $wanted, $loaded --> Refusal) {
        Refusal.because($reason, [phrase('session.the-package-wants-and-what-was-loaded', :$wanted, :$loaded)]);
    }

    #| The package says where it is to run, and the agent says where it may.
    method !why-it-may-not-be-placed-here(--> Refusal) {
        my @allowed = @($!agent.manifest<placement><allowed> // []);
        return Refusal.because(phrase('session.the-placement-is-not-allowed'),
            [phrase('session.the-placement-and-what-the-agent-allows',
                placement => %!wp<placement>, allowed => @allowed.join(', '))])
            if %!wp<placement> ne PLACEMENT-EITHER and not is-in(%!wp<placement>, @allowed);
        return Refusal.because(phrase('session.runtime-owned-workspaces-are-not-supported'))
            if %!wp<workspace><kind> eq 'git' and %!wp<workspace><ownership> ne 'caller';
        Refusal;
    }

    #| The agent's own IZ4, read by iz4 as the project's is, and put on
    #| the receipt as facts: the file's sha256, its namespace and the ids
    #| of its promises.  Never a claim that any was kept: a promise is a
    #| guarantee only where a controller holds it.  A refusal when iz4
    #| reads the file as invalid, so the run ends before any harness
    #| starts.  Where iz4 cannot be asked, the file's sha256 alone is
    #| said, with read false, and why.
    method refusal-over-the-agents-own-iz4(Receipt $receipt --> Refusal) {
        my $file = $!agent.root.IO.add('IZ4');
        return Refusal unless $file.f;
        my $sha256 = (try sha256-hex($file.slurp(:bin))) // '';
        my $iz4 = @!controllers.first(IZ4);
        my %read = $iz4.defined
            ?? $iz4.discover($!agent.root)
            !! %( reason => phrase('session.no-iz4-controller-drives-this-run') );
        my $is-this-file = (%read<subject> // '') ne '' && %read<subject>.IO.resolve.Str eq $file.resolve.Str;
        if $is-this-file and %read<available> {
            $receipt.agents-own-iz4-is(doc('AgentIZ4', namespace => (%read<namespace> // '').Str, :$sha256,
                promises => [ @(%read<promises> // []).map(*.Str) ], read => True));
            return Refusal;
        }
        return Refusal.because(phrase('runner.the-agents-own-iz4-is-not-valid'), [%read<reason>.Str])
            if $is-this-file and (%read<reason> // '').starts-with('the IZ4 is invalid');
        $receipt.agents-own-iz4-is(doc('AgentIZ4', :$sha256, promises => [], read => False));
        $receipt.uncertain(phrase('session.the-agents-own-iz4-was-not-read',
            why => (%read<reason> // '') || phrase('session.iz4-read-another-file')));
        Refusal;
    }
}
