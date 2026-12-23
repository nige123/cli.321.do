# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Agent;

#| `321 AGENT REQUEST`: a person's own run, from typed words to its receipt.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Trust::Keys;
use Do321::Trust::Words;
use Do321::Run;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::Screen::Catalogue;
use Do321::Operations::Dossier;
use Do321::Run::Choose;
use Do321::Run::Resources;
use Do321::Run::Dir;
use Do321::CLI::Env;
use Do321::CLI::Command::Mission;
use Do321::CLI::Workspace;
use Do321::CLI::AgentNamed;
use Do321::CLI::Package;
use Do321::CLI::Steering;
use Do321::CLI::Render;
use Do321::CLI::Operator;
use Do321::Words;

#| A run asked for at the terminal, from the words typed to the receipt
#| said: each method is a stage, and a stage that ends the command
#| returns its exit code.
my class RunAtTheTerminal {
    has Env $.env;
    has Global $.g;
    has Str $.name;             #= the agent, as the person typed it
    has @.words;                #= the request, as typed
    has Str $!request;
    has $!cfg;
    has $!agent;
    has $!workspace;
    has $!kind;
    has %!wp;
    has $!want;
    has $!approval-row;
    has $!home;
    has $!run-dir;
    has $!raw-package;
    has $!steering;
    has $!ctx;
    has $!directives;
    has $!signals;
    has $!out;
    has $!shown = 0;            #= the events said on the screen so far
    has $!live;
    has $!sink;
    has %!receipt;
    has $!report;

    method answer(--> Int) {
        self.take-the-request;
        my $ended = self.load-the-agent // self.hand-it-on-if-it-delegates // self.need-a-request
                 // self.build-the-package // self.ask-what-it-wants // self.hold-to-the-project-pins;
        return $ended with $ended;
        self.assume-the-approval;
        $ended = self.make-the-run-folder;
        return $ended with $ended;
        self.say-the-header;
        self.listen-for-steering-and-signals;
        self.choose-how-to-show-it;
        self.run-it;
        self.keep-what-it-left;
        self.say-how-it-ended;
        exit-for(%!receipt<status>);
    }

    #| Hal is the demo's agent.  Asked for where nobody has set up an agent
    #| of that name, Hal is not refused out of hand: the demo has one.
    method hal-is-only-in-the-demo(Str $err --> Bool) {
        $!name eq 'hal' && $!g.package-dir eq ''
            && $err eq phrase('trust.no-agent-of-that-name-is-configured',
                name => 'hal', trust-file => $!cfg.display-path);
    }

    #| A person at a terminal asked for Hal: the demo opens and Hal goes
    #| out on their words.  It says first that it is the demo, and why.
    method send-hal-out-in-the-demo(--> Int) {
        return cmd-mission($!env, $!g, ['tui', 'demo']) if $!request eq '';
        cmd-mission($!env, $!g, ['tui', 'demo', 'hal', $!request]);
    }

    #| The one next step for a name nothing here answers to.
    method what-to-do-about-no-such-agent(Str $err --> Str) {
        my $a-program-is-reading = $!g.brief || $!g.json-out;
        return next-text('see Hal in the demo, where no agent runs', '321 tui demo')
            if self.hal-is-only-in-the-demo($err) and $*KERNEL.name eq 'linux' and not $a-program-is-reading;
        $!cfg.configured.elems
            ?? next-text('see who is configured here', '321 agents')
            !! next-text('configure an agent first', '321 help trust');
    }

    method take-the-request {
        $!request = @!words.join(' ').trim;
        # a lone "-" takes the request from standard input, to the end, so a
        # caller can hand over a long prompt without argv or a shell; steering
        # is then off, since stdin has been consumed
        return unless @!words == 1;
        return unless @!words[0] eq '-';
        my @lines;
        loop { my $l = $!env.stdin.next; last without $l; @lines.push($l) }
        $!request = @lines.join("\n").trim;
        $!g.non-interactive = True;
    }

    method load-the-agent(--> Int) {
        $!cfg = try trust-of($!env);
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
        my ($loaded, $err) = load-agent-named($!cfg, $!g, $!name);
        with $err {
            return self.send-hal-out-in-the-demo if self.hal-is-only-in-the-demo($err) and screen-wanted($!env, $!g);
            $!env.stderr.say("321: $err");
            $!env.stderr.say(self.what-to-do-about-no-such-agent($err));
            return EXIT-DENIED;
        }
        $!agent = $loaded;
        Int;
    }

    # An agent that delegates is not run here: its answer is a plan, which
    # an orchestration of its own checks and runs.
    # A run asked for another kind of answer (--schema) is one run, not a plan.
    method hand-it-on-if-it-delegates(--> Int) {
        return Int unless $!agent.manifest<delegates> ~~ Associative;
        return Int if $!request eq '';
        return Int unless $!g.schema eq '';
        cmd-mission($!env, $!g, ['orchestrate', $!name, |@!words]);
    }

    # Only a name that resolves is asked what it should do; an unknown
    # name was answered above, so no '321 status status' is ever suggested.
    method need-a-request(--> Int) {
        if $!request eq '' {
            $!env.stderr.say("321: what should $!name do? Give the request after the agent name.");
            $!env.stderr.say(next-text('say it in plain words', "321 $!name status"));
            return EXIT-USAGE;
        }
        Int;
    }

    method build-the-package(--> Int) {
        ($!workspace, $!kind) = resolve-workspace($!g.workspace);
        # A package that can never read or write files gets no workspace:
        # whatever repository the terminal happens to be in is not evidence
        # of anything the run did.
        ($!workspace, $!kind) = ('', 'none') unless touches-workspace($!agent.manifest);
        %!wp = (try build-package($!cfg, $!agent, $!g, $!request, $!workspace, $!kind,
                                  home => home-of($!env))) // %();
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-USAGE }

        Int;
    }

    # What the agent asks the runtime for, for this request: read from its
    # own curation and what was recorded here, and from what was set by hand.
    method ask-what-it-wants(--> Int) {
        $!want = try want-for(home-of($!env), $!agent, %!wp, $!g.asked);
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-USAGE }
        Int;
    }

    # What the project pins: a run on another version of the agent or of a
    # skill is refused before anything starts, and told what differs.
    method hold-to-the-project-pins(--> Int) {
        if package-pin-problems(home-of($!env), $!agent, %!wp) -> @differs {
            $!env.stderr.say("{glyph('no')} 321 $!name: $_") for @differs;
            $!env.stderr.say(next-text('see what this project pins beside what is here', '321 trust project'));
            return EXIT-DENIED;
        }
        Int;
    }

    # The CLI invocation is itself the human approval: for an interactive
    # operator `go`, plan first and attach an approval bound to that plan.
    # What was assumed is a row of the header below, never a line above it.
    method assume-the-approval {
        $!approval-row = assume-operator-approval($!env, $!g, $!cfg, $!agent, %!wp, $!request);
    }

    method make-the-run-folder(--> Int) {
        $!home = home-of($!env);
        $!run-dir = $!home.add('runs').add(%!wp<packageId>);
        # the runs directory is made private as a hosted start makes it, so a
        # foreground run under a group-writable umask leaves none a later
        # start must refuse
        try { private-dir($!home.add('runs')); mkdir-p($!run-dir); $!run-dir.chmod(0o700) };
        if $! { $!env.stderr.say("321: {$!.message}"); return EXIT-INTERNAL }
        $!raw-package = to-wire('WorkPackage', %!wp);
        try $!run-dir.add('work-package.json').spurt($!raw-package ~ "\n");

        Int;
    }

    # The header a person reads before anything happens.  By default it is
    # the title and the byline, and the rows that are theirs to know about:
    # where the agent may edit and what was approved in their name.  The
    # trust label, the warnings, the grants and how to steer are --verbose.
    # It goes to standard error so a pipe on standard output gets the run
    # alone; on a terminal it is dressed like every other 321 screen.
    method say-the-header {
        my @grants = @(%!wp<capabilities><granted> // []);
        # The title, then a byline: a page says who wrote it, a run says who is
        # answering.  The identity is the publisher's domain and the agent's name;
        # the version stands beside it and is never part of it
        # (identity-outlives-the-model.cli.321.do).  One word says whether the
        # package is signed; the rest of the trust story is --verbose.
        my $version = (%!wp<agent><version> // '').Str;
        my $signed  = $!agent.verified ?? ', signed' !! ', unsigned';
        my $who     = $!agent.id ~ ($version ne '' ?? " $version" !! '') ~ $signed;
        my @header = header($!name, $!request.subst(/\s+/, ' ', :g).trim),
                     byline("{$!agent.manifest<displayName>}, {agent-byline($!agent.manifest)}", $who);
        my @rows;
        my sub row(Str $k, Str $v) { @rows.append(row-lines($k, $v)) }
        if $!g.verbose {
            row('trust:', $!agent.label);
            row('note:', $_) for $!agent.warnings;
        }
        row('workspace:', "$!workspace (git); you commit, the agent only edits") if $!kind eq 'git';
        row('grants:', @grants ?? @grants.join(', ') !! 'none') if $!g.verbose;
        row('approval:', $!approval-row) if $!approval-row.defined;
        $!steering = $!env.interactive && !$!g.non-interactive;
        row('steer:', 'type to steer; /pause, /resume, /stop; Ctrl-C stops') if $!steering and $!g.verbose;
        @header.append('', |@rows) if @rows;    # the rows are their own chunk, when there are any
        my $text = @header.join("\n") ~ "\n\n";
        # in pipeline mode there is no screen to open: the records are the run
        $!env.stderr.print(pretty-on-err() ?? "\n" ~ pretty($text, :on) !! $text) unless $!g.brief;
        air-begun();
    }

    method listen-for-steering-and-signals {
        my $ctx = Cancel.new;
        my $directives = Mailbox.new(:capacity(64));
        if $!steering {
            my $in = $!env.stdin;
            my $pid = %!wp<packageId>;
            start { read-steering($ctx, $in, $directives, $pid) }
        }
        my Mailbox $signals;
        if $!env.signals {
            my $pid = %!wp<packageId>;
            $signals = Mailbox.new(:capacity(8));
            signal(SIGTERM, SIGINT).tap(-> $s {
                $signals.try-send(local-directive($pid, 1 +< 30, DIRECTIVE-STOP, '', "signal {$s.Str}", 'signal'))
            });
        }
        ($!ctx, $!directives, $!signals) = $ctx, $directives, $signals;
    }

    method choose-how-to-show-it {
        $!out = $!env.stdout;
        $!live = Live.new(:w($!out), :width(screen-cols()));
        # What a person sees while it runs: on a terminal, one live line under
        # the header, turning while a step runs, rewritten per event and wiped before the verdict; with
        # --verbose (or DO_321_PROGRESS=1 in a pipe) one line per event, kept;
        # into a pipe otherwise, nothing until the verdict.
        $!sink = self!the-sink-for-this-screen;
    }

    #| Where each event goes: a record, a line kept, the live line, or nowhere.
    method !the-sink-for-this-screen {
        return SinkFunc.new(:f(-> %e { $!out.say(to-wire('RunEvent', %e)) })) if $!g.json-out;
        return SinkFunc.new(:f(-> %e { $!out.say(brief-line(%e<kind>, brief-event-text(%e))) })) if $!g.brief;
        return SinkFunc.new(:f(-> %e { $!shown += render-event($!out, %e) ?? 1 !! 0 }))
            if $!g.verbose or progress-on();
        return SinkFunc.new(:f(-> %e { my $t = brief-event-text(%e); $!live.say($t) if $t ne '' }))
            if pretty-on();
        SinkFunc.new(:f(-> % {}));
    }

    method run-it {
        my ($found, $absent) = resolve-resources(home-of($!env), @(%!wp<resources> // []));
        my $options = Options.new(
            :directives($!directives),
            :signals($!signals),
            :sink($!sink),
            :history-dir($!run-dir.Str),
            :resources(@$found),
            :resource-problems(@$absent),
            :skills-home(home-of($!env)),
            :policy($!cfg.policy),
            :adapter($!g.adapter),
            :package-raw($!raw-package.encode('utf-8')),
            :want($!want),
            :models(models-here(home-of($!env))),
        );
        %!receipt = runner-of($!env).run($!ctx, %!wp, $!agent, $options);
    }

    method keep-what-it-left {
        $!ctx.cancel;
        $!live.stop;
        %!receipt = sign-receipt-if-keyed(%!receipt, home-of($!env));
        # the report before the receipt file, as a hosted run does
        $!report = (try leave-step-report(%!receipt, %!wp, home => home-of($!env))) // '';
        try $!run-dir.add('receipt.json').spurt(to-pretty('RunReceipt', %!receipt) ~ "\n");
        with %!receipt<evidence><proposal> {
            try $!run-dir.add('proposal.json').spurt(to-pretty('DeploymentProposal', $_) ~ "\n")
        }
    }

    method say-how-it-ended {
        if $!g.json-out { $!out.say(to-wire('RunReceipt', %!receipt)); return }
        # the receipt's record, last: the verdict word first, then what a caller
        # comes back for
        if $!g.brief {
            $!out.say(brief-line(
                outcome-of(%!receipt<status>),
                %!wp<packageId>,
                %!receipt<summary> // '',
                $!run-dir.add('receipt.json').Str,
                %!receipt<blockedOn> // '',
            ));
            return;
        }
        my $prefix = '321 ' ~ ($!g.package-dir ne '' ?? "--package-dir {$!g.package-dir} " !! '') ~ $!name;
        my $invocation = $prefix ~ ' ' ~ ($!request.contains("\n") ?? '-' !! $!request);
        # the block opens with air only when a run's lines came before it
        render-receipt($!out, %!receipt, $!run-dir,
            :$invocation,
            :$prefix,
            :workspace($!workspace),
            :lead($!shown > 0),
            :verbose($!g.verbose),
        );
        return if $!report eq '';
        my $report = $!report.subst('local/operation/', '');
        $!out.say(row-lines('report:', "left on {$report}: 321 reports show $report").join("\n"));
    }
}

#| `321 <agent> <request…>`: build a WorkPackage under local policy and
#| run it through exactly the path a delegated package takes.  Nothing
#| here is a blanket approval.
sub cmd-agent(Env $env, Global $g, Str $name, @words --> Int) is export {
    RunAtTheTerminal.new(:$env, :$g, :$name, :@words).answer;
}
