# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Host::PackageBeingHosted;

#| A work package being hosted: checked, given a run directory, and
#| handed to a host of its own.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust;
use Do321::CLI::Env;
use Do321::CLI::AgentNamed;
use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Fold;
use Do321::Harness::Names;
use Do321::Operations::Dossier;
use Do321::Trust::Issuers;
use Do321::Run::Host::Spawn;
use Do321::Words;
use Do321::Run::Host::Words;

#| A package something else issued, on its way to being hosted: what
#| came with it, and what each stage worked out for the stages after
#| it.  A stage gives the reason it cannot be hosted, or nothing.
class PackageBeingHosted is export {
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
        return phrase('host.no-such-package-file', file => $!file) unless $!file.f;
        $!raw = try $!file.slurp;
        return phrase('host.it-could-not-be-read', file => $!file, why => $!.message) if $!;
        $!doc = try parse-json($!raw);
        return phrase('host.the-package-is-not-json', file => $!file) unless $!doc ~~ Associative;
        Str;
    }

    #| Who issued it, if an issuer trusted here signed it: that brings it into
    #| this place's Terrain, and grants nothing to run
    method !read-its-signature(--> Str) {
        return Str if $!signature eq '';
        return phrase('host.no-such-signature-file', file => $!signature) unless $!signature.IO.f;
        my $sd = try parse-json($!signature.IO.slurp);
        return phrase('host.it-is-not-a-signature', file => $!signature) unless $sd ~~ Associative;
        %!sig = %$sd;
        Str;
    }

    #| The package, with the caller's workspace filled in, judged whole; its id names the run.
    method !judge-the-package(--> Str) {
        %!wp = (try load('WorkPackage', $!doc)) // %();
        return phrase('host.it-is-not-a-work-package', file => $!file, why => $!.message) if $!;
        # the workspace: the caller's word, else the package's; caller-owned
        # either way, and never a worktree of 321's making.  An issuer leaves
        # the path out on purpose, since its digest is taken over the document
        # as issued, so the caller's word is filled in before the package is
        # judged, as the runtime does
        $!ws = $!workspace ne '' ?? $!workspace !! ((%!wp<workspace> // {})<path> // '').Str;
        return phrase('host.no-such-workspace-directory', directory => $!ws) if $!ws ne '' and not $!ws.IO.d;
        $!ws = $!ws.IO.absolute.Str if $!ws ne '';
        %!wp<workspace><path> = $!ws if $!ws ne '' and ((%!wp<workspace> // {})<path> // '') eq '';
        my $problems = validate-work-package(%!wp);
        return phrase('host.it-is-not-a-work-package', file => $!file, why => $problems.Str) if $problems;
        $!id = %!wp<packageId>.Str;
        return phrase('host.its-package-id-cannot-name-a-run', id => $!id) unless valid-run-id($!id);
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
        return phrase('host.no-such-receipt-file', file => $!continue) unless $!continue.IO.f;
        $!prev-bytes = try $!continue.IO.slurp(:bin);
        return phrase('host.it-could-not-be-read', file => $!continue, why => $!.message) if $!;
        my $p = try parse-json($!prev-bytes.decode);
        return phrase('host.it-is-not-a-run-receipt', file => $!continue)
            if $p !~~ Associative or ($p<schema> // '') ne SCHEMA-RUN-RECEIPT;
        if ($p<packageId> // '') ne $!id {
            return phrase('host.it-is-the-receipt-of-another-package',
                file => $!continue, its-package => $p<packageId> // '',
                this-package => $!id);
        }
        %!prev = %$p;
        Str;
    }

    #| A follow-up: a new package after an earlier run, often the next turn
    #| of one talk.  The receipt is kept with the run; the runtime checks it
    #| and, on the same harness, takes its session on.  Its budget is its own.
    method !read-the-receipt-it-follows(--> Str) {
        return phrase('host.give-continue-or-follows')
            if $!continue ne '' and $!follows ne '';
        return Str if $!follows eq '';
        return phrase('host.no-such-receipt-file', file => $!follows) unless $!follows.IO.f;
        $!after-bytes = try $!follows.IO.slurp(:bin);
        return phrase('host.it-could-not-be-read', file => $!follows, why => $!.message) if $!;
        my $p = try parse-json($!after-bytes.decode);
        return phrase('host.it-is-not-a-run-receipt', file => $!follows)
            if $p !~~ Associative or ($p<schema> // '') ne SCHEMA-RUN-RECEIPT;
        return phrase('host.it-is-the-receipt-of-this-same-package', file => $!follows)
            if ($p<packageId> // '') eq $!id;
        Str;
    }

    #| A package that comes signed is what its signature says, or nothing: one
    #| that does not hold is refused, never run as if it had come unsigned.  An
    #| issuer trusted with signatures required refuses one that comes without.
    method !hold-it-to-its-signature(--> Str) {
        return self!hold-it-to-the-signature-it-came-with if %!sig;
        if requires-signature($!home, %!wp) {
            return phrase('host.its-issuer-is-trusted-only-for-signed-work', issuer => %!wp<issuer><id>);
        }
        Str;
    }

    #| The signature that came with it holds, and names who issued it; or
    #| it is refused.
    method !hold-it-to-the-signature-it-came-with(--> Str) {
        my %s = signed-by($!home, digest-string(canonicalize-json($!raw.encode)), %!sig, %!wp);
        return phrase('host.its-signature-is-refused', why => %s<why>) if %s<refuse>;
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
                die phrase('host.runs-need-a-local-filesystem', runs-root => runs-root($!home), filesystem => $_)
                    if $_ ne '';
            }
            my $r = run-dir(%!prev ?? new-ulid() !! $!id, $!home);
            if $r.dir.e {
                die phrase('host.the-run-already-exists', id => $!id);
            }
            private-dir($r.dir);
            private-dir($r.inbox);
            $r;
        };
        return Str unless $!;
        my $says-what-to-do = $!.message.contains('DO_321_HOME')
            || $!.message.contains(phrase('run.dir.not-safe-to-use'))
            || $!.message.contains(phrase('host.already-exists'));
        ($says-what-to-do ?? '' !! phrase('host.cannot-make-the-run-directory')) ~ $!.message;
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
        if %!told<step> and %!told<lines> {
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
            return phrase('host.the-host-did-not-start', why => $spawned);
        }
        Str;
    }
}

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
