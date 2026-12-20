# Copyright Nige Ltd. Author: Nigel Hamilton.
# What '321 operations' says, in its own words: the list, new, use and
# show.  The sentences live here, apart from the logic that chooses them,
# so they can be read and rewritten as writing:
# lib/Do321/CLI/Command/Operations.rakumod decides which one is said, and
# when.  A sentence with something in it is a sub named for the moment it
# is said; a sentence that never changes is a constant.  The commands a
# person is shown to type stay beside the logic that knows them.
unit module Do321::CLI::Command::Operations::Words;

use Do321::Screen::Look;

# ------------------------------------------------------------ which command, and where

#| The word after 'operations' is none of the fifteen.
sub not-an-operations-command($word --> Str) is export {
    'it is list, new, step, use, show, dossier, due, wake, hold, release, link, links, unlink, suspend or resume, '
        ~ "not '$word'";
}

#| The advice that goes with it, over '321 help operations'.
constant SEE-WHAT-EACH-DOES is export(:DEFAULT, :alike) = 'see what each does';

#| An operation is asked for outside any repository.
constant NO-REPOSITORY-FOR-AN-OPERATION is export = 'an operation lives in a repository, and this directory is in none';

#| The advice that goes with it: --workspace names the repository.
constant WORK-FROM-INSIDE-OR-NAME-IT is export(:DEFAULT, :alike) = 'work from inside the repository, or name it';

# ------------------------------------------------------------ the remedies said in more than one place

#| The advice over a command that shows how the thing is typed.
constant FOR-EXAMPLE is export(:DEFAULT, :alike) = 'for example';

#| The advice when an address names nothing here.
constant SEE-THE-OPERATIONS-HERE is export(:DEFAULT, :alike) = 'see the operations here';

#| 'use' or 'show' was typed with no address, and nothing is in use.
constant SAY-WHICH-OPERATION-OR-STEP is export = 'say which operation or step';

# ------------------------------------------------------------ the list

#| The title of the list: how many operations, and in which repository.
sub how-many-operations-here($count, $place --> Str) is export { "$count in $place" }

#| The next step under the list.
constant SEE-AN-OPERATIONS-STEPS is export = 'see an operation\'s steps';

#| The title of the list typed outside any repository.
constant NO-REPOSITORY-FOR-OPERATIONS-HERE is export = 'no repository here';

#| Said under that title: where operations are kept, and that none can be here.
constant WHERE-AN-OPERATION-IS-KEPT is export
    = 'An operation is kept in the repository its work is done in, under .321/operations. '
        ~ 'This directory is in none.';

#| The next step under it.
constant SEE-A-REPOSITORYS-OPERATIONS is export = 'see a repository\'s operations';

#| The title of an empty list.
sub no-operation-yet-in($place --> Str) is export { "none yet in $place" }

#| Said in place of an empty list: what an operation is, on two lines as
#| the screen breaks them.
constant WHAT-AN-OPERATION-IS is export = (
    'An operation is what agent work here set out to do, step by step. '
        ~ 'Each action leaves a report on its step,',
    'so later work starts knowing what earlier work found.',
);

#| The next step under it.
constant START-AN-OPERATION is export = 'start one';

# ------------------------------------------------------------ a new operation

#| 'new' was typed with no name after it.
constant AN-OPERATION-NEEDS-A-NAME is export = 'an operation needs a name';

#| The advice that goes with it.
constant NAME-THE-OPERATION is export = 'name it';

#| Said after the address of an operation that is one agent's own.
sub an-agents-own-operation($agent --> Str) is export { ", {$agent}'s own operation" }

#| The operation is started; $whose is an-agents-own-operation, or nothing.
sub started-an-operation($address, $whose --> Str) is export {
    "{glyph('yes')} Started {$address}" ~ $whose ~ '. Its name is its address for life.';
}

#| The next step once an operation is started.
constant GIVE-IT-A-FIRST-STEP is export = 'give it a first step';

# ------------------------------------------------------------ putting one in use

#| A report was named, where only an operation or a step can be in use.
sub a-report-is-not-put-in-use($address --> Str) is export {
    "$address is a report; an operation or a step is put in use";
}

#| What is typed by its number alone once a step is in use.
constant A-REPORT-ON-IT is export = 'A report on it';

#| What is typed by its number alone once an operation is in use.
constant A-STEP-ON-IT is export = 'A step on it';

#| It is in use; $what-is-shorter is A-REPORT-ON-IT or A-STEP-ON-IT.
sub now-in-use($address, $what-is-shorter --> Str) is export {
    "{glyph('yes')} In use: $address. $what-is-shorter is now just its number.";
}

#| The next step once something is in use.
constant SEE-WHAT-IS-IN-USE is export = 'see it';

# ------------------------------------------------------------ showing an operation

#| Said after the kind of an operation that is one agent's own.
sub the-agents-own($agent --> Str) is export { ", {$agent}'s own" }

#| Said in place of the steps of an operation that has none.
constant NO-STEPS-YET is export = '  no steps yet';

#| The next step under it.
constant GIVE-IT-ONE-STEP is export = 'give it one';

#| The next step under an operation's steps.
constant SEE-WHAT-A-STEP-LEFT is export = 'see what a step left';

# ------------------------------------------------------------ showing a step

#| Said in place of the reports of a step that has none.
constant NO-REPORTS-YET is export = '  no reports yet';

#| The next step under it.
constant LEAVE-ONE-FROM-A-RUN-THAT-ENDED is export = 'leave one from a run that ended';

#| The next step under a step's reports.
constant READ-A-REPORT is export = 'read a report';
