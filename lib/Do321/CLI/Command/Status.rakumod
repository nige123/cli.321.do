unit module Do321::CLI::Command::Status;

#| `321 status`: the runs, newest first.

use Do321::JSON;
use Do321::Protocol;
use Do321::Trust::Keys;
use Do321::Controller;
use Do321::Harness::Enforcement;
use Do321::Screen::Look;
use Do321::Screen::Catalogue;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::AgentNamed;
use Do321::CLI::HarnessOptions;

#| One run's line on the status screen, from its directory under
#| ~/.321/runs: when it started, which agent, what was asked, how it
#| ended, and the question it is waiting on if it ended blocked.  A
#| directory with a package but no receipt is a run that has not ended.
sub run-summary(IO::Path $dir, %alias-of --> Hash) {
    my %wp = (try parse-json($dir.add('work-package.json').slurp)) // %();
    my %r  = $dir.add('receipt.json').f ?? (try parse-json($dir.add('receipt.json').slurp)) // %() !! %();
    my $id = (%wp<agent><id> // %r<agent><id> // '').Str;
    my $agent = %alias-of{$id} // $id;
    %(
        packageId => $dir.basename,
        startedAt => (%r<startedAt> // %wp<issuedAt> // '').Str,
        agent     => $agent,
        objective => (%wp<objective> // '').Str,
        status    => (%r ?? %r<status>.Str !! 'running'),
        blockedOn => (%r<blockedOn> // '').Str,
        summary   => (%r<summary> // '').Str,
        receipt   => $dir.add('receipt.json').Str,
    );
}

#| How long ago, as a person says it: "just now", "5 mins ago", "3 hours
#| ago", "yesterday", "4 days ago"; beyond a week the date, with the year
#| once it differs.  A run is placed by how far back it is, not by a clock.
sub when-text(Str $iso, DateTime :$now = DateTime.now --> Str) is export {
    return '' if $iso eq '';
    my $d = try DateTime.new($iso);
    return '' without $d;
    my $s = ($now - $d).Int;
    return 'just now'           if $s < 60;
    my $m = $s div 60;
    return "$m min{$m == 1 ?? '' !! 's'} ago" if $m < 60;
    my $h = $s div 3600;
    return "$h hour{$h == 1 ?? '' !! 's'} ago" if $h < 24;
    my $days = $now.local.Date - $d.local.Date;
    return 'yesterday'          if $days <= 1;
    return "$days days ago"     if $days < 7;
    my $l = $d.local;
    my $md = sprintf('%d %s', $l.day, <Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec>[$l.month - 1]);
    $l.year == $now.local.year ?? $md !! "$md {$l.year}";
}

#| What `321 status` has to say, worked out once: where this is, who can
#| be asked, how receipts are signed and the last runs; then said as a
#| document, as records, or on the screen.
my class StatusSaid {
    has Env $.env;
    has Global $.g;
    has @.args;
    has Int $.want;          # how many of the last runs to show
    has %!ctx;
    has $!home;
    has $!workspace;
    has $!kind;
    has $!cfg;
    has $!iz4;               # the workspace's IZ4 file, where it has one
    has @!harnesses;
    has $!key;
    has $!runs;
    has @!runs;              # the last runs, newest first
    has $!total;
    has @!agents;
    has $!done;              # how many of the runs shown completed
    has $!w;

    submethod TWEAK {
        $!w = $!env.stdout;
        %!ctx = help-ctx($!env);
        $!home = home-of($!env);
        ($!workspace, $!kind) = resolve-workspace($!g.workspace);
        $!cfg = try trust-of($!env);
        my %alias-of = $!cfg.defined ?? $!cfg.aliases.kv.map(-> $a, $id { $id.Str => $a }).Hash !! %();

        # the workspace and whether its IZ4 is enforced in a harness that is here
        $!iz4 = $!workspace ne '' ?? find-iz4-file($!workspace) !! IO::Path;
        @!harnesses = self.how-the-harnesses-here-hold-the-iz4;

        # receipt signing
        $!key = try load-key($!home);

        # the last runs, newest first
        $!runs = $!home.add('runs');
        my @dirs = $!runs.d ?? $!runs.dir.grep(*.d).sort(*.basename).reverse !! ();
        @!runs = @dirs.head($!want).map({ run-summary($_, %alias-of) });
        $!total = @dirs.elems;
        @!agents = @(%!ctx<agents> // []);
        $!done = @!runs.grep({ .<status> eq 'completed' | 'no_change' }).elems;
    }

    #| In the controller's own words: the headline iz4 status gives for each
    #| harness that is here (aware, enforced, ...), never a reading of ours.
    method how-the-harnesses-here-hold-the-iz4(--> List) {
        return () unless $!iz4.defined && $!iz4.f;
        my @harnesses;
        my $controller = controller-named('iz4');
        for harness-adapters($!env).grep({ .detect.available }) -> $a {
            my %s = (try enforcement-status($a, $controller, $!workspace.IO)) // %();
            next unless %s;
            @harnesses.push(%( harness => $a.name, headline => (%s<headline> // '').Str ));
        }
        @harnesses.List;
    }

    method where-this-is(--> Str) {
        return 'no workspace (not inside a git repository)' if $!workspace eq '';
        "$!workspace ($!kind)" ~ self.how-its-iz4-is-held;
    }

    #| The workspace's IZ4, as a clause: absent, present, or how each
    #| harness here holds it.
    method how-its-iz4-is-held(--> Str) {
        return ', no IZ4' unless $!iz4.defined && $!iz4.f;
        return ', IZ4 present' unless @!harnesses;
        ', IZ4 ' ~ @!harnesses.map({ "{.<headline>.lc} in {.<harness>}" }).join('; ');
    }

    method how-receipts-are-signed(--> Str) {
        $!key.defined ?? "signed with key {public-part(%$!key)<keyId>}" !! 'unsigned (no key; 321 key new makes one)';
    }

    method answer(--> Int) {
        return self.say-the-document if $!g.json-out || is-in('--json', @!args);
        return self.say-the-records if $!g.brief;
        self.say-the-screen;
    }

    method say-the-document(--> Int) {
        $!env.stdout.say(encode-json-pretty(%(
            schema    => 'status.v1',
            version   => VERSION,
            host      => $*KERNEL.hostname.Str,
            workspace => %(
                path      => $!workspace,
                kind      => $!kind,
                iz4       => ($!iz4.defined && $!iz4.f ?? $!iz4.Str !! ''),
                harnesses => @!harnesses,
            ),
            trust     => %(
                path   => ($!cfg.defined ?? $!cfg.path.Str !! ''),
                exists => %!ctx<trust-exists>,
                agents => %!ctx<agents>,
            ),
            deploy    => %(
                bound   => %!ctx<dp-bound>,
                bin     => %!ctx<dp-bin>,
                execute => %!ctx<dp-execute>,
            ),
            receipts  => %(
                signed => $!key.defined,
                keyId  => ($!key.defined ?? public-part(%$!key)<keyId> !! ''),
            ),
            runs      => %(
                total  => $!total,
                recent => @!runs,
            ),
        )));
        0;
    }

    #| One run per line, newest first, for a tool: when (ISO 8601), agent,
    #| status, what was asked, what it waits on.
    method say-the-records(--> Int) {
        for @!runs {
            $!env.stdout.say(brief-line(.<startedAt>, .<agent>, run-word(.<status>), .<objective>, .<blockedOn>));
        }
        0;
    }

    method say-the-screen(--> Int) {
        $!w.say(header('status'));
        $!w.say(subtitle(VERSION, $*KERNEL.hostname.Str));
        $!w.say('');
        self.say-the-runtime;
        self.say-the-last-runs;
        self.say-the-next-step;
        0;
    }

    method row(Str $label, Str $value) { $!w.say(sprintf('%-13s %s', $label, $value)) }

    method say-the-runtime {
        self.row('here:', self.where-this-is);
        self.row('agents:', @!agents
            ?? "{@!agents.elems} configured ({trim-to(@!agents.join(', '), 40)}); trust: {$!cfg.path}"
            !! (%!ctx<trust-exists> ?? "none configured in {$!cfg.path}" !! 'none; no trust file yet'));
        my $bound   = %!ctx<dp-bound> ?? "dp bound ({%!ctx<dp-bin>})" !! 'dp not bound (DP_BIN unset)';
        my $execute = %!ctx<dp-execute> ne ''
            ?? "enabled for {%!ctx<dp-execute>}"
            !! 'not enabled here (DP_EXECUTE unset)';
        self.row('deploy:', $bound ~ '; execute ' ~ $execute);
        self.row('receipts:', self.how-receipts-are-signed);
        $!w.say('');
    }

    method say-the-last-runs {
        if @!runs { self.say-each-of-the-last-runs }
        else      { self.row('last runs:', 'none yet') }
        $!w.say('');
    }

    method say-each-of-the-last-runs {
        my $more = $!total > @!runs ?? ' (321 status --runs N for more)' !! '';
        self.row('last runs:', "{@!runs.elems} of $!total, " ~ "$!done completed" ~ $more);
        $!w.say(self.line-of-a-run($_)) for @!runs;
        $!w.say('  a receipt says what ran and what changed, never that the work is right');
    }

    #| One run in three columns: how long ago, what was asked as it was
    #| typed, and how it ended; a question it waits on follows its line.
    method line-of-a-run(%r --> Str) {
        my $line = sprintf('  %-13s %-44s %s',
            when-text(%r<startedAt>), trim-to("{%r<agent>} {%r<objective>}", 44), last-word(%r<status>));
        $line ~= '   ' ~ trim-to(%r<blockedOn>, 40) if %r<blockedOn> ne '';
        $line;
    }

    method say-the-next-step {
        # the next step: the newest run waiting on a person wins
        my $blocked = @!runs.first({ .<status> eq 'blocked' && .<blockedOn> ne '' });
        # an older failure that later runs moved past is not news
        my $failed  = @!runs && @!runs[0]<status> eq 'failed' ?? @!runs[0] !! Nil;
        my $running = @!runs.first({ .<status> eq 'running' });
        $!w.say(self.next-step-after($blocked, $running, $failed));
        # a clean state is said last, plainly, and only when it is so: every
        # run shown ended completed and nothing waits on the person
        if @!runs && $!done == @!runs && !$blocked && !$running && !$failed {
            $!w.say('');
            $!w.say(all-well('clear',
                "the last {many-of(@!runs.elems, 'run')} completed and nothing is waiting on you."));
        }
    }

    #| The one next step: a run waiting on an answer comes first, then one
    #| that has not ended, then the last run failing; else what to ask.
    method next-step-after($blocked, $running, $failed --> Str) {
        with $blocked {
            return next-text("a run is waiting on an answer: {.<blockedOn>}", "321 {.<agent>} {.<objective>} <answer>");
        }
        with $running {
            return next-text('a run has not ended; its directory has the package but no receipt yet',
                "ls {$!runs.add(.<packageId>)}");
        }
        with $failed {
            return next-text('the last run failed; its receipt names the cause. Fix that, then ask again',
                "321 {.<agent>} {.<objective>}");
        }
        my $first = @!agents ?? @!agents[0] !! 'helper';
        return next-text('no agent is configured yet; set one up', '321 help trust') unless @!agents;
        return next-text('make a first run', "321 $first status") unless @!runs;
        next-text('ask the next thing', "321 $first <request...>");
    }
}

#| `321 status`: what is going on with this 321, on one screen: the
#| runtime, the workspace and its IZ4, the agents, the deploy binding,
#| receipt signing, the last runs, and the next step the newest run that
#| needs a person is waiting for.  This is the runtime's own state; an
#| agent's `status` request (321 <agent> status) is the engine's view of
#| services, a different thing.
sub cmd-status(Env $env, Global $g, @args --> Int) is export {
    my $want = 5;
    if @args && @args[0] eq '--runs' {
        my $said = (@args[1] // '5').Str;
        return usage-error($env, 'status', "--runs takes a number of runs, not '$said'") unless $said ~~ / ^ \d+ $ /;
        $want = $said.Int max 1;
    }
    elsif @args && @args[0] ne '--json' {
        return usage-error($env, 'status', "it takes --runs N, --json and --brief, not '{@args[0]}'");
    }
    StatusSaid.new(:$env, :$g, :@args, :$want).answer;
}
