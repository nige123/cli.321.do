# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Words::EN::Hook;

# What 321 says under the key 'hook.…', in English.  Each sentence is a
# template: a name in braces is a slot the code fills.  The line above a
# sentence says the moment it is said in, for whoever rewrites or
# translates it; the code decides which sentence is said, and when.

my %in-english =

    # ==================== hook ====================

    # `321 hook` typed with other than its three words: it is not for people.
    'hook.a-hook-is-called-by-a-harness' =>
        'it takes a harness, a controller and a control, and is called by a harness',

    # The first word is no harness 321 knows.
    'hook.the-hook-knows-no-harness' =>
        '321 hook: no harness "{harness}"',

    # The second is no controller.
    'hook.the-hook-knows-no-controller' =>
        '321 hook: no controller "{name}"',

    # The third is no control.
    'hook.the-hook-knows-no-control' =>
        '321 hook: no control "{control}"',

    # The controller is not here, or would not answer, and its own reason.
    'hook.the-controller-cannot-be-driven-here' =>
        '{name} cannot be driven here: {why}',

    # A session began and the context could not be given to it.
    'hook.the-context-could-not-be-read' =>
        'the context could not be read: {why}',

    # A session began and the context reached it.
    'hook.the-context-was-delivered' =>
        'the context was delivered',

    # A turn ended having used nothing that writes: nothing was owed, so
    # nothing was asked.
    'hook.not-asked-nothing-could-change-files' =>
        'not asked: this turn used no tool that can change files',

    # A turn end the harness had refused once already: it ends this time
    # whatever is said, so an agent is never trapped.
    'hook.let-through-already-refused-once' =>
        'let through: this turn end was already refused once (the harness\'s loop guard)',

    # The harness's event translated to no action the controller could be asked about.
    'hook.the-harness-gave-no-action' =>
        '{harness} gave no action for {control}',

    # A control that can stop the work, and the controller could not be
    # asked: the work is stopped, and this is why.  The line ends itself.
    'hook.enforcement-could-not-be-performed' =>
        "321: \{controller\} enforcement could not be performed: \{why\}\n",

    # A control that cannot stop the work: it went through, and this says so
    # where the person will see it.  The line ends itself.
    'hook.it-did-not-check-this' =>
        "321: \{controller\} did NOT check this: \{why\}. The work was let through unchecked.\n",
;

#| The English catalogue of the part 'hook': each key, and its words.
sub hook-in-english(--> Hash) is export { %in-english }
