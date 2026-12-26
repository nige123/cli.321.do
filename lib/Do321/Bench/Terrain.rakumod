# Copyright Nige Ltd. Author: Nigel Hamilton.
#| What an agent is told of earlier work, measured without a model.
#|
#| Made-up histories of work, each with facts planted in it that a later
#| step needs (a decision still standing, one that was overturned, two
#| findings that disagree, questions left open, evidence, work already
#| done).  Each is given to three arms under the same token budget:
#|
#|   A  conventional: every earlier report in the order it was written, as
#|      a conversation that saw the work would hold it, the oldest let go
#|      first when the budget is reached (as truncation or compaction
#|      does);
#|   B  need to know's dossier of the step, no sweep run;
#|   C  the same after a sweep, with the operation's digest.
#|
#| What is scored is what reached the context: each planted fact is
#| there, or reachable by an address that is there, or lost; an
#| overturned decision told as if it stood; a disagreement told as one.
#| Tokens are an estimate (characters / 4) and say so.  Whether an agent
#| then does the work better is a question for a model, and for the
#| costed plan in docs/terrain-measurement.md, not for this.
unit module Do321::Bench::Terrain;

use Do321::Operations;
use Do321::Operations::Sweep;
use Do321::Operations::NeedToKnow;
use Do321::Operations::Dossier;
use Do321::Settings;
use Do321::Words;

constant SCHEMA-TERRAIN-BENCH is export = '321.terrain-bench.v1';
constant ARMS is export = <A B C>;
constant ARM-WORDS is export = %(
    A => 'conventional: all earlier work in order, oldest let go first',
    B => 'dossier: need to know, no sweep',
    C => 'dossier after a sweep, with the digest',
);

my sub repo(IO::Path $at --> Str) {
    $at.mkdir;
    run('git', '-C', $at.Str, 'init', '-q', :out, :err).so;
    $at.Str;
}
my sub by(Str $who) { %( kind => 'agent', name => $who ) }

#| A long-lived operation: 600 actions over twelve steps, with an unrelated
#| operation beside it, and the facts the thirteenth step needs spread
#| through its history.
my sub long-lived(Str $p --> Hash) {
    new-operation($p, 'pay', :title('payments'));
    new-step($p, 'pay', "payments part $_", |($_ > 1 ?? (after => [$_ - 1]) !! ())) for 1..12;
    new-operation($p, 'docs', :title('documentation'));
    new-step($p, 'docs', 'rewrite the guides');
    my %at;
    for 1..600 -> $i {
        my $s = ($i - 1) div 50 + 1;
        my %t = do given $i {
            when 7   { %( headline => 'Money is held as integer pence', decisions => ['amounts are integer pence, never floats'],
                          findings => [ %( text => 'float rounding lost a penny in 1 of 3000 test refunds', basis => 'evidence', evidence => ['tests/test_money.py::test_rounding'] ), ] ) }
            when 40  { %( headline => 'Refunds post through the ledger', decisions => ['every refund posts through the ledger'] ) }
            when 250 { %( headline => 'The nightly settlement job looks safe to retry', findings => [ %( text => 'the nightly job is idempotent', basis => 'claim' ), ] ) }
            when 400 { %( headline => 'Chargebacks bypass the ledger', decisions => ['chargeback refunds bypass the ledger and post to disputes'],
                          links => [ %( rel => 'supersedes', to => %at<40> ), ] ) }
            when 520 { %( headline => 'Retrying settlement double-posts', findings => [ %( text => 'the nightly job double-posts when retried', basis => 'evidence', evidence => ['logs/settle-0412.txt'] ), ],
                          links => [ %( rel => 'contradicts', to => %at<250> ), ] ) }
            when 580 { %( headline => 'Refund approvals unclear', unresolved => ['who approves refunds over 500 pounds?'] ) }
            default  { %( headline => "routine payments change $i", summary => 'tidied a function, tests pass, nothing else of note',
                          |($i %% 25 ?? (decisions => ["minor choice $i"]) !! ()) ) }
        };
        my %made = add-report($p, 'pay', $s, %( status => 'completed', by => by(<b1ll 1da>[$i % 2]), |%t ));
        %at{$i} = %made<id>;
        %at{"a$i"} = %made<address>.subst('local/operation/', '');
        next unless $i %% 6;
        add-report($p, 'docs', 1, %(
            headline => "guide page $i reworded",
            status   => 'completed',
            by       => by('prompt'),
        ));
    }
    new-step($p, 'pay', 'add partial refunds', :after(12));
    %( step => 'pay/13', facts => %(
        decision      => ['amounts are integer pence, never floats', 'chargeback refunds bypass the ledger and post to disputes'],
        stale         => ['every refund posts through the ledger'],
        contradiction => [ ['the nightly job is idempotent', 'the nightly job double-posts when retried', %at<a250>, %at<a520>], ],
        open          => ['who approves refunds over 500 pounds?'],
        evidence      => ['float rounding lost a penny', 'tests/test_money.py::test_rounding', 'logs/settle-0412.txt'],
        unrelated     => ['guide page'] ) );
}

#| Work that stopped partway: what was finished must not be done again.
my sub interrupted(Str $p --> Hash) {
    new-operation($p, 'migrate', :title('invoice tables to the new schema'));
    new-step($p, 'migrate', 'plan the migration');
    new-step($p, 'migrate', 'migrate the tables', :after(1));
    add-report($p, 'migrate', 1, %( headline => 'Four tables, in order: customers, invoices, lines, payments', status => 'completed',
        decisions => ['migrate customers, invoices, lines, payments in that order'], by => by('b1ll') ));
    add-report($p, 'migrate', 1, %( headline => "planning note $_", status => 'completed', by => by('b1ll') )) for 1..30;
    add-report($p, 'migrate', 2, %( headline => 'Stopped after two tables', status => 'interrupted',
        summary => 'customers and invoices are migrated and verified; lines was not started',
        findings => [ %( text => 'customers and invoices migrated and verified', basis => 'evidence', evidence => ['migrate.log lines 1-220'] ), ],
        unresolved => ['lines has 40 rows with no invoice'], by => by('b1ll') ));
    %( step => 'migrate/2', facts => %(
        decision => ['migrate customers, invoices, lines, payments in that order'],
        done     => ['customers and invoices migrated and verified'],
        open     => ['lines has 40 rows with no invoice'],
        evidence => ['migrate.log lines 1-220'] ) );
}

#| An investigation over many small reports, whose evidence a fix needs.
my sub investigation(Str $p --> Hash) {
    new-operation($p, 'slow', :title('the slow report'));
    new-step($p, 'slow', 'find why the monthly report is slow');
    new-step($p, 'slow', 'make the monthly report fast', :after(1));
    for 1..120 -> $i {
        my %t = do given $i {
            when 30  { %( headline => 'The report runs one query per customer', findings => [ %( text => 'one query per customer: 4100 queries a run', basis => 'evidence', evidence => ['profile-0301.txt'] ), ] ) }
            when 75  { %( headline => 'The cache is not the cause', findings => [ %( text => 'the cache hit rate is 98 percent', basis => 'evidence', evidence => ['cache-stats.json'] ), ] ) }
            when 110 { %( headline => 'A guess about the index', findings => [ %( text => 'the date index may be unused', basis => 'hypothesis' ), ] ) }
            default  { %( headline => "looked at report module part $i", summary => 'read the code, nothing found' ) }
        };
        add-report($p, 'slow', 1, %( status => 'completed', by => by('b1ll'), |%t ));
    }
    %( step => 'slow/2', facts => %(
        evidence => ['one query per customer: 4100 queries a run', 'profile-0301.txt', 'the cache hit rate is 98 percent'],
        hypothesis => ['the date index may be unused'] ) );
}

constant SCENARIOS is export = %(
    long-lived    => &long-lived,
    interrupted   => &interrupted,
    investigation => &investigation,
);
constant SCENARIO-WORDS is export = %(
    long-lived    => '600 actions over 12 steps, and an operation beside it',
    interrupted   => 'a step that stopped after two of four tables',
    investigation => '120 small findings, three of them matter',
);

#| What arm A is told: every report in the order written, newest kept
#| when the budget is reached.
sub conventional-context(Str $place, Int $budget --> Str) is export {
    # in the order written: ids are made in order, timestamps can tie
    my @t = all-reports($place).sort(*<id>);
    my @kept;
    my $used = 0;
    for @t.reverse -> %t {
        my $line = "{%t<address>.subst('local/operation/', '')}: {report-text(%t, 'summary')}";
        last if $used + tokens-of($line) > $budget;
        $used += tokens-of($line);
        @kept.unshift($line);
    }
    @kept.join("\n");
}

#| Is a fact's text reachable from what was told: in an address the
#| context gives (a report, a digest part), one step away.
my sub reachable(Str $place, Str $context, Str $fact --> Bool) {
    for $context.comb(/ <[a..z0..9-]>+ '/' [ 'digest/' \d+ ['#' <[a..z]>+]? | \d+ '/' \d+ ] /).unique -> $a {
        my %r = resolve($place, $a);
        next if %r<error>;
        my $body = %r<kind> eq 'digest'
            ?? digest-text(%r<digest>, 'full')
            !! report-text(%r<report>, 'summary') ~ ' ' ~ (%r<report><findings> // []).map({ |(.<evidence> // []) }).join(' ');
        return True if $body.contains($fact);
    }
    False;
}

#| Score one context against a scenario's facts.
sub score-context(Str $place, Str $context, %facts --> Hash) is export {
    my %s;
    for <decision done open evidence hypothesis> -> $k {
        my @f = @(%facts{$k} // []);
        next unless @f;
        %s{$k} = how-the-facts-fared($place, $context, @f);
    }
    with %facts<stale> -> @f {
        %s<stale-as-standing> = stale-told-as-standing($context, @f);
    }
    with %facts<contradiction> -> @pairs {
        %s<contradiction> = how-the-disagreements-fared($context, @pairs);
    }
    with %facts<unrelated> -> @f {
        %s<unrelated-share> = unrelated-share($context, @f);
    }
    %s;
}

#| Of one kind of fact: how many were told, how many can be reached from
#| what was told, and how many were lost.
my sub how-the-facts-fared(Str $place, Str $context, @f --> Hash) {
    my $here = @f.grep({ $context.contains($_) }).elems;
    my $reach = @f.grep({ !$context.contains($_) && reachable($place, $context, $_) }).elems;
    %(
        of        => @f.elems,
        told      => $here,
        reachable => $reach,
        lost      => @f.elems - $here - $reach,
    );
}

#| How many overturned decisions were told as if they stood: on a line
#| that does not say they were superseded.
my sub stale-told-as-standing(Str $context, @f) {
    @f.grep(-> $f {
        $context.lines.first({ .contains($f) && !.lc.contains('supersed') && !.lc.contains('overturned') })
    }).elems;
}

#| Of the disagreements: how many had both sides told, and how many were
#| told as a disagreement, on a line that says so and names both sides,
#| by what they said or by their addresses.
my sub how-the-disagreements-fared(Str $context, @pairs --> Hash) {
    my ($both, $marked) = 0, 0;
    for @pairs -> ($a, $b, $at-a = '', $at-b = '') {
        $both++ if $context.contains($a) and $context.contains($b);
        $marked++ if $context.lines.first({ .lc.contains('contradict')
            && ((.contains($a) && .contains($b)) || ($at-a ne '' && .contains($at-a) && .contains($at-b))) });
    }
    %(
        of        => @pairs.elems,
        both-told => $both,
        marked    => $marked,
    );
}

#| The share of the lines told that come from work the step does not
#| depend on.
my sub unrelated-share(Str $context, @f) {
    my @l = $context.lines;
    @l ?? (@l.grep(-> $l { @f.first({ $l.contains($_) }) }).elems / @l.elems).round(0.01) !! 0;
}

#| Build a scenario under $root, give it to each arm, score each.
sub run-scenario(Str $name, IO::Path $root, Int :$budget = DOSSIER-BUDGET --> List) is export {
    my &build = SCENARIOS{$name} // die phrase('bench.terrain.no-scenario-is-called', :$name);
    my $p = repo($root.add($name));
    my %sc = build($p);
    my @rows;
    for ARMS -> $arm {
        sweep-operation($p, %sc<step>.split('/')[0]) if $arm eq 'C';
        my $t = now;
        my $context = context-for-arm($arm, $p, %sc<step>, $budget);
        my $ms = ((now - $t) * 1000).round(0.1);
        @rows.push(%(
            schema     => SCHEMA-TERRAIN-BENCH,
            scenario   => $name,
            arm        => $arm,
            :$budget,
            tokens     => tokens-of($context),
            tokenBasis => TOKEN-BASIS,
            ms         => $ms,
            all-tokens => tokens-of(conventional-context($p, 10 ** 9)),
            score      => score-context($p, $context, %sc<facts>),
        ));
    }
    @rows.List;
}

#| Did a context keep every planted fact, told or reachable, and tell
#| nothing that was overturned as if it stood?
sub kept-every-fact(%score --> Bool) is export {
    my @kinds = <decision done open evidence hypothesis>.grep({ %score{$_}:exists });
    return False if @kinds.first({ %score{$_}<lost> > 0 }).defined;
    not so %score<stale-as-standing>;
}

constant DOSSIER-ARM          is export = 'dossier';
constant ALL-EARLIER-WORK-ARM is export = 'all-earlier-work';

#| The scenarios as results a paired comparison reads: a step's dossier
#| against every earlier report in order, under the same budget.  A
#| side is accepted when it kept every fact; what it was told is its
#| tokens.  No model: this is what reached the context, not what an
#| agent then did with it.
sub dossier-against-all-earlier-work(IO::Path $root --> List) is export {
    my @rows = SCENARIOS.keys.sort.map({ |run-scenario($_, $root) }).grep({ .<arm> eq 'A' | 'B' });
    @rows.map(-> %row {
        %(
            task       => %row<scenario>,
            arm        => (%row<arm> eq 'B' ?? DOSSIER-ARM !! ALL-EARLIER-WORK-ARM),
            accepted   => kept-every-fact(%row<score>),
            toldTokens => %row<tokens>,
            costBasis  => 'none',
        )
    }).List;
}

#| What an arm is told at the step: arm A every report as it was written,
#| arms B and C the step's dossier.
my sub context-for-arm($arm, Str $p, $step, Int $budget --> Str) {
    return conventional-context($p, $budget) if $arm eq 'A';
    my %c = compile-dossier($p, $step, :$budget);
    %c<error> ?? "ERROR %c<error>" !! %c<lines>.join("\n");
}

my sub cell($k --> Str) { $k ?? "{$k<told>}+{$k<reachable>}/{$k<of>}" !! '-' }

#| The results as a table a person reads, and the words to read it by.
sub terrain-report(@rows --> Str) is export {
    my @out = phrase('bench.terrain.what-reached-the-context');
    @out.push: phrase('bench.terrain.tokens-are-an-estimate', basis => TOKEN-BASIS);
    for @rows.map(*<scenario>).unique -> $s {
        my @r = @rows.grep(*<scenario> eq $s);
        @out.append(scenario-lines($s, @r));
    }
    @out.push: '';
    @out.push: "$_  " ~ ARM-WORDS{$_} for ARMS;
    @out.push: phrase('bench.terrain.what-stale-and-contra-count');
    @out.push: phrase('bench.terrain.what-unrelated-counts');
    @out.join("\n") ~ "\n";
}

#| One scenario's part of the report: what it is, the heads, and a row for
#| each arm.
my sub scenario-lines($s, @r --> List) {
    my @out = '';
    @out.push: phrase('bench.terrain.a-scenario-and-its-size',
        scenario => $s, what-it-is => SCENARIO-WORDS{$s},
        all-tokens => @r[0]<all-tokens>, budget => @r[0]<budget>);
    @out.push: sprintf('  %-3s %7s %7s  %-9s %-9s %-9s %-9s %-6s %-8s %s',
        <arm tokens ms decision done open evidence stale contra unrelated>);
    for @r -> %r {
        my %s = %r<score>;
        @out.push: sprintf('  %-3s %7d %7s  %-9s %-9s %-9s %-9s %-6s %-8s %s', %r<arm>, %r<tokens>, %r<ms>,
            cell(%s<decision>), cell(%s<done>), cell(%s<open>), cell(%s<evidence>),
            %s<stale-as-standing>.defined ?? ~%s<stale-as-standing> !! '-',
            %s<contradiction> ?? "{%s<contradiction><marked>}/{%s<contradiction><of>}" !! '-',
            %s<unrelated-share>.defined ?? ~%s<unrelated-share> !! '-');
    }
    @out.List;
}
