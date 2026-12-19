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
    $env.stdout.say(next-text('check that every agent named here loads', '321 trust check'));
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
    $env.stdout.say("publisher $d: {@(%p<keys> // []).elems} key(s)");
    $env.stdout.say("  key {$_<keyId>} {$_<note>}") for @(%p<keys> // []);
    for (%p<packages> // {}).keys.sort -> $n {
        my %pin = %p<packages>{$n};
        my $level = %pin<trust> eq '' ?? LEVEL-VERIFIED !! %pin<trust>;
        $env.stdout.say("  $d/$n {%pin<version>} $level {%pin<path>}");
    }
}

#| `321 trust project pin AGENT`: write the pin; the exit code, said, where it could not be.
my sub pin-for-the-project(Env $env, Global $g, Config $cfg, Str $root, IO::Path $home, @rest) {
    return usage-error($env, 'trust', 'name the agent to pin: 321 trust project pin b1ll') unless @rest[1].defined;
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
    @l.push: '  nothing is pinned for this project yet' unless @rows;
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
    return 'the same here' if %r<same>;
    return 'not here' if %r<here> eq '';
    "here it is {%r<here>}, with other content";
}

#| The step after the pins: pin an agent, settle a pin that differs, or all is well.
my sub after-the-project-pins(@rows) {
    return next-text('pin the agent this project is worked on with', '321 trust project pin <agent>') unless @rows;
    return next-text(
        'get the pinned version here, or change the pin with the team: runs with it are refused until they agree',
        '321 trust show',
    ) if @rows.first({ !.<same> }).defined;
    all-well('pinned',
        "{many-of(@rows.elems, 'pin')} in .321/pins.json match what is here; commit the file to share them.");
}

#| `321 trust project [pin AGENT]`: what this project pins (.321/pins.json), beside what is here.
my sub trust-project(Env $env, Global $g, Config $cfg, @args --> Int) {
    my ($root, $kind) = resolve-workspace($g.workspace);
    if $root eq '' {
        $env.stderr.say('321: this is not inside a project: there is no directory to keep pins in');
        return EXIT-USAGE;
    }
    my $home = home-of($env);
    my @rest = @args[1 .. *].grep({ $_ ne '--plain' && $_ ne '--json' && $_ ne '--brief' });
    if @rest && @rest[0] eq 'pin' {
        my $refused = pin-for-the-project($env, $g, $cfg, $root, $home, @rest);
        return $refused if $refused.defined;
    }
    elsif @rest {
        return usage-error($env, 'trust', "it is project, or project pin AGENT, not 'project {@rest[0]}'");
    }
    my @rows = project-pin-rows($cfg, $g, $home, read-project-pins($root));
    if $g.json-out || so @args.first('--json') {
        $env.stdout.say(encode-json-pretty(%(
            schema  => 'project-pins-status.v1',
            project => $root,
            file    => project-pins-file($root).Str,
            pins    => [ |@rows ],
        )));
        return 0;
    }
    if $g.brief || so @args.first('--brief') {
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
        my $said  = $loads ?? 'loads as pinned' !! "did not load: {@r[3]}";
        $w.say(sprintf('%s %-*s  %-12s %s', $mark, $wide, @r[1], @r[2], $said));
    }
    $w.say('');
    if @failed {
        my @fixes = @failed.map({ "fix the pin for $_ in {$cfg.path}; the digest or path is what usually moved" });
        $w.print(say-next(@fixes, :then('321 trust check')));
        return EXIT-FAILED;
    }
    $w.say(next-text('see them as a list', '321 agents'));
    $w.say('');
    $w.say(all-well('loaded', "{@rows.elems} of {many-of(@rows.elems, 'agent')} named here load as pinned.")) if @rows;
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
    usage-error($env, 'trust', "there is no 'trust $sub'");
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

my sub network-standing(Str $n --> Str) { $n eq '' ?? NETWORK-PROVIDER-ONLY ~ ' (the default)' !! $n }

my sub network-meaning(Str $n --> Str) {
    given $n eq '' ?? NETWORK-PROVIDER-ONLY !! $n {
        when NETWORK-OPEN { 'an agent may use the network as it works' }
        when NETWORK-NONE { 'an agent reaches nothing, its model provider included' }
        default {
            'an agent reaches only its model provider; a shell it is granted cannot be kept off the network, '
                ~ 'so a run with shell.run needs a harness that can, or --network open'
        }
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
    return usage-error($env, 'trust', "network is none, provider_only or open, not '$want'")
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
    $w.say(header('trust network', "$want, was {network-standing($was)}"));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', $want),
                        row-lines('means:', network-meaning($want)),
                        row-lines('file:', $path.Str);
    $w.say('');
    $w.say('Every run started here takes it: at the shell, with 321 start, and from Mission Control. '
        ~ 'One run is still narrowed with --network before the agent\'s name. '
        ~ 'A package another system issues carries its own.');
    $w.say('');
    $w.say(next-text('ask an agent, and it has the network', "321 $agent <request...>"));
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
    $w.say(next-text('widen it for every run started here, or narrow it', '321 trust network open'));
    return 0;
}

#| `321 trust network` set to what it already is: nothing is written.
my sub say-the-network-unchanged(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    if $g.brief { $w.say(brief-line('network', $want, 'unchanged', $cfg.display-path)); return 0 }
    $w.say(header('trust network', "$want already"));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', $want),
                        row-lines('means:', network-meaning($want)),
                        row-lines('file:', $cfg.display-path);
    return 0;
}

my sub now-standing(Int $n --> Str) { $n > 0 ?? "$n at once" !! 'no limit (the default)' }

my sub now-meaning(Int $n --> Str) {
    return 'an agent starts every run it is given at once; only two runs writing in one workspace wait for each other'
        unless $n > 0;
    "an agent works on $n thing{$n == 1 ?? '' !! 's'} at once here; "
        ~ 'a run started past that waits its turn, oldest first';
}

#| `321 trust now [N|none]`: how many runs of one agent work at once
#| here.  A run started past it waits its turn, oldest first; nothing is
#| refused and nothing chooses between pieces of work.
sub trust-now(Env $env, Global $g, Config $cfg, Str $want --> Int) {
    my $w = $env.stdout;
    my $was = ((($cfg.policy // {})<now>) // 0).Int;
    return say-how-many-at-once($env, $g, $cfg, $was) if $want eq '';
    return usage-error($env, 'trust', "now is a number of runs, 1 or more, or none; not '$want'")
        unless $want eq 'none' || ($want ~~ /^ \d+ $/ && $want.Int >= 1);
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
    $w.say(header('trust now', "{now-standing($n)}, was {now-standing($was)}"));
    $w.say('');
    $w.say($_) for flat row-lines('standing:', now-standing($n)),
                        row-lines('means:', now-meaning($n)),
                        row-lines('file:', $path.Str);
    $w.say('');
    $w.say('It holds for runs started here from now on: with 321 start and from Mission Control. '
        ~ 'A run already going is not touched, and a package another system issues is hosted as it stands.');
    $w.say('');
    $w.say(next-text('see who is working and who waits', '321 tui'));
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
    $w.say(next-text('have each agent finish one thing before the next', '321 trust now 1'));
    return 0;
}

#| `321 trust now` set to what it already is: nothing is written.
my sub say-how-many-at-once-unchanged(Env $env, Global $g, Config $cfg, Int $n --> Int) {
    my $w = $env.stdout;
    if $g.brief { $w.say(brief-line('now', $n > 0 ?? $n.Str !! 'none', 'unchanged', $cfg.display-path)); return 0 }
    $w.say(header('trust now', "{now-standing($n)} already"));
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
        @parts.push("{%sa<action>} to {@(%sa<targets> // []).join(', ')} stands approved by {%sa<approvedBy>}");
    }
    @parts.push('no standing approvals') unless @parts;
    # a zero or an empty value is no limit, as the Limits shape reads it
    my @limits = (%policy<limits> // {}).pairs.grep({ .value.defined && .value ne '' && .value ne '0' }).sort(*.key);
    @parts.push(@limits ?? "limits: {@limits.map({ "{.key} {.value}" }).join(', ')}" !! 'no limits set');
    my @adapters = (%policy<adapters> // {}).keys.sort;
    @parts.push("adapter settings for {@adapters.join(', ')}") if @adapters;
    my ($stores, $bad) = knowledge-stores(%policy);
    my @knowledge = @$stores.map({ "{.<name>} for {many-of(@(.<places>).elems, 'place')}" });
    @parts.push("knowledge: " ~ @knowledge.join(', ')) if @$stores;
    @parts.push("knowledge not read: {@$bad.join('; ')}") if @$bad;
    @parts.join('; ');
}
