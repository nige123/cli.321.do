# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Skill::FromRegistry;

use Do321::Clock;
use Do321::Words;
use Do321::Skill::Bundle;
use Do321::Skill::Installed;
use Do321::Registry::Refusal;
use Do321::Registry::Client;
use Do321::Registry::Copy;

#| A skill fetched from the registry and installed here, by name and
#| version, checked against the digests the registry gave for it.

#| The path to ask the registry for a link it gave.  A registry that is
#| a directory has files, not queries.
my sub path-of(Str $link, RegistryClient $registry --> Str) {
    $registry.is-a-directory ?? $link.subst(/ '?' .* $/, '') !! $link;
}

#| What the registry says of this release now.  One its publisher withdrew
#| is refused, and so is one whose standing the registry does not give.
my sub release-still-standing(RegistryClient $registry, Str $id, %doc, Str $state-path --> Hash) {
    my $state = $registry.get($state-path);
    my $word = ($state<state> // '').Str;
    my $reason = ($state<reason> // '') ne '' ?? " ({$state<reason>})" !! '';
    refuse-because(phrase('registry.the-release-was-withdrawn', :$id, version => %doc<version> // '', :$reason))
        if $word eq 'revoked';
    refuse-because(phrase('registry.the-registry-did-not-say-whether-it-stands', :$id, version => %doc<version> // ''))
        unless $word eq 'active' | 'deprecated';
    %(
        state     => $word,
        reason    => ($state<reason> // '').Str,
        checkedAt => now-to-the-second(),
    );
}

#| The manifest must be sound, and be the manifest of this very skill and
#| version.
my sub refuse-a-manifest-not-for(Str $id, %doc, $manifest) {
    my @problems = manifest-problems($manifest);
    refuse-because(phrase('registry.the-registrys-manifest-is-not-sound', :$id, problems => @problems.join('; ')))
        if @problems;
    my $is-of-this-skill = ($manifest<id> // '') eq $id;
    my $is-of-this-version = ($manifest<version> // '').Str eq (%doc<version> // '').Str;
    return if $is-of-this-skill and $is-of-this-version;
    refuse-because(phrase('registry.the-registrys-manifest-is-for-another',
        its-id => $manifest<id>, its-version => $manifest<version>, :$id,
        version => %doc<version> // ''));
}

#| Fetch one skill by name, and a version when one is named, and install
#| it.  A skill is fetched as its whole folder: its manifest first, then
#| what is said of the release (one its publisher withdrew is refused),
#| then every file, each checked against the manifest before anything is
#| written.  A file that does not match installs nothing.
sub install-skill(IO::Path $home, Str $id, Str :$version = '' --> List) is export {
    refuse-because(phrase('registry.it-is-not-a-skill-id', :$id)) unless skill-id-ok($id);
    my $registry = RegistryClient.new(:$home);
    my %doc = $registry.get("/api/skills/$id" ~ ($version ne '' ?? "?version=$version" !! '')).Hash;
    # nothing is fetched or kept for a description that cannot be installed
    my $why = skill-doc-problem(%doc);
    refuse-because($why) if $why;
    my %links = %doc<bundle> ~~ Associative ?? %doc<bundle>.Hash !! %();
    my $says-where-its-files-are = (%links<manifest> // '') ne '' && (%links<archive> // '') ne '';
    refuse-because(phrase('registry.the-registry-did-not-say-where-its-files-are', :$id))
        unless $says-where-its-files-are;
    %doc<release> = release-still-standing($registry, $id, %doc, path-of(%links<state>.Str, $registry))
        if (%links<state> // '') ne '';
    my $manifest = $registry.get(path-of(%links<manifest>.Str, $registry));
    refuse-a-manifest-not-for($id, %doc, $manifest);
    my ($sent, $contents) = read-archive($registry.get(path-of((%links<archive> // '').Str, $registry)));
    refuse-because(phrase('registry.its-files-are-of-another-release', :$id))
        unless ($sent<bundleDigest> // '') eq $manifest<bundleDigest>;
    my $kept = try install-bundle($home, $manifest.Hash, $contents.Hash);
    refuse-because($!.message) if $!;
    install-skill-doc($home, %doc, source => $registry.url, bundle-digest => $manifest<bundleDigest>.Str);
}

#| A skill as the registry now describes it, beside the copy here: is
#| there a newer one?  '' when nothing is known of it there.
sub skill-news(IO::Path $home, %installed --> Str) is export {
    my $listed = RegistryCopy.new(:$home).skills.first({ (.<id> // '') eq %installed<id> });
    return '' without $listed;
    return '' if ($listed<version> // '').Str eq (%installed<version> // '').Str;
    phrase('registry.the-registry-has-another-version', version => $listed<version>);
}
