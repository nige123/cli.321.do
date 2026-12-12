unit module Do321::Evidence;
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
use Do321::RunDir;
use Do321::Keys;
use Do321::Learn;
use Do321::Adapter;

#| The evidence document's name: what `321 receipt show --json` prints.
constant SCHEMA-RUN-EVIDENCE is export = '321.run-evidence.v1';

#| Who said what came of a run, as a kind: a person, an agent, a check,
#| the agent itself, or the runs.  Only what the outcome recorded: a
#| judge that says what it is (`kind`) is taken at its word, and an
#| outcome that does not say is said not to.
sub judge-kind(%o --> Str) is export {
    return %o<judge><kind>.Str if %o<judge> ~~ Associative && (%o<judge><kind> // '') ne '';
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
    my @proposed = $place ne '' ?? lessons($place).grep({ ((.<provenance> // {})<runId> // (.<provenance> // {})<fromOutcome> // '') eq $rd.id }).map({ %( id => .<id>, text => .<text>, state => .<state> ) }).List !! ();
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

#| Whether the receipt is signed, and whether the signature holds under
#| this 321's own key: signed-here, signed-elsewhere (a key this machine
#| does not hold), broken, or unsigned.
sub signature-state(%r, IO::Path $home --> Hash) is export {
    return %( state => 'none' ) unless %r;
    my $sig = %r<signature>;
    return %( state => 'unsigned' ) unless $sig ~~ Associative && ($sig<value> // '') ne '';
    my $k = try load-key($home);
    return %( state => 'signed-elsewhere', keyId => ($sig<keyId> // '').Str ) unless $k && ($k<keyId> // '') eq ($sig<keyId> // '');
    my $ok = try verify-receipt(%r, $k<publicKey>);
    $ok.defined ?? %( state => 'verified', keyId => $ok.Str ) !! %( state => 'broken', keyId => ($sig<keyId> // '').Str, why => ($! ?? $!.message !! '').Str );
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
#| serve Mission Control and `321 receipt show`.
sub evidence-sections(%e --> List) is export {
    my %r = %e<receipt> // {};
    my @s;
    my sub section(Str $title, @rows) { @s.push(%( :$title, rows => @rows.grep(*.defined).List )) if @rows.grep(*.defined) }
    section('ASKED', [ ('', %e<request> || 'not recorded', %e<request> ?? '' !! 'dim'), ]);
    unless %r {
        section('HAPPENED', [ ('', 'no receipt yet: the run has not ended', 'dim'), ]);
        return @s.List;
    }
    my $status = (%r<status> // '').Str;
    my $agent = ((%r<agent> // {})<id> // '').Str;
    my $who = $agent.split('/').tail;
    section('HAPPENED', [
        ('status', $status, $status eq 'completed' | 'no_change' ?? 'ok' !! $status eq 'blocked' ?? 'wait' !! 'bad'),
        ((%r<summary> // '') ne '' ?? ("$who said", clip((%r<summary>).subst(/\s+/, ' ', :g), 240), 'dim') !! Any),
        ((%r<reasons> // []) ?? ('because', @(%r<reasons> // []).map({ $_ ~~ Associative ?? (.<why> // .<reason> // .<code> // '') !! $_ }).join('; '), 'wait') !! Any),
    ]);
    my %plan = %r<plan> // {};
    my %h = %r<harness> // {};
    my @because = @(((%r<authority> // {})<selection> // {})<because> // []);
    my @over = @(((%r<authority> // {})<selection> // {})<passedOver> // []);
    section('RAN', [
        ('agent', "$agent {(%r<agent> // {})<version> // ''}".trim, ''),
        ('harness', (harness-display((%h<adapter> // '').Str) ~ ((%h<version> // '') ne '' ?? ", {%h<version>}" !! '')), ''),
        ((%plan<modelName> // %plan<model> // '') ne '' ?? ('model', (%plan<modelName> // %plan<model>) ~ ((%plan<effort> // '') ne '' ?? ", {%plan<effort>} effort" !! ''), '') !! Any),
        (@because ?? ('chosen', @because.head.Str ~ (@over ?? "; {@over.elems} passed over" !! ''), 'dim') !! Any),
        ((%plan<evidence> // {}) ~~ Associative && (%plan<evidence><comparable> // 0) > 0
            ?? ('on evidence', "{%plan<evidence><comparable>} comparable runs, {%plan<evidence><judged> // 0} judged, {%plan<evidence><accepted> // 0} accepted: {%plan<evidence><basis> // ''}", 'dim') !! Any),
        ((%r<attempts> // []) > 1 ?? ('attempts', "{@(%r<attempts> // []).elems}", 'wait') !! Any),
    ]);
    my @files = @((%r<evidence> // {})<filesChanged> // []);
    # the runtime sees the workspace, not the hand: what changed there
    # while the run was on, by it or by anyone else working there
    section('CHANGED', [ @files
        ?? ('files', "{@files.elems} in its workspace while it ran: " ~ @files.head(6).join(', ') ~ (@files > 6 ?? ", and {@files - 6} more" !! ''), '')
        !! ('files', 'none in its workspace', 'dim'), ]);
    # what checked the work, each check as its own controller recorded it
    my @checks;
    for @((%r<evidence> // {})<controllers> // []) -> %c {
        for @(%c<checks> // []) -> %k {
            @checks.push(("{%c<name>} {%k<point>}", "{%k<result>}: {%k<reason> // ''}", (%k<result> // '') eq 'pass' ?? 'ok' !! (%k<result> // '') eq 'fail' ?? 'bad' !! 'wait'));
        }
    }
    # each check the package bound to the work, as 321 ran it after the agent stopped
    my @bound = @(%r<checks> // []).grep(Associative);
    for @bound -> %k {
        my $res = (%k<result> // '').Str;
        @checks.push(("check {%k<name>}", "$res: {%k<reason> // ''}" ~ ((%k<condition> // 0) > 0 ?? " (decides condition {%k<condition>})" !! ''),
            $res eq 'passed' ?? 'ok' !! $res eq 'failed' | 'tampered' ?? 'bad' !! 'wait'));
    }
    # each condition the package set, with the agent's own answer: its word,
    # not a check, unless a check the package bound to it passed
    for @(%r<conditions> // []).kv -> $i, $c {
        next unless $c ~~ Associative;
        my $what = (%e<conditions> // [])[$i] // "condition {$i + 1}";
        my @on = @bound.grep({ (.<condition> // 0) == $i + 1 && (.<result> // '') ne 'not_run' });
        my $checked = @on && @on.map(*<result>).all eq 'passed';
        @checks.push(('condition', "{$c<met> ?? 'met' !! 'not met'}, the agent says: $what" ~ (($c<proof> // '') ne '' ?? " ({$c<proof>})" !! '')
            ~ (@on ?? ($checked ?? '; its check passed' !! '; its check did not pass') !! ''), $checked ?? 'ok' !! 'wait'));
    }
    section('CHECKED', @checks ?? @checks !! [ ('', 'nothing checked this work as it ran', 'wait'), ]);
    # what nothing here establishes: said plainly, so it is never read as checked
    my @open;
    @open.push(('outcome', 'whether it did what was asked: nobody has said', 'wait')) unless %e<outcome>;
    @open.push(('tests', 'no test result is recorded in the receipt', 'dim')) unless @checks.first({ .[0].contains('test') }) || @bound.first({ (.<result> // '') ne 'not_run' });
    @open.push(('conditions', "the agent's answers, which 321 did not check", 'wait')) if @(%r<conditions> // []) && !@bound.first({ (.<condition> // 0) > 0 && (.<result> // '') ne 'not_run' });
    section('NOT ESTABLISHED', @open);
    my %a = %r<authority> // {};
    my @g = @(%a<guarantees> // []);
    my @held = @g.grep({ (.<status> // '') eq 'enforced' });
    my @not = @g.grep({ (.<status> // '') ne 'enforced' });
    section('AUTHORITY', [
        ('granted', @(%a<granted> // []).join(', ') || 'nothing', ''),
        ((%a<requested> // []) && @(%a<requested> // []).sort ne @(%a<granted> // []).sort ?? ('asked for', @(%a<requested> // []).join(', '), 'wait') !! Any),
        (@held ?? ('held to', @held.map({ "{.<name>} by {.<by> // 'harness'}" }).join(', '), 'dim') !! Any),
        (@not ?? ('not held', @not.map({ .<name> }).join(', '), 'wait') !! Any),
    ]);
    my %cost = %r<cost> // {};
    my $basis = (%cost<basis> // '').Str;
    section('TIME AND COST', [
        ('time', secs((%r<startedAt> // '').Str, (%r<endedAt> // '').Str) || 'not recorded', ''),
        ('cost', $basis eq 'harness' | 'mixed' ?? sprintf('$%.2f, as the harness reported it', (%cost<usd> // 0).Num)
               !! $basis eq 'none' ?? 'none: no model was called'
               !! 'not reported: the harness gave no figure, and none is guessed', $basis eq 'harness' | 'mixed' | 'none' ?? '' !! 'dim'),
        ((%cost<tokens> // 0) > 0 ?? ('tokens', "{%cost<tokens>}" ~ ((%cost<turns> // 0) ?? " over {%cost<turns>} turns" !! ''), 'dim') !! Any),
    ]);
    my %l = %e<lessons> // {};
    section('LESSONS', [
        (@(%l<applied> // []) ?? ('given', "{@(%l<applied> // []).elems} as advice: " ~ @(%l<applied> // []).join(', '), '') !! Any),
        (@(%l<proposed> // []) ?? ('learnt', @(%l<proposed> // []).map({ "{.<text>} ({.<state>})" }).join('; '), '') !! Any),
    ]);
    with %e<outcome> -> %o {
        section('SAID SINCE', [
            ((%o<cause> // '') ne '' ?? ('cause', "the {%o<cause>}" ~ ((%o<cause>) (elem) NOT-THE-AGENT ?? ': not the agent\'s, so it teaches the agent nothing' !! ''), 'dim') !! Any),
            ('outcome', "{%o<outcome>}, said by {%o<by> || 'someone unnamed'} ({%o<judgeKind>})" ~ ((%o<at> // '') ne '' ?? ", {%o<at>.substr(0, 10)}" !! ''), (%o<outcome> // '') eq 'accepted' ?? 'ok' !! (%o<outcome> // '') eq 'rejected' ?? 'bad' !! 'wait'),
            ((%o<note> // '') ne '' ?? ('why', %o<note>, 'dim') !! Any),
            ((%o<judge> ~~ Associative) && (%o<judge><met> // []) ?? ('met', @(%o<judge><met> // []).join('; '), 'ok') !! Any),
            ((%o<judge> ~~ Associative) && (%o<judge><unmet> // []) ?? ('not met', @(%o<judge><unmet> // []).join('; '), 'wait') !! Any),
            ((%o<judge> ~~ Associative) && (%o<judge><rework> // '') ne '' ?? ('rework', %o<judge><rework>, 'wait') !! Any),
            ('', 'kept beside the receipt; the receipt is unchanged', 'dim'),
        ]) if %o;
    }
    my %sg = %e<signature> // {};
    section('SIGNATURE', [ do given %sg<state> // 'none' {
        when 'verified'         { ('signed', "holds under this 321's key {%sg<keyId>}", 'ok') }
        when 'signed-elsewhere' { ('signed', "by key {%sg<keyId>}, not this 321's: 321 receipt verify FILE --key B64", 'wait') }
        when 'broken'           { ('signed', "does not hold: {%sg<why>}", 'bad') }
        default                 { ('unsigned', 'no key signed it: 321 key new makes one for later runs', 'dim') }
    }, ('', 'a signature says who recorded these claims and that they are unchanged, not that they are true', 'dim') ]);
    @s.List;
}
