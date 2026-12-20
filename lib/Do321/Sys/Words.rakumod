# Copyright Nige Ltd. Author: Nigel Hamilton.
# What the operating system's facts come to, in words: why a file was not
# read as ours, and why a directory is not safe to hold control files.  The
# sentences live here, apart from the logic that chooses them, so they can
# be read and rewritten as writing: lib/Do321/Sys.rakumod decides which one
# is said, and when.  Each is a reason that follows the name of the file or
# the directory it is about, so each begins 'it' or 'others'.
#
# One reason is not here: 'others may write to it', of a directory.
# lib/Do321/Run/Dir.rakumod tells that reason from the rest by its words, to
# offer the chmod that puts it right, so it stays beside the check in Sys.
unit module Do321::Sys::Words;

# ------------------------------------------------------------ a file that was not read

#| It could not be opened without following a link.
constant A-SYMLINK-OR-CANNOT-BE-OPENED is export = 'it is a symlink or cannot be opened';

#| The system would not say what it is.
constant IT-CANNOT-BE-EXAMINED is export = 'it cannot be examined';

#| A directory, a device, a socket: anything but a file.
constant IT-IS-NOT-A-REGULAR-FILE is export = 'it is not a regular file';

#| Somebody else's file, or somebody else's directory.
constant IT-IS-OWNED-BY-ANOTHER-USER is export = 'it is owned by another user';

#| A file that carries a request, and is open to the group or the world.
constant OTHERS-MAY-READ-OR-WRITE-IT is export = 'others may read or write it';

#| A file somebody else could have changed.
constant OTHERS-MAY-WRITE-IT is export = 'others may write it';

#| More than a file of its kind may hold.
constant IT-IS-TOO-LARGE is export = 'it is too large';

#| Its bytes do not read as text.
constant IT-IS-NOT-UTF8 is export = 'it is not UTF-8';

# ------------------------------------------------------------ a directory that is not safe

#| There is nothing at the path.
constant IT-DOES-NOT-EXIST is export = 'it does not exist';

#| Something is there, and it is a link or not a directory.
constant A-SYMLINK-OR-NOT-A-DIRECTORY is export = 'it is a symlink or not a directory';
