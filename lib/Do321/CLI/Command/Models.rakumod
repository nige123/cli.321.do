# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Models;

#| `321 models` and `321 choose`, and what a harness is noted, recommended and versioned as.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Run;
use Do321::CLI::Wire;
use Do321::Harness::Enforcement;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Learn::Measures;
use Do321::Harness::Recommend;
use Do321::Harness::Notes;
use Do321::Harness::Models;
use Do321::Run::Plan;
use Do321::Run::Choose;
use Do321::Harness::Versions;
use Do321::CLI::Upgrade;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::Learnt;
use Do321::CLI::AgentNamed;
use Do321::CLI::Package;
use Do321::CLI::Render;
use Do321::CLI::Commands;
use Do321::CLI::Command::Models::Words;
use Do321::Words;

#| A harness that runs a model, and the models it reaches, as `321 models` shows them.
my sub models-a-harness-reaches($a, @models --> Hash) {
    my %m = $a.manifest;
    my $d = $a.detect;
    my @reach = models-for(@models, @(%m<providers> // [])).grep({ .access eq %m<access> });
    %(
        harness       => $a.name,
        available     => $d.available,
        version       => $d.version,
        reason        => $d.reason,
        access        => %m<access>,
        efforts       => [ |@(%m<efforts> // []) ],
        reportsUsd    => so %m<reports><usd>,
        reportsTokens => so %m<reports><tokens>,
        spendCap      => so %m<spend-cap>,
        models        => [ @reach.map({ a-model-as-listed($_) }) ],
    );
}

#| One model a harness reaches, as `321 models` lists it.
my sub a-model-as-listed($m --> Hash) {
    %(
        provider      => $m.provider,
        id            => $m.id,
        name          => $m.label,
        tier          => $m.tier,
        contextTokens => $m.context-tokens,
        efforts       => [ |$m.efforts ],
        priceIn       => $m.price-in,
        priceOut      => $m.price-out,
        priceAsOf     => $m.price-as-of,
        source        => $m.source,
    );
}

my sub lines-on-a-harness-and-its-models(%r --> List) {
    my @l;
    my $version  = %r<version> ne '' ?? " {bare-version(%r<version>)}" !! '';
    my $not-here = %r<available> ?? '' !! phrase('models.command.not-here-because', reason => %r<reason>);
    @l.push: "  {harness-label(%r<harness>)}" ~ $version ~ $not-here;
    for @(%r<models> // []) -> %m {
        my $price = %m<priceIn>.defined
            ?? list-price-per-million(%m<priceIn>, %m<priceOut>)
            !! phrase('models.command.price-not-recorded');
        @l.push: sprintf('    %-9s %-7s %s', %m<name>, %m<tier>, $price);
    }
    @l.push: '    reports: '
        ~ (%r<reportsUsd>
            ?? phrase('models.command.reports-what-a-run-cost')
            !! phrase('models.command.reports-tokens-and-no-cost'));
    @l.push: '';
    @l.List;
}

my sub say-models(Env $env, @rows, @skipped --> Int) {
    my @l = header('models', phrase('models.command.what-a-harness-can-be-asked-for')), '';
    @l.append: lines-on-a-harness-and-its-models($_) for @rows;
    @l.push: '  ' ~ phrase('models.command.no-harness-runs-a-model'), '' unless @rows;
    @l.append: row-lines('prices:', phrase('models.command.prices-are-list-rates'));
    @l.append: row-lines('left out:', $_) for @skipped;
    @l.push: '';
    my $first = (try trust-of($env).aliases.keys.sort.head) // 'helper';
    @l.push: next-text(phrase('models.command.see-what-an-agent-would-run-on'), "321 choose $first <request...>");
    learn-say($env, @l);
    0;
}

#| `321 models`: what a harness here can be asked for.  The harness is
#| the one that signs in and pays; 321 names a model to it and holds no
#| key.  A price is the provider's list rate on the day stated.
sub cmd-models(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    return usage-error($env, 'models', phrase('models.command.there-is-no-models-word', word => @a[0])) if @a;
    my $home = home-of($env);
    my ($models, $skipped) = catalogue($home);
    my @rows = $env.adapters.all
        .grep({ @(.manifest<providers> // []) })
        .map({ models-a-harness-reaches($_, @$models) });
    my $w = $env.stdout;
    if $json {
        $w.say(encode-json-pretty(%(
            schema    => 'models.v1',
            harnesses => [ |@rows ],
            skipped   => [ |@$skipped ],
        )));
        return 0;
    }
    return say-the-models-briefly($w, @rows) if $g.brief;
    say-models($env, @rows, @$skipped);
}

#| The models for a pipe: a line for each harness, then one for each model it reaches.
my sub say-the-models-briefly($w, @rows --> Int) {
    for @rows -> %r {
        $w.say(brief-line('harness', %r<harness>, (%r<available> ?? 'ready' !! 'not here'), %r<version>, %r<reason>));
        $w.say(brief-line('model', %r<harness>, .<name>, .<tier>, (.<priceIn> // '?'), (.<priceOut> // '?'), .<id>))
            for @(%r<models> // []);
    }
    return 0;
}

my sub say-the-notes-of-every-harness(Env $env, @l, @known, @notes --> Int) {
    for @known -> $h {
        my @n = @notes.grep({ .<harness> eq $h });
        @l.append: row-lines(harness-label($h) ~ ':', notes-in-a-line(@n));
    }
    @l.push: '';
    @l.append: row-lines('from:', phrase('models.command.where-the-notes-come-from'));
    @l.push: '';
    my $first-noted = @known.first({ my $h = $_; @notes.first({ .<harness> eq $h }) }) // 'claude_code';
    @l.push: next-text(phrase('models.command.read-one-harness-notes'), "321 harness notes $first-noted");
    learn-say($env, @l);
    0;
}

#| One harness's notes in a line: how many, and how many of each kind.
my sub notes-in-a-line(@n --> Str) {
    return phrase('models.command.no-notes-yet') unless @n;
    my @kinds = NOTE-KINDS.map(-> $k { my $c = @n.grep({ .<kind> eq $k }).elems; $c ?? "$c $k" !! Empty });
    phrase('models.command.notes-by-kind', n => @n.elems, kinds-counted => @kinds.join(', '));
}

my sub say-nothing-is-noted(Env $env, @l, Str $name --> Int) {
    @l.push: phrase('models.command.nothing-is-noted-about', harness => harness-label($name)), '';
    @l.push: next-text(phrase('models.command.see-what-it-can-enforce'), '321 harness can');
    learn-say($env, @l);
    0;
}

my sub say-the-notes-of-one-harness(Env $env, @l, @notes --> Int) {
    for @notes -> %n {
        @l.append: row-lines(%n<kind> ~ ':', %n<text>);
        @l.append: row-lines('', phrase('models.command.noted-from', source => note-source-words(%n)));
        @l.append: row-lines('', phrase('models.command.so-it-acted', acted => %n<acted>)) if (%n<acted> // '') ne '';
        @l.push: '';
    }
    @l.push: next-text(phrase('models.command.see-what-it-can-enforce'), '321 harness can');
    learn-say($env, @l);
    0;
}

#| `321 harness notes [NAME]`: what this release knows about driving
#| each harness, each note with where it came from.  Read from the
#| program itself: nothing is fetched and nothing is sent.
sub cmd-harness-notes(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    @a = @a.grep({ $_ ne '--json' });
    my $name = @a[0] // '';
    my @known = $env.adapters.all.grep({ !$env.adapters.hidden{.name} }).map(*.name);
    if $name ne '' and $name ∉ @known {
        return usage-error($env,
            'harness notes', phrase('models.command.there-is-no-such-harness', :$name, known => @known.join(', ')));
    }
    my @notes = harness-notes($name);
    if $json {
        $env.stdout.say(encode-json-pretty(%(
            schema  => SCHEMA-HARNESS-NOTES,
            release => VERSION,
            notes   => @notes,
        )));
        return 0;
    }
    if $g.brief {
        $env.stdout.say(brief-line(
            .<harness>, .<id>, .<kind>, .<source><kind>, (.<seen> // {})<version> // '', .<text>,
        )) for @notes;
        return 0;
    }
    my $title = 'harness notes' ~ ($name ne '' ?? " $name" !! '');
    my @l = header($title, phrase('models.command.notes-in-this-release', n => @notes.elems, version => VERSION)), '';
    return say-the-notes-of-every-harness($env, @l, @known, @notes) if $name eq '';
    return say-nothing-is-noted($env, @l, $name) unless @notes;
    say-the-notes-of-one-harness($env, @l, @notes);
}

my sub say-the-recommendation(Env $env, Str $name, %r, @refused --> Int) {
    my @l = header("harness recommend $name", phrase('models.command.advice-from-your-own-runs')), '';
    if %r<pick> eq '' {
        @l.push: no-harness-may-have-this-work();
        @l.push: "  $_" for @refused;
        @l.push: '', next-text(phrase('models.command.see-what-each-harness-can-hold'), '321 harness can');
        learn-say($env, @l);
        return EXIT-FAILED;
    }
    @l.append: row-lines(phrase('models.command.run-it-on'), harness-label(%r<pick>));
    @l.append: row-lines('why:', %r<why>);
    @l.push: '';
    for @(%r<harnesses> // []) -> %e {
        my $said = how-its-runs-were-judged(%e);
        my $cost = %e<pricedRuns> ?? about-so-much-a-run(%e<medianUsd>)
                !! %e<runs>       ?? phrase('models.command.cost-not-reported')
                !!                   '';
        @l.append: row-lines(harness-label(%e<harness>) ~ ':', $said ~ ($cost ne '' ?? "; $cost" !! ''));
    }
    @l.append: row-lines('may not:', $_) for @refused;
    @l.push: '';
    @l.push: next-text(phrase('models.command.run-it-there'), "321 --harness {%r<pick>} $name <request...>");
    @l.push: phrase('models.command.then-say-what-came-of-a-run');
    learn-say($env, @l);
    0;
}

#| `321 harness recommend AGENT [request...]`: which harness this
#| machine's own judged runs of the agent point to, among those that may
#| have the work.  Advice: nothing is run, recorded, sent or routed.
sub cmd-harness-recommend(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    @a = @a.grep({ $_ ne '--json' });
    return usage-error($env, 'harness recommend', phrase('models.command.name-an-agent-to-recommend-for')) if @a < 1;
    my $name = @a[0];
    my $request = @a[1 .. *].join(' ').trim || 'work';
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my ($agent, $err) = load-agent-named($cfg, $g, $name);
    with $err { $env.stderr.say("321: $err"); return EXIT-USAGE }
    my ($workspace, $kind) = resolve-workspace($g.workspace);
    ($workspace, $kind) = ('', 'none') unless touches-workspace($agent.manifest);
    my $home = home-of($env);
    my %wp = (try build-package($cfg, $agent, $g, $request, $workspace, $kind, :$home, :!learn)) // %();
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my @reqs = requirements($agent.manifest, %wp, @(%wp<capabilities><granted> // []));
    # what may have the work is settled first, by the grants and by policy
    my ($ok, $rejections) = $env.adapters.qualifying(@reqs, package-policy($cfg.policy<adapters> // {}, %wp));
    my @may = @$ok.grep({ .detect.available }).map(*.name);
    my @work = read-work($home, :days(90)).grep({ .agent eq $agent.id });
    my %r = recommend-harness(@may, @work);
    my @refused = @$rejections.map(*.Str);
    if $json {
        $env.stdout.say(encode-json-pretty(%( |%r, agent => $agent.id, refused => @refused )));
        return %r<pick> eq '' ?? EXIT-FAILED !! 0;
    }
    if $g.brief {
        $env.stdout.say(brief-line(%r<pick>, %r<basis>, %r<why>));
        return %r<pick> eq '' ?? EXIT-FAILED !! 0;
    }
    say-the-recommendation($env, $name, %r, @refused);
}

my sub say-nothing-here-can-run-it(Env $env, Bool $json, Str $name, Str $request, $agent, $rejections --> Int) {
    my $w = $env.stdout;
    if $json {
        $w.say(encode-json-pretty(%(
            schema   => 'choice.v1',
            agent    => $agent.id,
            plan     => Any,
            rejected => [ @$rejections.map(*.Str) ],
        )));
        return EXIT-FAILED;
    }
    my @l = header("choose $name", $request.subst(/\s+/, ' ', :g)), '';
    @l.push: nothing-here-can-run-this();
    @l.push: "  $_" for @$rejections.map(*.Str);
    @l.push: '';
    @l.push: next-text(phrase('models.command.see-what-each-harness-can-be-asked-for'), '321 models');
    learn-say($env, @l);
    EXIT-FAILED;
}

#| What earlier runs on this plan cost, where any reported a cost.
my sub row-on-earlier-runs($evidence --> List) {
    return () without $evidence;
    my %e = %$evidence;
    return () unless %e<usdRuns> > 0;
    my $earlier = what-earlier-runs-cost(%e<medianUsd>, duration-words(%e<medianSeconds>), %e<usdRuns>);
    row-lines('earlier:', $earlier).List;
}

my sub say-the-choice(Env $env, Global $g, Str $name, Str $request, $agent, %p --> Int) {
    my @l = header("choose $name", $request.subst(/\s+/, ' ', :g)), subtitle(phrase('models.command.nothing-was-run'),
        $agent.id), '';
    @l.append: row-lines(phrase('models.command.would-run-on'), plan-words(%p) ~ profile-note(%p));
    my $version = (%p<harnessVersion> // '') ne '' ?? " {bare-version(%p<harnessVersion>)}" !! '';
    @l.append: row-lines('harness:', harness-label(%p<harness>) ~ $version);
    @l.append: row-lines('why:', $_) for @(%p<reasons> // []);
    @l.append: row-lines(phrase('models.command.set-by-you'), @(%p<overrides> // []).join(', '))
        if @(%p<overrides> // []);
    @l.append: row-on-earlier-runs(%p<evidence>);
    @l.append: row-lines('if harder:', how-the-plan-climbs(%p));
    @l.append: row-lines('not used:', "{harness-label(.<harness>)}: {.<why>}") for @(%p<considered> // []);
    @l.push: '';
    @l.push: next-text(phrase('models.command.run-it'), ('321', |$g.asked.argv, $name, $request).join(' '));
    @l.push: phrase('models.command.then-set-it-yourself') unless $g.asked.any;
    learn-say($env, @l);
    0;
}

#| What a run on this plan does when the work proves harder: climbs a step, or stays where it was put.
my sub how-the-plan-climbs(%p --> Str) {
    my @ladder = @(%p<ladder> // []);
    my $max = %p<maxEscalations> // 0;
    my $climbs = @ladder && $max > 0;
    return phrase('models.command.it-does-not-climb') unless $climbs;
    my $on-an-unmet-condition = so @(%p<escalateOn> // []).first('unmet_conditions');
    it-climbs-one-step(@ladder[0]<profile>, $max, :$on-an-unmet-condition);
}

#| `321 choose AGENT <request...>`: the plan a run would be pinned to,
#| and why.  Nothing is run and nothing is recorded.
sub cmd-choose(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    @a = @a.grep({ $_ ne '--json' });
    return usage-error($env, 'choose', phrase('models.command.name-an-agent-and-say-the-request'))
        if @a < 2;
    my $name = @a[0];
    my $request = @a[1 .. *].join(' ').trim;
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my ($agent, $err) = load-agent-named($cfg, $g, $name);
    with $err { $env.stderr.say("321: $err"); return EXIT-USAGE }
    my ($workspace, $kind) = resolve-workspace($g.workspace);
    ($workspace, $kind) = ('', 'none') unless touches-workspace($agent.manifest);
    my $home = home-of($env);
    my %wp = (try build-package($cfg, $agent, $g, $request, $workspace, $kind, :$home, :!learn)) // %();
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my $want = try want-for($home, $agent, %wp, $g.asked);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
    my @reqs = requirements($agent.manifest, %wp, @(%wp<capabilities><granted> // []));
    my $policy = package-policy($cfg.policy<adapters> // {}, %wp);
    my ($chosen, $plan, $rejections) = pin-plan($env.adapters, @reqs, $policy, $g.adapter, $want, models-here($home));
    my $w = $env.stdout;
    return say-nothing-here-can-run-it($env, $json, $name, $request, $agent, $rejections) without $chosen;
    if $json {
        $w.say(encode-json-pretty(%(
            schema => 'choice.v1',
            agent  => $agent.id,
            plan   => parse-json(to-wire('ExecutionPlan', load('ExecutionPlan', $plan))),
        )));
        return 0;
    }
    say-the-choice($env, $g, $name, $request, $agent, %$plan);
}

my sub duration-words($seconds --> Str) {
    my $s = ($seconds // 0).Int;
    return sprintf('%dh %02dm', $s div 3600, ($s mod 3600) div 60) if $s >= 3600;
    return sprintf('%dm %02ds', $s div 60, $s mod 60) if $s >= 60;
    "{$s}s";
}

#| `321 harness check | pin | rollback`, asked once: the harnesses that
#| have a version to speak of, and a method for each thing asked.
my class HarnessVersions {
    has Env $.env;
    has Global $.g;
    has Str $.sub;               # check, pin or rollback
    has @.a;                     # the words after it
    has Bool $.json;
    has $!home;
    has $!w;
    has @!adapters;
    has %!now;                   # what stands promoted once pin or rollback has run

    submethod TWEAK {
        $!home = home-of($!env);
        $!w = $!env.stdout;
        @!adapters = $!env.adapters.all.grep({ .executable ne '' || @(.manifest<providers> // []) });
    }

    method named(Str $n) { @!adapters.first({ .name eq $n || harness-label(.name).lc eq $n.lc }) }

    method answer(--> Int) { $!sub eq 'check' ?? self.check !! self.promote-or-go-back }

    method check(--> Int) {
        return usage-error($!env, 'harness check', phrase('models.command.there-is-no-harness-here', name => @!a[0]))
            if @!a and not self.named(@!a[0]).defined;
        my @rows = (@!a ?? (self.named(@!a[0]),) !! @!adapters).map(-> $ad { self.how-it-fits($ad) });
        if $!json {
            $!w.say(encode-json-pretty(%( schema => 'harness-check.v1', harnesses => [ |@rows ] )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line('harness', .<harness>, .<verdict>, .<installed>, .<promoted>, @(.<changed>).join(',')))
                for @rows;
            return 0;
        }
        self.say-the-check(@rows);
    }

    #| An installed harness against what its adapter depends on, and
    #| against the version promoted here.
    method how-it-fits($ad --> Hash) {
        my %c = contract-check($ad);
        my %k = known-good($!home, $ad.name);
        %c<promoted> = (%k<version> // '').Str;
        %c<previous> = ((%k<previous> // {})<version> // '').Str;
        %c<held> = (%k<binary> // '') ne '' && (%k<binary> // '').IO.f;
        # only what its help has stopped naming since the promotion is news
        my %known = @(%k<undocumented> // []).map({ $_ => True });
        %c<changed> = [ @(%c<undocumented> // []).grep({ %c<promoted> eq '' || !%known{$_} }) ];
        %c<verdict> = self!verdict-on(%c);
        %c;
    }

    #| The check's one word on a harness: not ready, look, or how it fits.
    method !verdict-on(%c --> Str) {
        return 'not ready' unless %c<available>;
        return 'look' if @(%c<changed> // []);
        return 'fits, not promoted' if %c<promoted> eq '';
        %c<promoted> eq %c<installed> ?? 'fits, promoted' !! 'fits, newer than promoted';
    }

    method say-the-check(@rows --> Int) {
        my @l = header('harness check', phrase('models.command.harnesses-against-what-is-asked')), '';
        @l.append: self!lines-on-one-harness($_) for @rows;
        my $new = @rows.first({ .<verdict> eq 'fits, not promoted' | 'fits, newer than promoted' | 'look' });
        @l.push: $new.defined
            ?? next-text(phrase('models.command.promote-it-after-an-accepted-run'), "321 harness pin {$new<harness>}")
            !! next-text(phrase('models.command.see-what-each-can-be-asked-for'), '321 models');
        learn-say($!env, @l);
        0;
    }

    #| What the check says of one harness: its verdict, the flags its help
    #| names, what it stopped naming, and what stands promoted.
    method !lines-on-one-harness(%r --> List) {
        my @flags   = @(%r<flags> // []);
        my @changed = @(%r<changed> // []);
        my $mark = %r<verdict>.starts-with('fits') ?? glyph('yes')
                !! %r<verdict> eq 'look'           ?? glyph('unknown')
                !!                                    glyph('no');
        my $help = @flags
            ?? phrase('models.command.flags-in-its-help',
                documented => @flags.grep(*<documented>).elems, passed => @flags.elems)
            !! phrase('models.command.its-help-could-not-be-read');
        my @l;
        my $not-here = %r<available> ?? '' !! "   {%r<reason>}";
        @l.push: "  $mark {harness-label(%r<harness>)} {%r<installed>}".trim-trailing ~ $not-here;
        @l.push: '      ' ~ $help if %r<available> or @flags;
        @l.push: '      ' ~ phrase('models.command.not-in-its-help', flags => @changed.join(', ')) if @changed;
        @l.push: '      promoted: ' ~ self!what-stands-promoted(%r);
        @l.push: '      ' ~ phrase('models.command.kept-on-disk', versions => %r<beside>.keys.sort.join(', '))
            if %r<beside>.elems > 1;
        @l.push: '';
        @l.List;
    }

    #| The version promoted for a harness, whether 321 holds it, and the one before.
    method !what-stands-promoted(%r --> Str) {
        return phrase('models.command.none-promoted-yet') if %r<promoted> eq '';
        the-version-promoted(%r<promoted>, %r<previous>,
            held         => so %r<held>,
            is-installed => %r<promoted> eq %r<installed>);
    }

    method promote-or-go-back(--> Int) {
        unless @!a {
            return usage-error($!env,
                "harness $!sub", phrase('models.command.name-the-harness-to', pin-or-rollback => $!sub));
        }
        my $ad = self.named(@!a[0]);
        return usage-error($!env,
            "harness $!sub", phrase('models.command.there-is-no-harness-here', name => @!a[0])) without $ad;
        my $refused = $!sub eq 'pin' ?? self.promote-one($ad) !! self.go-back-one($ad);
        return $refused if $refused.defined;
        self.say-what-stands-promoted($ad);
    }

    #| The exit code where it could not be done; nothing where it was.
    method promote-one($ad) {
        my %c = contract-check($ad);
        my $version = (@!a[1] // %c<installed>).Str;
        if $version eq '' {
            $!env.stderr.say('321: ' ~ phrase('models.command.not-here-so-no-version-to-promote', harness => $ad.name));
            return EXIT-FAILED;
        }
        my $binary = (%c<beside>{$version} // '').Str;
        if @!a[1].defined and $version ne %c<installed> and $binary eq '' {
            my @kept = %c<beside> ?? %c<beside>.keys.sort !! ();
            $!env.stderr.say('321: ' ~ that-version-is-not-on-this-machine($ad.name, $version, %c<installed>, @kept));
            return EXIT-FAILED;
        }
        %!now = promote($!home, $ad.name, $version, $binary, undocumented => @(%c<undocumented> // []));
        Int;
    }

    method go-back-one($ad) {
        %!now = (try roll-back($!home, $ad.name)) // %();
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-FAILED }
        Int;
    }

    method say-what-stands-promoted($ad --> Int) {
        my $held = (%!now<binary> // '') ne '' && %!now<binary>.IO.f;
        my $before = ((%!now<previous> // {})<version> // '');
        if $!json {
            $!w.say(encode-json-pretty(%(
                schema  => 'harness-pin.v1',
                harness => $ad.name,
                |%!now,
                held    => $held,
            )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line('promoted', $ad.name, %!now<version>, ($held ?? 'held' !! 'recorded'), $before));
            return 0;
        }
        my @l = header("harness $!sub", "{harness-label($ad.name)} {%!now<version>}"), '';
        @l.append: row-lines('promoted:', phrase(($!sub eq 'rollback')
            ?? 'models.command.promoted-now.rolled-back'
            !! 'models.command.promoted-now.not-rolled-back', version => %!now<version>));
        @l.append: row-lines('runs on:', $held
            ?? phrase('models.command.runs-the-version-held', binary => %!now<binary>)
            !! phrase('models.command.runs-whatever-is-installed', version => %!now<version>));
        @l.append: row-lines('before it:', (%!now<previous> // {})<version>) if $before ne '';
        @l.push: '';
        @l.push: $before ne '' && $!sub eq 'pin'
            ?? next-text(phrase('models.command.go-back-if-this-one-disappoints'), "321 harness rollback {$ad.name}")
            !! next-text(phrase('models.command.see-it-against-what-is-asked'), '321 harness check');
        learn-say($!env, @l);
        0;
    }
}

#| `321 harness check | pin | rollback`: which version of a harness is
#| trusted here.  check reads the installed harness against what its
#| adapter depends on, and calls no model.
sub cmd-harness-versions(Env $env, Global $g, @args --> Int) is export {
    my $sub = @args[0];
    my @a = @args[1 .. *].grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    HarnessVersions.new(:$env, :$g, :$sub, :@a, :$json).answer;
}
