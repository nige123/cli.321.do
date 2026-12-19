# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Harness::Enforcement;

#| What is actually protecting a piece of work: for one harness and one
#| controller, which controls the harness has, which the controller
#| wants, which are really wired, and what that adds up to.
#|
#| Four levels, as separate facts rather than a ladder, because one can
#| hold without another:
#|
#|     aware     the agent is given the controller's context
#|     checked   changes are checked against it
#|     guarded   consequential operations are intercepted before they run
#|     verified  the finished result was checked, with evidence
#|
#| A status can show the first three (what is wired).  'verified' is
#| earned by a run and recorded on its receipt.  The headline is the
#| strongest of aware < checked < guarded that holds; a context in a
#| prompt is never reported as interception.

use Do321::Protocol;
use Do321::Controller;
use Do321::Harness::Adapter;
use Do321::Controller::Exercised;

constant PROTECT-AWARE    is export = 'aware';
constant PROTECT-CHECKED  is export = 'checked';
constant PROTECT-GUARDED  is export = 'guarded';
constant PROTECT-VERIFIED is export = 'verified';

sub protections(--> List) is export { (PROTECT-AWARE, PROTECT-CHECKED, PROTECT-GUARDED, PROTECT-VERIFIED) }

my @GUARDS = CTRL-FILESYSTEM-GUARD, CTRL-SHELL-GUARD, CTRL-PRE-TOOL, CTRL-PRE-ACTION;

#| The headline for a set of levels: the strongest of aware, checked and
#| guarded, in capitals; NONE when none holds.
sub headline(@levels --> Str) is export {
    for PROTECT-GUARDED, PROTECT-CHECKED, PROTECT-AWARE -> $l { return $l.uc if is-in($l, @levels) }
    'NONE';
}

#| The levels a set of operating controls gives.  %operating is control =>
#| strength for the controls that are really wired (or that the runtime
#| operates itself); @answers is what the controller can answer.
sub levels-from(%operating, @answers --> List) is export {
    my $tells = control-strength(%operating, CTRL-AUTHORITATIVE-CONTEXT) ne STRENGTH-NONE;
    my $checks = control-strength(%operating, CTRL-POST-RUN) ne STRENGTH-NONE;
    my $guards = so @GUARDS.grep({ control-strength(%operating, $_) eq STRENGTH-ENFORCES });
    my @l;
    @l.push(PROTECT-AWARE)   if $tells  && is-in(POINT-CONTEXT, @answers);
    @l.push(PROTECT-CHECKED) if $checks && is-in(POINT-CHANGE, @answers);
    @l.push(PROTECT-GUARDED) if $guards && is-in(POINT-ACTION, @answers);
    @l.List;
}

#| What a controller's own old hook command does at a control, in words:
#| the truth about wiring 321 did not write and does not drive.
sub legacy-does(Str $control --> Str) is export {
    given $control {
        when CTRL-AUTHORITATIVE-CONTEXT { 'it delivers the context at session start' }
        when CTRL-FILESYSTEM-GUARD {
            'it refuses one edit made before the context was delivered, and checks no action'
        }
        when CTRL-POST-RUN {
            'it refuses one turn end that changed files without a report, and checks no change'
        }
        default                         { 'it is not driven by 321' }
    }
}

#| What a status's note says it holds.
my constant WHAT-A-STATUS-HOLDS = 'what is wired, and (exercised) what the hooks really did here; '
    ~ 'a run\'s receipt records the checks of one run and whether its result was verified';

#| The status of one controller in one harness for a workspace.
sub enforcement-status(Adapter $adapter, Controller $controller, IO::Path $workspace, Bool :$headless = False
                       --> Hash) is export {
    my %found = $controller.discover($workspace.Str);
    my %caps = $headless ?? $adapter.headless-controls !! $adapter.controls;
    my @wants = $controller.wants;
    my %wired = %found ?? $adapter.verify-controller($workspace, $controller.name, @wants) !! %();
    my $det = $adapter.detect;
    my (@rows, %operating, @warnings);
    for controls() -> $c {
        my %row = control-row($c, %caps, @wants, %wired);
        %operating{$c} = %row<harness> if is-operating(%row);
        @rows.push(%row);
        @warnings.append(control-warnings(%row, $adapter.name));
    }
    my @levels = (%found && %found<available>) ?? levels-from(%operating, $controller.answers) !! ();
    say-how-approval-is-asked(@rows, %operating);
    @warnings.unshift("{$controller.name} cannot be driven here: {%found<reason>}") if %found && !%found<available>;
    @warnings.unshift("{$adapter.name} was not detected here ({$det.reason}); the wiring is written for when it is.")
        if %found && !$det.available;
    %(
        schema     => 'enforcement.v1',
        harness    => $adapter.name,
        detected   => $det.available,
        controller => $controller.name,
        applies    => so %found,
        subject    => (%found<subject> // ''),
        digest     => (%found<digest> // ''),
        available  => so (%found<available> // False),
        wiring     => $adapter.wiring-path,
        managedBy  => managed-by(@rows, $controller.name),
        legacy     => [ |@rows.grep({ $_<state> eq 'legacy' }).map(*<control>) ],
        legacyMode => legacy-mode(@rows),
        controls   => @rows,
        levels     => [ |@levels ],
        headline   => headline(@levels),
        warnings   => @warnings,
        note       => WHAT-A-STATUS-HOLDS,
    );
}

#| One control: how strongly the harness holds it, whether the controller
#| wants it, and how it is wired here.
my sub control-row($c, %caps, @wants, %wired --> Hash) {
    my $strength = control-strength(%caps, $c);
    my $wanted = is-in($c, @wants);
    my $state = !$wanted ?? 'not used'
        !! $strength eq STRENGTH-NONE ?? 'unavailable'
        !! (%wired{$c} // 'missing');
    %(
        control => $c,
        label   => control-label($c),
        harness => $strength,
        wanted  => $wanted,
        state   => $state,
    );
}

#| A wanted control operates when it is installed.  The old direct wiring
#| delivers the context and looks for a report; it does not put actions or
#| the change to the controller, so it counts for context and nothing more.
my sub is-operating(%row) {
    return False unless %row<wanted> && %row<harness> ne STRENGTH-NONE;
    %row<state> eq 'installed' || (%row<state> eq 'legacy' && %row<control> eq CTRL-AUTHORITATIVE-CONTEXT);
}

#| What a person should know about one control in this harness.
my sub control-warnings(%row, Str $harness --> List) {
    my $c = %row<control>;
    my $label = %row<label>;
    my $strength = %row<harness>;
    my $wanted = %row<wanted>;
    my @w;
    @w.push("$label is not available in $harness: this harness cannot intercept it.")
        if $strength eq STRENGTH-NONE && ($wanted || is-in($c, [CTRL-NETWORK-GUARD, CTRL-PRE-COMMIT]));
    @w.push("$label is wired the old way (the controller's own hook command): {legacy-does($c)}. "
        ~ "It is still active and is left exactly as it is; install to route it through 321.")
        if %row<state> eq 'legacy';
    # Telling is all a context ever is, in any harness, so that one needs
    # no warning; a guard or an end check that can only advise does.
    @w.push("$label only advises in $harness: text reaches the model, nothing is refused.")
        if $wanted && $strength eq STRENGTH-ADVISES && $c ne CTRL-AUTHORITATIVE-CONTEXT;
    @w.List;
}

#| Asking a person is not wired separately: a guard that meets
#| needs_human asks through the harness, where the harness can.
my sub say-how-approval-is-asked(@rows, %operating) {
    my $guarding = so @GUARDS.grep({ (%operating{$_} // '') eq STRENGTH-ENFORCES });
    for @rows -> %row {
        next unless %row<control> eq CTRL-HUMAN-APPROVAL && %row<harness> ne STRENGTH-NONE;
        %row<state> = $guarding ?? 'through the guards' !! 'no guard installed to ask through';
    }
}

#| Who keeps the wiring here: 321, or the controller's own older wiring.
my sub managed-by(@rows, Str $controller --> Str) {
    @rows.grep({ $_<state> eq 'installed' }) ?? '321'
        !! @rows.grep({ $_<state> eq 'legacy' }) ?? "legacy $controller wiring" !! '';
}

#| How strong the old wiring is, said separately from the levels: it
#| refuses things of its own (strict) or only tells (advisory), and
#| either way it puts no action and no change to the controller.
my sub legacy-mode(@rows --> Str) {
    @rows.grep({ $_<state> eq 'legacy' && $_<control> ne CTRL-AUTHORITATIVE-CONTEXT }) ?? 'strict'
        !! @rows.grep({ $_<state> eq 'legacy' }) ?? 'advisory' !! '';
}

#| Add what the hooks really did (Do321::Controller::Exercised) to a status.  Calls
#| that could not reach the controller since it last answered are the one
#| thing a person can act on, so they become a warning.
sub with-exercised(%s, %x --> Hash) is export {
    return %s unless %x;
    %s<exercised> = %x;
    my $u = %x<unansweredSince> // 0;
    %s<warnings>.push("$u hook call{$u == 1 ?? '' !! 's'} since {%s<controller>} last answered could not reach it, "
        ~ "and the harness stopped those actions; 321 doctor says whether {%s<controller>} can be driven here.")
        if $u > 0;
    %s;
}

#| Wire a controller into a harness for a workspace and report what is
#| really there afterwards.  Returns the status with an 'action' of
#| installed, updated, unchanged or failed (with 'error').
#| :advisory wires only the context: the agent is told, and nothing is
#| refused.  A project can start there and install fully later.
sub install-enforcement(Adapter $adapter, Controller $controller, IO::Path $workspace, Str $self,
                        Bool :$advisory = False --> Hash) is export {
    my %caps = $adapter.controls;
    # Every hook 321 writes calls 321, which has to be able to ask the
    # controller.  Where it cannot (the controller is missing, or too old
    # to be driven), wiring it in would replace whatever works today with
    # hooks that can only fail.  So nothing is written and nothing already
    # there is touched: an older direct wiring keeps doing what it does.
    my %found = $controller.discover($workspace.Str);
    return nothing-wired-where-it-cannot-be-driven($adapter, $controller, $workspace, %found, $advisory)
        if %found && !%found<available>;
    # What is already wired here is never taken away by an install: an
    # advisory install over fuller wiring, or over a controller's own old
    # hook commands, keeps every moment that was covered.  Removing is
    # `remove`'s job.  Old commands are adopted: each is replaced by
    # 321's command for the same moment, once.
    my %was = $adapter.verify-controller($workspace, $controller.name, $controller.wants);
    my @legacy = $controller.wants.grep({ (%was{$_} // '') eq 'legacy' });
    my @intended = $advisory
        ?? $controller.wants.grep({
               $_ eq CTRL-AUTHORITATIVE-CONTEXT || is-in((%was{$_} // ''), ['installed', 'legacy'])
           })
        !! $controller.wants;
    my @can = @intended.grep({ control-strength(%caps, $_) ne STRENGTH-NONE });
    my $action = try $adapter.install-controller($workspace, $self, $controller.name, @can);
    my $error = $! ?? $!.message.trim !! '';
    my %s = enforcement-status($adapter, $controller, $workspace);
    what-came-of-the-install(%s, $action, $error, @legacy, @can, $advisory);
}

#| The controller cannot be driven here: the status as it is, saying
#| that nothing was wired, nothing changed, and what to do.
sub nothing-wired-where-it-cannot-be-driven(Adapter $adapter, Controller $controller, IO::Path $workspace, %found,
                                            Bool $advisory --> Hash) {
    my %s = enforcement-status($adapter, $controller, $workspace);
    %s<action> = 'failed';
    %s<mode>   = $advisory ?? 'advisory' !! 'full';
    my $untouched = " The hooks an earlier {$controller.name} wrote are untouched and still active.";
    %s<error>  = "{$controller.name} cannot be driven here ({%found<reason>}), "
        ~ "so nothing was wired and nothing was changed."
        ~ (@(%s<legacy> // []) ?? $untouched !! '')
        ~ " Make {$controller.name} drivable, then install again.";
    %s;
}

#| What the install came to, on the status read back after it: installed,
#| updated, unchanged, adopted, or failed with the reason.
sub what-came-of-the-install(%s, $action is copy, Str $error, @legacy, @can, Bool $advisory --> Hash) {
    $action = 'adopted' if $error eq '' && @legacy && is-in(($action // ''), ['installed', 'updated']);
    %s<action> = $error ne '' ?? 'failed' !! $action;
    %s<error> = $error if $error ne '';
    %s<adopted> = [ |@legacy ] if %s<action> eq 'adopted';
    # Verified, not assumed: every control that should be there is.
    my @missing = %s<controls>.grep({ is-in($_<control>, @can) && $_<state> ne 'installed' }).map(*<label>);
    %s<mode> = $advisory ?? 'advisory' !! 'full';
    if $error eq '' && @missing {
        %s<action> = 'failed';
        %s<error> = "after installing, these are still not wired: {@missing.join(', ')}";
    }
    %s;
}

sub remove-enforcement(Adapter $adapter, Controller $controller, IO::Path $workspace --> Hash) is export {
    my $action = try $adapter.remove-controller($workspace, $controller.name);
    my $error = $! ?? $!.message.trim !! '';
    my %s = enforcement-status($adapter, $controller, $workspace);
    %s<action> = $error ne '' ?? 'failed' !! $action;
    %s<error> = $error if $error ne '';
    %s;
}

#| The status as lines for a terminal.
sub status-lines(%s --> List) is export {
    my @l;
    unless %s<applies> {
        @l.push("Project: no {%s<controller>.uc} here");
        @l.push("Harness: {%s<harness>}" ~ (%s<detected> ?? '' !! ' (not detected)'));
        @l.push('Nothing to enforce.');
        return @l.List;
    }
    my $driven = %s<available> ?? 'enabled' !! 'present, not driven';
    @l.push("Project: {%s<controller>.uc} " ~ $driven ~ " ({%s<subject>})");
    @l.push("Harness: {%s<harness>}" ~ (%s<detected> ?? '' !! ' (not detected)'));
    @l.push('');
    for @(%s<controls> // []) -> %c {
        next unless %c<wanted> || is-in(%c<control>, [CTRL-NETWORK-GUARD, CTRL-PRE-COMMIT, CTRL-HUMAN-APPROVAL]);
        @l.push(sprintf('%-24s %s', %c<label>, what-a-control-is-here(%c)));
    }
    @l.push('');
    @l.push("Effective enforcement: {%s<headline>}" ~ (%s<levels> ?? " ({@(%s<levels> // []).join(', ')})" !! ''));
    @l.push("Checks run: {exercised-row(%s<exercised>)}") if %s<exercised>;
    if @(%s<legacy> // []) {
        @l.push("Managed by: legacy {%s<controller>.uc} wiring "
            ~ "(its own hook commands in {%s<wiring>}; still active, left as it is)");
        my $what-it-does = @(%s<legacy> // []).map({ legacy-does($_) }).join('; ');
        @l.push("Legacy wiring: {%s<legacyMode> // 'advisory'} (" ~ $what-it-does ~ ')');
        @l.push("Migration: 321 {%s<controller>} install adopts it: each old command is replaced by 321's, once");
    }
    elsif (%s<managedBy> // '') eq '321' { @l.push('Managed by: 321') }
    if %s<warnings> { @l.push(''); @l.push('Warning:'); @l.push("  $_") for @(%s<warnings> // []) }
    @l.List;
}

#| One control's line in the status, in words: whether it holds here,
#| and how.
my sub what-a-control-is-here(%c --> Str) {
    if %c<control> eq CTRL-HUMAN-APPROVAL && %c<harness> ne STRENGTH-NONE {
        return %c<state> eq 'through the guards' ?? 'yes (a guard asks the person at the session)' !! 'not installed';
    }
    return (%c<harness> eq STRENGTH-NONE ?? 'no' !! 'available, not used') unless %c<wanted>;
    return 'no' if %c<state> eq 'unavailable';
    return 'old wiring, still active' if %c<state> eq 'legacy';
    return 'not installed' unless %c<state> eq 'installed';
    return 'yes (told to the agent; nothing is refused)' if %c<control> eq CTRL-AUTHORITATIVE-CONTEXT;
    %c<harness> eq STRENGTH-ADVISES ?? 'yes (advises only)' !! 'yes';
}

#| One row for a person: the harness, its level, and what that level is
#| made of, in a dozen words.  The detail is status-lines; this is the
#| verdict.  It claims nothing a control does not do: a context is
#| delivered, never enforced; old wiring holds one edit and checks no
#| action.
sub verdict(%s --> Str) is export {
    return 'no IZ4 here: nothing to enforce' unless %s<applies>;
    my %st = %s<controls>.map({ .<control> => .<state> });
    my %hs = %s<controls>.map({ .<control> => .<harness> });
    my @c;
    @c.push: (%st{CTRL-AUTHORITATIVE-CONTEXT} // '') eq 'installed' | 'legacy' ?? 'context delivered' !! 'no context';
    my $fs = (%st{CTRL-FILESYSTEM-GUARD} // '') eq 'installed' && %hs{CTRL-FILESYSTEM-GUARD} eq STRENGTH-ENFORCES;
    my $sh = (%st{CTRL-SHELL-GUARD} // '') eq 'installed' && %hs{CTRL-SHELL-GUARD} eq STRENGTH-ENFORCES;
    @c.push: $fs && $sh ?? 'edits and shell held'
          !! $fs ?? 'edits held, shell not'
          !! $sh ?? 'shell held, edits not'
          !! (%st{CTRL-FILESYSTEM-GUARD} // '') eq 'legacy' ?? 'one edit held, no action checked'
          !! 'no action checked';
    @c.push: do given %st{CTRL-POST-RUN} // '' {
        when 'installed' { 'the turn end checked' }
        when 'legacy'    { 'a report demanded at turn end' }
        default          { 'the turn end unchecked' }
    };
    my $lead = !%s<available> ?? "none, IZ4 not driven"
        !! %s<headline>.lc ~ (@(%s<legacy> // []) ?? ' by old wiring' !! '');
    my $n = @(%s<warnings> // []).elems;
    my $tail = (%s<detected> ?? '' !! '; harness not detected here')
             ~ ($n ?? " ($n warning{$n == 1 ?? '' !! 's'}: --verbose)" !! '');
    # then what happened: when the controller last answered here, or the
    # calls that could not reach it
    "$lead: {@c.join(', ')}{exercised-words(%s<exercised> // %(), :controller(%s<controller>))}$tail";
}
