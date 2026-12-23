# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Commands;

#| `321 commands`, and the slash words a harness hands back as a command.

use Do321::JSON;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::CLI::Slash;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::Learnt;
use Do321::CLI::Commands;
use Do321::CLI::Command::Commands::Words;
use Do321::Words;

my sub commands-here(Env $env, Global $g --> List) {
    my ($ws) = resolve-workspace($g.workspace);
    all-commands(home => home-of($env), from => ($ws ne '' ?? $ws.IO !! $*CWD));
}

my sub agent-names(Env $env --> List) {
    my $cfg = try trust-of($env);
    $cfg.defined ?? $cfg.configured.map({ .alias ne '' ?? .alias !! .id.Str }).List !! ();
}

#| A slash command as the words of 321 it comes to.  Returns (exit code)
#| when it was answered here, or (Nil, words...) to go on with.  A native
#| command is 321's own words; an agent command is a run of an agent,
#| given the command's skills and asking for what it requires, which the
#| trust file grants or refuses as for any request.
sub slash-to-words(Env $env, Global $g, Str $typed, Str $rest --> List) is export {
    my ($all) = commands-here($env, $g);
    my $c = command-named(@$all, $typed);
    without $c {
        my @near = find-commands(@$all, $typed).head(3).map({ '/' ~ .name });
        my $did-you-mean = @near ?? phrase('commands.did-you-mean-one-of', near => @near.join(' or ')) !! '';
        $env.stderr.say("{glyph('no')} 321: {phrase('commands.no-command-is-called', name => $typed)}" ~ $did-you-mean);
        $env.stderr.say(next-text(phrase('commands.see-the-commands-here'), '321 commands'));
        return (EXIT-USAGE,);
    }
    if $c.kind eq 'native' {
        return (cmd-commands($env, $g, []),) if $c.name eq 'help';
        return (Nil, |native-argv($c, $rest)) if $c.argv;
        $env.stderr.say("{glyph('no')} 321: {phrase('commands.it-is-a-word-of-mission-control', name => $c.name)}");
        return (EXIT-USAGE,);
    }
    my %i = split-invocation($rest);
    my ($agent, $why) = agent-for($c, %i<agent>, '', agent-names($env));
    with $why { $env.stderr.say("{glyph('no')} 321 /{$c.name}: $why"); return (EXIT-USAGE,) }
    # whether it can hold the run to its grants is the runtime's to say; whether it is one is said here
    if %i<harness> ne '' {
        $g.adapter = harness-named-by($env, $c, %i<harness>) // return (EXIT-USAGE,);
    }
    $g.wants.push($_) for $c.requires;
    $g.skill.push($_) for $c.skills;
    (Nil, $agent, render-command($c, %i<args>));
}

#| The harness a slash command's invocation named, by the name the
#| runtime knows it by; Nil, said, where no harness here has that name.
my sub harness-named-by(Env $env, $c, $named) {
    my $h = $named.lc ~~ /^ 'claude' ['-'? 'code']? $/ ?? 'claude_code' !! $named.lc;
    return $h with $env.adapters.get($h);
    $env.stderr.say("{glyph('no')} 321 /{$c.name}: {phrase('commands.no-harness-is-called', :$named)}");
    $env.stderr.say(next-text(phrase('commands.see-the-harnesses-here'), '321 harness can'));
    Nil;
}

#| What `321 commands` says: the commands here, one of them, or the files
#| that would be commands, checked.
my class CommandsSaid {
    has Env $.env;
    has Global $.g;
    has @.a;            #= the words after `commands`, without the flags
    has Bool $.json;
    has @.all;
    has $.bad;          #= (path, reason) for each file that is not a command
    has $.w;

    method list(--> Int) {
        my @show = @!all.grep({ .user });
        return self.list-as-a-document if $!json;
        return self.list-as-records(@show) if $!g.brief;
        self.list-as-a-screen(@show);
    }

    method list-as-a-document(--> Int) {
        $!w.say(encode-json(%(
            schema   => '321.commands.v1',
            commands => @!all.map({ self.document-of($_) }).Array,
            problems => $!bad.map({ %(
                path    => .[0],
                problem => .[1],
            ) }).Array,
        )));
        return $!bad.elems ?? 1 !! 0;
    }

    #| One command as the list's document gives it.
    method document-of($c --> Hash) {
        %(
            name        => $c.name,
            kind        => $c.kind,
            scope       => $c.scope,
            description => $c.description,
            hint        => $c.hint,
            agent       => $c.agent,
            skills      => [ |$c.skills ],
            requires    => [ |$c.requires ],
            invocation  => $c.invocation,
            context     => $c.context,
            shadowed    => $c.shadowed,
            |($c.path ne '' ?? (path => $c.path) !! ()),
        );
    }

    method list-as-records(@show --> Int) {
        $!w.say(.full ~ "	" ~ .kind ~ "	" ~ (.shadowed ?? 'shadowed' !! 'used') ~ "	" ~ .description) for @show;
        return $!bad.elems ?? 1 !! 0;
    }

    method list-as-a-screen(@show --> Int) {
        my @l = header('commands',
            phrase('commands.so-many-here-type-slash', count => @show.grep(!*.shadowed).elems)), '';
        for <native project personal builtin skill> -> $s {
            @l.append: self.lines-of-a-scope($s, @show.grep({ .scope eq $s }));
        }
        for @$!bad -> $b { @l.push("{glyph('no')} {$b[0]}: {$b[1]}") }
        @l.push('') if @$!bad;
        @l.push(next-text(
            phrase('commands.write-one-for-this-repository'),
            '321 commands check',
        ));
        learn-say($!env, @l);
        return $!bad.elems ?? 1 !! 0;
    }

    #| The commands from one place, under the words that say where that is.
    method lines-of-a-scope(Str $s, @in --> List) {
        return () unless @in;
        my @l;
        @l.push(where-these-commands-are-from($s));
        for @in -> $c {
            my $n = '/' ~ ($c.shadowed ?? $c.full !! $c.name);
            @l.push(sprintf('  %-22s %s', $n, $c.description ~ ($c.shadowed
                ?? phrase('commands.a-nearer-one-has-the-name')
                !! '')));
        }
        @l.push('');
        @l.List;
    }

    method show(--> Int) {
        return usage-error($!env, 'commands', phrase('commands.say-which-command-to-show')) unless @!a > 1;
        my $c = command-named(@!all, @!a[1].subst(/^ '/'/, ''));
        without $c {
            my $no-such-command = phrase('commands.no-command-is-called', name => @!a[1]);
            $!env.stderr.say("{glyph('no')} 321 commands: $no-such-command");
            return EXIT-USAGE;
        }
        return self.show-as-a-document($c) if $!json;
        my @l = header("/{$c.name}", $c.description), '';
        @l.append: row-lines('from', $c.scope ~ ($c.path ne '' ?? ", {$c.path}" !! ''));
        @l.append: self.rows-on-what-it-does($c);
        @l.push('');
        @l.push(next-text(phrase('commands.try-the-command'), "321 /{$c.name}" ~ ($c.hint ne ''
            ?? " {$c.hint}"
            !! '')));
        learn-say($!env, @l);
        return 0;
    }

    method show-as-a-document($c --> Int) {
        $!w.say(encode-json(%(
            name        => $c.name,
            kind        => $c.kind,
            scope       => $c.scope,
            description => $c.description,
            hint        => $c.hint,
            agent       => $c.agent,
            skills      => [ |$c.skills ],
            requires    => [ |$c.requires ],
            invocation  => $c.invocation,
            context     => $c.context,
            body        => $c.body,
            words       => [ |$c.argv ],
        )));
        return 0;
    }

    method rows-on-what-it-does($c --> List) {
        if $c.kind eq 'native' {
            my $does = $c.argv
                ?? phrase('commands.these-words-with-no-model', argv => $c.argv.join(' '))
                !! phrase('commands.a-word-of-mission-control');
            return row-lines('does', $does).List;
        }
        my $asks-for = $c.requires
            ?? phrase('commands.asked-for-as-grants', requires => $c.requires.join(', '))
            !! phrase('commands.nothing-beyond-the-agents-own');
        my @l;
        @l.append: row-lines('agent', $c.agent ne '' ?? $c.agent !! phrase('commands.the-one-in-front-of-you'));
        @l.append: row-lines('skills', $c.skills ?? $c.skills.join(', ') !! 'none');
        @l.append: row-lines('requires', $asks-for);
        @l.append: row-lines('asks', $c.body.lines.head // '');
        @l.List;
    }

    method check(--> Int) {
        my @files = @!a > 1 ?? @!a[1 .. *].map(*.IO) !! self.command-files-here;
        my $fail = 0;
        for @files -> $f { $fail++ if self.check-a-file($f) }
        if not @files and not $!g.brief {
            $!w.say(phrase('commands.no-command-files-here'));
        }
        return $fail ?? 1 !! 0;
    }

    #| The command files of this repository and of this person, for a
    #| check that named none.
    method command-files-here {
        (project-commands-dir($*CWD), personal-commands-dir(home-of($!env)))
            .grep(*.defined).grep(*.d)
            .map({ .dir(test => / '.md' $ /).sort }).flat;
    }

    #| Says what is wrong with one file, or that nothing is; True when it fails.
    method check-a-file($f --> Bool) {
        my @p = $f.d ?? (phrase('commands.it-is-a-folder'),) !! command-problems((try $f.slurp) // '', file => $f.Str);
        my $native = NATIVE.first({ .<name> eq $f.basename.subst(/ '.md' $/, '') });
        if $native and not @p {
            @p.push(phrase('commands.the-name-is-one-of-its-own-words', name => $native<name>));
        }
        self.say-a-checked-file($f, @p);
        so @p && !$native;
    }

    method say-a-checked-file($f, @p) {
        if $!g.brief { $!w.say((@p ?? 'invalid' !! 'valid') ~ "	" ~ $f.Str ~ "	" ~ @p.join('; ')); return }
        $!w.say(@p ?? "{glyph('no')} {$f.Str}: {@p.join('; ')}" !! "{glyph('yes')} {$f.Str}");
    }
}

#| The slash commands here: what each is, where it comes from, and any
#| file that is not one, with why.
sub cmd-commands(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ !.starts-with('--') });
    my $json = $g.json-out || is-in('--json', @args);
    my ($all, $bad) = commands-here($env, $g);
    my $said = CommandsSaid.new(
        :$env,
        :$g,
        :@a,
        json => so $json,
        all  => @$all,
        :$bad,
        w    => $env.stdout,
    );
    given @a[0] // 'list' {
        when 'list'  { return $said.list }
        when 'show'  { return $said.show }
        when 'check' { return $said.check }
        default { return usage-error($env, 'commands', phrase('commands.it-is-list-show-or-check-not', word => $_)) }
    }
}
