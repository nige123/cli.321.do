# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Budget;

#| What a run may spend, and what it has spent.  The package sets the
#| limits: money, turns and time.  Money and turns are cumulative across
#| attempts, and across the run this one continues; each attempt is handed
#| only what is left.  Time is the run's own clock, started when it is.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Run::Cost;
use Do321::Run::Session::Words;
use Do321::Words;

class Budget is export {
    has %.limits;       # the package's: timeout, maxUsd, maxTurns
    has %.spent;        # a Cost: what every attempt so far has used

    method spend(%cost) { %!spent = add-cost(%!spent, %cost) }

    #| The run's own clock: the package's time limit, where it has one.
    method clock(Cancel $parent) {
        my $clock = $parent.child;
        my $d = try parse-duration(self.timeout);
        $d && $d > 0 ?? $clock.with-timeout($d) !! $clock;
    }

    #| The time the package allows, as it wrote it, or '' where it sets none.
    method timeout(--> Str) { (%!limits<timeout> // '').Str }
    #| The same in seconds, or nothing where it cannot be read as a time.
    method timeout-seconds() { try parse-duration(self.timeout) }

    #| What an attempt may still spend: the package's limits less
    #| everything earlier attempts used.
    method remaining(--> Hash) {
        my %l = load('Limits', %!limits);
        if %l<maxUsd> > 0 { %l<maxUsd> = %l<maxUsd> - %!spent<usd>; %l<maxUsd> = 0.01 if %l<maxUsd> < 0.01 }
        if %l<maxTurns> > 0 { %l<maxTurns> = %l<maxTurns> - %!spent<turns>; %l<maxTurns> = 1 if %l<maxTurns> < 1 }
        %l;
    }

    #| Which budget is spent, as a stop says it: reason, limit, reached;
    #| empty while both still hold.
    method limit-reached(--> Hash) {
        if %!limits<maxUsd> > 0 and %!spent<usd> >= %!limits<maxUsd> {
            return %( reason => FEAT-SPEND-LIMIT, limit => %!limits<maxUsd>, reached => %!spent<usd> );
        }
        if %!limits<maxTurns> > 0 and %!spent<turns> >= %!limits<maxTurns> {
            return %( reason => FEAT-TURN-LIMIT, limit => %!limits<maxTurns>, reached => %!spent<turns> );
        }
        %();
    }

    #| The same in words, for a person; '' while both still hold.
    method exhausted(--> Str) {
        my %at = self.limit-reached;
        return '' unless %at;
        return the-spend-reached-its-limit(%!spent<usd>, %!limits<maxUsd>) if %at<reason> eq FEAT-SPEND-LIMIT;
        phrase('session.the-turns-reached-their-limit', turns => %!spent<turns>, limit => %!limits<maxTurns>);
    }
}
