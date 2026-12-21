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
  `one => '{n} file', other => '{n} files'`, chosen by `n`. Where none
  has words of its own it gives a `zero` form too, `zero => 'no files'`,
  said when `n` is 0. **Lines** said together are a list of templates,
  asked for with `phrases`.
- **A locale** is a language and, where it matters, a place: `en`,
  `en-gb`, `fr-ca`. It is the person's: `DO_321_LANG`, else what their
  terminal says. A key is looked up in the place's variant, then the
  language, then English, which has every sentence. A variant holds only
  what differs.
- **A catalogue** holds one part's words in one language, as a module:
  `lib/Do321/Words/EN/Packages.rakumod`. It is read the first time its
  part speaks, so 321 still starts by reading one command's words.
- **The code chooses.** Which sentence is said, and when, stays in the
  code; a catalogue has no logic in it. Most sentences are asked for
  where they are said. One that takes choosing (one of several, a count
  beside another count, a mark that depends on the terminal) is a small
  routine named for the moment, in the `Words.rakumod` beside the module
  that says it, and asks the dictionary for each piece. A key is always
  written out where it is asked for, never built, so a search finds
  every place a sentence is said and the test can hold the two together.
- **What a slot is given is finished.** A mark, a number as money, a
  list joined by commas: the code makes each and hands it over as text.
- **Never translated:** the words a program reads (a status, a record of
  `--brief`, a field of `--json`, an exit reason). They stay as
  constants beside the code a caller depends on.
- **Not yet in it:** the helpers of `lib/Do321/Screen/Look.rakumod`
  that make a piece in English (`many-of`, `all-well`, money in words),
  the help screens and the command table. They are English in code
  still, and a translation would need them moved first.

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

Every part speaks from the dictionary: 37 catalogues under
`lib/Do321/Words/EN/`, about 2,500 keys. A script moved the 2,194
sentences that were one template each, proving for each on a spread of
values that the template says what the old routine said. The 147 that
take choosing were converted by hand, and each was said with the old
words and the new on some 8,600 sets of values, on a terminal that draws
and one that does not, with no difference. 23 `Words` modules went with
their sentences; 43 remain, holding only the choosing.

A value that may be missing is the code's to settle before it asks: the
script's proof used values that were there, and 17 sentences that said
something else for a missing one (`by a person`, `none`, a clause left
off) were found by reading and put right by hand. Each now asks for its
default word by a key of its own, or chooses between two sentences.
The compiled 321 was then run over 140 commands on two kinds of
terminal, and Mission Control driven in a pseudo-terminal, beside the
release before: the same words, line for line.

The words are English as they were. No other language has a catalogue
yet, and some of what a catalogue holds is said to an agent or written
to a log, not shown to a person; a translator would want those marked.
