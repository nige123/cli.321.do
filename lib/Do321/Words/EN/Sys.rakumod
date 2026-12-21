# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Sys;

# What 321 says under the key 'sys.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== sys ====================

    # ---- a file that was not read

    # It could not be opened without following a link.
    'sys.a-symlink-or-cannot-be-opened' =>
        'it is a symlink or cannot be opened',

    # The system would not say what it is.
    'sys.it-cannot-be-examined' =>
        'it cannot be examined',

    # A directory, a device, a socket: anything but a file.
    'sys.it-is-not-a-regular-file' =>
        'it is not a regular file',

    # Somebody else's file, or somebody else's directory.
    'sys.it-is-owned-by-another-user' =>
        'it is owned by another user',

    # A file that carries a request, and is open to the group or the world.
    'sys.others-may-read-or-write-it' =>
        'others may read or write it',

    # A file somebody else could have changed.
    'sys.others-may-write-it' =>
        'others may write it',

    # More than a file of its kind may hold.
    'sys.it-is-too-large' =>
        'it is too large',

    # Its bytes do not read as text.
    'sys.it-is-not-utf8' =>
        'it is not UTF-8',

    # ---- a directory that is not safe

    # There is nothing at the path.
    'sys.it-does-not-exist' =>
        'it does not exist',

    # Something is there, and it is a link or not a directory.
    'sys.a-symlink-or-not-a-directory' =>
        'it is a symlink or not a directory',
;

#| The English catalogue of the part 'sys': each key, and its words.
sub sys-in-english(--> Hash) is export { %in-english }
