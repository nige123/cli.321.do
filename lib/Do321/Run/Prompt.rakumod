# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Prompt;

#| What an agent is told before an attempt, in the order it is told: who it
#| is, what governs the work, the work itself, the skills for it, when it
#| is done, what it may use, and how to end.  One prompt for every harness;
#| a harness's own tuning is an overlay the adapter adds.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust;
use Do321::Skill::Format;
use Do321::Run::Prompt::Words;
use Do321::Words;
use Do321::Learn::Place;
use Do321::Learn::Told;

#| The agent's result schema, with room for what it needs and was not
#| given (`needs`): 321's own field, the same under every harness.
#| A schema that is not an object of properties is left as it is.
sub with-needs(Str $schema --> Str) is export {
    return $schema if $schema eq '';
    my $d = try parse-json($schema);
    return $schema unless $d ~~ Associative;
    return $schema unless ($d<type> // '') eq 'object';
    return $schema unless $d<properties> ~~ Associative;
    return $schema if $d<properties><needs>:exists;
    my %list = type => 'array', items => %( type => 'string' );
    $d<properties><needs> = %(
        type                 => 'object',
        additionalProperties => False,
        description          => phrase('prompt.what-needs-is-for'),
        properties           => %( capabilities => %list, skills => %list )
    );
    encode-json($d);
}

#| What a run is told of one skill pinned for it.  One it is handed a
#| part at a time gets its name, what it is for, which release, and where
#| to read it: nothing of its words.  One given whole gets its words.
sub skill-brief-entry(%sk --> Str) is export {
    my $which = phrase('prompt.which-release-of-a-skill',
        id => %sk<id>, version => %sk<version>,
        digest => (%sk<bundleDigest> // '').Str.substr(0, 19));
    return "\n### $which\n\n{(%sk<words> // '').Str.trim}\n" unless (%sk<mode> // '') eq SKILL-MODE-MANAGED;
    my $what-it-is-for = (%sk<description> // '').Str.subst(/\s+/, ' ', :g).trim;
    phrase(((%sk<why> // '') eq 'named')
        ?? 'prompt.a-skill-to-take-up.named'
        !! 'prompt.a-skill-to-take-up.not-named', :$which, :$what-it-is-for, dir => %sk<dir>);
}

#| Who the agent is, in its package's own words, and its prompt.
my sub who-it-is(Loaded $agent --> Str) {
    my %m = $agent.manifest;
    my $b = phrase('prompt.you-are-this-agent',
        display-name => %m<displayName>, id => %m<id>,
        role => %m<identity><role>);
    $b ~= phrase('prompt.your-personality-is', personality => %m<identity><personality>)
        if %m<identity><personality> ne '';
    $b ~= phrase('prompt.your-tone-is', tone => %m<identity><tone>) if %m<identity><tone> ne '';
    $b ~= phrase('prompt.your-decision-style-is', style => %m<identity><decisionStyle>)
        if %m<identity><decisionStyle> ne '';
    my $p = $agent.prompt;
    $b ~= "\n$p\n" if $p ne '';
    $b;
}

#| The skills its package ships, for this harness.
my sub its-own-skills(Loaded $agent, Str $harness --> Str) {
    my $b = '';
    # The agent's own skills: the ones its package ships, for every harness
    # or for the one this run is placed on.  They come with the agent from
    # its publisher, so they are told whoever issued the work.
    my @own = $agent.skills-for($harness);
    if @own {
        $b ~= phrase('prompt.these-are-your-own-skills');
        $b ~= "\n### {.<name>}\n\n{.<words>}\n" for @own;
    }
    $b;
}

#| Its own IZ4, as its package carries it.
my sub its-own-iz4(Loaded $agent --> Str) {
    my $b = '';
    # The agent's own IZ4, handed to it as its package carries it: what it
    # is for and what it promises wherever it works.  It stands beside the
    # IZ4 of the project the work is in, which follows; neither loosens the
    # other, and the foundation both carry says what to do where they clash.
    with $agent.iz4 -> $own {
        $b ~= phrase('prompt.this-is-your-own-iz4', iz4 => $own.trim);
    }
    $b;
}

#| What the project says must remain true.
my sub what-governs-the-work(Str $policy --> Str) {
    my $b = '';
    if $policy ne '' {
        $b ~= phrase('prompt.this-governs-the-work', :$policy);
    }
    $b;
}

#| The work itself, and the instructions that came with it.
my sub the-work(%wp --> Str) {
    my $b = '';
    $b ~= phrase('prompt.the-work-is', objective => %wp<objective>);
    $b ~= "\n{%wp<instructions>}\n" if %wp<instructions> ne '';
    $b;
}

#| The skills pinned for this run: those it may take up, then those given whole.
my sub the-skills-for-this-work(@skills --> Str) {
    my $b = '';
    # The skills pinned for this run.  A skill is know-how: it adds no
    # permission, and nothing in it changes what the run may do.
    my @m = @skills.grep({ (.<mode> // '') eq SKILL-MODE-MANAGED });
    if @m {
        $b ~= phrase('prompt.skills-you-may-take-up');
        $b ~= skill-brief-entry($_) for @m;
    }
    my @e = @skills.grep({ (.<mode> // '') eq SKILL-MODE-EAGER && .<available> && (.<words> // '') ne '' });
    if @e {
        $b ~= phrase('prompt.skills-chosen-for-this-work');
        $b ~= skill-brief-entry($_) for @e;
    }
    $b;
}

#| The done conditions, and the evidence expected.
my sub when-it-is-done(%wp --> Str) {
    my $b = '';
    my @conds = @(%wp<completion><conditions> // []);
    if @conds {
        $b ~= phrase('prompt.you-are-done-when');
        for @conds.kv -> $i, $c { $b ~= "{$i + 1}. $c\n" }
        $b ~= phrase('prompt.answer-each-condition');
    }
    my @ev = @(%wp<completion><expectedEvidence> // []);
    $b ~= phrase('prompt.the-evidence-expected', evidence => @ev.join('; ')) if @ev;
    $b;
}

#| What it is granted, and what a browser grant means.
my sub what-it-may-use(@grants --> Str) {
    my $b = '';
    $b ~= phrase('prompt.you-may-use-only', grants => @grants.join(', ')) if @grants;
    # A browser grant is a word of 321's and no tool is named for it:
    # a model that looks for a tool called browser.read finds none.
    if is-in(CAP-BROWSER-READ, @grants) {
        $b ~= phrase(is-in(CAP-BROWSER-ACT, @grants)
            ?? 'prompt.what-a-browser-grant-means.may-act'
            !! 'prompt.what-a-browser-grant-means.not-may-act');
    }
    $b;
}

#| What it may and may not do for this task, and an approval there is.
my sub its-authority(%wp --> Str) {
    my %a = %wp<authority>;
    my $b = what-the-task-allows(%a);
    with %wp<approval> -> %ap {
        $b ~= one-action-is-approved(%ap<action>, %ap<target>);
    }
    $b;
}

#| The task's own may, may-not and needs-approval lists; nothing where it names none.
my sub what-the-task-allows(%a --> Str) {
    my @may = @(%a<may> // []);
    my @may-not = @(%a<mayNot> // []);
    my @approval = @(%a<approvalRequired> // []);
    return '' if not @may and not @may-not and not @approval;
    my $b = phrase('prompt.authority-for-this-task');
    for @may -> %g {
        $b ~= the-task-may(%g<capability>, %g<scope>);
    }
    $b ~= phrase('prompt.the-task-may-not', what => $_) for @may-not;
    $b ~= phrase('prompt.the-task-needs-approval-for', what => $_) for @approval;
    $b ~= phrase('prompt.absence-of-a-grant-is-denial');
    $b;
}

#| What is already known: in the package, and told beside it by this place.
my sub what-is-known(%wp, %told --> Str) {
    my $b = '';
    # a lesson a person reverted since the package was built is not said
    # again as known: every attempt, on whatever harness, comes through here
    my $place = place-of(((%wp<workspace> // {})<path> // '').Str);
    my @lines = lines-as-they-stand(@(%wp<context><lines> // []), $place);
    if @lines {
        $b ~= phrase('prompt.what-is-already-known');
        $b ~= "- " ~ .trim.subst("\n", ' ', :g) ~ "\n" for @lines;
    }
    # a linked issued package: what this place's operations know, apart from
    # the package and below it in standing
    if %told<lines> {
        $b ~= phrase('prompt.what-earlier-work-left');
        $b ~= "- " ~ .trim.subst("\n", ' ', :g) ~ "\n" for @(%told<lines>);
        $b ~= "{%told<instruction>}\n" if (%told<instruction> // '') ne '';
    }
    $b;
}

#| The resources it is given besides its working directory.
my sub what-it-is-given(@resources --> Str) {
    return '' unless @resources;
    my $b = phrase('prompt.besides-your-working-directory');
    for @resources -> %r {
        $b ~= a-resource-you-are-given(%r<name>, %r<kind>, %r<path>, :may-change(%r<access> eq 'write'));
    }
    $b;
}

#| For a run that delegates: its team, and how to answer with units.
my sub who-it-may-hand-work-to(%wp --> Str) {
    # A run that may delegate is told who it may hand work to and what
    # they may be given.  It proposes; 321 checks every unit before any
    # of them starts, so these words are for choosing, never authority.
    my $d = (%wp<capabilities> // {})<delegable>;
    return '' without $d;
    my @team = @((%wp<context> // {})<team> // []).grep(Associative);
    my $b = phrase('prompt.you-may-hand-this-work-to');
    $b ~= one-of-the-team($_) for @team;
    $b ~= phrase('prompt.nobody-to-hand-it-to') unless @team;
    $b ~= what-they-may-be-given(@$d);
    $b ~= phrase('prompt.answer-with-units');
    $b;
}

#| One agent of the team, as the run is told of it: its name, its role and what it needs.
my sub one-of-the-team(%m --> Str) {
    one-you-may-hand-work-to(%m<agent>, (%m<role> // '').Str, @(%m<needs> // []));
}

#| The attachments.
my sub what-is-attached(%wp --> Str) {
    my $b = '';
    my @att = @(%wp<context><attachments> // []);
    if @att {
        $b ~= phrase('prompt.what-is-attached');
        for @att -> %at { $b ~= "- {%at<name>}" ~ (%at<uri> ne '' ?? " ({%at<uri>})" !! '') ~ "\n" }
    }
    $b;
}

#| What it was told while it worked, in order.
my sub what-it-was-told-since(@instructions --> Str) {
    my $b = '';
    if @instructions {
        $b ~= phrase('prompt.further-instructions-received');
        for @instructions.kv -> $i, $t { $b ~= "{$i + 1}. {$t.trim}\n" }
    }
    $b;
}

#| How to end: where the change goes, and what to report when it cannot go on.
my sub how-to-end(%wp, Str $policy --> Str) {
    my $b = '';
    $b ~= %wp<workspace><kind> eq 'git'
        ?? phrase('prompt.make-the-change-and-stop')
        !! phrase('prompt.when-you-are-done-stop');
    $b ~= phrase('prompt.if-you-cannot-proceed');
    $b ~= phrase('prompt.if-nothing-needs-changing');
    $b ~= phrase('prompt.if-you-need-what-you-were-not-given');
    # Said again at the end, where a model reads its closing instructions:
    # the preamble under "What governs this work" asked for the report once
    # already, and a run on 2026-10-25 changed files, wrote a summary with
    # no report, and was held back by the project's check for exactly that.
    return $b if $policy eq '';
    $b ~= phrase('prompt.end-your-summary-with-the-report');
    $b;
}

#| What a model-driven adapter is told: the package's own identity and
#| prompts, then the work.  Prompt text is not a security boundary; the
#| grants are, and they were enforced before this rendered.
sub render-prompt(%wp, Loaded $agent, @grants, @instructions, Str :$policy = '', :@resources, Str :$harness = '',
                  :@skills, :%told --> Str) is export {
    [~] who-it-is($agent),
        its-own-skills($agent, $harness),
        its-own-iz4($agent),
        what-governs-the-work($policy),
        the-work(%wp),
        the-skills-for-this-work(@skills),
        when-it-is-done(%wp),
        what-it-may-use(@grants),
        its-authority(%wp),
        what-is-known(%wp, %told),
        what-it-is-given(@resources),
        who-it-may-hand-work-to(%wp),
        what-is-attached(%wp),
        what-it-was-told-since(@instructions),
        how-to-end(%wp, $policy);
}
