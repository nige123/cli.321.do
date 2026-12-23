# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Skill::Needs;

use Do321::Words;

#| What a skill says it needs of the run it is given to.

#| What a skill's own frontmatter says it needs: its metadata.requires and
#| metadata.prefers, each as the words written, with any quotes taken off.
my sub needs-in-frontmatter(Str $text --> Hash) {
    return %() unless $text.starts-with('---');
    my $end = $text.index("\n---", 3);
    return %() without $end;
    my %front;
    my $in-metadata = False;
    for $text.substr(3, $end - 3).lines -> $line {
        if $line ~~ /^ 'metadata:' \s* $/ { $in-metadata = True; next }
        $in-metadata = False if $line ~~ /^ \S /;
        next unless $in-metadata;
        next unless $line ~~ /^ \s+ (requires|prefers) ':' \s* (.*) $/;
        my ($key, $written) = ~$0, (~$1).trim;
        %front{$key} = $written.subst(/^ <['"]> /, '').subst(/ <['"]> $/, '');
    }
    %front;
}

#| What a skill says it needs of the run it is given to: capabilities it
#| cannot be carried out without (`requires`) and ones it is carried out
#| better with (`prefers`).  They are capabilities, the words grants are
#| made of, and never the name of a harness: which harness facilitates a
#| capability is 321's to find.  Read from the skill's description
#| (skill.json: requires, prefers, each a list) and, where that is silent,
#| from its own frontmatter (metadata.requires, metadata.prefers: names
#| separated by spaces or commas, which the open skill format allows).
#| A skill that says nothing needs nothing.  Saying what it needs asks
#| for nothing: a skill is words and adds no permission.
sub skill-needs($meta, Str $text --> Hash) is export {
    my %front = needs-in-frontmatter($text);
    my sub names(Str $k) {
        my $v = ($meta // {}){$k};
        my $said = $v ~~ Positional ?? $v.map(*.Str) !! (%front{$k} // '').split(/ <[\s,]>+ /);
        $said.map(*.trim).grep(* ne '').unique.sort.List;
    }
    %( requires => names('requires'), prefers => names('prefers') );
}

#| Why a skill cannot be carried out under these grants, or ''.  What it
#| requires and the run does not hold is said by name; so is a
#| requirement that is no capability 321 knows, since a need that cannot
#| be read cannot be shown to be met.
sub skill-needs-refusal(Str $id, %needs, @grants, @known --> Str) is export {
    my $unknown = @(%needs<requires> // []).first({ $_ !(elem) @known });
    return phrase('registry.the-skill-requires-an-unknown-capability', :$id, capability => $unknown) if $unknown;
    my @lacking = @(%needs<requires> // []).grep({ $_ !(elem) @grants });
    @lacking ?? "$id requires {@lacking.join(', ')}, which this run is not granted" !! '';
}
