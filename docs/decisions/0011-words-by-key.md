<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0011: What 321 says is asked for by key, from a dictionary

2026-12-20. Decided by the owner.

## What was wrong

Decision 0010 took every sentence out of the code and into a `Words`
module beside the module that says it: 68 of them, holding about 2,360
sentences as named constants and routines. That made the sentences
readable as writing, and left two things undone. They can be said in one
language only, because a sentence with a value in it is a Raku routine
that builds English. And they are spread over 68 modules, each exporting
its names into the module that uses it.

## What was decided

The owner's words: a dictionary looked up by dotted keys, "leading to
template prompt snippets for dynamic insertion", with a localisation key
"for look up of language variant", and "easy to test".

- **A key.** A sentence is asked for by a dotted key whose first part is
  the part of 321 that speaks: `phrase('packages.no-such-word', word =>
  'frob')`.
- **A template.** What a key leads to is a sentence with named slots,
  `there is no 'packages {word}'`. Slots are named, so a translation
  says them in its own order. A value is put in as it is and never read
  for slots of its own.
- **A counted sentence** gives a form for each way its language counts,
  `one => '{n} file', other => '{n} files'`, chosen by `n`. **Lines**
  said together are a list of templates, asked for with `phrases`.
- **A locale** is a language and, where it matters, a place: `en`,
  `en-gb`, `fr-ca`. It is the person's: `DO_321_LANG`, else what their
  terminal says. A key is looked up in the place's variant, then the
  language, then English, which has every sentence. A variant holds only
  what differs.
- **A catalogue** holds one part's words in one language, as a module:
  `lib/Do321/Words/EN/Packages.rakumod`. It is read the first time its
  part speaks, so 321 still starts by reading one command's words.
- **The code chooses.** Which sentence is said, and when, stays in the
  code; a catalogue has no logic in it.
- **Never translated:** the words a program reads (a status, a record of
  `--brief`, a field of `--json`, an exit reason). They stay as
  constants beside the code a caller depends on.

## How it is kept true

`t/70-words.rakutest` gives a dictionary a few sentences of its own in
three locales and reads what is said. It then holds the catalogues 321
carries against the code: every key the code asks for has English
words, every slot of that sentence is given a value where it is asked,
no catalogue holds a sentence nobody asks for, and a translation has no
key and no slot that English lacks.

## What it costs

A mistyped constant failed when the module was compiled; a mistyped key
fails `t/70`, and at run time only when that sentence is said. A call
reads as a lookup where it read as English: `phrase('packages.digest.
files', n => 3)` for `so-many-files-digested(3)`.

## Where it stands

The mechanism, and the first part: `321 packages`, whose 13 sentences
are said byte for byte as before. The other 67 `Words` modules are as
decision 0010 left them and move part by part. Until then both forms
are in the tree, and `SOURCE-MAP.md` says which a sentence is in.
