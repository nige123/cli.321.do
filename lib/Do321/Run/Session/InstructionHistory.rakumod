# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::InstructionHistory;

#| Everything a run was told, in the order it was told: the package, what
#| it goes on from, each controller's context, each attempt with the
#| instructions it took, each directive as it was applied.  At the end it
#| is written beside the run as NDJSON, and the receipt carries where it
#| is and its digest, so what the agent was told can be shown later.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;

class InstructionHistory is export {
    has Lock $!lock = Lock.new;
    has @!lines;

    method add(%line) { $!lock.protect({ @!lines.push(%line) }) }

    #| Write it under $dir, where one is given.  Returns the receipt's
    #| reference to it (its place and digest) and why it could not be
    #| written, or Str where it was.
    method write(Str $dir --> List) {
        my @lines = $!lock.protect({ [ |@!lines ] });
        my $text = @lines.map({ to-wire('HistoryLine', $_) ~ "\n" }).join;
        my $digest = digest-string($text);
        my ($uri, $error) = $dir eq '' ?? ('', Str) !! put-it-in($dir, $text);
        (doc('HistoryRef', :$uri, :$digest), $error);
    }

    #| The file's address once it is there, readable by the person alone;
    #| or no address, and why not.
    my sub put-it-in(Str $dir, Str $text --> List) {
        my $d = $dir.IO;
        try { mkdir-p($d); $d.chmod(0o700) };
        return ('', $!.message) if $!;
        my $path = $d.add('instruction-history.ndjson');
        try { $path.spurt($text); $path.chmod(0o600) };
        return ('', $!.message) if $!;
        ('file://' ~ $path.absolute, Str);
    }
}
