# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Host::RunBeingLaunched;

#| A run a person typed, being launched under a host of its own.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::AgentNamed;
use Do321::CLI::Package;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Harness::Names;
use Do321::Run::Resources;
use Do321::Run::WorkspaceCopy;
use Do321::Operations::Dossier;
use Do321::Run::Host::Spawn;
use Do321::Words;
use Do321::Run::Host::Words;

#| A run on its way to being launched: what was asked for it, and what
#| each stage worked out for the stages after it.  A stage gives the
#| reason the run cannot start, or nothing.
class RunBeingLaunched is export {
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
    has Bool $.beside-others;   #= other runs may write the same workspace while it runs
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
        return (RunDir, phrase('host.say-what-the-agent-should-do')) if $!request.trim eq '';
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
            return phrase('host.it-has-no-receipt-yet-so-steer-it', run => .short) unless .receipt-file.e;
            $!prev-bytes = try .receipt-file.slurp(:bin);
            return phrase('host.cannot-read-the-receipt-of-the-run', run => .short, why => $!.message) if $!;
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
        return self!give-it-a-copy-of-the-workspace if self!writes-beside-others;
        # Two runs that write never share a workspace: the second is refused,
        # or given a worktree of its own.
        if $!ws ne '' and $!isolate {
            return phrase('host.no-worktree-of-what-is-not-a-repository', workspace => $!ws) unless $!kind eq 'git';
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

    #| A run that will write, in a workspace git keeps, while others may
    #| write there too.
    method !writes-beside-others(--> Bool) {
        return False unless $!beside-others;
        return False if $!ws eq '' or $!kind ne 'git';
        writes-with(self!what-it-will-be-granted);
    }

    #| What its package will grant it: what its agent requires, and what
    #| this launch asked for besides.
    method !what-it-will-be-granted(--> List) {
        my @required = @(($!agent.manifest<capabilities> // {})<required> // []);
        (|@required, |@!grant, |@!want).unique.List;
    }

    #| Its own copy of the workspace as it stands now, to write in.  Where
    #| none can be made it works in the workspace itself and waits its
    #| turn there, as a run that writes always did.
    method !give-it-a-copy-of-the-workspace(--> Str) {
        my ($copy, $) = WorkspaceCopy.made-of($!ws, $!home);
        return Str without $copy;
        %!isolation = $copy.as-a-record;
        $!ws = $copy.path;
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
            return phrase('host.it-would-be-granted-what-may-not-be-handed-on',
                agent => $!agent-name, capabilities => @over.join(', '));
        }
        if $!max-usd.defined and ((%!wp<capabilities><limits><maxUsd> // Inf) > $!max-usd) {
            %!wp<capabilities><limits><maxUsd> = $!max-usd.Num;
        }
        my $own = (%!wp<capabilities><limits><timeout> // '').Str;
        return Str if $!timeout eq '';
        if $own eq '' or parse-duration($!timeout) < parse-duration($own) {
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
            return self!take-back-the-worktrees(phrase('host.of-the-resource-named',
                name => %r<name>, :$why)) with $why;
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
            if %was<capabilities> ~~ Associative and (%was<capabilities><granted>:exists);
        %!wp<placement> = %was<placement> if (%was<placement> // '') ne '';
        with self!what-local-policy-does-not-allow -> $why {
            unstage-dossier(%!wp, :home($!home));
            return $why;
        }
        my $ps = validate-work-package(%!wp);
        if $ps {
            unstage-dossier(%!wp, :home($!home)); return phrase('host.the-follow-up-package-is-not-valid',
                problems => $ps)
        }
        Str;
    }

    #| The first grant local policy (its capability ceiling) does not
    #| allow, said; nothing where it allows them all.
    method !what-local-policy-does-not-allow(--> Str) {
        my $allowed = $!cfg.policy<capabilityCeiling> // return Str;
        for @(%!wp<capabilities><granted> // []) -> $c {
            next if $c (elem) @$allowed;
            return phrase('host.local-policy-does-not-allow-what-it-ran-with',
                capability => $c, run => $!follows.short,
                trust-file => $!cfg.path);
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
                die phrase('host.runs-need-a-local-filesystem', runs-root => runs-root($!home), filesystem => $_)
                    if $_ ne '';
            }
            my $r = run-dir(%!wp<packageId>, $!home);
            private-dir($r.dir);
            private-dir($r.inbox);
            $r;
        };
        # a refusal that already says what to do needs no preface
        if $! {
            unstage-dossier(%!wp, :home($!home));
            my $says-what-to-do = $!.message.contains('DO_321_HOME')
                || $!.message.contains(phrase('run.dir.not-safe-to-use'));
            return ($says-what-to-do ?? '' !! phrase('host.cannot-make-the-run-directory')) ~ $!.message;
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
        with $spawned {
            unstage-dossier(%!wp, :home($!home)); return phrase('host.the-host-did-not-start', why => $spawned)
        }
        Str;
    }
}

#| The package a follow-up takes its grants from: the followed run's, or
#| when that run was denied before it did anything, the nearest run back
#| along the chain that was not, so one refusal does not shape every run
#| after it.  Empty when no run of the chain can say.
sub followed-package(RunDir $r, IO::Path $home --> Hash) {
    my $at = $r;
    for ^32 {
        my %rc = $at.receipt;
        my %pk = (read-json-file($at.package-file) // {}).Hash;
        return %pk if (%rc<status> // '') ne STATUS-DENIED and %pk<capabilities> ~~ Associative;
        my $prev = ((($at.run<follows> // {}) ~~ Associative ?? $at.run<follows> !! {})<runId> // '').Str;
        return {} if $prev eq '' or not valid-run-id($prev);
        $at = run-dir($prev, $home);
        return {} unless $at.dir.e;
    }
    {};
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
