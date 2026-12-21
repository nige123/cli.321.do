# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Terrain;

# What 321 says under the key 'terrain.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== terrain ====================

    # A word after `321 resources` that is none of its own.
    'terrain.resources-has-no-such-word' =>
        'resources has list, add and remove, not \'{sub}\'',

    # The title's words while 321 knows of none.
    'terrain.no-resources-yet' =>
        'none yet',

    # What a resource is, said on the empty list to whoever has not met one.
    'terrain.what-a-resource-is' =>
        'A resource is something a run can be given besides its own directory: another repository, a'
            ~ ' directory, a file.',

    # The next step from the empty list.
    'terrain.say-where-one-is-on-this-machine' =>
        'say where one is on this machine',

    # The title's words over a list with something in it.
    'terrain.resources-on-this-machine' => %(
        one   => '{n} resource on this machine',
        other => '{n} resources on this machine',
    ),

    # A resource's row: what kind of thing it is, in a person's word, and where.
    'terrain.a-resource-at-its-path' =>
        '{kind} at {path}',

    # The row under it, where the resource is known by an address too.
    'terrain.known-as-its-address' =>
        'known as {url}',

    # The next step under the list.
    'terrain.give-one-to-a-run-to-read-or-change' =>
        'give one to a run, to read, or to change',

    # How that step is typed, and what to add to let the run change it.
    'terrain.with-it-and-how-to-change-it' =>
        '321 --with {name} <agent> <request...>   (--with {name}:write to change it)',

    # An option after `add` that is not `--url`.
    'terrain.add-takes-only-url' =>
        'add takes --url, not \'{flag}\'',

    # `add` without both its name and its path.
    'terrain.say-its-name-and-where-it-is' =>
        'say its name and where it is: 321 resources add NAME PATH [--url ADDRESS]',

    # `--url` with nothing after it.
    'terrain.url-needs-the-address' =>
        '--url needs the address the repository is known by',

    # Where a resource just added is kept, and that its path goes nowhere else.
    'terrain.kept-on-this-machine' =>
        '~/.321/resources.json; the path stays on this machine',

    # The next step once one is added.
    'terrain.give-it-to-a-run' =>
        'give it to a run',

    # `remove` without exactly one name.
    'terrain.say-which-to-remove' =>
        'say which: 321 resources remove NAME',

    # The name given is not a resource here.
    'terrain.no-resource-is-called' =>
        '321: no resource here is called \'{name}\'',

    # A resource removed: 321 forgot where it is, and touched nothing there.
    'terrain.no-longer-knows-where' =>
        '321 no longer knows where {name} is. Nothing at that place was touched.',

    # The next step once one is removed.
    'terrain.see-what-is-left' =>
        'see what is left',
;

#| The English catalogue of the part 'terrain': each key, and its words.
sub terrain-in-english(--> Hash) is export { %in-english }
