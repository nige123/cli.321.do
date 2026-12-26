# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::CompletionChecks;

#| The checks a package binds to its work, which 321 runs itself once the
#| agent has stopped.  Each is 321's own observation, recorded on the
#| receipt as by runtime.
#|
#| Pinned files are compared first: a file the work was not to change
#| that changed, or went, is tampered and its command is not run, since
#| it would no longer be the check the issuer bound.  A command runs only
#| where the run itself was granted shell.run, so a check does nothing
#| the run could not, and only inside a confinement 321 builds for it:
#| no network, the person's home hidden, the workspace the only place it
#| can write.  Where that cannot be had it is not run, and the receipt
#| says so: an unrun check is never a pass.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Skill::Bundle;
use Do321::Run::Tool;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::Grants;
use Do321::Run::Session::Telling;
use Do321::Words;

#| The argument vector that confines a completion check: bwrap with no
#| network, the machine read-only, the person's home and 321's own home
#| hidden, a private /tmp, and the workspace the one place it can write.
#| Empty where bwrap is not on this machine.
sub check-confinement(Str $ws --> List) is export {
    my $bwrap = on-path('bwrap') // return ();
    my $abs = $ws.IO.absolute;
    my @hide = ($*HOME.Str, (%*ENV<DO_321_HOME> // '')).grep({ $_ ne '' && .IO.d }).unique;
    ($bwrap.Str, '--die-with-parent', '--unshare-net', '--unshare-pid',
     '--ro-bind', '/', '/', '--dev', '/dev', '--proc', '/proc',
     '--tmpfs', '/tmp', |@hide.map({ ('--tmpfs', $_) }).flat,
     '--bind', $abs, $abs, '--chdir', $abs,
     '--clearenv', '--setenv', 'PATH', '/usr/local/bin:/usr/bin:/bin',
     '--setenv', 'HOME', '/tmp', '--setenv', 'LANG', 'C.UTF-8', '--');
}

#| The pinned files that are not as pinned, each said: gone, or changed.
my sub not-as-pinned(@bad --> Str) {
    my @each = @bad.map({
        .<found> eq '' ?? phrase('runner.a-pinned-file-differs.gone', path => .<path>)
                       !! phrase('runner.a-pinned-file-differs.not-gone', path => .<path>)
    });
    phrase('runner.pinned-files-are-not-as-pinned', how => @each.join(', '));
}

#| Each file a check pins, with the digest it was pinned at and the
#| one found now: '' where it is gone.
my sub pinned-files-as-found(%check, Str $ws --> List) {
    my @files;
    for (%check<files> // {}).sort(*.key) -> $pin {
        my $full = try inside-workspace($ws, $pin.key.Str);
        my $found = $full.defined && $full.f ?? blob-digest($full.slurp(:bin)) !! '';
        @files.push(doc('CheckedFile', path => $pin.key.Str, expected => $pin.value.Str, found => $found));
    }
    @files.List;
}

class CompletionChecks is export {
    has @.bound;                # the checks the package bound to its work
    has Str $.workspace = '';   # where they run
    has Int $.conditions = 0;   # how many done conditions the package has
    has Grants $.grants;
    has Telling $.telling;
    has @!latest;               # what each last came to, while the work has not changed since

    #| A check the issuer bound to the work is part of what it asked: one
    #| 321 cannot run here is a refusal before anything starts, never a
    #| run that ends on the agent's word with the check quietly skipped.
    method refusal(--> Refusal) {
        my @checks = @!bound.grep(Associative);
        my @why;
        @why.push(phrase('runner.checks-need-a-workspace')) if @checks and $!workspace eq '';
        @why.append(self!why-it-cannot-run($_)) for @checks;
        return Refusal.because(phrase('runner.the-package-binds-checks-that-cannot-run'), @why.unique.List) if @why;
        Refusal;
    }

    #| Everything that keeps one check from being run here.
    method !why-it-cannot-run(%check --> List) {
        my $name = (%check<name> // '').Str;
        my $condition = (%check<condition> // 0).Int;
        my @argv = @(%check<argv> // []);
        my @why;
        @why.push(phrase('runner.a-check-decides-no-such-condition', :$name, :$condition, conditions => $!conditions))
            if $condition > $!conditions;
        @why.push(phrase('runner.a-check-pins-what-is-outside', :$name, path => .key))
            for (%check<files> // {}).grep({ !safe-rel-path(.key.Str) });
        @why.push(phrase('runner.a-check-names-nothing', :$name)) if not @argv and not (%check<files> // {});
        return @why.List unless @argv;
        @why.push(phrase('runner.a-check-needs-shell-run', :$name)) unless $!grants.holds(CAP-SHELL-RUN);
        @why.push(phrase('runner.a-check-needs-bwrap', :$name)) unless on-path('bwrap');
        @why.List;
    }

    #| Run each check, in the package's order: what each came to.
    method run(--> List) {
        @!bound.map({ self!run-one($_) }).eager.List;
    }

    #| One bound check, run now, by the name the package gave it.
    method run-named(Str $name --> Hash) {
        my $check = @!bound.first({ (.<name> // '') eq $name });
        return doc('CheckResult', :$name, by => 'runtime', result => CHECK-NOT-RUN,
            reason => phrase('runner.the-package-binds-no-such-check', :$name)) without $check;
        self!run-one($check);
    }

    #| Every bound check but the one named, run now, in the package's order.
    method run-all-but(Str $name --> List) {
        @!bound.grep({ (.<name> // '') ne $name }).map({ self!run-one($_) }).eager.List;
    }

    #| What each check comes to: run now, or as it was last run where the
    #| work has not changed since.
    method results(--> List) {
        @!latest = self.run unless @!latest;
        @!latest.List;
    }

    #| The work may have changed: what the checks came to no longer stands.
    method forget() { @!latest = () }

    #| The checks that decide whether the work is done and fail as it now
    #| stands.  One that only observes, one that could not run and one
    #| whose pinned files were changed send nothing back: those are for a
    #| person.
    method that-fail-now(--> List) {
        self.forget;
        self.results.grep({ .<result> eq CHECK-FAILED and not .<observe> }).List;
    }

    #| One check, come to its one result: not run, tampered, passed or failed.
    method !run-one(%check --> Hash) {
        my %result = name => (%check<name> // '').Str, by => 'runtime';
        %result<condition> = %check<condition>.Int if (%check<condition> // 0) > 0;
        %result<observe> = True if %check<observe>;
        my sub done(Str $result, Str $reason, *%more) { doc('CheckResult', |%result, :$result, :$reason, |%more) }
        return done(CHECK-NOT-RUN, phrase('runner.no-workspace-to-check')) if $!workspace eq '';
        my @files = pinned-files-as-found(%check, $!workspace);
        my @bad = @files.grep({ .<found> ne .<expected> });
        return done(CHECK-TAMPERED, not-as-pinned(@bad), :@files) if @bad;
        # from here on, the pinned files go with every result of a check that pins any
        my %files = @files ?? (:@files) !! ();
        my @argv = @(%check<argv> // []).map(*.Str);
        return done(CHECK-PASSED, phrase('runner.every-pinned-file-is-as-pinned'), |%files) if not @argv and @files;
        return done(CHECK-NOT-RUN, phrase('runner.the-check-names-nothing')) unless @argv;
        return done(CHECK-NOT-RUN, phrase('runner.the-run-was-not-granted-a-shell'), |%files)
            unless $!grants.holds(CAP-SHELL-RUN);
        my @jail = check-confinement($!workspace);
        return done(CHECK-NOT-RUN, phrase('runner.no-confinement-for-a-check'), |%files) unless @jail;
        my $allowed = (%check<timeout> // '5m').Str;
        $!telling.progress(phrase('runner.checking-this-now', name => %result<name>));
        my ($started, $code, $sout, $serr, $timed-out) = run-bounded(@jail[0], [ |@jail[1 .. *], |@argv ],
            timeout => (try parse-duration($allowed)) || 300, :max-out(64 * 1024));
        my $tail = ($sout ~ ($serr ne '' ?? "\n$serr" !! '')).trim;
        $tail = $tail.substr(*-2000) if $tail.chars > 2000;
        my $not-started = phrase('runner.the-check-could-not-be-started', why => $serr.lines.head // '');
        return done(CHECK-NOT-RUN, $not-started, |%files) unless $started;
        return done(CHECK-FAILED, phrase('runner.the-check-ran-past-its-time', timeout => %check<timeout> // '5m'),
            output => $tail, |%files) if $timed-out;
        done($code == 0 ?? CHECK-PASSED !! CHECK-FAILED, phrase('runner.the-command-exited', :$code),
            exitCode => $code, output => $tail, |%files);
    }
}
