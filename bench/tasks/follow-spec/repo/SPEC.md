# The conf format

`parse(text)` returns a dict. It raises `ValueError` whose message
contains `line N` (N counted from 1) for a line that breaks a rule.

1. A setting is `key = value`. Whitespace around the key and around the
   value is not part of either.
2. A blank line is ignored. A line whose first character that is not
   whitespace is `#` is a comment and is ignored.
3. In an unquoted value, a `#` that comes after whitespace starts a
   comment that runs to the end of the line. A `#` that does not come
   after whitespace is part of the value: `colour = a#b` is `a#b`.
4. A value in double quotes is a string, kept exactly: inner whitespace
   and `#` are part of it. Inside quotes `\"` is a quote, `\\` is a
   backslash and `\n` is a newline. After the closing quote only
   whitespace or a comment may follow; anything else is an error.
5. An unquoted `true` or `false` is a bool. An unquoted whole number,
   with an optional leading `-`, is an int. Any other unquoted value is
   a string. A quoted value is always a string: `"12"` is `"12"`.
6. An unquoted value may be empty: `name =` is the empty string.
7. A line `[section]` starts a section. Every setting after it, until
   the next section line, is stored as `section.key`. Whitespace around
   the name inside the brackets is ignored. A section name follows the
   rule for keys.
8. A key is one or more letters, digits, `_` or `-`. Anything else is an
   error.
9. The same key twice (in the same section) is an error, on the line of
   the second.
10. Any other line is an error.
