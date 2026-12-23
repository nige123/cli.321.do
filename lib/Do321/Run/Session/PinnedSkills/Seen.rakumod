# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::PinnedSkills::Seen;

#| What a run saw of one skill pinned for it.  A skill handed over a part
#| at a time sits in a folder of its own, so a tool call that reads or
#| runs one of its files can be seen: each is counted on the skill and
#| told as an event, by path and digest and never by what the file holds.
#| The receipt's account of a skill says what was put before the run, how,
#| and what was seen; nothing is inferred from the answer.
#|
#| Each routine here takes the skill as the run carries it, and the two
#| that count write their count on it: the caller holds the lock.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Words;

#| The path of a file inside a skill's folder, or '' when $at is not
#| one: outside the folder, or a path that climbs.
my sub inside(Str $dir, $at --> Str) {
    return '' unless $at ~~ Str;
    return '' unless $at.starts-with("$dir/");
    my $rel = $at.substr($dir.chars + 1);
    return '' if $rel.split('/').first({ $_ eq '..' | '.' | '' }).defined;
    $rel;
}

#| The event for one read of a skill's file, counted on the skill;
#| nothing when the call reads no file of the release.  A read of
#| SKILL.md is the skill taken up; any other file is a resource read.
sub a-read-of(%skill, Str $tool, $at --> List) is export {
    return () unless is-in($tool, @(%skill<reads> // []));
    my $path = inside(%skill<dir>.Str, $at);
    my $digest = %skill<files>{$path};
    return () without $digest;
    if $path eq 'SKILL.md' {
        %skill<activations> = (%skill<activations> // 0) + 1;
        return ((EVENT-SKILL-ACTIVATED, %(
            skill        => %skill<id>,
            version      => %skill<version>,
            bundleDigest => %skill<bundleDigest>,
            seen         => phrase('session.seen-in-a-tool-call', :$tool)
        )),);
    }
    %skill<read> = %( |(%skill<read> // %()), $path => ((%skill<read> // %()){$path} // 0) + 1 );
    ((EVENT-SKILL-RESOURCE-READ, %( skill => %skill<id>, version => %skill<version>, :$path, :$digest )),);
}

#| The events for each script of a skill a command names, counted on the skill.
sub runs-of(%skill, Str $tool, $command --> List) is export {
    return () unless $command ~~ Str;
    return () unless is-in($tool, @(%skill<runs> // []));
    my $dir = %skill<dir>.Str;
    @(%skill<scripts> // []).grep({ $command.contains("$dir/$_") }).map(-> $path {
        %skill<ran> = %( |(%skill<ran> // %()), $path => ((%skill<ran> // %()){$path} // 0) + 1 );
        (EVENT-SKILL-SCRIPT-INVOKED, %(
            skill   => %skill<id>,
            version => %skill<version>,
            :$path,
            digest  => %skill<files>{$path},
            seen    => phrase('session.seen-in-a-command-naming-it', :$tool)
        ));
    }).List;
}

#| One skill's account on the receipt, for a run placed on $harness.
sub account-of(%skill, Str $harness --> Hash) is export {
    my $managed = (%skill<mode> // '') eq SKILL-MODE-MANAGED;
    my sub seen-files(%times) {
        [ %times.sort(*.key).map({
            doc('SkillFileSeen', path => .key, digest => (%skill<files>{.key} // '').Str, times => .value)
        }) ]
    }
    my @limits = |@(%skill<limits> // []);
    @limits.push(phrase('session.a-file-read-another-way-is-not-seen')) if $managed;
    @limits.push(phrase('session.how-a-script-ended-is-not-known')) if $managed and @(%skill<scripts> // []);
    doc('RunSkill',
        id           => %skill<id>,
        version      => %skill<version>,
        bundleDigest => %skill<bundleDigest>,
        |((%skill<publisher> // '') ne '' ?? (publisher => %skill<publisher>) !! ()),
        |((%skill<why> // '') ne '' ?? (why => %skill<why>) !! ()),
        adapter      => $harness,
        mode         => (%skill<mode> // SKILL-MODE-EAGER),
        available    => so(%skill<available>),
        activation   => how-it-was-seen(%skill, $managed),
        |($managed ?? (activations => (%skill<activations> // 0).Int) !! ()),
        |((%skill<read> // %()) ?? (resourcesRead => seen-files(%skill<read>)) !! ()),
        |((%skill<ran> // %()) ?? (scriptsInvoked => seen-files(%skill<ran>)) !! ()),
        |(%skill<briefChars>.defined ?? (briefChars => %skill<briefChars>.Int) !! ()),
        |(@limits ?? (limits => [ |@limits ]) !! ())
    );
}

#| Whether the skill's use could be seen, and was: a skill handed over
#| whole is given, one handed a part at a time is seen once it is read.
my sub how-it-was-seen(%skill, Bool $managed --> Str) {
    return SKILL-SEEN-NOT-OBSERVABLE unless %skill<available>;
    return ((%skill<activations> // 0) > 0 ?? SKILL-SEEN-OBSERVED !! SKILL-SEEN-NOT-OBSERVED) if $managed;
    return SKILL-SEEN-GIVEN-WHOLE if (%skill<mode> // '') eq SKILL-MODE-EAGER;
    SKILL-SEEN-NOT-OBSERVABLE;
}
