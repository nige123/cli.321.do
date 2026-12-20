# Copyright Nige Ltd. Author: Nigel Hamilton.
# What `321 resources` says, in its own words: the things a run can be given
# besides its own directory.  The sentences live here, apart from the logic
# that chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Command/Terrain.rakumod lists, adds and removes resources
# and decides which sentence is said, and when.  (The other doors it opens,
# operations, issuers and reports, speak from their own modules.)  A sentence
# with something in it is a sub named for the moment it is said; a sentence
# that never changes is a constant.
unit module Do321::CLI::Command::Terrain::Words;

use Do321::Screen::Look;

# ---- resources: a word it could not read

#| A word after `321 resources` that is none of its own.
sub resources-has-no-such-word($sub --> Str) is export { "resources has list, add and remove, not '$sub'" }

# ---- resources: the list

#| The title's words while 321 knows of none.
constant NO-RESOURCES-YET is export = 'none yet';

#| What a resource is, said on the empty list to whoever has not met one.
constant WHAT-A-RESOURCE-IS is export =
    'A resource is something a run can be given besides its own directory: '
    ~ 'another repository, a directory, a file.';

#| The next step from the empty list.
constant SAY-WHERE-ONE-IS-ON-THIS-MACHINE is export = 'say where one is on this machine';

#| The title's words over a list with something in it.
sub resources-on-this-machine(Int $resources --> Str) is export {
    many-of($resources, 'resource') ~ ' on this machine';
}

#| A resource's row: what kind of thing it is, in a person's word, and where.
sub a-resource-at-its-path($kind, $path --> Str) is export { "$kind at $path" }

#| The row under it, where the resource is known by an address too.
sub known-as-its-address($url --> Str) is export { "known as $url" }

#| The next step under the list.
constant GIVE-ONE-TO-A-RUN-TO-READ-OR-CHANGE is export = 'give one to a run, to read, or to change';

#| How that step is typed, and what to add to let the run change it.
sub with-it-and-how-to-change-it($name --> Str) is export {
    "321 --with {$name} <agent> <request...>   (--with {$name}:write to change it)";
}

# ---- resources add

#| An option after `add` that is not `--url`.
sub add-takes-only-url($flag --> Str) is export { "add takes --url, not '$flag'" }

#| `add` without both its name and its path.
constant SAY-ITS-NAME-AND-WHERE-IT-IS is export =
    'say its name and where it is: 321 resources add NAME PATH [--url ADDRESS]';

#| `--url` with nothing after it.
constant URL-NEEDS-THE-ADDRESS is export = '--url needs the address the repository is known by';

#| Where a resource just added is kept, and that its path goes nowhere else.
constant KEPT-ON-THIS-MACHINE is export = '~/.321/resources.json; the path stays on this machine';

#| The next step once one is added.
constant GIVE-IT-TO-A-RUN is export = 'give it to a run';

# ---- resources remove

#| `remove` without exactly one name.
constant SAY-WHICH-TO-REMOVE is export = 'say which: 321 resources remove NAME';

#| The name given is not a resource here.
sub no-resource-is-called($name --> Str) is export { "321: no resource here is called '$name'" }

#| A resource removed: 321 forgot where it is, and touched nothing there.
sub no-longer-knows-where($name --> Str) is export {
    "321 no longer knows where $name is. Nothing at that place was touched.";
}

#| The next step once one is removed.
constant SEE-WHAT-IS-LEFT is export = 'see what is left';
