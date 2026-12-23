# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Doctor;

#| `321 doctor`.

use Do321::JSON;
use Do321::Protocol;
use Do321::Run::Tool;
use Do321::Harness::Adapter;
use Do321::Harness::Procedure;
use Do321::CLI::Wire;
use Do321::Controller::Hooks;
use Do321::Controller;
use Do321::Screen::Look;
use Do321::CLI::Env;
use Do321::CLI::Command::Trust;
use Do321::Words;

#| `321 doctor --json`: the adapters, the tools and the trust file as a document.
my sub doctor-as-a-document(Env $env --> Int) {
    my $cfg = try trust-of($env);
    my %trust = $! ?? %( error => $!.message ) !! %(
        path     => $cfg.path,
        exists   => $cfg.path.IO.e,
        packages => $cfg.configured.elems,
        policy   => $cfg.policy,
    );
    my @bindings;
    with $env.adapters.get('procedure') -> $p { @bindings = $p.bindings if $p ~~ ProcedureAdapter }
    my %d = doctor-document($env.adapters, @bindings, %trust);
    # What each harness can do at each control, in the one vocabulary:
    # enforces (an answer can stop the thing), advises (text reaches the
    # model and nothing more) or none.
    for @(%d<adapters> // []) -> %rec {
        my $a = $env.adapters.get(%rec<name>);
        next unless $a.defined;
        next unless $a.controls.elems > 0;
        %rec<controls> = %( controls().map({ $_ => control-strength($a.controls, $_) }) );
        %rec<headlessControls> = %( controls().map({ $_ => control-strength($a.headless-controls, $_) }) );
    }
    # Whether iz4 can really be driven is asked of iz4, not inferred from
    # a file being on PATH.
    my %probe = IZ4.new.probe;
    %d<iz4> = %(
        binary   => %probe<binary>,
        drivable => %probe<drivable>,
        applied  => %probe<drivable>,
        reason   => %probe<reason>,
        tool     => %probe<tool>,
    );
    $env.stdout.say(encode-json-pretty(%d));
    $! ?? EXIT-FAILED !! 0;
}

#| An adapter as doctor shows it: whether it is here, and what it enforces.
my sub how-an-adapter-stands($a --> Hash) {
    my $det = $a.detect;
    my %enf = holds-here($a);
    my @yes = features().grep({ enforces(%enf, $_) });
    my @no  = features().grep({ !enforces(%enf, $_) });
    my %c = $a.controls;
    my @ce = controls().grep({ control-strength(%c, $_) eq STRENGTH-ENFORCES });
    my @ca = controls().grep({ control-strength(%c, $_) eq STRENGTH-ADVISES });
    my @cn = controls().grep({ control-strength(%c, $_) eq STRENGTH-NONE });
    my $what = phrase('doctor.enforces-this-many-features', enforced => @yes.elems, features => features().elems)
             ~ ($a.controls.elems > 0
                 ?? phrase('doctor.and-this-many-controls', enforced => @ce.elems, controls => controls().elems)
                 !! '')
             ~ ($a.note ne '' ?? "; {$a.note}" !! '')
             ~ (features().map({ $a.lacks($_) }).grep(* ne '').unique.map({ "; $_" }).join);
    %(
        name      => $a.name,
        available => $det.available,
        where     => where-an-adapter-is($det),
        what      => $what,
        yes       => @yes,
        no        => @no,
        ce        => @ce,
        ca        => @ca,
        cn        => @cn,
        harness   => ($a.controls.elems > 0),
    );
}

#| Where doctor says an adapter is: its version, built in, or why it is not here.
my sub where-an-adapter-is($det) {
    return phrase('doctor.the-adapter-is-not-here', why => $det.reason) unless $det.available;
    $det.version eq 'built-in' ?? phrase('doctor.the-adapter-is-built-in') !! $det.version;
}

#| A tool a procedure is bound to, as doctor shows it.
my sub how-a-tool-stands(Str $name, $t --> Hash) {
    my ($where, $what) = phrase('doctor.the-tool-is-bound'), '';
    if $t ~~ DP {
        $where = $t.bound ?? $t.bin !! phrase('doctor.the-tool-is-not-bound');
        $what = !$t.bound ?? phrase('doctor.set-dp-bin-to-the-engine')
            !! $t.exec ~~ EngineExecutor ?? phrase('doctor.execute-is-enabled-on',
                targets => $t.exec.allowed-targets.join(', '))
            !! phrase('doctor.execute-is-not-enabled');
    }
    %(
        name  => $name,
        where => $where,
        what  => $what,
        ops   => $t.ops.map({ "{.name} ({.capability})" }).List,
    );
}

my sub the-tools-bound-here(Env $env --> List) {
    my $p = $env.adapters.get('procedure');
    return () unless $p.defined;
    return () unless $p ~~ ProcedureAdapter;
    registry-names($p.tools).map({ how-a-tool-stands($_, $p.tools{$_}) }).eager.List;
}

#| iz4 as doctor shows it: whether it can really be driven is asked of
#| iz4, not inferred from a file being on PATH.
my sub how-iz4-stands(%probe --> Hash) {
    %(
        name  => 'iz4',
        where => (%probe<binary> ne '' ?? %probe<binary> !! phrase('doctor.iz4-is-not-on-path')),
        what  => what-iz4-does-here(%probe),
        ops   => (),
    );
}

#| What doctor says of iz4 here: applied where it can be driven, otherwise only reported.
my sub what-iz4-does-here(%probe --> Str) {
    if %probe<drivable> {
        my $tool = %probe<tool>.subst(/^ 'iz4/' /, '');
        return phrase('doctor.iz4-is-drivable', :$tool);
    }
    return phrase('doctor.iz4-cannot-be-driven', why => %probe<reason>) if %probe<binary> ne '';
    phrase('doctor.an-iz4-is-reported-not-applied');
}

#| What `321 doctor` found on this machine, looked at once: a row for
#| each adapter and each tool, then trust and policy in words.  What each
#| adapter enforces, feature by feature and control by control, is
#| --verbose.
my class DoctorSaid {
    has Env $.env;
    has Global $.g;
    has Bool $.verbose;
    has @!adapters;
    has @!tools;
    has %!probe;             # what iz4 said of itself
    has $!cfg;
    has $!trust-err;
    has $!wide;              # the name column, wide enough for adapters and tools
    has $!w;

    submethod TWEAK {
        $!w = $!env.stdout;
        @!adapters = $!env.adapters.all.map({ how-an-adapter-stands($_) });
        @!tools = the-tools-bound-here($!env);
        %!probe = IZ4.new.probe;
        @!tools.push(how-iz4-stands(%!probe));
        $!cfg = try trust-of($!env);
        $!trust-err = $! ?? $!.message !! '';
        $!wide = (@!adapters.map(*<name>.chars), @!tools.map(*<name>.chars)).flat.max // 10;
    }

    method answer(--> Int) {
        return self.say-the-records if $!g.brief;
        self.say-the-screen;
    }

    method say-the-records(--> Int) {
        $!w.say(brief-line('adapter', .<name>, (.<available> ?? 'available' !! 'unavailable'), .<where>, .<what>))
            for @!adapters;
        $!w.say(brief-line('tool', .<name>, .<where>, .<what>)) for @!tools;
        $!w.say($!trust-err ne ''
            ?? brief-line('trust', '', $!trust-err)
            !! brief-line('trust', $!cfg.path.Str, $!cfg.configured.elems));
        $!trust-err ne '' ?? EXIT-FAILED !! 0;
    }

    method say-the-screen(--> Int) {
        $!w.say(header('doctor'));
        $!w.say(subtitle(VERSION, $*KERNEL.hostname.Str));
        $!w.say('');
        self.say-the-adapters;
        self.say-the-tools;
        self.say-trust-and-what-next;
    }

    method say-the-adapters {
        my $here = @!adapters.grep(*<available>).elems;
        my $how-many = phrase('doctor.adapters-here-of-all', :$here, all => @!adapters.elems);
        $!w.say($_) for flat row-lines('adapters:', $how-many);
        # the version column is as wide as its longest entry, so a reason never runs into what follows
        my $where-wide = (@!adapters.map(*<where>.chars).max // 0) max 22;
        for @!adapters -> %a {
            $!w.say(sprintf('  %-*s  %-*s %s', $!wide, %a<name>, $where-wide, %a<where>, %a<what>));
            self.say-what-an-adapter-enforces(%a) if $!verbose;
        }
        $!w.say('');
    }

    method say-what-an-adapter-enforces(%a) {
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'enforces:', %a<yes>.join(', ') || 'nothing'));
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'not enforced:', %a<no>.join(', '))) if %a<no>;
        return unless %a<harness>;
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'controls:', %a<ce>.join(', ') || 'nothing'));
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'advises:', %a<ca>.join(', '))) if %a<ca>;
        $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'cannot:', %a<cn>.join(', '))) if %a<cn>;
    }

    method say-the-tools {
        $!w.say($_) for flat row-lines('tools:', phrase('doctor.tools-are-bound-by-explicit-path'));
        my $path-wide = @!tools.map(*<where>.chars).max // 10;
        for @!tools -> %t {
            $!w.say(sprintf('  %-*s  %-*s   %s', $!wide, %t<name>, $path-wide, %t<where>, %t<what>).trim-trailing);
            $!w.say(sprintf('  %-*s    %-13s %s', $!wide, '', 'operations:', %t<ops>.join(', ')))
                if $!verbose and %t<ops>;
        }
        $!w.say('');
    }

    method say-trust-and-what-next(--> Int) {
        if $!trust-err ne '' {
            $!w.say($_) for flat row-lines('trust:', $!trust-err);
            $!w.say('');
            $!w.say(next-text(phrase('doctor.mend-the-trust-file'), '321 doctor'));
            return EXIT-FAILED;
        }
        $!w.say($_) for flat row-lines('trust:', $!cfg.path.IO.e
            ?? phrase('doctor.the-trust-file-and-its-agents', path => $!cfg.path, n => $!cfg.configured.elems)
            !! phrase('doctor.no-trust-file-at', path => $!cfg.path));
        $!w.say($_) for flat row-lines('policy:', policy-text($!cfg.policy // {}));
        $!w.say('');
        $!w.say($!cfg.configured.elems
            ?? next-text(phrase('doctor.see-who-you-can-ask'), '321 agents')
            !! next-text(phrase('doctor.configure-an-agent'), '321 help trust'));
        my $then-verbose = next-text(phrase('doctor.what-each-adapter-enforces'), '321 doctor --verbose');
        $!w.say($then-verbose.subst(/^ 'next:'/, 'then:')) unless $!verbose;
        my @harness-here = @!adapters.grep({ .<harness> && .<available> });
        if @harness-here and %!probe<drivable> and $!cfg.configured.elems {
            my $harnesses = @harness-here.map(*<name>).join(', ');
            $!w.say('');
            $!w.say(phrase('doctor.all-here-to-run-and-to-ask', :$harnesses, n => $!cfg.configured.elems));
        }
        0;
    }
}

sub cmd-doctor(Env $env, Global $g, @args --> Int) is export {
    my $json = is-in('--json', @args);
    my $verbose = is-in('--verbose', @args);
    for @args.grep({ $_ ne '--json' | '--verbose' }) -> $a {
        return usage-error($env, 'doctor', phrase('doctor.doctor-does-not-take', word => $a));
    }
    return doctor-as-a-document($env) if $json;
    DoctorSaid.new(:$env, :$g, :$verbose).answer;
}
