# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Mission;

#| The words of Mission Control: open the screen, start a run that
#| outlives the terminal, stop one, attach to one.  Each prints in the
#| family's shape (title first, a handful of rows, one next step) and
#| degrades to plain records in a pipe (--brief, --json).  None of them
#| ever prompts: a question with no terminal to answer it is a usage
#| error that names the flag.  This is the front: it reads what was
#| asked and hands it to its word, each in a module under Mission/.

use Do321::Screen::Look;
use Do321::Run::Host;
use Do321::Deck::Terminal;
use Do321::CLI::Mission::Asked;
use Do321::CLI::Mission::Saying;
use Do321::CLI::Mission::Screen;
use Do321::CLI::Mission::Start;
use Do321::CLI::Mission::Stop;
use Do321::CLI::Mission::Control;
use Do321::CLI::Mission::Runs;
use Do321::CLI::Mission::Orchestration;
use Do321::Words;

constant EXIT-OK       = 0;
constant EXIT-USAGE    = 64;
my constant $ME = '321';

sub help-text(--> Str) {
    my @l = title('help', phrase('mission.runs-that-outlive-the-terminal')), '',
        |phrases('mission.the-help-lines'),
        '',
        next-text(phrase('mission.start-one-and-watch-it'), phrase('mission.a-run-to-try'));
    @l.join("\n") ~ "\n";
}

#| when one is asked for by name.
sub the-demo-tells(Str $story --> Bool) {
    require Do321::Deck::Demo <&story-named>;
    story-named($story).defined;
}

#| Whether the words after 'tui' are a whole form of it: none, 'welcome',
#| or 'demo' with at most the word of a story after it, or 'demo hal'
#| and the words Hal goes out on.
sub is-a-form-of-tui(@rest --> Bool) {
    given @rest[1] // '' {
        when ''        { True }
        when 'welcome' { @rest == 2 }
        when 'demo'    { @rest <= 3 || @rest[2] eq 'hal' }
        default        { False }
    }
}

#| The words Hal goes out on in 'tui demo hal <request...>', or none.
sub words-for-hal(@rest --> Str) {
    return '' unless @rest > 3;
    return '' unless @rest[1] eq 'demo';
    return '' unless @rest[2] eq 'hal';
    @rest[3 .. *].join(' ');
}

#| No word: the screen on a terminal, the runs for a program that asks for records, else the help.
sub mc-with-no-word(AskedOfMissionControl $asked, @argv --> Int) {
    return open-the-screen() if screen-allowed(@argv);
    # a program asking for records gets the runs, not a screen of help
    return cmd-runs($asked) if $asked.wants-a-record;
    print help-text();
    return EXIT-USAGE;
}

#| The screen, or in a pipe the screen's rows as records; '321 tui
#| welcome' plays the welcome first, and '321 tui demo' plays a made-up
#| day's work: the story for today, or the one named after it.  '321 tui
#| demo hal <request...>' sends Hal out on those words as it opens.
sub cmd-tui(AskedOfMissionControl $asked, @rest, @argv --> Int) {
    return usage(phrase('mission.not-a-form-of-tui', word => @rest[1 .. *].join(' '))) unless is-a-form-of-tui(@rest);
    my $welcome = (@rest[1] // '') eq 'welcome';
    my $demo = (@rest[1] // '') eq 'demo';
    my $hal = words-for-hal(@rest);
    my $story = $demo && !$hal ?? (@rest[2] // '') !! '';
    return usage(phrase('mission.not-a-story-of-the-demo', word => $story)) if $story and not the-demo-tells($story);
    return cmd-runs($asked) if $asked.wants-a-record;
    return usage(phrase('mission.the-screen-runs-on-linux-for-now')) unless screen-supported();
    return open-the-screen(:$welcome, :$demo, :$story, :$hal) if screen-allowed(@argv);
    usage(phrase('mission.the-screen-needs-a-terminal'));
}

sub mc-main(@argv --> Int) is export {
    my ($asked, $problem) = read-what-was-asked(@argv);
    with $problem { return usage($_) }
    return usage(phrase('mission.json-and-brief-are-two-forms')) if $asked.wants-two-forms;
    dress(False) if $asked.wants-a-record;
    %*ENV<DO_321_TRUST> = $asked.trust.IO.absolute if $asked.trust ne '';
    my @rest = $asked.words;

    return mc-with-no-word($asked, @argv) unless @rest;
    return usage(phrase('mission.hosted-runs-are-on-linux-for-now'))
        if @rest[0] eq 'start' | 'restart' | 'host' and not screen-supported();
    given @rest[0] {
        when 'help' | '-h' | '--help' { print help-text(); return EXIT-OK }
        when 'tui'    { return cmd-tui($asked, @rest, @argv) }
        when 'host'   {
            return @rest == 2 ?? host-main(@rest[1]) !! usage(phrase('mission.host-takes-one-run-directory'))
        }
        when 'start'  { return cmd-start($asked, @rest[1 .. *]) }
        when 'stop'   { return cmd-stop($asked, @rest[1 .. *]) }
        when 'attach' { return cmd-attach($asked, @rest[1 .. *]) }
        when 'runs'   { return cmd-runs($asked) }
        when 'restart' { return cmd-restart($asked, @rest[1 .. *]) }
        when 'hold'   { return cmd-control($asked, 'hold', @rest[1 .. *]) }
        when 'resume' { return cmd-control($asked, 'resume', @rest[1 .. *]) }
        when 'steer'  { return cmd-control($asked, 'steer', @rest[1 .. *]) }
        when 'harnesses' { return cmd-harnesses($asked) }
        when 'orchestrate'   { return cmd-orchestrate($asked, @rest[1], @rest[2 .. *]) }
        when 'orchestration' { return cmd-orchestration($asked, @rest[1 .. *]) }
    }
    usage(phrase('mission.not-a-mission-control-word', word => @rest[0]));
}
