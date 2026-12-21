# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::PinnedSkills::Release;

#| A package pins its skills: which release of each, exactly.  This
#| machine says where each is kept, and a release that is not here, or is
#| not the one pinned, or whose copy here has changed, is a refusal.
#| Nothing is fetched, and a skill grants nothing.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Skill::Bundle;
use Do321::Skill::Format;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::Grants;
use Do321::Words;

#| One pinned skill, found under $home as the release the package pins and
#| held to what the run is granted: the skill as a run carries it, or the
#| refusal.
sub the-release-pinned(%pin, $home, Grants $grants) is export {
    my ($id, $version, $digest) = (%pin<id> // '').Str, (%pin<version> // '').Str, (%pin<bundleDigest> // '').Str;
    my $manifest = $home.defined ?? installed-manifest($home, $id, $version) !! Nil;
    with why-it-is-not-the-release($home, $manifest, $id, $version, $digest) { return $_ }
    my $text = bundle-file($home, $id, $version, 'SKILL.md').decode('utf-8');
    my ($front) = parse-frontmatter($text);
    my ($, $body) = split-skill-md($text);
    with why-it-is-not-granted($id, $front, $grants) { return $_ }
    %(
        :$id,
        :$version,
        bundleDigest => $digest,
        why          => (%pin<why> // '').Str,
        publisher    => (($manifest<provenance> // {})<publisher> // '').Str,
        description  => (($front // {})<description> // '').Str,
        dir          => bundle-tree($home, $id, $version).Str,
        words        => ($body // $text).Str,
        files        => %( @($manifest<files>).map({ .<path>.Str => .<digest>.Str }) ),
        scripts      => [ @($manifest<files>).grep({ (.<role> // '') eq 'script' || .<executable> }).map(*<path>.Str) ],
        mode         => SKILL-MODE-EAGER,
        available    => False
    );
}

#| The pinned release is kept here, is the one pinned, and its copy is as
#| it was made; or the refusal, which is told as a failed integrity check.
my sub why-it-is-not-the-release($home, $manifest, Str $id, Str $version, Str $digest --> Refusal) {
    my sub refuse(Str $why, @details) {
        my %seen = skill => $id, :$version, bundleDigest => $digest, reason => $why;
        Refusal.because($why, @details, event => EVENT-SKILL-INTEGRITY-FAILED, :%seen);
    }
    return refuse(phrase('runner.a-pinned-skill-is-not-kept-here'),
        [phrase('runner.the-release-is-not-here', :$id, :$version)]) without $manifest;
    unless ($manifest<bundleDigest> // '') eq $digest {
        return refuse(phrase('runner.not-the-release-pinned'),
            [phrase('runner.kept-with-another-digest', :$id, :$version, pinned => $digest,
                kept => $manifest<bundleDigest> // phrase('runner.kept-with-another-digest.none'))]);
    }
    my @problems = installed-bundle-problems($home, $id, $version);
    return Refusal unless @problems;
    refuse(phrase('runner.the-copy-is-no-longer-the-release'),
        @problems.map({ phrase('runner.what-is-wrong-with-the-copy', :$id, :$version, problem => $_) }).List);
}

#| A skill says what it requires in its own frontmatter.  A run that is
#| not granted it is refused here, whichever route the package came by:
#| a skill is words and adds no permission, and it is never carried into
#| a run to do what it can without it.
my sub why-it-is-not-granted(Str $id, $front, Grants $grants --> Refusal) {
    my $requires = (($front // {})<metadata> // {})<requires> // '';
    my @needs = ($requires ~~ Positional ?? $requires.map(*.Str) !! $requires.Str.split(/ <[\s,]>+ /))
        .map(*.trim).grep(* ne '');
    my @lacking = @needs.grep({ !$grants.holds($_) });
    return Refusal unless @lacking;
    Refusal.because(phrase('runner.a-skill-requires-what-is-not-granted'),
        [phrase('runner.a-skill-requires-more', :$id, lacking => @lacking.join(', '))]);
}
