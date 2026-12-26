# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Protocol;

#| The public 321 protocols: schema names, vocabularies, identity
#| parsing, ULIDs, timestamps, the validators, and the digests every
#| other module relies on.  The JSON Schema documents under schemas/ are
#| the canonical human-facing definition; the validators here enforce the
#| same rules for the runtime and are pinned to those documents by tests.
#|
#| Nothing here knows about any work system.  Correlation references are
#| opaque strings that are echoed back verbatim.

use Data::Native;
use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Words;

# --------------------------------------------------------------- names

constant SCHEMA-AGENT-PACKAGE       is export = 'agent-package.v1';
constant SCHEMA-WORK-PACKAGE        is export = 'work-package.v1';
constant SCHEMA-WORK-DIRECTIVE      is export = 'work-directive.v1';
constant SCHEMA-RUN-EVENT           is export = 'run-event.v1';
constant SCHEMA-RUN-RECEIPT         is export = 'run-receipt.v1';
constant SCHEMA-PROTOCOL-ERROR      is export = 'protocol-error.v1';
constant SCHEMA-DEPLOYMENT-PROPOSAL is export = 'deployment-proposal.v1';
constant SCHEMA-TRUST-CONFIG        is export = 'trust-config.v1';

# Capability vocabulary.  deploy.read and deploy.plan are the read-only
# halves of deployment authority; only deploy.invoke performs one.
constant CAP-REPO-READ     is export = 'repo.read';
constant CAP-REPO-WRITE    is export = 'repo.write';
constant CAP-SHELL-RUN     is export = 'shell.run';
constant CAP-NET-FETCH     is export = 'net.fetch';
constant CAP-FILES-READ    is export = 'files.read';
constant CAP-FILES-WRITE   is export = 'files.write';
constant CAP-MODEL-TEXT    is export = 'model.text';
constant CAP-DEPLOY-INVOKE is export = 'deploy.invoke';
constant CAP-DEPLOY-READ   is export = 'deploy.read';
constant CAP-DEPLOY-PLAN   is export = 'deploy.plan';
# Acting in the browser on the person's own machine, with the sign-ins
# it holds.  No runtime tool of 321's does this: a harness that has a
# browser of its own facilitates it, and only under this grant.
constant CAP-BROWSER-READ is export = 'browser.read';
constant CAP-BROWSER-ACT is export = 'browser.act';

sub capabilities(--> List) is export {
    (CAP-REPO-READ, CAP-REPO-WRITE, CAP-SHELL-RUN, CAP-NET-FETCH, CAP-FILES-READ, CAP-FILES-WRITE,
     CAP-MODEL-TEXT, CAP-DEPLOY-INVOKE, CAP-DEPLOY-READ, CAP-DEPLOY-PLAN, CAP-BROWSER-READ, CAP-BROWSER-ACT);
}

# Enforcement features an adapter may honestly claim.
constant FEAT-TOOL-ALLOWLIST    is export = 'tool_allowlist';
constant FEAT-REPO-SCOPE        is export = 'repo_scope';
constant FEAT-NETWORK-DENY      is export = 'network_deny';
constant FEAT-STRUCTURED-OUTPUT is export = 'structured_output';
constant FEAT-TURN-LIMIT        is export = 'turn_limit';
constant FEAT-SPEND-LIMIT       is export = 'spend_limit';
constant FEAT-TIMEOUT           is export = 'timeout';
constant FEAT-EVENT-STREAM      is export = 'event_stream';
constant FEAT-LIVE-STEER        is export = 'live_steer';
constant FEAT-PAUSE             is export = 'pause';
constant FEAT-SESSION-CONTINUE  is export = 'session_continue';
constant FEAT-GRACEFUL-STOP     is export = 'graceful_stop';
#| A run can be made to leave nothing of the work in the harness's own
#| state (no saved session, no history) and to load nothing the person
#| keeps for every project (their instructions, settings, MCP servers).
constant FEAT-NO-STATE          is export = 'keeps_no_state';
#| policy.adapters.state: what a harness may keep of the work it is given.
constant STATE-KEPT             is export = 'kept';
constant STATE-NONE             is export = 'none';
#| policy.adapters.reach: how much of the machine a run can read and write.
constant REACH-MACHINE          is export = 'machine';
constant REACH-WORKSPACE        is export = 'workspace';

sub features(--> List) is export {
    (FEAT-TOOL-ALLOWLIST, FEAT-REPO-SCOPE, FEAT-NETWORK-DENY, FEAT-STRUCTURED-OUTPUT, FEAT-TURN-LIMIT,
     FEAT-SPEND-LIMIT, FEAT-TIMEOUT, FEAT-EVENT-STREAM, FEAT-LIVE-STEER, FEAT-PAUSE,
     FEAT-SESSION-CONTINUE, FEAT-GRACEFUL-STOP, FEAT-NO-STATE);
}

# Controls a harness may let a controller operate, and how strongly.
# Distinct from the features above: a feature is authority the adapter
# enforces for the runtime; a control is a point where something outside
# the harness (an IZ4 driver, an approval system) can be told and can
# answer.  'enforces' means the answer can stop the thing; 'advises'
# means text reaches the model and nothing more.
constant CTRL-AUTHORITATIVE-CONTEXT is export = 'authoritative_context';
constant CTRL-PRE-ACTION            is export = 'pre_action';
constant CTRL-POST-ACTION           is export = 'post_action';
constant CTRL-PRE-TOOL              is export = 'pre_tool';
constant CTRL-POST-TOOL             is export = 'post_tool';
constant CTRL-FILESYSTEM-GUARD      is export = 'filesystem_guard';
constant CTRL-SHELL-GUARD           is export = 'shell_guard';
constant CTRL-NETWORK-GUARD         is export = 'network_guard';
constant CTRL-PRE-COMMIT            is export = 'pre_commit';
constant CTRL-POST-COMMIT           is export = 'post_commit';
constant CTRL-HUMAN-APPROVAL        is export = 'human_approval';
constant CTRL-POST-RUN              is export = 'post_run';

sub controls(--> List) is export {
    (CTRL-AUTHORITATIVE-CONTEXT, CTRL-PRE-ACTION, CTRL-POST-ACTION, CTRL-PRE-TOOL, CTRL-POST-TOOL,
     CTRL-FILESYSTEM-GUARD, CTRL-SHELL-GUARD, CTRL-NETWORK-GUARD, CTRL-PRE-COMMIT, CTRL-POST-COMMIT,
     CTRL-HUMAN-APPROVAL, CTRL-POST-RUN);
}

#| How a person reads a control's name.
sub control-label(Str $c --> Str) is export {
    my %l =
        CTRL-AUTHORITATIVE-CONTEXT, 'Context injection',
        CTRL-PRE-ACTION,            'Action interception',
        CTRL-POST-ACTION,           'After-action check',
        CTRL-PRE-TOOL,              'Tool interception',
        CTRL-POST-TOOL,             'After-tool check',
        CTRL-FILESYSTEM-GUARD,      'Filesystem guard',
        CTRL-SHELL-GUARD,           'Shell guard',
        CTRL-NETWORK-GUARD,         'Network interception',
        CTRL-PRE-COMMIT,            'Commit check',
        CTRL-POST-COMMIT,           'After-commit check',
        CTRL-HUMAN-APPROVAL,        'Human approval',
        CTRL-POST-RUN,              'Post-run verification';
    %l{$c} // $c;
}

#| How far one guarantee of a run was taken.  Enforced: something
#| stopped what was not allowed.  Advisory: the agent was told, and
#| nothing stopped it.  Unavailable: nothing here could hold it.
constant GUARANTEE-ENFORCED    is export = 'enforced';
constant GUARANTEE-ADVISORY    is export = 'advisory';
constant GUARANTEE-UNAVAILABLE is export = 'unavailable';
constant STRENGTH-ENFORCES is export = 'enforces';
constant STRENGTH-ADVISES  is export = 'advises';
constant STRENGTH-NONE     is export = 'none';

sub strengths(--> List) is export { (STRENGTH-ENFORCES, STRENGTH-ADVISES, STRENGTH-NONE) }

#| An adapter's strength for one control; anything undeclared or outside
#| the vocabulary is none, so a typo can never read as protection.
sub control-strength(%c, Str $control --> Str) is export {
    my $s = %c{$control} // STRENGTH-NONE;
    ($s ~~ Str && ($s eq STRENGTH-ENFORCES || $s eq STRENGTH-ADVISES)) ?? $s !! STRENGTH-NONE;
}

constant NETWORK-NONE          is export = 'none';
constant NETWORK-PROVIDER-ONLY is export = 'provider_only';
constant NETWORK-OPEN          is export = 'open';

constant PLACEMENT-CLIENT is export = 'client';
constant PLACEMENT-SERVER is export = 'server';
constant PLACEMENT-EITHER is export = 'either';

constant DIRECTIVE-CLARIFY is export = 'clarify';
constant DIRECTIVE-STEER   is export = 'steer';
constant DIRECTIVE-PAUSE   is export = 'pause';
constant DIRECTIVE-RESUME  is export = 'resume';
constant DIRECTIVE-STOP    is export = 'stop';

constant STATUS-COMPLETED is export = 'completed';
constant STATUS-NO-CHANGE is export = 'no_change';
constant STATUS-BLOCKED   is export = 'blocked';
constant STATUS-FAILED    is export = 'failed';
constant STATUS-STOPPED   is export = 'stopped';
constant STATUS-DENIED    is export = 'denied';
# What came of a check the package bound to its work.
#| The parts of a work package this runtime understands beyond its first
#| form.  A runtime reads past a part it does not know, so an issuer asks
#| ('321 --json version') before it sends a package that depends on one.
constant PACKAGE-PARTS-UNDERSTOOD is export = ('completion.target',);

constant CHECK-PASSED   is export = 'passed';
constant CHECK-FAILED   is export = 'failed';
constant CHECK-TAMPERED is export = 'tampered';
constant CHECK-NOT-RUN  is export = 'not_run';

constant EVENT-STARTED             is export = 'started';
constant EVENT-ADAPTER-SELECTED    is export = 'adapter_selected';
constant EVENT-PROCEDURE-SELECTED  is export = 'procedure_selected';
constant EVENT-ATTEMPT-STARTED     is export = 'attempt_started';
constant EVENT-ATTEMPT-ENDED       is export = 'attempt_ended';
constant EVENT-TOOL-CALL           is export = 'tool_call';
constant EVENT-TOOL-RESULT         is export = 'tool_result';
# What is known of a skill pinned for a run.  Each is said only when it
# was seen: a skill is never called activated because the answer reads
# as though it had been.
constant EVENT-SKILL-AVAILABLE     is export = 'skill_available';
constant EVENT-SKILL-ACTIVATED     is export = 'skill_activated';
constant EVENT-SKILL-RESOURCE-READ is export = 'skill_resource_read';
constant EVENT-SKILL-SCRIPT-INVOKED is export = 'skill_script_invoked';
constant EVENT-SKILL-ACTIVATION-REFUSED is export = 'skill_activation_refused';
constant EVENT-SKILL-INTEGRITY-FAILED is export = 'skill_integrity_failed';
# How a harness is given a skill.  managed: 321 lays the pinned folder
# out, the brief carries its name and description alone, and each read of
# it is seen in the harness's own event stream.  native-observed and
# native-unobserved: the harness's own skill loading, with and without an
# event that shows a skill was taken up.  eager-legacy: the skill's words
# are given whole at the start, as they always were.
constant SKILL-MODE-MANAGED           is export = 'managed';
constant SKILL-MODE-NATIVE-OBSERVED   is export = 'native-observed';
constant SKILL-MODE-NATIVE-UNOBSERVED is export = 'native-unobserved';
constant SKILL-MODE-EAGER             is export = 'eager-legacy';
# What was seen of a skill being taken up.
constant SKILL-SEEN-OBSERVED       is export = 'observed';        # a read of its SKILL.md was seen
constant SKILL-SEEN-NOT-OBSERVED   is export = 'not_observed';    # it could have been seen and was not
constant SKILL-SEEN-NOT-OBSERVABLE is export = 'not_observable';  # this harness shows nothing either way
constant SKILL-SEEN-GIVEN-WHOLE    is export = 'given_whole';     # its words were in the brief from the start
constant EVENT-PROGRESS            is export = 'progress';
constant EVENT-DIRECTIVE-RECEIVED  is export = 'directive_received';
constant EVENT-DIRECTIVE-APPLIED   is export = 'directive_applied';
constant EVENT-DIRECTIVE-REJECTED  is export = 'directive_rejected';
constant EVENT-DIRECTIVE-DUPLICATE is export = 'directive_duplicate';
constant EVENT-PAUSED              is export = 'paused';
constant EVENT-RESUMED             is export = 'resumed';
constant EVENT-STOPPING            is export = 'stopping';
constant EVENT-COST                is export = 'cost';
constant EVENT-DENIED              is export = 'denied';

constant COST-NONE       is export = 'none';
constant COST-HARNESS    is export = 'harness';
constant COST-UNREPORTED is export = 'unreported';
constant COST-MIXED      is export = 'mixed';

# ------------------------------------------------------------- identity

#| The pseudo-publisher for unsigned packages that belong to nobody in
#| particular: "local/helper".  Never a verified identity.
constant LOCAL-DOMAIN is export = 'local';

class X::Do321::Protocol is Exception is export {
    has Str $.message;
}

sub protocol-error(Str $m) { X::Do321::Protocol.new(message => $m).throw }

#| The directories on PATH, split on the platform's separator.
sub path-dirs(--> List) is export {
    (%*ENV<PATH> // '').split($*DISTRO.is-win ?? ';' !! ':').grep(* ne '').map(*.IO).List;
}

#| The executable of that name on PATH, or IO::Path:U.
sub on-path(Str $name --> IO::Path) is export {
    my @names = ($name, |($*DISTRO.is-win ?? ("$name.exe", "$name.cmd", "$name.bat") !! ()));
    for path-dirs() -> $d {
        with executable-in($d, @names) { return $_ }
    }
    IO::Path;
}

#| The command that puts a time limit on another, or an empty list where
#| this system has none: `timeout` where it exists, else Perl's alarm.
sub time-limited(Int $seconds --> List) is export {
    with on-path('timeout') { return (.Str, $seconds.Str) }
    with on-path('perl')    { return (.Str, '-e', 'alarm shift; exec @ARGV or exit 127', $seconds.Str) }
    ();
}

#| The first of these names that is an executable file in one directory,
#| or Nil.  Windows has no executable bit: there a file of the name is enough.
my sub executable-in(IO::Path $d, @names) {
    for @names -> $n {
        my $f = $d.add($n);
        my $may-be-run = $*DISTRO.is-win || $f.x;
        return $f if $f.f and $may-be-run;
    }
    Nil;
}

#| Whether $inner is $outer or lies below it, comparing resolved paths.
#| On Windows the two sides can come back with different separators, drive
#| letter case or a \\?\ prefix for the same directory, so both are put
#| in one form first; Windows paths are case-insensitive.
sub within(IO::Path $inner, IO::Path $outer --> Bool) is export {
    my $i = path-key($inner.Str);
    my $o = path-key($outer.Str);
    $i eq $o || $i.starts-with($o.ends-with('/') ?? $o !! $o ~ '/');
}

#| Create a directory and every missing parent, one level at a time.
#| Every directory 321 makes goes through here, because Raku++ 4.0.1's
#| mkdir calls mkdir() on each '/'-separated prefix from the root and fails
#| on the drive: on Windows mkdir("C:") answers EACCES, not EEXIST, so any
#| absolute path spelled with '/' is refused, even one level deep. Raku++
#| uses the path string as given, so on Windows each level is spelled with
#| backslashes: one mkdir() call for that level alone.
sub mkdir-p(IO::Path $dir, Bool :$win = $*DISTRO.is-win --> IO::Path) is export {
    return $dir if $dir.d;
    my $parent = $dir.parent;
    mkdir-p($parent, :$win) if not $parent.d and $parent.Str ne $dir.Str;
    my $one = $win ?? $dir.absolute.trans('/' => '\\').IO !! $dir;
    $one.mkdir unless $dir.d;
    $dir;
}

#| Make a directory only its owner may use (0700), with any missing level
#| above it made the same way.  A level that already exists is left as it
#| is: changing someone's permissions is theirs to do.
sub mkdir-private(IO::Path $dir --> IO::Path) is export {
    return $dir if $dir.d;
    my $parent = $dir.parent;
    mkdir-private($parent) if not $parent.d and $parent.Str ne $dir.Str;
    mkdir-p($dir);
    try $dir.chmod(0o700);
    $dir;
}

#| The comparable form of a path; :win is a test seam.
sub path-key(Str $p, Bool :$win = $*DISTRO.is-win --> Str) is export {
    return $p unless $win;
    my $s = $p.trans('\\' => '/');
    $s = $s.substr(4) if $s.starts-with('//?/');
    $s.lc;
}

#| Membership without a junction: under Raku++, `$x eq any()` over an
#| empty list is True, so every membership test goes through this.
sub is-in($x, @list --> Bool) is export { so @list.grep({ $_ eq $x }) }

sub is-agent-name(Str $s --> Bool) is export { so $s ~~ m:P5/^[a-z0-9]{2,32}$/ }
sub is-domain(Str $s --> Bool) is export {
    so $s ~~ m:P5/^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)+$/;
}
sub is-version(Str $s --> Bool) is export { so $s ~~ m:P5/^[0-9]+\.[0-9]+\.[0-9]+([-+][0-9A-Za-z.-]+)?$/ }
sub is-digest(Str $s --> Bool) is export { so $s ~~ m:P5/^sha256:[0-9a-f]{64}$/ }
sub is-ulid(Str $s --> Bool) is export { so $s ~~ m:P5/^[0-9A-HJKMNP-TV-Z]{26}$/ }

#| A parsed canonical identity: publisher domain plus name.
class AgentID is export {
    has Str $.domain;
    has Str $.name;
    method Str { "$!domain/$!name" }
    method is-local(--> Bool) { $!domain eq LOCAL-DOMAIN }
}

#| Parse "<domain>/<name>".  The runtime is format-neutral: it checks
#| shape only.  Naming policy belongs to the systems that seat packages.
sub parse-agent-id(Str $s --> AgentID) is export {
    my $i = $s.rindex('/');
    my $has-a-domain-and-a-name = $i.defined && $i > 0 && $i < $s.chars - 1;
    protocol-error(phrase('protocol.agent-id-must-be-domain-and-name', id => $s)) unless $has-a-domain-and-a-name;
    my ($dom, $name) = $s.substr(0, $i), $s.substr($i + 1);
    protocol-error(phrase('protocol.agent-name-must-be-short-and-plain', :$name)) unless is-agent-name($name);
    protocol-error(phrase('protocol.the-publisher-is-no-domain-name', publisher => $dom))
        if $dom ne LOCAL-DOMAIN and not is-domain($dom);
    AgentID.new(:domain($dom), :$name);
}

# ------------------------------------------------------------- time

#| The current UTC time in the format every timestamp uses (RFC 3339 with
#| the fraction trimmed of trailing zeros, as Go's RFC3339Nano writes it).
sub now-stamp(--> Str) is export {
    my $s = DateTime.now.utc.Str;
    $s ~~ s/ (\.\d*?) 0+ Z $/$0Z/;
    $s ~~ s/ \. Z $/Z/;
    $s;
}

#| Parse a protocol timestamp; throws on anything that is not RFC 3339.
sub parse-time(Str $s --> DateTime) is export {
    protocol-error(phrase('protocol.empty-timestamp')) if $s eq '';
    protocol-error(phrase('protocol.must-be-an-rfc3339-timestamp'))
        unless $s ~~ m:P5/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+-]\d{2}:\d{2})$/;
    my $dt = try DateTime.new($s);
    protocol-error(phrase('protocol.must-be-an-rfc3339-timestamp')) without $dt;
    $dt;
}

sub is-timestamp(Str $s --> Bool) is export { so try parse-time($s) }

#| Go duration strings ("30m", "1h30m", "500ms", "1.5s") in seconds.
#| Throws on anything else, including the empty string.
sub parse-duration(Str $s --> Numeric) is export {
    protocol-error(phrase('protocol.invalid-duration', duration => $s)) if $s eq '';
    return 0 if $s ~~ m:P5/^[-+]?0$/;
    my $neg = $s.starts-with('-');
    my $rest = $s.subst(/^<[-+]>/, '');
    protocol-error(phrase('protocol.invalid-duration', duration => $s)) if $rest eq '';
    my %unit =
        ns   => 1e-9,
        us   => 1e-6,
        'µs' => 1e-6,
        'μs' => 1e-6,
        ms   => 1e-3,
        s    => 1,
        m    => 60,
        h    => 3600;
    my $total = 0;
    while $rest ne '' {
        $rest ~~ m:P5/^([0-9]*(?:\.[0-9]*)?)(ns|us|µs|μs|ms|s|m|h)/
            or protocol-error(phrase('protocol.invalid-duration', duration => $s));
        my ($num, $unit) = $0.Str, $1.Str;
        protocol-error(phrase('protocol.invalid-duration', duration => $s)) if $num eq '' or $num eq '.';
        $total += $num.Numeric * %unit{$unit};
        $rest = $rest.substr($/.chars);
    }
    $neg ?? -$total !! $total;
}

sub is-duration(Str $s --> Bool) is export { so try { parse-duration($s); True } }

# ------------------------------------------------------------- ULIDs

my constant CROCKFORD = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

#| A 26-character ULID: 48 bits of millisecond time and 80 bits of
#| randomness, so ids sort by creation and never collide in practice.
sub new-ulid(--> Str) is export {
    my Int $ms = (now-ms());
    my Int $n = $ms +& ((1 +< 48) - 1);
    my $rand = crypt_random_buf(10);
    for @$rand -> $b { $n = ($n +< 8) +| $b }
    my @out;
    for (0..25).reverse -> $i {
        @out[$i] = CROCKFORD.substr($n +& 31, 1);
        $n +>= 5;
    }
    @out.join;
}

sub now-ms(--> Int) { (DateTime.now.Instant.to-posix[0] * 1000).Int }

# ------------------------------------------------------------ problems

#| One validation finding, addressed by a JSON-pointer-ish path.
class Problem is export {
    has Str $.path;
    has Str $.message;
    method Str { "$!path: $!message" }
}

#| A list of findings that renders as one message.
class Problems is export {
    has Problem @.list;
    method add(Str $path, Str $message) { @!list.push(Problem.new(:$path, :$message)) }
    method elems { @!list.elems }
    method Bool { so @!list }
    method Str { @!list ?? @!list.map(*.Str).join('; ') !! 'valid' }
    method message { self.Str }
    #| A field that must be there, as words.  Whatever arrived is taken:
    #| a field missing, empty or not words is a finding, never a crash.
    method require(Str $path, $value --> Bool) {
        return True if $value ~~ Str and $value.defined and $value.trim ne '';
        self.add($path, $value.defined && $value !~~ Str
            ?? phrase('protocol.must-be-a-string')
            !! phrase('protocol.is-required'));
        False;
    }
    method schema(Str $path, Str $got, Str $want) {
        self.add($path, phrase('protocol.must-be-the-schema', :$want, :$got)) unless $got eq $want;
    }
    method timestamp(Str $path, Str $value, Bool $required) {
        if $value eq '' { self.add($path, phrase('protocol.is-required')) if $required; return }
        self.add($path, phrase('protocol.must-be-an-rfc3339-timestamp')) unless is-timestamp($value);
    }
    method vocab(Str $path, @values, @allowed) {
        my %set = @allowed.map({ $_ => True });
        for @values.kv -> $i, $v {
            self.add("$path\[$i]", phrase('protocol.unknown-value', value => $v)) unless %set{$v};
        }
    }
    method one-of(Str $path, Str $value, *@allowed) {
        return if is-in($value, @allowed);
        self.add($path, phrase('protocol.must-be-one-of', allowed => @allowed.join(', '), :$value));
    }
}

#| A path inside a package or workspace: relative, no backslashes, no "."
#| or ".." segments, no absolute prefix.
sub safe-rel-path(Str $p --> Bool) is export {
    return False if $p eq '' or $p.starts-with('/');
    return False if $p.starts-with('\\') or $p.contains('\\');
    for $p.split('/') -> $seg {
        return False if $seg eq '' or $seg eq '.' or $seg eq '..';
    }
    True;
}

#| Whether a Go regular expression compiles.  Raku++ compiles a Perl-style
#| pattern at match time, so a bad one shows up as a failed match attempt.
sub regex-compiles(Str $pat --> Bool) is export {
    my $ok = try { 'x' ~~ m:P5/$pat/; True };
    so $ok;
}

# ----------------------------------------------------------- validators

my @STEP-KINDS = <emit write assert blocked external_action no_change fail await_directive sleep tool>;

sub validate-step(Problems $c, Str $path, %s) {
    $c.one-of("$path.kind", %s<kind>, |@STEP-KINDS);
    given %s<kind> {
        when 'tool' { check-tool-step($c, $path, %s) }
        when 'write' {
            $c.add("$path.path", phrase('protocol.must-be-a-safe-path-in-the-workspace'))
                unless safe-rel-path(%s<path>);
        }
        when 'assert' {
            $c.add("$path.condition", phrase('protocol.must-be-a-condition-index-from-one')) if %s<condition> < 1;
        }
        when 'blocked' { $c.require("$path.question", %s<question>) }
        when 'external_action' { $c.require("$path.action", %s<action>) }
        when 'sleep' {
            $c.add("$path.duration", phrase('protocol.must-be-a-go-duration')) unless is-duration(%s<duration>);
        }
    }
}

#| A tool step names its tool and its operation, and every parameter it
#| gives is a string.
my sub check-tool-step(Problems $c, Str $path, %s) {
    $c.require("$path.tool", %s<tool>);
    $c.require("$path.op", %s<op>);
    for (%s<params> // {}).kv -> $k, $v {
        $c.add("$path.params.$k", phrase('protocol.tool-parameters-are-strings', capture => '{{capture}}'))
            unless $v ~~ Str;
    }
}

#| Check an agent-package.v1 manifest for shape.  It does not read files;
#| the package loader does that.
sub validate-agent-manifest(%m --> Problems) is export {
    my $c = Problems.new;
    $c.schema('schema', %m<schema>, SCHEMA-AGENT-PACKAGE);
    check-manifest-identity($c, %m);
    check-manifest-files($c, %m);
    check-manifest-capabilities($c, %m);
    check-manifest-harness-and-delegates($c, %m);
    check-manifest-placement-and-output($c, %m);
    check-manifest-procedures($c, %m);
    $c;
}

#| Who the agent is: its id, name, version, publisher, licence and role.
my sub check-manifest-identity(Problems $c, %m) {
    my $id = try parse-agent-id(%m<id>);
    $c.add('id', $!.message) if $!;
    if $c.require('name', %m<name>) and not is-agent-name(%m<name>) {
        $c.add('name', phrase('protocol.must-be-a-short-plain-name'));
    }
    if $id and $id.name ne %m<name> {
        $c.add('name', phrase('protocol.must-equal-the-name-in-the-id', name => $id.name));
    }
    $c.require('displayName', %m<displayName>);
    if $c.require('version', %m<version>) and not is-version(%m<version>) {
        $c.add('version', phrase('protocol.must-be-a-semantic-version'));
    }
    check-manifest-publisher($c, %m, $id) if $id;
    $c.add('licence', phrase('protocol.needs-spdx-or-url')) if %m<licence><spdx> eq '' and %m<licence><url> eq '';
    $c.require('identity.role', %m<identity><role>);
}

#| The publisher is the domain the id names; a local package claims none.
my sub check-manifest-publisher(Problems $c, %m, $id) {
    if $id.is-local {
        $c.add('publisher.domain', phrase('protocol.a-local-package-claims-no-publisher'))
            if %m<publisher><domain> ne '' and %m<publisher><domain> ne LOCAL-DOMAIN;
    }
    elsif %m<publisher><domain> ne $id.domain {
        $c.add('publisher.domain', phrase('protocol.must-equal-the-publisher-in-the-id', domain => $id.domain));
    }
}

#| The files it names: every one a safe path inside the package.
my sub check-manifest-files(Problems $c, %m) {
    my @prompts = @(%m<prompts> // []);
    $c.add('prompts', phrase('protocol.at-least-one-prompt-file')) unless @prompts;
    check-safe-paths($c, 'prompts', @prompts);
    check-safe-paths($c, 'skills', @(%m<skills> // []));
    check-safe-paths($c, 'evaluations', @(%m<evaluations> // []));
}

#| Every path in one of the manifest's lists must be a safe relative path.
my sub check-safe-paths(Problems $c, Str $list, @paths) {
    for @paths.kv -> $i, $p {
        $c.add($list ~ "[$i]", phrase('protocol.must-be-a-safe-relative-path')) unless safe-rel-path($p)
    }
}

#| What it needs, may use and refuses: known capabilities, and none both
#| required and denied.
my sub check-manifest-capabilities(Problems $c, %m) {
    my @caps = capabilities();
    $c.vocab('capabilities.required', @(%m<capabilities><required> // []), @caps);
    $c.vocab('capabilities.optional', @(%m<capabilities><optional> // []), @caps);
    $c.vocab('capabilities.denied', @(%m<capabilities><denied> // []), @caps);
    my @denied = @(%m<capabilities><denied> // []);
    for @(%m<capabilities><required> // []) -> $r {
        $c.add('capabilities', phrase('protocol.both-required-and-denied', capability => $r)) for @denied.grep(* eq $r);
    }
}

my sub check-manifest-harness-and-delegates(Problems $c, %m) {
    $c.vocab('harness.requires', @(%m<harness><requires> // []), features());
    check-manifest-delegates($c, $_) with %m<delegates>;
    for (%m<harness><overlays> // {}).kv -> $name, $file {
        $c.add("harness.overlays.$name", phrase('protocol.must-be-a-safe-relative-path')) unless safe-rel-path($file);
    }
}

my sub check-manifest-delegates(Problems $c, %d) {
    for <maxUnits maxConcurrent> -> $k {
        $c.add("delegates.$k", phrase('protocol.must-be-at-least-one')) if %d{$k}.defined && %d{$k} < 1
    }
    $c.add('delegates.maxRetries', phrase('protocol.must-not-be-negative'))
        if %d<maxRetries>.defined and %d<maxRetries> < 0;
}

my sub check-manifest-placement-and-output(Problems $c, %m) {
    my @allowed = @(%m<placement><allowed> // []);
    $c.add('placement.allowed', phrase('protocol.at-least-one-placement')) unless @allowed;
    $c.vocab('placement.allowed', @allowed, (PLACEMENT-CLIENT, PLACEMENT-SERVER));
    my $default-schema = %m<outputSchemas><default>;
    if $c.require('outputSchemas.default', $default-schema) and not safe-rel-path($default-schema) {
        $c.add('outputSchemas.default', phrase('protocol.must-be-a-safe-relative-path'));
    }
    for (%m<outputSchemas><byProcedure> // {}).kv -> $name, $file {
        $c.add("outputSchemas.byProcedure.$name", phrase('protocol.must-be-a-safe-relative-path'))
            unless safe-rel-path($file);
    }
}

#| Its procedures: each named once, matched by a pattern that compiles,
#| and made of steps.
my sub check-manifest-procedures(Problems $c, %m) {
    my @caps = capabilities();
    my %seen;
    for @(%m<procedures> // []).kv -> $i, %p {
        my $path = "procedures[$i]";
        $c.add("$path.name", phrase('protocol.duplicate-procedure-name', name => %p<name>))
            if $c.require("$path.name", %p<name>) and %seen{%p<name>}++;
        check-manifest-procedure($c, $path, %p, @caps);
    }
}

my sub check-manifest-procedure(Problems $c, Str $path, %p, @caps) {
    if %p<matches><objectiveRegex> eq '' {
        $c.add("$path.matches", phrase('protocol.objective-regex-is-required'));
    }
    elsif not regex-compiles(%p<matches><objectiveRegex>) {
        $c.add("$path.matches.objectiveRegex", phrase('protocol.does-not-compile'));
    }
    $c.vocab("$path.requires", @(%p<requires> // []), @caps);
    my @steps = @(%p<steps> // []);
    $c.add("$path.steps", phrase('protocol.at-least-one-step')) unless @steps;
    for @steps.kv -> $j, %s { validate-step($c, "$path.steps[$j]", %s) }
}

#| Check a work-package.v1 document for shape.
sub validate-work-package(%w --> Problems) is export {
    my $c = Problems.new;
    $c.schema('schema', %w<schema>, SCHEMA-WORK-PACKAGE);
    check-package-envelope($c, %w);
    check-package-agent-and-workspace($c, %w);
    check-package-resources($c, %w);
    check-package-context-and-completion($c, %w);
    check-package-capabilities($c, %w);
    check-package-limits($c, %w<capabilities><limits> ~~ Associative ?? %w<capabilities><limits> !! {});
    for @(%w<authority><may> // []).kv -> $i, %g { $c.require("authority.may[$i].capability", %g<capability>) }
    check-package-approval($c, $_) with %w<approval>;
    $c;
}

#| Which package this is, who issued it and when, and what it refers to.
my sub check-package-envelope(Problems $c, %w) {
    $c.add('packageId', phrase('protocol.must-be-a-ulid'))
        if $c.require('packageId', %w<packageId>) and not is-ulid(%w<packageId>);
    $c.require('issuer.kind', %w<issuer><kind>);
    $c.require('issuer.id', %w<issuer><id>);
    $c.timestamp('issuedAt', %w<issuedAt>, True);
    $c.timestamp('expiresAt', %w<expiresAt>, False);
    $c.add('supersedesPackageId', phrase('protocol.must-be-a-ulid'))
        if %w<supersedesPackageId> ne '' and not is-ulid(%w<supersedesPackageId>);
    for @(%w<correlation><refs> // []).kv -> $i, %r {
        $c.require("correlation.refs[$i].kind", %r<kind>);
        $c.require("correlation.refs[$i].id", %r<id>);
    }
}

#| Who is asked, where it runs, where it works and what for.
my sub check-package-agent-and-workspace(Problems $c, %w) {
    if $c.require('agent.id', %w<agent><id>) {
        try parse-agent-id(%w<agent><id>);
        $c.add('agent.id', $!.message) if $!;
    }
    $c.add('agent.version', phrase('protocol.must-be-a-semantic-version'))
        if %w<agent><version> ne '' and not is-version(%w<agent><version>);
    $c.add('agent.digest', phrase('protocol.must-be-a-sha256-digest'))
        if %w<agent><digest> ne '' and not is-digest(%w<agent><digest>);
    $c.one-of('placement', %w<placement>, PLACEMENT-CLIENT, PLACEMENT-SERVER, PLACEMENT-EITHER);
    $c.one-of('workspace.kind', %w<workspace><kind>, 'git', 'none');
    $c.one-of('workspace.ownership', %w<workspace><ownership>, 'caller', 'runtime');
    $c.add('workspace.path', phrase('protocol.is-required-for-a-git-workspace'))
        if %w<workspace><kind> eq 'git' and %w<workspace><path> eq '';
    $c.require('objective', %w<objective>);
}

#| The other things it may be given: each named once, plainly.
my sub check-package-resources(Problems $c, %w) {
    my %named;
    for @(%w<resources> // []).kv -> $i, %r {
        my $n = (%r<name> // '').Str;
        $c.add("resources[$i].name", phrase('protocol.must-be-a-plain-resource-name'))
            unless $n ~~ / ^ <[a..z A..Z 0..9]> <[a..z A..Z 0..9 . _ -]> ** 0..63 $ /;
        $c.add("resources[$i].name", phrase('protocol.is-named-twice')) if %named{$n}++;
        $c.one-of("resources[$i].access", %r<access>, 'read', 'write') if (%r<access> // '') ne '';
        # an address says which repository, never how to get in
        $c.add("resources[$i].url", phrase('protocol.must-not-carry-credentials'))
            if carries-credentials(%r<url> // '');
    }
}

#| Does an address carry a way in: a name or password before its host, or
#| a token, key or password in its query?
my sub carries-credentials($url --> Bool) {
    so $url ~~ / ^ <[a..z A..Z]> <[a..z A..Z 0..9 + . -]>* '://' <-[/@]>* '@' /
        || $url ~~ / <[?&]> [ 'token' | 'access_token' | 'key' | 'password' ] '=' /;
}

my sub check-package-context-and-completion(Problems $c, %w) {
    for @(%w<context><attachments> // []).kv -> $i, %a { $c.require("context.attachments[$i].name", %a<name>) }
    unless %w<completion><conditions>.defined {
        $c.add('completion.conditions', phrase('protocol.is-required-though-it-may-be-empty'));
    }
    for @(%w<completion><conditions> // []).kv -> $i, $cond { $c.require("completion.conditions[$i]", $cond) }
    $c.one-of('completion.landing', %w<completion><landing>, 'commit', 'none') if %w<completion><landing> ne '';
    check-package-target($c, %w<completion>) if %w<completion><target>;
}

#| A target for a measure of the work: which way it goes, the line it
#| is to cross, the check that measures it and the bounds on trying.
#| Everything that decides the outcome is fixed here, before anything runs.
my sub check-package-target(Problems $c, %completion) {
    my %t = %completion<target>;
    my $at = 'completion.target';
    $c.require("$at.metric", %t<metric>);
    $c.one-of("$at.direction", ~%t<direction>, 'minimise', 'maximise');
    my @lines = %t<direction> eq 'maximise' ?? <gt ge> !! <lt le>;
    $c.one-of("$at.operator", ~%t<operator>, |@lines);
    $c.add("$at.condition", phrase('protocol.must-be-a-condition-index-from-one'))
        unless 0 <= %t<condition> <= @(%completion<conditions> // []).elems;
    $c.require("$at.baseline.revision", %t<baseline><revision>);
    $c.add("$at.baseline.tolerance", phrase('protocol.must-not-be-negative')) if %t<baseline><tolerance> < 0;
    check-how-a-target-is-measured($c, %t<measure>, @(%completion<checks> // []));
    $c.add("$at.stop.maxAttempts", phrase('protocol.must-be-at-least-one')) if %t<stop><maxAttempts> < 1;
    for <attemptsWithoutProgress minimumImprovement> -> $bound {
        $c.add("$at.stop.$bound", phrase('protocol.must-not-be-negative')) if %t<stop>{$bound} < 0;
    }
}

#| The measurement: one of the package's own checks, run a fixed number
#| of times, and one way of making its samples a single figure.
my sub check-how-a-target-is-measured(Problems $c, %measure, @checks) {
    my $at = 'completion.target.measure';
    my $names-a-command = so @checks.first({ .<name> eq %measure<check> and @(.<argv> // []) });
    $c.add("$at.check", phrase('protocol.must-name-a-check-with-a-command')) unless $names-a-command;
    $c.one-of("$at.statistic", ~%measure<statistic>, <median mean min max>) if %measure<statistic> ne '';
    for <warmups samples> -> $count {
        $c.add("$at.$count", phrase('protocol.must-not-be-negative')) if %measure{$count} < 0;
    }
}

#| What is granted, what may be passed on, and to whom.
my sub check-package-capabilities(Problems $c, %w) {
    unless %w<capabilities><granted>.defined {
        $c.add('capabilities.granted', phrase('protocol.is-required-though-it-may-be-empty'));
    }
    $c.vocab('capabilities.granted', @(%w<capabilities><granted> // []), capabilities());
    $c.vocab('capabilities.delegable', @(%w<capabilities><delegable> // []), capabilities());
    for @((%w<context> // {})<team> // []).kv -> $i, %t { $c.require("context.team[$i].agent", %t<agent>) }
}

my sub check-package-limits(Problems $c, %l) {
    $c.add('capabilities.limits.maxUsd', phrase('protocol.must-not-be-negative')) if (%l<maxUsd> // 0) < 0;
    $c.add('capabilities.limits.maxTurns', phrase('protocol.must-not-be-negative')) if (%l<maxTurns> // 0) < 0;
    $c.add('capabilities.limits.timeout', phrase('protocol.must-be-a-go-duration'))
        if (%l<timeout> // '') ne '' and not is-duration(%l<timeout>);
    $c.one-of('capabilities.limits.network', %l<network>, NETWORK-NONE, NETWORK-PROVIDER-ONLY, NETWORK-OPEN)
        if (%l<network> // '') ne '';
}

#| An approval names what was approved, by whom, and the exact parameters:
#| the hash it carries must be the hash of the parameters it carries.
my sub check-package-approval(Problems $c, %a) {
    $c.require('approval.proposalRef', %a<proposalRef>);
    $c.require('approval.approvalRef', %a<approvalRef>);
    $c.require('approval.approvedBy', %a<approvedBy>);
    $c.require('approval.action', %a<action>);
    check-params-hash($c, %a) if $c.require('approval.paramsHash', %a<paramsHash>);
    check-approved-proposal($c, %a, $_) with %a<proposal>;
}

#| The hash an approval carries is a digest, and the canonical hash of
#| the parameters it carries.
my sub check-params-hash(Problems $c, %a) {
    if not is-digest(%a<paramsHash>) {
        $c.add('approval.paramsHash', phrase('protocol.must-be-a-sha256-digest'));
    }
    elsif params-hash(%a<params>) ne %a<paramsHash> {
        $c.add('approval.paramsHash', phrase('protocol.not-the-hash-of-its-params'));
    }
}

#| The proposal an approval carries is sound, and is the one its parameters name.
my sub check-approved-proposal(Problems $c, %a, %p) {
    for validate-deployment-proposal(%p).list -> $pr {
        $c.add('approval.proposal.' ~ $pr.path, $pr.message);
    }
    my $want = (%a<params> // {})<proposalDigest>;
    if $want ~~ Str and $want ne '' and $want ne %p<proposalDigest> {
        $c.add('approval.proposal.proposalDigest', phrase('protocol.not-the-digest-the-approval-names'));
    }
}

#| Check a work-directive.v1 frame, including that its digest is the
#| digest of its own content.
sub validate-work-directive(%d --> Problems) is export {
    my $c = Problems.new;
    $c.schema('schema', %d<schema>, SCHEMA-WORK-DIRECTIVE);
    $c.require('directiveId', %d<directiveId>);
    $c.add('packageId', phrase('protocol.must-be-a-ulid'))
        if $c.require('packageId', %d<packageId>) and not is-ulid(%d<packageId>);
    $c.add('seq', phrase('protocol.must-be-a-positive-integer')) if %d<seq> < 1;
    $c.require('issuer.kind', %d<issuer><kind>);
    $c.require('issuer.id', %d<issuer><id>);
    $c.timestamp('issuedAt', %d<issuedAt>, True);
    $c.one-of('kind', %d<kind>, DIRECTIVE-CLARIFY, DIRECTIVE-STEER, DIRECTIVE-PAUSE, DIRECTIVE-RESUME, DIRECTIVE-STOP);
    $c.require('payload.text', %d<payload><text>) if is-in(%d<kind>, [DIRECTIVE-CLARIFY, DIRECTIVE-STEER]);
    if $c.require('digest', %d<digest>) {
        $c.add('digest', phrase('protocol.not-the-digest-of-the-directive')) if directive-digest(%d) ne %d<digest>;
    }
    $c;
}

#| Check a run-event.v1 frame.
sub validate-run-event(%e --> Problems) is export {
    my $c = Problems.new;
    $c.schema('schema', %e<schema>, SCHEMA-RUN-EVENT);
    $c.require('eventId', %e<eventId>);
    $c.require('packageId', %e<packageId>);
    $c.require('runId', %e<runId>);
    $c.add('seq', phrase('protocol.must-be-a-positive-integer')) if %e<seq> < 1;
    $c.timestamp('at', %e<at>, True);
    $c.require('kind', %e<kind>);
    $c;
}

#| Check a run-receipt.v1 document, including that its digest is the
#| digest of its own content and that conditions are present.
sub validate-run-receipt(%r --> Problems) is export {
    my $c = Problems.new;
    $c.schema('schema', %r<schema>, SCHEMA-RUN-RECEIPT);
    $c.require('receiptId', %r<receiptId>);
    $c.add('packageId', phrase('protocol.must-be-a-ulid'))
        if $c.require('packageId', %r<packageId>) and not is-ulid(%r<packageId>);
    $c.require('runId', %r<runId>);
    if $c.require('agent.id', %r<agent><id>) {
        try parse-agent-id(%r<agent><id>);
        $c.add('agent.id', $!.message) if $!;
    }
    my $not-a-digest = phrase('protocol.must-be-a-sha256-digest');
    $c.add('agent.digest', $not-a-digest) if %r<agent><digest> ne '' and not is-digest(%r<agent><digest>);
    $c.require('harness.adapter', %r<harness><adapter>);
    $c.add('packageDigest', $not-a-digest)
        if $c.require('packageDigest', %r<packageDigest>) and not is-digest(%r<packageDigest>);
    $c.add('conditionsDigest', $not-a-digest)
        if $c.require('conditionsDigest', %r<conditionsDigest>) and not is-digest(%r<conditionsDigest>);
    with %r<continues> -> %cn {
        $c.require('continues.runId', %cn<runId>);
        $c.require('continues.receiptId', %cn<receiptId>);
        $c.add('continues.receiptDigest', $not-a-digest)
            if $c.require('continues.receiptDigest', %cn<receiptDigest>) and not is-digest(%cn<receiptDigest>);
    }
    $c.timestamp('startedAt', %r<startedAt>, True);
    $c.timestamp('endedAt', %r<endedAt>, True);
    $c.one-of('status', %r<status>,
        STATUS-COMPLETED, STATUS-NO-CHANGE, STATUS-BLOCKED, STATUS-FAILED, STATUS-STOPPED, STATUS-DENIED);
    $c.add('conditions', phrase('protocol.is-required-though-it-may-be-empty')) unless %r<conditions>.defined;
    my @lists-missing = <received applied rejected>.grep({ not %r<directives>{$_}.defined });
    $c.add('directives', phrase('protocol.the-three-directive-lists-are-required')) if @lists-missing;
    check-receipt-ending($c, %r);
    $c.add('receiptDigest', phrase('protocol.not-the-digest-of-the-receipt'))
        if $c.require('receiptDigest', %r<receiptDigest>) and receipt-digest(%r) ne %r<receiptDigest>;
    check-receipt-plan($c, $_) with %r<plan>;
    check-receipt-signature($c, $_) with %r<signature>;
    $c;
}

#| A run that was denied says what denied it, and one that was stopped says what stopped it.
my sub check-receipt-ending(Problems $c, %r) {
    $c.add('denied', phrase('protocol.is-required-when-denied'))
        if %r<status> eq STATUS-DENIED and not %r<denied>.defined;
    $c.add('stop', phrase('protocol.is-required-when-stopped'))
        if %r<status> eq STATUS-STOPPED and not %r<stop>.defined;
}

#| A plan, when the run was pinned to one, names its harness and is under its own digest.
my sub check-receipt-plan(Problems $c, %p) {
    $c.schema('plan.schema', %p<schema>, 'execution-plan.v1');
    $c.require('plan.harness', %p<harness>);
    $c.add('plan.planDigest', phrase('protocol.must-be-a-sha256-digest'))
        if $c.require('plan.planDigest', %p<planDigest>) and not is-digest(%p<planDigest>);
    $c.add('plan.effort', phrase('protocol.must-be-an-effort'))
        if (%p<effort> // '') ne '' and (%p<effort> // '') ne 'low' | 'medium' | 'high' | 'xhigh' | 'max';
    $c.add('plan.tier', phrase('protocol.must-be-a-tier'))
        if (%p<tier> // '') ne '' and (%p<tier> // '') ne 'small' | 'medium' | 'large';
}

#| A signature, when there is one, has a shape; whether it verifies needs a
#| key, and is a separate question.
my sub check-receipt-signature(Problems $c, %s) {
    $c.require('signature.keyId', %s<keyId>);
    $c.add('signature.algorithm', phrase('protocol.must-be-ed25519'))
        if $c.require('signature.algorithm', %s<algorithm>) and %s<algorithm> ne 'ed25519';
    $c.require('signature.value', %s<value>);
}

#| Check a deployment-proposal.v1 document for shape and its own digest.
sub validate-deployment-proposal(%p --> Problems) is export {
    my $c = Problems.new;
    $c.schema('schema', %p<schema>, SCHEMA-DEPLOYMENT-PROPOSAL);
    $c.add('proposalId', phrase('protocol.must-be-a-ulid'))
        if $c.require('proposalId', %p<proposalId>) and not is-ulid(%p<proposalId>);
    $c.require('packageId', %p<packageId>);
    $c.require('agent.id', %p<agent><id>);
    $c.require('operation', %p<operation>);
    $c.one-of('status', %p<status>, 'planned', 'blocked');
    $c.require('observedAt', %p<observedAt>);
    if %p<status> eq 'planned' {
        $c.require('service', %p<service>);
        $c.require('target', %p<target>);
        my $sha = (%p<revision> // {})<sha>;
        $c.add('revision.sha', phrase('protocol.a-planned-proposal-binds-a-revision')) if $sha !~~ Str or $sha eq '';
        my $d = (%p<manifest> // {})<digest>;
        $c.add('manifest.digest', phrase('protocol.a-planned-proposal-binds-the-manifest'))
            if $d !~~ Str or $d eq '';
    }
    $c.add('unperformed', phrase('protocol.is-required-empty-when-all-was-checked')) unless %p<unperformed>.defined;
    $c.add('blockers', phrase('protocol.is-required')) unless %p<blockers>.defined;
    $c.add('proposalDigest', phrase('protocol.not-the-digest-of-the-proposal'))
        if proposal-digest(%p) ne %p<proposalDigest>;
    $c;
}

#| Route a document to the validator its schema names.  Loads it through
#| the matching shape first; a shape error is one problem.
sub validate-document(Any $data --> Problems) is export {
    my $schema = ($data ~~ Associative ?? $data<schema> !! '') // '';
    my ($shape, &validator) = do given $schema {
        when SCHEMA-AGENT-PACKAGE       { 'AgentManifest', &validate-agent-manifest }
        when SCHEMA-WORK-PACKAGE        { 'WorkPackage', &validate-work-package }
        when SCHEMA-WORK-DIRECTIVE      { 'WorkDirective', &validate-work-directive }
        when SCHEMA-RUN-EVENT           { 'RunEvent', &validate-run-event }
        when SCHEMA-RUN-RECEIPT         { 'RunReceipt', &validate-run-receipt }
        when SCHEMA-DEPLOYMENT-PROPOSAL { 'DeploymentProposal', &validate-deployment-proposal }
        default { protocol-error(phrase('protocol.unknown-schema', :$schema)) }
    };
    my $doc = try load($shape, $data);
    if $! { my $c = Problems.new; $c.add('document', $!.message); return $c }
    validator($doc);
}

# -------------------------------------------------------------- digests

#| The hash a caller computes over an approval's params and the runtime
#| recomputes: the digest of the canonical params object.  An absent
#| params object hashes as the empty object.
sub params-hash(Any $params --> Str) is export {
    digest-of($params.defined ?? %($params) !! {});
}

#| The digest a directive carries: over the canonical directive with its
#| own digest field cleared.
sub directive-digest(%d --> Str) is export {
    my %copy = %d;
    %copy<digest> = '';
    digest-doc('WorkDirective', %copy);
}

#| The digest a receipt carries: over the canonical receipt with its own
#| digest and signature cleared.
sub receipt-digest(%r --> Str) is export {
    my %copy = %r;
    %copy<receiptDigest> = '';
    %copy<signature>:delete;
    digest-doc('RunReceipt', %copy);
}

#| Over the canonical proposal with its own digest cleared: the value an
#| approval binds to, and the value a later execution recomputes.
sub proposal-digest(%p --> Str) is export {
    my %copy = %p;
    %copy<proposalDigest> = '';
    digest-doc('DeploymentProposal', %copy);
}

#| The digest of a WorkPackage as a document (the receipt prefers the
#| bytes as received; this is the fallback).
sub package-digest(%wp --> Str) is export { digest-doc('WorkPackage', %wp) }

#| The digest of the ordered completion conditions.
sub conditions-digest($conditions --> Str) is export {
    digest-of([ |@($conditions // []) ]);
}
