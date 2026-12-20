# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 skills` says, in its own words.  The sentences live here, apart
# from the logic that chooses them, so they can be read and rewritten as
# writing: lib/Do321/CLI/Command/Skills.rakumod decides which one is said,
# and when.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  A command a
# person can type as it stands ('321 skills available') stays beside the
# logic it leads to; one with a blank to fill in is here.
unit module Do321::CLI::Command::Skills::Words;

use Do321::Screen::Look;
use Do321::Settings;

# ------------------------------------------------------------ a word it does not know

#| The word after `321 skills` is none of the things it can be asked.
sub not-a-skills-word(Str $word --> Str) is export {
    'it is available, install, show, rollback, remove, make, draft, '
        ~ "always, publish, export or check, not '$word'";
}

# ------------------------------------------------------------ what a skill asks for

#| The label of the row that says what a skill asks of a run.
constant IT-ASKS-FOR is export = 'it asks for:';

#| A skill that requires nothing of the run it is given to.
constant ASKS-NOTHING-MORE is export = 'nothing beyond the run\'s own grants';

#| A skill that requires capabilities: it names them, and grants none.
sub asks-for-these(@requires --> Str) is export {
    @requires.join(', ') ~ ' (it works only where the run is granted these; it grants none)';
}

# ------------------------------------------------------------ the skills here

#| The title of `321 skills` when there are some.
sub skills-here(Int $skills --> Str) is export { "{many-of($skills, 'skill')} here" }

#| Added to that title when some go with every run.
sub given-to-every-run(Int $skills --> Str) is export { ", $skills given to every run you start" }

#| The title of `321 skills` on a machine with none.
constant NO-SKILLS-HERE-YET is export = 'none here yet';

#| The note beside a skill in the list that goes with every run.
constant GIVEN-ALWAYS is export = 'always';

#| The next step under a list with skills in it.
constant GIVE-ONE-TO-A-RUN is export = 'give one to a run; it adds no permission';

#| How a run is given a skill, with the agent and the request left blank.
sub a-run-with-the-skill($id --> Str) is export { "321 --skill {$id} <agent> <request...>" }

#| The next step under an empty list, and after an install that failed.
constant SEE-WHAT-THE-REGISTRY-OFFERS is export = 'see what the registry offers you';

# ------------------------------------------------------------ what the registry offers

#| The title of `321 skills available` before the registry was ever read.
constant THE-REGISTRY-IS-NOT-READ-YET is export = 'the registry has not been read yet';

#| The next step then.
constant READ-WHAT-YOU-MAY-SEE is export = 'read what you may see';

#| The title of `321 skills available`: how many, and how old the reading is.
sub offered-as-the-registry-was(Int $skills, Str $age --> Str) is export {
    "{many-of($skills, 'skill')}, as the registry was $age";
}

#| The mark beside an offered skill that is here at that version.
constant ALREADY-HERE is export = 'here';

#| The mark beside an offered skill that is here at another version.
sub here-at-version($version --> Str) is export { "here: v{$version}" }

#| The next step under the skills the registry offers.
constant INSTALL-ONE-BY-NAME is export = 'install one by name';

#| The next step when the registry offers none.
constant READ-THE-REGISTRY-AGAIN is export = 'read the registry again';

# ------------------------------------------------------------ installing one

#| Install, show, rollback and remove were asked without naming a skill.
sub say-which-skill-to(Str $verb --> Str) is export { "say which skill: 321 skills $verb PUBLISHER/NAME" }

#| A skill and its version, as the 'skill:' row and the registry's row say it.
sub skill-at-version($id, $version --> Str) is export { "$id version $version" }

#| The 'checked:' row of an install: the digest is shown by its first characters.
sub its-text-matches-the-digest(Str $digest-start --> Str) is export {
    "its text matches the digest the registry gave ({$digest-start}…)";
}

#| The 'kept:' row of an install that replaced an earlier version.
sub kept-the-version-it-replaced($version, $id --> Str) is export {
    "version $version, which it replaced; "
        ~ "321 skills rollback $id puts it back";
}

#| The next step after an install.
constant GIVE-A-SKILL-TO-A-RUN is export = 'give it to a run; it adds no permission';

# ------------------------------------------------------------ one that is here

#| Show, rollback or remove named a skill this machine does not have.
sub not-installed-here($id --> Str) is export { "$id is not installed here" }

#| The next step then.
constant SEE-WHAT-IS-HERE is export = 'see what is';

#| The 'harnesses:' row of a skill whose publisher named some.
sub harnesses-its-publisher-names(@harnesses --> Str) is export {
    @harnesses.join(', ') ~ ', by its publisher\'s word';
}

#| The 'harnesses:' row of a skill whose publisher named none.
constant HARNESSES-NOT-STATED is export = 'not stated';

#| The 'kept:' row of a skill with earlier versions beside it.
sub earlier-versions-kept(@versions --> Str) is export { "earlier versions {@versions.join(', ')}" }

#| The 'kept:' row of a skill installed once.
constant NO-EARLIER-VERSION is export = 'no earlier version';

#| The 'from:' row of a skill: its source, and how long ago it was installed.
sub from-and-when-installed($source, Str $age --> Str) is export { "$source, installed $age" }

#| Added to the 'from:' row of a skill a person made here.
sub made-by-its-maker($who --> Str) is export { "; made by $who" }

#| Added to the 'from:' row of a skill adopted from another.
sub adopted-from-another($id, $version --> Str) is export { "; adopted from {$id} v{$version}" }

#| The next step under `321 skills show`.
constant READ-ITS-WORDS is export = 'read its words';

# ------------------------------------------------------------ rolling one back

#| The next step when a rollback could not be done: nothing earlier is kept, or its copy is not sound.
constant SEE-WHAT-IS-KEPT is export = 'see what is kept';

#| The 'now:' row of a rollback.
sub now-the-copy-this-machine-kept($version --> Str) is export {
    "version $version, the copy this machine kept";
}

#| The 'was:' row of a rollback: the version left is not lost.
sub was-and-is-kept-too($version --> Str) is export {
    "version $version, kept too: installing it again brings it back";
}

#| The next step after a rollback.
constant SEE-IT is export = 'see it';

# ------------------------------------------------------------ removing one

#| The 'removed:' row.
sub removed-with-its-earlier-versions($id --> Str) is export { "$id and the earlier versions kept with it" }

#| The next step after a removal.
constant SEE-WHICH-SKILLS-ARE-LEFT is export = 'see what is left';

# ------------------------------------------------------------ making one

#| --from was the last word, with no file after it.
constant FROM-TAKES-THE-FILE-YOU-WROTE is export = '--from takes the SKILL.md you wrote';

#| --private and --shared were both given.
constant PRIVATE-OR-SHARED-NOT-BOTH is export = 'a skill made of lessons is --private or --shared, not both';

#| --private or --shared was given with a file the person wrote.
sub sharing-is-for-a-skill-of-lessons(Str $sharing --> Str) is export {
    "--$sharing is for a skill made of lessons; one you wrote yourself is yours to say";
}

#| The name, or what makes the skill, was left out.
constant SAY-ITS-NAME-AND-WHAT-MAKES-IT is export =
    'say its name, and the kept lessons or the file that make it: '
        ~ '321 skills make NAME LESSON...   or   321 skills make NAME --from FILE';

#| The next step when the file is not a skill in the open format.
constant SEE-THE-OPEN-SKILL-FORMAT is export = 'see the open skill format';

#| The next step when the lessons named cannot make a skill, or are too few.
constant SEE-THE-LESSONS-AND-THEIR-STATES is export = 'see the lessons and their states';

#| The 'skill:' row of one just made.
sub yours-on-this-machine($id, $version --> Str) is export { "$id version $version, yours, on this machine" }

#| The 'made of:' row of a skill made from a file.
sub made-of-the-words-of(Str $file --> Str) is export { "the words of $file, as you wrote them" }

#| The 'made of:' row of a skill made from kept lessons, which stay where they are.
sub made-of-kept-lessons(@lessons, Str $place --> Str) is export {
    "{many-of(@lessons.elems, 'kept lesson')} of $place: {@lessons.join(', ')}; "
        ~ "they stay there, and are still told to work there";
}

#| The label of the row that says who a skill made here is for.
constant WHO-IT-IS-FOR is export = 'who it is for:';

#| That row, for a skill made of confidential lessons.
sub confidential-to-its-owner($owner --> Str) is export {
    "confidential to {$owner}: given only to runs there, and never published";
}

#| That row, for a skill its maker may take anywhere.
sub yours-to-use-and-to-share(Str $who --> Str) is export {
    "yours to use anywhere and to share: you, $who, took these lessons' words wider by making it";
}

#| The 'use it:' row of a skill just made.
sub how-to-use-it-on-a-run($id --> Str) is export {
    "321 --skill {$id} <agent> <request...>; it adds no permission";
}

#| The next step after making a skill of confidential lessons.
constant GIVE-IT-TO-EVERY-RUN-WHERE-ALLOWED is export = 'give it to every run you start where it is allowed';

#| The next step after making any other skill.
constant GIVE-IT-TO-EVERY-RUN-ANYWHERE is export = 'give it to every run you start, in any repository';

# ------------------------------------------------------------ a draft for an agent

#| `321 skills draft` was asked without an agent.
constant SAY-WHICH-AGENT-TO-DRAFT-FOR is export = 'say which agent: 321 skills draft AGENT';

#| The 'not yet:' row: the agent has too few kept lessons here to make a skill.
sub too-few-kept-lessons-for-a-skill($kept, $agent --> Str) is export {
    "{many-of($kept, 'kept lesson')} for $agent in this repository; "
        ~ "a skill takes {SKILL-SUGGEST-AT} that can be shared";
}

# ------------------------------------------------------------ giving one to every run

#| `321 skills always` was asked without a skill, or with a word that is not 'off'.
constant SAY-WHICH-SKILL-TO-GIVE-ALWAYS is export = 'say which skill: 321 skills always PUBLISHER/NAME [off]';

#| The next step wherever the skills on this machine are what to look at.
constant SEE-THE-SKILLS-HERE is export = 'see the skills here';

#| The 'now:' row of a skill turned on for every run.
constant NOW-GIVEN-TO-EVERY-RUN is export =
    'given to every run you start on this machine, for every agent, as --skill would; it adds no permission';

#| The 'now:' row of a skill turned off again.
constant NOW-GIVEN-ONLY-WHERE-NAMED is export = 'given only to the runs you name it for with --skill';

#| The 'never:' row: an issued package is never added to.
constant NEVER-ADDED-TO-AN-ISSUED-PACKAGE is export =
    'added to a package a work system issued: that package is run as it was issued';

#| The next step after turning one on.
constant STOP-GIVING-IT-TO-EVERY-RUN is export = 'stop giving it to every run';

# ------------------------------------------------------------ publishing one

#| `321 skills publish` was asked without a skill.
sub say-which-skill-to-publish(Str $publisher --> Str) is export {
    "say which skill: 321 skills publish {$publisher}/NAME";
}

#| The label of the row that says what the registry now holds.
constant AT-THE-REGISTRY is export = 'at the registry:';

#| Ends that row when publishing made the skill there.
constant NEW-AT-THE-REGISTRY is export = 'new';

#| Ends that row when publishing made a version of one already there.
constant A-NEW-VERSION-AT-THE-REGISTRY is export = 'a new version';

#| Ends that row when the registry already held these words.
constant UNCHANGED-AT-THE-REGISTRY is export = 'unchanged: it already says this';

#| The label of the row that says who can see a published skill.
constant WHO-SEES-IT is export = 'who sees it:';

#| That row, for a skill its publisher made public.
constant EVERYONE-SEES-IT is export = 'everyone: it is public';

#| That row, for a skill still private to the account that published it.
constant ONLY-YOUR-ACCOUNT-SEES-IT is export =
    'your account only; a person makes it public on the registry\'s site';

#| The next step after publishing.
constant DECIDE-WHO-MAY-USE-IT is export = 'decide who may use it';

# ------------------------------------------------------------ checking one against the open format

#| `321 skills check` was asked without a skill or a folder.
constant SAY-WHICH-SKILL-OR-FOLDER-TO-CHECK is export =
    'say which skill or folder: 321 skills check PUBLISHER/NAME|FOLDER';

#| The title of a check that found problems.
sub it-fails-the-open-format($skill --> Str) is export { "$skill does not meet the open skill format" }

#| The next step then: where the format is written down.
constant THE-FORMAT-IS-WRITTEN-AT is export = 'the format';

#| The title of a check that found none.
sub it-meets-the-open-format($skill --> Str) is export { "$skill meets the open skill format" }

#| The '✓' row: what was checked.
constant WHAT-THE-FORMAT-ASKS is export =
    'frontmatter, name, description and fields as agentskills.io/specification asks';

#| Under the 'look at:' rows: they are for reading, and their absence proves nothing.
constant THINGS-TO-READ-NOT-A-FINDING is export =
    'these are things to read, found by pattern; none found would not show a skill is safe';

#| The next step after a check that passed.
constant PUT-IT-WHERE-HARNESSES-LOAD-SKILLS is export = 'put it where other harnesses load skills';

#| What to do with a folder that is no installed skill, so cannot be exported by name.
constant COPY-THE-FOLDER-INTO-A-HARNESS is export = 'copy the folder into a harness\'s skills folder';

# ------------------------------------------------------------ exporting one

#| `321 skills export` was asked without a skill and a folder.
constant SAY-WHICH-SKILL-AND-WHERE is export = 'say which skill and where: 321 skills export PUBLISHER/NAME FOLDER';

#| The 'format:' row of an export.
constant THE-AGENT-SKILLS-FORMAT is export =
    'Agent Skills (agentskills.io): a folder with SKILL.md, '
        ~ 'frontmatter naming it and saying when to use it';

#| The next step after an export.
constant A-HARNESS-LOADS-IT-FROM-ITS-FOLDER is export =
    'a harness that reads skills loads it from its skills folder, e.g. Claude Code';
