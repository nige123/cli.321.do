# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Help;

#| `321 help`.

use Do321::CLI::Wire;
use Do321::CLI::Help;
use Do321::CLI::Env;

#| `321 help [<command>]`: one screen at a time.
sub cmd-help(Env $env, @args --> Int) is export {
    my ($text, $known) = help-for(@args.grep({ !.starts-with('-') }), help-ctx($env));
    unless $known { $env.stderr.print($text); return EXIT-USAGE }
    $env.stdout.print($text);
    0;
}
