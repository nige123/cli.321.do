# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is wrong with a skill against the open Agent Skills format, each
# problem in the words the format's reference validator (skills-ref) uses
# for it, so a person who knows one checker reads the other.  The sentences
# live here, apart from the logic that chooses them:
# lib/Do321/Skill/Format.rakumod decides which one is said, and when, and
# lib/Do321/Skill/Bundle.rakumod says the three about a folder in the same
# words.  A sentence with something in it is a sub named for the moment it
# is said; a sentence that never changes is a constant.
#
# These are skills-ref's words: rewrite one only to follow skills-ref.
# t/47-skill-format.rakutest pins them.
unit module Do321::Skill::Format::Words;

# ------------------------------------------------------------ the folder

#| There is nothing where the skill's folder was said to be.
sub skill-path-does-not-exist($dir --> Str) is export {
    "Path does not exist: $dir";
}

#| What was named as a skill's folder is not a folder.
sub skill-path-is-not-a-directory($dir --> Str) is export {
    "Not a directory: $dir";
}

#| The folder holds no SKILL.md.
constant MISSING-SKILL-MD is export = 'Missing required file: SKILL.md';

# ------------------------------------------------------------ the frontmatter

#| SKILL.md does not open with a `---` line.
constant MUST-START-WITH-FRONTMATTER is export = 'SKILL.md must start with YAML frontmatter (---)';

#| The frontmatter is opened and never closed.
constant FRONTMATTER-IS-NOT-CLOSED is export = 'SKILL.md frontmatter not properly closed with ---';

#| The frontmatter is YAML outside the strict part the format takes.
constant FRONTMATTER-IS-NOT-STRICT-YAML is export =
    'Invalid YAML in frontmatter: only plain, quoted and block values, with one level of nesting, '
        ~ 'are allowed (no flow style, anchors or tags)';

#| A key is given twice, at the top or one level down (`metadata.key`).
sub frontmatter-key-is-given-twice($key --> Str) is export {
    "Invalid YAML in frontmatter: the key '$key' is given twice";
}

#| The frontmatter has fields the format does not know: which, and the ones it does.
sub unexpected-frontmatter-fields(@extra, @allowed --> Str) is export {
    "Unexpected fields in frontmatter: {@extra.join(', ')}. "
        ~ "Only {@allowed.sort.map({ "'$_'" }).join(', ')} are allowed.";
}

# ------------------------------------------------------------ the name

#| The frontmatter gives no name.
constant NAME-FIELD-IS-MISSING is export = 'Missing required field in frontmatter: name';

#| The name is there and empty, or not a string.
constant NAME-MUST-BE-A-NON-EMPTY-STRING is export = "Field 'name' must be a non-empty string";

#| The name is longer than the format allows.
sub skill-name-exceeds-its-limit($n, $limit, $chars --> Str) is export {
    "Skill name '$n' exceeds $limit character limit ($chars chars)";
}

#| The name has a capital in it.
sub skill-name-must-be-lowercase($n --> Str) is export {
    "Skill name '$n' must be lowercase";
}

#| The name begins or ends with a hyphen.
constant NAME-CANNOT-START-OR-END-WITH-A-HYPHEN is export = 'Skill name cannot start or end with a hyphen';

#| The name has two hyphens together.
constant NAME-CANNOT-CONTAIN-CONSECUTIVE-HYPHENS is export = 'Skill name cannot contain consecutive hyphens';

#| The name holds something other than letters, digits and hyphens.
sub skill-name-contains-invalid-characters($n --> Str) is export {
    "Skill name '$n' contains invalid characters. Only letters, digits, and hyphens are allowed.";
}

#| The skill is not named as the folder it is in.
sub directory-must-match-skill-name($folder, $n --> Str) is export {
    "Directory name '$folder' must match skill name '$n'";
}

# ------------------------------------------------------------ the description

#| The frontmatter gives no description.
constant DESCRIPTION-FIELD-IS-MISSING is export = 'Missing required field in frontmatter: description';

#| The description is there and empty, or not a string.
constant DESCRIPTION-MUST-BE-A-NON-EMPTY-STRING is export = "Field 'description' must be a non-empty string";

#| The description is longer than the format allows.
sub description-exceeds-its-limit($limit, $chars --> Str) is export {
    "Description exceeds $limit character limit ($chars chars)";
}

# ------------------------------------------------------------ the compatibility

#| The compatibility is given as something other than a string.
constant COMPATIBILITY-MUST-BE-A-STRING is export = "Field 'compatibility' must be a string";

#| The compatibility is longer than the format allows.
sub compatibility-exceeds-its-limit($limit, $chars --> Str) is export {
    "Compatibility exceeds $limit character limit ($chars chars)";
}
