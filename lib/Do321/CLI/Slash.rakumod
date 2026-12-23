# Copyright Nige Ltd. Author: Nigel Hamilton.
#| Slash commands: what a person asks 321 to do, by one word after '/'.
#|
#| A command is what is asked, a skill is how an agent knows to do it, an
#| agent does the work, a harness gives it the means, and 321 resolves,
#| grants, runs and watches.  A command is words and a few names: it
#| grants nothing.  What it requires is asked for as grants of the run,
#| and the trust file says yes or no as it would to anyone asking.
#|
#| Two kinds.  A native command is 321 itself and calls no model: help,
#| skills, agents, harnesses, runs, cost, doctor, and the run words of
#| Mission Control.  An agent command is a request, written once, that an
#| agent carries out: review, test, security and explain come with 321;
#| more are Markdown files with a short frontmatter, in this repository's
#| .321/commands (project), in ~/.321/commands (personal), or an
#| installed skill, which a person may ask for by its own name.
unit module Do321::CLI::Slash;

use Do321::CLI::Commands;
use Do321::Registry;
use Do321::Words;

#| Where a command came from, in the order one shadows another: a
#| project's own word is nearest the work, then the person's, then what
#| 321 brings, then an installed skill.  Native words are 321's and are
#| never shadowed; a definition of one is reached by its scope, /project:help.
constant SCOPES is export = <project personal builtin skill>;

#| The words that are 321's own.  The run words of Mission Control are
#| added to these where the screen asks.
constant NATIVE is export = (
    %( name => 'help',      what => 'every command, and the keys',                         argv => [] ),
    %( name => 'skills',    what => 'the skills here: list, search WORD, show NAME, improve NAME', argv => ['skills'], hint => '[list|search WORD|show NAME|improve NAME]' ),
    %( name => 'agents',    what => 'who you can ask here, and what each is for',          argv => ['agents'] ),
    %( name => 'harnesses', what => 'the harnesses here, and what each can enforce',       argv => ['harness', 'can'] ),
    %( name => 'runs',      what => 'your last runs, and what to do next',                 argv => ['status'] ),
    %( name => 'cost',      what => 'what the work cost, and what it saved',               argv => ['value'] ),
    %( name => 'doctor',    what => 'what this machine can run and enforce',               argv => ['doctor'] ),
    %( name => 'commands',  what => 'the slash commands here, where each comes from',      argv => ['commands'] ),
).List;

#| The agent commands 321 brings.  None names an agent: the one the lens
#| is on, the one named with @, or the only one configured does it.
constant BUILTIN = (
    %(
        name        => 'review',
        description => 'review the changes for defects, risks and missing tests',
        hint        => '[path or focus]',
        requires    => ['repo.read'],
        body        => "Review the changes in \$ARGUMENTS.\n\n"
                     ~ "If nothing is named, review what has changed since the last commit. Look for defects, "
                     ~ "security concerns, maintainability problems and missing tests. Say what you found, where, "
                     ~ "and what you would do about each; change nothing.",
    ),
    %(
        name        => 'test',
        description => 'run the tests, and find out why any fail',
        hint        => '[path or test name]',
        requires    => ['repo.read', 'shell.run'],
        body        => "Run the tests for \$ARGUMENTS.\n\n"
                     ~ "If nothing is named, run the project's own test suite. For each failure, find the cause "
                     ~ "and say it with the evidence. Change nothing unless asked.",
    ),
    %(
        name        => 'security',
        description => 'a security review: what could be abused, and how',
        hint        => '[path or area]',
        requires    => ['repo.read'],
        body        => "Do a security review of \$ARGUMENTS.\n\n"
                     ~ "If nothing is named, review the repository. Look for injection, secrets in code, unsafe "
                     ~ "input handling, missing authorisation and dependency risks. Rank what you find by how it "
                     ~ "could be abused; change nothing.",
    ),
    %(
        name        => 'explain',
        description => 'explain unfamiliar code, plainly',
        hint        => '<path or name>',
        requires    => ['repo.read'],
        body        => "Explain \$ARGUMENTS: what it is for, how it works, and what to read next. "
                     ~ "Plain words; change nothing.",
    ),
).List;

class SlashCommand is export {
    has Str $.name is required;
    has Str $.kind is required;            # native or agent
    has Str $.scope is required;           # native, project, personal, builtin, skill
    has Str $.description = '';
    has Str $.hint = '';
    has Str $.agent = '';
    has @.skills;
    has @.requires;
    has Str $.invocation = 'user';         # user, agent or both
    has Str $.context = 'current';         # current, or isolated: a worktree of its own
    has Str $.body = '';
    has Str $.path = '';
    has @.argv;                            # a native command: the words of 321 it runs
    #| Shadowed by a nearer scope, or a native word: reached only by scope:name.
    has Bool $.shadowed is rw = False;
    method full(--> Str) { $!scope eq 'native' ?? $!name !! "{$!scope}:{$!name}" }
    method user(--> Bool) { $!invocation ∈ <user both> }
}

constant FIELDS = <name description argument-hint agent skills requires invocation context>;

#| A command's frontmatter as it is read, a line at a time: the fields so
#| far, and the key whose '- item' lines are being gathered, if any.
my class FrontmatterReader {
    has %.fields;
    has Str $!list = '';

    #| Take one line of the frontmatter.  Gives what is wrong with it, or nothing.
    method take(Str $l --> Str) {
        return Str if $l.trim eq '' or $l.trim.starts-with('#');
        if $l ~~ /^ \s+ '-' \s+ (.+) $/ { return self!take-an-item(~$0) }
        return phrase('slash.this-line-is-not-key-value', line => $l.trim)
            unless $l ~~ /^ (<[a..z]> <[a..z-]>*) ':' \s* (.*) $/;
        self!take-a-field(~$0, (~$1).trim);
    }

    #| '- item': one more of the list being gathered.
    method !take-an-item(Str $item --> Str) {
        return phrase('slash.the-item-belongs-to-no-key', :$item) if $!list eq '';
        %!fields{$!list}.push(unquote($item));
        Str;
    }

    #| 'key: value'; a key with no value starts a list of '- item' lines.
    method !take-a-field(Str $k, Str $v --> Str) {
        return phrase('slash.the-key-is-given-twice', key => $k) if %!fields{$k}:exists;
        if $v eq '' { %!fields{$k} = []; $!list = $k; return Str }
        $!list = '';
        %!fields{$k} = $v ~~ /^ '[' (.*) ']' $/
            ?? (~$0).split(',').map({ unquote(.trim) }).grep(* ne '').Array
            !! unquote($v);
        Str;
    }
}

#| The frontmatter of a command: 'key: value', a list as '[a, b]' or as
#| lines of '- item'.  Returns (hash, body) or (Nil, reason).
sub parse-command(Str $text --> List) is export {
    return (%(), $text.trim) unless $text.starts-with('---');
    my $end = $text.index("\n---", 3);
    return (Nil, phrase('slash.the-frontmatter-is-not-closed')) without $end;
    my $reader = FrontmatterReader.new;
    for $text.substr(3, $end - 3).lines -> $l {
        with $reader.take($l) -> $wrong { return (Nil, $wrong) }
    }
    my $body = $text.substr($end + 4).subst(/^ \N* \n/, '').trim;
    ($reader.fields, $body);
}

my sub unquote(Str $s --> Str) { $s ~~ /^ <['"]> (.*) <['"]> $/ ?? ~$0 !! $s }

#| What is wrong with a command file, as sentences; none means it is good.
sub command-problems(Str $text, Str :$file = '' --> List) is export {
    my ($h, $body) = parse-command($text);
    return ($body,) without $h;
    my %h = $h.Hash;
    my @p;
    my @extra = %h.keys.grep({ $_ ∉ FIELDS }).sort;
    @p.push(phrase('slash.not-fields-of-a-command', extra => @extra.join('\', \''), fields => FIELDS.join(', ')))
        if @extra;
    my $name = (%h<name> // ($file ne '' ?? $file.IO.basename.subst(/ '.md' $/, '') !! '')).Str;
    @p.push(phrase('slash.the-name-is-not-a-command-name', :$name))
        unless $name ~~ /^ <[a..z]> <[a..z0..9-]> ** 0..31 $/;
    @p.push(phrase('slash.it-has-no-description')) if (%h<description> // '').Str.trim eq '';
    for <skills requires> -> $k {
        @p.push(phrase('slash.the-field-is-a-list', key => $k)) if (%h{$k}:exists) && %h{$k} !~~ Positional;
    }
    for @(%h<requires> // []) -> $c {
        @p.push(phrase('slash.not-a-capability-here', capability => $c, capabilities => CAPABILITIES.join(', ')))
            unless $c ∈ CAPABILITIES;
    }
    for @(%h<skills> // []) -> $s {
        @p.push(phrase('slash.the-skill-is-not-publisher-name', skill => $s))
            unless $s ~~ /^ <[\w.-]>+ '/' <[\w.-]>+ $/;
    }
    with %h<invocation> { @p.push(phrase('slash.invocation-is-not', invocation => $_)) unless $_ ∈ <user agent both> }
    with %h<context>    { @p.push(phrase('slash.context-is-not', context => $_)) unless $_ ∈ <current isolated> }
    with %h<agent>      {
        @p.push(phrase('slash.the-agent-is-not-a-name', agent => $_)) unless $_ ~~ /^ <[\w.-]>+ ['/' <[\w.-]>+]? $/
    }
    @p.push(phrase('slash.it-says-nothing-for-the-agent-to-do')) if $body.trim eq '';
    @p.List;
}

#| One command from its file, or a reason.
sub load-command(IO::Path $f, Str $scope --> List) is export {
    my $text = try $f.slurp;
    return (SlashCommand, phrase('slash.cannot-read-the-command', why => $!.message)) if $!;
    my @p = command-problems($text, file => $f.Str);
    return (SlashCommand, @p.join('; ')) if @p;
    my ($h, $body) = parse-command($text);
    my %h = $h.Hash;
    my $command = SlashCommand.new(
        name        => (%h<name> // $f.basename.subst(/ '.md' $/, '')).Str,
        kind        => 'agent',
        :$scope,
        description => %h<description>.Str,
        hint        => (%h<argument-hint> // '').Str,
        agent       => (%h<agent> // '').Str,
        skills      => @(%h<skills> // []),
        requires    => @(%h<requires> // []),
        invocation  => (%h<invocation> // 'user').Str,
        context     => (%h<context> // 'current').Str,
        :$body,
        path        => $f.Str,
    );
    ($command, Nil);
}

#| The repository a directory is in, by its .git, or Nil.
sub project-root(IO::Path $from --> IO::Path) is export {
    my $d = $from.resolve;
    loop {
        return $d if $d.add('.git').e;
        my $up = $d.parent;
        return IO::Path if $up.absolute eq $d.absolute;
        $d = $up;
    }
}

sub project-commands-dir(IO::Path $from = $*CWD --> IO::Path) is export {
    my $root = project-root($from) // return IO::Path;
    $root.add('.321').add('commands');
}

sub personal-commands-dir(IO::Path $home --> IO::Path) is export { $home.add('commands') }

#| Every command here, nearest first within a name, with the problems of
#| any file that could not be read as one.  Returns (commands, problems):
#| problems are (path, reason) pairs.
sub all-commands(IO::Path :$home!, IO::Path :$from = $*CWD, :@run-words --> List) is export {
    my @c;
    my @bad;
    add-the-native-words(@c, @run-words);
    for (project => project-commands-dir($from), personal => personal-commands-dir($home)) -> $p {
        my $d = $p.value // next;
        next unless $d.d;
        load-the-commands-in($d, $p.key, @c, @bad);
    }
    add-the-builtin-commands(@c);
    for installed-skills($home) -> %s { @c.push($_) with command-for-skill(%s, $home) }
    # the first of a name is the one a bare /name means
    my %seen;
    for @c -> $c { $c.shadowed = True if %seen{$c.name}++ }
    (@c.List, @bad.List);
}

#| 321's own words onto @c, then the run words of Mission Control that
#| are not among them.
my sub add-the-native-words(@c, @run-words) {
    @c.push(SlashCommand.new(
        name        => .<name>,
        kind        => 'native',
        scope       => 'native',
        description => .<what>,
        hint        => (.<hint> // ''),
        argv        => @(.<argv>),
    )) for NATIVE;
    for @run-words -> $w {
        next if @c.first({ .name eq $w.name });
        @c.push(SlashCommand.new(
            name        => $w.name,
            kind        => 'native',
            scope       => 'native',
            description => $w.what,
            hint        => $w.usage,
        ));
    }
}

#| The command files in one directory onto @c; those that cannot be read
#| as a command go onto @bad as (path, reason).
my sub load-the-commands-in(IO::Path $d, Str $scope, @c, @bad) {
    for $d.dir(test => / '.md' $ /).sort -> $f {
        my ($cmd, $why) = load-command($f, $scope);
        with $why { @bad.push(($f.Str, $why)); next }
        @c.push($cmd);
    }
}

#| The agent commands 321 brings, onto @c.
my sub add-the-builtin-commands(@c) {
    @c.push(SlashCommand.new(
        name        => .<name>,
        kind        => 'agent',
        scope       => 'builtin',
        description => .<description>,
        hint        => .<hint>,
        requires    => @(.<requires>),
        body        => .<body>,
    )) for BUILTIN;
}

#| An installed skill is asked for by its own name: the agent is given the
#| skill, and what the skill requires is asked for as grants.  Nil when
#| the skill's name cannot be a command's.
my sub command-for-skill(%s, IO::Path $home) {
    my $id = (%s<id> // '').Str;
    return Nil unless $id.contains('/');
    my $n = $id.split('/')[1].lc;
    return Nil unless $n ~~ /^ <[a..z]> <[a..z0..9-]> ** 0..31 $/;
    my %need = skill-needs(%s, skill-text($home, $id));
    SlashCommand.new(
        name        => $n,
        kind        => 'agent',
        scope       => 'skill',
        description => (%s<description> // phrase('slash.use-the-skill', :$id)).Str.lines.head // '',
        hint        => phrase('slash.what-to-do-with-the-skill'),
        skills      => [$id],
        requires    => @(%need<requires>),
        body        => phrase('slash.use-the-skill-for-this', :$id),
    );
}

#| The commands a typed word could mean, best first: the name itself,
#| then names it begins, then names it is inside, then names its letters
#| appear in, in order.  'scope:' narrows to one scope.
sub find-commands(@all, Str $typed --> List) is export {
    my ($scope, $w) = $typed.contains(':') ?? $typed.split(':', 2) !! ('', $typed);
    my @pool = $scope ne '' ?? @all.grep({ .scope eq $scope }) !! @all.grep({ !.shadowed && .user });
    return @pool.List if $w eq '';
    my sub score($c) {
        my $n = $c.name;
        return 0 if $n eq $w;
        return 1 if $n.starts-with($w);
        return 2 if $n.contains($w);
        my $i = 0;
        for $w.comb -> $ch { $i = ($n.index($ch, $i) // return Inf) + 1 }
        3;
    }
    my @scored = @pool.map({ ($_, score($_)) }).grep(*[1] < Inf);
    @scored.sort({ $^a[1] <=> $^b[1] || $^a[0].name cmp $^b[0].name }).map(*[0]).List;
}

#| The command a typed word names exactly: 'review' or 'project:review'.
sub command-named(@all, Str $typed --> SlashCommand) is export {
    if $typed.contains(':') {
        my ($s, $n) = $typed.split(':', 2);
        return @all.first({ .scope eq $s && .name eq $n }) // SlashCommand;
    }
    @all.first({ .name eq $typed && !.shadowed }) // SlashCommand;
}

#| What an agent command says, with what was typed after it: $ARGUMENTS
#| is all of it, $1 to $9 its words.  Typed words the command does not
#| place are added at the end, so nothing said is lost.
sub render-command(SlashCommand $c, Str $args --> Str) is export {
    my $b = $c.body;
    my @w = $args.words;
    my $placed = $b.contains('$ARGUMENTS') || $b ~~ / '$' <[1..9]> /;
    $b = $b.subst('$ARGUMENTS', $args.trim eq '' ?? phrase('slash.what-is-in-front-of-you') !! $args.trim, :g);
    $b = $b.subst(/ '$' (<[1..9]>) /, { @w[$0 - 1] // '' }, :g);
    $b ~= "\n\n" ~ $args.trim if !$placed && $args.trim ne '';
    $b;
}

#| How an agent command is asked for, from the words after it.  @name
#| first chooses the agent; --harness NAME the harness.  Returns a hash:
#| agent, harness, args.
sub split-invocation(Str $rest --> Hash) is export {
    my @w = $rest.words;
    my ($agent, $harness) = '', '';
    loop {
        last unless @w;
        if @w[0].starts-with('@') && @w[0].chars > 1 { $agent = @w.shift.substr(1); next }
        if @w[0] eq '--harness' && @w > 1 { @w.shift; $harness = @w.shift; next }
        last;
    }
    %( :$agent, :$harness, args => @w.join(' ') );
}

#| The agent that does an agent command: the one asked for, else the
#| command's own, else the one in front of the person, else the only one
#| here.  Returns (name, reason).
sub agent-for(SlashCommand $c, Str $asked, Str $here, @agents --> List) is export {
    return ($asked, Nil) if $asked ne '';
    return ($c.agent, Nil) if $c.agent ne '';
    return ($here, Nil) if $here ne '';
    return (@agents[0], Nil) if @agents == 1;
    return (Str, phrase('slash.no-agent-is-configured-here')) unless @agents;
    (Str, phrase('slash.say-which-agent', command => $c.name, agent => @agents[0]));
}

#| The words of 321 a native command comes to, with what was typed after
#| it.  /skills search WORD reads what the registry offers; /skills
#| improve AGENT drafts a skill from that agent's kept lessons here, and
#| changes nothing.
sub native-argv(SlashCommand $c, Str $rest --> List) is export {
    my @w = $rest.words;
    return (|$c.argv, |@w).List unless $c.name eq 'skills';
    given @w[0] // 'list' {
        when 'list'    { return ('skills',) }
        when 'search'  { return ('skills', 'available', |@w[1 .. *]) }
        when 'show'    { return ('skills', 'show', |@w[1 .. *]) }
        when 'improve' { return ('skills', 'draft', |@w[1 .. *]) }
        default        { return ('skills', |@w) }
    }
}
