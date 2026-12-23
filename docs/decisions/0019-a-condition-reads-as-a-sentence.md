<!-- Copyright Nige Ltd. Author: Nigel Hamilton. -->
# 0019: A condition reads as a sentence

2026-12-23. Decided by the owner.

## What was wrong

A person reads a condition the way they read a sentence, and the code
made them translate: `!`, `&&` and `||` in most conditions, `unless`
over several tests (what is the opposite of "both"?), a clause in
brackets inside a clause. The coding style now has a rule for it (rule
18), and the code did not yet keep it.

## What was decided

1. **The words, where they are safe.** At the top of an `if`, an
   `unless` or a `while`, a condition says `and`, `or` and `not`. A
   value keeps `&&`, `||` and `!`: the words bind more loosely than `=`
   and `,`, so `my $ok = $a and $b` would assign `$a` alone.
2. **`unless` takes one positive test.** One that was negative, or
   joined several tests, is the `if` it means. Where it left a routine
   or a loop it is an early exit for each test, one fact a line.
3. **A condition a person has to work out gets a name.** A bracketed
   clause, a regex beside another test, four tests or more: the
   condition is a variable named for what it asks, or a small helper
   whose every line is an early return (`is-news`,
   `may-set-the-status-line`, `had-nothing-to-prove`).
4. **In two passes.** A rewriter did what cannot change the meaning,
   and refused anything it could not be sure of: a regex (where `&&` is
   the regex's own), `//`, a ternary, a pointy block, a call without
   brackets, a comparison with a junction. A person then read what it
   refused, about eighty conditions, and named or split each.

## How it was proved

- **The rewriter's 707 places**: a second program, sharing only the line
  reader, parsed each old and new condition by Raku's precedence and
  compared them over every true and false their tests can give, with the
  tests asked in the same order. It finds a wrong rewrite when given one.
- **Both passes**: the whole suite; the walks that call the operations,
  the lessons, the registry, the issuers and the protocol harnesses
  before and after; 27 packages run through the session; and the
  compiled program over 140 commands.

## What it does not change

What any condition decides. Where a named condition is now worked out
before the statement it guards, what it asks has no effect of its own;
where the order mattered (a sandbox looked for, a duration parsed), the
order was kept.

## What was left, and why

- **Three tests joined one way** (`$a and $b and $c`), about fifty: each
  reads as a list, and a name for every one would add more to read than
  it saves.
- **`!` inside a value or a block**, about 180: `not` there would take
  everything to its right.
- **One bracketed clause in the JSON writer**, asked of every character
  written: naming it would work it out each time.
- **The tests.** A linked test changes only with its owner's approval,
  and the tests are better moved together.
