# Copyright Nige Ltd. Author: Nigel Hamilton.
use Do321::JSON;
use Do321::Trust::Digest;
use Do321::Registry;
use Do321::Skill::Bundle;

#| Skills for tests: one kept on a machine as a release would be, and a
#| registry that is a directory of documents, as a registry serves them.
unit module Do321SkillTest;

#| The files of a one-file skill.
sub one-file(Str $text --> Hash) is export { %( 'SKILL.md' => $text.encode('utf-8') ) }

#| A release's manifest from its files.
sub manifest-of(Str $id, Str $version, %contents, :@requires, Str :$invocation = 'both', :%provenance --> Hash) is export {
    build-manifest(:$id, :$version, :$invocation, provenance => %( publisher => $id.split('/')[0], |%provenance ),
        needs => %( requires => [ |@requires ] ),
        files => [ %contents.map({ %( path => .key, bytes => .value, executable => .key.starts-with('scripts/') ) }) ]);
}

#| Keep a one-file skill here as an installed release, with no registry.
sub keep-skill(IO::Path $home, Str $id, Str $text, Str :$version = '1', Str :$description = 'what it is for', :@requires --> List) is export {
    my %c = one-file($text);
    my %m = manifest-of($id, $version, %c, :@requires);
    install-bundle($home, %m, %c);
    install-skill-doc($home, %( :$id, name => $id.split('/')[1], publisher => $id.split('/')[0], :$version, digest => text-digest($text),
        instructions => $text, :$description, harnesses => [], requires => [ |@requires ] ), source => 'registry', bundle-digest => %m<bundleDigest>);
}

#| Put a release in a directory registry: its description, manifest,
#| files and state.  :%swap sends other bytes for a file than the
#| manifest names; :%doc overrides fields of the description.
sub serve-skill(IO::Path $reg, %manifest, %contents, Str :$state = 'active', Str :$reason = '', :%swap, :%doc) is export {
    my ($pub, $name) = %manifest<id>.split('/');
    my $v = %manifest<version>;
    my $base = "/releases/$pub/$name/$v";
    my $at = $reg.add("releases/$pub/$name/$v");
    run 'mkdir', '-p', $at.Str, $reg.add("api/skills/$pub").Str;
    $at.add('manifest').spurt(encode-json(%manifest));
    $at.add('archive').spurt(encode-json(write-archive(%manifest, %( |%contents, |%swap ))));
    $at.add('state').spurt(encode-json(%( schema => 'skill-release-state.v1', id => %manifest<id>, version => $v, :$state, :$reason )));
    my $text = %contents<SKILL.md>.decode.trim;
    $reg.add("api/skills/$pub/$name").spurt(encode-json(%( schema => 'skill-description.v1', id => %manifest<id>, :$name, publisher => $pub,
        description => 'Open a page and check what a person would see.', version => $v, digest => text-digest($text), instructions => $text,
        requires => [ |@(%manifest<needs><requires> // []) ], harnesses => [],
        bundle => %( manifest => "$base/manifest?version=$v", archive => "$base/archive?version=$v", state => "$base/state?version=$v" ), |%doc )));
}
