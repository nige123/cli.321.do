# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Hook;

#| `321 hook`: what a harness calls before and after a tool, and the baseline it keeps.

use Data::Native;
use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Controller::Exercised;
use Do321::CLI::Wire;
use Do321::Controller;
use Do321::Learn;
use Do321::CLI::Env;
use Do321::Words;

#| One call of the glue: a harness, at one of its own events, asks a
#| controller about the work, and is answered in its own terms.  What
#| the harness can do at this control decides what a controller that
#| cannot be asked leads to: enforcing stops, advisory warns, and
#| nothing is let through quietly.
my class HookCall {
    has Env $.env;
    has Str $.harness;
    has Str $.name;              # the controller's name
    has Str $.control;
    has $.adapter;
    has $.controller;
    has %!native;                # the event, as the harness sent it
    has $!workspace;
    has $!headless;
    has %!found;                 # what the controller found governing here
    has $!strength;              # what this harness can do at this control, here
    has Verdict $!v;
    has Verdict $!said;          # what the controller itself said, where that differs from the answer given
    has $!code = 0;
    has $!out = '';
    has $!err = '';

    method answer(--> Int) {
        self.read-the-event;
        %!found = $!controller.discover($!workspace);
        return 0 unless %!found;                       # nothing governs here: stay out of the way
        $!strength = control-strength($!headless ?? $!adapter.headless-controls !! $!adapter.controls, $!control);
        self.ask-the-controller;
        self.never-let-it-through-unchecked;
        self.keep-what-happened;
        self.reply;
    }

    method read-the-event {
        my @lines;
        loop { my $l = $!env.stdin.next; last without $l; @lines.push($l) }
        my $parsed = try parse-json(@lines.join("\n"));
        %!native = $parsed ~~ Associative ?? %$parsed !! %();
        $!workspace = ((%!native<cwd> // '') ~~ Str && (%!native<cwd> // '') ne '') ?? %!native<cwd> !! $*CWD.Str;
        $!headless = (%*ENV<DO_321_HEADLESS> // '') eq '1';
    }

    method ask-the-controller {
        return self.at-a-turn-end-refused-once if $!control eq CTRL-POST-RUN and %!native<stop_hook_active>;
        return self.where-it-cannot-be-driven unless %!found<available>;
        given $!control {
            when CTRL-AUTHORITATIVE-CONTEXT { self.deliver-the-context }
            when CTRL-POST-RUN              { self.at-a-turn-end }
            default                         { self.before-an-action }
        }
    }

    method tell-the-harness {
        ($!code, $!out, $!err) = $!adapter.answer($!control, $!v,
            :headless($!headless),
            :strength($!strength),
            :controller($!name),
        );
    }

    #| The harness's own loop guard: this turn was already refused once,
    #| so it ends whatever is said now and an agent is never trapped.
    #| iz4 is still asked, because the agent may have put it right: its
    #| last word must not go on showing the refusal, and a pass moves
    #| the baseline as any allowed turn end does.
    method at-a-turn-end-refused-once {
        my $session = $!adapter.session-key(%!native);
        my $again = $!controller.verify($!workspace, %(
            summary => $!adapter.final-words(%!native),
            base    => read-baseline($!env, $!harness, $session, $!workspace),
        ));
        store-baseline($!env, $!harness, $session, $!workspace, tree-of($again)) if $again.ran and not $again.stops;
        $!said = $again;
        my $why = phrase('hook.let-through-already-refused-once');
        $!v = $again.ran && !$again.stops ?? $again !! unavailable(POINT-VERIFY, $why);
    }

    method where-it-cannot-be-driven {
        $!v = unavailable('',
            phrase('hook.the-controller-cannot-be-driven-here', name => $!name, why => %!found<reason>));
        self.tell-the-harness;
    }

    method deliver-the-context {
        my ($text, $why) = $!controller.context($!workspace);
        if $why.defined {
            # The context is told, never enforced: say, where the person will
            # see it, that it was not delivered.
            $!v = unavailable(POINT-CONTEXT, phrase('hook.the-context-could-not-be-read', :$why));
            ($!code, $!out, $!err) = $!adapter.answer($!control, $!v,
                :headless($!headless),
                :strength(STRENGTH-ADVISES),
                :controller($!name),
            );
        }
        else {
            $!v = Verdict.new(:point(POINT-CONTEXT),
                :result(RESULT-PASS), :reason(phrase('hook.the-context-was-delivered')));
            $!out = $text;
        }
        # The session starts here: the tree as it stands is the baseline
        # the first turn is measured from.  Dirt already in the tree is
        # not that turn's doing.
        my $session = $!adapter.session-key(%!native);
        store-baseline($!env, $!harness, $session, $!workspace, $!controller.baseline($!workspace));
    }

    method at-a-turn-end {
        my $session = $!adapter.session-key(%!native);
        if not $!adapter.turn-wrote(%!native) {
            # Nothing this turn could have changed a file: there is nothing
            # to verify and no report owed.  Said so in the log, not asked.
            $!v = Verdict.new(
                :point(POINT-VERIFY),
                :result(RESULT-PASS),
                :!asked,
                :reason(phrase('hook.not-asked-nothing-could-change-files')),
            );
        }
        else {
            my $base = read-baseline($!env, $!harness, $session, $!workspace);
            $!v = $!controller.verify($!workspace, %( summary => $!adapter.final-words(%!native), base => $base ));
            # A turn allowed to end moves the baseline to where it left the
            # tree; a refused one keeps it, so the same changes are measured
            # when the agent tries again.
            store-baseline($!env, $!harness, $session, $!workspace, tree-of($!v)) if $!v.ran and not $!v.stops;
        }
        self.tell-the-harness;
    }

    method before-an-action {
        my $action = $!adapter.translate-event($!control, %!native);
        if $action.defined { $!v = $!controller.check-action($!workspace, $action) }
        else               {
            $!v = unavailable(POINT-ACTION,
                phrase('hook.the-harness-gave-no-action', harness => $!harness, control => $!control))
        }
        self.tell-the-harness;
    }

    #| The rule holds whatever an adapter's translation does or forgets: a
    #| control that can stop the thing never lets it through unchecked, and
    #| an unchecked pass-through is never silent.
    method never-let-it-through-unchecked {
        my $asked = !($!control eq CTRL-POST-RUN && %!native<stop_hook_active>);
        return unless $asked;
        return if $!v.ran;
        my @can-stop = CTRL-FILESYSTEM-GUARD, CTRL-SHELL-GUARD, CTRL-PRE-TOOL, CTRL-PRE-ACTION, CTRL-POST-RUN;
        my $stops = $!strength eq STRENGTH-ENFORCES && is-in($!control, @can-stop);
        if $stops and $!code == 0 {
            $!code = 2;
            $!out = '';
            $!err = phrase('hook.enforcement-could-not-be-performed', controller => $!name.uc, why => $!v.reason);
        }
        elsif not $stops and $!out eq '' and $!err eq '' {
            $!err = phrase('hook.it-did-not-check-this', controller => $!name.uc, why => $!v.reason);
        }
    }

    method keep-what-happened {
        hook-log($!name, $!harness, $!control, $!v, $!out ~ $!err);
        # What really happened here, for `321 iz4 status`: never in the way
        # of the answer, and nothing when the controller was asked nothing.
        record-exercised(
            home-of($!env),
            exercised-key(%!found, $!workspace),
            $!harness,
            $!adapter.session-key(%!native),
            $!control,
            exercised-outcome($!control, $!said // $!v),
        );
    }

    method reply(--> Int) {
        $!env.stdout.print($!out) if $!out ne '';
        $!env.stderr.print($!err) if $!err ne '';
        $!code;
    }
}

#| The glue a harness calls at one of its own events.  It reads the
#| native event on stdin, translates it, asks the controller, and answers
#| in the harness's terms.  Each call is appended to DO_321_HOOK_LOG when
#| that is set, which is how a run proves its hooks really fired.
sub cmd-hook(Env $env, @args --> Int) is export {
    return usage-error($env, 'hook', phrase('hook.a-hook-is-called-by-a-harness'))
        if @args != 3;
    my ($harness, $name, $control) = @args;
    return status-line($env) if $control eq STATUS-LINE and $name eq 'iz4';
    my $adapter = $env.adapters.get($harness);
    my $controller = controller-named($name);
    without $adapter { $env.stderr.say(phrase('hook.the-hook-knows-no-harness', :$harness)); return EXIT-USAGE }
    without $controller { $env.stderr.say(phrase('hook.the-hook-knows-no-controller', :$name)); return EXIT-USAGE }
    unless is-in($control, controls()) {
        $env.stderr.say(phrase('hook.the-hook-knows-no-control', :$control)); return EXIT-USAGE
    }
    HookCall.new(:$env, :$harness, :$name, :$control, :$adapter, :$controller).answer;
}

#| What a project's exercised records are filed under: its IZ4, so the
#| hooks and a status run from any directory of the project agree; the
#| workspace itself when the controller names no subject.
sub exercised-key(%found, Str $workspace --> Str) is export {
    (%found<subject> // '') ne '' ?? %found<subject>.Str !! $workspace;
}

#| Where a session's baseline lives: the tree the current turn began
#| from, under ~/.321/sessions/<harness>/<session>.json with the workspace
#| it belongs to.  No session name, no baseline: verify measures from HEAD
#| as it always did.
sub baseline-file(Env $env, Str $harness, Str $session --> IO::Path) {
    return IO::Path if $session eq '';
    home-of($env).add('sessions').add($harness).add("$session.json");
}

sub read-baseline(Env $env, Str $harness, Str $session, Str $workspace --> Str) {
    my $f = baseline-file($env, $harness, $session);
    return '' without $f;
    return '' unless $f.f;
    my $doc = try parse-json($f.slurp);
    return '' unless $doc ~~ Associative;
    return '' unless ($doc<workspace> // '') eq $workspace.IO.absolute;
    my $tree = ($doc<tree> // '').Str;
    $tree ~~ / ^ <[0..9a..f]> ** 40 $ / ?? $tree !! '';
}

sub store-baseline(Env $env, Str $harness, Str $session, Str $workspace, Str $tree) {
    return if $tree eq '';
    my $f = baseline-file($env, $harness, $session);
    return without $f;
    try {
        mkdir-private(home-of($env));
        mkdir-p($f.parent);
        $f.spurt(encode-json(%(
            workspace => $workspace.IO.absolute.Str,
            tree      => $tree,
            at        => now-stamp(),
        )) ~ "\n");
    }
}

sub hook-log(Str $controller, Str $harness, Str $control, Verdict $v, Str $reply = '') {
    my $path = %*ENV<DO_321_HOOK_LOG> // '';
    return if $path eq '';
    my %line =
        controller => $controller,
        harness    => $harness,
        control    => $control,
        point      => $v.point,
        result     => $v.result,
        reason     => $v.reason,
        invariants => [ |$v.invariants.map(*.Str) ];
    # A turn that owed nothing was never put to the controller: the line
    # says so, and a receipt counts it as no hook answered.
    %line<asked> = False unless $v.asked;
    # what the hook said back to the harness, by hash: the run counts it as input it delivered
    %line<reply> = %( sha256 => sha256-hex($reply.encode), bytes => $reply.encode.elems ) if $reply ne '';
    try {
        my $fh = $path.IO.open(:a);
        $fh.say(encode-json(%line));
        $fh.close;
    }
}

#| The status line: iz4's last word on the workspace Claude Code is in,
#| as iz4 wrote it, or nothing.  It runs every few seconds and its output
#| is the line itself, so it never fails loudly.
sub status-line(Env $env --> Int) {
    my @lines;
    loop { my $l = $env.stdin.next; last without $l; @lines.push($l) }
    my $parsed = try parse-json(@lines.join("\n"));
    my %in = $parsed ~~ Associative ?? %$parsed !! %();
    my $ws = (%in<workspace> ~~ Associative ?? %in<workspace><current_dir> !! Nil) // %in<cwd> // $*CWD.Str;
    my $line = iz4-last-line($ws ~~ Str ?? $ws !! $*CWD.Str);
    $env.stdout.say($line) if $line ne '';
    0;
}
