# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::KeepsToItsLimits;

#| The limits a run keeps to: the package's time, and its budget of money
#| and turns, which is cumulative across attempts.  Here is what an attempt
#| may still spend, what ends the run before or after an attempt (a person
#| stopped it, the budget is spent, its time ran out) and what the receipt
#| says of the limit that ended it.
#|
#| A part of Session (Do321::Run): it reads the session's package, what
#| the run has spent and its directives, and writes the receipt's status,
#| summary and stop.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Run::Session::Words;
use Do321::Words;

role KeepsToItsLimits is export {
    #| The run's own clock: the package's time limit, where it has one.
    method !its-clock(Cancel $parent) {
        my $run-ctx = $parent.child;
        my $t = self.wp<capabilities><limits><timeout> // '';
        if $t ne '' {
            my $d = try parse-duration($t);
            $run-ctx = $run-ctx.with-timeout($d) if $d && $d > 0;
        }
        $run-ctx;
    }

    #| What this attempt may still spend: the package limits less
    #| everything earlier attempts consumed.  Budgets are cumulative.
    method remaining(--> Hash) {
        my %l = load('Limits', self.wp<capabilities><limits>);
        if %l<maxUsd> > 0 { %l<maxUsd> = %l<maxUsd> - self.spent<usd>; %l<maxUsd> = 0.01 if %l<maxUsd> < 0.01 }
        if %l<maxTurns> > 0 { %l<maxTurns> = %l<maxTurns> - self.spent<turns>; %l<maxTurns> = 1 if %l<maxTurns> < 1 }
        %l;
    }

    #| Which budget is spent, as a stop says it: reason, limit, reached;
    #| empty while both still hold.
    method budget-stop(--> Hash) {
        my %l = self.wp<capabilities><limits>;
        if %l<maxUsd> > 0 && self.spent<usd> >= %l<maxUsd> {
            return %( reason => FEAT-SPEND-LIMIT, limit => %l<maxUsd>, reached => self.spent<usd> );
        }
        if %l<maxTurns> > 0 && self.spent<turns> >= %l<maxTurns> {
            return %( reason => FEAT-TURN-LIMIT, limit => %l<maxTurns>, reached => self.spent<turns> );
        }
        %();
    }

    method budget-exhausted(--> Str) {
        my %l = self.wp<capabilities><limits>;
        if %l<maxUsd> > 0 && self.spent<usd> >= %l<maxUsd> {
            return the-spend-reached-its-limit(self.spent<usd>, %l<maxUsd>);
        }
        if %l<maxTurns> > 0 && self.spent<turns> >= %l<maxTurns> {
            return phrase('session.the-turns-reached-their-limit', turns => self.spent<turns>, limit => %l<maxTurns>);
        }
        '';
    }

    #| True where the run ends before another attempt: it was stopped, or
    #| the budget is spent.
    method !ended-before-an-attempt(--> Bool) {
        if self.dir.stop-requested { self.receipt<status> = STATUS-STOPPED; return True }
        my $reason = self.budget-exhausted;
        if $reason ne '' {
            self.receipt<status> = STATUS-FAILED;
            self.receipt<summary> = phrase('session.the-budget-is-exhausted', which => $reason);
            self.receipt<stop> //= doc('StopInfo',
                issuer => %( kind => 'runtime', id => 'budget' ),
                at     => self.now.(),
                |self.budget-stop
            );
            self.receipt<evidence><errors> = [ |@(self.receipt<evidence><errors> // []), $reason ];
            return True;
        }
        False;
    }

    #| True where the run ended with the attempt: it was stopped, or its time ran out.
    method !stopped-or-out-of-time($run-ctx --> Bool) {
        if self.dir.stop-requested { self.receipt<status> = STATUS-STOPPED; return True }
        if $run-ctx.deadline-exceeded {
            self.receipt<status> = STATUS-FAILED;
            self.receipt<summary> = phrase('session.no-result-within-the-time-allowed');
            my $secs = try parse-duration(self.wp<capabilities><limits><timeout>.Str);
            self.receipt<stop> //= doc('StopInfo',
                issuer => %( kind => 'runtime', id => 'timeout' ),
                at     => self.now.(),
                reason => FEAT-TIMEOUT,
                |($secs ?? (limit => $secs) !! ())
            );
            self.receipt<evidence><errors> = [
                |@(self.receipt<evidence><errors> // []),
                phrase('session.the-timeout-that-ran-out', timeout => self.wp<capabilities><limits><timeout>)
            ];
            return True;
        }
        False;
    }

    #| A limit that ended this run was seen to hold, here: its guarantee says so.
    method !mark-the-limit-that-held() {
        my %r := self.receipt;
        my %s := (%r<stop> // return);
        return unless (%s<reason> // '') eq any(FEAT-TURN-LIMIT, FEAT-SPEND-LIMIT, FEAT-TIMEOUT);
        for @((%r<authority> // {})<guarantees> // []) -> %g {
            %g<evidence> = 'observed' if %g<name> eq %s<reason> && %g<status> eq GUARANTEE-ENFORCED;
        }
    }
}
