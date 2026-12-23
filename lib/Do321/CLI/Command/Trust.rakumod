# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Trust;

#| `321 trust`: who is trusted, the policy, and the network it allows.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust;
use Do321::Harness::Adapter;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Registry;
use Do321::Run::Choose;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::Learnt;
use Do321::CLI::AgentNamed;
use Do321::CLI::Command::Trust::Words;
use Do321::Words;

#| `321 trust show`: what the trust file pins.
my sub trust-show(Env $env, Global $g, Config $cfg, @args --> Int) {
    return say-the-trust-file-as-data($env, $cfg) if $g.json-out;
    return say-the-trust-file-briefly($env, $cfg) if $g.brief;
    $env.stdout.say(header('trust show', $cfg.path.Str));
    $env.stdout.say('');
    say-a-publisher($env, $_, $cfg.publishers{$_}) for $cfg.publishers.keys.sort;
    $env.stdout.say("local/$_ {$cfg.local{$_}<path>}") for $cfg.local.keys.sort;
    $env.stdout.say("alias $_ -> {$cfg.aliases{$_}}") for $cfg.aliases.keys.sort;
    $env.stdout.say('');
    $env.stdout.say(next-text(phrase('trust.command.check-every-agent-named-loads'), '321 trust check'));
    return 0;
}

#| What the trust file pins, as data: publishers' public keys and pins, and local packages.
my sub say-the-trust-file-as-data(Env $env, Config $cfg --> Int) {
    my %publishers = $cfg.publishers.map({
        .key => %(
            keys     => [ @(.value<keys> // []) ],
            packages => (.value<packages> // {}),
        )
    });
    my %local = $cfg.local.map({ .key => %( path => (.value<path> // '') ) });
    $env.stdout.say(encode-json(%(
        schema     => '321.trust-show.v1',
        path       => $cfg.path.Str,
        publishers => %publishers,
        local      => %local,
    )));
    return 0;
}

#| The trust file for a pipe: a line for each pin, the publishers' first and then the local ones.
my sub say-the-trust-file-briefly(Env $env, Config $cfg --> Int) {
    say-a-publishers-pins-briefly($env, $_, $cfg.publishers{$_}) for $cfg.publishers.keys.sort;
    $env.stdout.say(brief-line("local/$_", '', 'local', $cfg.local{$_}<path>)) for $cfg.local.keys.sort;
    return 0;
}

#| A line for each package one publisher pins; a pin that names no level is verified.
my sub say-a-publishers-pins-briefly(Env $env, $d, %p) {
    for (%p<packages> // {}).keys.sort -> $n {
        my %pin = %p<packages>{$n};
        my $level = %pin<trust> eq '' ?? LEVEL-VERIFIED !! %pin<trust>;
        $env.stdout.say(brief-line("$d/$n", %pin<version>, $level, %pin<path>));
    }
}

#| A publisher on the trust screen: its keys, then each package it pins and at what level.
my sub say-a-publisher(Env $env, $d, %p) {
    $env.stdout.say(phrase('trust.command.a-publisher-and-its-keys', domain => $d, keys => @(%p<keys> // []).elems));
    $env.stdout.say("  key {$_<keyId>} {$_<note>}") for @(%p<keys> // []);
    for (%p<packages> // {}).keys.sort -> $n {
        my %pin = %p<packages>{$n};
        my $level = %pin<trust> eq '' ?? LEVEL-VERIFIED !! %pin<trust>;
        $env.stdout.say("  $d/$n {%pin<version>} $level {%pin<path>}");
    }
}

#| `321 trust project pin AGENT`: write the pin; the exit code, said, where it could not be.
my sub pin-for-the-project(Env $env, Global $g, Config $cfg, Str $root, IO::Path $home, @rest) {
    return usage-error($env, 'trust', phrase('trust.command.name-the-agent-to-pin')) unless @rest[1].defined;
    my ($agent, $err) = load-agent-named($cfg, $g, @rest[1]);
    with $err { $env.stderr.say("321: $err"); return EXIT-USAGE }
    my $done = try { write-project-pins($root, $home, $agent, @($g.skill)); True };
    if $! { $env.stderr.say("321: {$!.message.trim}"); return EXIT-FAILED }
    Int;
}

#| A project's pins beside what is here: a row for each agent and skill it pins.
my sub project-pin-rows(Config $cfg, Global $g, IO::Path $home, %p --> Array) {
    my @rows;
    for (%p<agents> // {}).sort(*.key) -> $kv {
        my ($a, $e) = load-agent-named($cfg, $g, $kv.key);
        my $here = $a.defined ?? $a.digest !! '';
        @rows.push(%(
            kind    => 'agent',
            id      => $kv.key,
            version => ($kv.value<version> // ''),
            digest  => ($kv.value<digest> // ''),
            here    => ($a.defined ?? ($a.manifest<version> // '') !! ''),
            same    => $here eq ($kv.value<digest> // ''),
        ));
    }
    for (%p<skills> // {}).sort(*.key) -> $kv {
        my $d = (try installed-skill($home, $kv.key)) // Any;
        @rows.push(%(
            kind    => 'skill',
            id      => $kv.key,
            version => ($kv.value<version> // ''),
            digest  => ($kv.value<digest> // ''),
            here    => (($d // {})<version> // ''),
            same    => (($d // {})<digest> // '') eq ($kv.value<digest> // ''),
        ));
    }
    @rows;
}

my sub say-project-pins(Env $env, Str $root, @rows --> Int) {
    my @l = header('trust project', $root), '';
    @l.push: phrase('trust.command.nothing-is-pinned-yet') unless @rows;
    for @rows -> %r {
        my $mark = %r<same> ?? glyph('yes') !! glyph('no');
        @l.push: sprintf('  %s %-6s %-26s %-8s %s', $mark, %r<kind>, %r<id>, %r<version>, how-the-pin-stands-here(%r));
    }
    @l.push: '';
    @l.push: after-the-project-pins(@rows);
    learn-say($env, @l);
    return 0;
}

#| What a pin's row says of the copy here: the same, missing, or other content.
my sub how-the-pin-stands-here(%r --> Str) {
    return phrase('trust.command.the-pin-is-the-same-here') if %r<same>;
    return phrase('trust.command.the-pinned-thing-is-not-here') if %r<here> eq '';
    phrase('trust.command.here-it-is-other-content', version-here => %r<here>);
}

#| The step after the pins: pin an agent, settle a pin that differs, or all is well.
my sub after-the-project-pins(@rows) {
    return next-text(phrase('trust.command.pin-the-agent-of-this-project'), '321 trust project pin <agent>')
        unless @rows;
    return next-text(
        phrase('trust.command.get-the-pinned-version-or-change-the-pin'),
        '321 trust show',
    ) if @rows.first({ !.<same> }).defined;
    phrase('trust.command.all-the-pins-match', n => @rows.elems);
}

#| `321 trust project [pin AGENT]`: what this project pins (.321/pins.json), beside what is here.
my sub trust-project(Env $env, Global $g, Config $cfg, @args --> Int) {
    my ($root, $kind) = resolve-workspace($g.workspace);
    if $root eq '' {
        $env.stderr.say(phrase('trust.command.not-inside-a-project'));
        return EXIT-USAGE;
    }
    my $home = home-of($env);
    my @rest = @args[1 .. *].grep({ $_ ne '--plain' && $_ ne '--json' && $_ ne '--brief' });
    if @rest and @rest[0] eq 'pin' {
        my $refused = pin-for-the-project($env, $g, $cfg, $root, $home, @rest);
        return $refused if $refused.defined;
    }
    elsif @rest {
        return usage-error($env, 'trust', phrase('trust.command.it-is-project-or-project-pin', word => @rest[0]));
    }
    my @rows = project-pin-rows($cfg, $g, $home, read-project-pins($root));
    if $g.json-out or @args.first('--json').defined {
        $env.stdout.say(encode-json-pretty(%(
            schema  => 'project-pins-status.v1',
            project => $root,
            file    => project-pins-file($root).Str,
            pins    => [ |@rows ],
        )));
        return 0;
    }
    if $g.brief or @args.first('--brief').defined {
        $env.stdout.say(brief-line('pin', .<kind>, .<id>, .<version>, (.<same> ?? 'same' !! 'differs'), .<here>))
            for @rows;
        return 0;
    }
    say-project-pins($env, $root, @rows);
}

#| `321 trust check`: whether every agent the trust file names loads as pinned.
my sub trust-check(Env $env, Global $g, Config $cfg, @args --> Int) {
    my $w = $env.stdout;
    my @rows; my @failed;
    for $cfg.configured -> $r {
        my $l = try load-resolved($r);
        if $! { @rows.push([ 'failed', $r.id.Str, $r.level, $!.message ]); @failed.push($r.id.Str); next }
        @rows.push([ 'loads', $r.id.Str, $r.level, 'as pinned' ]);
    }
    if $g.brief { $w.say(brief-line(|$_)) for @rows; return @failed ?? EXIT-FAILED !! 0 }
    $w.say(header('trust check', $cfg.path.Str));
    $w.say('');
    # each row says in words what its mark means, so no legend is needed
    my $wide = @rows.map({ .[1].chars }).max // 10;
    for @rows -> @r {
        my $loads = @r[0] eq 'loads';
        my $mark  = $loads ?? glyph('yes') !! glyph('no');
        my $said  = $loads
            ?? phrase('trust.command.it-loads-as-pinned')
            !! phrase('trust.command.it-did-not-load', why => @r[3]);
        $w.say(sprintf('%s %-*s  %-12s %s', $mark, $wide, @r[1], @r[2], $said));
    }
    $w.say('');
    if @failed {
        my @fixes = @failed.map({ phrase('trust.command.fix-the-pin-for', agent => $_, trust-file => $cfg.path) });
        $w.print(say-next(@fixes, :then('321 trust check')));
        return EXIT-FAILED;
    }
    $w.say(next-text(phrase('trust.command.see-the-agents-as-a-list'), '321 agents'));
    $w.say('');
    $w.say(all-the-agents-load(@rows.elems)) if @rows;
    return 0;
}

sub cmd-trust(Env $env, Global $g, @args --> Int) is export {
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
    my $sub = @args ?? @args[0] !! 'show';
    given $sub {
        when 'show'    { return trust-show($env, $g, $cfg, @args) }
        when 'project' { return trust-project($env, $g, $cfg, @args) }
        when 'check'   { return trust-check($env, $g, $cfg, @args) }
        when 'network' { return trust-network($env, $g, $cfg, @args[1] // '') }
        when 'now'     { return trust-now($env, $g, $cfg, @args[1] // '') }
    }
    usage-error($env, 'trust', phrase('trust.command.there-is-no-such-trust-word', :$sub));
}

#| Write a trust document where the trust file is, whole or not at all,
#| and read it back; dies where it cannot.  The path it was written to.
my sub keep-trust-doc(Config $cfg, %doc --> IO::Path) {
    my $path = ($cfg.path ne '' ?? $cfg.path !! default-trust-path().Str).IO;
    $path.parent.mkdir unless $path.parent.d;
    $path.parent.chmod(0o700);
    my $tmp = $path.parent.add($path.basename ~ ".$*PID.tmp");
    $tmp.spurt(to-pretty('TrustConfig', %doc) ~ "\n");
    $tmp.chmod(0o600);
    $tmp.rename($path);
    load-trust($path);      # what was written reads back
    $path;
}

my sub network-standing(Str $n --> Str) {
    $n eq '' ?? phrase('trust.command.the-network-by-default', network => NETWORK-PROVIDER-ONLY) !! $n
}

my sub network-meaning(Str $n --> Str) {
    given $n eq '' ?? NETWORK-PROVIDER-ONLY !! $n {
        when NETWORK-OPEN { phrase('trust.command.the-network-is-open') }
        when NETWORK-NONE { phrase('trust.command.the-network-is-none') }
        default           { phrase('trust.command.the-network-is-provider-only') }
    }
}

#| `321 trust network [none|provider_only|open]`: the network every run
#| started here gets unless --network says otherwise.  Said, or set: the
#| one standing grant a person changes often enough to deserve a word.
#| A wider network is said as what it widens, in words, before the file
#| is named.
sub trust-network(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    my $was = ((($cfg.policy // {})<limits> // {})<network> // '').Str;
    return say-the-network-standing($env, $g, $cfg, $was) if $want eq '';
    return usage-error($env, 'trust', phrase('trust.command.not-a-network', :$want))
        unless is-in($want, [NETWORK-NONE, NETWORK-PROVIDER-ONLY, NETWORK-OPEN]);
    return say-the-network-unchanged($env, $g, $cfg, $want) if $want eq $was;
    my %doc = $cfg.doc;
    %doc<schema> = SCHEMA-TRUST-CONFIG if (%doc<schema> // '') eq '';
    %doc<policy> = {} unless %doc<policy> ~~ Associative;
    %doc<policy><limits> = {} unless %doc<policy><limits> ~~ Associative;
    %doc<policy><limits><network> = $want;
    my $path = try keep-trust-doc($cfg, %doc);
    if $! { $env.stderr.say("321 trust: {$!.message}"); return EXIT-FAILED }
    if $g.brief { $w.say(brief-line('network', $want, 'set', $path.Str)); return 0 }
    my $agent = $cfg.aliases.keys.sort.head // '<agent>';
    $w.say(header('trust network',
        phrase('trust.command.the-standing-and-what-it-was', now => $want, was => network-standing($was))));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', $want),
                        row-lines('means:', network-meaning($want)),
                        row-lines('file:', $path.Str);
    $w.say('');
    $w.say(phrase('trust.command.every-run-started-here-takes-it'));
    $w.say('');
    $w.say(next-text(phrase('trust.command.ask-an-agent-and-it-has-the-network'), "321 $agent <request...>"));
    0;
}

#| `321 trust network` with no word after it: the network runs started here get, and what it means.
my sub say-the-network-standing(Env $env, Global $g, Config $cfg, Str $was --> Int) {
    my $w = $env.stdout;
    my ($network, $set) = $was eq '' ?? (NETWORK-PROVIDER-ONLY, 'default') !! ($was, 'set');
    if $g.brief { $w.say(brief-line('network', $network, $set, $cfg.display-path)); return 0 }
    $w.say(header('trust network', network-standing($was)));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', network-standing($was)),
                        row-lines('means:', network-meaning($was)),
                        row-lines('file:', $cfg.display-path);
    $w.say('');
    $w.say(next-text(phrase('trust.command.widen-or-narrow-the-network'), '321 trust network open'));
    return 0;
}

#| `321 trust network` set to what it already is: nothing is written.
my sub say-the-network-unchanged(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    if $g.brief { $w.say(brief-line('network', $want, 'unchanged', $cfg.display-path)); return 0 }
    $w.say(header('trust network', phrase('trust.command.the-standing-already', standing => $want)));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', $want),
                        row-lines('means:', network-meaning($want)),
                        row-lines('file:', $cfg.display-path);
    return 0;
}

my sub now-standing(Int $n --> Str) {
    $n > 0 ?? phrase('trust.command.this-many-at-once', runs => $n) !! phrase('trust.command.no-limit-by-default')
}

my sub now-meaning(Int $n --> Str) {
    return phrase('trust.command.an-agent-starts-every-run-at-once') unless $n > 0;
    phrase('trust.command.an-agent-works-on-this-many', :$n);
}

#| `321 trust now [N|none]`: how many runs of one agent work at once
#| here.  A run started past it waits its turn, oldest first; nothing is
#| refused and nothing chooses between pieces of work.
sub trust-now(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    my $was = ((($cfg.policy // {})<now>) // 0).Int;
    return say-how-many-at-once($env, $g, $cfg, $was) if $want eq '';
    my $is-a-count-of-runs = $want ~~ /^ \d+ $/ && $want.Int >= 1;
    return usage-error($env, 'trust', phrase('trust.command.not-a-number-of-runs', :$want))
        if $want ne 'none' and not $is-a-count-of-runs;
    my $n = $want eq 'none' ?? 0 !! $want.Int;
    return say-how-many-at-once-unchanged($env, $g, $cfg, $n) if $n == $was;
    my %doc = $cfg.doc;
    %doc<schema> = SCHEMA-TRUST-CONFIG if (%doc<schema> // '') eq '';
    %doc<policy> = {} unless %doc<policy> ~~ Associative;
    if $n > 0 { %doc<policy><now> = $n }
    else { %doc<policy><now>:delete }
    my $path = try keep-trust-doc($cfg, %doc);
    if $! { $env.stderr.say("321 trust: {$!.message}"); return EXIT-FAILED }
    if $g.brief { $w.say(brief-line('now', $n > 0 ?? $n.Str !! 'none', 'set', $path.Str)); return 0 }
    $w.say(header('trust now',
        phrase('trust.command.the-standing-and-what-it-was', now => now-standing($n), was => now-standing($was))));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', now-standing($n)),
                        row-lines('means:', now-meaning($n)),
                        row-lines('file:', $path.Str);
    $w.say('');
    $w.say(phrase('trust.command.it-holds-for-runs-started-from-now-on'));
    $w.say('');
    $w.say(next-text(phrase('trust.command.see-who-is-working-and-who-waits'), '321 tui'));
    0;
}

#| `321 trust now` with no word after it: how many runs work at once here, and what that means.
my sub say-how-many-at-once(Env $env, Global $g, Config $cfg, Int $was --> Int) {
    my $w = $env.stdout;
    my ($limit, $set) = $was > 0 ?? ($was.Str, 'set') !! ('none', 'default');
    if $g.brief { $w.say(brief-line('now', $limit, $set, $cfg.display-path)); return 0 }
    $w.say(header('trust now', now-standing($was)));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', now-standing($was)),
                        row-lines('means:', now-meaning($was)),
                        row-lines('file:', $cfg.display-path);
    $w.say('');
    $w.say(next-text(phrase('trust.command.finish-one-thing-before-the-next'), '321 trust now 1'));
    return 0;
}

#| `321 trust now` set to what it already is: nothing is written.
my sub say-how-many-at-once-unchanged(Env $env, Global $g, Config $cfg, Int $n --> Int) {
    my $w = $env.stdout;
    if $g.brief { $w.say(brief-line('now', $n > 0 ?? $n.Str !! 'none', 'unchanged', $cfg.display-path)); return 0 }
    $w.say(header('trust now', phrase('trust.command.the-standing-already', standing => now-standing($n))));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', now-standing($n)),
                        row-lines('means:', now-meaning($n)),
                        row-lines('file:', $cfg.display-path);
    return 0;
}

#| The standing policy in words, never as a document: what stands
#| approved, by whom, and whether any limit is set.
sub policy-text(%policy --> Str) is export {
    my @parts;
    for @(%policy<standingApprovals> // []) -> %sa {
        @parts.push(phrase('trust.command.it-stands-approved',
            action => %sa<action>, targets => (@(%sa<targets> // [])).join(', '),
            approved-by => %sa<approvedBy>));
    }
    @parts.push(phrase('trust.command.no-standing-approvals')) unless @parts;
    # a zero or an empty value is no limit, as the Limits shape reads it
    my @limits = (%policy<limits> // {}).pairs.grep({ .value.defined && .value ne '' && .value ne '0' }).sort(*.key);
    @parts.push(@limits
        ?? phrase('trust.command.the-limits-that-are-set',
            limits => (@limits.map({ "{.key} {.value}" }).List).join(', '))
        !! phrase('trust.command.no-limits-set'));
    my @adapters = (%policy<adapters> // {}).keys.sort;
    @parts.push(phrase('trust.command.adapter-settings-for', adapters => @adapters.join(', '))) if @adapters;
    my ($stores, $bad) = knowledge-stores(%policy);
    my @knowledge = @$stores.map({ phrase('trust.command.a-store-for-its-places',
        name => .<name>, n => @(.<places>).elems) });
    @parts.push(phrase('trust.command.the-knowledge-stores', stores => @knowledge.join(', '))) if @$stores;
    @parts.push(phrase('trust.command.knowledge-not-read', why => (@$bad).join('; '))) if @$bad;
    @parts.join('; ');
}
