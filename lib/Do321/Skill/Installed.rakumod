# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Skill::Installed;

use Data::Native;
use Do321::JSON;
use Do321::JSON::Document;
use Do321::Run::Dir;
use Do321::Skill::Bundle;
use Do321::Clock;
use Do321::Words;
use Do321::Registry::Refusal;

#| One skill kept on this machine: its text, and beside it what it is a
#| copy of (where it came from, which version, and when).  Nothing is
#| replaced unseen: the version a new one replaces is kept whole, so it
#| can be put back.

constant SCHEMA-INSTALLED-SKILL is export = 'installed-skill.v1';

#| A skill id is publisher/name: each part starts with a lower-case letter
#| or a digit and runs to at most 64 of those, '.', '_' and '-'.
sub skill-id-ok(Str $id --> Bool) is export {
    so $id ~~ / ^ <[a..z 0..9]> <[a..z 0..9 . _ -]> ** 0..63
                '/' <[a..z 0..9]> <[a..z 0..9 . _ -]> ** 0..63 $ /;
}

sub text-digest(Str $text --> Str) is export { 'sha256:' ~ sha256-hex($text.encode) }

#| Why a skill's description cannot be installed, or '' when it can: it
#| must name the skill, give its text, and give the digest that text has.
sub skill-doc-problem(%doc --> Str) is export {
    my $id = (%doc<id> // '').Str;
    return phrase('registry.it-is-not-a-skill-id', :$id) unless skill-id-ok($id);
    my $text = %doc<instructions>;
    my $gives-its-text = $text ~~ Str && $text ne '';
    return phrase('registry.the-registry-did-not-give-its-text', :$id) unless $gives-its-text;
    my $want = (%doc<digest> // '').Str;
    return phrase('registry.the-registry-gave-no-digest', :$id) if $want eq '';
    my $got = text-digest($text);
    return phrase('registry.the-text-does-not-match-its-digest', :$id, wanted => $want, :$got) unless $got eq $want;
    '';
}

#| Keep one version whole in a directory: its text, and what is said of it.
my sub keep(IO::Path $dir, %description, Str $text) {
    $dir.mkdir unless $dir.d;
    write-atomic($dir.add('SKILL.md'), $text);
    write-atomic($dir.add('skill.json'), encode-json(%description) ~ "\n");
}

#| Whether the copy here is already this very release: the same text, the
#| same version and the same folder.
my sub is-installed-already($was, %doc, Str $bundle-digest --> Bool) {
    return False unless $was ~~ Associative;
    return False unless ($was<digest> // '') eq %doc<digest>.Str;
    return False unless ($was<version> // '').Str eq (%doc<version> // '').Str;
    ($was<bundleDigest> // '') eq $bundle-digest;
}

#| What is kept beside a skill's text: the registry's description of it,
#| where it came from and when, and the versions kept before it.
my sub installed-skill-meta(%doc, Str $source, @previous --> Hash) {
    my $id = %doc<id>.Str;
    my %meta =
        schema      => SCHEMA-INSTALLED-SKILL,
        id          => $id,
        name        => (%doc<name> // $id.split('/')[1]).Str,
        publisher   => (%doc<publisher> // $id.split('/')[0]).Str,
        version     => (%doc<version> // '').Str,
        digest      => %doc<digest>.Str,
        description => (%doc<description> // '').Str,
        purpose     => (%doc<purpose> // '').Str,
        harnesses   => [ |@(%doc<harnesses> // []) ],
        requires    => [ |@(%doc<requires> // []) ],
        sharing     => (%doc<sharing> // '').Str,
        provenance  => (%doc<provenance> ~~ Associative ?? %doc<provenance> !! {}),
        source      => $source,
        installedAt => now-to-the-second(),
        previous    => @previous;
    %meta;
}

my sub remove-whole(IO::Path $path) {
    return $path.unlink unless $path.d;
    remove-whole($_) for $path.dir;
    $path.rmdir;
}

class InstalledSkill is export {
    has IO::Path $.home;
    has Str $.id;

    #| Where it is kept: skills/<publisher>/<name> in this 321's home.
    method dir(--> IO::Path) {
        my ($publisher, $name) = $!id.split('/', 2);
        $!home.add('skills').add($publisher).add($name);
    }

    method !versions(--> IO::Path) { self.dir.add('versions') }

    #| What is said of it beside its text, or Nil when it is not here.
    method description() {
        return Nil unless skill-id-ok($!id);
        document-kept-at(self.dir.add('skill.json'));
    }

    method text(--> Str) {
        my $file = self.dir.add('SKILL.md');
        $file.e ?? $file.slurp !! '';
    }

    #| Put a release of it here: what is said of it, and its text.  The
    #| version there was is kept under versions/, so nothing is lost.
    #| Returns (what is kept of it, what happened: 'installed' |
    #| 'updated' | 'unchanged').
    method take(%doc, Str :$bundle-digest!, Str :$source = '' --> List) {
        private-dir($!home);
        private-dir($!home.add('skills'));
        my $dir = self.dir;
        $dir.parent.mkdir unless $dir.parent.d;
        my $was = document-kept-at($dir.add('skill.json'));
        return ($was.Hash, 'unchanged') if is-installed-already($was, %doc, $bundle-digest);
        my @previous = self!set-aside($was);
        my %description = installed-skill-meta(%doc, $source, @previous);
        # the whole folder of this version (Do321::Skill::Bundle)
        %description<bundleDigest> = $bundle-digest;
        %description<release> = %doc<release> if %doc<release> ~~ Associative;
        # a mark a person put on the skill is theirs, and outlives its versions
        %description<always> = True if ($was // {})<always>;
        keep($dir, %description, %doc<instructions>.Str);
        (%description, $was.defined ?? 'updated' !! 'installed');
    }

    #| The version being replaced is kept whole.  Gives the versions kept
    #| before the new one, that one last.
    method !set-aside($was --> List) {
        my @previous = @(($was // {})<previous> // []);
        return @previous.List without $was;
        my $version = ($was<version> // 'unknown').Str;
        my $versions = self!versions;
        self!keep-as-a-version($version, $was) if $versions.d or $versions.mkdir;
        (|@previous.grep({ $_ ne $version }), $version).List;
    }

    #| Keep what is here now under versions/, as the version it is.
    method !keep-as-a-version(Str $version, $description) {
        keep(self!versions.add($version), %( $description.grep({ .key ne 'previous' }) ), self.text);
    }

    #| Put back the version that was here before the last install or
    #| update.  Nothing is fetched: it is the copy this machine kept.
    method roll-back(--> Hash) {
        my $now = self.description;
        refuse-because(phrase('registry.the-skill-is-not-here', id => $!id)) without $now;
        my @previous = @($now<previous> // []);
        refuse-because(phrase('registry.no-earlier-version-is-kept', id => $!id)) unless @previous;
        my $back = @previous.tail.Str;
        my $kept = self!versions.add($back);
        my $old = document-kept-at($kept.add('skill.json'));
        refuse-because(phrase('registry.the-kept-copy-cannot-be-read', id => $!id, version => $back)) without $old;
        my $old-text = $kept.add('SKILL.md').slurp;
        refuse-because(phrase('registry.the-kept-copy-no-longer-matches', id => $!id, version => $back))
            unless text-digest($old-text) eq ($old<digest> // '');
        # the version being left is kept too, so a rollback can itself be undone
        my $leaving = ($now<version> // 'unknown').Str;
        self!keep-as-a-version($leaving, $now);
        my %description =
            |$old.Hash.grep({ .key ne 'always' }),
            previous       => [ |@previous.grep({ $_ ne $back }), $leaving ],
            rolledBackAt   => now-to-the-second(),
            rolledBackFrom => $leaving;
        %description<always> = True if $now<always>;
        keep(self.dir, %description, $old-text);
        %description;
    }

    method remove() {
        refuse-because(phrase('registry.the-skill-is-not-here', id => $!id)) unless self.dir.add('skill.json').e;
        remove-whole(self.dir);
    }

    #| Mark it as one this person gives to every run they start here, or
    #| take the mark off.  The mark is kept with the skill on this machine
    #| and nowhere else.  Returns the skill as it now is.
    method give-to-every-run(Bool $on --> Hash) {
        my $description = self.description;
        refuse-because(phrase('registry.the-skill-is-not-here', id => $!id)) without $description;
        my %marked = $description.Hash.grep({ .key ne 'always' });
        %marked<always> = True if $on;
        write-atomic(self.dir.add('skill.json'), encode-json(%marked) ~ "\n");
        %marked;
    }

    #| Why it cannot be given to a run, or '' when it can.
    method why-unusable(--> Str) {
        my $description = self.description;
        return phrase('registry.install-the-skill-first', id => $!id) without $description;
        return phrase('registry.the-installed-copy-no-longer-matches', id => $!id)
            unless text-digest(self.text) eq ($description<digest> // '');
        my @problems = installed-bundle-problems($!home, $!id, ($description<version> // '').Str);
        return '' unless @problems;
        phrase('registry.the-copy-here-is-not-what-was-installed', id => $!id, problems => @problems.join('; '));
    }

    #| Its text as it goes into a run's work package.  It says what it is
    #| and that it adds no permission.
    method as-a-run-is-given(--> Str) {
        my $description = self.description;
        refuse-because(phrase('registry.install-the-skill-first', id => $!id)) without $description;
        my $text = self.text;
        refuse-because(phrase('registry.the-installed-copy-no-longer-matches', id => $!id))
            unless text-digest($text) eq ($description<digest> // '');
        phrase('registry.a-skill-selected-for-this-job', id => $!id, version => $description<version>) ~ $text.trim;
    }
}

# The same, asked by the home and the skill's id: what callers have always said.

sub skill-dir(IO::Path $home, Str $id --> IO::Path) is export { InstalledSkill.new(:$home, :$id).dir }
sub installed-skill(IO::Path $home, Str $id) is export { InstalledSkill.new(:$home, :$id).description }
sub skill-text(IO::Path $home, Str $id --> Str) is export { InstalledSkill.new(:$home, :$id).text }

#| Put a skill description and its text on this machine.  The text must
#| match the digest given for it.
sub install-skill-doc(IO::Path $home, %doc, Str :$bundle-digest!, Str :$source = '' --> List) is export {
    my $why = skill-doc-problem(%doc);
    refuse-because($why) if $why;
    InstalledSkill.new(:$home, id => %doc<id>.Str).take(%doc, :$bundle-digest, :$source);
}

sub rollback-skill(IO::Path $home, Str $id --> Hash) is export { InstalledSkill.new(:$home, :$id).roll-back }
sub remove-skill(IO::Path $home, Str $id) is export { InstalledSkill.new(:$home, :$id).remove }

sub set-skill-always(IO::Path $home, Str $id, Bool $on --> Hash) is export {
    InstalledSkill.new(:$home, :$id).give-to-every-run($on);
}

sub skill-unusable(IO::Path $home, Str $id --> Str) is export { InstalledSkill.new(:$home, :$id).why-unusable }
