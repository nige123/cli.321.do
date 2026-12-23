# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Names;

#| Harnesses as Mission Control shows them: a name a person reads beside
#| the agent's own name, and what each can do, in words.  The
#| words come from what each adapter claims to enforce (its enforcement
#| map), never from a list kept here by provider, so a new adapter is
#| described the day it is registered.  An agent is the crew; a harness is
#| the engine it runs on; the screen leads with the agent.

use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Harness::Registry;
use Do321::CLI::Env;
use Do321::Harness::Versions;
use Do321::Words;

#| The capability report's name: what `321 harness can --json` prints.
constant SCHEMA-HARNESS-CAPABILITIES is export = '321.harness-capabilities.v1';

#| Display names: each adapter's own label, said when it is registered.
sub harness-name(Str $adapter --> Str) is export { known-registry(); harness-display($adapter) }

#| The adapters `321 run` will drive: the runtime's own set.  The
#| registry is named in full here: the agent registry exports a class
#| that also answers to the bare name, and whichever was loaded last
#| would be the one meant.
sub runtime-registry(--> Do321::Harness::Registry::Registry) is export { default-registry($*ERR) }

#| Every adapter this build knows: today, the runtime's own set.  An
#| adapter known here but not in the runtime's set would be shown as
#| installed and not driven.
my $known;
sub known-registry(--> Do321::Harness::Registry::Registry) is export {
    return $known with $known;
    $known = runtime-registry();
}

#| The harnesses here, as the screen lists them: each asked whether it is
#| installed, and at what version.  Asking takes seconds, so the screen
#| asks on a thread of its own.  The list is finished before it is handed
#| back: a lazy one would leave the asking to whoever read it first, and
#| that is the screen's own thread, which would then stand still.
sub harnesses-here(Registry :$registry = known-registry() --> List) is export {
    $registry.all.grep({ !$registry.hidden{.name} }).map(-> $a {
        my $d = $a.detect;
        %(
            adapter   => $a.name,
            display   => harness-name($a.name),
            version   => $d.version.Str,
            available => so $d.available,
        )
    }).eager.List;
}

#| What a harness enforces and what it cannot, as feature names: the same
#| words `321`'s harness screens and its refusals use.  Straight from the
#| adapter's own enforcement map, in the protocol's order.
sub abilities(Adapter $a --> Hash) is export {
    my %e = $a.enforcement;
    %( enforces => [ features().grep({ %e{$_} }) ], cannot => [ features().grep({ !%e{$_} }) ] );
}

#| What policy held a run's harness to, as its receipt says, in words for
#| a person; '' when the receipt names nothing.
sub held-words(%receipt --> Str) is export {
    my $h = (%receipt<harness> // {})<held>;
    return '' unless $h ~~ Associative;
    my @w;
    @w.push(phrase('harness.names.its-workspace-and-nothing-else')) if ($h<reach> // '') eq 'workspace';
    @w.push(phrase('harness.names.keeping-nothing-of-the-work')) if ($h<state> // '') eq 'none';
    @w.join('; ');
}

#| What a steer does on this harness, in one line for the person who sent it.
sub steer-note(Str $adapter --> Str) is export {
    my $a = known-registry().get($adapter) // return phrase('harness.names.sent-taken-when-it-can');
    my %e = $a.enforcement;
    %e{FEAT-LIVE-STEER} ?? phrase('harness.names.sent-and-handed-over-now', harness => harness-name($adapter))
        !! phrase('harness.names.sent-and-taken-when-the-step-ends', harness => harness-name($adapter));
}

#| One record per known harness: what it is, whether it is here, whether
#| the runtime drives it, and what it can do.
my ($records, $records-at) = (List, 0e0);
sub harness-records(--> List) is export {
    # detection starts processes: a screen asks often, the answer is kept a while
    return @$records if $records.defined and now.Num - $records-at < 30;
    $records-at = now.Num;
    $records = fresh-records();
    @$records;
}

#| What a harness has of its own, capability by capability, and how far
#| each has been taken.  Five things are kept apart, since each is a
#| different claim:
#|   advertised   the adapter says the harness has it
#|   discovered   something of it was found on this machine
#|   available    it can be used here now (`reason` says why not)
#|   authorised   never said here: a run may use it only under the grant
#|                named in `grant`, and a report about a machine grants nothing
#|   verified     a run through 321 used it on the real harness (version, day)
sub native-report(Adapter $a, Bool $installed --> Hash) is export {
    my %n = $a.native;
    %( %n.keys.sort.map(-> $cap { $cap => native-entry($a, $cap, %n{$cap}, $installed) }) );
}

#| One native capability of the report: the five claims kept apart.
my sub native-entry(Adapter $a, $cap, $entry, Bool $installed --> Hash) {
    my %c = $entry;
    my $why = $installed
        ?? $a.native-here($cap)
        !! 'not found: ' ~ phrase('harness.names.the-harness-is-not-installed-here');
    %(
        means      => (%c<means> // '').Str,
        how        => (%c<how> // '').Str,
        grant      => $cap,
        advertised => True,
        discovered => !$why.starts-with('not found'),
        available  => $why eq '',
        |($why ne '' ?? (reason => $why.subst(/^ 'not found: ' /, '')) !! ()),
        verified   => so %c<seen>,
        |(%c<seen> ?? (verifiedVersion => %c<seen><version>, verifiedOn => %c<seen><on>) !! ()),
    );
}

#| The points in a run where a rule can be put before something happens,
#| and how far each harness lets 321 hold one there.  They are the same
#| three whatever the harness: before an effect outside the run, before
#| the harness compacts what the agent has in mind, and before the run
#| is counted finished.  native: the harness has a hook of its own and
#| 321 is asked there before the thing happens.  mediated: 321 does it
#| itself, outside the harness.  advisory: the agent is told and nothing
#| is stopped.  unavailable: there is no such point here.
constant POLICY-POINTS is export = <before_external_effect before_compact before_finish>;
sub policy-points(Adapter $a --> Hash) is export {
    my %c = $a.headless-controls;
    my sub of(*@controls) {
        my @s = @controls.map({ (%c{$_} // STRENGTH-NONE).Str });
        @s.first(STRENGTH-ENFORCES) ?? 'native' !! @s.first(STRENGTH-ADVISES) ?? 'advisory' !! 'unavailable';
    }
    # 321 checks the finished work itself whatever the harness: its own
    # step after the harness ends, which no agent can skip or edit
    my $finish = of(CTRL-POST-RUN);
    %(
        before_external_effect => of(CTRL-PRE-ACTION, CTRL-PRE-TOOL),
        # no adapter wires a rule to compaction yet, whatever its harness offers
        before_compact         => 'unavailable',
        before_finish          => ($finish eq 'native' ?? 'native' !! 'mediated'),
    );
}

#| One line a person reads for a native capability.
sub native-words(Str $cap, %n --> Str) is export {
    my $state = %n<available>  ?? phrase('harness.names.it-is-here')
             !! %n<discovered> ?? phrase('harness.names.found-and-not-usable', reason => %n<reason>)
             !! phrase('harness.names.not-here-because', reason => %n<reason>);
    my $proof = %n<verified>
        ?? phrase('harness.names.used-through-this-runtime-on', version => %n<verifiedVersion>)
        !! phrase('harness.names.not-yet-used-through-this-runtime');
    phrase('harness.names.a-native-capability', capability => $cap, means => %n<means>, :$state, :$proof);
}

sub fresh-records(--> List) {
    my $run = runtime-registry();
    my $k = known-registry();
    $k.all.grep({ !$k.hidden{.name} }).map(-> $a { record-of($a, $run) }).List;
}

#| One harness's record: whether it is here and driven, where it stands,
#| and what it can do.  `promoted` is the version a person has accepted
#| work from, which is the only proof kept here.
my sub record-of(Adapter $a, $run --> Hash) {
    my $d = $a.detect;
    my $driven = $run.get($a.name).defined;
    my %capabilities = feature-claims($a);
    my %m = $a.manifest;
    %(
        name         => $a.name,
        display      => harness-name($a.name),
        available    => $d.available,
        version      => $d.version,
        reason       => $d.reason,
        driven       => $driven,
        ready        => $d.available && $driven,
        standing     => $a.standing,
        via          => $a.via,
        note         => $a.note,
        promoted     => (known-good(versions-home(), $a.name)<version> // '').Str,
        providers    => [ |(%m<providers> // []) ],
        reports      => %( usd => so %m<reports><usd>, tokens => so %m<reports><tokens> ),
        :%capabilities,
        native       => native-report($a, $d.available),
        policyPoints => policy-points($a),
        |abilities($a),
    );
}

#| Each feature, as this adapter claims it for the harness: held or
#| not, and when held, by the harness or by 321 itself.  A claim is
#| the adapter's.
my sub feature-claims(Adapter $a --> Hash) {
    my %e = $a.enforcement;
    my %by = $a.enforced-by;
    my %seen = $a.seen-on-harness;
    %( features().map(-> $f { $f => (%e{$f} ?? held-claim($f, %by, %seen) !! %( status => 'not_enforced' )) }) );
}

#| A feature the harness holds.  `evidence` says how far the claim has
#| been taken: seen on the harness itself (with the version and the
#| day), or declared by the adapter.
my sub held-claim($f, %by, %seen --> Hash) {
    my %claim =
        status   => 'enforced',
        by       => (%by{$f} // 'harness'),
        evidence => 'declared';
    return %claim unless %seen{$f};
    %claim<evidence>    = 'seen_on_harness';
    %claim<seenVersion> = %seen{$f}<version>;
    %claim<seenOn>      = %seen{$f}<on>;
    %claim;
}

#| Whether a harness can be asked for here: (adapter name, error).
sub check-harness(Str $want --> List) is export {
    my $w = $want.lc;
    $w = 'claude_code' if $w eq 'claude' | 'claude-code' | 'claudecode';
    my $known = known-registry().get($w);
    return (Str, phrase('harness.names.no-harness-is-called', name => $want)) without $known;
    my $d = $known.detect;
    return (Str, phrase('harness.names.is-not-available-here', harness => harness-name($w), reason => $d.reason))
        unless $d.available;
    return (Str,
        phrase('harness.names.is-installed-and-not-driven-yet',
            harness => harness-name($w))) without runtime-registry().get($w);
    ($w, Str);
}

#| The compatibility matrix, as Markdown: a row a feature, a column a
#| harness, from each adapter's own claims.  Nothing here is detected on
#| this machine: it is what this build of 321 claims, the same on every
#| one.  docs/harnesses.md carries it, and a test fails when the two differ.
sub harness-matrix(--> Str) is export {
    my $k = known-registry();
    my @a = $k.all.grep({ !$k.hidden{.name} });
    my @rows;
    @rows.push: '| | ' ~ @a.map(*.label).join(' | ') ~ ' |';
    @rows.push: '|---|' ~ ('---|' x @a.elems);
    @rows.push: '| `--harness` | ' ~ @a.map({ "`{.name}`" }).join(' | ') ~ ' |';
    @rows.push: '| standing | ' ~ @a.map(*.standing).join(' | ') ~ ' |';
    my @driven-through = @a.map({ .via eq 'acp' ?? 'ACP' !! phrase('harness.names.its-own-interface') });
    @rows.push: '| driven through | ' ~ @driven-through.join(' | ') ~ ' |';
    for features() -> $f {
        @rows.push: "| `$f` | " ~ @a.map(-> $h { matrix-cell($h, $f) }).join(' | ') ~ ' |';
    }
    @rows.push: '| reports cost | '
        ~ @a.map({ .manifest<reports><usd> ?? 'yes' !! phrase('harness.names.not-promised') }).join(' | ') ~ ' |';
    @rows.push: '| reports tokens | '
        ~ @a.map({ .manifest<reports><tokens> ?? 'yes' !! phrase('harness.names.not-promised') }).join(' | ') ~ ' |';
    @rows.join("\n") ~ "\n";
}

#| One cell of the matrix: whether the harness holds the feature, by
#| whom, and the version it was seen on.
my sub matrix-cell($h, $f --> Str) {
    my %e = $h.enforcement;
    return 'no' unless %e{$f};
    my $who = ($h.enforced-by{$f} // '') eq '321' ?? phrase('harness.names.yes-by-this-runtime') !! 'yes';
    $who ~ ($h.seen-on-harness{$f}
        ?? phrase('harness.names.seen-on-version', version => $h.seen-on-harness{$f}<version>)
        !! '');
}
