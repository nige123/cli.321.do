# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Governance::HookLog;

#| Where one run's hooks report back.  A harness that takes hooks calls
#| 321 at its own interception points; each call writes a line here, so
#| the receipt says how many hooks really fired instead of assuming they
#| did.  The log is a file of this run's own, outside the caller's
#| workspace, and it is removed when the finished work has been checked.

use Do321::JSON;

#| The 321 command a harness should call back from this run's hooks: this
#| very program.  DO_321_HOOK_SELF overrides it (the suite runs from
#| source).  '' when the runtime cannot name itself, which is reported as
#| a gap, never papered over.
sub run-hook-self(--> Str) is export {
    with %*ENV<DO_321_HOOK_SELF> { return $_ if $_ ne '' }
    my $exe = $*EXECUTABLE.Str;
    $exe.IO.basename ~~ m:P5/^(rakupp|raku|rakudo|perl6)/ ?? '' !! $exe;
}

class HookLog is export {
    has Str $.path = '';        # '' until a hook is to report here
    has Int $!heard = 0;        # how many of its lines have been read

    #| Begin the log for this run, once.
    method begin(Str $run-id) {
        return if $!path ne '';
        $!path = $*TMPDIR.add("321-hooks-{$run-id}-{(^1_000_000).pick}.ndjson").Str;
        try $!path.IO.spurt('');
    }

    #| What the harness's environment carries, so its hooks report here.
    method env(--> Hash) { %( DO_321_HEADLESS => '1', DO_321_HOOK_LOG => $!path ) }

    #| What the hooks reported since the last look, a record for each
    #| line; a line that cannot be read is no record, and is given as it is.
    method new-records(--> List) {
        return () if $!path eq '' or not $!path.IO.f;
        my @lines = $!path.IO.lines;
        my @records = @lines[$!heard ..^ @lines.elems].map({ (try parse-json($_)) // $_ });
        $!heard = @lines.elems;
        @records.List;
    }

    method remove() { try $!path.IO.unlink if $!path ne '' }
}
