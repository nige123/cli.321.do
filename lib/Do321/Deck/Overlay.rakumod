# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Overlay;

#| What stands over the work until a key is pressed: the help, or the
#| answer of a native command, read with no model.

use Do321::Words;

class Overlay is export {
    has Bool $.help is rw = False;    # the words and keys of this screen
    has $.sheet is rw;                # an answer: %( title, words, lines )
    has $.reading is rw;              # [title, words, Promise] while an answer is read

    #| The key that puts one away does nothing else.  Says whether one was up.
    method put-one-away(--> Bool) {
        if $!help { $!help = False; return True }
        return False without $!sheet;
        $!sheet = Nil;
        True;
    }

    #| Run a command off the screen's thread; its answer is the next sheet.
    method read(Str $title, Str $words, @argv) {
        $!reading = [
            $title,
            $words,
            start {
                my $p = run(|@argv, :out, :err);
                my $o = $p.out.slurp(:close);
                my $e = $p.err.slurp(:close);
                $o ~ $e
            },
        ];
    }

    #| Once the answer has come it goes over the work.  Gives the title
    #| of the sheet put up, or nothing while there is none to put up.
    method put-up-what-was-read(--> Str) {
        my $j = $!reading // return Str;
        my $st = $j[2].status.Str;
        return Str if $st eq 'Planned';
        my $text = $st eq 'Kept' ?? $j[2].result !! phrase('deck.it-did-not-finish', why => $j[2].cause.message);
        $!sheet = %(
            title => $j[0],
            words => $j[1],
            lines => $text.lines.List,
        );
        $!reading = Nil;
        $j[0];
    }
}
