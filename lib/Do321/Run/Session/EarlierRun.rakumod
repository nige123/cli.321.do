# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::EarlierRun;

#| The run this one goes on from, where there is one.  A run CONTINUES an
#| earlier run of the same package: its attempts are numbered on, what it
#| spent counts against the same budget, and its harness session is taken
#| up again.  A run FOLLOWS an earlier run of the same agent: a new package
#| (the person's next words) with a budget of its own, in the same
#| conversation.  Either is known by its sealed receipt, and each must be
#| the receipt it says it is before anything is carried on from it.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Run::Session::Refusal;
use Do321::Words;

#| The agent the earlier run ran, beside the one loaded now.
my sub the-agent-it-ran-is-not(%prev, $agent --> Str) {
    phrase('session.the-agent-it-ran-and-the-one-loaded', ran => %prev<agent><digest>, loaded => $agent.digest);
}

class EarlierRun is export {
    has $.continued;        # the receipt of the run this one continues, if any
    has $.followed;         # the receipt of the run this one follows, if any

    #| How many attempts the continued run made, with those it carried itself.
    method attempts-before(--> Int) {
        my %prev = ($!continued // return 0);
        my $n = @(%prev<attempts> // []).elems;
        $n += %prev<continues><attempts> with %prev<continues>;
        $n;
    }

    #| Attempts are numbered on from the run this one continues: the
    #| number of the next, once this run has made $made of its own.
    method number-of-the-attempt-after(Int $made --> Int) { self.attempts-before + $made + 1 }

    #| What the continued run spent, which this one's budget starts from.
    method spent(--> Hash) {
        my %prev = ($!continued // return doc('Cost'));
        my %spent = load('Cost', %prev<cost>);
        %spent<usd> //= 0;
        %spent;
    }

    #| The harness session the earlier run ended in, or '' where it left none.
    method session-to-resume(--> Str) {
        my $session = '';
        for ($!continued, $!followed).grep(*.defined) -> %prev {
            my @attempts = @(%prev<attempts> // []);
            $session = (@attempts.tail<sessionRef> // '').Str if @attempts;
        }
        $session;
    }

    #| The harness that session belongs to: no other can take it up.
    method harness(--> Str) {
        my $earlier = $!continued // $!followed;
        $earlier.defined ?? ($earlier<harness><adapter> // '').Str !! '';
    }

    #| Why this run may not go on from it, or nothing where it may.
    method refusal(%wp, $agent, Str $package-digest --> Refusal) {
        self!why-it-is-not-continued(%wp, $agent, $package-digest) // self!why-it-is-not-followed($agent);
    }

    method !why-it-is-not-continued(%wp, $agent, Str $package-digest --> Refusal) {
        my %prev = ($!continued // return Refusal);
        return Refusal.because(phrase('session.the-continued-receipt-is-for-another-package'),
            [phrase('session.the-receipts-package-and-this-one', receipts => %prev<packageId>, this => %wp<packageId>)])
            if %prev<packageId> ne %wp<packageId>;
        return Refusal.because(phrase('session.the-continued-receipt-saw-another-document'),
            [phrase('session.the-digest-then-and-now', then => %prev<packageDigest>, now => $package-digest)])
            if %prev<packageDigest> ne '' and %prev<packageDigest> ne $package-digest;
        return Refusal.because(phrase('session.the-continued-receipt-ran-another-agent'),
            [the-agent-it-ran-is-not(%prev, $agent)])
            if %prev<agent><digest> ne '' and %prev<agent><digest> ne $agent.digest;
        return Refusal.because(phrase('session.the-continued-receipt-does-not-match-its-digest'))
            unless receipt-digest(%prev) eq %prev<receiptDigest>;
        return Refusal.because(phrase('session.only-some-runs-can-be-continued'),
            [phrase('session.the-previous-status-was', status => %prev<status>)])
            unless is-in(%prev<status>, [STATUS-BLOCKED, STATUS-STOPPED, STATUS-COMPLETED, STATUS-NO-CHANGE]);
        Refusal;
    }

    method !why-it-is-not-followed($agent --> Refusal) {
        my %prev = ($!followed // return Refusal);
        return Refusal.because(phrase('session.the-followed-receipt-does-not-match-its-digest'))
            unless receipt-digest(%prev) eq %prev<receiptDigest>;
        return Refusal.because(phrase('session.the-followed-receipt-ran-another-agent'),
            [the-agent-it-ran-is-not(%prev, $agent)])
            if %prev<agent><digest> ne '' and %prev<agent><digest> ne $agent.digest;
        Refusal;
    }
}
