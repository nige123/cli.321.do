# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::ChecksBeforeItStarts;

#| What stops a run before it starts.  A package the runtime must not
#| execute at all is refused here: one that is invalid, has expired, names
#| another agent or is placed where its agent may not run; a receipt that
#| cannot be continued or followed; and an agent whose own IZ4 does not
#| read as valid.  Nothing has run when any of these is said.
#|
#| A part of Session (Do321::Run): it reads the session's package, agent,
#| options and receipt, and adds to the receipt's uncertain list.

use Data::Native;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Controller;
use Do321::Run::Session::Words;
use Do321::Words;

role ChecksBeforeItStarts is export {
    #| Refuse packages the runtime must not execute at all.  Returns
    #| (reason, details) with reason '' when the package may run.
    method check(--> List) {
        self!what-refuses-the-package
            // self!what-refuses-the-continuation
            // self!what-refuses-the-follow-up
            // ('', []);
    }

    #| Why the package itself may not run here, as (reason, details); List where it may.
    method !what-refuses-the-package(--> List) {
        my $ps = validate-work-package(self.wp);
        return (phrase('session.the-work-package-is-invalid'), [ |$ps.list.map(*.Str) ]) if $ps;
        return (phrase('session.the-work-package-has-expired'), ['expiresAt ' ~ self.wp<expiresAt>])
            if self!has-expired;
        if self.wp<agent><id> ne self.agent.id {
            return (phrase('session.the-package-names-a-different-agent'),
                [phrase('session.the-package-wants-and-what-was-loaded',
                    wanted => self.wp<agent><id>, loaded => self.agent.id)]);
        }
        if self.wp<agent><version> ne '' && self.wp<agent><version> ne self.agent.manifest<version> {
            return (phrase('session.the-pinned-version-does-not-match'),
                [phrase('session.the-package-wants-and-what-was-loaded',
                    wanted => self.wp<agent><version>, loaded => self.agent.manifest<version>)]);
        }
        if self.wp<agent><digest> ne '' && self.wp<agent><digest> ne self.agent.digest {
            return (phrase('session.the-pinned-digest-does-not-match'),
                [phrase('session.the-package-wants-and-what-was-loaded',
                    wanted => self.wp<agent><digest>, loaded => self.agent.digest)]);
        }
        if self.wp<placement> ne PLACEMENT-EITHER {
            my @allowed = @(self.agent.manifest<placement><allowed> // []);
            return (phrase('session.the-placement-is-not-allowed'),
                [phrase('session.the-placement-and-what-the-agent-allows',
                    placement => self.wp<placement>, allowed => @allowed.join(', '))])
                unless is-in(self.wp<placement>, @allowed);
        }
        return (phrase('session.runtime-owned-workspaces-are-not-supported'), [])
            if self.wp<workspace><kind> eq 'git' && self.wp<workspace><ownership> ne 'caller';
        List;
    }

    #| Whether the package's time to start has passed.
    method !has-expired(--> Bool) {
        return False if self.wp<expiresAt> eq '';
        my $t = try parse-time(self.wp<expiresAt>);
        my $n = try parse-time(self.now.());
        so $t && $n && $n > $t;
    }

    #| Why the receipt this run continues cannot be continued, as (reason, details); List where it can.
    method !what-refuses-the-continuation(--> List) {
        with self.opts.continue -> %prev {
            return (phrase('session.the-continued-receipt-is-for-another-package'),
                [phrase('session.the-receipts-package-and-this-one',
                    receipts => %prev<packageId>, this => self.wp<packageId>)])
                if %prev<packageId> ne self.wp<packageId>;
            return (phrase('session.the-continued-receipt-saw-another-document'),
                [phrase('session.the-digest-then-and-now',
                    then => %prev<packageDigest>, now => self.receipt<packageDigest>)])
                if %prev<packageDigest> ne '' && %prev<packageDigest> ne self.receipt<packageDigest>;
            return (phrase('session.the-continued-receipt-ran-another-agent'),
                [phrase('session.the-agent-it-ran-and-the-one-loaded',
                    ran => %prev<agent><digest>, loaded => self.agent.digest)])
                if %prev<agent><digest> ne '' && %prev<agent><digest> ne self.agent.digest;
            return (phrase('session.the-continued-receipt-does-not-match-its-digest'), [])
                unless receipt-digest(%prev) eq %prev<receiptDigest>;
            return (phrase('session.only-some-runs-can-be-continued'),
                [phrase('session.the-previous-status-was', status => %prev<status>)])
                unless is-in(%prev<status>, [STATUS-BLOCKED, STATUS-STOPPED, STATUS-COMPLETED, STATUS-NO-CHANGE]);
        }
        List;
    }

    #| Why the receipt this run follows cannot be followed, as (reason, details); List where it can.
    method !what-refuses-the-follow-up(--> List) {
        with self.opts.follows -> %prev {
            return (phrase('session.the-followed-receipt-does-not-match-its-digest'), [])
                unless receipt-digest(%prev) eq %prev<receiptDigest>;
            return (phrase('session.the-followed-receipt-ran-another-agent'),
                [phrase('session.the-agent-it-ran-and-the-one-loaded',
                    ran => %prev<agent><digest>, loaded => self.agent.digest)])
                if %prev<agent><digest> ne '' && %prev<agent><digest> ne self.agent.digest;
        }
        List;
    }

    #| The agent's own IZ4, read by iz4 as the project's is, and put on
    #| the receipt as facts: the file's sha256, its namespace and the ids
    #| of its promises.  Never a claim that any was kept: a promise is a
    #| guarantee only where a controller holds it.  The reason, when iz4
    #| reads the file as invalid, so the run is refused before any
    #| harness starts; Str otherwise.  Where iz4 cannot be asked, the
    #| file's sha256 alone is said, with read false, and why.
    method own-iz4(--> Str) {
        without self.agent { return Str }
        my $file = self.agent.root.IO.add('IZ4');
        return Str unless $file.f;
        my $sha = (try sha256-hex($file.slurp(:bin))) // '';
        my @given = self.opts.controllers.defined ?? @(self.opts.controllers) !! default-controllers();
        my $iz4 = @given.first(IZ4);
        my %d = $iz4.defined
            ?? $iz4.discover(self.agent.root)
            !! %( reason => phrase('session.no-iz4-controller-drives-this-run') );
        my $mine = (%d<subject> // '') ne '' && %d<subject>.IO.resolve.Str eq $file.resolve.Str;
        if $mine && %d<available> {
            self.receipt<agent><iz4> = doc('AgentIZ4', namespace => (%d<namespace> // '').Str, sha256 => $sha,
                promises => [ @(%d<promises> // []).map(*.Str) ], read => True);
            return Str;
        }
        return %d<reason>.Str if $mine && (%d<reason> // '').starts-with('the IZ4 is invalid');
        self.receipt<agent><iz4> = doc('AgentIZ4', sha256 => $sha, promises => [], read => False);
        self!uncertain(phrase('session.the-agents-own-iz4-was-not-read',
            why => (%d<reason> // '') || phrase('session.iz4-read-another-file')));
        Str;
    }
}
