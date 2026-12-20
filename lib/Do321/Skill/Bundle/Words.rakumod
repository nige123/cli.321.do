# Copyright Nige Ltd. Author: Nigel Hamilton.
# What is said about a skill as a whole folder, in 321's own words: why a
# path, a set of files, a manifest, a kept copy or an archive is not a
# bundle, and why one is not installed or written out.  The sentences live
# here, apart from the logic that chooses them, so they can be read and
# rewritten as writing: lib/Do321/Skill/Bundle.rakumod decides which one is
# said, and when.  A sentence with something in it is a sub named for the
# moment it is said; a sentence that never changes is a constant.
#
# What is wrong with SKILL.md itself, and with the folder as the open
# format sees it, is said in the format's words:
# lib/Do321/Skill/Format/Words.rakumod.  t/62-skill-bundles.rakutest pins
# many of these word for word.
unit module Do321::Skill::Bundle::Words;

# ------------------------------------------------------------ a path a bundle may not hold

#| A file with no path at all.
constant A-PATH-IS-EMPTY is export = 'a path is empty';

#| A path longer than a bundle carries.
sub path-is-too-long($p, $most --> Str) is export {
    "'$p' is longer than $most bytes";
}

#| A path from the root of a disk.
sub path-is-absolute($p --> Str) is export {
    "'$p' is an absolute path";
}

#| A path with a backslash or a control character in it.
sub path-has-a-backslash-or-control($p --> Str) is export {
    "'$p' has a backslash or a control character";
}

#| A path with more folders in it than a bundle carries.
sub path-is-too-deep($p, $most --> Str) is export {
    "'$p' is more than $most folders deep";
}

#| A path with `..` in it.
sub path-climbs-out($p --> Str) is export {
    "'$p' climbs out of the skill's folder";
}

#| A path with `//` or `/./` in it.
sub path-has-an-empty-or-dot-segment($p --> Str) is export {
    "'$p' has an empty or dot segment";
}

#| A path with a name no machine can be trusted to keep.
sub path-has-a-name-outside-the-letters($p --> Str) is export {
    "'$p' has a name outside letters, digits, dot, underscore and hyphen";
}

# ------------------------------------------------------------ a set of files as a bundle

#| More files than a bundle holds, with how many there are.
sub bundle-has-too-many-files($most, $has --> Str) is export {
    "a bundle holds at most $most files, and this has $has";
}

#| The same, said once while a folder is read, before the count is known.
sub bundle-holds-at-most($most --> Str) is export {
    "a bundle holds at most $most files";
}

#| Two paths a case-blind disk would make one.
sub same-path-but-for-case($p, $other --> Str) is export {
    "'$p' and '$other' are the same path but for case";
}

#| One file past the size a file may be.
sub file-is-past-the-size($p, $n, $most --> Str) is export {
    "'$p' is $n bytes, past the $most a file may be";
}

#| The whole bundle past the size one may be.
sub bundle-is-past-the-size($total, $most --> Str) is export {
    "the bundle is $total bytes, past the $most one may be";
}

#| SKILL.md's bytes are not text.
constant SKILL-MD-IS-NOT-UTF8 is export = 'SKILL.md is not UTF-8 text';

# ------------------------------------------------------------ a folder being read

#| What was named as a skill's folder is a link.
sub skill-folder-is-a-link($dir --> Str) is export {
    "$dir is a link: a skill's folder may not be one";
}

#| A link inside the folder: a problem, never skipped.
sub bundle-holds-files-not-links($rel --> Str) is export {
    "'$rel' is a link: a bundle holds files, not links";
}

#| Something inside that is neither a file nor a folder.
sub not-a-regular-file-in-the-bundle($rel --> Str) is export {
    "'$rel' is not a regular file";
}

# ------------------------------------------------------------ making a release's manifest

#| A way of starting a skill that is none of the three.
sub may-be-started-as($invocation --> Str) is export {
    "a skill may be started as explicit, model or both, not '$invocation'";
}

# ------------------------------------------------------------ a manifest as a document

#| What was read as a manifest is not even an object.
constant MANIFEST-IS-NOT-A-JSON-OBJECT is export = 'the manifest is not a JSON object';

#| The manifest is of some other schema.
sub manifest-schema-is-not($schema, $wanted --> Str) is export {
    "the manifest's schema is '{$schema // ''}', not $wanted";
}

#| The manifest does not say which skill it is of.
constant MANIFEST-NAMES-NO-ID is export = 'the manifest names no id';

#| The manifest does not say which version it is.
constant MANIFEST-NAMES-NO-VERSION is export = 'the manifest names no version';

#| The manifest has no file in it.
constant MANIFEST-LISTS-NO-FILES is export = 'the manifest lists no files';

#| A file the manifest lists without a digest to check it by.
sub listed-file-has-no-digest($path --> Str) is export {
    "'{$path // ''}' has no sha256 digest";
}

#| A file the manifest lists without its size.
sub listed-file-has-no-size($path --> Str) is export {
    "'{$path // ''}' has no size";
}

#| The manifest's way of starting the skill is none of the three.
sub manifest-invocation-is-not-one($inv --> Str) is export {
    "the manifest's invocation is '$inv', not explicit, model or both";
}

#| The digest the manifest states is not the digest of its own lines.
sub manifest-digest-is-not-its-own($want, $got --> Str) is export {
    "the manifest's digest is not the one its own lines give (it says $want, they give $got)";
}

# ------------------------------------------------------------ keeping a bundle

#| A version whose name cannot be a folder's.
sub cannot-name-a-kept-version($version --> Str) is export {
    "'$version' cannot name a kept version";
}

#| The manifest sent with a bundle is not sound: everything wrong with it.
sub bundles-manifest-is-not-sound(@problems --> Str) is export {
    "the bundle's manifest is not sound: {@problems.join('; ')}";
}

#| A file the manifest names did not come.
sub named-file-was-not-sent($path --> Str) is export {
    "the file $path named in the manifest was not sent";
}

#| A file came at a size the manifest does not give.
sub file-is-not-the-size-stated($path, $bytes, $stated --> Str) is export {
    "$path is $bytes bytes, and the manifest says $stated: not installed";
}

#| A file came whose bytes are not the ones the manifest names.
sub file-does-not-match-its-digest($path, $wanted, $got --> Str) is export {
    "$path does not match its digest (wanted $wanted, got $got): not installed";
}

#| A file came that the manifest does not name.
sub file-sent-is-not-in-the-manifest($extra --> Str) is export {
    "the file $extra was sent and is not in the manifest: not installed";
}

#| The copy was built and could not be moved into its place.
sub could-not-put-the-bundle-in-place($dir --> Str) is export {
    "could not put the bundle in place at $dir";
}

#| The same version is kept here already with other content: a release never changes.
sub kept-with-another-digest($id, $version, $kept-digest --> Str) is export {
    "$id version $version is kept here with another digest "
        ~ "({$kept-digest // 'none'}): a release never changes, so this is not it";
}

# ------------------------------------------------------------ the copy kept here

#| Nothing of that skill at that version is on this machine.
sub no-bundle-is-kept-here($id, $version --> Str) is export {
    "no bundle of $id version $version is kept here";
}

#| A problem with the manifest kept beside the copy, said as that.
sub about-the-kept-manifest($problem --> Str) is export {
    "the kept manifest: $problem";
}

#| A kept file that is now a link.
sub kept-file-was-replaced-by-a-link($path --> Str) is export {
    "$path was replaced by a link";
}

#| A kept file that is no longer there.
sub kept-file-is-gone($path --> Str) is export {
    "$path is gone";
}

#| A kept file whose bytes have changed.
sub kept-file-no-longer-matches($path --> Str) is export {
    "$path no longer matches its digest";
}

#| A file beside the kept ones that no manifest names.
sub file-was-added-to-the-copy($rel --> Str) is export {
    "$rel was added and is in no manifest";
}

# ------------------------------------------------------------ one file of a kept bundle

#| A path asked for that the release's manifest does not list.
sub not-a-file-of-the-release($path, $id, $version --> Str) is export {
    "$path is not a file of $id version $version";
}

#| The kept copy of a file is a link, a folder or gone.
sub kept-copy-is-not-a-plain-file($path --> Str) is export {
    "the kept copy of $path is not a plain file";
}

#| The kept copy of a file is not the bytes that were released.
sub kept-copy-no-longer-matches($path --> Str) is export {
    "the kept copy of $path no longer matches its digest";
}

# ------------------------------------------------------------ writing a bundle out

#| The copy here has been changed, so it is not written out as the release.
sub copy-here-is-not-the-release($id, $version, @problems --> Str) is export {
    "the copy of $id version $version here is not the release: {@problems.join('; ')}";
}

#| The place to write the skill's folder into is not there.
sub there-is-no-folder-at($to --> Str) is export {
    "there is no folder at $to";
}

#| A different folder of the skill's name is already there: it is not replaced.
sub already-there-and-not-this-release($dir --> Str) is export {
    "$dir is already there and is not this release: move it away, or write the skill somewhere else";
}

#| The folder was built and could not be moved into its place.
sub could-not-write-the-folder($dir --> Str) is export {
    "could not write $dir";
}

# ------------------------------------------------------------ an archive from the registry

#| What came is not shaped as an archive of a bundle.
constant NOT-A-SKILL-BUNDLE-ARCHIVE is export = 'what the registry sent is not a skill bundle archive';

#| The archive carries a path a bundle may not hold: why not.
sub archive-holds-a-path-it-may-not($why --> Str) is export {
    "the archive holds a path a bundle may not: $why";
}

#| The archive carries one path twice.
sub archive-holds-a-path-twice($p --> Str) is export {
    "the archive holds $p twice";
}

#| A file in the archive cannot be decoded.
sub archives-copy-is-not-base64($p --> Str) is export {
    "the archive's copy of $p is not base64";
}
