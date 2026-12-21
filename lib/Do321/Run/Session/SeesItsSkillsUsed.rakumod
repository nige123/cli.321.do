# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::SeesItsSkillsUsed;

#| What a run saw of the skills pinned for it.  A skill handed over a part
#| at a time sits in a folder of its own, so a tool call that reads or runs
#| one of its files can be seen: each is counted on the skill and told as
#| an event, by path and digest and never by what the file holds.  The
#| receipt's account of each skill says what was put before the run, how,
#| and what was seen; nothing is inferred from the answer.
#|
#| A part of Session (Do321::Run): it reads and counts on the session's
#| skills.  The counting is done under the session's lock, which Session's
#| saw-skill-tool holds when it calls in here.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Run::Session::Words;
use Do321::Words;

role SeesItsSkillsUsed is export {
    #| The path of a file inside a skill's folder, or '' when $at is not
    #| one: outside the folder, or a path that climbs.
    my sub inside(Str $dir, $at --> Str) {
        return '' unless $at ~~ Str && $at.starts-with("$dir/");
        my $rel = $at.substr($dir.chars + 1);
        return '' if $rel.split('/').first({ $_ eq '..' | '.' | '' }).defined;
        $rel;
    }

    #| The event for one read of a skill's file, counted on the skill;
    #| nothing when the call reads no file of the release.  Called under
    #| the session's lock.
    method !skill-read(Int $i, Str $tool, $at --> List) {
        my %sk = self.skills[$i];
        return () unless is-in($tool, @(%sk<reads> // []));
        my $rel = inside(%sk<dir>.Str, $at);
        my $digest = %sk<files>{$rel};
        return () without $digest;
        given $rel {
            when 'SKILL.md' {
                self.skills[$i]<activations> = (%sk<activations> // 0) + 1;
                return ((EVENT-SKILL-ACTIVATED, %(
                    skill        => %sk<id>,
                    version      => %sk<version>,
                    bundleDigest => %sk<bundleDigest>,
                    seen         => phrase('session.seen-in-a-tool-call', :$tool)
                )),);
            }
            default {
                self.skills[$i]<read> = %( |(%sk<read> // %()), $rel => ((%sk<read> // %()){$rel} // 0) + 1 );
                return ((EVENT-SKILL-RESOURCE-READ, %(
                    skill   => %sk<id>,
                    version => %sk<version>,
                    path    => $rel,
                    :$digest
                )),);
            }
        }
    }

    #| The events for each script of a skill a command names, counted on
    #| the skill.  Called under the session's lock.
    method !skill-ran(Int $i, Str $tool, $cmd --> List) {
        my %sk = self.skills[$i];
        return () unless $cmd ~~ Str && is-in($tool, @(%sk<runs> // []));
        my $dir = %sk<dir>.Str;
        @(%sk<scripts> // []).grep({ $cmd.contains("$dir/$_") }).map(-> $rel {
            self.skills[$i]<ran> = %(
                |(self.skills[$i]<ran> // %()),
                $rel => ((self.skills[$i]<ran> // %()){$rel} // 0) + 1
            );
            (EVENT-SKILL-SCRIPT-INVOKED, %(
                skill   => %sk<id>,
                version => %sk<version>,
                path    => $rel,
                digest  => %sk<files>{$rel},
                seen    => phrase('session.seen-in-a-command-naming-it', :$tool)
            ));
        }).List;
    }

    #| The receipt's account of each skill: what was put before the run,
    #| how, and what was seen.  Nothing is inferred from the answer.
    method skill-evidence(--> List) {
        self.skills.map(-> %sk { self!account-of-a-skill(%sk) }).List;
    }

    #| One skill's account on the receipt.
    method !account-of-a-skill(%sk) {
        my $managed = (%sk<mode> // '') eq SKILL-MODE-MANAGED;
        my $seen = how-a-skill-was-seen(%sk, $managed);
        my sub seen-files(%h) {
            [ %h.sort(*.key).map({
                doc('SkillFileSeen', path => .key, digest => (%sk<files>{.key} // '').Str, times => .value)
            }) ]
        }
        my @limits = |@(%sk<limits> // []);
        @limits.push(phrase('session.a-file-read-another-way-is-not-seen')) if $managed;
        @limits.push(phrase('session.how-a-script-ended-is-not-known'))
            if $managed && @(%sk<scripts> // []);
        doc('RunSkill',
            id           => %sk<id>,
            version      => %sk<version>,
            bundleDigest => %sk<bundleDigest>,
            |((%sk<publisher> // '') ne '' ?? (publisher => %sk<publisher>) !! ()),
            |((%sk<why> // '') ne '' ?? (why => %sk<why>) !! ()),
            adapter      => self.adapter.defined ?? self.adapter.name !! '',
            mode         => (%sk<mode> // SKILL-MODE-EAGER),
            available    => so(%sk<available>),
            activation   => $seen,
            |($managed ?? (activations => (%sk<activations> // 0).Int) !! ()),
            |((%sk<read> // %()) ?? (resourcesRead => seen-files(%sk<read>)) !! ()),
            |((%sk<ran> // %()) ?? (scriptsInvoked => seen-files(%sk<ran>)) !! ()),
            |(%sk<briefChars>.defined ?? (briefChars => %sk<briefChars>.Int) !! ()),
            |(@limits ?? (limits => [ |@limits ]) !! ())
        );
    }

    #| Whether the skill's use could be seen, and was: a skill handed over
    #| whole is given, one handed a part at a time is seen once it is read.
    my sub how-a-skill-was-seen(%sk, Bool $managed --> Str) {
        return SKILL-SEEN-NOT-OBSERVABLE unless %sk<available>;
        return ((%sk<activations> // 0) > 0 ?? SKILL-SEEN-OBSERVED !! SKILL-SEEN-NOT-OBSERVED) if $managed;
        return SKILL-SEEN-GIVEN-WHOLE if (%sk<mode> // '') eq SKILL-MODE-EAGER;
        SKILL-SEEN-NOT-OBSERVABLE;
    }
}
