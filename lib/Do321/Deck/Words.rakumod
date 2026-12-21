# Copyright Nige Ltd. Author: Nigel Hamilton.
# What Mission Control says, where saying it takes a choice: one of several
# sentences, a count, or a mark that depends on the terminal.  Each routine is
# named for the moment it is said and asks the dictionary for its pieces by
# key.  The words themselves, with every sentence that needs no choosing, are
# in lib/Do321/Words/EN/Deck.rakumod.  lib/Do321/Deck.rakumod decides when
# each is said.
#
# The help's words are the table in lib/Do321/Deck/Help.rakumod, and the
# welcome's are the constants at the head of lib/Do321/Deck/Welcome.rakumod.
#
# This module uses no Deck module, so every one of them may use it.  A run is
# handed over as Mission Control holds it (its .name and its .short are read),
# and anything else as the finished piece.
unit module Do321::Deck::Words;

use Do321::Screen::Look;
use Do321::Words;

#| A run as every sentence names it: its agent, then the end of its id.
my sub the-run($run --> Str) { "{$run.name} {$run.short}" }

# ------------------------------------------------------------ the header: how the crew stands (Deck/Frame)

#| What every run here reported it cost, added up; never an estimate.
sub cost-reported-in-all($usd --> Str) is export {
    phrase('deck.cost-reported-in-all', usd => sprintf('%.2f', $usd));
}

# ------------------------------------------------------------ the lens on a harness (Deck/Detail)

#| How many runs a harness has at work, and how many it has had today.
sub runs-at-work-on-it($at-work, $today --> Str) is export {
    return phrase('deck.runs-at-work-on-it', n => $at-work) unless $today;
    phrase('deck.runs-at-work-on-it.today', n => $at-work, :$today);
}

#| The last row: the command that says what the harness can and cannot do.
sub more-on-the-harness($adapter --> Str) is export {
    phrase('deck.more-on-the-harness', :$adapter).trim;
}

# ------------------------------------------------------------ the lens on an agent (Deck/Detail)

sub so-many-at-work($at-work --> Str) is export {
    return phrase('deck.so-many-at-work.nothing') unless $at-work;
    phrase('deck.so-many-at-work', :$at-work);
}

# ------------------------------------------------------------ a run's evidence, row by row (Deck/Evidence)

#| A run's harness; asked for, until the run itself has said which it got.
sub the-harness-it-is-on($harness, :$asked-for --> Str) is export {
    return $harness ~ '' unless $asked-for;
    phrase('deck.the-harness-it-is-on.asked-for', :$harness);
}

#| A run's host: its process, and how long since it was last heard from.
sub the-host-in-words($pid, $heartbeat-age --> Str) is export {
    return phrase('deck.the-host-in-words.not-started') unless $pid;
    return phrase('deck.the-host-in-words', :$pid) unless $heartbeat-age >= 0;
    phrase('deck.the-host-in-words.heartbeat', :$pid, :$heartbeat-age);
}

#| Where the work came from, when no other system issued it.
sub started-here($in-mission-control --> Str) is export {
    return phrase('deck.started-here') unless $in-mission-control;
    phrase('deck.started-here.in-mission-control');
}

#| How much a run has said, and how much of it is only in its events.
sub so-many-log-lines($lines, $dropped --> Str) is export {
    return phrase('deck.so-many-log-lines', n => $lines) unless $dropped;
    phrase('deck.so-many-log-lines.dropped', n => $lines, :$dropped);
}

# ------------------------------------------------------------ the dossier of the step under the lens (Deck/Terrain)

sub the-step-is-on($operation, $title --> Str) is export {
    return phrase('deck.the-step-is-on', :$operation) if $title eq '';
    phrase('deck.the-step-is-on.title', :$operation, :$title);
}

#| DONE: how much of what was done the step takes in.  The tokens are an
#| estimate, and the heading says so.
sub what-was-taken-in($reports, $considered, $digests, $tokens --> Str) is export {
    phrase('deck.what-was-taken-in', :$reports, :$considered, :$tokens,
        digests => $digests ?? phrase('deck.what-was-taken-in.digests', n => $digests) !! '');
}

#| NOW: the run that has the step, and the harness it is on.
sub a-run-has-it-in-hand($who, $short, $harness --> Str) is export {
    my $agent = $who || phrase('deck.a-run-has-it-in-hand.a-run');
    return phrase('deck.a-run-has-it-in-hand', who => $agent, :$short) unless $harness;
    phrase('deck.a-run-has-it-in-hand.on-a-harness', who => $agent, :$short, :$harness);
}

#| NEXT: what waits on the step.  Care is not authority, so the heading
#| says what the list is for.
sub what-comes-next-heading($something-waits --> Str) is export {
    return phrase('deck.what-comes-next-heading') unless $something-waits;
    phrase('deck.what-comes-next-heading.something-waits');
}

# ------------------------------------------------------------ the 3 2 1: what is said back (Deck/Choices)

sub watching-it-alone($run --> Str) is export {
    phrase('deck.watching-it-alone', run => the-run($run));
}

# ------------------------------------------------------------ a slash command, run (Deck/Slash)

sub started-on-the-command($agent, $short, $command, $requires --> Str) is export {
    return phrase('deck.started-on-the-command', :$agent, :$short, :$command) unless $requires;
    phrase('deck.started-on-the-command.asking', :$agent, :$short, :$command, requires => $requires.join(', '));
}

# ------------------------------------------------------------ the actions on a run, as they are offered (Deck/Actions)

#| The action that goes on to the next view, and the view in force now.
sub action-show-view($next-view, $view-now --> List) is export {
    phrases('deck.action-show-view', :$next-view, :$view-now);
}

# ------------------------------------------------------------ a control sent to a run (Deck/Actions, Deck/Line)

#| A control is requested, never said done: the run's own evidence says that.
sub control-requested($kind, $run --> Str) is export {
    phrase('deck.control-requested', :$kind, run => the-run($run));
}

#| The same thing said at the shell, for a person learning the words.
sub the-same-at-the-shell($verb, $short, $rest --> Str) is export {
    return phrase('deck.the-same-at-the-shell', :$verb, :$short) if $rest eq '';
    phrase('deck.the-same-at-the-shell.rest', :$verb, :$short, :$rest);
}

#| A stop is asked about first, and the question says who keeps running.
sub stop-it-question($run, @others --> Str) is export {
    return phrase('deck.stop-it-question', run => the-run($run)) unless @others;
    my $who = @others.head(3).join(', ');
    $who = phrase('deck.stop-it-question.and-others', :$who) if @others > 3;
    phrase('deck.stop-it-question.others', run => the-run($run), :$who, n => @others.elems);
}

sub force-stop-question($run --> Str) is export {
    phrase('deck.force-stop-question', run => the-run($run));
}

sub force-stop-in-progress($run --> Str) is export { phrase('deck.force-stop-in-progress', run => the-run($run)) }

# ------------------------------------------------------------ a typed line (Deck/Line)

sub now-on-the-run($run --> Str) is export { phrase('deck.now-on-the-run', run => the-run($run)) }

sub run-has-been-lost($run --> Str) is export { phrase('deck.run-has-been-lost', run => the-run($run)) }

#| A control said of a run it does not fit: nothing is sent.
sub nothing-to-hold($run --> Str) is export { phrase('deck.nothing-to-hold', run => the-run($run)) }
sub run-is-not-held($run --> Str) is export { phrase('deck.run-is-not-held', run => the-run($run)) }
sub run-has-already-ended($run --> Str) is export { phrase('deck.run-has-already-ended', run => the-run($run)) }

#| Words to an agent whose run has ended begin its next run.
sub run-names-no-agent($run --> Str) is export { phrase('deck.run-names-no-agent', run => the-run($run)) }

# ------------------------------------------------------------ the view, said back (Deck/Actions, Deck/Line)

#| What a layout shows and the keys that walk it, said as it is chosen.
sub what-the-view-shows($layout --> Str) is export {
    given $layout {
        when 'flow'    { phrase('deck.what-the-view-shows.flow')    }
        when 'lines'   { phrase('deck.what-the-view-shows.lines')   }
        when 'terrain' { phrase('deck.what-the-view-shows.terrain') }
        default        { phrase('deck.what-the-view-shows.table')   }
    }
}

# ------------------------------------------------------------ finding a line, and a run (Deck/Actions)

sub no-line-says($run, $words --> Str) is export {
    phrase('deck.no-line-says', run => the-run($run), :$words);
}

# ------------------------------------------------------------ leaving (Deck)

#| Said at the shell once the screen is given back.
sub left-mission-control($still-going --> Str) is export {
    return phrase('deck.left-mission-control.nothing', icon => icon()) unless $still-going;
    phrase('deck.left-mission-control', icon => icon(), n => $still-going);
}

#| The demo, as it ends: the last words are its story's own.
sub the-demo-is-over(Str $when-it-ends --> Str) is export {
    phrase('deck.the-demo-is-over', icon => icon(), :$when-it-ends);
}

# ------------------------------------------------------------ the screen's own log (Deck and its modules)

#| What Mission Control writes in its log of a session, a line a moment.
#| What a person typed is never in it: only a word, or how long it was.
sub log-opened($cols, $rows, $runs, $focus --> Str) is export {
    return phrase('deck.log-opened', :$cols, :$rows, :$runs) if $focus eq '';
    phrase('deck.log-opened.focus', :$cols, :$rows, :$runs, :$focus);
}

sub log-welcome($still --> Str) is export {
    return phrase('deck.log-welcome') unless $still;
    phrase('deck.log-welcome.still');
}
