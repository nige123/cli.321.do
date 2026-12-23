# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission::Asked;

#| What was asked of Mission Control at the shell, and reading it from
#| the arguments.

use Do321::Words;

#| What a person, or a program, asked of Mission Control at the shell: how
#| the answer is wanted, and the options said before the word.
class AskedOfMissionControl is export {
    has Bool $.json is rw = False;      # the answer as one JSON document
    has Bool $.brief is rw = False;     # the answer as records, one a line
    has Bool $.force is rw = False;     # stop without the run's host
    has Bool $.yes is rw = False;       # the answer to a question, given ahead of it
    has Bool $.isolate = False;         # a worktree of the run's own
    has Str $.trust = '';               # the trust file to go by
    has Str $.workspace = '';
    has Str $.harness is rw = '';
    has Str $.step = '';
    has @.words;                        # the word, and what follows it

    #| A program asked: the answer is a document or records, never a screen.
    method wants-a-record(--> Bool) { $!json || $!brief }

    #| --json and --brief are two forms of one answer, and only one is given.
    method wants-two-forms(--> Bool) { $!json && $!brief }
}

#| What was asked, read from the arguments: the options before the word,
#| then the word and what follows it.  Gives it, or what is wrong with an
#| option.
sub read-what-was-asked(@argv --> List) is export {
    my %o = brief => (%*ENV<DO_321_BRIEF> // '') eq '1';
    my @words;
    with read-the-options(%o, @argv, @words) { return (AskedOfMissionControl, $_) }
    take-the-pipe-forms-after-the-word(%o, @words);
    (AskedOfMissionControl.new(|%o, :@words), Str);
}

#| The options that take the next argument as their value, and what is
#| said when there is none.
my %needs-a-value =
    '--trust'     => phrase('mission.trust-needs-a-file'),
    '--workspace' => phrase('mission.workspace-needs-a-directory'),
    '--harness'   => phrase('mission.harness-needs-a-name'),
    '--step'      => phrase('mission.step-needs-a-step');

#| The options before the word, into %o; the word and what follows it, onto @rest.  Gives what is wrong
#| with an option, or nothing.
my sub read-the-options(%o, @args, @rest --> Str) {
    my $i = 0;
    while $i < @args {
        my $a = @args[$i];
        return %needs-a-value{$a} if %needs-a-value{$a}:exists and $i + 1 >= @args;
        given $a {
            when '--brief'     { %o<brief> = True }
            when '--json'      { %o<json> = True }
            when '--plain'     { }
            when '--force'     { %o<force> = True }
            when '--yes'       { %o<yes> = True }
            when '--trust'     { %o<trust> = @args[++$i] }
            when '--workspace' { %o<workspace> = @args[++$i] }
            when '--harness'   { %o<harness> = @args[++$i] }
            when '--isolate'   { %o<isolate> = True }
            when '--step'      { %o<step> = @args[++$i] }
            default            { @rest.append(@args[$i .. *]); last }
        }
        $i++;
    }
    Str;
}

#| The forms a pipe asks for may also follow the command word; a run
#| word's own options are its own (Do321::Run::Words), and a request or a
#| steer is never searched for options at all
my sub take-the-pipe-forms-after-the-word(%o, @rest) {
    return unless @rest;
    return if @rest[0] eq 'start' | 'steer';
    my @r = @rest[0];
    for @rest[1 .. *] -> $a {
        given $a {
            when '--brief' { %o<brief> = True }
            when '--json'  { %o<json> = True }
            when '--plain' { }
            default        { @r.push($a) }
        }
    }
    @rest = @r;
}
