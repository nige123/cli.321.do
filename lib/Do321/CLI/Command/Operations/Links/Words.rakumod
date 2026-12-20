# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations link', 'links', 'unlink', 'suspend' and 'resume' say,
# in their own words.  The sentences live here, apart from the logic that
# chooses them, so they can be read and rewritten as writing:
# lib/Do321/CLI/Command/Operations/Links.rakumod decides which one is said,
# and when.  A sentence with something in it is a sub named for the moment
# it is said; a sentence that never changes is a constant.  The commands a
# person is shown to type stay beside the logic that knows them.
unit module Do321::CLI::Command::Operations::Links::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ the links here

#| The title of the list: how many links, or that this repository has none.
sub how-many-links-here($links, $place --> Str) is export {
    $links ?? many-of($links, 'link') !! "none in $place";
}

#| Said in place of an empty list: what linking a reference does, on two
#| lines as the screen breaks them.
constant WHAT-LINKING-A-REFERENCE-DOES is export = (
    'Work issued elsewhere runs as issued and is told nothing of this place. '
        ~ 'Linking its reference to an operation',
    'lets it run on a step there, told what earlier work found, beside the package; it grants nothing.',
);

#| The next step under it.
constant LINK-ONE is export = 'link one';

#| Said after a link's state when its work must be signed by one issuer.
sub its-work-is-signed-by($issuer --> Str) is export { ", signed by $issuer" }

#| One link on the list: its mark, its reference (padded), its operation,
#| its state with who signs for it, and since when.
sub a-link-on-the-list($mark, $reference, $operation, $state, $since --> Str) is export {
    "  $mark $reference  $operation  $state, since $since";
}

#| The next step under the list.
constant STOP-ONE-JOINING-AND-KEEP-IT is export = 'stop one joining, keeping it';

# ------------------------------------------------------------ making a link

#| 'link' was typed without an operation or without a reference.
constant SAY-THE-OPERATION-AND-THE-REFERENCE is export = 'say the operation and the work reference';

#| Said inside the first sentence when the link is for one issuer's work.
sub for-work-it-signs($issuer --> Str) is export { ", for work $issuer signs" }

#| The link is made, and what it does and does not do: two lines, as the
#| screen breaks them.  $for-whom is for-work-it-signs, or nothing.
sub now-linked($for-whom, $operation --> List) is export {
    (
        "{glyph('yes')} Linked$for-whom. Work issued with this reference now runs on a new step of $operation, "
            ~ 'told what earlier work',
        'there found, beside the package and never in it. It grants nothing; its receipt names the step, '
            ~ 'not what it was told.',
    );
}

#| The reference was linked to another operation until now.
sub it-was-linked-before($operation --> Str) is export { "It was linked to $operation before." }

#| The next step once a link is made, and the advice when a reference has no link.
constant SEE-THE-LINKS-HERE is export = 'see the links here';

# ------------------------------------------------------------ unlinking, suspending and resuming

#| 'unlink', 'suspend' or 'resume' was typed with no reference after it.
constant SAY-THE-WORK-REFERENCE is export = 'say the work reference';

#| The link is gone: what work issued with the reference does from now on.
constant NOW-UNLINKED is export
    = 'Unlinked. Work issued with it runs as issued, told nothing of this place. Its reports stay where they are.';

#| The link is suspended, and kept.
constant LINK-NOW-SUSPENDED is export
    = 'Suspended. Work issued with it is told nothing here until you resume it; the link is kept.';

#| The link is resumed.
constant LINK-NOW-RESUMED is export = 'Resumed. Work issued with it runs on its operation again.';
