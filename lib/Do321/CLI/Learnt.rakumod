# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Learnt;

#| The words the learning commands share: who is speaking, the place they
#| are in, and the sums of what runs cost and came to.

use Do321::Controller::Exercised;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Learn::Value;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::Learnt::Words;
use Do321::Words;

sub learn-say(Env $env, @lines) is export { $env.stdout.say($_) for @lines }

sub who-am-i(--> Str) is export { (%*ENV<USER> // 'someone') }

#| The place a command is typed in: the repository of --workspace, or of
#| this directory; '' when it is in none.
sub place-here(Global $g --> Str) is export { place-of(resolve-workspace($g.workspace)[0]) }

#| What to say, and the one thing to do, where there is no repository.
sub no-place(Env $env, Str $what, Str $then --> Int) is export {
    $env.stderr.say(phrase('learning.learnt.this-directory-is-in-no-repository', so => $what));
    $env.stderr.say(next-text(phrase('learning.learnt.work-from-inside-the-repository'),
        phrase('learning.learnt.the-command-with-its-repository-named', command => $then)));
    EXIT-USAGE;
}

sub since-text(Int $days --> Str) is export {
    $days == 1 ?? phrase('learning.learnt.the-last-day') !! phrase('learning.learnt.the-last-days', :$days)
}

#| What a set of runs came to, as rows a person reads.
sub sum-rows(%s --> List) is export {
    my @r;
    my $spend = %s<priced-runs>
        ?? phrase('learning.learnt.spent-as-the-harness-reported', money => money(%s<usd>), n => %s<priced-runs>)
        !! phrase('learning.learnt.no-spend-reported');
    $spend ~= phrase('learning.learnt.some-reported-no-cost', n => %s<unpriced-runs>) if %s<unpriced-runs>;
    $spend ~= phrase('learning.learnt.some-used-no-model', n => %s<modelless-runs>) if %s<modelless-runs>;
    @r.append: row-lines('spent:', $spend);
    my $tokens = %s<token-runs>
        ?? phrase('learning.learnt.tokens-over-the-runs-that-reported',
            tokens => count-text(%s<tokens>), n => %s<token-runs>)
        !! phrase('learning.learnt.a-figure-not-reported');
    @r.append: row-lines('tokens:', $tokens);
    my $retries = %s<retries> ?? phrase('learning.learnt.retries-as-well', n => %s<retries>) !! '';
    @r.append: row-lines('time:',
        phrase('learning.learnt.agent-time-over-the-runs', time => duration(%s<seconds>), n => %s<runs>) ~ $retries);
    my @said;
    @said.push(phrase('learning.learnt.runs-accepted', runs => %s<accepted>)) if %s<accepted>;
    @said.push(phrase('learning.learnt.runs-corrected', runs => %s<corrected>)) if %s<corrected>;
    @said.push(phrase('learning.learnt.runs-rejected', runs => %s<rejected>)) if %s<rejected>;
    @said.push(phrase('learning.learnt.runs-not-yet-said', runs => %s<unknown>)) if %s<unknown>;
    my $outcomes = @said ?? @said.join(', ') !! phrase('learning.learnt.no-outcomes-said');
    @r.append: row-lines('outcomes:',
        phrase('learning.learnt.finished-and-what-was-said', finished => %s<finished>, runs => %s<runs>, :$outcomes));
    # how often a person had to drive the work by hand, where a work
    # system said; the fewer the better, and only counted where known
    if %s<driven-runs> {
        @r.append: row-lines('stepped in:', how-often-a-person-stepped-in(%s<driven>, %s<stepped-in-runs>,
            %s<driven-runs>, %s<driven> / %s<driven-runs>));
    }
    @r.List;
}

sub sums-doc(%s --> Hash) is export {
    %(
        runs      => %s<runs>,
        finished  => %s<finished>,
        spend     => %(
            usd               => %s<usd>,
            runsReporting     => %s<priced-runs>,
            runsNotReporting  => %s<unpriced-runs>,
            runsWithoutAModel => %s<modelless-runs>,
        ),
        tokens    => (%s<token-runs>
            ?? %( total => %s<tokens>, runsReporting => %s<token-runs> )
            !! Nil),
        seconds   => %s<seconds>.Int,
        retries   => %s<retries>,
        outcomes  => %(
            accepted  => %s<accepted>,
            corrected => %s<corrected>,
            rejected  => %s<rejected>,
            unknown   => %s<unknown>,
        ),
        steppedIn => (%s<driven-runs> ?? stepped-in-doc(%s) !! Nil),
    );
}

#| How often a person stepped in, as the document says it.
my sub stepped-in-doc(%s --> Hash) {
    %(
        times        => %s<driven>,
        runs         => %s<stepped-in-runs>,
        runsReported => %s<driven-runs>,
    );
}

#| A lesson the evidence moved, as a document gives it.
sub moved-lesson-doc(%l --> Hash) is export {
    %(
        id   => %l<id>,
        from => %l<was>,
        to   => %l<state>,
        why  => (%l<history>[*-1]<why> // ''),
    );
}
