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

sub learn-say(Env $env, @lines) is export { $env.stdout.say($_) for @lines }

sub who-am-i(--> Str) is export { (%*ENV<USER> // 'someone') }

#| The place a command is typed in: the repository of --workspace, or of
#| this directory; '' when it is in none.
sub place-here(Global $g --> Str) is export { place-of(resolve-workspace($g.workspace)[0]) }

#| What to say, and the one thing to do, where there is no repository.
sub no-place(Env $env, Str $what, Str $then --> Int) is export {
    $env.stderr.say("321: this directory is in no repository, so $what");
    $env.stderr.say(next-text('work from inside the repository, or name it', "321 --workspace <repo> $then"));
    EXIT-USAGE;
}

sub since-text(Int $days --> Str) is export { $days == 1 ?? 'the last day' !! "the last $days days" }

#| What a set of runs came to, as rows a person reads.
sub sum-rows(%s --> List) is export {
    my @r;
    my $spend = %s<priced-runs>
        ?? money(%s<usd>) ~ ", reported by the harness for {many-of(%s<priced-runs>, 'run')}"
        !! 'nothing reported';
    $spend ~= "; {many-of(%s<unpriced-runs>, 'run')} reported no cost: unknown, not free" if %s<unpriced-runs>;
    $spend ~= "; {many-of(%s<modelless-runs>, 'run')} used no model" if %s<modelless-runs>;
    @r.append: row-lines('spent:', $spend);
    my $tokens = %s<token-runs>
        ?? count-text(%s<tokens>) ~ " over {many-of(%s<token-runs>, 'run')} that reported them"
        !! 'not reported';
    @r.append: row-lines('tokens:', $tokens);
    my $retries = %s<retries> ?? ", {many-of(%s<retries>, 'retry').subst('retrys', 'retries')}" !! '';
    @r.append: row-lines('time:', duration(%s<seconds>) ~ " of agent time over {many-of(%s<runs>, 'run')}" ~ $retries);
    my @said;
    @said.push("{%s<accepted>} accepted") if %s<accepted>;
    @said.push("{%s<corrected>} corrected") if %s<corrected>;
    @said.push("{%s<rejected>} rejected") if %s<rejected>;
    @said.push("{%s<unknown>} not yet said") if %s<unknown>;
    my $outcomes = @said ?? @said.join(', ') !! 'none';
    @r.append: row-lines('outcomes:', "{%s<finished>} of {%s<runs>} finished; " ~ $outcomes);
    # how often a person had to drive the work by hand, where a work
    # system said; the fewer the better, and only counted where known
    if %s<driven-runs> {
        @r.append: row-lines('stepped in:', "{many-of(%s<driven>, 'time')} on {%s<stepped-in-runs>} of the "
            ~ "{many-of(%s<driven-runs>, 'run')} a work system reported on"
            ~ sprintf(', %.1f a run', %s<driven> / %s<driven-runs>));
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
