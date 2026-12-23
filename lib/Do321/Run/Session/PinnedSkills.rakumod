# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::PinnedSkills;

#| The skills pinned for one run.  Each is found here as the release the
#| package pins, or the run is refused; the harness the run is placed on
#| says how it is given each (whole, or a part at a time); what the run
#| is seen to read and run of them is counted; and the receipt gets an
#| account of each.  A skill is words: it grants nothing.
#|
#| Tool calls are reported from the harness's own thread, so the counting
#| is done under a lock.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Skill::Bundle;
use Do321::Run::Prompt;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::Grants;
use Do321::Run::Session::Telling;
use Do321::Run::Session::PinnedSkills::Release;
use Do321::Run::Session::PinnedSkills::Seen;
use Do321::Words;

class PinnedSkills is export {
    has @.pins;             # which release of each skill the package pins
    has $.home;             # where this machine keeps skills
    has Grants $.grants;
    has Telling $.telling;
    has @.pinned;           # each skill as the run carries it, with what was seen of it
    has Lock $!lock = Lock.new;

    #| The names of the skills the run was given.
    method ids(--> List) { @!pinned.map({ .<id> // '' }).List }

    #| Find each pinned release here, or refuse.
    method pin(--> Refusal) {
        for @!pins -> %pin {
            my $found = the-release-pinned(%pin, $!home, $!grants);
            return $found if $found ~~ Refusal;
            @!pinned.push($found);
        }
        Refusal;
    }

    #| How this harness is given each skill, said before it starts.
    method are-given-by($adapter) {
        for @!pinned -> %skill {
            my %how = $adapter.skill-mode($!grants.held);
            %skill<mode> = (%how<mode> // SKILL-MODE-EAGER).Str;
            %skill<reads> = [ |@(%how<reads> // []) ];
            %skill<runs> = [ |@(%how<runs> // []) ];
            %skill<available> = True;
            %skill<briefChars> = skill-brief-entry(%skill).chars;
            $!telling.tell(EVENT-SKILL-AVAILABLE, %(
                skill        => %skill<id>,
                version      => %skill<version>,
                bundleDigest => %skill<bundleDigest>,
                mode         => %skill<mode>,
                why          => (%how<why> // '').Str
            ));
        }
    }

    #| A procedure is steps with no model to read a skill: each skill
    #| pinned for it says it was not given to the run.
    method are-not-given-to-a-procedure() {
        for @!pinned -> %skill { %skill<limits> = [phrase('runner.a-procedure-reads-no-skill')] }
    }

    #| A tool call as the harness reported it, read for one thing: whether
    #| it reads or runs a file of a skill this run was handed a part at a
    #| time.  What is recorded is the file's path and digest, never what
    #| it holds.  A read of a path that is no file of the release is
    #| nothing here: the folder holds only the release.
    method saw-tool(Str $tool, $input) {
        return unless @!pinned;
        return unless $input ~~ Associative;
        my @seen;
        $!lock.protect({
            for @!pinned.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED }) -> %skill {
                @seen.append(a-read-of(%skill, $tool, $input<file_path>));
                @seen.append(runs-of(%skill, $tool, $input<command>));
            }
        });
        $!telling.tell(.[0], .[1]) for @seen;
    }

    #| The receipt's account of each skill, for a run placed on $harness.
    method accounts(Str $harness --> List) { @!pinned.map({ account-of($_, $harness) }).List }

    #| A folder that changed while the run went on is said, since what was
    #| read of it can no longer be shown to be the release.
    method what-changed-during-the-run(--> List) {
        my @lines;
        for @!pinned.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED }) -> %skill {
            my @problems = try installed-bundle-problems($!home, %skill<id>, %skill<version>);
            next unless @problems;
            @lines.push(phrase('session.the-skills-folder-changed-during-the-run',
                skill => %skill<id>, problems => @problems.join('; ')));
        }
        @lines.List;
    }
}
