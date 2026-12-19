unit module Do321::Run::Host;

#| The run host: one detached process per run, which outlives the
#| terminal that started it.  It runs the same runtime a person or a work
#| system runs (`321 run --package FILE`), as its child, so there is one
#| runtime path: trust, grants, approvals, ordered directives and the
#| receipt are all the runtime's, unchanged.  The host adds only what a
#| run needs to be watched and controlled from elsewhere:
#|
#|   - it records who it is (pid, start time, boot) so nothing is mistaken
#|     for it after it is gone;
#|   - it is the only writer of the run's event log;
#|   - it takes requests from the run's inbox, numbers them in the order
#|     they arrive and hands them to the runtime as directives;
#|   - it is the subreaper of everything below it, and when the runtime
#|     ends it stops whatever the agent left running, and records that.
#|
#| It never writes the receipt and never changes one (the receipt is the
#| runtime's: work-package-immutable.cli.321.do).  A stop always reaches
#| the runtime first; signals are the fallback, never the first word
#| (a person can always stop the run, and safely).

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust;
use Do321::CLI;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::AgentNamed;
use Do321::CLI::Package;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Harness::Names;
use Do321::Run::Resources;
use Do321::Operations::Dossier;
use Do321::Trust::Issuers;

constant HOST-VERSION is export = '0.24.0';
#| How long a delivered stop may take before the host signals the runtime.
constant STOP-GRACE = 30;
#| How long a stopped process gets between SIGTERM and SIGKILL.
constant KILL-GRACE = 5;
#| How large a run's log may grow before the agent's words are dropped.
constant LOG-CAP = 64 * 1_048_576;
#| Exit code when a run started and how it ended is unknown.
constant EXIT-LOST is export = 6;

# ---------------------------------------------------------------- launch

#| A run on its way to being launched: what was asked for it, and what
#| each stage worked out for the stages after it.  A stage gives the
#| reason the run cannot start, or nothing.
my class RunBeingLaunched {
    has Str $.agent-name;
    has Str $.request;
    has Str $.workspace;
    has Str $.trust-path;
    has IO::Path $.home;
    has Str $.via;
    has %.continues;
    has RunDir $.follows;
    has Str $.harness;
    has Bool $.isolate;
    has @.with;
    has @.grant;
    has @.want;
    has @.skill;
    has %.orchestration;
    has $.ceiling;
    has $.max-usd;
    has Str $.timeout;
    has Str $.step;
    has @.recall;
    has @.lease;
    has Str $.schema;
    has $!prev-bytes;           #= the receipt a follow-up goes on from
    has Str $!adapter = '';     #= the harness asked for, by its own name
    has $!cfg;
    has $!g;
    has $!agent;
    has $!ws;
    has $!kind;
    has %!isolation;            #= the worktree it was given, if it was given one
    has %!wp;
    has %!queue;                #= what it waits its turn for
    has %!res-at;               #= where the worktrees of its resources are
    has RunDir $!rd;

    #| (the run's directory, nothing) or (no directory, why not).
    method launch(--> List) {
        return (RunDir, 'say what the agent should do') if $!request.trim eq '';
        my $why = self!read-the-receipt-it-follows
            // self!choose-its-harness
            // self!load-its-agent
            // self!place-it
            // self!build-its-package
            // self!hold-it-to-what-may-be-handed-on
            // self!give-it-worktrees-of-what-it-writes
            // self!keep-what-the-followed-run-ran-with
            // self!make-its-directory
            // self!write-what-it-is
            // self!start-its-host;
        ($!rd, $why);
    }

    #| A follow-up goes on from a receipt: a run still going has none
    method !read-the-receipt-it-follows(--> Str) {
        with $!follows {
            return "{.short} has no receipt yet; a run is talked to while it works with steer" unless .receipt-file.e;
            $!prev-bytes = try .receipt-file.slurp(:bin);
            return "cannot read {.short}'s receipt: {$!.message}" if $!;
        }
        Str;
    }

    #| The harness is chosen here or left to the runtime, which picks the
    #| first one able to enforce what the package needs.  Either way the
    #| runtime checks it again: a choice never widens what is enforced.
    method !choose-its-harness(--> Str) {
        return Str if $!harness eq '';
        my ($name, $why) = check-harness($!harness);
        return $why with $why;
        $!adapter = $name;
        Str;
    }

    #| The agent, loaded as the trust file pins it, with what this launch asked for it.
    method !load-its-agent(--> Str) {
        private-umask();
        $!cfg = try load-trust($!trust-path ne '' ?? $!trust-path.IO !! default-trust-path());
        return $!.message if $!;
        $!g = Do321::CLI::Env::Global.new(:trust-path($!trust-path), :workspace($!workspace));
        $!g.with.push($_) for @!with;
        $!g.grant.push($_) for @!grant;
        $!g.skill.push($_) for @!skill;
        $!g.wants.push($_) for @!want;
        $!g.step = $!step;
        $!g.recall.push($_) for @!recall;
        $!g.schema = $!schema;
        my ($loaded, $err) = load-agent-named($!cfg, $!g, $!agent-name);
        return $err with $err;
        $!agent = $loaded;
        Str;
    }

    #| Where it works: the workspace, or a worktree of it where it was asked for one.
    method !place-it(--> Str) {
        ($!ws, $!kind) = resolve-workspace($!workspace);
        ($!ws, $!kind) = ('', 'none') unless needs-workspace($!agent.manifest);
        # Two runs that write never share a workspace: the second is refused,
        # or given a worktree of its own.
        if $!ws ne '' && $!isolate {
            return "$!ws is not a git repository, so a run cannot have a worktree of it" unless $!kind eq 'git';
            my ($path, $base, $why) = make-worktree($!ws, $!home);
            return $why with $why;
            %!isolation =
                kind => 'git-worktree',
                of   => $!ws,
                path => $path,
                base => $base;
            $!ws = $path;
        }
        Str;
    }

    #| Otherwise a run that writes waits its turn for the workspace, and a
    #| run past the agent's standing limit (policy.now) waits for a place:
    #| the run's own host does the waiting, oldest first.  Nothing here
    #| chooses between pieces of work.
    method !build-its-package(--> Str) {
        %!wp = (try build-package($!cfg, $!agent, $!g, $!request, $!ws, $!kind,
                                  :home($!home), harness => $!adapter)) // %();
        if $! {
            my $why = $!.message;
            drop-worktree(%!isolation) if %!isolation;
            return $why;
        }
        # What it was granted, not what its agent might be: a run that only
        # reads never waits for the workspace.
        %!queue = workspace => so($!ws ne '' && !%!isolation && writes-with(@(%!wp<capabilities><granted> // []))),
                    limit => (($!cfg.policy // {})<now> // 0).Int,
                    # what it holds while it runs, by name: a port, a database, a deployment target
                    |(@!lease ?? (leases => [ @!lease.map(*.Str).unique ]) !! ());
        Str;
    }

    #| A run another run delegated to is granted what it would be on its
    #| own and nothing that one may not hand on; it spends from what is
    #| left of the whole, by the time left to the whole.
    method !hold-it-to-what-may-be-handed-on(--> Str) {
        return Str without $!ceiling;
        my @over = @(%!wp<capabilities><granted> // []).grep({ $_ ∉ @($!ceiling) });
        if @over {
            drop-worktree(%!isolation) if %!isolation;
            unstage-dossier(%!wp, :home($!home));
            return "$!agent-name would be granted {@over.join(', ')}, "
                ~ "which the run that delegates to it may not hand on";
        }
        if $!max-usd.defined && ((%!wp<capabilities><limits><maxUsd> // Inf) > $!max-usd) {
            %!wp<capabilities><limits><maxUsd> = $!max-usd.Num;
        }
        my $own = (%!wp<capabilities><limits><timeout> // '').Str;
        if $!timeout ne '' && ($own eq '' || parse-duration($!timeout) < parse-duration($own)) {
            %!wp<capabilities><limits><timeout> = $!timeout;
        }
        Str;
    }

    #| A run with a worktree of its workspace gets one of every repository
    #| it may change, so nothing it writes lands in a checkout a person or
    #| another run is using.  What it only reads is read where it is.
    method !give-it-worktrees-of-what-it-writes(--> Str) {
        return Str unless $!isolate;
        my ($found, $) = resolve-resources($!home, @(%!wp<resources> // []));
        for @$found.grep({ .<kind> eq 'git' && .<access> eq ACCESS-WRITE }) -> %r {
            my ($path, $base, $why) = make-worktree(%r<path>, $!home);
            return self!take-back-the-worktrees("the resource '{%r<name>}': $why") with $why;
            %!res-at{%r<name>} = %(
                path => $path,
                of   => %r<path>,
                base => $base
            );
        }
        Str;
    }

    #| A worktree could not be made: the ones made already are taken back,
    #| and so is the dossier; the reason, as given.
    method !take-back-the-worktrees(Str $why --> Str) {
        drop-worktree($_) for %!isolation, |%!res-at.values;
        unstage-dossier(%!wp, :home($!home));
        $why;
    }

    #| A follow-up is the same agent as it was running: the grants, limits
    #| and placement the followed package carried, not this shell's
    #| defaults, so a harness able to run that run can run this one.  The
    #| local ceiling still bounds them, here and again in the runtime.
    method !keep-what-the-followed-run-ran-with(--> Str) {
        return Str without $!follows;
        my %was = followed-package($!follows, $!home);
        %!wp<capabilities> = %was<capabilities>
            if %was<capabilities> ~~ Associative && (%was<capabilities><granted>:exists);
        %!wp<placement> = %was<placement> if (%was<placement> // '') ne '';
        with self!what-local-policy-does-not-allow -> $why {
            unstage-dossier(%!wp, :home($!home));
            return $why;
        }
        my $ps = validate-work-package(%!wp);
        if $ps { unstage-dossier(%!wp, :home($!home)); return "the follow-up package is not valid: $ps" }
        Str;
    }

    #| The first grant local policy (its capability ceiling) does not
    #| allow, said; nothing where it allows them all.
    method !what-local-policy-does-not-allow(--> Str) {
        my $allowed = $!cfg.policy<capabilityCeiling> // return Str;
        for @(%!wp<capabilities><granted> // []) -> $c {
            next if $c (elem) @$allowed;
            return "local policy does not allow $c, which {$!follows.short} ran with "
                ~ "(policy.capabilityCeiling in {$!cfg.path})";
        }
        Str;
    }

    #| The run's own directory, private to the person, on a filesystem that can be trusted with it.
    method !make-its-directory(--> Str) {
        $!rd = try {
            private-dir(home-dir-of($!home));
            private-dir(runs-root($!home));
            # Control files rely on rename and O_EXCL meaning the same thing to
            # every reader: on a network filesystem they may not.
            with weak-filesystem(runs-root($!home).Str) {
                die "{runs-root($!home)} is on $_, and runs need a local filesystem; "
                    ~ "set DO_321_HOME to a local directory" if $_ ne '';
            }
            my $r = run-dir(%!wp<packageId>, $!home);
            private-dir($r.dir);
            private-dir($r.inbox);
            $r;
        };
        # a refusal that already says what to do needs no preface
        if $! {
            unstage-dossier(%!wp, :home($!home));
            my $says-what-to-do = $!.message.contains('DO_321_HOME') || $!.message.contains('not safe to use');
            return ($says-what-to-do ?? '' !! 'cannot make the run directory: ') ~ $!.message;
        }
        Str;
    }

    #| The package, where its resources are, the receipt it follows, and run.json: what the host reads.
    method !write-what-it-is(--> Str) {
        write-atomic($!rd.package-file, to-wire('WorkPackage', %!wp) ~ "\n", :durable);
        write-atomic(run-resources-file($!rd.dir), encode-json-pretty(%!res-at) ~ "\n", :durable) if %!res-at;
        write-atomic(follows-file($!rd), $!prev-bytes.decode, :durable) with $!prev-bytes;
        my %run = self!what-the-run-is;
        write-atomic($!rd.run-file, encode-json-pretty(%run) ~ "\n", :durable);
        Str;
    }

    #| run.json: what the run was started with, as the host and the crew list read it.
    method !what-the-run-is(--> Hash) {
        my %m = $!agent.manifest;
        my %run =
            schema        => SCHEMA-RUN,
            runId         => %!wp<packageId>,
            attempt       => 1,
            continues     => (%!continues ?? %!continues !! Nil),
            follows       => ($!follows.defined
                                 ?? %( runId => $!follows.id, receiptDigest => digest-bytes($!prev-bytes) )
                                 !! Nil),
            agent         => {
                id          => $!agent.id,
                name        => $!agent-name,
                version     => (%m<version> // ''),
                displayName => (%m<displayName> // $!agent-name),
                byline      => byline-of(%m)
            },
            request       => $!request,
            workspace     => $!ws,
            grants        => [ |@(%!wp<capabilities><granted> // []) ],
            harness       => { requested => $!adapter },
            isolation     => (%!isolation ?? %!isolation !! Nil),
            queue         => %!queue,
            with          => [ |@!with ],
            asked         => [ |@!grant ],
            skills        => [ |@!skill ],
            orchestration => (%!orchestration ?? %!orchestration !! Nil),
            |($!step ne '' ?? (step => $!step, recall => [ |@!recall.map(*.Str) ]) !! ()),
            |($!schema ne '' ?? (outputSchema => $!schema) !! ()),
            launchedBy    => { uid => my-uid(), via => $!via },
            launchedAt    => now-iso();
        %run;
    }

    #| The host, in a session of its own, so the run outlives this terminal.
    method !start-its-host(--> Str) {
        my $spawned = spawn-host($!rd);
        with $spawned { unstage-dossier(%!wp, :home($!home)); return "the host did not start: $spawned" }
        Str;
    }
}

#| Start a run that outlives this terminal.  The package is built exactly
#| as `321 <agent> <request>` builds it, through the CLI's own builder:
#| the same trust, the same grants inside the same policy ceiling.  A run
#| launched here carries no approval; an approval stays where a person
#| gives one.  Returns (RunDir, error).
sub launch-run(Str $agent-name, Str $request, Str :$workspace = '', Str :$trust-path = '',
               IO::Path :$home = home-dir(), Str :$via = 'mission-control', :%continues, RunDir :$follows,
               Str :$harness = '', Bool :$isolate = False, :@with, :@grant, :@want, :@skill, :%orchestration,
               :$ceiling, :$max-usd, Str :$timeout = '', Str :$step = '', :@recall, :@lease,
               Str :$schema = '' --> List) is export {
    RunBeingLaunched.new(:$agent-name, :$request, :$workspace, :$trust-path, :$home, :$via, :%continues,
        :$follows, :$harness, :$isolate, :@with, :@grant, :@want, :@skill, :%orchestration, :$ceiling,
        :$max-usd, :$timeout, :$step, :@recall, :@lease, :$schema).launch;
}

#| A package something else issued, on its way to being hosted: what
#| came with it, and what each stage worked out for the stages after
#| it.  A stage gives the reason it cannot be hosted, or nothing.
my class PackageBeingHosted {
    has IO::Path $.file;
    has Str $.workspace;
    has Str $.continue;
    has Str $.follows;
    has IO::Path $.home;
    has Str $.via;
    has Str $.harness;
    has Str $.signature;
    has $!raw;                  #= the package, byte for byte as it came
    has $!doc;
    has %!sig;
    has %!wp;
    has $!ws;
    has $!id;
    has Str $!adapter = '';     #= the harness asked for, by its own name
    has %!prev;                 #= the receipt a continuation goes on from
    has $!prev-bytes;
    has $!after-bytes;          #= the receipt a follow-up comes after
    has %!issuer;               #= who signed it, where a signature held
    has $!unsigned;
    has $!key-id;
    has RunDir $!rd;
    has %!told;                 #= what it is told beside the package, where a person linked it

    #| (the run's directory, nothing) or (no directory, why not).
    method host(--> List) {
        my $why = self!read-the-file
            // self!read-its-signature
            // self!judge-the-package
            // self!choose-its-harness
            // self!read-the-receipt-it-continues
            // self!read-the-receipt-it-follows
            // self!hold-it-to-its-signature
            // self!make-its-directory
            // self!write-what-it-is
            // self!start-its-host;
        ($!rd, $why);
    }

    #| The file, as the bytes it came as and the JSON they are.
    method !read-the-file(--> Str) {
        return "no such file: $!file" unless $!file.f;
        $!raw = try $!file.slurp;
        return "cannot read $!file: {$!.message}" if $!;
        $!doc = try parse-json($!raw);
        return "$!file is not JSON" unless $!doc ~~ Associative;
        Str;
    }

    #| Who issued it, if an issuer trusted here signed it: that brings it into
    #| this place's Terrain, and grants nothing to run
    method !read-its-signature(--> Str) {
        return Str if $!signature eq '';
        return "no such signature file: $!signature" unless $!signature.IO.f;
        my $sd = try parse-json($!signature.IO.slurp);
        return "$!signature is not a signature: it is not a JSON object" unless $sd ~~ Associative;
        %!sig = %$sd;
        Str;
    }

    #| The package, with the caller's workspace filled in, judged whole; its id names the run.
    method !judge-the-package(--> Str) {
        %!wp = (try load('WorkPackage', $!doc)) // %();
        return "$!file is not a work package: {$!.message}" if $!;
        # the workspace: the caller's word, else the package's; caller-owned
        # either way, and never a worktree of 321's making.  An issuer leaves
        # the path out on purpose, since its digest is taken over the document
        # as issued, so the caller's word is filled in before the package is
        # judged, as the runtime does
        $!ws = $!workspace ne '' ?? $!workspace !! ((%!wp<workspace> // {})<path> // '').Str;
        return "no such directory: $!ws" if $!ws ne '' && !$!ws.IO.d;
        $!ws = $!ws.IO.absolute.Str if $!ws ne '';
        %!wp<workspace><path> = $!ws if $!ws ne '' && ((%!wp<workspace> // {})<path> // '') eq '';
        my $problems = validate-work-package(%!wp);
        return "$!file is not a work package: {$problems.Str}" if $problems;
        $!id = %!wp<packageId>.Str;
        return "packageId '$!id' is not a ULID, so it cannot name a run" unless valid-run-id($!id);
        Str;
    }

    #| The harness asked for, where one was: the runtime checks it again.
    method !choose-its-harness(--> Str) {
        return Str if $!harness eq '';
        my ($name, $why) = check-harness($!harness);
        return $why with $why;
        $!adapter = $name;
        Str;
    }

    #| A continuation: the receipt it goes on from, read now and kept with
    #| the run, so the runtime continues exactly what the issuer named
    method !read-the-receipt-it-continues(--> Str) {
        return Str if $!continue eq '';
        return "no such receipt: $!continue" unless $!continue.IO.f;
        $!prev-bytes = try $!continue.IO.slurp(:bin);
        return "cannot read $!continue: {$!.message}" if $!;
        my $p = try parse-json($!prev-bytes.decode);
        return "$!continue is not a run receipt" unless $p ~~ Associative && ($p<schema> // '') eq SCHEMA-RUN-RECEIPT;
        return "$!continue is the receipt of package {$p<packageId> // ''}, not $!id" if ($p<packageId> // '') ne $!id;
        %!prev = %$p;
        Str;
    }

    #| A follow-up: a new package after an earlier run, often the next turn
    #| of one talk.  The receipt is kept with the run; the runtime checks it
    #| and, on the same harness, takes its session on.  Its budget is its own.
    method !read-the-receipt-it-follows(--> Str) {
        return '--continue goes on with the same package, --follows comes after another: give one'
            if $!continue ne '' && $!follows ne '';
        return Str if $!follows eq '';
        return "no such receipt: $!follows" unless $!follows.IO.f;
        $!after-bytes = try $!follows.IO.slurp(:bin);
        return "cannot read $!follows: {$!.message}" if $!;
        my $p = try parse-json($!after-bytes.decode);
        return "$!follows is not a run receipt" unless $p ~~ Associative && ($p<schema> // '') eq SCHEMA-RUN-RECEIPT;
        return "$!follows is the receipt of this same package: a run that goes on from it takes --continue"
            if ($p<packageId> // '') eq $!id;
        Str;
    }

    #| A package that comes signed is what its signature says, or nothing: one
    #| that does not hold is refused, never run as if it had come unsigned.  An
    #| issuer trusted with signatures required refuses one that comes without.
    method !hold-it-to-its-signature(--> Str) {
        return self!hold-it-to-the-signature-it-came-with if %!sig;
        if requires-signature($!home, %!wp) {
            return "it names issuer {%!wp<issuer><id>}, trusted here only for signed work, and comes unsigned. "
                ~ "Nothing was run.";
        }
        Str;
    }

    #| The signature that came with it holds, and names who issued it; or
    #| it is refused.
    method !hold-it-to-the-signature-it-came-with(--> Str) {
        my %s = signed-by($!home, digest-string(canonicalize-json($!raw.encode)), %!sig, %!wp);
        return "its signature was checked and is refused: {%s<why>}. Nothing was run." if %s<refuse>;
        %!issuer = %s<issuer> // %();
        $!key-id = %s<keyId> // '';
        $!unsigned = %s<why> // '';
        Str;
    }

    #| The run's own directory: the package's id, or a new one for a continuation.
    method !make-its-directory(--> Str) {
        private-umask();
        $!rd = try {
            private-dir(home-dir-of($!home));
            private-dir(runs-root($!home));
            with weak-filesystem(runs-root($!home).Str) {
                die "{runs-root($!home)} is on $_, and runs need a local filesystem; "
                    ~ "set DO_321_HOME to a local directory" if $_ ne '';
            }
            my $r = run-dir(%!prev ?? new-ulid() !! $!id, $!home);
            if $r.dir.e {
                die "run $!id already exists: a package starts once, "
                    ~ "and a continuation names its receipt with --continue";
            }
            private-dir($r.dir);
            private-dir($r.inbox);
            $r;
        };
        return Str unless $!;
        my $says-what-to-do = $!.message.contains('DO_321_HOME') || $!.message.contains('not safe to use')
            || $!.message.contains('already exists');
        ($says-what-to-do ?? '' !! 'cannot make the run directory: ') ~ $!.message;
    }

    #| The package as it came, what it is told beside it, the receipts it goes on from, and run.json.
    method !write-what-it-is(--> Str) {
        # the package exactly as received
        write-atomic($!rd.package-file, $!raw.ends-with("\n") ?? $!raw !! $!raw ~ "\n", :durable);
        # an issued package joins this place's operations only through a link a
        # person made: then it is told its step's dossier beside the package,
        # never in it, and the package stays as issued
        %!told = $!ws ne ''
            ?? join-linked(%!wp, $!ws, :home($!home), :issuer(%!issuer), :unsigned($!unsigned // ''))
            !! %();
        if %!told<step> && %!told<lines> {
            write-atomic(dossier-file($!rd), encode-json-pretty(%( schema => 'dossier.v1', |%!told )) ~ "\n", :durable);
        }
        write-atomic(continued-file($!rd), $!prev-bytes.decode, :durable) if %!prev;
        write-atomic(follows-file($!rd), $!after-bytes.decode, :durable) with $!after-bytes;
        my %run = self!what-the-run-is;
        write-atomic($!rd.run-file, encode-json-pretty(%run) ~ "\n", :durable);
        Str;
    }

    #| run.json: what the host reads, with who issued the package and what
    #| it was told beside it.
    method !what-the-run-is(--> Hash) {
        my %run =
            schema     => SCHEMA-RUN,
            runId      => $!rd.id,
            attempt    => 1,
            continues  => (%!prev
                              ?? %( runId => (%!prev<runId> // '').Str, receiptDigest => digest-bytes($!prev-bytes) )
                              !! Nil),
            follows    => ($!after-bytes.defined
                              ?? %( runId => ((try parse-json($!after-bytes.decode))<runId> // '').Str,
                                    receiptDigest => digest-bytes($!after-bytes) )
                              !! Nil),
            agent      => agent-words(%!wp<agent><id>.Str),
            request    => %!wp<objective>.Str,
            workspace  => $!ws,
            grants     => [ |@((%!wp<capabilities> // {})<granted> // []) ],
            harness    => { requested => $!adapter },
            isolation  => Nil,
            issuer     => %!wp<issuer>,
            refs       => [ |@((%!wp<correlation> // {})<refs> // []) ],
            |(%!sig ?? (signedBy => (%!issuer ?? %( name => %!issuer<name>, keyId => $!key-id ) !! Nil)) !! ()),
            |(%!told<step> ?? (step => %!told<step>, told => %(
                step          => %!told<step>,
                operation     => %!told<operation>,
                dossierDigest => %!told<dossierDigest> // ''
            )) !! ()),
            |(%!told<why> ?? (notTold => %!told<why>) !! ()),
            launchedBy => { uid => my-uid(), via => $!via },
            launchedAt => now-iso();
        %run;
    }

    #| The host, in a session of its own, so the run outlives this terminal.
    method !start-its-host(--> Str) {
        my $spawned = spawn-host($!rd);
        with $spawned {
            unstage-dossier(%!wp, :home($!home)) if %!told<step>;
            return "the host did not start: $spawned";
        }
        Str;
    }
}

#| Host a package something else issued: `321 start --package FILE`.  The
#| package arrives whole, grants and all, so nothing is built here and no
#| trust is read for it: the runtime re-checks every grant as it does for
#| any package, and a package it will not run ends the run with the
#| reason on the receipt.  The run id is the packageId, so the issuer
#| knows it before the host answers.  A continuation runs the same
#| package again from its receipt, so that run needs an id of its own,
#| and the issuer reads it from the answer.  Returns (RunDir, error).
sub launch-package(IO::Path $file, Str :$workspace = '', Str :$continue = '', Str :$follows = '',
                   IO::Path :$home = home-dir(), Str :$via = '321 start --package', Str :$harness = '',
                   Str :$signature = '' --> List) is export {
    PackageBeingHosted.new(:$file, :$workspace, :$continue, :$follows, :$home, :$via, :$harness, :$signature).host;
}

#| What a linked issued package is told beside it, kept with its run.
sub dossier-file($rd --> IO::Path) is export { $rd.dir.add('dossier.json') }

#| Where a hosted continuation keeps the receipt it goes on from.
#| The package a follow-up takes its grants from: the followed run's, or
#| when that run was denied before it did anything, the nearest run back
#| along the chain that was not, so one refusal does not shape every run
#| after it.  Empty when no run of the chain can say.
sub followed-package(RunDir $r, IO::Path $home --> Hash) {
    my $at = $r;
    for ^32 {
        my %rc = $at.receipt;
        my %pk = (read-json-file($at.package-file) // {}).Hash;
        return %pk if (%rc<status> // '') ne STATUS-DENIED && %pk<capabilities> ~~ Associative;
        my $prev = ((($at.run<follows> // {}) ~~ Associative ?? $at.run<follows> !! {})<runId> // '').Str;
        return {} if $prev eq '' || !valid-run-id($prev);
        $at = run-dir($prev, $home);
        return {} unless $at.dir.e;
    }
    {};
}

sub continued-file(RunDir $r --> IO::Path) { $r.dir.add('continued-receipt.json') }
sub follows-file(RunDir $r --> IO::Path) { $r.dir.add('follows-receipt.json') }

#| How the crew list names an agent a package refers to by id: its
#| local package's own words when it is installed here, the id's last
#| word otherwise.  Nothing here decides whether it runs.
sub agent-words(Str $id --> Hash) {
    my $name = $id.split('/').tail;
    my %w =
        id          => $id,
        name        => $name,
        displayName => $name,
        byline      => '',
        version     => '',
        color       => '';
    try {
        my $cfg = load-trust(default-trust-path());
        my $g = Do321::CLI::Env::Global.new;
        my ($agent, $err) = load-agent-named($cfg, $g, $id);
        ($agent, $err) = load-agent-named($cfg, $g, $name) without $agent;
        with $agent {
            my %m = .manifest;
            %w<displayName> = %m<displayName> // $name;
            %w<byline> = byline-of(%m);
            %w<version> = %m<version> // '';
            # the agent's own accent, as 123 gives each agent one
            %w<color> = ((%m<identity> // {})<color> // '').Str;
        }
    }
    %w;
}

sub home-dir-of(IO::Path $home --> IO::Path) { $home }

#| The runs this one waits behind, oldest first, from evidence alone:
#| a run at work in the same workspace, a run at work for the same
#| agent when the agent's places are all taken, and any run waiting for
#| the same thing that was launched before this one.  Empty: its turn.
sub ahead-of(RunDir $r, IO::Path $home = home-dir() --> List) is export {
    my %me = $r.run;
    my %q = (%me<queue> // {}).Hash;
    my @mine = @(%q<leases> // []).map(*.Str);
    return () unless %q<workspace> || (%q<limit> // 0) > 0 || @mine;
    my $ws = (%me<workspace> // '').Str;
    my $agent = (%me<agent><id> // %me<agent><name> // '').Str;
    my (@ws, @agent, @leased);
    for all-runs($home) -> $o {
        next if $o.id eq $r.id || !$o.hosted;
        my $phase = liveness($o)<phase>;
        next unless $phase eq 'starting' | 'running' | 'held' | 'stopping' | 'blocked' | 'queued';
        # a run still waiting counts only when it was launched first
        next if $phase eq 'queued' && $o.id gt $r.id;
        my %o = $o.run;
        @ws.push($o) if %q<workspace> && $ws ne '' && (%o<workspace> // '') eq $ws;
        @agent.push($o) if (%o<agent><id> // %o<agent><name> // '') eq $agent;
        @leased.push($o) if @mine && @(%o<queue><leases> // []).first({ $_ eq any(@mine) });
    }
    my @behind = (|@ws, |@leased);
    @behind.append(@agent) if (%q<limit> // 0) > 0 && @agent >= %q<limit>;
    @behind.unique(:as(*.id)).sort(*.id).List;
}

#| Why a run waits, in words, from the runs it is behind.
sub queue-reason(RunDir $r, @behind --> Str) is export {
    my %me = $r.run;
    my $ws = (%me<workspace> // '').Str;
    my @in-ws = @behind.grep({ $ws ne '' && (.run<workspace> // '') eq $ws });
    my @mine = @(%me<queue><leases> // []).map(*.Str);
    my @held = @behind.map({ |@(.run<queue><leases> // []) }).grep({ $_ eq any(@mine) }).unique;
    my $names = @behind.map({ "{.run<agent><displayName> // .run<agent><name> // 'a run'} {.short}" }).join(', ');
    return "$names {@behind == 1 ?? 'holds' !! 'hold'} {@held.join(', ')}, which it needs" if @held && !@in-ws;
    my $are = @behind == 1 ?? 'is' !! 'are';
    return "$names $are ahead of it in $ws" if @in-ws;
    "{%me<agent><displayName> // 'the agent'} works on {(%me<queue> // {})<limit>} at once here, "
        ~ "and $names $are ahead";
}

#| Whether an agent can change files: one that can, holds its workspace.
sub writes-with(@grants --> Bool) { so @grants.first({ $_ eq 'repo.write' | 'files.write' | 'shell.run' }) }

#| Whether an agent can touch files at all; one that cannot gets no
#| workspace, as at the terminal.
sub needs-workspace(%m --> Bool) {
    for |@(%m<capabilities><required> // []), |@(%m<capabilities><optional> // []) -> $c {
        return True if $c (elem) <repo.read repo.write files.read files.write shell.run>;
    }
    False;
}

#| An agent's byline: its own, or the first clause of its role.
sub byline-of(%m --> Str) is export {
    my $b = (%m<identity><byline> // '').trim;
    return $b if $b ne '';
    my $role = (%m<identity><role> // '').trim;
    my $first = $role.split(/<[.;,]>/)[0] // '';
    $first.chars > 40 ?? $first.substr(0, 39) ~ '…' !! $first;
}

#| Start the host in a session of its own, with no terminal, so closing
#| the terminal, losing the connection or a crash of the screen kills
#| nothing.  Returns an error, or Str.
sub spawn-host(RunDir $r --> Str) {
    my $setsid = </usr/bin/setsid /bin/setsid>.first(*.IO.x) // return 'setsid is not installed';
    my $log = $r.log-file;
    $log.spurt('') unless $log.e;
    $log.chmod(0o600);
    my $p = Proc::Async.new('sh', '-c', 'exec "$1" -f "$@" </dev/null >>"$0" 2>&1',
        $log.Str, $setsid, |mission-argv(), 'host', $r.dir.Str);
    my $res = try await $p.start;
    return "could not run setsid: {$!.message}" if $!;
    return "setsid exited {$res.exitcode}" if $res.exitcode != 0;
    Str;
}

# ---------------------------------------------------------------- the host

#| The host of one run: the process that starts the runtime as its own
#| child, hands it what is said to the run, keeps the run's log and
#| status while it goes, and stops whatever it left behind.
my class HostOfARun {
    has RunDir $.r;
    has %!run;                  #= what the run was started with
    has %!host;                 #= who hosts it, as written in the run's directory
    has $!reaper;
    has $!log;
    has $!state;
    has $!mu;
    has $!cap;
    has $!capped = 0;
    has @!early;                #= what was said while it waited its turn
    has $!stop-first = False;
    has $!proc;
    has $!receipt-seen = False;
    has $!done;
    has $!child;
    has $!package-id;
    has $!seq = 0;
    has %!seen;
    has $!stop-at;
    has $!escalated = False;
    has $!ended = False;
    has $!send-mu = Lock.new;

    method host(--> Int) {
        with self!cannot-host-it -> $code { return $code }
        self!say-who-hosts-it;
        self!wait-its-turn;
        self!start-the-runtime(self!the-runtime-command);
        # what was said while it waited its turn, in the order it was said
        self.deliver($_) for @!early;
        self!hear-a-signal-as-a-stop;
        my $inbox-loop = self!watch-the-inbox;
        my $beat = self!keep-the-heartbeat;
        self!say-how-it-ended(self!wait-for-the-runtime($inbox-loop, $beat));
        0;
    }

    #| Why this directory cannot be hosted, as the exit code; nothing where it can.
    method !cannot-host-it(--> Int) {
        with unsafe-dir($!r.dir.Str) {
            note "321 host: {$!r.dir} is not safe to use: $_" ~ remedy($!r.dir, $_);
            return 70;
        }
        return 64 unless valid-run-id($!r.id) && $!r.run-file.e && $!r.package-file.e;
        # one host per run: the live marker is taken exclusively
        unless create-exclusive($!r.live-file.Str, '') {
            note "321 host: run {$!r.id} already has a host";
            return 70;
        }
        Int;
    }

    #| Say who hosts the run: this process, by identity, in the run's own
    #| directory, and as the first line of its log.
    method !say-who-hosts-it() {
        private-umask();
        $!reaper = become-subreaper();
        %!run = $!r.run;
        my %self = proc-stat(my-pid()) // {};
        %!host =
            schema     => SCHEMA-HOST,
            runId      => $!r.id,
            pid        => my-pid(),
            startTicks => %self<start> // 0,
            bootId     => boot-id(),
            pgid       => %self<pgid> // 0,
            sid        => %self<sid> // 0,
            subreaper  => $!reaper,
            version    => HOST-VERSION,
            startedAt  => now-iso();
        write-atomic($!r.host-file, encode-json-pretty(%!host) ~ "\n", :durable);
        $!log = EventLog.new(:path($!r.events-file));
        $!state = RunState.new;
        $!mu = Lock.new;
        # Past the cap the agent's own words are dropped, once said; every
        # other event (tools, controls, the end) is still recorded.
        $!cap = (%*ENV<DO_321_MC_LOG_CAP> // LOG-CAP).Int;
        $!capped = 0;
        self.record('host', 'host_started', %(
            pid       => my-pid(),
            request   => %!run<request> // '',
            agent     => %!run<agent><id> // '',
            subreaper => $!reaper,
            continues => (%!run<continues> ~~ Associative ?? %!run<continues><runId> // '' !! ''),
            follows   => (%!run<follows> ~~ Associative ?? %!run<follows><runId> // '' !! '')
        ));
    }

    #| One line of the run's log, folded into what is known of the run.
    method record(Str $src, Str $kind, %payload, Str :$at = now-iso()) {
        $!mu.protect({
            if $kind eq 'progress' && (%payload<text> // '') ne '' && $!r.events-file.s > $!cap {
                fold-event($!state, $!log.append('host', 'log_truncated',
                    %( bytes => $!cap, dropping => 'progress text' ))) unless $!capped++;
            }
            else { fold-event($!state, $!log.append($src, $kind, %payload, :$at)) }
        });
    }

    #| Where the run stands, written for whoever looks, with what its processes use.
    method write-status() {
        my %d = $!mu.protect({ status-doc($!state, $!r.id) });
        my @below = descendants(my-pid());
        my ($ticks, $rss) = usage-of(@below);
        %d<usage> = %(
            cpuSeconds => ($ticks / 100).round(0.1),
            rssBytes   => $rss,
            processes  => +@below,
            basis      => '/proc, every process below the host'
        );
        try write-atomic($!r.status-file, encode-json-pretty(%d) ~ "\n");
    }

    #| Its turn: a run that must wait does so here, before anything runs.
    #| The marker is made before the first look, so two runs launched at
    #| once each see the other waiting and the older goes first.  While it
    #| waits, a stop ends it having done nothing, a resume lets it go now,
    #| and anything else said to it is kept, in order, for when it starts.
    method !wait-its-turn() {
        my $queue = %!run<queue> // {};
        return unless $queue<workspace> || ($queue<limit> // 0) > 0 || $queue<leases>;
        try $!r.queued-file.spurt('');
        my %pkg = (read-json-file($!r.package-file) // {}).Hash;
        my $expires = (%pkg<expiresAt> // '') ne '' ?? (try DateTime.new(%pkg<expiresAt>.Str).Instant) !! Nil;
        my $said = '';
        my $why = 'its turn';
        loop {
            my @behind = ahead-of($!r, $!r.dir.parent.parent);
            last unless @behind;
            $said = self!say-what-it-waits-behind(@behind, $said);
            self.write-status();
            my $go = self!take-what-was-said-while-it-waits;
            # a package that expires while it waits is put to the runtime, which says so on the receipt
            $go = 'its package expired while it waited' if $expires.defined && now > $expires;
            if $go.defined { $why = $go; last }
            sleep 0.5;
        }
        self.record('host', 'dequeued', %( :$why )) if $said ne '';
        try $!r.queued-file.unlink;
    }

    #| Say what it waits behind, when that has changed; what was said, for next time.
    method !say-what-it-waits-behind(@behind, Str $said --> Str) {
        my $key = @behind.map(*.id).join(',');
        return $said if $key eq $said;
        self.record('host', 'queued', %( behind => @behind.map(*.id).Array, why => queue-reason($!r, @behind) ));
        $key;
    }

    #| What was said to it while it waits, in order.  A stop or a resume
    #| lets it go, and the last of them says why; nothing where it waits on.
    method !take-what-was-said-while-it-waits(--> Str) {
        my $go = Str;
        for take-inbox($!r) -> %t {
            with %t<refused> { self!refuse-what-was-not-read(%t); next }
            my %d = %t<directive>;
            $go = self!hear-while-it-waits(%d) // $go;
        }
        $go;
    }

    #| One thing said while it waits: a stop ends it having done nothing, a
    #| resume lets it go now, and anything else is kept for when it starts.
    method !hear-while-it-waits(%d --> Str) {
        given %d<kind> {
            when 'stop' {
                $!stop-first = True;
                @!early.push(%d);
                return 'stopped while it waited';
            }
            when 'resume' {
                self.record('host', 'directive_delivered', %(
                    directiveId => %d<directiveId>,
                    kind        => 'resume',
                    text        => '',
                    seq         => 0
                ));
                self.record('host', 'directive_applied', %( directiveId => %d<directiveId> ));
                return 'asked to go now';
            }
            default {
                @!early.push(%d);
                return Str;
            }
        }
    }

    #| A request in the inbox that could not be read is refused, saying why.
    method !refuse-what-was-not-read(%t) {
        self.record('host', 'directive_refused', %(
            directiveId => %t<directiveId>,
            reason      => "the request was not read: {%t<refused>}"
        ));
    }

    #| The runtime, as its own child, told to go when the host goes.
    method !the-runtime-command(--> List) {
        my $setpriv = </usr/bin/setpriv /bin/setpriv>.first(*.IO.x);
        my @pre = $setpriv ?? ($setpriv, '--pdeathsig', 'TERM', '--') !! ();
        # the receipt names the run as this directory does, so the two agree
        my @argv = |@pre, |runtime-argv(), 'run', '--package', $!r.package-file.Str,
                   '--receipt', $!r.receipt-file.Str, '--history-dir', $!r.dir.Str, '--run-id', $!r.id;
        my $asked = (%!run<harness> // {})<requested> // '';
        @argv.append('--adapter', $asked) if $asked ne '';
        @argv.append('--dossier', dossier-file($!r).Str) if dossier-file($!r).e;
        # a hosted package: the caller's workspace where it is not the
        # package's own, and the receipt a continuation goes on from
        my %wp = (read-json-file($!r.package-file) // {}).Hash;
        my $ws = (%!run<workspace> // '').Str;
        @argv.append('--workspace', $ws) if $ws ne '' && $ws ne ((%wp<workspace> // {})<path> // '').Str;
        @argv.append('--continue', continued-file($!r).Str) if continued-file($!r).e;
        @argv.append('--follows', follows-file($!r).Str) if follows-file($!r).e;
        @argv.append('--stop-first') if $!stop-first;
        @argv.List;
    }

    #| One line the runtime said: an event, the receipt, or an error of the protocol.
    method !hear-the-runtime(Str $line) {
        my $f = try parse-json($line);
        return unless $f ~~ Associative;
        given $f<schema> // '' {
            when SCHEMA-RUN-EVENT {
                self.record('run', $f<kind> // '', ($f<payload> // {}).Hash, :at($f<at> // now-iso()));
            }
            when SCHEMA-RUN-RECEIPT {
                $!receipt-seen = True;
                self.record('host', 'receipt', %(
                    status  => $f<status> // '',
                    summary => $f<summary> // '',
                    file    => $!r.receipt-file.Str
                ));
            }
            when SCHEMA-PROTOCOL-ERROR {
                self.record('host', 'protocol_error', %( code => $f<code> // '', message => $f<message> // '' ));
            }
        }
    }

    #| Start the runtime as this host's own child, and note which process it is.
    method !start-the-runtime(@argv) {
        $!proc = Proc::Async.new(:w, |@argv);
        $!receipt-seen = False;
        $!proc.stdout.lines.tap(-> $line { self!hear-the-runtime($line) });
        $!proc.stderr.tap(-> $s { $*ERR.print($s) });
        $!done = $!proc.start;
        $!child = try await $!proc.ready;
        with $!child {
            %!host<runtimePid> = $!child;
            %!host<runtimeStartTicks> = (proc-stat($!child) // {})<start> // 0;
            write-atomic($!r.host-file, encode-json-pretty(%!host) ~ "\n", :durable);
        }
        my $pkg = (try parse-json($!r.package-file.slurp)) // {};
        $!package-id = $pkg<packageId> // $!r.id;
    }

    #| Hand one directive to the runtime, once, in order; or say why it was not.
    method deliver(%d) {
        $!send-mu.protect({
            my $id = %d<directiveId>;
            if %!seen{$id}++ { self.record('host', 'directive_duplicate', %( directiveId => $id )); return }
            if $!ended {
                self.record('host', 'directive_refused', %( directiveId => $id, reason => 'the run has ended' ));
                return;
            }
            my %w = self!as-a-work-directive(%d, $id);
            my $ok = try { await $!proc.say(to-wire('WorkDirective', %w)); True };
            if $ok {
                self.record('host', 'directive_delivered', %(
                    directiveId => $id,
                    kind        => %d<kind>,
                    text        => %d<text> // '',
                    seq         => $!seq
                ));
                $!stop-at //= now if %d<kind> eq 'stop';
            }
            else {
                $!seq--;
                self.record('host', 'directive_refused',
                    %( directiveId => $id, reason => 'the runtime is no longer listening' ));
            }
        });
    }

    #| The directive as the runtime reads it: numbered in the order it is
    #| handed on, and sealed with its digest.  Called under the send lock.
    method !as-a-work-directive(%d, $id --> Hash) {
        my $kind = %d<kind> eq 'hold' ?? DIRECTIVE-PAUSE !! %d<kind>;
        my %w = doc('WorkDirective',
            schema      => SCHEMA-WORK-DIRECTIVE,
            directiveId => $id,
            packageId   => $!package-id,
            seq         => ++$!seq,
            issuer      => { kind => 'local', id => "{%*ENV<USER> // ''}/{%d<from><client> // 'client'}" },
            issuedAt    => %d<sentAt> // now-stamp(),
            kind        => $kind,
            payload     => { text => %d<text> // '', reason => %d<reason> // '' }
        );
        %w<digest> = directive-digest(%w);
        %w;
    }

    #| A signal to the host is a stop, from the one who sent it
    method !hear-a-signal-as-a-stop() {
        signal(SIGHUP).tap({ });
        signal(SIGTERM, SIGINT).tap(-> $s {
            self.deliver(%(
                directiveId => new-ulid(),
                kind        => 'stop',
                reason      => "signal {$s.Str} to the host",
                from        => { client => 'signal' }
            ));
        });
    }

    #| A stop that the runtime has not honoured in time: signal it, and then harder.
    method !press-a-stop-not-honoured() {
        return unless $!stop-at.defined && !$!escalated && !$!ended && now - $!stop-at > STOP-GRACE;
        $!escalated = True;
        with $!child {
            self.record('host', 'escalated', %(
                signal => 'TERM',
                pid    => $_,
                after  => STOP-GRACE
            ));
            send-signal($_, SIGTERM);
            my $c = $_;
            start { sleep KILL-GRACE * 3; send-signal($c, SIGKILL) unless $!ended }
        }
    }

    #| Take what is said to the run while it goes, until it ends.
    method !watch-the-inbox(--> Promise) {
        start {
            # inotify wakes the loop when a request lands; without it, a poll
            my $watch = Watch.new;
            $watch.add($!r.inbox.Str);
            until $!ended {
                self!hand-on($_) for take-inbox($!r);
                self!press-a-stop-not-honoured;
                $watch.wait(200);
            }
            $watch.close;
        }
    }

    #| One request from the inbox, handed to the runtime; or refused, where
    #| it could not be read.
    method !hand-on(%t) {
        return self!refuse-what-was-not-read(%t) with %t<refused>;
        self.deliver(%t<directive>);
    }

    #| The heartbeat also notes every process below the host, so that if
    #| the host itself is killed, what it was running can still be found
    #| and stopped by identity (pid and start time), not by guesswork.
    method !keep-the-heartbeat(--> Promise) {
        start {
            until $!ended {
                self.write-status();
                snapshot-tree($!r);
                for ^10 { last if $!ended; sleep 0.2 }
            }
        }
    }

    #| Wait for the runtime to end, then for the two threads beside it; its exit code.
    method !wait-for-the-runtime(Promise $inbox-loop, Promise $beat --> Int) {
        my $res = try await $!done;
        my $exit = $res.defined ?? $res.exitcode !! -1;
        $!send-mu.protect({ $!ended = True });
        try $!proc.close-stdin;
        # The heartbeat and the inbox stop before the sweep: from here on one
        # thread works, so nothing below races the end of the run.
        try await $inbox-loop;
        try await $beat;
        $exit;
    }

    #| Whatever the agent left running below the host is stopped now, and
    #| each process is named: the model's word that it was killed is not
    #| evidence, the kernel's is.
    method !say-how-it-ended(Int $exit) {
        my @swept = sweep(my-pid());
        self.record('host', 'swept', %( processes => @swept ));
        if !$!r.receipt-file.e {
            self.record('host', 'runtime_exited', %( exitCode => $exit, receipt => False ));
            record-ended($!r, %(
                summary    => "the runtime exited $exit without writing a receipt",
                exitCode   => $exit,
                lastSeq    => $!log.seq,
                observedBy => 'host'
            ));
        }
        elsif !$!receipt-seen {
            my %rc = $!r.receipt;
            self.record('host', 'receipt', %(
                status  => %rc<status> // '',
                summary => %rc<summary> // '',
                file    => $!r.receipt-file.Str
            ));
        }
        self.record('host', 'host_ended', %( runtimeExit => $exit ));
        self.write-status();
        # Anything still in the inbox now cannot be delivered: say so.
        for take-inbox($!r) -> %t {
            self.record('host', 'directive_refused', %(
                directiveId => %t<directiveId> // %t<directive><directiveId>,
                reason      => 'the run has ended'
            ));
        }
        $!log.close;
        try $!r.live-file.unlink;
    }
}

#| `321 host DIR`: be the host of one run.  Returns the exit code.
sub host-main(Str $dir --> Int) is export {
    HostOfARun.new(r => RunDir.new(:dir($dir.IO.absolute.IO))).host;
}

#| Note the processes below this host, by identity, for a force stop
#| that has to work without the host.
sub snapshot-tree(RunDir $r) is export {
    my @t = descendants(my-pid()).map(-> $pid {
        my %s = proc-stat($pid) // Nil;
        %s ?? %(
            pid     => $pid,
            start   => %s<start>,
            sid     => %s<sid>,
            pgid    => %s<pgid>,
            command => proc-cmdline($pid).substr(0, 120)
        ) !! Empty
    });
    # A process noted before and still alive is still this run's, though it
    # is no longer found below the host: it was handed to another parent
    # (a task that escaped), or its entry could not be read just now.
    # Dropping it would leave a force stop nothing to stop it by.
    my %now = @t.map({ .<pid> => True });
    my $before = (read-json-file($r.dir.add('tree.json')) // {})<processes>;
    for @($before // []).grep(Associative) -> %p {
        next if %now{%p<pid>} || !same-process((%p<pid> // 0).Int, (%p<start> // 0).Int, '');
        @t.push(%p);
    }
    my %tree =
        at        => now-iso(),
        bootId    => boot-id(),
        processes => @t;
    try write-atomic($r.dir.add('tree.json'), encode-json(%tree) ~ "\n");
}

#| Stop every process below $root: SIGTERM, a grace period, then SIGKILL
#| for what remains.  Returns what was found and what it took.
sub sweep(Int $root, Int :$grace = KILL-GRACE --> List) is export {
    my %found;
    for descendants($root) -> $pid {
        my %s = proc-stat($pid) // next;
        %found{$pid} = %(
            pid     => $pid,
            start   => %s<start>,
            command => proc-cmdline($pid).substr(0, 200),
            signal  => 'TERM'
        );
        send-signal($pid, SIGTERM);
    }
    my $deadline = now + $grace;
    while %found && now < $deadline {
        last unless %found.values.grep({ same-process(.<pid>, .<start>, '') });
        sleep 0.1;
    }
    for %found.values -> %p {
        if same-process(%p<pid>, %p<start>, '') { send-signal(%p<pid>, SIGKILL); %p<signal> = 'KILL' }
    }
    # whatever a TERM let fork in the meantime
    for descendants($root) -> $pid {
        my %s = proc-stat($pid) // next;
        send-signal($pid, SIGKILL);
        %found{$pid} //= %(
            pid     => $pid,
            start   => %s<start>,
            command => proc-cmdline($pid).substr(0, 200),
            signal  => 'KILL'
        );
    }
    %found.values.sort(*<pid>).map({ %(
        pid     => .<pid>,
        command => .<command>,
        signal  => .<signal>
    ) }).List;
}

# ---------------------------------------------------------------- restart

#| Why a run cannot be started again, or Str when it can: only a run that
#| has ended (or is lost) has a request to run again.
sub restart-refusal(RunDir $r --> Str) is export {
    my %l = liveness($r);
    return Str if %l<phase> eq 'ended' | 'lost';
    "it is still {%l<phase>}; stop it first";
}

#| The question a person answers before a run's request is run again: what
#| the old run did, and that the new one starts from nothing.
sub restart-question(RunDir $r, Str :$harness = '', :@grant, :@skill --> Str) is export {
    my %run = $r.run;
    my %rc = $r.receipt;
    my $files = @(%rc<evidence><filesChanged> // []).elems;
    my $tools = $r.events-file.e
        ?? fold($r.events-file.lines.map({ try parse-json($_) }).grep(Associative)).tools
        !! 0;
    my $who = "{%run<agent><displayName> // %run<agent><name> // 'the agent'} {$r.short}";
    my $more = (|@grant.map({ "granted $_" }), |@skill.map({ "given the skill $_" })).join(', ');
    my $where = $harness ne '' ?? ' on ' ~ harness-name($harness) !! '';
    my $also = $more ne '' ?? ", $more" !! '';
    "Run {$who}'s request again{$where}{$also}? It changed {$files} file{$files == 1 ?? '' !! 's'} "
        ~ "and ran {$tools} tool{$tools == 1 ?? '' !! 's'}; "
        ~ "the new run has its own budget, and no approval carries over.";
}

#| A new run of an ended run's request: its own id, its own package, its
#| own budget.  The old run and its receipt are untouched; the new one
#| names the old one and the digest of the receipt it read.
sub restart-run(RunDir $r, Str :$via = 'mission-control', Str :$harness = '', :@grant, :@skill --> List) is export {
    with restart-refusal($r) { return (RunDir, $_) }
    my %run = $r.run;
    my %continues =
        runId         => $r.id,
        receiptDigest => ($r.receipt-file.e ?? digest-bytes($r.receipt-file.slurp(:bin)) !! Nil);
    # A run that had a worktree gets a fresh one of the same workspace:
    # it never inherits the other run's half-finished files.
    my %iso = (%run<isolation> // {}).Hash;
    my $ws = %iso ?? (%iso<of> // '') !! (%run<workspace> // '');
    my $h = $harness ne '' ?? $harness !! ((%run<harness> // {})<requested> // '');
    launch-run(%run<agent><name> // '', %run<request> // '',
        :workspace($ws), :$via, :%continues, :harness($h), :isolate(so %iso),
        with => @(%run<with> // []).map(*.Str).List,
        # what a person adds here is theirs to grant, checked as any grant is
        grant => (|@(%run<asked> // []).map(*.Str), |@grant).unique.List,
        skill => (|@(%run<skills> // []).map(*.Str), |@skill).unique.List,
        # a run on a step restarts on it, told its dossier as it is now
        step => ~(%run<step> // ''), recall => @(%run<recall> // []).map(*.Str).List,
        lease => @((%run<queue> // {})<leases> // []).map(*.Str).List, schema => ~(%run<outputSchema> // ''));
}

# ---------------------------------------------------------------- stopping

#| Ask a run to stop through its inbox.  Returns (directive id, error).
sub request-stop(RunDir $r, Str :$reason = 'stopped from Mission Control',
                 Str :$client = 'mission-control' --> List) is export {
    my %l = liveness($r);
    return (Str, "it has already ended: {%l<outcome>}") if %l<phase> eq 'ended';
    return (Str, "it is lost: {%l<why>}") if %l<phase> eq 'lost';
    my $id = try send-directive($r, 'stop', :$reason, :$client);
    return (Str, $!.message) if $!;
    ($id, Str);
}

#| Stop a run without its host's help: verify the host is the process
#| host.json names, then stop it and everything below it.  When the host
#| is already gone, stop only processes still in its session, each
#| checked against the kernel.  Never a pid whose start time differs,
#| never anything outside the run.  Records ended.json with the basis.
sub force-stop(RunDir $r --> Hash) is export {
    my %l = liveness($r);
    # Ended and swept by its host: nothing to do.  Ended but unswept (the
    # host died before it could look for leftovers) still gets the sweep.
    if %l<phase> eq 'ended' && !%l<unswept> {
        return %( done => False, why => "it has already ended: {%l<outcome>}" );
    }
    my %h = $r.host;
    my @signalled;
    if %h && same-process(%h<pid>.Int, %h<startTicks>.Int, %h<bootId> // '') { @signalled = stop-its-host(%h) }
    elsif %h && (%h<bootId> // '') eq boot-id() { @signalled = stop-what-the-gone-host-left($r, %h) }
    sleep 0.3;
    my $recorded = $r.receipt-file.e ?? False !! record-ended($r, %(
        summary       => @signalled
                             ?? "stopped by force; the run left no receipt"
                             !! "the host was gone and left no receipt; nothing of it was still running",
        hostPid       => %h<pid> // Nil,
        lastHeartbeat => ($r.status<heartbeatAt> // ''),
        signalled     => @signalled,
        observedBy    => 'force-stop'
    ));
    try $r.live-file.unlink;
    %(
        done      => True,
        signalled => @signalled,
        recorded  => $recorded,
        receipt   => $r.receipt-file.e
    );
}

#| Its host is still the process host.json names: take everything below
#| it, then ask it to end, and end it if it has not within the grace.
sub stop-its-host(%h --> Array) {
    my $hp = %h<pid>.Int;
    my @signalled = sweep($hp);
    send-signal($hp, SIGTERM);
    my $deadline = now + KILL-GRACE;
    sleep 0.1 while now < $deadline && same-process($hp, %h<startTicks>.Int, '');
    my $sig = 'TERM';
    if same-process($hp, %h<startTicks>.Int, '') { send-signal($hp, SIGKILL); $sig = 'KILL' }
    @signalled.push(%(
        pid     => $hp,
        command => 'the run host',
        signal  => $sig
    ));
    @signalled;
}

#| The host is gone.  What it ran may still be alive: every process
#| its last snapshot named that is still that same process, and
#| every process in the host's session or in a session one of those
#| led (a background task that set up its own).
sub stop-what-the-gone-host-left(RunDir $r, %h --> Array) {
    my @signalled;
    for what-the-gone-host-left($r, %h) -> $pid {
        my $cmd = proc-cmdline($pid).substr(0, 200);
        next unless send-signal($pid, SIGKILL);
        @signalled.push(%(
            pid     => $pid,
            command => $cmd,
            signal  => 'KILL'
        ));
    }
    @signalled;
}

#| Its processes still alive, by pid, lowest first: never this one.
sub what-the-gone-host-left(RunDir $r, %h --> List) {
    my %tree = (read-json-file($r.dir.add('tree.json')) // {}).Hash;
    my %sids;
    %sids{%h<sid>.Int} = True if (%h<sid> // 0) > 1;
    my %kill;
    for @(%tree<processes> // []) -> %p {
        next unless same-process(%p<pid>.Int, %p<start>.Int, '');
        %kill{%p<pid>.Int} = True;
        %sids{%p<sid>.Int} = True if %p<sid>.Int == %p<pid>.Int;    # it leads its own session
    }
    for '/proc'.IO.dir.grep({ .basename ~~ /^ \d+ $/ }) -> $d {
        my %s = proc-stat($d.basename.Int) // next;
        %kill{%s<pid>} = True if %sids{%s<sid>} && %s<pid> != my-pid();
    }
    %kill.keys.map(*.Int).sort.eager.List;
}
