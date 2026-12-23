# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Trust;

#| Resolves agent names to configured, pinned packages and loads them
#| under the trust level the configuration grants.
#|
#| Everything here is administrator-managed in ~/.321/trust.json.  There
#| is no downloading, no installation and no online enrolment.
#|
#| Trust levels a loaded package can hold:
#|
#|   verified     a publisher pin whose digest matches and whose SIGNATURE
#|                verifies against one of the publisher's pinned keys
#|   development  a publisher pin with "trust": "development": digest must
#|                match, the signature is not required, and the package is
#|                labelled unsigned and administrator-pinned.  It is never
#|                reported as verified.
#|   local        an unsigned package with a local/<name> identity, pinned
#|                by path.  It has no publisher and claims none.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust::Digest;
use Do321::Skill::Format;
use Do321::Trust::Words;
use Do321::Words;

constant LEVEL-VERIFIED    is export = 'verified';
constant LEVEL-DEVELOPMENT is export = 'development';
constant LEVEL-LOCAL       is export = 'local';

constant MANIFEST-FILE is export = 'agent.json';

#| Reserved names an alias may never shadow.
constant RESERVED is export = <run agents whois packages trust doctor help version hooks hook harness iz4 status key receipt log completion tui start stop attach restart steer hold resume host value lessons outcome skills registry record models choose orchestration commands>;

class X::Do321::Trust is Exception is export {
    has Str $.message;
}

sub trust-error(Str $m) { X::Do321::Trust.new(message => $m).throw }

#| ~/.321/trust.json, or DO_321_TRUST.
sub default-trust-path(--> IO::Path) is export {
    return %*ENV<DO_321_TRUST>.IO if %*ENV<DO_321_TRUST>;
    $*HOME.add('.321').add('trust.json');
}

#| A name resolved to a configured package.
class Resolution is export {
    has AgentID $.id;
    has Str $.path;
    has Str $.level;
    has $.pin;          # the Pin document, for publisher packages
    has @.keys;         # the publisher's keys
    has Str $.alias = '';
}

#| trust.json, loaded and checked.
class Config is export {
    has %.doc;          # the TrustConfig document
    has Str $.path = '';

    method schema { %!doc<schema> }
    method publishers { %!doc<publishers> // {} }
    method local { %!doc<local> // {} }
    method aliases { %!doc<aliases> // {} }
    method policy { %!doc<policy> }

    method display-path(--> Str) { $!path eq '' ?? '~/.321/trust.json' !! $!path }

    #| Validate the configuration's internal consistency.
    method check() {
        trust-error(phrase('trust.trust-schema-must-be', schema => SCHEMA-TRUST-CONFIG))
            unless self.schema eq SCHEMA-TRUST-CONFIG;
        for self.publishers.sort(*.key) -> (:key($dom), :value(%p)) {
            self!check-publisher($dom, %p);
        }
        for self.local.sort(*.key) -> (:key($name), :value(%l)) {
            trust-error(phrase('trust.local-package-is-not-an-agent-name', :$name)) unless is-agent-name($name);
            trust-error(phrase('trust.local-package-needs-a-path', :$name)) if %l<path> eq '';
        }
        for @((self.policy // {})<standingApprovals> // []).kv -> $i, %sa {
            self!check-standing-approval($i, %sa);
        }
        for self.aliases.sort(*.key) -> (:key($alias), :value($target)) {
            trust-error(phrase('trust.alias-is-not-an-agent-name', :$alias)) unless is-agent-name($alias);
            trust-error(phrase('trust.alias-shadows-a-reserved-command', :$alias)) if is-in($alias, RESERVED);
            my $r = try self!find($target);
            trust-error(phrase('trust.alias-leads-nowhere', :$alias, :$target, why => $!.message)) if $!;
        }
        self;
    }

    #| One publisher: a domain, keys that each carry an id and a public
    #| key, and packages that are each pinned in full.
    method !check-publisher($dom, %p) {
        trust-error(phrase('trust.publisher-is-not-a-domain', :$dom)) unless is-domain($dom);
        for @(%p<keys> // []).kv -> $i, %k {
            trust-error(phrase('trust.publisher-key-needs-its-parts', :$dom, :$i))
                if %k<keyId> eq '' or %k<publicKey> eq '';
        }
        for (%p<packages> // {}).sort(*.key) -> (:key($name), :value(%pin)) {
            self!check-package-pin($dom, $name, %pin, %p);
        }
    }

    #| One package a publisher pins: an agent name, a whole pin, and a
    #| trust level the publisher's keys can stand behind.
    method !check-package-pin($dom, $name, %pin, %p) {
        trust-error(phrase('trust.pinned-package-is-not-an-agent-name', :$dom, :$name)) unless is-agent-name($name);
        trust-error(phrase('trust.pinned-package-needs-its-parts', :$dom, :$name))
            if %pin<path> eq '' or %pin<version> eq '' or %pin<digest> eq '';
        trust-error(phrase('trust.pinned-digest-must-be-sha256', :$dom, :$name)) unless is-digest(%pin<digest>);
        trust-error(phrase('trust.pinned-trust-must-be-a-level', :$dom, :$name))
            unless is-in(%pin<trust>, ['', LEVEL-VERIFIED, LEVEL-DEVELOPMENT]);
        my $is-to-be-verified = %pin<trust> eq '' || %pin<trust> eq LEVEL-VERIFIED;
        trust-error(phrase('trust.verified-pin-needs-publisher-keys', :$dom, :$name))
            if $is-to-be-verified and not @(%p<keys> // []);
    }

    #| One standing approval: a deploy, by a person named, to targets each
    #| written service@target.
    method !check-standing-approval($i, %sa) {
        trust-error(phrase('trust.standing-approval-must-be-a-deploy', :$i)) unless %sa<action> eq 'deploy';
        trust-error(phrase('trust.standing-approval-names-its-person', :$i))
            if (%sa<approvedBy> // '').trim eq '';
        trust-error(phrase('trust.standing-approval-lists-its-targets', :$i))
            unless @(%sa<targets> // []);
        for @(%sa<targets> // []) -> $t {
            trust-error(phrase('trust.standing-approval-target-is-misshapen', :$i, :$t))
                unless $t ~~ m:P5/^(\*|[a-z0-9][a-z0-9.-]*)@(\*|[a-z0-9][a-z0-9_-]*)$/;
        }
    }

    #| Turn what a person typed into a configured package: a canonical id
    #| with a slash is looked up directly; a bare name is looked up as an
    #| explicit alias, then as a local package.  Nothing is inferred from
    #| package contents.  Ambiguity or absence is an error that names the
    #| candidates and the canonical form.
    method resolve(Str $name --> Resolution) {
        return self!find($name) if $name.contains('/');
        trust-error(phrase('trust.not-an-agent-name-or-canonical-id', :$name)) unless is-agent-name($name);
        if self.aliases{$name}:exists {
            return self!as-alias(self!find(self.aliases{$name}), $name);
        }
        my @candidates;
        @candidates.push(LOCAL-DOMAIN ~ "/$name") if self.local{$name}:exists;
        for self.publishers.sort(*.key) -> (:key($dom), :value(%p)) {
            @candidates.push("$dom/$name") if (%p<packages> // {}){$name}:exists;
        }
        @candidates .= sort;
        given @candidates.elems {
            when 0 {
                trust-error(phrase('trust.no-agent-of-that-name-is-configured',
                    :$name, trust-file => self.display-path));
            }
            when 1 {
                return self!find(@candidates[0]) if @candidates[0].starts-with(LOCAL-DOMAIN ~ '/');
                trust-error(phrase('trust.name-is-not-an-alias', :$name, candidate => @candidates[0]));
            }
            default {
                trust-error(phrase('trust.name-is-ambiguous', :$name, candidates => @candidates.join(', ')));
            }
        }
    }

    #| The same resolution, reached by an alias a person chose.
    method !as-alias(Resolution $r, Str $alias --> Resolution) {
        Resolution.new(
            :id($r.id),
            :path($r.path),
            :level($r.level),
            :pin($r.pin),
            :keys($r.keys),
            :$alias,
        );
    }

    method !find(Str $canonical --> Resolution) {
        my $id = try parse-agent-id($canonical);
        trust-error($!.message) if $!;
        if $id.is-local {
            trust-error(phrase('trust.no-such-local-package', name => $id.name)) unless self.local{$id.name}:exists;
            return Resolution.new(:$id, :path(self.local{$id.name}<path>), :level(LEVEL-LOCAL));
        }
        trust-error(phrase('trust.publisher-is-not-configured', domain => $id.domain))
            unless self.publishers{$id.domain}:exists;
        my %p = self.publishers{$id.domain};
        trust-error(phrase('trust.publisher-has-no-such-package', domain => $id.domain, name => $id.name))
            unless (%p<packages> // {}){$id.name}:exists;
        my %pin = %p<packages>{$id.name};
        my $level = %pin<trust> eq LEVEL-DEVELOPMENT ?? LEVEL-DEVELOPMENT !! LEVEL-VERIFIED;
        Resolution.new(:$id, :path(%pin<path>), :$level, :pin(%pin), :keys(@(%p<keys> // [])));
    }

    #| Every configured package identity, sorted, with its trust level.
    method configured(--> List) {
        my @out;
        for self.local.kv -> $name, %l {
            my $id = AgentID.new(:domain(LOCAL-DOMAIN), :$name);
            @out.push(Resolution.new(:$id, :path(%l<path>), :level(LEVEL-LOCAL)));
        }
        for self.publishers.kv -> $dom, %p {
            @out.append(self!packages-of($dom, %p));
        }
        @out = @out.sort(*.id.Str);
        my %alias-of = self.aliases.kv.map(-> $a, $t { $t => $a });
        @out.map({
            %alias-of{.id.Str}:exists ?? self!as-alias($_, %alias-of{.id.Str}) !! $_
        }).List;
    }

    #| The packages one publisher pins, each at the level its pin grants.
    method !packages-of($dom, %p --> List) {
        my @out;
        for (%p<packages> // {}).kv -> $name, %pin {
            my $level = %pin<trust> eq LEVEL-DEVELOPMENT ?? LEVEL-DEVELOPMENT !! LEVEL-VERIFIED;
            my $id = AgentID.new(:domain($dom), :$name);
            @out.push(Resolution.new(:$id, :path(%pin<path>), :$level, :pin(%pin), :keys(@(%p<keys> // []))));
        }
        @out.List;
    }
}

#| Read and check a trust file.  A missing file yields an empty
#| configuration, so path-based local packages still work.
sub load-trust(IO() $path --> Config) is export {
    return Config.new(:doc(doc('TrustConfig', schema => SCHEMA-TRUST-CONFIG)), :path($path.Str)) unless $path.e;
    my $data = try parse-json($path.slurp);
    trust-error(phrase('trust.in-the-trust-file', path => $path.Str, why => $!.message)) if $!;
    my $docd = try load('TrustConfig', $data);
    trust-error(phrase('trust.in-the-trust-file', path => $path.Str, why => $!.message)) if $!;
    my $c = Config.new(:doc($docd), :path($path.Str));
    try $c.check;
    trust-error(phrase('trust.in-the-trust-file', path => $path.Str, why => $!.message)) if $!;
    $c;
}

#| A configuration built in code (tests): checked before use.
sub trust-config(%fields --> Config) is export {
    Config.new(:doc(load('TrustConfig', %fields)));
}

# ---------------------------------------------------------------- loading

#| A package the runtime may execute, with the trust it holds.
class Loaded is export {
    has %.manifest;
    has Str $.root;
    has Str $.digest;
    has Str $.level;
    has Bool $.verified = False;     # true only for a verifying signature under a pinned key
    has Str $.label = '';            # what to show a person about this package's trust
    has @.warnings;
    has %.prompts;

    method id(--> Str) { %!manifest<id> }

    #| The concatenated prompt files in manifest order.
    method prompt(--> Str) {
        %!manifest<prompts>.map({ %!prompts{$_}.trim }).join("\n\n");
    }

    #| An output schema the package lists, by its file: never another file.
    method output-schema-file(Str $rel --> Str) {
        my @listed = %!manifest<outputSchemas><default>, |(%!manifest<outputSchemas><byProcedure> // {}).values;
        die phrase('trust.not-an-output-schema-it-lists', :$rel, id => self.id) unless $rel eq any(@listed);
        read-inside($!root, $rel);
    }

    #| The default output schema, or the one named for a procedure.
    method output-schema(Str $procedure = '' --> Str) {
        my $file = %!manifest<outputSchemas><default>;
        if $procedure ne '' and ((%!manifest<outputSchemas><byProcedure> // {}){$procedure}:exists) {
            $file = %!manifest<outputSchemas><byProcedure>{$procedure};
        }
        read-inside($!root, $file);
    }

    #| What the skills the package ships say they are for, in order.
    method skill-notes(--> List) {
        @(%!manifest<skills> // []).map({ skill-note($!root, $_) }).List;
    }

    #| The skills the package ships that apply on a harness, in manifest
    #| order, each as (name, words).  A skill says which harnesses it is
    #| for in its frontmatter, `metadata: harness:`, as their names with
    #| commas or spaces between; a skill that names none is for every
    #| harness.  The words are read as text and never run.
    method skills-for(Str $harness --> List) {
        @(%!manifest<skills> // []).map(-> $rel {
            my $text = read-inside($!root, $rel);
            my ($front) = parse-frontmatter($text);
            my ($, $body) = split-skill-md($text);
            my $meta = ($front // {})<metadata>;
            my @on = ($meta ~~ Associative ?? ($meta<harness> // '').Str !! '').split(/ <[,\s]>+ /, :skip-empty);
            next if @on and not @on.first(* eq $harness).defined;
            %( name => skill-note($!root, $rel)<name>, words => ($body // $text).trim );
        }).List;
    }

    #| The agent's own IZ4, word for word, if the package carries one at
    #| its root; Str otherwise.  It is inside the package, so the digest
    #| the package was loaded under covers it.  Read as text, never run.
    method iz4(--> Str) {
        return Str unless $!root.IO.add('IZ4').f;
        read-inside($!root, 'IZ4');
    }

    #| The agent's own configuration of execution curation, as text, if
    #| the package ships one; Str otherwise.  It is read, never run.
    method curation(--> Str) {
        my $file = (%!manifest<curation> // '').Str;
        return Str if $file eq '';
        read-inside($!root, $file);
    }

    #| Adapter-specific tuning, if the package ships one; Str otherwise.
    method overlay(Str $adapter --> Str) {
        my %o = %!manifest<harness><overlays> // {};
        return Str unless %o{$adapter}:exists;
        read-inside($!root, %o{$adapter});
    }
}

#| One skill, as a person reads it: its name and what it is for, taken
#| from the front matter the file carries, or from the file's own
#| directory and first line of prose where it carries none.  The words
#| are the package's own; the file is read as text and never run
#| (loading-executes-nothing.cli.321.do).
sub skill-note(Str $root, Str $rel --> Hash) is export {
    my $text = read-inside($root, $rel);
    my %front = front-matter-fields($text);
    my $name = (%front<name> // '').trim;
    $name = $rel.IO.parent.basename if $name eq '' or $name eq '.';
    $name = $rel.IO.basename if $name eq '' or $name eq '.';
    my $what = (%front<description> // '').trim;
    if $what eq '' {
        my $body = $text.subst(/ ^ '---' \h* \n .*? \n '---' \h* \n /, '');
        $what = ($body.lines.first({ .trim ne '' && !.trim.starts-with('#') }) // '').trim;
    }
    %( name => $name, what => $what );
}

#| The simple `key: value` lines of a file's front matter, keys in lower
#| case; empty when the file opens with none.
my sub front-matter-fields(Str $text --> Hash) {
    my %front;
    return %front unless $text ~~ / ^ '---' \h* \n $<block>=[.*?] \n '---' \h* [\n | $] /;
    for (~$<block>).lines -> $l {
        next unless $l ~~ / ^ $<key>=[<[a..zA..Z]> <[\w \-]>*] \h* ':' \h* $<value>=[.*] $ /;
        %front{(~$<key>).lc} = (~$<value>).trim;
    }
    %front;
}

#| Parse and validate agent.json without loading anything else.
sub read-manifest(IO() $root --> Hash) is export {
    my $f = $root.add(MANIFEST-FILE);
    trust-error(phrase('trust.no-manifest-file-at', file => $f.Str)) unless $f.f;
    my $data = try parse-json($f.slurp);
    trust-error("{MANIFEST-FILE}: {$!.message}") if $!;
    my $m = try load('AgentManifest', $data);
    trust-error("{MANIFEST-FILE}: {$!.message}") if $!;
    my $ps = validate-agent-manifest($m);
    trust-error($ps.Str) if $ps;
    $m;
}

#| Read a file by safe relative path and refuse anything that would land
#| outside root, including through a symlink.
sub read-inside(IO() $root, Str $rel --> Str) is export {
    trust-error(phrase('trust.not-a-safe-relative-path', :$rel)) unless safe-rel-path($rel);
    my $abs = $root.absolute.IO;
    my $full = $abs.add($rel);
    trust-error(phrase('trust.package-file-is-missing', :$rel)) unless $full.e;
    my $resolved = try $full.resolve;
    trust-error(phrase('trust.package-file-would-not-resolve', :$rel, why => $!.message)) if $!;
    my $root-resolved = $abs.resolve;
    trust-error(phrase('trust.package-file-escapes-the-root', :$rel)) unless within($resolved, $root-resolved);
    trust-error(phrase('trust.package-file-is-not-regular', :$rel)) if not $full.f or $full.l;
    $full.slurp;
}

sub check-references(IO::Path $root, %m) {
    my @refs = |@(%m<prompts> // []), |@(%m<skills> // []), |@(%m<evaluations> // []), %m<outputSchemas><default>,
        |(%m<outputSchemas><byProcedure> // {}).values, |(%m<harness><overlays> // {}).values,
        |((%m<curation> // '') ne '' ?? (%m<curation>,) !! ());
    read-inside($root, $_) for @refs;
}

#| Check a package directory as a package: manifest shape, every
#| referenced file present and inside the root, DIGEST matching the
#| content.  Returns (manifest, digest).  Does not consult trust.
sub validate-package(IO() $root --> List) is export {
    my $m = read-manifest($root);
    check-references($root, $m);
    my $d = verify-digest($root);
    ($m, $d);
}

sub load-prompts(IO::Path $root, %m --> Hash) {
    my %p;
    %p{$_} = read-inside($root, $_) for @(%m<prompts> // []);
    %p;
}

sub verify-against-keys(Str $d, %sig, @keys) {
    for @keys -> %k {
        next unless %k<keyId> eq %sig<keyId>;
        my $pub = try parse-public-key(%k<publicKey>);
        trust-error(phrase('trust.pinned-key-is-unusable', key-id => %k<keyId>, why => $!.message)) if $!;
        verify-signature($d, %sig, $pub);
        return;
    }
    trust-error(phrase('trust.signed-by-a-key-not-pinned', key-id => %sig<keyId>));
}

#| Load a resolved package under its trust level.  It never rewrites the
#| manifest's identity: a manifest whose id disagrees with the
#| configuration is an error, as is a domain-claiming manifest pinned as
#| a local package.
sub load-resolved(Resolution $r --> Loaded) is export {
    my ($m, $computed) = try validate-package($r.path.IO);
    if $! {
        trust-error(phrase('trust.pinned-package-is-unsound',
            id => $r.id, path => $r.path,
            why => $!.message));
    }
    refuse-a-different-id($r, $m);
    my ($label, $verified, @warnings) = '', False;
    given $r.level {
        when LEVEL-LOCAL { $label = phrase('trust.local-unsigned-not-published') }
        when LEVEL-DEVELOPMENT {
            check-against-the-pin($r, $m, $computed);
            $label = phrase('trust.unsigned-development-package', domain => $r.id.domain);
            @warnings.push(phrase('trust.development-pin-proves-nothing'));
        }
        when LEVEL-VERIFIED {
            check-against-the-pin($r, $m, $computed);
            trust-error(phrase('trust.verified-pin-has-no-signature', id => $r.id))
                unless $r.path.IO.add(SIGNATURE-FILE).f;
            my %sig = (try read-signature-file($r.path.IO)) // %();
            trust-error(phrase('trust.about-the-package', id => $r.id, why => $!.message)) if $!;
            try verify-against-keys($computed, %sig, $r.keys);
            trust-error(phrase('trust.about-the-package', id => $r.id, why => $!.message)) if $!;
            $verified = True;
            $label = phrase('trust.verified-against-pinned-key', domain => $r.id.domain, key-id => %sig<keyId>);
        }
        default { trust-error(phrase('trust.unknown-trust-level', id => $r.id, level => $r.level)) }
    }
    Loaded.new(
        :manifest($m),
        :root($r.path),
        :digest($computed),
        :level($r.level),
        :$verified,
        :$label,
        :@warnings,
        :prompts(load-prompts($r.path.IO, $m)),
    );
}

#| A manifest must claim the identity it is configured under; one that
#| claims a publisher while pinned as local is told where it belongs.
my sub refuse-a-different-id(Resolution $r, $m) {
    return if $m<id> eq $r.id.Str;
    trust-error(declares-a-publisher-but-is-pinned-local($r.path, $m<id>, $r.id))
        if $r.level eq LEVEL-LOCAL;
    trust-error(phrase('trust.declares-another-id',
        path => $r.path, declared => $m<id>,
        id => $r.id));
}

#| A publisher's package must be the content and the version it was
#| pinned at.
my sub check-against-the-pin(Resolution $r, $m, Str $computed) {
    trust-error(phrase('trust.content-is-not-the-pinned-digest', id => $r.id, pinned => $r.pin<digest>, :$computed))
        if $r.pin<digest> ne $computed;
    if $r.pin<version> ne $m<version> {
        trust-error(phrase('trust.manifest-is-not-the-pinned-version',
            id => $r.id, pinned => $r.pin<version>,
            says => $m<version>));
    }
}

#| Load an unsigned package straight from a directory with no trust
#| configuration at all.  Only a local/<name> identity is accepted this
#| way; a manifest claiming a publisher domain must go through a pin.
sub load-path(IO() $root --> Loaded) is export {
    my ($m, $computed) = try validate-package($root);
    trust-error(phrase('trust.package-by-path-is-unsound', root => $root.Str, why => $!.message)) if $!;
    my $id = try parse-agent-id($m<id>);
    trust-error($!.message) if $!;
    trust-error(phrase('trust.path-may-only-load-a-local-package', root => $root.Str, domain => $id.domain))
        unless $id.is-local;
    Loaded.new(
        :manifest($m),
        :root($root.Str),
        :digest($computed),
        :level(LEVEL-LOCAL),
        :label(phrase('trust.local-by-path-unsigned-not-published')),
        :prompts(load-prompts($root, $m)),
    );
}
