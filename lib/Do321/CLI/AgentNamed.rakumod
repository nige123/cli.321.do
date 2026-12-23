# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::AgentNamed;

#| An agent by the name a person typed: its package loaded, and its byline.

use Do321::Trust;
use Do321::Screen::Look;
use Do321::CLI::Env;

sub trim-to(Str $s, Int $n --> Str) is export { $s.chars <= $n ?? $s !! $s.substr(0, $n - 1) ~ '…' }

#| Who a person is addressing, in a few words after the agent's name: the
#| package's own byline (identity.byline, written to be remembered), or
#| failing that the first clause of its role.
sub agent-byline(%m --> Str) is export {
    my $b = (%m<identity><byline> // '').trim;
    return $b if $b ne '';
    trim-to((%m<identity><role> // '').split(/ <[:;,.]> /, 2)[0].trim, 40);
}

#| The agent a name stands for: the local package by path when one was
#| named, else the one trust configuration resolves.  Returns (package,
#| error) so a caller can say what it was looking for.
sub load-agent-named($cfg, Global $g, Str $name --> List) is export {
    if $g.package-dir ne '' {
        my $a = try load-path($g.package-dir.IO);
        return (Nil, $!.message) if $!;
        return (Nil, "the package at {$g.package-dir} is {$a.id}, not $name")
            if $a.id ne $name and $a.manifest<name> ne $name;
        return ($a, Str);
    }
    my $a = try load-resolved($cfg.resolve($name));
    return (Nil, $!.message) if $!;
    ($a, Str);
}
