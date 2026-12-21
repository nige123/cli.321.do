# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Host::Spawn;

#| Starting the host process of a run, detached from the terminal that
#| asked for it.

use Do321::Sys;
use Do321::Run::Dir;
use Do321::Run::Host::Words;
use Do321::Words;

sub home-dir-of(IO::Path $home --> IO::Path) is export { $home }

#| An agent's byline: its own, or the first clause of its role.
sub byline-of(%m --> Str) is export {
    my $b = (%m<identity><byline> // '').trim;
    return $b if $b ne '';
    my $role = (%m<identity><role> // '').trim;
    my $first = $role.split(/<[.;,]>/)[0] // '';
    $first.chars > 40 ?? $first.substr(0, 39) ~ '…' !! $first;
}

#| Start the host in a session of its own, with no terminal, so closing
#| the terminal, losing the connection or a crash of the screen kills
#| nothing.  Returns an error, or Str.
sub spawn-host(RunDir $r --> Str) is export {
    my $setsid = </usr/bin/setsid /bin/setsid>.first(*.IO.x) // return phrase('host.setsid-is-not-installed');
    my $log = $r.log-file;
    $log.spurt('') unless $log.e;
    $log.chmod(0o600);
    my $p = Proc::Async.new('sh', '-c', 'exec "$1" -f "$@" </dev/null >>"$0" 2>&1',
        $log.Str, $setsid, |mission-argv(), 'host', $r.dir.Str);
    my $res = try await $p.start;
    return phrase('host.could-not-run-setsid', why => $!.message) if $!;
    return phrase('host.setsid-exited-with', exit-code => $res.exitcode) if $res.exitcode != 0;
    Str;
}
