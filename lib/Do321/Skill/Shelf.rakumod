# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Skill::Shelf;

use Do321::JSON::Document;
use Do321::Skill::Installed;

#| The skills kept on this machine: skills/<publisher>/<name> in this
#| 321's home, a folder for each.

#| What is said of one publisher's skills kept here, in name order.
my sub skills-kept-for(IO::Path $publisher --> List) {
    my @kept;
    for $publisher.dir.grep(*.d).sort -> $folder {
        my $description = document-kept-at($folder.add('skill.json')) // next;
        @kept.push($description.Hash);
    }
    @kept.List;
}

class SkillShelf is export {
    has IO::Path $.home;

    method dir(--> IO::Path) { $!home.add('skills') }

    method skill(Str $id --> InstalledSkill) { InstalledSkill.new(home => $!home, :$id) }

    #| The skills on this machine, each with what it is a copy of.
    method all(--> List) {
        return () unless self.dir.d;
        my @kept;
        for self.dir.dir.grep(*.d).sort -> $publisher {
            @kept.append(skills-kept-for($publisher));
        }
        @kept.List;
    }

    #| The ids of the skills marked for every run started here, in order.
    method given-to-every-run(--> List) { self.all.grep({ so .<always> }).map(*<id>.Str).List }

    #| The text of the skills selected for a run, as it goes into the run's
    #| work package.  Each says what it is and that it adds no permission.
    method instructions-for(@ids --> Str) {
        my @parts;
        for @ids -> $id { @parts.push(self.skill($id).as-a-run-is-given) }
        @parts.join("\n\n");
    }
}

# The same, asked by the home: what callers have always said.

sub skills-dir(IO::Path $home --> IO::Path) is export { SkillShelf.new(:$home).dir }
sub installed-skills(IO::Path $home --> List) is export { SkillShelf.new(:$home).all }
sub always-skills(IO::Path $home --> List) is export { SkillShelf.new(:$home).given-to-every-run }
sub skills-instructions(IO::Path $home, @ids --> Str) is export { SkillShelf.new(:$home).instructions-for(@ids) }
