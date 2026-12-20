# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said about a person's own skills, in 321's own words: what a
# check of one warns of, the text a skill made of lessons is given, and why
# one is not made, not given to work somewhere, or not published.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing: lib/Do321/Skill/Promote.rakumod decides
# which one is said, and when.  A sentence with something in it is a sub
# named for the moment it is said; a sentence that never changes is a
# constant.
#
# The text of a skill made of lessons is read by agents as well as people,
# and its digest is taken over it: a change to those words makes the next
# version of every such skill.  t/46-skills-from-lessons.rakutest and
# t/58-scoped-learning.rakutest pin many of these word for word.
unit module Do321::Skill::Promote::Words;

# ------------------------------------------------------------ a skill that is not here

#| A check was asked of something that is neither a kept skill nor a folder.
sub not-a-skill-here-nor-a-folder($what --> Str) is export {
    "$what is not a skill on this machine, nor a folder: 321 skills lists them";
}

#| Something was asked of a skill this machine does not keep.
sub not-a-skill-on-this-machine($id --> Str) is export {
    "$id is not a skill on this machine: 321 skills lists them";
}

# ------------------------------------------------------------ what a check warns of

#| A file that could be run: said so nobody takes the check for a run.
sub is-a-script-nothing-ran($p --> Str) is export {
    "$p is a script: it runs only if a run is granted what running it takes, "
        ~ "and nothing here ran it";
}

#| A file that pipes a download into a shell.
sub fetches-something-and-runs-it($p --> Str) is export {
    "$p fetches something and runs it";
}

#| A file that tells whoever reads it to ignore its instructions.
sub tells-its-reader-to-set-aside($p --> Str) is export {
    "$p tells its reader to set aside what it was told";
}

# ------------------------------------------------------------ the text of a skill made of lessons

#| Under the description, before the lessons: what they are and are not.
constant WHAT-WAS-LEARNT-AND-ITS-LIMITS is export =
    'What was learnt doing this work, kept because the runs bore it out. '
        ~ 'It is advice on how to work: it grants nothing, and never overrides the task or its limits.';

#| Before a lesson's words, when it says when it applies.
sub when-the-lesson-applies($condition --> Str) is export {
    "When $condition: ";
}

#| After a lesson's words, when it says why.
sub because-the-lesson-says($because --> Str) is export {
    " (because $because)";
}

#| The last line: the lessons it was made from, by their ids.
sub made-from-the-lessons(@ids --> Str) is export {
    'Made from lessons ' ~ @ids.join(', ') ~ '.';
}

# ------------------------------------------------------------ what a skill made of lessons says of itself

#| Who the skill is about: its lessons' agents by name, or no one in particular.
sub who-the-lessons-are-about(@agents --> Str) is export {
    @agents ?? @agents.map(*.uc).join(' and ') !! 'an agent';
}

#| The description it gets when the person gave none.  A draft offered
#| elsewhere always says "lessons"; one made here says "1 lesson".
sub how-the-agent-works($who, $lessons, Bool :$one-is-a-lesson = False --> Str) is export {
    my $word = $one-is-a-lesson && $lessons == 1 ?? 'lesson' !! 'lessons';
    "How $who works, from $lessons $word kept by its runs. Use when giving $who work of this kind.";
}

#| Its purpose, as the registry shows it.
sub made-from-lessons-kept-by-the-runs($lessons --> Str) is export {
    "Made from {$lessons == 1 ?? 'a lesson' !! 'lessons'} kept by the runs.";
}

# ------------------------------------------------------------ why a skill is not made

#| Asked for as something other than private or shared.
sub private-or-shared-not($sharing --> Str) is export {
    "a skill made of lessons is private or shared, not '$sharing'";
}

#| The name given cannot be a skill's.
sub not-a-skill-name($name --> Str) is export {
    "'$name' is not a skill name: 2 to 48 lowercase letters, numbers and single hyphens, "
        ~ "not starting or ending with one";
}

#| No lesson was named to make it of.
constant NAME-THE-LESSONS-THAT-MAKE-IT is export = 'name the lessons that make it: 321 lessons lists them';

#| There is no repository here, so no lessons.
constant NO-LESSONS-HERE-TO-MAKE-A-SKILL-OF is export =
    'this directory is in no repository, so there are no lessons here to make a skill of';

#| A private skill made of lessons from more than one scope: which.
sub private-skill-has-one-scope(@scopes --> Str) is export {
    'a private skill is confidential to one scope, and these lessons belong to more than one: '
        ~ @scopes.join(', ');
}

#| The description is too long for the registry to take.
constant DESCRIPTION-IS-TOO-LONG-FOR-THE-REGISTRY is export =
    'the description is longer than the 300 characters the registry takes';

#| The text made from the lessons would not pass the open format.
sub skill-made-would-not-meet-the-format(@problems --> Str) is export {
    "the skill made would not meet the open format: {@problems.join('; ')}";
}

#| A lesson named that is not among those in reach.
sub no-lesson-here-is-called($id --> Str) is export {
    "no lesson here is called '$id'";
}

#| A lesson still on trial: how it comes to be kept.
sub lesson-is-on-trial($id --> Str) is export {
    "lesson $id is on trial: it goes into a skill once the runs or a person have kept it "
        ~ "(321 lessons keep $id)";
}

#| A lesson that was found wanting.
sub lesson-was-reverted($id --> Str) is export {
    "lesson $id was reverted: it is not advice anyone should be given";
}

#| A lesson whose words show somebody's machine or account: what was found.
sub lesson-cannot-go-into-a-shared-skill($id, @why --> Str) is export {
    "lesson $id cannot go into a skill that may be shared: {@why.join('; ')}. "
        ~ "--private keeps the skill to where the lesson belongs";
}

#| A skill to be made from a file, and no file is there.
sub there-is-no-file-at($file --> Str) is export {
    "there is no file at $file";
}

#| The SKILL.md a person wrote does not pass the open format.
sub does-not-meet-the-open-skill-format($file, @problems --> Str) is export {
    "$file does not meet the open skill format: {@problems.join('; ')}";
}

#| The folder a person wrote is not one a release can be made of.
sub cannot-be-made-a-skill($dir, @problems --> Str) is export {
    "$dir cannot be made a skill: {@problems.join('; ')}";
}

# ------------------------------------------------------------ why a skill is not given to work here

#| Confidential to a knowledge store that policy here does not name.
sub confidential-to-a-store-not-named-here($id, $store --> Str) is export {
    "$id is confidential to $store, and policy here names no knowledge store of that name";
}

#| Confidential to a store that does not serve this repository.
sub confidential-to-a-store-not-serving-here($id, $store --> Str) is export {
    "$id is confidential to $store, "
        ~ "which does not list this repository among the places that may draw on it";
}

#| Confidential to a repository, and the work is in another.
sub confidential-to-another-place($id, $owner --> Str) is export {
    "$id is confidential to {$owner // 'the repository it was made in'}, and this work is somewhere else";
}

# ------------------------------------------------------------ why a skill is not published

#| Only a person's own skill is published from here.
sub not-yours-to-publish($id, $publisher --> Str) is export {
    "$id is not yours to publish: only a skill of your own, $publisher/NAME, is published from here";
}

#| The words kept are no longer the ones the skill was made with.
sub copy-no-longer-matches-make-it-again($id --> Str) is export {
    "the copy of $id here no longer matches its digest: make it again";
}

#| A private skill is never published: how a shared one comes to be.
sub confidential-so-not-published($id, $owner --> Str) is export {
    "$id is confidential to {$owner // 'where it was made'}: it was made private from lessons there, "
        ~ "and is not published. A person who may share those lessons makes it again with --shared";
}

#| The skill's words, or one of its files, show somebody's machine or
#| account: what was found, and in which file where it was a file.
sub cannot-be-shared($id, @why, :$in-file --> Str) is export {
    $in-file.defined
        ?? "$id cannot be shared: $in-file: {@why.join('; ')}"
        !! "$id cannot be shared: {@why.join('; ')}";
}

#| Publishing with no token to say whose account it is.
constant PUBLISHING-NEEDS-YOUR-REGISTRY-TOKEN is export = 'publishing needs your registry token: 321 registry token';

#| The files kept are not the ones the skill was made with.
sub copy-is-not-what-was-made($id, @problems --> Str) is export {
    "the copy of $id here is not what was made: {@problems.join('; ')}. Make it again";
}

#| The note the registry keeps with the version it is sent.
sub the-version-published-from-here($version --> Str) is export {
    "version $version, published from 321";
}
