# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Saying;

#| How Mission Control's words say what came of them at the shell: a title,
#| a usage error with its next step, one record for a pipe, one live line
#| rewritten in place, and the result of a word that acted on a run.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Run::Dir;
use Do321::CLI::Mission::Asked;
use Do321::Words;

constant EXIT-USAGE    = 64;
my constant $ME = '321';

# The pipe forms, kept here so these words stand on the 321 they ship with.
#| DO_321_BRIEF=1: records, as --brief asks for them.
sub records-asked(--> Bool) is export { (%*ENV<DO_321_BRIEF> // '') eq '1' }
#| One record: fields joined by tabs, none carrying a tab or a newline.
sub record-line(*@fields --> Str) is export { @fields.map({ .Str.subst(/<[\t\n]>/, ' ', :g) }).join("\t") }
#| One live line, rewritten in place, and its wiping.
sub say-live($w, Str $text) is export { $w.print("\r\e[2K" ~ $text); $w.flush }
sub wipe-line($w) is export { $w.print("\r\e[2K"); $w.flush }

sub title(Str $what, Str $summary = '' --> Str) is export {
    $summary eq '' ?? "{icon()} $ME $what" !! "{icon()} $ME $what: $summary";
}

sub usage(Str $line --> Int) is export {
    note "$ME: $line";
    note next-text(phrase('mission.see-what-mission-control-can-do'), "$ME help tui");
    EXIT-USAGE;
}

sub who-of(RunDir $r --> Str) is export {
    my %run = $r.run;
    "{(%run<agent><displayName> // %run<agent><name> // 'run')} {$r.short}";
}

sub say-result(
    AskedOfMissionControl $asked, RunDir $r, Str $word, Str $detail,
    :@signalled, :@swept, Str :$next, Str :$verb = 'stop',
) is export {
    if $asked.json {
        say encode-json(%(
            runId     => $r.id,
            result    => $word,
            detail    => $detail,
            signalled => @signalled,
            swept     => @swept,
        ));
        return;
    }
    if $asked.brief { say record-line($r.id, $word, $detail); return }
    say title($verb, who-of($r));
    say '';
    .say for row-lines('result:', $word);
    if $detail ne '' { .say for row-lines('detail:', $detail) }
    for @swept -> %p { .say for row-lines('swept:', "{%p<pid>} {%p<command>} ({%p<signal>})") }
    for @signalled -> %p { .say for row-lines('signalled:', "{%p<pid>} {%p<command>} ({%p<signal>})") }
    with $next { say ''; say next-text(phrase('mission.stop-it-without-its-host'), $next) }
}
