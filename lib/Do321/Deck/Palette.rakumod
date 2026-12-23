# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Palette;

#| The slash commands a person can say on this machine, and which of
#| those shown the lens is on.  While a line is '/' and a word, the
#| commands it could be stand where the 3 2 1 do, the best nearest the
#| prompt.

use Do321::Run::Words;
use Do321::CLI::Slash;

class Palette is export {
    has IO::Path $.home;
    has @!commands;                # read the first time one is asked for
    has Int $.pick is rw = 0;      # the command the lens is on, 0 nearest the prompt

    method commands(--> List) {
        @!commands = all-commands(home => $!home, run-words => run-words())[0].List unless @!commands;
        @!commands.List;
    }

    method has-read-them(--> Bool) { so @!commands }

    #| A new '/' reads the commands again, so a file just written shows.
    method read-them-again() { @!commands = () }

    #| The commands that are like what is typed after the '/'.
    method like(Str $typed --> List) { find-commands(self.commands, $typed).List }

    #| The command of this name that is no word of the screen's own, or Nil.
    method named(Str $word) { command-named(self.commands, $word) }

    method back-to-the-best() { $!pick = 0 }
}
