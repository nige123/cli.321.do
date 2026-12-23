# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Skill::Promote;

use Do321::JSON;
use Do321::Run::Dir;
use Do321::Learn;
use Do321::Registry;
use Do321::Skill::Format;
use Do321::Skill::Bundle;
use Do321::Clock;
use Do321::Settings;
use Do321::Skill::Promote::Words;
use Do321::Words;

#| A person's own skills.  A lesson is one piece of advice a repository's
#| runs have tried; a skill is know-how a person wrote, under a name, with
#| versions, that they can give to any run (`--skill`), mark for every run
#| they start, and share at the registry.  A person makes one in their own
#| words from a file, or from the kept lessons of the repository they are
#| in: a lesson still on trial has not been borne out, and a reverted one
#| was found wanting.  Words that carry a path, an address or a secret are
#| refused when the skill is made from lessons and again when it is
#| published, since a skill is made to be read elsewhere.  The lessons stay
#| where they are and are still told there; each says which skill it is in.
#|
#| A skill made here is this machine's, kept as `mine/NAME`, until a person
#| publishes it: then the registry keeps it PRIVATE to their account, as a
#| new version each time it changes.  Making it public is a person's act on
#| the registry's site, never this program's.

class X::Do321::Skill::Promote is Exception is export { has Str $.message }
my sub fail-with(Str $m) { X::Do321::Skill::Promote.new(message => $m).throw }

constant LOCAL-PUBLISHER is export = 'mine';

#| A skill's name: the open Agent Skills rule (agentskills.io/specification:
#| lowercase letters, digits and hyphens, never starting or ending with a
#| hyphen, never two together) within the registry's 2 to 48 characters.
sub skill-name-ok(Str $n --> Bool) is export {
    so $n ~~ / ^ <[a..z 0..9]> <[a..z 0..9 -]> ** 0..46 <[a..z 0..9]> $ / && !$n.contains('--')
}

#| The standard frontmatter for a skill, from its name and description.
sub skill-frontmatter(Str $name, Str $description --> Str) is export {
    my $d = $description.subst(/\s+/, ' ', :g).trim;
    my $quoted = '"' ~ $d.subst('\\', '\\\\', :g).subst('"', '\\"', :g) ~ '"';
    ('---', "name: $name", 'description: ' ~ $quoted, '---').join("\n") ~ "\n";
}

#| What is wrong with a skill against the open format, as Do321::Skill::Format
#| finds it: an installed skill by its id, or a folder.  Empty when valid.
sub check-skill(IO::Path $home, Str $what --> List) is export {
    my %l = check-skill-layers($home, $what);
    (|@(%l<format> // []), |@(%l<bundle> // [])).List;
}

#| What a check of a skill finds, layer by layer, as it goes (see
#| check-skill-layers).  The files it read are kept, to look in for
#| warnings; nothing in them is run.
my class SkillCheck {
    has @!format;
    has @!bundle;
    has @!warnings;
    has @!files;

    #| A folder a person points at.  One that holds only a lower-case
    #| skill.md is checked against the format alone.
    method read-folder(IO::Path $dir) {
        if $dir.d and not $dir.add('SKILL.md').e and $dir.add('skill.md').e {
            @!format = folder-problems($dir);
            return;
        }
        my ($files, $problems) = read-bundle-folder($dir);
        @!files = @$files;
        my @fmt = $dir.d && $dir.add('SKILL.md').f
            ?? skill-problems($dir.add('SKILL.md').slurp, folder => $dir.basename) !! ();
        @!format = @fmt;
        @!bundle = @$problems.grep({ $_ ∉ @fmt });
    }

    #| A skill kept on this machine, by its id: its words against the
    #| format, and, where it is kept as a bundle, the copy against the
    #| release.  Only a copy that is still the release is read.
    method read-kept(IO::Path $home, Str $what) {
        my $m = installed-skill($home, $what);
        fail-with(phrase('skills.promote.not-a-skill-here-nor-a-folder', :$what)) without $m;
        @!format = skill-problems(skill-text($home, $what), folder => ($m<name> // $what.split('/')[1]).Str);
        return if ($m<bundleDigest> // '') eq '';
        @!bundle = installed-bundle-problems($home, $what, $m<version>.Str);
        return if @!bundle;
        my $man = installed-manifest($home, $what, $m<version>.Str);
        @!files = @($man<files>).map({
            %(
                path       => .<path>,
                executable => .<executable>,
                bytes      => bundle-file($home, $what, $m<version>.Str, .<path>.Str),
            )
        });
    }

    #| Things a person should look at, in every file read that is text.
    method look-for-warnings() {
        for @!files.grep({ .<bytes> ~~ Blob }) -> $f {
            self!look-in($f);
        }
    }
    method !look-in($f) {
        my $p = $f<path>;
        @!warnings.push(phrase('skills.promote.is-a-script-nothing-ran', :$p))
            if file-role($p) eq 'script' or $f<executable>;
        my $text = try $f<bytes>.decode('utf-8');
        return if $! or not $text.defined;
        @!warnings.push("$p: $_") for private-in($text);
        @!warnings.push(phrase('skills.promote.fetches-something-and-runs-it', :$p))
            if $text ~~ / [ 'curl' | 'wget' ] \N* '|' \s* [ 'sudo' \s+ ]? [ 'ba' | 'z' ]? 'sh' /;
        @!warnings.push(phrase('skills.promote.tells-its-reader-to-set-aside', :$p))
            if $text ~~ m:i/ 'ignore' \s+ [ 'all' \s+ ]? [ 'previous' | 'prior' | 'above' ] \s+ 'instructions' /;
    }

    method layers(--> Hash) {
        %(
            format   => @!format.List,
            bundle   => @!bundle.List,
            warnings => @!warnings.unique.List,
        );
    }
}

#| The same check with its findings kept apart, since they are different
#| claims: `format` is the open format's own rules for SKILL.md; `bundle`
#| is whether the folder is one a release can be made of (paths, links,
#| sizes) or, for a skill kept here, whether the copy is still the
#| release; `warnings` are things a person should look at and no proof of
#| anything: a warning does not make a skill invalid, and no warning does
#| not make one safe.  Nothing in the skill is run to find any of them.
sub check-skill-layers(IO::Path $home, Str $what --> Hash) is export {
    my $check = SkillCheck.new;
    if $what.IO.d or not skill-id-ok($what) { $check.read-folder($what.IO) }
    else                                 { $check.read-kept($home, $what) }
    $check.look-for-warnings;
    $check.layers;
}

#| Write a skill out as the Agent Skills folder that was released,
#| DIR/NAME/..., for any harness that reads the open format.  Returns its
#| SKILL.md.
sub export-skill(IO::Path $home, Str $id, IO::Path $to --> IO::Path) is export {
    my $m = installed-skill($home, $id);
    fail-with(phrase('skills.promote.not-a-skill-on-this-machine', :$id)) without $m;
    my $dir = try export-bundle($home, $id, $m<version>.Str, $to);
    fail-with($!.message) if $!;
    $dir.add('SKILL.md');
}

#| The text of a skill made of lessons, in the standard skill format: a
#| SKILL.md whose YAML frontmatter carries `name` and `description` (what
#| it is for and when to use it, which is what an agent reads to decide),
#| then a markdown body: one line a lesson, with its when and because where
#| it has them, and where it came from.  Deterministic, so the same lessons
#| make the same text.
sub skill-text-from(Str $name, Str $description, @lessons --> Str) is export {
    my $desc = $description.subst(/\s+/, ' ', :g).trim;
    my @l = skill-frontmatter($name, $desc).chomp, '',
        "# $name", '', $desc, '',
        phrase('skills.promote.what-was-learnt-and-its-limits'), '';
    for @lessons -> %l {
        my $line = '- ' ~ ((%l<when> // '') ne ''
            ?? phrase('skills.promote.when-the-lesson-applies', condition => %l<when>)
            !! '')
            ~ %l<text>.Str.trim;
        $line ~= phrase('skills.promote.because-the-lesson-says', because => %l<because>) if (%l<because> // '') ne '';
        @l.push: $line;
    }
    @l.push: '', phrase('skills.promote.made-from-the-lessons', ids => (@lessons.map(*<id>).List).join(', '));
    @l.join("\n") ~ "\n";
}

#| Keep words as (the next version of) the skill `mine/NAME`.
#| Returns (meta, 'installed' | 'updated' | 'unchanged').
my sub keep-own(IO::Path $home, Str $name, Str $text, Str $desc, Str $purpose, %provenance, Str $source,
                :@files --> List) {
    my $id = LOCAL-PUBLISHER ~ "/$name";
    my $was = installed-skill($home, $id);
    my $digest = text-digest($text);
    # a skill made here is a whole folder too: the one file, or the folder given
    my @f = @files ?? @files !! only-skill-md($text);
    my %needs = skill-needs(Nil, $text);
    my sub manifest(Str $v) {
        build-manifest(
            id         => $id,
            version    => $v,
            files      => @f,
            needs      => %needs,
            provenance => %( publisher => LOCAL-PUBLISHER ),
        );
    }
    return ($was.Hash, 'unchanged') if is-still-kept($home, $id, $was, $digest, $desc, $text, &manifest);
    my $version = ($was ~~ Associative ?? (($was<version> // '0').Int + 1) !! 1).Str;
    my %m = manifest($version);
    install-bundle($home, %m, %( @f.map({ .<path> => .<bytes> }) ));
    install-skill-doc($home, %(
        id           => $id,
        name         => $name,
        publisher    => LOCAL-PUBLISHER,
        version      => $version,
        digest       => $digest,
        instructions => $text,
        description  => $desc,
        purpose      => $purpose,
        harnesses    => [],
        requires     => [ |%needs<requires> ],
        sharing      => 'private',
        provenance   => %( |%provenance, madeAt => now-to-the-second() ),
    ), :$source, bundle-digest => %m<bundleDigest>);
}

#| A skill made from words alone: a folder of one file, SKILL.md.
my sub only-skill-md(Str $text --> List) {
    (%(
        path       => 'SKILL.md',
        bytes      => $text.encode('utf-8'),
        executable => False,
    ),);
}

#| Whether the skill kept as $id is still exactly this one.  Unchanged
#| only when the words on disk are still these (a copy altered by hand is
#| made again) and its files are the files this would make.
my sub is-still-kept(IO::Path $home, Str $id, $was, Str $digest, Str $desc, Str $text, &manifest --> Bool) {
    return False unless $was ~~ Associative && ($was<digest> // '') eq $digest
        && ($was<description> // '') eq $desc && (try skill-text($home, $id)) eq $text;
    my sub lines($m) { @($m<files>).map({ "{.<path>} {.<digest>} {so .<executable>}" }).join("\n") }
    my $v = ($was<version> // '').Str;
    my $have = installed-manifest($home, $id, $v);
    so $have && lines($have) eq lines(manifest($v)) && !installed-bundle-problems($home, $id, $v);
}

#| Make (or make the next version of) skill `mine/NAME` from kept lessons
#| of a place.  Returns (meta, 'installed' | 'updated' | 'unchanged').
#|
#| A skill made of lessons is one of two things, and says which:
#|   shared   a person's own words for a wider audience: the lessons are
#|            read for what shows somebody's machine or account, and the
#|            person who made it is named.  That act is the only way a
#|            lesson's words leave its scope.
#|   private  confidential to the scope its lessons belong to, as they
#|            are: it may say what is proprietary there, it is given only
#|            to runs that scope allows, and it is never published.
#| Lessons of a knowledge store make a private skill unless a person says
#| shared; a repository's make a shared one unless a person says private.
sub skill-from-lessons(IO::Path $home, Str $place, Str $name, @ids, Str :$description = '', :%policy,
                       Str :$sharing = '', Str :$by = '' --> List) is export {
    fail-with(phrase('skills.promote.private-or-shared-not', :$sharing))
        unless $sharing eq '' | 'private' | 'shared';
    fail-with(phrase('skills.promote.not-a-skill-name', :$name)) unless skill-name-ok($name);
    fail-with(phrase('skills.promote.name-the-lessons-that-make-it')) unless @ids;
    fail-with(phrase('skills.promote.no-lessons-here-to-make-a-skill-of')) if $place eq '';
    my @ls = kept-lessons-called(@ids, $place, %policy);
    my @owners = @ls.map({ (.<owner> // '').Str }).unique;
    my $private = $sharing eq 'private' || ($sharing eq '' && @owners.first(* ne '').defined);
    if $private and @owners > 1 {
        fail-with(phrase('skills.promote.private-skill-has-one-scope',
            scopes => (@owners.map({ $_ eq '' ?? place-name($place) !! $_ }).List).join(', ')));
    }
    refuse-what-shows-somebody(@ls) unless $private;
    my @agents = @ls.map({ ((.<scope> // {})<agent> // '').Str }).grep(* ne '').unique;
    my $desc = description-of(@ls, @agents, $description);
    fail-with(phrase('skills.promote.description-is-too-long-for-the-registry')) if $desc.chars > 300;
    my $text = skill-text-from($name, $desc, @ls);
    my @problems = skill-problems($text, folder => $name);
    fail-with(phrase('skills.promote.skill-made-would-not-meet-the-format', problems => @problems.join('; ')))
        if @problems;
    my $purpose = made-from-lessons-kept-by-the-runs(@ls.elems);
    my %provenance = lessons-provenance(@ls, @agents, @owners, $place, $by, $private);
    my ($meta, $what) = keep-own($home, $name, $text, $desc, $purpose, %provenance, 'lessons');
    mark-in-skill($_, $meta<id>.Str) for @ls;
    ($meta, $what);
}

#| Where a skill made of lessons came from, and, for a private one, the
#| one scope it is confidential to.
my sub lessons-provenance(@ls, @agents, @owners, Str $place, Str $by, $private --> Hash) {
    my %p =
        from    => 'lessons',
        lessons => @ls.map(*<id>).Array,
        agents  => @agents.Array;
    %p<madeBy> = $by if $by ne '';
    return %( |%p, sharedFrom => @owners.map({ $_ eq '' ?? place-name($place) !! $_ }).Array ) unless $private;
    my $owner = @owners[0];
    %(
        |%p,
        confidential => True,
        owner        => ($owner ne '' ?? $owner !! place-name($place)),
        scope        => ($owner ne '' ?? %( store => $owner ) !! %( place => $place )),
    );
}

#| The lessons named, each one in reach of this place and kept: a lesson
#| on trial or reverted is not advice to make a skill of.
my sub kept-lessons-called(@ids, Str $place, %policy --> List) {
    my @ls;
    for @ids.unique -> $id {
        my $l = lessons-in-reach($place, %policy).first({ (.<id> // '') eq $id });
        fail-with(phrase('skills.promote.no-lesson-here-is-called', :$id)) without $l;
        my $state = ($l<state> // '').Str;
        fail-with(phrase('skills.promote.lesson-is-on-trial', :$id)) if $state eq 'trial';
        fail-with(phrase('skills.promote.lesson-was-reverted', :$id)) unless $state eq 'kept';
        @ls.push($l.Hash);
    }
    @ls.List;
}

#| A skill that may be shared holds nothing that shows somebody's machine
#| or account: a lesson that does is refused, with what was found.
my sub refuse-what-shows-somebody(@ls) {
    for @ls -> $l {
        my @why = private-in($l<text>.Str);
        fail-with(phrase('skills.promote.lesson-cannot-go-into-a-shared-skill', id => $l<id>, why => @why.join('; ')))
            if @why;
    }
}

#| What it is and when to use it, as the format asks of a description:
#| the person's own words where they gave some.
my sub description-of(@ls, @agents, Str $description --> Str) {
    my $who = who-the-lessons-are-about(@agents);
    my $made = phrase('skills.promote.how-the-agent-works.one-is-a-lesson',
        :$who, lessons => @ls.elems, n => @ls.elems);
    ($description ne '' ?? $description !! $made).subst(/\s+/, ' ', :g).trim;
}

#| Make (or make the next version of) skill `mine/NAME` from a SKILL.md a
#| person wrote, in the open format and naming itself NAME.  The words are
#| kept as written.  Returns (meta, 'installed' | 'updated' | 'unchanged').
sub skill-from-file(IO::Path $home, Str $name, IO::Path $file --> List) is export {
    fail-with(phrase('skills.promote.not-a-skill-name', :$name)) unless skill-name-ok($name);
    return skill-from-folder($home, $name, $file) if $file.d;
    fail-with(phrase('skills.promote.there-is-no-file-at', :$file)) unless $file.f;
    my $text = $file.slurp;
    my @problems = skill-problems($text, folder => $name);
    fail-with(phrase('skills.promote.does-not-meet-the-open-skill-format', :$file, problems => @problems.join('; ')))
        if @problems;
    my ($h) = parse-frontmatter($text);
    my $desc = ($h<description> // '').Str.subst(/\s+/, ' ', :g).trim;
    fail-with(phrase('skills.promote.description-is-too-long-for-the-registry')) if $desc.chars > 300;
    keep-own($home, $name, $text, $desc, '', %( from => 'person' ), 'person');
}

#| Make (or make the next version of) skill `mine/NAME` from a whole
#| folder a person wrote: SKILL.md and what stands beside it, kept byte
#| for byte.  Nothing in the folder is run.  A link, a path that climbs
#| and a folder past the limits are refused.
sub skill-from-folder(IO::Path $home, Str $name, IO::Path $dir --> List) is export {
    my ($files, $problems) = read-bundle-folder($dir);
    fail-with(phrase('skills.promote.cannot-be-made-a-skill', :$dir, problems => (@$problems).join('; ')))
        if @$problems;
    my $text = @$files.first({ .<path> eq 'SKILL.md' })<bytes>.decode('utf-8');
    my @problems = skill-problems($text, folder => $name);
    if @problems {
        fail-with(phrase('skills.promote.does-not-meet-the-open-skill-format',
            file => "$dir/SKILL.md", problems => @problems.join('; ')));
    }
    my ($h) = parse-frontmatter($text);
    my $desc = ($h<description> // '').Str.subst(/\s+/, ' ', :g).trim;
    fail-with(phrase('skills.promote.description-is-too-long-for-the-registry')) if $desc.chars > 300;
    keep-own($home, $name, $text, $desc, '', %( from => 'person' ), 'person', files => @$files);
}

#| Why a skill may not be given to work in this place, or ''.  A skill
#| that is confidential to a scope goes only where that scope does: the
#| repository its lessons are kept in, or the places its store lists.
sub skill-scope-refusal($meta, Str $place, %policy --> Str) is export {
    my %from = ($meta // {})<provenance> ~~ Associative ?? $meta<provenance>.Hash !! %();
    return '' unless %from<confidential>;
    my %scope = %from<scope> ~~ Associative ?? %from<scope>.Hash !! %();
    my $id = ($meta<id> // '').Str;
    if (%scope<store> // '') ne '' {
        my $store = knowledge-stores(%policy)[0].first({ .<name> eq %scope<store> });
        return phrase('skills.promote.confidential-to-a-store-not-named-here', :$id, store => %scope<store>)
            without $store;
        return phrase('skills.promote.confidential-to-a-store-not-serving-here', :$id, store => %scope<store>)
            unless store-serves($store, $place);
        return '';
    }
    return '' if $place ne '' and $place eq (%scope<place> // '');
    my $owner = %from<owner> // phrase('skills.promote.confidential-to-another-place.where');
    phrase('skills.promote.confidential-to-another-place', :$id, :$owner);
}

#| The providers a skill's words may go to, when it is confidential to a
#| store that names any; Nil otherwise.
sub skill-providers($meta, %policy) is export {
    my %from = ($meta // {})<provenance> ~~ Associative ?? $meta<provenance>.Hash !! %();
    my $name = (((%from<scope> // {})<store>) // '').Str;
    return Nil unless %from<confidential>;
    return Nil if $name eq '';
    stores-providers(knowledge-stores(%policy)[0].grep({ .<name> eq $name }));
}

#| Agents with at least SKILL-SUGGEST-AT kept lessons in a place that are
#| in no skill yet: agent => ids.  What `321 lessons` suggests making a
#| skill of.
sub skill-ready(Str $place --> Hash) is export {
    my %by;
    for lessons($place).grep({ (.<state> // '') eq 'kept' && !@(.<skills> // []) }) -> %l {
        my $a = ((%l<scope> // {})<agent> // '').Str;
        next if $a eq '';
        %by{$a}.push(%l<id>.Str);
    }
    %( %by.grep({ .value.elems >= SKILL-SUGGEST-AT }) );
}

#| A draft of the skill an agent's kept lessons in a place make, to offer
#| elsewhere (a work system offers it to a person, who decides): every
#| lesson kept there for that agent, not only those in no skill yet, so a
#| later draft is the next version of the same skill.  Nothing is
#| installed or written.  A lesson whose words carry a path, an address or
#| a secret is left out, never sent.  `ready` is false while fewer than
#| SKILL-SUGGEST-AT lessons qualify, and so where there is no place.
sub skill-draft(Str $place, Str $agent --> Hash) is export {
    my @kept = lessons($place).grep({ (.<state> // '') eq 'kept' && ((.<scope> // {})<agent> // '').Str eq $agent });
    my @ls = @kept.grep({ !private-in(.<text>.Str) }).sort(*<id>.Str).map(*.Hash);
    my $name = $agent.lc ~ '-ways';
    my %d =
        schema   => 'skill-draft.v1',
        agent    => $agent,
        name     => $name,
        kept     => @kept.elems,
        left-out => @kept.elems - @ls.elems;
    return %( |%d, ready => False ) if @ls < SKILL-SUGGEST-AT or not skill-name-ok($name);
    my $who  = $agent.uc;
    my $desc = phrase('skills.promote.how-the-agent-works.not-one-is-a-lesson',
        :$who, lessons => @ls.elems, n => @ls.elems);
    my $text = skill-text-from($name, $desc, @ls);
    return %( |%d, ready => False ) if skill-problems($text, folder => $name);
    %(
        |%d,
        ready        => True,
        description  => $desc,
        instructions => $text,
        lessons      => @ls.map(*<id>.Str).Array,
        digest       => text-digest($text),
    );
}

#| What in a file's bytes may not be shared; nothing for a file that is not text.
my sub private-in-bytes(Blob $bytes --> List) {
    my $t = try $bytes.decode('utf-8');
    return () if $! or not $t.defined;
    private-in($t).List;
}

#| Send a skill of this person's own to the registry, under the account
#| the token speaks for: any `mine/` skill, made from lessons or written
#| by hand.  The registry keeps it private and makes a new version only
#| when it changed.  What it answered is kept on the skill.
sub publish-skill(IO::Path $home, Str $id --> Hash) is export {
    my $m = installed-skill($home, $id);
    fail-with(phrase('skills.promote.not-a-skill-on-this-machine', :$id)) without $m;
    fail-with(phrase('skills.promote.not-yours-to-publish', :$id, publisher => LOCAL-PUBLISHER))
        unless $id.starts-with(LOCAL-PUBLISHER ~ '/');
    my $text = skill-text($home, $id);
    fail-with(phrase('skills.promote.copy-no-longer-matches-make-it-again', :$id))
        unless text-digest($text) eq ($m<digest> // '');
    my %from = $m<provenance> ~~ Associative ?? $m<provenance>.Hash !! %();
    my $owner = %from<owner> // phrase('skills.promote.confidential-so-not-published.where');
    fail-with(phrase('skills.promote.confidential-so-not-published', :$id, :$owner)) if %from<confidential>;
    my @why = private-in($text);
    fail-with(phrase('skills.promote.cannot-be-shared', :$id, why => @why.join('; '))) if @why;
    fail-with(phrase('skills.promote.publishing-needs-your-registry-token')) if registry-token($home) eq '';
    my %body = publish-body($home, $id, $m);
    my $doc = registry-get($home, '/api/skills/bundle', send => encode-json(%body));
    my %pub =
        id          => ($doc<id> // '').Str,
        version     => ($doc<version> // '').Str,
        sharing     => ($doc<sharing> // '').Str,
        url         => ($doc<url> // '').Str,
        created     => so($doc<created>),
        changed     => so($doc<changed>),
        at          => now-to-the-second(),
        fromVersion => $m<version>.Str;
    my %n = |$m.Hash, published => %pub;
    write-atomic(skill-dir($home, $id).add('skill.json'), encode-json(%n) ~ "\n");
    %pub;
}

#| What is sent to the registry: what the skill says of itself, and
#| every file as it is kept, each read again for what may not be shared.
#| The registry computes its own manifest of them.
my sub publish-body(IO::Path $home, Str $id, $m --> Hash) {
    my %body =
        name        => $m<name>.Str,
        description => $m<description>.Str,
        purpose     => ($m<purpose> // '').Str,
        harnesses   => [ |@($m<harnesses> // []) ],
        requires    => [ |@($m<requires> // []) ],
        note        => phrase('skills.promote.the-version-published-from-here', version => $m<version>);
    my $v = $m<version>.Str;
    my @problems = installed-bundle-problems($home, $id, $v);
    fail-with(phrase('skills.promote.copy-is-not-what-was-made', :$id, problems => @problems.join('; '))) if @problems;
    my $man = installed-manifest($home, $id, $v);
    my %contents = @($man<files>).map({ .<path>.Str => bundle-file($home, $id, $v, .<path>.Str) });
    for %contents.sort(*.key) -> $kv {
        my @w = private-in-bytes($kv.value);
        fail-with(phrase('skills.promote.cannot-be-shared.in-a-file', :$id, in-file => $kv.key, why => @w.join('; ')))
            if @w;
    }
    %body<requires> = [ |@($man<needs><requires> // []) ];
    %body<prefers> = [ |@($man<needs><prefers> // []) ];
    %body<invocation> = ($man<invocation><default> // INVOCATION-BOTH).Str;
    %body<files> = write-archive($man.Hash, %contents)<files>;
    %body;
}
