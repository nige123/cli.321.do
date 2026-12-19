unit module Do321::CLI::Command::Controller;

#| `321 controller`.

use Do321::JSON;
use Do321::Protocol;
use Do321::Controller::Exercised;
use Do321::CLI::Wire;
use Do321::Controller;
use Do321::Harness::Enforcement;
use Do321::Screen::Look;
use Do321::CLI::Env;
use Do321::CLI::HarnessOptions;
use Do321::CLI::Command::Hook;
use Do321::CLI::Commands;

#| The harnesses a controller command acts on: the one named; with none
#| named, the ones that are here; and if none is here, every harness 321
#| knows, so that each is still reported on.
my sub harnesses-to-act-on(Env $env, Str $harness --> List) {
    my @adapters = harness-adapters($env);
    return @adapters.grep(*.name eq $harness).List if $harness ne '';
    my @here = @adapters.grep({ .detect.available });
    (@here || @adapters).List;
}

#| Wire the controller into each harness, take it out, or look: a status for each.
my sub wire-or-look(Str $sub, @adapters, $controller, IO::Path $ws, %found, Bool $advisory --> List) {
    my @statuses = do given $sub {
        when 'install' {
            %found ?? @adapters.map({ install-enforcement($_, $controller, $ws, hook-self(), :$advisory) })
                   !! @adapters.map({ enforcement-status($_, $controller, $ws) })
        }
        when 'remove'  { @adapters.map({ remove-enforcement($_, $controller, $ws) }) }
        default        { @adapters.map({ enforcement-status($_, $controller, $ws) }) }
    };
    @statuses.List;
}

#| What a controller command found, a status for each harness, said as a
#| document, as records, or on the screen: one verdict per harness.  The
#| detail, control by control, is --verbose; what the levels mean is 321
#| help enforcement.
my class EnforcementSaid {
    has Env $.env;
    has Global $.g;
    has Str $.name;              # the controller's name
    has Str $.sub;               # install, status or remove
    has IO::Path $.ws;
    has %.found;                 # what the controller found governing here
    has @.statuses;
    has Bool $.verbose;
    has Bool $.json;
    has $!wide;                  # the harness column
    has $!w;

    submethod TWEAK {
        $!w = $!env.stdout;
        $!wide = @!statuses.map({ .<harness>.chars }).max // 10;
    }

    method answer(--> Int) {
        if $!json       { self.say-the-document }
        elsif $!g.brief { self.say-the-records }
        else            { self.say-the-screen }
        @!statuses.grep({ (.<action> // '') eq 'failed' }) ?? EXIT-FAILED !! 0;
    }

    method say-the-document {
        $!env.stdout.say(encode-json-pretty(%(
            schema     => 'enforcement-report.v1',
            workspace  => $!ws.absolute,
            controller => $!name,
            harnesses  => [ |@!statuses ],
            unwired    => [ |(%!found ?? unwired-harnesses($!env) !! ()) ],
        )));
    }

    method say-the-records {
        $!env.stdout.say(brief-line(.<harness>, (.<action> // $!sub), (.<headline> // '').lc, verdict($_)))
            for @!statuses;
        $!env.stdout.say(brief-line(.<harness>, 'unwired', '', .<why>))
            for (%!found ?? unwired-harnesses($!env) !! ());
    }

    method say-the-screen {
        # One verdict per harness.  The detail, control by control, is
        # --verbose; what the levels mean is 321 help enforcement.
        $!w.say(header("$!name $!sub", $!ws.absolute.Str));
        $!w.say('');
        self.say-a-harness($_) for @!statuses;
        # what is not wired is said, not left out
        $!w.say(sprintf('  %-2s%-*s  %s', '', $!wide, .<harness>, .<why>))
            for (%!found ?? unwired-harnesses($!env) !! ());
        $!w.say('');
        self.say-the-next-step;
    }

    #| A row is marked ? when calls could not reach the controller: the
    #| one thing on this screen a person acts on.
    method unreached(%s --> Bool) { ((%s<exercised> // %())<unansweredSince> // 0) > 0 }

    method say-a-harness(%s) {
        my $mark = self.unreached(%s) ?? '?' !! '';
        $!w.say(sprintf('  %-2s%-*s  %s%s', $mark, $!wide, %s<harness>, self!what-was-done(%s), verdict(%s)));
        self!say-what-was-adopted(%s) if (%s<action> // '') eq 'adopted';
        $!w.say(sprintf('  %-2s%-*s  ! %s', '', $!wide, '', %s<error>)) if (%s<error> // '') ne '';
        if $!verbose { $!w.say(''); $!w.say($_) for status-lines(%s) }
    }

    #| What was done to a harness's wiring, and where, ahead of its verdict;
    #| nothing where only its status was asked or the controller does not apply.
    method !what-was-done(%s --> Str) {
        return '' if $!sub eq 'status' || !%s<applies>;
        return %s<action> ~ '; ' if %s<action> eq 'unchanged' | 'removed' | 'failed';
        %s<action> ~ (%s<wiring> ne '' ?? " ({%s<wiring>})" !! '') ~ '; ';
    }

    method !say-what-was-adopted(%s) {
        my $controls = @(%s<adopted> // []).map({ control-label($_) }).join(', ');
        $!w.say(sprintf('  %-2s%-*s  adopted the wiring an earlier %s wrote (%s): its commands are replaced by 321\'s',
            '', $!wide, '', $!name, $controls));
    }

    method say-the-next-step {
        my @live = @!statuses.grep({ .<applies> });
        my @weak = @live.grep({ !.<available> || .<headline> ne 'GUARDED' });
        my @legacy = @live.grep({ @(.<legacy> // []).elems });
        return $!w.say(next-text('an IZ4 here would say what the software is for; iz4 init starts one', 'iz4 init'))
            if !@live;
        return $!w.say(next-text(
            "{$!name} cannot be driven here; make it so, then install again",
            "321 $!name install",
        )) if @live.grep({ !.<available> });
        return $!w.say(next-text("adopt the wiring an earlier {$!name} wrote, so 321 drives it", "321 $!name install"))
            if @legacy;
        return $!w.say(next-text(
            "some checks could not reach {$!name}; doctor says whether it can be driven here",
            '321 doctor',
        )) if @live.grep({ self.unreached($_) });
        return $!w.say(next-text('wire it as strongly as the harness allows', "321 $!name install"))
            if @weak && $!sub ne 'remove';
        return $!w.say(next-text('wire it again when wanted', "321 $!name install")) if $!sub eq 'remove';
        self.say-it-is-wired(@live);
    }

    method say-it-is-wired(@live) {
        # when it last checked work, from the hooks' own records; nothing
        # is claimed where there are none (timestamps sort as text)
        my @when = @live.map({ (.<exercised> // %())<lastAnswered> // '' }).grep(* ne '').sort;
        my $when = @when ?? @when.tail.Str !! '';
        $!w.say(all-well('wired', "{$!name.uc} is guarded in {@live.map(*<harness>).join(', ')}"
            ~ ($when ne '' ?? ", and it last checked work {ago-words($when)}" !! '') ~ '.'));
    }
}

#| install | status | remove for one controller, in one harness or every
#| harness detected here.
sub cmd-controller(Env $env, Global $g, Str $name, @args --> Int) is export {
    return usage-error($env, $name, @args ?? "there is no '$name {@args[0]}'" !! 'say what to do')
        if !@args || !is-in(@args[0], <install status remove>);
    my $sub = @args[0];
    my ($workspace, $harness, $json, $advisory, $verbose)
        = try parse-harness-options($env, $g, @args[1 .. *], "$name $sub");
    if $! { return usage-error($env, "$name $sub", $!.message) }
    my $controller = controller-named($name);
    without $controller { $env.stderr.say("321: no controller \"$name\""); return EXIT-USAGE }
    my @adapters = harnesses-to-act-on($env, $harness);
    if $harness ne '' && !@adapters {
        $env.stderr.say("321 $name: no harness \"$harness\" (321 harness detect lists them)");
        return EXIT-USAGE;
    }
    unless @adapters {
        $env.stderr.say("321 $name: this 321 knows no harness it can wire a controller into");
        return EXIT-FAILED;
    }
    my $ws = $workspace.IO;
    my %found = $controller.discover($workspace);
    my @statuses = wire-or-look($sub, @adapters, $controller, $ws, %found, $advisory);
    # what the hooks really did here, beside what is wired
    my $key = exercised-key(%found, $ws.absolute.Str);
    with-exercised($_, exercised-summary(home-of($env), $key, .<harness>)) for @statuses;
    EnforcementSaid.new(:$env, :$g, :$name, :$sub, :$ws, :%found, :@statuses, :$verbose, :$json).answer;
}
