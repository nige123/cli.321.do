unit module Do321::CLI::Wire;

#| The machine-facing invocation of the runtime: NDJSON in, NDJSON out.
#|
#| Input: the WorkPackage comes from exactly one place.  With --package -,
#| the first stdin frame is the package and every later frame is a
#| WorkDirective.  With --package <file>, the file is the package and stdin
#| carries only directives.  Output: run-event.v1 frames, then exactly one
#| terminal run-receipt.v1 frame.  When the input cannot be understood well
#| enough to name a package, a protocol-error.v1 frame is emitted instead
#| and no receipt is fabricated.
#|
#| Rules the caller can rely on:
#|   - Frames are one JSON object per line.  Blank lines are ignored.
#|   - A malformed directive line is answered with a protocol-error frame
#|     naming the line, and the run continues.
#|   - Duplicates and out-of-order directives are handled by the runner.
#|   - Stdin closing means no more directives, not stop.
#|   - SIGTERM or SIGINT is a stop from issuer "signal".
#|   - Events are buffered up to EVENT-BUFFER; when the caller does not
#|     drain, progress-class events are coalesced and counted, never the
#|     acknowledgements or the receipt.  Cancellation does not depend on
#|     the buffer at all.
#|   - The receipt is always written to --receipt when given, even if
#|     stdout is blocked, and stdout gets a bounded time to drain.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Trust;
use Do321::Run;
use Do321::Trust::Keys;
use Do321::Run::Choose;
use Do321::Run::Resources;
use Do321::Learn;
use Do321::Learn::Outcomes;
use Do321::Operations::Dossier :hook;

constant EXIT-COMPLETED is export = 0;
constant EXIT-BLOCKED   is export = 2;
constant EXIT-STOPPED   is export = 3;
constant EXIT-FAILED    is export = 4;
constant EXIT-DENIED    is export = 5;
constant EXIT-USAGE     is export = 64;
constant EXIT-MALFORMED is export = 65;
constant EXIT-INTERNAL  is export = 70;

#| How many events may wait for a slow reader.
constant EVENT-BUFFER is export = 4096;
#| How long exit waits for stdout after the run, in seconds.
constant DRAIN-TIMEOUT is export = 5;

#| A receipt status as an exit code.
sub exit-for(Str $status --> Int) is export {
    given $status {
        when STATUS-COMPLETED | STATUS-NO-CHANGE { EXIT-COMPLETED }
        when STATUS-BLOCKED { EXIT-BLOCKED }
        when STATUS-STOPPED { EXIT-STOPPED }
        when STATUS-DENIED  { EXIT-DENIED }
        default { EXIT-FAILED }
    }
}

#| One machine invocation.
class WireOptions is export {
    has Str $.package-source = '-';     # "-" or a file path
    has Str $.package-dir = '';         # explicit local package directory, bypassing trust aliases
    has Str $.workspace = '';           # overrides an absent workspace path
    has Str $.receipt-path = '';
    has Str $.events-path = '';
    has Str $.run-id = '';
    has Str $.history-dir = '';
    has Str $.adapter = '';
    has Str $.continue-from = '';       # path of the terminal receipt this run continues
    has Str $.follows-from = '';        # path of the terminal receipt whose conversation this run goes on from
    has Bool $.stop-first = False;      # a stop is on its way: attempt nothing before it
    has Str $.told-path = '';           # what this place's operations tell a linked issued package, beside it
    has $.stdin;                        # a LineSource
    has $.stdout;                       # an IO::Handle
    has $.stderr;                       # an IO::Handle
    has $.trust;                        # a Trust Config, or Any
    has Runner $.runner;
    has Bool $.signals = False;         # SIGTERM and SIGINT become a stop directive
    has Str $.home = '';                # ~/.321 (or DO_321_HOME): where a signing key would be
    has $.asked;                        # what a person set by hand (Do321::Run::Choose::Asked), or Any
}

#| Lines from a handle, pulled one at a time, so the first frame can be
#| read here and the rest by another thread.  Under Raku++ a handle's
#| .lines on a pipe waits for EOF and .get stops after the first line, so
#| lines are assembled from getc.
class LineSource is export {
    has $.handle;
    has Int $.line = 0;
    has Bool $!eof = False;
    method next() {
        return Str if $!eof;
        my $s = '';
        loop {
            my $c = $!handle.getc;
            without $c { $!eof = True; last }
            last if $c eq "\n";
            $s ~= $c;
        }
        # the handle ended with nothing after the last newline: no line
        return Str if $!eof && $s eq '';
        $!line++;
        $s.chomp;
    }
}

#| DO_321_TRACE names a file that receives one line per step of serve, for
#| debugging a run that a caller cannot see into.
sub trace(Str $what) is export {
    with %*ENV<DO_321_TRACE> { try .IO.spurt("{now.Rat.fmt('%.3f')} $what\n", :append) }
}

sub protocol-error(Str $code, Str $message, Int :$line --> Hash) {
    doc('ProtocolError',
        schema  => SCHEMA-PROTOCOL-ERROR,
        code    => $code,
        message => $message,
        |($line.defined ?? (line => $line) !! ()),
    );
}

#| The schema a frame names, or '' when it names none a string can say.
my sub schema-named-in($data --> Str) {
    my $schema = $data ~~ Associative ?? ($data<schema> // '') !! '';
    $schema ~~ Str ?? $schema !! '';
}

#| Read the WorkPackage from the configured source.  With "-" it consumes
#| the first frame of stdin.  Returns (package, raw bytes, error or Any).
sub load-package(WireOptions $opts --> List) is export {
    my ($raw, $line, $unreadable) = read-the-package-bytes($opts);
    return (Any, Any, $unreadable) if $unreadable.defined;
    my $data = try parse-json-bytes($raw);
    return (Any, Any, protocol-error('malformed_json', $!.message, :$line)) if $!;
    my $schema = schema-named-in($data);
    my $expected = "expected schema \"{SCHEMA-WORK-PACKAGE}\", got \"$schema\"";
    return (Any, Any, protocol-error('not_a_work_package', $expected, :$line)) if $schema ne SCHEMA-WORK-PACKAGE;
    my $wp = try load('WorkPackage', $data);
    return (Any, Any, protocol-error('malformed_package', $!.message, :$line)) if $!;
    return (Any, Any, protocol-error('unidentified_package', 'the work package has no packageId', :$line))
        if $wp<packageId> eq '';
    ($wp, $raw, Any);
}

#| The package's bytes, from its file or as the first frame of stdin.
#| Returns (raw bytes, the stdin line they came on or 0, error or Any).
my sub read-the-package-bytes(WireOptions $opts --> List) {
    my $source = $opts.package-source;
    return first-frame-of-stdin($opts.stdin) if $source eq '-' || $source eq '';
    my $raw = try $source.IO.slurp(:bin);
    return (Any, 0, protocol-error('package_unreadable', $!.message)) if $!;
    ($raw, 0, Any);
}

#| The first line of stdin that is not blank, as bytes, with its line number.
my sub first-frame-of-stdin($stdin --> List) {
    loop {
        my $l = $stdin.next;
        return (Any, 0, protocol-error('no_package', 'stdin closed before a work package arrived')) unless $l.defined;
        next if $l.trim eq '';
        return ($l.encode('utf-8'), $stdin.line, Any);
    }
}

#| Serialises frames to stdout with a bounded buffer.  Implements the
#| coalescing sink: progress-class events are dropped when the buffer is
#| full; everything else waits.
class Writer does CoalescingSink is export {
    has $.out;
    has Str $.events-path = '';
    has $!events;
    has Mailbox $!box = Mailbox.new(:capacity(EVENT-BUFFER));
    has Promise $!done;
    has Lock $!mu = Lock.new;
    has Int $!dropped = 0;
    has Bool $!closed = False;

    submethod TWEAK() {
        $!events = try $!events-path.IO.open(:a) if $!events-path ne '';
        my $self = self;
        $!done = start { $self!loop }
    }

    method !loop() {
        loop {
            my $v = $!box.receive;
            last without $v;
            self!write($v);
        }
    }

    method !write($v) {
        my ($type, $doc) = $v<type>, $v<doc>;
        my $line = to-wire($type, $doc);
        try { $!out.say($line); $!out.flush };
        with $!events { try { .say($line); .flush } }
    }

    method emit(%e) {
        return if $!mu.protect({ $!closed });
        my %frame = type => 'RunEvent', doc => %e;
        unless is-in(%e<kind>, [EVENT-PROGRESS, EVENT-TOOL-CALL, EVENT-TOOL-RESULT, EVENT-COST]) {
            $!box.send(%frame);
            return;
        }
        # progress-class: dropped and counted when the reader is behind;
        # the first drop is traced
        return if $!box.try-send(%frame);
        trace('writer: buffer full, coalescing') if $!mu.protect({ $!dropped++ }) == 0;
    }

    method coalesced(--> Int) { $!mu.protect({ $!dropped }) }

    #| Write a non-event frame in order with the events.
    method frame(Str $type, %doc) {
        if $!mu.protect({ $!closed }) { self!write(%( type => $type, doc => %doc )); return }
        $!box.send(%( type => $type, doc => %doc ));
    }

    #| Wait for the buffer to empty, bounded.  False when it did not.
    method drain(Numeric $timeout --> Bool) {
        my $deadline = now + $timeout;
        while $!box.elems > 0 {
            return False if now > $deadline;
            sleep 0.005;
        }
        True;
    }

    method close() {
        return if $!mu.protect({ my $c = $!closed; $!closed = True; $c });
        $!box.close;
        await Promise.anyof($!done, Promise.in(DRAIN-TIMEOUT));
        with $!events { try .close }
    }
}

sub read-receipt(Str $path --> Hash) {
    my $data = parse-json($path.IO.slurp);
    my %r = load('RunReceipt', $data);
    my $ps = validate-run-receipt(%r);
    die "$path: {$ps.Str}" if $ps;
    %r;
}

sub load-agent(WireOptions $opts, %wp --> Loaded) {
    return load-path($opts.package-dir.IO) if $opts.package-dir ne '';
    die 'no trust configuration and no --package-dir' without $opts.trust;
    load-resolved($opts.trust.resolve(%wp<agent><id>));
}

#| Turn stdin frames into directives.  It never stops the run on a bad
#| line; it reports and continues.  EOF just closes the mailbox.
sub read-directives(Cancel $ctx, LineSource $src, Mailbox $ch, Writer $out) {
    LEAVE $ch.close;
    loop {
        last if $ctx.done;
        my $l = $src.next;
        last without $l;
        next if $l.trim eq '';
        my $d = directive-from($l, $src.line, $out);
        next without $d;
        trace('reader: directive ' ~ $d<directiveId> ~ ' ' ~ $d<kind>);
        $ch.send($d, :cancel($ctx));
    }
}

#| One stdin line as a WorkDirective, or Nil when it is not one; the
#| protocol-error frame saying why has gone out by then.
my sub directive-from(Str $l, Int $line, Writer $out) {
    my $data = try parse-json($l);
    return refuse-the-line($out, 'malformed_directive', $!.message, $line) if $!;
    my $schema = schema-named-in($data);
    my $expected = "expected \"{SCHEMA-WORK-DIRECTIVE}\" after the package, got \"$schema\"";
    return refuse-the-line($out, 'unexpected_frame', $expected, $line) if $schema ne SCHEMA-WORK-DIRECTIVE;
    my $d = try load('WorkDirective', $data);
    return refuse-the-line($out, 'malformed_directive', $!.message, $line) if $!;
    $d;
}

#| Answer a line that is not a directive with a protocol-error frame.
my sub refuse-the-line(Writer $out, Str $code, Str $message, Int $line) {
    $out.frame('ProtocolError', protocol-error($code, $message, :$line));
    Nil;
}

#| A stop directive from issuer "signal".
sub signal-directive(Str $package-id, Str $sig --> Hash) is export {
    my %d = doc('WorkDirective',
        schema      => SCHEMA-WORK-DIRECTIVE,
        directiveId => 'signal-' ~ new-ulid(),
        packageId   => $package-id,
        seq         => 1 +< 30,
        issuer      => { kind => 'signal', id => $sig },
        issuedAt    => now-stamp(),
        kind        => DIRECTIVE-STOP,
        payload     => { reason => "signal $sig" },
    );
    %d<digest> = directive-digest(%d);
    %d;
}

#| Run one package to a receipt and return the exit code.
sub serve(Cancel $ctx, WireOptions $opts --> Int) is export {
    my $out = Writer.new(:out($opts.stdout), :events-path($opts.events-path));
    LEAVE $out.close;

    trace('serve: reading the package');
    my ($wp, $raw, $perr) = load-package($opts);
    with $perr { $out.frame('ProtocolError', $perr); return EXIT-MALFORMED }
    trace('serve: package ' ~ $wp<packageId>);
    place-the-workspace($wp, $opts);

    my $run-ctx = $ctx.child;
    my $directives = Mailbox.new(:capacity(256));
    my $src = $opts.stdin;
    start { read-directives($run-ctx, $src, $directives, $out) }
    my Mailbox $signals = $opts.signals ?? signals-as-directives($wp<packageId>) !! Mailbox;

    my %run-opts =
        directives  => $directives,
        signals     => $signals,
        sink        => $out,
        run-id      => $opts.run-id,
        history-dir => $opts.history-dir,
        adapter     => $opts.adapter,
        package-raw => $raw,
        stop-first  => $opts.stop-first;
    with read-what-it-rests-on($opts, %run-opts) -> $unreadable {
        $out.frame('ProtocolError', $unreadable);
        return EXIT-MALFORMED;
    }
    %run-opts<policy> = $opts.trust.policy with $opts.trust;
    find-its-resources($opts, $wp, %run-opts) if $opts.home ne '';

    my %receipt = receipt-of-the-run($opts, $wp, $run-ctx, %run-opts);
    $run-ctx.cancel;
    hand-back-the-receipt($opts, $out, $wp, %receipt);
}

#| Sign the receipt, leave it wherever it is looked for, and write it as
#| the last frame on stdout.  Gives the exit code its status means.
my sub hand-back-the-receipt(WireOptions $opts, Writer $out, $wp, %receipt is copy --> Int) {
    %receipt = sign-receipt-if-keyed(%receipt, the-home($opts));
    trace('serve: run ended ' ~ %receipt<status>);
    # A run compiled for a step leaves its report there, whoever hosts it,
    # and before its receipt is seen: whatever waits on the receipt (an
    # orchestration, a wake, a person) then finds the report already there.
    try leave-step-report(%receipt, %$wp, home => the-home($opts)) if $wp ~~ Associative;
    write-the-receipt-file($opts, %receipt) if $opts.receipt-path ne '';
    trace('serve: draining');
    unless $out.drain(DRAIN-TIMEOUT) {
        try $opts.stderr.say('321: stdout did not drain; the receipt was still written to --receipt if given');
    }
    trace('serve: writing the receipt');
    $out.frame('RunReceipt', %receipt);
    trace('serve: done');
    exit-for(%receipt<status>);
}

#| The workspace path is the caller's to supply and is NOT part of the
#| issued document: the digest is taken over the bytes as received,
#| before the path is filled in.
my sub place-the-workspace($wp, WireOptions $opts) {
    $wp<workspace><path> = $opts.workspace if $opts.workspace ne '' && $wp<workspace><path> eq '';
    $wp<workspace><path> = $wp<workspace><path>.IO.absolute if $wp<workspace><path> ne '';
}

#| SIGTERM and SIGINT reach the run as stop directives, in a mailbox of
#| their own.
my sub signals-as-directives($package-id --> Mailbox) {
    my $signals = Mailbox.new(:capacity(8));
    signal(SIGTERM, SIGINT).tap(-> $s { $signals.try-send(signal-directive($package-id, $s.Str)) });
    $signals;
}

#| The 321 home this run keeps its key and its places in.
my sub the-home(WireOptions $opts --> IO::Path) {
    ($opts.home ne '' ?? $opts.home !! (%*ENV<DO_321_HOME> // $*HOME.add('.321').Str)).IO;
}

#| The receipt a run carries on from, the one it follows, and what a
#| linked package is told, read into the run's options.  Gives the
#| protocol error when one of them cannot be read, and nothing otherwise.
my sub read-what-it-rests-on(WireOptions $opts, %run-opts) {
    if $opts.continue-from ne '' {
        my $prev = try read-receipt($opts.continue-from);
        return protocol-error('continue_unreadable', $!.message) if $!;
        %run-opts<continue> = $prev;
    }
    if $opts.told-path ne '' {
        my $t = try parse-json($opts.told-path.IO.slurp);
        return protocol-error('told_unreadable', "{$opts.told-path} is not what a linked package is told")
            if $! || $t !~~ Associative || ($t<schema> // '') ne 'dossier.v1';
        %run-opts<told> = $t;
    }
    if $opts.follows-from ne '' {
        my $prev = try read-receipt($opts.follows-from);
        return protocol-error('follows_unreadable', $!.message) if $!;
        %run-opts<follows> = $prev;
    }
    Nil;
}

#| A package from anywhere names its resources; this machine says where
#| they are, and a run started with worktrees of its own says where
#| those are.  Where the run works is noted beside it, and no more: what
#| a package issued elsewhere was told is its issuer's to know, and
#| nothing is learnt from it here.
my sub find-its-resources(WireOptions $opts, $wp, %run-opts) {
    my ($found, $absent) = resolve-resources(
        $opts.home.IO,
        @(($wp<resources> // [])),
        at => read-run-resources($opts.history-dir),
    );
    %run-opts<resources> = @$found;
    %run-opts<resource-problems> = @$absent;
    # and where the skill releases a package may pin are kept
    %run-opts<skills-home> = $opts.home.IO;
    my $run-id = $opts.run-id ne '' ?? $opts.run-id !! ($wp<packageId> // '').Str;
    try record-place($opts.home.IO, $run-id,
        agent     => (($wp<agent> // {})<id> // '').Str,
        workspace => (($wp<workspace> // {})<path> // '').Str,
    );
}

#| The receipt of the run.  The agent is loaded, what the project pins
#| is checked, the agent's curation is asked (for a package from
#| anywhere: what it wants goes to the runtime with the run, and the
#| runtime decides), and the runtime runs it.  A step that cannot be
#| done is a denial that says which.
my sub receipt-of-the-run(WireOptions $opts, $wp, $run-ctx, %run-opts) {
    my $run-options = Options.new(|%run-opts);
    my $agent = try load-agent($opts, $wp);
    return $opts.runner.deny($wp, 'the agent package could not be loaded', [$!.message], $run-options) if $!;
    return $opts.runner.run($run-ctx, $wp, $agent, $run-options) unless $agent.defined && $opts.home ne '';

    # what the project pins is checked first: a run on another version is refused, and told why
    my @differs = package-pin-problems($opts.home.IO, $agent, %$wp);
    my $to-fix = '. To fix: pin that version here, or change .321/pins.json with the team';
    return $opts.runner.deny($wp, 'the run could not be planned', [@differs.join('; ') ~ $to-fix], $run-options)
        if @differs;
    my $want = try want-for($opts.home.IO, $agent, %$wp, $opts.asked // Asked.new);
    return $opts.runner.deny($wp, 'the run could not be planned', [$!.message], $run-options) if $!;
    my $planned = Options.new(|%run-opts, :$want, :models(models-here($opts.home.IO)));
    $opts.runner.run($run-ctx, $wp, $agent, $planned);
}

my sub write-the-receipt-file(WireOptions $opts, %receipt) {
    try $opts.receipt-path.IO.spurt(to-pretty('RunReceipt', %receipt) ~ "\n");
    with $! { try $opts.stderr.say("321: receipt file: {.message}") }
}
