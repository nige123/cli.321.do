# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session;

#| One run of one package, from the door to its sealed receipt.  What is
#| written here is the story: the receipt begins, the package is refused
#| or settled, attempts are made until the run ends, what the last one
#| left is put on the receipt, the finished work is checked, and the
#| receipt is sealed.
#|
#| Each thing a run keeps on the way is an object of its own under
#| Run/Session, which owns its state and says on the receipt what it
#| knows: the door, the grants, the budget, the placement, the governance,
#| the pinned skills, the given resources, the completion checks, the
#| deliveries, the telling and the instruction history.
#|
#| Authority is decided here, once, before any harness runs.  Nothing a
#| harness or an agent says afterwards widens it.

use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Async;
use Do321::Harness::Adapter;
use Do321::Controller;
use Do321::Run::Options;
use Do321::Run::Directives;
use Do321::Run::Session::Refusal;
use Do321::Run::Session::Receipt;
use Do321::Run::Session::Telling;
use Do321::Run::Session::InstructionHistory;
use Do321::Run::Session::EarlierRun;
use Do321::Run::Session::Budget;
use Do321::Run::Session::Door;
use Do321::Run::Session::Grants;
use Do321::Run::Session::CompletionChecks;
use Do321::Run::Session::DoneConditions;
use Do321::Run::Session::GivenResources;
use Do321::Run::Session::PinnedSkills;
use Do321::Run::Session::Placement;
use Do321::Run::Session::Governance;
use Do321::Run::Session::Deliveries;
use Do321::Run::Session::Attempts;
use Do321::Words;

#| Changed and untracked paths in a git workspace.  Read-only; the
#| runtime never commits.
my sub git-changed-files(Str $workspace --> List) {
    my $p = try run 'git', '-C', $workspace, 'status', '--porcelain', '--untracked-files=all', :out, :err;
    return () if $! or not $p.defined;
    my $out = $p.out.slurp(:close); $p.err.slurp(:close);
    return () unless $p.exitcode == 0;
    my @files;
    for $out.subst(/\n+$/, '').split("\n") -> $line {
        next if $line.chars < 4;
        my $f = $line.substr(3).trim;
        $f = $f.substr($f.index(' -> ') + 4) if $f.contains(' -> ');
        @files.push($f);
    }
    @files.List;
}

class Session is export {
    has %.wp;                               # the package, as issued
    has $.agent;                            # the agent loaded for it
    has Options $.opts;                     # what the caller handed over beside it
    has &.now;                              # the run's clock

    has Receipt $.receipt;                  # the record, as it is written
    has Telling $.telling;                  # its events, to whoever listens
    has InstructionHistory $.history;       # everything it was told, in order
    has EarlierRun $.earlier;               # the run it goes on from, if any
    has Budget $.budget;                    # what it may spend, and has
    has Door $.door;                        # what stops a package before anything runs
    has Grants $.grants;                    # what it may do
    has CompletionChecks $.checks;          # the checks the package bound to its work
    has GivenResources $.resources;         # what it is given besides its workspace
    has PinnedSkills $.skills;              # the skills pinned for it
    has Placement $.placement;              # the harness or procedure that runs it
    has Governance $.governance;            # the controllers it answers to
    has Deliveries $.deliveries;            # what 321 put before the harness
    has DirectiveState $.directives;        # what it is told while under way
    has Attempts $.attempts;                # its attempts, made in turn until it ends
    has Str $!final-words = '';             # what the agent said in its last attempt, beyond the summary

    # ------------------------------------------------------------- it begins

    #| A session for one package, on the harnesses $runner has.
    method make($runner, %wp, $agent, Options $opts --> Session) {
        my $session = Session.new(:%wp, :$agent, :$opts, now => $opts.now // &now-stamp);
        $session!begin-its-record;
        $session!gather-what-it-works-with($runner.adapters);
        $session;
    }

    #| The receipt begins, and the history with it: the package, and the
    #| earlier run this one goes on from.
    method !begin-its-record() {
        $!earlier = EarlierRun.new(continued => $!opts.continue, followed => $!opts.follows);
        $!receipt = Receipt.begin(%!wp, $!agent,
            run-id      => $!opts.run-id,
            package-raw => $!opts.package-raw,
            told        => $!opts.told,
            now         => &!now);
        $!history = InstructionHistory.new;
        $!history.add(doc('HistoryLine', kind => 'package', package => %!wp));
        with $!earlier.continued -> %run {
            my %link = $!receipt.continues(%run, $!earlier.attempts-before);
            $!history.add(doc('HistoryLine', kind => 'continues', continues => %link));
        }
        with $!earlier.followed -> %run {
            $!history.add(doc('HistoryLine', kind => 'follows', follows => $!receipt.follows(%run)));
        }
        my $session = self;
        $!telling = Telling.new(
            sink       => $!opts.sink,
            now        => &!now,
            package-id => %!wp<packageId>,
            run-id     => $!receipt.run-id,
            attempt    => { $session.next-attempt-number });
    }

    #| Each thing the run keeps on the way, made for this package.
    method !gather-what-it-works-with($adapters) {
        my ($receipt, $telling, $history) = $!receipt, $!telling, $!history;
        my $grants = $!grants = Grants.new(wp => %!wp, agent => $!agent, policy => $!opts.policy);
        $!budget = Budget.new(limits => (%!wp<capabilities><limits> // {}).Hash, spent => $!earlier.spent);
        $!deliveries = Deliveries.new(history-dir => $!opts.history-dir, now => &!now);
        self!gather-what-is-settled-before-it-starts($adapters);
        $!governance = Governance.new(
            controllers => self!its-controllers,
            workspace   => (%!wp<workspace><path> // '').Str,
            placement   => $!placement,
            deliveries  => $!deliveries,
            :$receipt, :$telling, :$history);
        $!directives = DirectiveState.new(
            boxes      => ($!opts.directives, $!opts.signals).grep(*.defined).List,
            package-id => %!wp<packageId>,
            run-id     => $receipt.run-id,
            now        => &!now,
            :$telling, :$history);
        $!attempts = Attempts.new(
            wp         => %!wp,
            agent      => $!agent,
            opts       => $!opts,
            now        => &!now,
            earlier    => $!earlier,
            directives => $!directives,
            placement  => $!placement,
            budget     => $!budget,
            governance => $!governance,
            skills     => $!skills,
            resources  => $!resources,
            deliveries => $!deliveries,
            checks     => $!checks,
            :$grants, :$receipt, :$telling, :$history);
    }

    #| The parts that may refuse the package before anything runs.
    method !gather-what-is-settled-before-it-starts($adapters) {
        my ($grants, $receipt, $telling) = $!grants, $!receipt, $!telling;
        $!door = Door.new(
            wp          => %!wp,
            agent       => $!agent,
            now         => &!now,
            controllers => self!its-controllers);
        $!checks = CompletionChecks.new(
            bound      => @(%!wp<completion><checks> // []),
            workspace  => (%!wp<workspace><path> // '').Str,
            conditions => @(%!wp<completion><conditions> // []).elems,
            :$grants, :$telling);
        $!resources = GivenResources.new(
            asked    => @(%!wp<resources> // []).grep(Associative).List,
            here     => $!opts.resources,
            problems => $!opts.resource-problems,
            :$grants);
        $!skills = PinnedSkills.new(
            pins => @(%!wp<skills> // []).grep(Associative).List,
            home => $!opts.skills-home,
            :$grants, :$telling);
        $!placement = Placement.new(
            adapters  => $adapters,
            wp        => %!wp,
            agent     => $!agent,
            policy    => ($!opts.policy<adapters> // {}).Hash,
            asked-for => $!opts.adapter,
            want      => $!opts.want,
            models    => $!opts.models,
            :$grants, :$receipt, :$telling);
    }

    #| The controllers that drive this run: those the caller named, or the defaults.
    method !its-controllers(--> List) {
        $!opts.controllers.defined ?? @($!opts.controllers).List !! default-controllers();
    }

    #| Attempts are numbered on from the run this one continues.
    method next-attempt-number(--> Int) { $!earlier.number-of-the-attempt-after($!receipt.attempts) }

    # ------------------------------------------------- it is refused, or settled

    #| Run the package: always a receipt, even for a refusal.  The
    #| receipt's digest is set; its signature is not.
    method run(Cancel $ctx --> Hash) {
        $!telling.tell(EVENT-STARTED, %( agent => $!agent.id, trust => $!agent.label ));
        with self!what-refuses-it { return self.deny($_) }
        self!say-how-each-skill-is-given;
        $!placement.say-where-it-is-placed;
        self.drive($ctx);
    }

    #| A denial receipt for a package whose agent could not be loaded at
    #| all, so the caller still gets a receipt naming the package.
    method deny-unloaded(Str $reason, @details --> Hash) {
        $!telling.tell(EVENT-STARTED, %( agent => %!wp<agent><id>, trust => 'not loaded' ));
        self.deny(Refusal.because($reason, @details));
    }

    #| Everything settled before the first attempt, in order: the first
    #| part to refuse ends it, and nothing has run.
    method !what-refuses-it(--> Refusal) {
        $!door.refusal
            // $!earlier.refusal(%!wp, $!agent, $!receipt.package-digest)
            // $!door.refusal-over-the-agents-own-iz4($!receipt)
            // self!settle-what-is-granted
            // $!checks.refusal
            // $!resources.find
            // $!skills.pin
            // $!placement.choose;
    }

    #| What the run is granted, written on the receipt beside what was asked for.
    method !settle-what-is-granted(--> Refusal) {
        my $refusal = $!grants.settle;
        $!receipt.authority-is($!grants.asked, $!grants.held, refused => $refusal.defined, policy => $!opts.policy);
        $refusal;
    }

    method !say-how-each-skill-is-given() {
        return $!skills.are-not-given-to-a-procedure if $!placement.is-a-procedure;
        $!skills.are-given-by($!placement.adapter);
    }

    #| The package is refused: the denial is told, and the receipt sealed.
    method deny(Refusal $refusal --> Hash) {
        $!telling.tell($refusal.event, $refusal.seen) if $refusal.event ne '';
        $!telling.tell(EVENT-DENIED, %( reason => $refusal.reason, details => [ |$refusal.details ] ));
        $!receipt.deny($refusal.reason, $refusal.details);
        self.finish;
    }

    # ------------------------------------------------------ the attempt loop

    #| Make attempts until the run ends, then put what the last one left
    #| on the receipt, check the finished work, and seal it.
    method drive(Cancel $parent --> Hash) {
        my $clock = $!budget.clock($parent);
        $!directives.start($clock, $clock);
        $!directives.drain-now;
        self!wait-for-the-stop-it-was-promised if $!opts.stop-first;
        $!governance.apply;

        my $last = $!attempts.make-them-until-the-run-ends($clock);
        $!receipt.plan-is($!placement.plan);
        $!directives.finish-run;
        self!fill($last);
        $!governance.check-the-finished-work($!final-words);
        $!receipt.checks-are($!checks.results) if $!checks.bound;
        self!hold-the-work-to-its-conditions;
        my $on-the-agents-word = $last.status eq STATUS-BLOCKED && !$!placement.is-a-procedure;
        $!receipt.say-how-the-blocker-was-seen(:$on-the-agents-word);
        self.finish;
    }

    #| The caller already holds a stop for this run: wait for it, so the
    #| run ends stopped having done nothing.
    method !wait-for-the-stop-it-was-promised() {
        for ^200 {
            last if $!directives.stop-requested;
            sleep 0.05;
            $!directives.drain-now;
        }
    }

    # ------------------------------------------- what the last attempt left

    #| Put the final attempt's outcome on the receipt: the agent's answer
    #| and the evidence, then what 321 itself knows of the files, the
    #| skills, the resources and who stopped it.
    method !fill(Outcome $outcome) {
        $!final-words = $outcome.final-words;
        $!receipt.take-the-answer($outcome, conditions => @(%!wp<completion><conditions> // []).elems);
        $!receipt.take-the-evidence($outcome,
            tool-failures => $!telling.tool-failures,
            may-delegate  => ((%!wp<capabilities> // {})<delegable>:exists),
            needs         => self!what-a-person-may-do-about($outcome.needs));
        $!receipt.files-changed(self!the-files-changed);
        self!fill-the-skills;
        $!receipt.resources-are($!resources.evidence) if $!resources.found;
        $!receipt.stopped-by($!directives.stop-info(&!now()), $outcome) if $!receipt.ended(STATUS-STOPPED);
        $!receipt.status = STATUS-FAILED if $!receipt.status eq '';
    }

    #| For what the agent said it needs and was not given, what a person may do; nothing where it needs nothing.
    method !what-a-person-may-do-about(%needs --> Hash) {
        %needs ?? $!grants.what-a-person-may-do-about(%needs, $!skills.ids) !! %();
    }

    #| The files changed in a git workspace.
    method !the-files-changed(--> List) {
        return () unless %!wp<workspace><kind> eq 'git';
        return () if %!wp<workspace><path> eq '';
        ($!opts.list-changed-files // &git-changed-files)(%!wp<workspace><path>).List;
    }

    #| What is known of each skill pinned for the run; and a folder that changed while it ran is an error.
    method !fill-the-skills() {
        return unless $!skills.pinned;
        $!receipt.skills-are($!skills.accounts($!placement.harness));
        $!receipt.error($_) for $!skills.what-changed-during-the-run;
    }

    #| The package's done conditions decide whether the work is done, not
    #| the agent's word that it is.  A run that would end completed or
    #| no_change with a condition unmet, or a check that did not pass,
    #| ends blocked instead, naming them, so it can be continued to finish
    #| them.  The agent's answers are kept as given.
    method !hold-the-work-to-its-conditions() {
        my $conditions = DoneConditions.new(
            wanted  => @(%!wp<completion><conditions> // []),
            answers => $!receipt.conditions,
            checks  => $!receipt.checks-that-decide
        );
        $!receipt.uncertain($_) for $conditions.what-is-only-the-agents-word;
        return unless $!receipt.ended-well;
        my $why = $conditions.why-the-work-is-not-done;
        return if $why eq '';
        $!receipt.block-on($why);
        $!telling.progress(phrase('session.so-the-run-is-blocked-not-completed', :$why));
    }

    # ------------------------------------------------------------ it is sealed

    #| Seal the receipt: the directives' summary, the history, the cost and the digest.
    method finish(--> Hash) {
        $!receipt.directives-are($!directives.summary);
        my ($history, $history-error) = $!history.write($!opts.history-dir);
        $!receipt.seal(
            spent     => $!budget.spent,
            told      => $!telling.told,
            coalesced => $!telling.coalesced,
            :$history, :$history-error);
    }
}
