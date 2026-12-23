# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Operations::Dossier;

use Data::Native;
use Do321::JSON;
use Do321::Learn;
use Do321::Operations;
use Do321::Operations::WorkLinks;
use Do321::Trust::Issuers;
use Do321::Operations::NeedToKnow;
use Do321::Operations::NeedToKnow::Words;
use Do321::Operations::Dossier::Words;
use Do321::Run::Dir;
use Do321::Clock;
use Do321::Screen::Look;
use Do321::Settings;
use Do321::Words;

#| The dossier compiler: a step's dossier, said in as few words as do the
#| job, bound late, when the action is about to run.
#|
#| It does not write a prompt of its own.  The runtime already composes
#| what a run is told (render-prompt in Do321::Run::Prompt: who the agent is, its
#| skills, its IZ4 and the project's, the work, the done conditions, its
#| authority, what is already known).  The compiler adds the dossier to
#| that, as lines of what is already known, and one closing instruction:
#| end the summary with a report block.  Mandatory things stay where they
#| already are, whole: the IZ4, the done conditions and the authority
#| are never in the compiler's hands to shorten or leave out.
#|
#| The dossier is kept: its text and its manifest go to the place's
#| objects by digest, the package carries the lines (so the receipt's
#| package digest binds them), and the report the run leaves names both.

constant SCHEMA-MANIFEST is export = 'dossier-manifest.v1';
constant TEMPLATE        is export = 'dossier-lines/1';

#| Compile the dossier for an action on a step.  Returns lines, the
#| closing instruction and a manifest, or an error.
sub compile-dossier(Str $place, Str $step-address, :@named = (), Int :$budget = DOSSIER-BUDGET --> Hash) is export {
    my $t0 = now;
    my %h = need-to-know($place, $step-address, :@named, :$budget);
    return %( error => %h<error> ) if %h<error>;
    my @lines = dossier-lines(%h);
    my $instruction = end-with-a-report-block(%h<core><step>);
    my $text = (@lines.map({ "- $_" }), '', $instruction).flat.join("\n") ~ "\n";
    my %m = |manifest-of($place, %h, :$budget, :$instruction, :$text), compileMs => ((now - $t0) * 1000).round;
    %( :@lines, :$instruction, :$text, manifest => %m );
}

#| What the action is told, a line a thing: where the work sits, what
#| earlier work left, what else is in flight, what is open or next, and
#| what was left out.
my sub dossier-lines(%h --> Array) {
    my %c = %h<core>;
    my @lines;
    @lines.push: where-this-work-sits(%c);
    for @(%h<done>) -> %d {
        @lines.push: done-line(%d);
    }
    for @(%h<now><inFlight>) -> %f {
        @lines.push: also-in-flight-here(%f);
    }
    # a question earlier work left open may be this action's to settle: it is said so, never as someone else's
    for @(%h<next>).grep(*<open>) -> %n {
        @lines.push: left-open-by-earlier-work(%n);
    }
    for @(%h<next>).grep(!*<open>) -> %n {
        @lines.push: what-comes-after-for-awareness(%n);
    }
    @lines.append: left-out-lines(@(%h<omitted> // []));
    @lines;
}

#| One thing earlier work left.  A digest told whole runs over several
#| lines, each under its own.
my sub done-line(%d --> Str) {
    what-earlier-work-left(%d, WHY-SHORT{%d<why>} // %d<why>);
}

#| What was left out, and why: superseded is not the same as short of room.
my sub left-out-lines(@omitted --> List) {
    my @super = @omitted.grep({ (.<why> // '').starts-with(phrase('operations.need-to-know.superseded-by')) });
    my @rest = @omitted.grep({ !(.<why> // '').starts-with(phrase('operations.need-to-know.superseded-by')) });
    my @lines;
    @lines.push(superseded-line(@super)) if @super;
    @lines.push(short-of-room-line(@rest)) if @rest;
    @lines.List;
}

#| The reports left out because something newer superseded them, each
#| with what did.
my sub superseded-line(@super --> Str) {
    my @shown = @super.head(MAX-OMITTED-SHOWN).map({
        "{short-address(.<address>)} ({.<why>.subst(/'local/operation/'/, '', :g)})"
    });
    phrase((@super > MAX-OMITTED-SHOWN)
        ?? 'operations.dossier.left-out-as-superseded.and-more'
        !! 'operations.dossier.left-out-as-superseded.not-and-more', shown => @shown.join('; '));
}

#| The reports left out to keep the dossier short, and how to read one.
my sub short-of-room-line(@rest --> Str) {
    my @shown = @rest.head(MAX-OMITTED-SHOWN).map({ short-address(.<address>) });
    phrase((@rest > MAX-OMITTED-SHOWN)
        ?? 'operations.dossier.left-out-to-keep-this-short.and-more'
        !! 'operations.dossier.left-out-to-keep-this-short.not-and-more', n => @rest.elems, shown => @shown.join(', '));
}

#| The record of what was told and what was not, and under which IZ4.
my sub manifest-of(Str $place, %h, Int :$budget, Str :$instruction, Str :$text --> Hash) {
    my %c = %h<core>;
    my $iz4 = $place.IO.add('IZ4');
    %(
        schema        => SCHEMA-MANIFEST,
        template      => TEMPLATE,
        compiled      => now-to-the-second(),
        step          => %c<step>,
        operation     => %c<operation>,
        objective     => %c<objective>,
        iz4           => %(
            present => $iz4.e,
            |($iz4.e ?? (sha256 => 'sha256:' ~ sha256-hex($iz4.slurp(:bin))) !! ()),
            told    => %c<iz4><told>,
        ),
        selected      => %h<done>.map({ selected-entry($_) }).Array,
        omitted       => %h<omitted>.Array,
        next          => %h<next>.elems,
        inFlight      => %h<now><inFlight>.elems,
        considered    => %h<considered>,
        problems      => %h<problems>.Array,
        budget        => $budget,
        tokens        => %h<tokens> + tokens-of($instruction),
        tokenBasis    => TOKEN-BASIS,
        dossierDigest => 'sha256:' ~ sha256-hex($text.encode),
        needToKnowMs  => %h<ms>,
    );
}

#| One thing the dossier told, as the manifest records it.
my sub selected-entry($d --> Hash) {
    %(
        address   => $d<address>,
        id        => $d<id>,
        why       => $d<why>,
        level     => $d<level>,
        tokens    => $d<tokens>,
        mandatory => $d<mandatory>,
    )
}

#| Keep a compiled dossier and mark its action in flight, for the package
#| that carries it.  The dossier's text and manifest go to the place's
#| objects; what is pending names both.
#| Where a step's place is, by package id, kept in the home: a run whose
#| agent touches no files has no workspace, yet acts on a step all the
#| same.  It holds a path and nothing the place keeps.
my sub pointer(IO::Path $home, Str $package-id --> IO::Path) { $home.add('steps').add($package-id) }

sub stage-dossier(Str $place, Str $package-id, %compiled, IO::Path :$home --> Hash) is export {
    my %m = %( |%compiled<manifest>, packageId => $package-id );
    my $dossier = put-object($place, %compiled<text>.encode);
    my $manifest = put-object($place, encode-json-pretty(%m).encode);
    my %p =
        packageId => $package-id,
        step      => %m<step>,
        compiled  => %m<compiled>,
        :$dossier,
        :$manifest;
    add-pending($place, %p);
    with $home { .add('steps').mkdir; pointer($_, $package-id).spurt($place) }
    %p;
}

#| An issued package, joined to this place's operations by a link of one of
#| its references: a new step for it on the linked operation, after the
#| operation's latest, and the dossier compiled for that step, to be told
#| beside the package.  The package is not touched.  Nothing, and the
#| reason, when no link joins it; an error when one should and cannot.
sub join-linked(%wp, Str $workspace, IO::Path :$home, :%issuer, Str :$unsigned = '' --> Hash) is export {
    my $place = place-of($workspace);
    return %() if $place eq '';
    my @refs = @((%wp<correlation> // {})<refs> // []);
    # a package an issuer signed joins that issuer's links; an unsigned one, only links bound to no issuer
    my %j = joined-operation($place, @refs, :issuer(%issuer ?? %issuer<name>.Str !! ''));
    return %( why => %j<error> ) if %j<error>;
    # one a trusted issuer signed, with no link yet, gets an operation of its own where that issuer may bring work
    if not %j<operation> and %issuer and may-join(%issuer, $place) {
        my %a = auto-link($place, @refs, %issuer);
        return %( why => %a<why> ) if %a<why>;
        %j = joined-operation($place, @refs, :issuer(%issuer<name>.Str)) if %a<operation>;
    }
    return %( |($unsigned ne '' ?? (why => $unsigned) !! ()) ) unless %j<operation>;
    my @s = steps($place, %j<operation>);
    my $objective = (%wp<objective> // '').Str.lines.head // '';
    $objective = $objective.substr(0, 199) ~ '…' if $objective.chars > 200;
    my %s = (try new-step($place, %j<operation>, $objective || phrase('operations.dossier.work-issued-elsewhere'),
                          |(@s ?? (after => [@s[*-1]<n>.Int]) !! ()))) // %();
    unless %s {
        return %( why => phrase('operations.dossier.no-step-could-be-made-on',
            operation => %j<operation>, why => $!.message) );
    }
    my %c = compile-dossier($place, %s<address>);
    if %c<error> {
        return %(why => phrase('operations.dossier.its-dossier-could-not-be-compiled',
            step => %s<address>, why => %c<error>),
            step => %s<address>);
    }
    stage-dossier($place, %wp<packageId>.Str, %c, :$home);
    %(
        step          => %s<address>,
        operation     => %j<operation>,
        refs          => %j<refs>,
        lines         => %c<lines>,
        instruction   => %c<instruction>,
        dossierDigest => %c<manifest><dossierDigest>,
        tokens        => %c<manifest><tokens>,
    );
}

#| An action compiled for a step that will not run after all (its start
#| failed): it is no longer in flight, and nothing on the step says it ran.
sub unstage-dossier(%wp, IO::Path :$home) is export {
    my $id = ~(%wp<packageId> // '');
    return unless $id ~~ /^ <[0..9A..Z]> ** 26 $/;
    my $place = place-of(~(%wp<workspace><path> // ''));
    $place = follow-the-pointer($_, $id, $place) with $home;
    take-pending($place, $id) if $place ne '';
}

#| The place a step's pointer in the home names, where the package did not
#| say where its work was.  The pointer is used up either way.
my sub follow-the-pointer(IO::Path $home, Str $id, Str $place --> Str) {
    my $ptr = pointer($home, $id);
    return $place unless $ptr.e;
    my $found = $place eq '' ?? $ptr.slurp.trim !! $place;
    $ptr.unlink;
    $found;
}

#| Where a run ended that was compiled for a step, leave its report there.
#| Anything else is left alone.  Returns the report's address, or '' when
#| the run was for no step here; never throws into the run's own end.
sub leave-step-report(%receipt, %wp, IO::Path :$home --> Str) is export(:DEFAULT, :hook) {
    my $id = ~(%wp<packageId> // %receipt<packageId> // '');
    return '' unless $id ~~ /^ <[0..9A..Z]> ** 26 $/;
    my $place = place-of(~(%wp<workspace><path> // ''));
    $place = follow-the-pointer($_, $id, $place) with $home;
    return '' if $place eq '';
    my %p = take-pending($place, $id) // return '';
    my %r = resolve($place, %p<step>, current => %());
    return '' if %r<error> or %r<kind> ne 'step';
    my %in = report-from-receipt(%receipt, %wp);
    %in<dossier> = %p<dossier>;
    %in<manifest> = %p<manifest>;
    my %t = (try add-report($place, %r<operation><name>, %r<step><n>.Int, %in)) // do {
        my %plain = report-without-its-block(%receipt, %wp, %p);
        (try add-report($place, %r<operation><name>, %r<step><n>.Int, %plain)) // return '';
    };
    %t<address>;
}

#| The run's report again with the agent's block taken out, for when the
#| block would not shape: an agent's block that does not shape is not
#| lost, and the run's own word stands.
my sub report-without-its-block(%receipt, %wp, %p --> Hash) {
    my $summary = ~(%receipt<summary> // '');
    my %plain = report-from-receipt(%( |%receipt, summary => $summary.subst(/ '```report' .*? '```' /, '') ), %wp);
    %( |%plain, dossier => %p<dossier>, manifest => %p<manifest> );
}

#| Actions in flight whose runs will never end them: what a run that
#| died, or never started, left pending.  Each gets the report its run
#| would have left, from the receipt where there is one, and otherwise
#| the runtime's word that it was interrupted, so a step is never left
#| looking busy for ever and no action goes untraced.  A run still alive,
#| or one that may be, is left alone.  Returns what was done, one line
#| each.  A foreground run keeps no host to ask, so only its receipt, or
#| a day without one, settles it.

sub reconcile-pending(Str $place, IO::Path :$home = home-dir() --> List) is export {
    my @done;
    for pending($place) -> %p {
        @done.push($_) with settle-a-pending-action(%p, $place, $home);
    }
    @done.List;
}

#| One action in flight: its report from its receipt where its run ended;
#| where the run is over without one, a report that says it was
#| interrupted.  The line that says what was done; nothing where nothing was.
sub settle-a-pending-action(%p, Str $place, IO::Path $home --> Str) {
    my $id = %p<packageId>;
    return Str unless valid-run-id($id);
    my $r = run-dir($id, $home);
    my %wp = (try parse-json($r.package-file.slurp)) // %( packageId => $id );
    if $r.receipt-file.e {
        my $at = leave-step-report($r.receipt, %wp, :$home);
        return $at ne ''
            ?? phrase('operations.dossier.its-run-had-ended',
                step => %p<step>, run-id => $id,
                report => $at)
            !! Str;
    }
    my ($status, $why) = how-its-run-is-over(%p, $r, $id);
    return Str without $status;
    my %rc =
        runId     => $id,
        packageId => $id,
        status    => $status,
        summary   => phrase('operations.dossier.interrupted-and-nothing-known', :$why);
    my $at = leave-step-report(%rc, %wp, :$home);
    # leave-step-report takes the pending entry; a run with no package file has no workspace path
    $at = record-it-on-its-step(%p, %rc, %wp, $place, $id)
        if $at eq '' and pending($place).first({ .<packageId> eq $id });
    $at ne '' ?? phrase('operations.dossier.recorded-on-its-step', step => %p<step>, :$why, report => $at) !! Str;
}

#| A run that left no receipt, as its status and why: abandoned when it
#| never started, interrupted when it is lost or a foreground run gave up
#| on.  Nothing while it is alive, or may yet be.
sub how-its-run-is-over(%p, RunDir $r, Str $id --> List) {
    my $age = do { my $t = try DateTime.new(%p<compiled> // ''); $t.defined ?? now - $t.Instant !! 0 };
    unless $r.dir.d {
        return () if $age < NEVER-STARTED;
        return ('abandoned', phrase('operations.dossier.no-run-started-for-it', minutes => ($age / 60).Int));
    }
    if $r.hosted {
        my %l = liveness($r);
        my $ended-lost = %l<phase> eq 'ended' && %l<outcome> eq 'lost';
        return () if %l<phase> ne 'lost' and not $ended-lost;
        return ('interrupted', phrase('operations.dossier.its-run-is-lost', run-id => $id, why => %l<why>));
    }
    return () if $age < FOREGROUND-GIVE-UP;
    ('interrupted', phrase('operations.dossier.its-run-left-no-receipt', run-id => $id));
}

#| The report put on the step the action named, where no package said
#| where its work was: its address, or '' where the step is not there.
sub record-it-on-its-step(%p, %rc, %wp, Str $place, Str $id --> Str) {
    my %r = resolve($place, %p<step>, current => %());
    return '' if %r<error>;
    my %in = report-from-receipt(%rc, %wp);
    %in<dossier> = %p<dossier>; %in<manifest> = %p<manifest>;
    my $report = try add-report($place, %r<operation><name>, %r<step><n>.Int, %in);
    return '' without $report;
    take-pending($place, $id);
    $report<address>;
}
