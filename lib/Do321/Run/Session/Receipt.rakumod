# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Session::Receipt;

#| The receipt of one run, as it is written.  It begins when the run does,
#| naming the package and the agent it is for.  Each part of the run then
#| says on it what it knows, in the receipt's own words: what was granted,
#| where the run was placed, each attempt, what the last one left, how the
#| run ended.  It is sealed once, with its digest, and never written again.
#|
#| What the document holds, and in what order, is the protocol's
#| ('RunReceipt' in Do321::Protocol::Shape).  The methods here are the
#| things a run says of itself, so that each is said one way; `doc` is the
#| document, for a part that reads it or adds evidence of its own.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Controller;
use Do321::Run::Cost;
use Do321::Run::Runner::Words;
use Do321::Words;

#| A few words on how the promises stood, for the one line a guarantee
#| has: how many a test checked, and how many are left to a person.
sub promises-words(@p --> Str) is export {
    return '' unless @p;
    my @checked = @p.grep({ .<standing> eq STANDING-CHECKED });
    my $passed = @checked.grep({ (.<outcome> // '') eq 'passed' }).elems;
    my $failed = @checked.grep({ (.<outcome> // '') ne 'passed' }).elems;
    my $review = @p.grep({ .<standing> eq STANDING-REVIEW }).elems;
    phrase('runner.how-the-promises-stood',
        promises => @p.elems, :$passed, n => $failed,
        for-review => $review);
}

#| The guarantee one controller's evidence makes: enforced where it
#| guarded the actions, advisory where the agent was only told.
my sub guarantee-of-what-governed(%c, Str $name, @levels) {
    my $guarded = is-in('guarded', @levels);
    doc('Guarantee',
        name     => $name,
        why      => phrase('runner.the-project-states-what-must-remain-true'),
        status   => ($guarded ?? GUARANTEE-ENFORCED !! GUARANTEE-ADVISORY),
        by       => %c<name>.Str,
        evidence => 'observed',
        detail   => how-far-it-governed(@levels, (%c<digest> // '').Str, promises-words(@(%c<promises> // [])))
    );
}

class Receipt is export {
    has %.doc;                  # the RunReceipt document
    has &.now is required;      # the run's clock

    # ------------------------------------------------------------ it begins

    #| The receipt as the run begins: the package and agent it is for, and
    #| the digests of the package and its done conditions.
    method begin(%wp, $agent, Str :$run-id = '', :$package-raw, :%told, :&now! --> Receipt) {
        my $id = $run-id ne '' ?? $run-id !! new-ulid();
        my %agent-ref = load('RunAgentRef', %wp<agent>);
        with $agent { %agent-ref = doc('RunAgentRef', id => .id, version => .manifest<version>, digest => .digest) }
        my %doc = doc('RunReceipt',
            schema              => SCHEMA-RUN-RECEIPT,
            receiptId           => new-ulid(),
            packageId           => %wp<packageId>,
            supersedesPackageId => %wp<supersedesPackageId>,
            runId               => $id,
            issuer              => %wp<issuer>,
            correlation         => %wp<correlation>,
            agent               => %agent-ref,
            attempts            => [],
            directives          => { received => [], applied => [], rejected => [] },
            startedAt           => &now(),
            conditions          => []
        );
        with $package-raw {
            my $canon = try canonicalize-json($_);
            %doc<packageDigest> = digest-string($canon) unless $!;
        }
        %doc<packageDigest> = package-digest(%wp) if %doc<packageDigest> eq '';
        %doc<conditionsDigest> = conditions-digest(%wp<completion><conditions>);
        # which step and which dossier, never what it said: that stays here
        %doc<dossier> = doc('Dossier', step => ~%told<step>, digest => ~(%told<dossierDigest> // '')) if %told<step>;
        Receipt.new(:%doc, :&now);
    }

    #| It continues an earlier run of the same package, whose attempts it numbers on from.
    method continues(%prev, Int $attempts --> Hash) {
        %!doc<continues> = doc('Continuation',
            runId         => %prev<runId>,
            receiptId     => %prev<receiptId>,
            receiptDigest => %prev<receiptDigest>,
            attempts      => $attempts
        );
    }

    #| It follows an earlier run, in the same conversation and with a budget of its own.
    method follows(%prev --> Hash) {
        %!doc<follows> = doc('RunLink',
            runId         => %prev<runId>,
            receiptId     => %prev<receiptId>,
            receiptDigest => %prev<receiptDigest>
        );
    }

    # ----------------------------------------------------- how the run stands

    method run-id(--> Str) { %!doc<runId> }
    method summary(--> Str) { (%!doc<summary> // '').Str }
    method package-digest(--> Str) { %!doc<packageDigest> }

    #| How the run ended, or '' while it has not.  A part that ends it sets this.
    method status() is rw { %!doc<status> }
    method ended(Str $status --> Bool) { %!doc<status> eq $status }
    #| Whether it would end with the work done: completed, or nothing to change.
    method ended-well(--> Bool) { is-in(%!doc<status>, [STATUS-COMPLETED, STATUS-NO-CHANGE]) }

    #| Something this receipt cannot vouch for, said in a line.
    method uncertain(Str $line) { %!doc<uncertain> = [ |@(%!doc<uncertain> // []), $line ] }
    #| Something that went wrong, among the evidence.
    method error(Str $line) { %!doc<evidence><errors> = [ |@(%!doc<evidence><errors> // []), $line ] }

    #| The run ends blocked: it waits for a person, and says on what.
    method block-on(Str $why) {
        %!doc<status> = STATUS-BLOCKED;
        %!doc<blockedOn> = $why;
    }

    #| The run ends at a limit the runtime itself keeps (its budget, its
    #| time): failed, with the stop that names the limit.
    method ends-at-a-limit(Str $kept-by, Str :$summary!, Str :$error!, *%limit) {
        %!doc<status> = STATUS-FAILED;
        %!doc<summary> = $summary;
        my %issuer = kind => 'runtime', id => $kept-by;
        %!doc<stop> //= doc('StopInfo', issuer => %issuer, at => &!now(), |%limit);
        self.error($error);
    }

    #| The package is refused: nothing ran.
    method deny(Str $reason, @details) {
        %!doc<status> = STATUS-DENIED;
        %!doc<denied> = doc('DenialInfo', reason => $reason, details => [ |@details ]);
        %!doc<summary> = 'denied: ' ~ $reason;
        %!doc<harness><adapter> = 'none' if %!doc<harness><adapter> eq '';
    }

    # ------------------------------------------------- what the run may do

    #| What was asked for and what was granted are both kept, so the
    #| receipt shows the difference: a harness able to do more gave the
    #| run nothing more.
    method authority-is(@asked, @granted, Bool :$refused = False, :%policy) {
        %!doc<authority> = doc('RunAuthority', requested => [ |@asked ], granted => [ |@granted ]);
        my @withheld = @asked.grep({ !is-in($_, @granted) });
        %!doc<authority><withheld> = [ |@withheld ] if @withheld and not $refused;
        %!doc<authority><policyDigest> = digest-of(%policy) if %policy;
    }

    method guarantees-are(@guarantees) { %!doc<authority><guarantees> = [ |@guarantees ] }
    method selection-is(%selection) { %!doc<authority><selection> = %selection }

    #| The harness the run is placed on, with what policy held it to.
    method placed-on(Str $harness, Str $version, $procedure, %held) {
        %!doc<harness><adapter> = $harness;
        %!doc<harness><version> = $version;
        %!doc<harness><procedure> = $procedure<name> with $procedure;
        %!doc<harness><held> = %held if %held;
    }

    # ---------------------------------------------------------- an attempt

    method attempts(--> Int) { @(%!doc<attempts>).elems }

    #| One attempt: when it ran, how it ended, what it cost and what it was given.
    method add-attempt(*%attempt) {
        %!doc<attempts>.push(doc('Attempt', |%attempt));
        my $ref = %attempt<sessionRef> // '';
        %!doc<harness><sessionRefs> = [ |@(%!doc<harness><sessionRefs> // []), $ref ] if $ref ne '';
    }

    #| A limit the harness stopped at is said as the reason the run ended.
    method harness-stopped-at(Str $harness, %stop) {
        my %issuer = kind => 'harness', id => $harness;
        %!doc<stop> = doc('StopInfo', issuer => %issuer, at => &!now(), |%stop);
    }

    # ----------------------------------------- what the last attempt left

    #| The agent's answer: its summary, what it says it is blocked on, and
    #| the conditions, aligned to the contract by index and never reordered.
    method take-the-answer(Outcome $out, Int :$conditions!) {
        %!doc<summary> = $out.summary if %!doc<summary> eq '';
        %!doc<blockedOn> = $out.blocked-on;
        my @conds;
        for ^$conditions -> $i {
            my $c = $i < $out.conditions.elems ?? $out.conditions[$i] !! Any;
            @conds.push($c.defined && ($c<met> || ($c<proof> // '') ne '')
                ?? doc('ConditionProof', met => so $c<met>, proof => $c<proof>)
                !! doc('ConditionProof',
                    met => False, proof => phrase('session.no-answer-was-reported-for-this-condition')));
        }
        %!doc<conditions> = @conds;
    }

    #| What the last attempt left as evidence: denials, errors, tool calls,
    #| a proposal, a plan to delegate, and what the agent said it needs.
    method take-the-evidence(Outcome $out, :@tool-failures, Bool :$may-delegate = False, :%needs) {
        my %r := %!doc;
        %r<evidence><denials> = [ |$out.denials ] if $out.denials;
        %r<evidence><errors> = [ |@(%r<evidence><errors> // []), |$out.errors ]
            if $out.errors or %r<evidence><errors>.defined;
        %r<evidence><noChange> = $out.status eq STATUS-NO-CHANGE;
        %r<evidence><externalAction> = $out.external-action if $out.external-action.defined;
        %r<evidence><approvalCheck> = $out.approval-check if $out.approval-check.defined;
        %r<evidence><toolCalls> = [ |@(%r<evidence><toolCalls> // []), |$out.tool-calls ] if $out.tool-calls;
        %r<evidence><toolFailures> = [ |@tool-failures ] if @tool-failures;
        %r<evidence><proposal> = $out.proposal if $out.proposal.defined;
        # A plan of work is kept only from a run that was given something
        # to delegate: anything else's is words, and no plan.
        %r<evidence><delegation> = %( units => [ |$out.delegation ] ) if $out.delegation and $may-delegate;
        # What the agent said it needs and was not given.  Nothing is
        # granted here: the receipt says, for each, what a person may do.
        %r<evidence><needs> = %needs if %needs;
    }

    method files-changed(@files) { %!doc<evidence><filesChanged> = [ |@files ] if @files }
    method skills-are(@accounts) { %!doc<skills> = [ |@accounts ] }
    method controllers-are(@evidence) { %!doc<evidence><controllers> = [ |@evidence ] }
    method directives-are(%summary) { %!doc<directives> = %summary }
    method plan-is(%plan) { %!doc<plan> = %plan if %plan }

    #| Where the work was done, for a run given more than its own
    #| directory; and one given to read that was changed is an error.
    method resources-are(@evidence) {
        %!doc<evidence><resources> = [ |@evidence ];
        for @evidence.grep({ .<changedThoughReadOnly> }) -> %e {
            self.error(phrase('session.a-resource-given-to-read-was-changed', name => %e<name>));
        }
    }

    #| The agent's answer to each done condition, in the contract's order.
    method conditions(--> List) { @(%!doc<conditions> // []).List }

    #| What each check the package bound to its work came to, as 321 saw it.
    method checks-are(@results) { %!doc<checks> = @results.Array }
    #| What 321 measured of work toward a target.
    method target-is(%measured) { %!doc<target> = %measured }
    #| Why the run ended, in a word: the limit of the runtime's that ended it, else how it ended.
    method why-it-ended(--> Str) {
        my %stop = (%!doc<stop> // {}).Hash;
        return %!doc<status> unless ((%stop<issuer> // {})<kind> // '') eq 'runtime';
        (%stop<reason> // '') || %!doc<status>;
    }
    #| Those results that decide something: a check marked observe is recorded and decides nothing.
    method checks-that-decide(--> List) { @(%!doc<checks> // []).grep({ !.<observe> }).List }

    #| The agent's own IZ4, as facts: its digest, and what iz4 read of it where it could.
    method agents-own-iz4-is(%facts) { %!doc<agent><iz4> = %facts }

    #| A run that was stopped says who stopped it, and what cannot be undone.
    method stopped-by(%stop, Outcome $out) {
        %!doc<stop> = %stop;
        %!doc<summary> = phrase('session.stopped-and-why', reason => %stop<reason>)
            if %!doc<summary> eq '' or %!doc<summary> eq $out.summary;
        self.uncertain(phrase('session.an-external-action-is-not-undone')) if $out.external-action.defined;
    }

    #| Whether a blocked run's blocker was seen by 321 or is only the
    #| agent's word.  Blocked by 321 itself (unmet conditions, a
    #| controller, a procedure's own step): observed.  Blocked on the
    #| agent's say-so: observed only when the run recorded a failing tool,
    #| a denial or an error; otherwise reported.  The status stands either
    #| way: this records, it does not judge.
    method say-how-the-blocker-was-seen(Bool :$on-the-agents-word!) {
        return unless self.ended(STATUS-BLOCKED);
        my %e = %!doc<evidence> // {};
        my $seen = so (@(%e<toolFailures> // []) || @(%e<denials> // []) || @(%e<errors> // []));
        %!doc<blockedEvidence> = !$on-the-agents-word || $seen ?? 'observed' !! 'reported';
    }

    # ------------------------------------------------------------ it is sealed

    #| What governed the work is a guarantee too, and only as far as
    #| this run saw it: enforced where actions were put to it before
    #| they happened, advisory where the agent was only told.
    method !say-what-governed-as-guarantees() {
        my %a := (%!doc<authority> // return);
        for @(%!doc<evidence><controllers> // []) -> %c {
            my @levels = @(%c<levels> // []);
            next unless @levels;
            my $name = "{%c<name>}:{%c<subject>}";
            next if @(%a<guarantees> // []).first({ .<name> eq $name });
            %a<guarantees> = [ |@(%a<guarantees> // []), guarantee-of-what-governed(%c, $name, @levels) ];
        }
    }

    #| A limit that ended this run was seen to hold, here: its guarantee says so.
    method !mark-the-limit-that-held() {
        my %s := (%!doc<stop> // return);
        return unless (%s<reason> // '') eq any(FEAT-TURN-LIMIT, FEAT-SPEND-LIMIT, FEAT-TIMEOUT);
        for @((%!doc<authority> // {})<guarantees> // []) -> %g {
            %g<evidence> = 'observed' if %g<name> eq %s<reason> and %g<status> eq GUARANTEE-ENFORCED;
        }
    }

    #| Seal the receipt: what governed and what held, the cost, the count
    #| of events, where the history is, and the digest of it all.
    method seal(:%spent!, Int :$told!, :$coalesced, :%history!, :$history-error --> Hash) {
        self!say-what-governed-as-guarantees;
        self!mark-the-limit-that-held;
        %!doc<cost> = %spent;
        # a run that ended before any attempt used no model, and says so:
        # a zero without a basis would be unknown, not free
        %!doc<cost><basis> = COST-NONE if (%!doc<cost><basis> // '') eq '' and not @(%!doc<attempts> // []);
        %!doc<cost> = priced(%!doc<cost>);
        %!doc<endedAt> = &!now();
        %!doc<conditions> //= [];
        %!doc<events><emitted> = $told;
        %!doc<events><coalesced> = $coalesced with $coalesced;
        self.uncertain(phrase('runner.the-history-could-not-be-written', why => $history-error)) with $history-error;
        %!doc<instructionHistory> = %history;
        %!doc<receiptDigest> = receipt-digest(%!doc);
        %!doc;
    }
}
