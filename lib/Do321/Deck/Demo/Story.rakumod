# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Deck::Demo::Story;

#| A story '321 tui demo' tells: who is in it, the missions under way
#| when Mission Control shows, and what a mission the person starts
#| does.  A story is words and times and nothing else: Do321::Deck::Demo
#| plays it, and no story runs an agent, a harness or a model.
#|
#| A mission is %( agent, end, harness, begins, request, steps ): begins
#| is seconds from the moment Mission Control shows (before that is the
#| day so far), end is the word its short id ends in, and each step is
#| (seconds from its start, what, words).
class Story is export {
    has Str $.name;              # the word '321 tui demo' takes for it
    has Str $.publisher;         # the made-up publisher its agents are of
    has Str $.workspace;         # where its missions say they work
    has %.crew;                  # name -> %( color, byline )
    has @.at-the-windows;        # the six the welcome names at the rockets' windows
    has @.under-way;             # the missions of the day so far
    has %.started;               # an agent with a part of its own: name -> %( end, steps )
    has %.answered;              # an agent whose question is answered: name -> %( end, steps )
    has @.any-other;             # the steps of any other mission the person starts
    has Str $.first-line;        # said once Mission Control shows: it is a demo, and what to try
    has Str $.when-it-ends;      # said as the person leaves

    #| What a mission the person starts does, and the word its short id
    #| ends in: the agent's own part, the answer that carries a waiting
    #| mission on, or what any other does.
    method part-for(Str $agent, Bool $answers --> Hash) {
        return %!started{$agent}.Hash if %!started{$agent}:exists;
        return %!answered{$agent}.Hash if $answers and (%!answered{$agent}:exists);
        %( end => '', steps => @!any-other );
    }

    #| The harness an agent's missions run on: the one its mission of
    #| the day names, and Claude Code for an agent with none.
    method harness-of(Str $agent --> Str) {
        my $its-own = @!under-way.first({ .<agent> eq $agent });
        $its-own ?? $its-own<harness> !! 'claude_code';
    }
}
