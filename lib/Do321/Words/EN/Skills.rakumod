# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Skills;

# What 321 says under the key 'skills.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== skills ====================

    # ---- a word it does not know

    # The word after `321 skills` is none of the things it can be asked.
    'skills.not-a-skills-word' =>
        'it is available, install, show, rollback, remove, make, draft, always, publish, export or check,'
            ~ ' not \'{word}\'',

    # ---- what a skill asks for

    # The label of the row that says what a skill asks of a run.
    'skills.it-asks-for' =>
        'it asks for:',

    # A skill that requires nothing of the run it is given to.
    'skills.asks-nothing-more' =>
        'nothing beyond the run\'s own grants',

    # A skill that requires capabilities: it names them, and grants none.
    'skills.asks-for-these' =>
        '{requires} (it works only where the run is granted these; it grants none)',

    # ---- the skills here

    # The title of `321 skills` when there are some.
    'skills.skills-here' => %(
        one   => '{n} skill here',
        other => '{n} skills here',
    ),

    # Added to that title when some go with every run.
    'skills.given-to-every-run' =>
        ', {skills} given to every run you start',

    # The title of `321 skills` on a machine with none.
    'skills.no-skills-here-yet' =>
        'none here yet',

    # The note beside a skill in the list that goes with every run.
    'skills.given-always' =>
        'always',

    # The next step under a list with skills in it.
    'skills.give-one-to-a-run' =>
        'give one to a run; it adds no permission',

    # How a run is given a skill, with the agent and the request left blank.
    'skills.a-run-with-the-skill' =>
        '321 --skill {id} <agent> <request...>',

    # The next step under an empty list, and after an install that failed.
    'skills.see-what-the-registry-offers' =>
        'see what the registry offers you',

    # ---- what the registry offers

    # The title of `321 skills available` before the registry was ever read.
    'skills.the-registry-is-not-read-yet' =>
        'the registry has not been read yet',

    # The next step then.
    'skills.read-what-you-may-see' =>
        'read what you may see',

    # The title of `321 skills available`: how many, and how old the reading is.
    'skills.offered-as-the-registry-was' => %(
        one   => '{n} skill, as the registry was {age}',
        other => '{n} skills, as the registry was {age}',
    ),

    # The mark beside an offered skill that is here at that version.
    'skills.already-here' =>
        'here',

    # The mark beside an offered skill that is here at another version.
    'skills.here-at-version' =>
        'here: v{version}',

    # The next step under the skills the registry offers.
    'skills.install-one-by-name' =>
        'install one by name',

    # The next step when the registry offers none.
    'skills.read-the-registry-again' =>
        'read the registry again',

    # ---- installing one

    # Install, show, rollback and remove were asked without naming a skill.
    'skills.say-which-skill-to' =>
        'say which skill: 321 skills {verb} PUBLISHER/NAME',

    # A skill and its version, as the 'skill:' row and the registry's row say it.
    'skills.skill-at-version' =>
        '{id} version {version}',

    # The 'checked:' row of an install: the digest is shown by its first characters.
    'skills.its-text-matches-the-digest' =>
        'its text matches the digest the registry gave ({digest-start}…)',

    # The 'kept:' row of an install that replaced an earlier version.
    'skills.kept-the-version-it-replaced' =>
        'version {version}, which it replaced; 321 skills rollback {id} puts it back',

    # The next step after an install.
    'skills.give-a-skill-to-a-run' =>
        'give it to a run; it adds no permission',

    # ---- one that is here

    # Show, rollback or remove named a skill this machine does not have.
    'skills.not-installed-here' =>
        '{id} is not installed here',

    # The next step then.
    'skills.see-what-is-here' =>
        'see what is',

    # The 'harnesses:' row of a skill whose publisher named some.
    'skills.harnesses-its-publisher-names' =>
        '{harnesses}, by its publisher\'s word',

    # The 'harnesses:' row of a skill whose publisher named none.
    'skills.harnesses-not-stated' =>
        'not stated',

    # The 'kept:' row of a skill with earlier versions beside it.
    'skills.earlier-versions-kept' =>
        'earlier versions {versions}',

    # The 'kept:' row of a skill installed once.
    'skills.no-earlier-version' =>
        'no earlier version',

    # The 'from:' row of a skill: its source, and how long ago it was installed.
    'skills.from-and-when-installed' =>
        '{source}, installed {age}',

    # Added to the 'from:' row of a skill a person made here.
    'skills.made-by-its-maker' =>
        '; made by {who}',

    # Added to the 'from:' row of a skill adopted from another.
    'skills.adopted-from-another' =>
        '; adopted from {id} v{version}',

    # The next step under `321 skills show`.
    'skills.read-its-words' =>
        'read its words',

    # ---- rolling one back

    # The next step when a rollback could not be done: nothing earlier is kept, or its copy is not sound.
    'skills.see-what-is-kept' =>
        'see what is kept',

    # The 'now:' row of a rollback.
    'skills.now-the-copy-this-machine-kept' =>
        'version {version}, the copy this machine kept',

    # The 'was:' row of a rollback: the version left is not lost.
    'skills.was-and-is-kept-too' =>
        'version {version}, kept too: installing it again brings it back',

    # The next step after a rollback.
    'skills.see-it' =>
        'see it',

    # ---- removing one

    # The 'removed:' row.
    'skills.removed-with-its-earlier-versions' =>
        '{id} and the earlier versions kept with it',

    # The next step after a removal.
    'skills.see-which-skills-are-left' =>
        'see what is left',

    # ---- making one

    # --from was the last word, with no file after it.
    'skills.from-takes-the-file-you-wrote' =>
        '--from takes the SKILL.md you wrote',

    # --private and --shared were both given.
    'skills.private-or-shared-not-both' =>
        'a skill made of lessons is --private or --shared, not both',

    # --private or --shared was given with a file the person wrote.
    'skills.sharing-is-for-a-skill-of-lessons' =>
        '--{sharing} is for a skill made of lessons; one you wrote yourself is yours to say',

    # The name, or what makes the skill, was left out.
    'skills.say-its-name-and-what-makes-it' =>
        'say its name, and the kept lessons or the file that make it: 321 skills make NAME LESSON...   or'
            ~ '   321 skills make NAME --from FILE',

    # The next step when the file is not a skill in the open format.
    'skills.see-the-open-skill-format' =>
        'see the open skill format',

    # The next step when the lessons named cannot make a skill, or are too few.
    'skills.see-the-lessons-and-their-states' =>
        'see the lessons and their states',

    # The 'skill:' row of one just made.
    'skills.yours-on-this-machine' =>
        '{id} version {version}, yours, on this machine',

    # The 'made of:' row of a skill made from a file.
    'skills.made-of-the-words-of' =>
        'the words of {file}, as you wrote them',

    # The label of the row that says who a skill made here is for.
    'skills.who-it-is-for' =>
        'who it is for:',

    # That row, for a skill made of confidential lessons.
    'skills.confidential-to-its-owner' =>
        'confidential to {owner}: given only to runs there, and never published',

    # That row, for a skill its maker may take anywhere.
    'skills.yours-to-use-and-to-share' =>
        'yours to use anywhere and to share: you, {who}, took these lessons\' words wider by making it',

    # The 'use it:' row of a skill just made.
    'skills.how-to-use-it-on-a-run' =>
        '321 --skill {id} <agent> <request...>; it adds no permission',

    # The next step after making a skill of confidential lessons.
    'skills.give-it-to-every-run-where-allowed' =>
        'give it to every run you start where it is allowed',

    # The next step after making any other skill.
    'skills.give-it-to-every-run-anywhere' =>
        'give it to every run you start, in any repository',

    # ---- a draft for an agent

    # `321 skills draft` was asked without an agent.
    'skills.say-which-agent-to-draft-for' =>
        'say which agent: 321 skills draft AGENT',

    # The 'not yet:' row: the agent has too few kept lessons here to make a skill.
    'skills.too-few-kept-lessons-for-a-skill' => %(
        one   => '{n} kept lesson for {agent} in this repository; a skill takes 3 that can be shared',
        other => '{n} kept lessons for {agent} in this repository; a skill takes 3 that can be shared',
    ),

    # ---- giving one to every run

    # `321 skills always` was asked without a skill, or with a word that is not 'off'.
    'skills.say-which-skill-to-give-always' =>
        'say which skill: 321 skills always PUBLISHER/NAME [off]',

    # The next step wherever the skills on this machine are what to look at.
    'skills.see-the-skills-here' =>
        'see the skills here',

    # The 'now:' row of a skill turned on for every run.
    'skills.now-given-to-every-run' =>
        'given to every run you start on this machine, for every agent, as --skill would; it adds no'
            ~ ' permission',

    # The 'now:' row of a skill turned off again.
    'skills.now-given-only-where-named' =>
        'given only to the runs you name it for with --skill',

    # The 'never:' row: an issued package is never added to.
    'skills.never-added-to-an-issued-package' =>
        'added to a package a work system issued: that package is run as it was issued',

    # The next step after turning one on.
    'skills.stop-giving-it-to-every-run' =>
        'stop giving it to every run',

    # ---- publishing one

    # `321 skills publish` was asked without a skill.
    'skills.say-which-skill-to-publish' =>
        'say which skill: 321 skills publish {publisher}/NAME',

    # The label of the row that says what the registry now holds.
    'skills.at-the-registry' =>
        'at the registry:',

    # Ends that row when publishing made the skill there.
    'skills.new-at-the-registry' =>
        'new',

    # Ends that row when publishing made a version of one already there.
    'skills.a-new-version-at-the-registry' =>
        'a new version',

    # Ends that row when the registry already held these words.
    'skills.unchanged-at-the-registry' =>
        'unchanged: it already says this',

    # The label of the row that says who can see a published skill.
    'skills.who-sees-it' =>
        'who sees it:',

    # That row, for a skill its publisher made public.
    'skills.everyone-sees-it' =>
        'everyone: it is public',

    # That row, for a skill still private to the account that published it.
    'skills.only-your-account-sees-it' =>
        'your account only; a person makes it public on the registry\'s site',

    # The next step after publishing.
    'skills.decide-who-may-use-it' =>
        'decide who may use it',

    # ---- checking one against the open format

    # `321 skills check` was asked without a skill or a folder.
    'skills.say-which-skill-or-folder-to-check' =>
        'say which skill or folder: 321 skills check PUBLISHER/NAME|FOLDER',

    # The title of a check that found problems.
    'skills.it-fails-the-open-format' =>
        '{skill} does not meet the open skill format',

    # The next step then: where the format is written down.
    'skills.the-format-is-written-at' =>
        'the format',

    # The title of a check that found none.
    'skills.it-meets-the-open-format' =>
        '{skill} meets the open skill format',

    # The '✓' row: what was checked.
    'skills.what-the-format-asks' =>
        'frontmatter, name, description and fields as agentskills.io/specification asks',

    # Under the 'look at:' rows: they are for reading, and their absence proves nothing.
    'skills.things-to-read-not-a-finding' =>
        'these are things to read, found by pattern; none found would not show a skill is safe',

    # The next step after a check that passed.
    'skills.put-it-where-harnesses-load-skills' =>
        'put it where other harnesses load skills',

    # What to do with a folder that is no installed skill, so cannot be exported by name.
    'skills.copy-the-folder-into-a-harness' =>
        'copy the folder into a harness\'s skills folder',

    # ---- exporting one

    # `321 skills export` was asked without a skill and a folder.
    'skills.say-which-skill-and-where' =>
        'say which skill and where: 321 skills export PUBLISHER/NAME FOLDER',

    # The 'format:' row of an export.
    'skills.the-agent-skills-format' =>
        'Agent Skills (agentskills.io): a folder with SKILL.md, frontmatter naming it and saying when to'
            ~ ' use it',

    # The next step after an export.
    'skills.a-harness-loads-it-from-its-folder' =>
        'a harness that reads skills loads it from its skills folder, e.g. Claude Code',

    # ---- making one

    # The 'made of:' row of a skill made from kept lessons, which stay where they are.
    'skills.made-of-kept-lessons' => %(
        one   => '{n} kept lesson of {place}: {lessons}; they stay there, and are still told to work there',
        other => '{n} kept lessons of {place}: {lessons}; they stay there, and are still told to work there',
    ),

    # ==================== skills.bundle ====================

    # ---- a path a bundle may not hold

    # A file with no path at all.
    'skills.bundle.a-path-is-empty' =>
        'a path is empty',

    # A path longer than a bundle carries.
    'skills.bundle.path-is-too-long' =>
        '\'{p}\' is longer than {most} bytes',

    # A path from the root of a disk.
    'skills.bundle.path-is-absolute' =>
        '\'{p}\' is an absolute path',

    # A path with a backslash or a control character in it.
    'skills.bundle.path-has-a-backslash-or-control' =>
        '\'{p}\' has a backslash or a control character',

    # A path with more folders in it than a bundle carries.
    'skills.bundle.path-is-too-deep' =>
        '\'{p}\' is more than {most} folders deep',

    # A path with `..` in it.
    'skills.bundle.path-climbs-out' =>
        '\'{p}\' climbs out of the skill\'s folder',

    # A path with `//` or `/./` in it.
    'skills.bundle.path-has-an-empty-or-dot-segment' =>
        '\'{p}\' has an empty or dot segment',

    # A path with a name no machine can be trusted to keep.
    'skills.bundle.path-has-a-name-outside-the-letters' =>
        '\'{p}\' has a name outside letters, digits, dot, underscore and hyphen',

    # ---- a set of files as a bundle

    # More files than a bundle holds, with how many there are.
    'skills.bundle.bundle-has-too-many-files' =>
        'a bundle holds at most {most} files, and this has {has}',

    # The same, said once while a folder is read, before the count is known.
    'skills.bundle.bundle-holds-at-most' =>
        'a bundle holds at most {most} files',

    # Two paths a case-blind disk would make one.
    'skills.bundle.same-path-but-for-case' =>
        '\'{p}\' and \'{other}\' are the same path but for case',

    # One file past the size a file may be.
    'skills.bundle.file-is-past-the-size' =>
        '\'{p}\' is {n} bytes, past the {most} a file may be',

    # The whole bundle past the size one may be.
    'skills.bundle.bundle-is-past-the-size' =>
        'the bundle is {total} bytes, past the {most} one may be',

    # SKILL.md's bytes are not text.
    'skills.bundle.skill-md-is-not-utf8' =>
        'SKILL.md is not UTF-8 text',

    # ---- a folder being read

    # What was named as a skill's folder is a link.
    'skills.bundle.skill-folder-is-a-link' =>
        '{dir} is a link: a skill\'s folder may not be one',

    # A link inside the folder: a problem, never skipped.
    'skills.bundle.bundle-holds-files-not-links' =>
        '\'{rel}\' is a link: a bundle holds files, not links',

    # Something inside that is neither a file nor a folder.
    'skills.bundle.not-a-regular-file-in-the-bundle' =>
        '\'{rel}\' is not a regular file',

    # ---- making a release's manifest

    # A way of starting a skill that is none of the three.
    'skills.bundle.may-be-started-as' =>
        'a skill may be started as explicit, model or both, not \'{invocation}\'',

    # ---- a manifest as a document

    # What was read as a manifest is not even an object.
    'skills.bundle.manifest-is-not-a-json-object' =>
        'the manifest is not a JSON object',

    # The manifest is of some other schema.
    'skills.bundle.manifest-schema-is-not' =>
        'the manifest\'s schema is \'{schema}\', not {wanted}',

    # The manifest does not say which skill it is of.
    'skills.bundle.manifest-names-no-id' =>
        'the manifest names no id',

    # The manifest does not say which version it is.
    'skills.bundle.manifest-names-no-version' =>
        'the manifest names no version',

    # The manifest has no file in it.
    'skills.bundle.manifest-lists-no-files' =>
        'the manifest lists no files',

    # A file the manifest lists without a digest to check it by.
    'skills.bundle.listed-file-has-no-digest' =>
        '\'{path}\' has no sha256 digest',

    # A file the manifest lists without its size.
    'skills.bundle.listed-file-has-no-size' =>
        '\'{path}\' has no size',

    # The manifest's way of starting the skill is none of the three.
    'skills.bundle.manifest-invocation-is-not-one' =>
        'the manifest\'s invocation is \'{inv}\', not explicit, model or both',

    # The digest the manifest states is not the digest of its own lines.
    'skills.bundle.manifest-digest-is-not-its-own' =>
        'the manifest\'s digest is not the one its own lines give (it says {want}, they give {got})',

    # ---- keeping a bundle

    # A version whose name cannot be a folder's.
    'skills.bundle.cannot-name-a-kept-version' =>
        '\'{version}\' cannot name a kept version',

    # The manifest sent with a bundle is not sound: everything wrong with it.
    'skills.bundle.bundles-manifest-is-not-sound' =>
        'the bundle\'s manifest is not sound: {problems}',

    # A file the manifest names did not come.
    'skills.bundle.named-file-was-not-sent' =>
        'the file {path} named in the manifest was not sent',

    # A file came at a size the manifest does not give.
    'skills.bundle.file-is-not-the-size-stated' =>
        '{path} is {bytes} bytes, and the manifest says {stated}: not installed',

    # A file came whose bytes are not the ones the manifest names.
    'skills.bundle.file-does-not-match-its-digest' =>
        '{path} does not match its digest (wanted {wanted}, got {got}): not installed',

    # A file came that the manifest does not name.
    'skills.bundle.file-sent-is-not-in-the-manifest' =>
        'the file {extra} was sent and is not in the manifest: not installed',

    # The copy was built and could not be moved into its place.
    'skills.bundle.could-not-put-the-bundle-in-place' =>
        'could not put the bundle in place at {dir}',

    # The same version is kept here already with other content: a release never changes.
    'skills.bundle.kept-with-another-digest' =>
        '{id} version {version} is kept here with another digest ({kept-digest}): a release never'
            ~ ' changes, so this is not it',

    # The digest kept, where none was.
    'skills.bundle.kept-with-another-digest.none' =>
        'none',

    # ---- the copy kept here

    # Nothing of that skill at that version is on this machine.
    'skills.bundle.no-bundle-is-kept-here' =>
        'no bundle of {id} version {version} is kept here',

    # A problem with the manifest kept beside the copy, said as that.
    'skills.bundle.about-the-kept-manifest' =>
        'the kept manifest: {problem}',

    # A kept file that is now a link.
    'skills.bundle.kept-file-was-replaced-by-a-link' =>
        '{path} was replaced by a link',

    # A kept file that is no longer there.
    'skills.bundle.kept-file-is-gone' =>
        '{path} is gone',

    # A kept file whose bytes have changed.
    'skills.bundle.kept-file-no-longer-matches' =>
        '{path} no longer matches its digest',

    # A file beside the kept ones that no manifest names.
    'skills.bundle.file-was-added-to-the-copy' =>
        '{rel} was added and is in no manifest',

    # ---- one file of a kept bundle

    # A path asked for that the release's manifest does not list.
    'skills.bundle.not-a-file-of-the-release' =>
        '{path} is not a file of {id} version {version}',

    # The kept copy of a file is a link, a folder or gone.
    'skills.bundle.kept-copy-is-not-a-plain-file' =>
        'the kept copy of {path} is not a plain file',

    # The kept copy of a file is not the bytes that were released.
    'skills.bundle.kept-copy-no-longer-matches' =>
        'the kept copy of {path} no longer matches its digest',

    # ---- writing a bundle out

    # The copy here has been changed, so it is not written out as the release.
    'skills.bundle.copy-here-is-not-the-release' =>
        'the copy of {id} version {version} here is not the release: {problems}',

    # The place to write the skill's folder into is not there.
    'skills.bundle.there-is-no-folder-at' =>
        'there is no folder at {to}',

    # A different folder of the skill's name is already there: it is not replaced.
    'skills.bundle.already-there-and-not-this-release' =>
        '{dir} is already there and is not this release: move it away, or write the skill somewhere else',

    # The folder was built and could not be moved into its place.
    'skills.bundle.could-not-write-the-folder' =>
        'could not write {dir}',

    # ---- an archive from the registry

    # What came is not shaped as an archive of a bundle.
    'skills.bundle.not-a-skill-bundle-archive' =>
        'what the registry sent is not a skill bundle archive',

    # The archive carries a path a bundle may not hold: why not.
    'skills.bundle.archive-holds-a-path-it-may-not' =>
        'the archive holds a path a bundle may not: {why}',

    # The archive carries one path twice.
    'skills.bundle.archive-holds-a-path-twice' =>
        'the archive holds {p} twice',

    # A file in the archive cannot be decoded.
    'skills.bundle.archives-copy-is-not-base64' =>
        'the archive\'s copy of {p} is not base64',

    # ==================== skills.format ====================

    # ---- the folder

    # There is nothing where the skill's folder was said to be.
    'skills.format.skill-path-does-not-exist' =>
        'Path does not exist: {dir}',

    # What was named as a skill's folder is not a folder.
    'skills.format.skill-path-is-not-a-directory' =>
        'Not a directory: {dir}',

    # The folder holds no SKILL.md.
    'skills.format.missing-skill-md' =>
        'Missing required file: SKILL.md',

    # ---- the frontmatter

    # SKILL.md does not open with a `---` line.
    'skills.format.must-start-with-frontmatter' =>
        'SKILL.md must start with YAML frontmatter (---)',

    # The frontmatter is opened and never closed.
    'skills.format.frontmatter-is-not-closed' =>
        'SKILL.md frontmatter not properly closed with ---',

    # The frontmatter is YAML outside the strict part the format takes.
    'skills.format.frontmatter-is-not-strict-yaml' =>
        'Invalid YAML in frontmatter: only plain, quoted and block values, with one level of nesting, are'
            ~ ' allowed (no flow style, anchors or tags)',

    # A key is given twice, at the top or one level down (`metadata.key`).
    'skills.format.frontmatter-key-is-given-twice' =>
        'Invalid YAML in frontmatter: the key \'{key}\' is given twice',

    # ---- the name

    # The frontmatter gives no name.
    'skills.format.name-field-is-missing' =>
        'Missing required field in frontmatter: name',

    # The name is there and empty, or not a string.
    'skills.format.name-must-be-a-non-empty-string' =>
        'Field \'name\' must be a non-empty string',

    # The name is longer than the format allows.
    'skills.format.skill-name-exceeds-its-limit' =>
        'Skill name \'{n}\' exceeds {limit} character limit ({chars} chars)',

    # The name has a capital in it.
    'skills.format.skill-name-must-be-lowercase' =>
        'Skill name \'{n}\' must be lowercase',

    # The name begins or ends with a hyphen.
    'skills.format.name-cannot-start-or-end-with-a-hyphen' =>
        'Skill name cannot start or end with a hyphen',

    # The name has two hyphens together.
    'skills.format.name-cannot-contain-consecutive-hyphens' =>
        'Skill name cannot contain consecutive hyphens',

    # The name holds something other than letters, digits and hyphens.
    'skills.format.skill-name-contains-invalid-characters' =>
        'Skill name \'{n}\' contains invalid characters. Only letters, digits, and hyphens are allowed.',

    # The skill is not named as the folder it is in.
    'skills.format.directory-must-match-skill-name' =>
        'Directory name \'{folder}\' must match skill name \'{n}\'',

    # ---- the description

    # The frontmatter gives no description.
    'skills.format.description-field-is-missing' =>
        'Missing required field in frontmatter: description',

    # The description is there and empty, or not a string.
    'skills.format.description-must-be-a-non-empty-string' =>
        'Field \'description\' must be a non-empty string',

    # The description is longer than the format allows.
    'skills.format.description-exceeds-its-limit' =>
        'Description exceeds {limit} character limit ({chars} chars)',

    # ---- the compatibility

    # The compatibility is given as something other than a string.
    'skills.format.compatibility-must-be-a-string' =>
        'Field \'compatibility\' must be a string',

    # The compatibility is longer than the format allows.
    'skills.format.compatibility-exceeds-its-limit' =>
        'Compatibility exceeds {limit} character limit ({chars} chars)',

    # ---- the frontmatter

    # The frontmatter has fields the format does not know: which, and the ones it does.
    'skills.format.unexpected-frontmatter-fields' =>
        'Unexpected fields in frontmatter: {extra}. Only {allowed} are allowed.',

    # ==================== skills.promote ====================

    # ---- a skill that is not here

    # A check was asked of something that is neither a kept skill nor a folder.
    'skills.promote.not-a-skill-here-nor-a-folder' =>
        '{what} is not a skill on this machine, nor a folder: 321 skills lists them',

    # Something was asked of a skill this machine does not keep.
    'skills.promote.not-a-skill-on-this-machine' =>
        '{id} is not a skill on this machine: 321 skills lists them',

    # ---- what a check warns of

    # A file that could be run: said so nobody takes the check for a run.
    'skills.promote.is-a-script-nothing-ran' =>
        '{p} is a script: it runs only if a run is granted what running it takes, and nothing here ran it',

    # A file that pipes a download into a shell.
    'skills.promote.fetches-something-and-runs-it' =>
        '{p} fetches something and runs it',

    # A file that tells whoever reads it to ignore its instructions.
    'skills.promote.tells-its-reader-to-set-aside' =>
        '{p} tells its reader to set aside what it was told',

    # ---- the text of a skill made of lessons

    # Under the description, before the lessons: what they are and are not.
    'skills.promote.what-was-learnt-and-its-limits' =>
        'What was learnt doing this work, kept because the runs bore it out. It is advice on how to work:'
            ~ ' it grants nothing, and never overrides the task or its limits.',

    # Before a lesson's words, when it says when it applies.
    'skills.promote.when-the-lesson-applies' =>
        'When {condition}: ',

    # After a lesson's words, when it says why.
    'skills.promote.because-the-lesson-says' =>
        ' (because {because})',

    # The last line: the lessons it was made from, by their ids.
    'skills.promote.made-from-the-lessons' =>
        'Made from lessons {ids}.',

    # ---- what a skill made of lessons says of itself

    # The description it gets when the person gave none.  A draft offered
    # elsewhere always says "lessons"; one made here says "1 lesson".
    'skills.promote.how-the-agent-works.one-is-a-lesson' => %(
        one   => 'How {who} works, from {n} lesson kept by its runs. Use when giving {who} work of this kind.',
        other => 'How {who} works, from {n} lessons kept by its runs. Use when giving {who} work of this kind.',
    ),

    # The description it gets when the person gave none.  A draft offered
    # elsewhere always says "lessons"; one made here says "1 lesson".
    'skills.promote.how-the-agent-works.not-one-is-a-lesson' =>
        'How {who} works, from {lessons} lessons kept by its runs. Use when giving {who} work of this kind.',

    # ---- why a skill is not made

    # Asked for as something other than private or shared.
    'skills.promote.private-or-shared-not' =>
        'a skill made of lessons is private or shared, not \'{sharing}\'',

    # The name given cannot be a skill's.
    'skills.promote.not-a-skill-name' =>
        '\'{name}\' is not a skill name: 2 to 48 lowercase letters, numbers and single hyphens, not'
            ~ ' starting or ending with one',

    # No lesson was named to make it of.
    'skills.promote.name-the-lessons-that-make-it' =>
        'name the lessons that make it: 321 lessons lists them',

    # There is no repository here, so no lessons.
    'skills.promote.no-lessons-here-to-make-a-skill-of' =>
        'this directory is in no repository, so there are no lessons here to make a skill of',

    # A private skill made of lessons from more than one scope: which.
    'skills.promote.private-skill-has-one-scope' =>
        'a private skill is confidential to one scope, and these lessons belong to more than one: {scopes}',

    # The description is too long for the registry to take.
    'skills.promote.description-is-too-long-for-the-registry' =>
        'the description is longer than the 300 characters the registry takes',

    # The text made from the lessons would not pass the open format.
    'skills.promote.skill-made-would-not-meet-the-format' =>
        'the skill made would not meet the open format: {problems}',

    # A lesson named that is not among those in reach.
    'skills.promote.no-lesson-here-is-called' =>
        'no lesson here is called \'{id}\'',

    # A lesson still on trial: how it comes to be kept.
    'skills.promote.lesson-is-on-trial' =>
        'lesson {id} is on trial: it goes into a skill once the runs or a person have kept it (321'
            ~ ' lessons keep {id})',

    # A lesson that was found wanting.
    'skills.promote.lesson-was-reverted' =>
        'lesson {id} was reverted: it is not advice anyone should be given',

    # A lesson whose words show somebody's machine or account: what was found.
    'skills.promote.lesson-cannot-go-into-a-shared-skill' =>
        'lesson {id} cannot go into a skill that may be shared: {why}. --private keeps the skill to where'
            ~ ' the lesson belongs',

    # A skill to be made from a file, and no file is there.
    'skills.promote.there-is-no-file-at' =>
        'there is no file at {file}',

    # The SKILL.md a person wrote does not pass the open format.
    'skills.promote.does-not-meet-the-open-skill-format' =>
        '{file} does not meet the open skill format: {problems}',

    # The folder a person wrote is not one a release can be made of.
    'skills.promote.cannot-be-made-a-skill' =>
        '{dir} cannot be made a skill: {problems}',

    # ---- why a skill is not given to work here

    # Confidential to a knowledge store that policy here does not name.
    'skills.promote.confidential-to-a-store-not-named-here' =>
        '{id} is confidential to {store}, and policy here names no knowledge store of that name',

    # Confidential to a store that does not serve this repository.
    'skills.promote.confidential-to-a-store-not-serving-here' =>
        '{id} is confidential to {store}, which does not list this repository among the places that may'
            ~ ' draw on it',

    # Confidential to a repository, and the work is in another.
    'skills.promote.confidential-to-another-place' =>
        '{id} is confidential to {owner}, and this work is somewhere else',

    # Whose it is, where its record does not say.
    'skills.promote.confidential-to-another-place.where' =>
        'the repository it was made in',

    # ---- why a skill is not published

    # Only a person's own skill is published from here.
    'skills.promote.not-yours-to-publish' =>
        '{id} is not yours to publish: only a skill of your own, {publisher}/NAME, is published from here',

    # The words kept are no longer the ones the skill was made with.
    'skills.promote.copy-no-longer-matches-make-it-again' =>
        'the copy of {id} here no longer matches its digest: make it again',

    # A private skill is never published: how a shared one comes to be.
    'skills.promote.confidential-so-not-published' =>
        '{id} is confidential to {owner}: it was made private from lessons there, and is not published. A'
            ~ ' person who may share those lessons makes it again with --shared',

    # Whose it is, where its record does not say.
    'skills.promote.confidential-so-not-published.where' =>
        'where it was made',

    # The skill's words, or one of its files, show somebody's machine or
    # account: what was found, and in which file where it was a file.
    'skills.promote.cannot-be-shared' =>
        '{id} cannot be shared: {why}',

    # The same, naming the file of the bundle the private thing is in.
    'skills.promote.cannot-be-shared.in-a-file' =>
        '{id} cannot be shared: {in-file}: {why}',

    # Publishing with no token to say whose account it is.
    'skills.promote.publishing-needs-your-registry-token' =>
        'publishing needs your registry token: 321 registry token',

    # The files kept are not the ones the skill was made with.
    'skills.promote.copy-is-not-what-was-made' =>
        'the copy of {id} here is not what was made: {problems}. Make it again',

    # The note the registry keeps with the version it is sent.
    'skills.promote.the-version-published-from-here' =>
        'version {version}, published from 321',

    # ---- what a skill made of lessons says of itself

    # Who the skill is about: its lessons' agents by name, or no one in particular.
    'skills.promote.who-the-lessons-are-about.an-agent' =>
        'an agent',

    # What joins the names where the lessons are about more than one.
    'skills.promote.who-the-lessons-are-about.and' =>
        ' and ',

    # Its purpose, as the registry shows it.
    'skills.promote.made-from-lessons-kept-by-the-runs' => %(
        one   => 'Made from a lesson kept by the runs.',
        other => 'Made from lessons kept by the runs.',
    ),
;

#| The English catalogue of the part 'skills': each key, and its words.
sub skills-in-english(--> Hash) is export { %in-english }
