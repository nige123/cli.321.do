# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Evidence;
#| What a run's receipt shows, in the order a person asks it: what was
#| asked, what happened, what ran it, what changed, what was checked and
#| what was not, the authority used, the time and cost, the lessons, what
#| was said of it since, and the signature.  Every row comes from the
#| receipt or a record kept beside it, and says which; nothing is
#| inferred.  The receipt itself is never changed: an outcome said later
#| stands beside it, with who said it.
#|
#| A signed receipt says who recorded these claims and that they are as
#| recorded.  It does not say they are true; the view says so.

use Do321::JSON :DEFAULT;
use Do321::Run::Dir;
use Do321::Trust::Keys;
use Do321::Learn;
use Do321::Learn::Value;
use Do321::Learn::Outcomes;
use Do321::Harness::Adapter;
use Do321::Run::Evidence::Words;
use Do321::Words;

#| The evidence document's name: what `321 receipt show --json` prints.
constant SCHEMA-RUN-EVIDENCE is export = '321.run-evidence.v1';

#| Who said what came of a run, as a kind: a person, an agent, a check,
#| the agent itself, or the runs.  Only what the outcome recorded: a
#| judge that says what it is (`kind`) is taken at its word, and an
#| outcome that does not say is said not to.
sub judge-kind(%o --> Str) is export {
    return %o<judge><kind>.Str if %o<judge> ~~ Associative and (%o<judge><kind> // '') ne '';
    return 'evidence' if (%o<by> // '') eq 'EVIDENCE';
    # a name alone says nothing of who is behind it: never read as a person
    'judge not said';
}

#| Everything known of one run, as data: the receipt untouched, and what
#| was kept beside it.  Throws nothing; a run with no receipt yet has an
#| empty one.
sub run-evidence(RunDir $rd, IO::Path $home --> Hash) is export {
    my %r = $rd.receipt;
    my %run = $rd.run;
    my $p = (try read-json-file($rd.package-file)) // {};
    $p = {} unless $p ~~ Associative;
    my $request = (%run<request> // '').Str;
    $request = (($p<objective> // '') ~~ Str ?? $p<objective> !! '').Str if $request eq '';
    # what the package asked be true at the end, in its own order and words
    my @asked = @((($p<completion> // {}) ~~ Associative ?? ($p<completion><conditions> // []) !! [])).map(*.Str).List;
    my %applied = runs-applied($home){$rd.id} // {};
    my %said = run-outcomes($home){$rd.id} // {};
    my $place = (%applied<place> // '').Str;
    my @proposed = $place ne '' ?? lessons-proposed-by($rd, $place) !! ();
    %(
        schema => SCHEMA-RUN-EVIDENCE,
        runId => $rd.id,
        request => $request.subst(/\s+/, ' ', :g),
        conditions => @asked,
        receipt => %r,
        signature => signature-state(%r, $home),
        lessons => %( applied => @(%applied<lessons> // []).List, proposed => @proposed, place => $place ),
        outcome => %said ?? %( |%said, judgeKind => judge-kind(%said) ) !! %(),
    );
}

#| The lessons this run proposed in its place, as the view shows them.
my sub lessons-proposed-by($rd, Str $place --> List) {
    my @mine = lessons($place).grep({
        ((.<provenance> // {})<runId> // (.<provenance> // {})<fromOutcome> // '') eq $rd.id
    });
    @mine.map({ %( id => .<id>, text => .<text>, state => .<state> ) }).List;
}

#| Whether the receipt is signed, and whether the signature holds under
#| this 321's own key: signed-here, signed-elsewhere (a key this machine
#| does not hold), broken, or unsigned.
sub signature-state(%r, IO::Path $home --> Hash) is export {
    return %( state => 'none' ) unless %r;
    my $sig = %r<signature>;
    return %( state => 'unsigned' ) if $sig !~~ Associative or ($sig<value> // '') eq '';
    my $k = try load-key($home);
    return %( state => 'signed-elsewhere', keyId => ($sig<keyId> // '').Str )
        if not $k or ($k<keyId> // '') ne ($sig<keyId> // '');
    my $ok = try verify-receipt(%r, $k<publicKey>);
    return %( state => 'verified', keyId => $ok.Str ) if $ok.defined;
    %(
        state => 'broken',
        keyId => ($sig<keyId> // '').Str,
        why   => ($! ?? $!.message !! '').Str
    );
}

#| Words cut to about $n characters at a space, marked where they were cut.
my sub clip(Str $t, Int $n --> Str) {
    return $t if $t.chars <= $n;
    my $cut = $t.substr(0, $n).rindex(' ') // $n;
    $t.substr(0, $cut) ~ ' …';
}

my sub secs(Str $a, Str $b --> Str) {
    my $s = (try DateTime.new($a)) // return '';
    my $e = (try DateTime.new($b)) // return '';
    my $n = ($e - $s).Int;
    $n < 0 ?? '' !! duration($n);
}

#| The view: a list of sections, each %( title, rows ), a row
#| (key, text, tone), the tone one of '' ok wait bad dim.  The same rows
#| serve Mission Control and `321 receipt show`.  A section with no rows
#| is not shown, and a row that is not defined is not one.
sub evidence-sections(%e --> List) is export {
    my %r = %e<receipt> // {};
    my @s;
    my sub section(Str $title, @rows) {
        @s.push(%( :$title, rows => @rows.grep(*.defined).List )) if @rows.grep(*.defined);
    }
    section('ASKED', [ ('', %e<request> || phrase('run.evidence.not-recorded'), %e<request> ?? '' !! 'dim'), ]);
    unless %r {
        section('HAPPENED', [ ('', phrase('run.evidence.no-receipt-yet-the-run-has-not-ended'), 'dim'), ]);
        return @s.List;
    }
    # each check the package bound to the work, as 321 ran it after the agent stopped
    my @bound = @(%r<checks> // []).grep(Associative);
    my @checks = |controller-check-rows(%r), |bound-check-rows(@bound), |condition-rows(%e, %r, @bound);
    section('HAPPENED', happened-rows(%r));
    section('RAN', ran-rows(%r));
    section('CHANGED', changed-rows(%r));
    section('CHECKED', @checks ?? @checks !! [ ('', phrase('run.evidence.nothing-checked-this-work'), 'wait'), ]);
    section('NOT ESTABLISHED', not-established-rows(%e, %r, @checks, @bound));
    section('AUTHORITY', authority-rows(%r));
    section('TIME AND COST', time-and-cost-rows(%r));
    section('LESSONS', lesson-rows(%e<lessons> // {}));
    section('SAID SINCE', said-since-rows(%e<outcome>)) if %e<outcome>;
    section('SIGNATURE', signature-rows(%e<signature> // {}));
    @s.List;
}

my sub happened-rows(%r) {
    my $status = (%r<status> // '').Str;
    my $who = ((%r<agent> // {})<id> // '').Str.split('/').tail;
    [
        ('status', $status, $status eq 'completed' | 'no_change' ?? 'ok' !! $status eq 'blocked' ?? 'wait' !! 'bad'),
        ((%r<summary> // '') ne '' ?? ("$who said", clip((%r<summary>).subst(/\s+/, ' ', :g), 240), 'dim') !! Any),
        ((%r<reasons> // []) ?? ('because', reasons-in-words(%r), 'wait') !! Any),
    ];
}

my sub reasons-in-words(%r --> Str) {
    @(%r<reasons> // []).map({ $_ ~~ Associative ?? (.<why> // .<reason> // .<code> // '') !! $_ }).join('; ');
}

my sub ran-rows(%r) {
    my $agent = ((%r<agent> // {})<id> // '').Str;
    my %plan = %r<plan> // {};
    my %h = %r<harness> // {};
    my @because = @(((%r<authority> // {})<selection> // {})<because> // []);
    my @over = @(((%r<authority> // {})<selection> // {})<passedOver> // []);
    my $version = (%h<version> // '') ne '' ?? ", {%h<version>}" !! '';
    my $effort = (%plan<effort> // '') ne ''
        ?? phrase('run.evidence.and-the-effort-asked-of-it', effort => %plan<effort>)
        !! '';
    [
        ('agent', "$agent {(%r<agent> // {})<version> // ''}".trim, ''),
        ('harness', (harness-display((%h<adapter> // '').Str) ~ $version), ''),
        ((%plan<modelName> // %plan<model> // '') ne ''
            ?? ('model', (%plan<modelName> // %plan<model>) ~ $effort, '')
            !! Any),
        (@because
            ?? ('chosen', @because.head.Str ~ (@over
                ?? phrase('run.evidence.and-so-many-passed-over', harnesses => @over.elems)
                !! ''), 'dim')
            !! Any),
        ((%plan<evidence> // {}) ~~ Associative && (%plan<evidence><comparable> // 0) > 0
            ?? ('on evidence', what-the-plan-rests-on(%plan<evidence>), 'dim')
            !! Any),
        ((%r<attempts> // []) > 1 ?? ('attempts', "{@(%r<attempts> // []).elems}", 'wait') !! Any),
    ];
}

my sub what-the-plan-rests-on(%ev --> Str) {
    phrase('run.evidence.the-plan-rested-on-these-runs',
        comparable => %ev<comparable>, judged => %ev<judged> // 0,
        accepted => %ev<accepted> // 0, basis => %ev<basis> // '');
}

#| The runtime sees the workspace, not the hand: what changed there while
#| the run was on, by it or by anyone else working there.
my sub changed-rows(%r) {
    my @files = @((%r<evidence> // {})<filesChanged> // []);
    my $more = @files > 6 ?? phrase('run.evidence.and-so-many-more-files', files => @files - 6) !! '';
    [ @files
        ?? ('files',
            phrase('run.evidence.files-changed-while-it-ran',
                files => @files.elems, the-first-few => @files.head(6).join(', '),
                and-more => $more),
            '')
        !! ('files', phrase('run.evidence.none-changed-in-its-workspace'), 'dim'), ];
}

#| What checked the work, each check as its own controller recorded it.
my sub controller-check-rows(%r) {
    my @rows;
    for @((%r<evidence> // {})<controllers> // []) -> %c {
        @rows.push(controller-check-row(%c, $_)) for @(%c<checks> // []);
    }
    @rows;
}

my sub controller-check-row(%c, %k --> List) {
    my $tone = (%k<result> // '') eq 'pass' ?? 'ok' !! (%k<result> // '') eq 'fail' ?? 'bad' !! 'wait';
    ("{%c<name>} {%k<point>}", "{%k<result>}: {%k<reason> // ''}", $tone);
}

my sub bound-check-rows(@bound) {
    my @rows;
    for @bound -> %k {
        my $res = (%k<result> // '').Str;
        my $decides = (%k<condition> // 0) > 0
            ?? phrase('run.evidence.it-decides-the-condition', condition => %k<condition>)
            !! '';
        my $tone = $res eq 'passed' ?? 'ok' !! $res eq 'failed' | 'tampered' ?? 'bad' !! 'wait';
        @rows.push(("check {%k<name>}", "$res: {%k<reason> // ''}" ~ $decides, $tone));
    }
    @rows;
}

#| Each condition the package set, with the agent's own answer: its word,
#| not a check, unless a check the package bound to it passed.
my sub condition-rows(%e, %r, @bound) {
    my @rows;
    for @(%r<conditions> // []).kv -> $i, $c {
        next unless $c ~~ Associative;
        my $what = (%e<conditions> // [])[$i] // phrase('run.evidence.the-condition-numbered', number => $i + 1);
        my @on = @bound.grep({ (.<condition> // 0) == $i + 1 && (.<result> // '') ne 'not_run' });
        my $checked = @on && @on.map(*<result>).all eq 'passed';
        my $proof = ($c<proof> // '') ne '' ?? " ({$c<proof>})" !! '';
        my $check = @on
            ?? ($checked
                ?? phrase('run.evidence.and-its-check-passed')
                !! phrase('run.evidence.and-its-check-did-not-pass'))
            !! '';
        @rows.push(('condition', the-agent-says-of-the-condition($c<met>, $what) ~ $proof ~ $check,
            $checked ?? 'ok' !! 'wait'));
    }
    @rows;
}

#| What nothing here establishes: said plainly, so it is never read as checked.
my sub not-established-rows(%e, %r, @checks, @bound) {
    my @open;
    @open.push(('outcome', phrase('run.evidence.nobody-has-said-whether-it-did-it'), 'wait')) unless %e<outcome>;
    @open.push(('tests', phrase('run.evidence.no-test-result-is-recorded'), 'dim'))
        if not @checks.first({ .[0].contains('test') }) and not @bound.first({ (.<result> // '') ne 'not_run' });
    my $a-check-was-run = @bound.first({ (.<condition> // 0) > 0 && (.<result> // '') ne 'not_run' }).defined;
    @open.push(('conditions', phrase('run.evidence.the-agents-answers-unchecked'), 'wait'))
        if @(%r<conditions> // []) and not $a-check-was-run;
    @open;
}

my sub authority-rows(%r) {
    my %a = %r<authority> // {};
    my @g = @(%a<guarantees> // []);
    my @held = @g.grep({ (.<status> // '') eq 'enforced' });
    my @not = @g.grep({ (.<status> // '') ne 'enforced' });
    [
        ('granted', @(%a<granted> // []).join(', ') || phrase('run.evidence.nothing-was-granted'), ''),
        ((%a<requested> // []) && @(%a<requested> // []).sort ne @(%a<granted> // []).sort
            ?? ('asked for', @(%a<requested> // []).join(', '), 'wait')
            !! Any),
        (@held
            ?? ('held to',
                @held.map({ phrase('run.evidence.held-to-it-by',
                    guarantee => .<name>, holder => .<by> // 'harness') }).join(', '),
                'dim')
            !! Any),
        (@not ?? ('not held', @not.map({ .<name> }).join(', '), 'wait') !! Any),
    ];
}

my sub time-and-cost-rows(%r) {
    my %cost = %r<cost> // {};
    my $basis = (%cost<basis> // '').Str;
    my $turns = (%cost<turns> // 0) ?? phrase('run.evidence.over-so-many-turns', turns => %cost<turns>) !! '';
    [
        ('time', secs((%r<startedAt> // '').Str, (%r<endedAt> // '').Str) || phrase('run.evidence.not-recorded'), ''),
        ('cost', $basis eq 'harness' | 'mixed' ?? cost-as-the-harness-reported-it((%cost<usd> // 0).Num)
               !! $basis eq 'none' ?? phrase('run.evidence.no-cost-for-no-model-was-called')
               !! phrase('run.evidence.cost-not-reported-and-none-guessed'),
               $basis eq 'harness' | 'mixed' | 'none' ?? '' !! 'dim'),
        ((%cost<tokens> // 0) > 0 ?? ('tokens', "{%cost<tokens>}" ~ $turns, 'dim') !! Any),
    ];
}

my sub lesson-rows(%l) {
    my @applied = @(%l<applied> // []);
    my @proposed = @(%l<proposed> // []);
    [
        (@applied
            ?? ('given',
                phrase('run.evidence.lessons-given-as-advice',
                    lessons => @applied.elems, their-ids => @applied.join(', ')),
                '')
            !! Any),
        (@proposed ?? ('learnt', @proposed.map({ "{.<text>} ({.<state>})" }).join('; '), '') !! Any),
    ];
}

#| What was said of the run after it ended, and by whom.
my sub said-since-rows(%o) {
    my $not-the-agent = (%o<cause> // '') ne '' && (%o<cause>) (elem) NOT-THE-AGENT
        ?? phrase('run.evidence.it-teaches-the-agent-nothing') !! '';
    my $on = (%o<at> // '') ne '' ?? ", {%o<at>.substr(0, 10)}" !! '';
    my $tone = (%o<outcome> // '') eq 'accepted' ?? 'ok' !! (%o<outcome> // '') eq 'rejected' ?? 'bad' !! 'wait';
    my %judge = %o<judge> ~~ Associative ?? %o<judge> !! %();
    [
        ((%o<cause> // '') ne ''
            ?? ('cause', phrase('run.evidence.the-cause-that-was-said', cause => %o<cause>) ~ $not-the-agent, 'dim')
            !! Any),
        ('outcome', the-outcome-and-who-said-it(%o<outcome>, %o<by>, %o<judgeKind>) ~ $on, $tone),
        ((%o<note> // '') ne '' ?? ('why', %o<note>, 'dim') !! Any),
        ((%o<judge> ~~ Associative) && (%judge<met> // []) ?? ('met', @(%judge<met> // []).join('; '), 'ok') !! Any),
        ((%o<judge> ~~ Associative) && (%judge<unmet> // [])
            ?? ('not met', @(%judge<unmet> // []).join('; '), 'wait')
            !! Any),
        ((%o<judge> ~~ Associative) && (%judge<rework> // '') ne '' ?? ('rework', %judge<rework>, 'wait') !! Any),
        ('', phrase('run.evidence.kept-beside-the-receipt'), 'dim'),
    ];
}

my sub signature-rows(%sg) {
    [ do given %sg<state> // 'none' {
        when 'verified'         {
            ('signed', phrase('run.evidence.it-holds-under-this-key', key-id => %sg<keyId>), 'ok')
        }
        when 'signed-elsewhere' {
            ('signed', phrase('run.evidence.signed-by-a-key-not-held-here', key-id => %sg<keyId>), 'wait')
        }
        when 'broken'           {
            ('signed', phrase('run.evidence.the-signature-does-not-hold', why => %sg<why>), 'bad')
        }
        default                 { ('unsigned', phrase('run.evidence.no-key-signed-it'), 'dim') }
    }, ('', phrase('run.evidence.what-a-signature-says'), 'dim') ];
}
