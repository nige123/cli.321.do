# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Agents;

#| `321 whois`, `321 agents` and an agent's profile; the packages built in.

use Do321::JSON;
use Do321::Protocol;
use Do321::Trust::Digest;
use Do321::Harness::Adapter;
use Do321::CLI::Wire;
use Do321::CLI::Help;
use Do321::Screen::Look;
use Do321::CLI::Upgrade;
use Do321::CLI::Env;
use Do321::CLI::AgentNamed;
use Do321::CLI::Commands;
use Do321::CLI::Command::Agents::Words;
use Do321::Words;

#| One agent, for a person deciding which one to ask: what it is for, what
#| each skill it carries says it does, and what the package asks to be
#| allowed and refuses outright.  Every description is the package's own
#| words, shown as the claim it is - a profile is not evidence of
#| anything, and what a run may actually do is this intersected with the
#| caller's grants and local policy (authority-is-intersection.cli.321.do).
#| `321 whois <agent>`: an introduction to one agent, for a person about
#| to address it.  The same screen answers `321 agents <agent>`.
sub cmd-whois(Env $env, Global $g, @args --> Int) is export {
    unless @args == 1 && !@args[0].starts-with('-') {
        return usage-error($env, 'whois', @args
            ?? phrase('agents.it-takes-one-agents-name-not', words => @args.join(' '))
            !! phrase('agents.say-which-agent-of-those-listed'));
    }
    cmd-agent-profile($env, $g, @args[0]);
}

#| What the harnesses on this machine would let an agent do by a means of
#| their own, a browser being the first: of the capabilities its package
#| asks for or accepts, each that some harness has such a means for, and
#| whether a harness that can hold the agent has it usable here now.
#| This reports a machine and grants nothing: a run still needs the
#| capability granted, and is placed by its grants and policy.
sub means-here(%manifest, @adapters --> List) is export {
    my @may = (|@(%manifest<capabilities><required> // []), |@(%manifest<capabilities><optional> // [])).unique;
    my @needs = @(%manifest<harness><requires> // []);
    @may.map(-> $cap { means-for($cap, @needs, @adapters) }).grep(*.elems).List;
}

sub means-for(Str $cap, @needs, @adapters --> Hash) {
    my @with = @adapters.grep({ .native{$cap}:exists });
    return %() unless @with;
    my @why = @with.map(-> $a { $a => why-not-here($a, $cap, @needs) });
    my $ok = @why.first({ .value eq '' });
    my $a = ($ok // @why.head).key;
    %(
        capability => $cap,
        harness    => $a.name,
        means      => ($a.native{$cap}<means> // '').Str,
        here       => $ok.defined,
        reason     => ($ok.defined ?? '' !! @why.head.value),
    );
}

#| Why one harness cannot lend an agent its own means for a capability
#| here; '' when it can.
sub why-not-here(Adapter $a, Str $cap, @needs --> Str) {
    return phrase('agents.the-harness-is-not-installed-here', harness => harness-display($a.name))
        unless $a.detect.available;
    my %e = $a.enforcement;
    my @lack = @needs.grep({ !%e{$_} });
    return phrase('agents.the-harness-cannot-enforce', harness => harness-display($a.name), lacking => @lack.join(', '))
        if @lack;
    $a.native-here($cap).subst(/^ 'not found: ' /, '');
}

#| An agent introduced to a person about to address it: the screen of
#| `321 whois NAME`.  Each line is the package's own field under its own
#| label.
my class AgentIntroduced {
    has Str $.name;         #= as the person typed it
    has $.agent;
    has %.m;                #= its manifest
    has @.means;            #= what a harness here has of its own for it
    has $.w;

    method say(--> Int) {
        self.say-who-it-is;
        self.say-its-skills;
        self.say-what-it-may-do;
        self.say-what-a-harness-here-has-for-it;
        self.say-its-trust-and-what-next;
        0;
    }

    method row(Str $k, Str $v) { $!w.say($_) for flat row-lines($k, $v) }

    # a skill and what it is for, in a column of its own so a long name
    # never pushes the words it explains out of line
    method note(Str $n, Str $t) {
        my @l = wrap-at($t, 54);
        $!w.say(sprintf('  %-14s %s', $n, @l[0] // ''));
        $!w.say((' ' x 17) ~ $_) for @l[1 .. *];
    }

    method say-who-it-is {
        $!w.say(header('whois', "{%!m<displayName>}, {agent-byline(%!m)}"));
        $!w.say(subtitle("{%!m<id>} {%!m<version>}", $!agent.level));
        $!w.say('');
        # The introduction: its reason for being, its personality, and its ways
        # of working (how it speaks, how it decides), then its skills and what
        # it may do.  Each line is the package's own field under its own label:
        # joining two of them into a sentence would be writing words the
        # publisher did not.
        self.row('is for:', %!m<identity><role>);
        for ('personality:', 'personality'), ('speaks:', 'tone'), ('decides:', 'decisionStyle') -> ($label, $field) {
            my $v = (%!m<identity>{$field} // '').trim;
            self.row($label, $v) if $v ne '';
        }
    }

    method say-its-skills {
        my @skills = (try $!agent.skill-notes) // ();
        return unless @skills;
        $!w.say('');
        self.row('skills:', phrase('agents.so-many-skills-as-the-package-describes', n => @skills.elems));
        self.note(.<name>, .<what>) for @skills;
    }

    method say-what-it-may-do {
        my @req = @(%!m<capabilities><required> // []);
        my @opt = @(%!m<capabilities><optional> // []);
        my @no  = @(%!m<capabilities><denied> // []);
        $!w.say('');
        self.row('may:', phrase('agents.what-it-asks-and-what-it-refuses'));
        $!w.say("  {glyph('yes')} {capability-plain($_)}") for @req;
        for @opt {
            my $if-granted = phrase('agents.a-capability-if-you-grant-it', capability => capability-plain($_));
            $!w.say("  {glyph('unknown')} $if-granted");
        }
        $!w.say("  {glyph('no')} {capability-plain($_)}") for @no;
        $!w.say('  ' ~ phrase('agents.a-run-gets-that-intersected'));
    }

    method say-what-a-harness-here-has-for-it {
        return unless @!means;
        $!w.say('');
        self.row('here:', phrase('agents.what-a-harness-here-has-for-it'));
        $!w.say('  ' ~ means-line($_)) for @!means;
    }

    method say-its-trust-and-what-next {
        $!w.say('');
        self.row('trust:', $!agent.label);
        self.row('note:', $_) for $!agent.warnings;
        $!w.say('');
        $!w.say(next-text(
            phrase('agents.ask-it-nothing-is-committed'),
            "321 $!name <request...>",
        ));
    }
}

sub cmd-agent-profile(Env $env, Global $g, Str $name --> Int) {
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my ($agent, $err) = load-agent-named($cfg, $g, $name);
    with $err {
        $env.stderr.say("321: $err");
        $env.stderr.say($cfg.configured.elems
            ?? next-text(phrase('agents.see-who-is-configured-here'), '321 agents')
            !! next-text(phrase('agents.configure-an-agent-first'), '321 help trust'));
        return EXIT-DENIED;
    }
    my %m = $agent.manifest;
    my $w = $env.stdout;
    my @means = means-here(%m, default-registry($env.stderr).all);
    if $g.brief {
        $w.say(brief-line(%m<id>, %m<version>, $agent.level, agent-byline(%m), %m<identity><role>,
                          @means.grep(*<here>).map(*<capability>).join(',')));
        return 0;
    }
    AgentIntroduced.new(:$name, :$agent, :%m, :@means, :$w).say;
}

#| One line for a means of a harness's own: there to be used, or why not.
sub means-line(%m --> Str) {
    a-means-here-or-why-not(%m, harness-display(%m<harness>));
}

sub cmd-agents(Env $env, Global $g, @args --> Int) is export {
    return cmd-agent-profile($env, $g, @args[0]) if @args == 1 && !@args[0].starts-with('-');
    return usage-error($env, 'agents', phrase('agents.it-takes-one-agents-name-or-none-not', words => @args.join(' ')))
        if @args;
    my $cfg = try trust-of($env);
    if $! { $env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
    my @list = $cfg.configured;
    if $g.brief {
        $env.stdout.say(brief-line(.id.Str, .level, ($_.pin.defined ?? .pin<version> !! ''), .alias)) for @list;
        return 0;
    }
    return say-the-agents-as-a-document($env, $cfg, @list) if $g.json-out;
    return say-there-are-no-agents($env, $cfg) unless @list;
    say-the-agents-as-a-screen($env, $cfg, @list);
}

#| The agents configured here, as a document for a program.
my sub say-the-agents-as-a-document(Env $env, $cfg, @list --> Int) {
    my @agents = @list.map({ %(
        id      => .id.Str,
        level   => .level,
        version => (.pin.defined ?? .pin<version> !! Nil),
        alias   => (.alias || Nil),
    ) });
    $env.stdout.say(encode-json(%(
        schema => '321.agents.v1',
        trust  => $cfg.path.Str,
        agents => [ @agents ],
    )));
    0;
}

#| No agent is configured yet: say where one goes.
my sub say-there-are-no-agents(Env $env, $cfg --> Int) {
    $env.stdout.print(calm(phrase('agents.no-agents-are-configured-in', trust-file => $cfg.path),
        phrase('agents.add-a-package-or-run-one-by-path'),
        :next(['help trust' => phrase('agents.how-a-package-is-pinned')])));
    0;
}

#| The agents configured here, a line each, and how to meet one.
my sub say-the-agents-as-a-screen(Env $env, $cfg, @list --> Int) {
    $env.stdout.say(header('agents'));
    $env.stdout.say(subtitle(phrase('agents.so-many-agents-configured', n => @list.elems), $cfg.path.Str));
    $env.stdout.say('');
    for @list -> $r {
        my $alias = $r.alias ne '' ?? '  alias ' ~ $r.alias !! '';
        my $version = $r.pin.defined ?? '  ' ~ $r.pin<version> !! '';
        $env.stdout.say(sprintf('%-32s %-12s%s%s', $r.id.Str, $r.level, $version, $alias));
    }
    my $first = @list[0].alias ne '' ?? @list[0].alias !! @list[0].id.Str;
    $env.stdout.say('');
    $env.stdout.say(next-text(phrase('agents.read-what-one-of-them-is-for'), "321 agents $first"));
    $env.stdout.say(phrase('agents.then-ask-one-of-them'));
    $env.stdout.say("       321 $first <request...>");
    0;
}

#| What the prompt package says it is: its agent.json.
my sub prompt-package-manifest(--> Str) {
    q:to/JSON/;
        {
          "schema": "agent-package.v1",
          "id": "local/prompt",
          "name": "prompt",
          "displayName": "Prompt",
          "version": "0.1.0",
          "publisher": { "domain": "" },
          "licence": { "spdx": "Apache-2.0" },
          "identity": {
            "role": "a reader that answers one question about the files it can see, in text, and changes nothing",
            "byline": "the plain-spoken page reader",
            "tone": "direct"
          },
          "prompts": ["prompts/identity.md"],
          "capabilities": {
            "required": ["repo.read", "model.text"],
            "optional": [],
            "denied": ["repo.write", "files.write", "shell.run", "net.fetch", "deploy.invoke"]
          },
          "harness": { "requires": ["tool_allowlist", "structured_output"] },
          "placement": { "allowed": ["client", "server"] },
          "outputSchemas": { "default": "schemas/outcome.json" }
        }
        JSON
}

#| What the prompt package tells the model it is.
my sub prompt-package-identity(--> Str) {
    q:to/MD/;
        You answer the question in the work below by reading the repository you are given, and you reply in text only.

        You change nothing: no file is created, edited or deleted, and no command is run. If the question cannot be answered from what you can see, say what is missing instead of guessing.

        Put the whole answer in `summary`. When the work asks for a file's content, `summary` is that content and nothing else.
        MD
}

#| The shape the prompt package answers in.
my sub prompt-package-outcome-schema(--> Str) {
    q:to/JSON/;
        {
          "type": "object",
          "additionalProperties": false,
          "required": ["status", "summary"],
          "properties": {
            "status": {"type": "string", "enum": ["changed", "no_change", "blocked"]},
            "summary": {"type": "string", "description": "The whole answer, as text."},
            "blocked_on": {"type": "string", "description": "When status is blocked, the single thing that is missing."},
            "conditions": {"type": "array",
              "description": "One element per done condition, in the order they were given.",
              "items": {"type": "object", "required": ["met"],
                "properties": {"met": {"type": "boolean"}, "proof": {"type": "string"}}}}
          }
        }
        JSON
}

#| The packages built into the runtime, written out on request so a
#| caller with only the binary can use them by path.  `prompt` is the
#| prompt-only package (packages/prompt in the repository).
sub builtin-packages(--> Hash) {
    %( prompt => %(
        'agent.json' => prompt-package-manifest(),
        'prompts/identity.md' => prompt-package-identity(),
        'schemas/outcome.json' => prompt-package-outcome-schema(),
    ) );
}

#| Write a built-in package under $home/packages/<name> if it is not
#| already there, word for word, with its DIGEST; returns the directory.
sub materialise-builtin(Str $name, IO::Path $home --> IO::Path) is export {
    my %files = builtin-packages(){$name} // die phrase('agents.no-built-in-package-named', :$name);
    my $dir = $home.add('packages').add($name);
    my $same = $dir.d && %files.kv.map(-> $rel, $text { $dir.add($rel).f && $dir.add($rel).slurp eq $text }).all.so;
    write-the-package(%files, $dir, $home) unless $same;
    $dir;
}

#| A built-in package's files written out word for word, then its DIGEST.
my sub write-the-package(%files, IO::Path $dir, IO::Path $home) {
    mkdir-private($home);
    mkdir-p($dir);
    for %files.kv -> $rel, $text {
        my $f = $dir.add($rel);
        mkdir-p($f.parent);
        $f.spurt($text);
    }
    write-digest-file($dir, compute($dir)[0]);
}
