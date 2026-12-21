# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Render;

#| A run on a person's screen: each event as a line, and the receipt at the end.

use Do321::JSON;
use Do321::Protocol;
use Do321::Harness::Adapter;
use Do321::Controller;
use Do321::CLI::Help;
use Do321::Screen::Look;
use Do321::Run::Plan;
use Do321::Run::Resources;
use Do321::Run::Dir;
use Do321::CLI::Render::Words;
use Do321::Words;

#| The run as it happens: one dotted line per thing the runtime did, so
#| a person can follow along without reading a log.  The verdict and its
#| details come once, in the receipt block, not here.
sub render-event($w, %e --> Bool) is export {
    my $said = what-an-event-says(%e);
    return False without $said;
    $w.say($said);
    True;
}

#| The one line an event is said in as the run goes, or nothing for an
#| event the screen leaves out.
my sub what-an-event-says(%e) {
    my %p = %e<payload> // {};
    my $d = glyph('dot');
    given %e<kind> {
        when EVENT-PROGRESS           { return what-progress-says(%p, $d) }
        when EVENT-TOOL-CALL          { return what-a-tool-call-says(%p, $d) }
        when EVENT-TOOL-RESULT        { return what-a-tool-result-says(%p, $d) }
        when EVENT-ADAPTER-SELECTED   {
            return "  $d {phrase('render.running-in-the-harness', adapter => %p<adapter>)}"
        }
        when EVENT-PROCEDURE-SELECTED {
            return "  $d {phrase('render.a-procedure-with-no-model', procedure => %p<procedure>)}"
        }
        when EVENT-ATTEMPT-STARTED    {
            return (%p<attempt> // 0) > 1 ?? "  $d {phrase('render.attempt-number', attempt => %p<attempt>)}" !! Str
        }
        when EVENT-DIRECTIVE-APPLIED  {
            return "  $d {phrase('render.applied-the-directive', directive-id => %p<directiveId>)}"
        }
        when EVENT-DIRECTIVE-REJECTED {
            my $why-not = phrase('render.could-not-apply-the-directive',
                directive-id => %p<directiveId>, reason => %p<reason>);
            return "  $d $why-not";
        }
        when EVENT-PAUSED             { return "  $d {phrase('render.the-run-paused')}" }
        when EVENT-RESUMED            { return "  $d {phrase('render.the-run-resumed')}" }
        when EVENT-STOPPING           { return "  $d {phrase('render.the-run-is-stopping')}" }
        # a denial is the run's last word: it is said once, in the receipt block
        when EVENT-DENIED             { return Str }
    }
    Str;
}

#| Progress in words: the agent's own text, a notice, or an instruction applied.
my sub what-progress-says(%p, $d) {
    return %p<text> if %p<text> ~~ Str && %p<text> ne '';
    return "  $d {%p<notice>}" if %p<notice> ~~ Str && %p<notice> ne '';
    return "  {glyph('note')} " ~ phrase('render.instruction-applied', instruction => %p<instruction>)
        if %p<instruction> ~~ Str;
    Str;
}

my sub what-a-tool-call-says(%p, $d) {
    return "  $d tool {%p<tool>} {%p<op>} {encode-json(%p<params> // {})}" if %p<op>:exists;
    "  $d {%p<tool>} {%p<target>}";
}

#| A tool's result is said with only what its event carries.
my sub what-a-tool-result-says(%p, $d) {
    return Str unless %p<op>:exists;
    my $exit = %p<exitCode>.defined ?? " exit={%p<exitCode>}" !! '';
    "  $d tool {%p<tool>} {%p<op>}: ok={(so %p<ok>).Str.lc}" ~ $exit;
}

#| An event's words for a pipeline record: what render-event would say,
#| without its mark or indent, on one line; empty for an event it does
#| not say.
my class Collector { has @.lines; method say($s) { @!lines.push($s.Str) } }

sub brief-event-text(%e --> Str) is export {
    my $c = Collector.new;
    render-event($c, %e);
    $c.lines.join(' ').subst(/ ^ \h* ['·' | '-' | '›' | '»' | '>'] \h+ /, '').trim;
}

#| What the run came to, in chunks a person can take in: the last word
#| with its mark and one line of summary; what it needs or what stopped
#| it, indented beneath; the conditions; then the rows a person comes back
#| for (changed, proposal, cost when a model was used, receipt); then the
#| next step.  The tool calls and a cost of none are --verbose.  The words
#| are the receipt's own; nothing here says the work is right.
sub harness-label(Str $n --> Str) is export { harness-display($n) }

#| A harness's version as a bare number: its own name is said beside it.
sub bare-version(Str $v --> Str) is export { ($v ~~ / (\d+ [ '.' \d+ ]+ <[\w.-]>*) / ?? ~$0 !! $v).Str }

#| The profile a plan ran on, in brackets; a model named by hand is said so instead.
sub profile-note(%p --> Str) is export {
    return phrase('render.the-model-you-named') if @(%p<overrides> // []).first(*.starts-with('model '));
    my $what = (%p<task> // '') ne '' ?? phrase('render.for-that-kind-of-work', task => %p<task>) !! '';
    (%p<profile> // '') ne '' ?? " ({%p<profile>}$what)" !! '';
}

#| What a run's receipt says on the screen when the run ends: the
#| verdict, what stands in its way, what changed, the plan it ran on,
#| what it cost, where the receipt is and what to do next.  A method
#| says one chunk; each says nothing when the receipt has nothing there.
my class ReceiptSaid {
    has $.w;                    #= where it is said
    has %.r;                    #= the receipt
    has IO::Path $.run-dir;
    has Str $.invocation = '';
    has Str $.prefix = '';
    has Str $.workspace = '';
    has Bool $.lead = True;
    has Bool $.verbose = False;
    has $!status;

    method say {
        self.say-the-verdict;
        self.say-why-it-failed;
        self.say-what-stands-in-its-way;
        $!w.say('');
        self.say-what-changed;
        self.say-the-tool-calls;
        self.say-the-proposal;
        self.say-what-it-ran-on;
        self.say-the-cost;
        self.row('receipt:', $!run-dir.add('receipt.json').Str);
        $!w.say('');
        self.say-what-next;
    }

    method row(Str $k, Str $v) { $!w.say($_) for flat row-lines($k, $v) }
    method detail(Str $line) { my @w = wrap-at($line, 72); $!w.say("  {@w[0]}"); $!w.say("    $_") for @w[1..*] }

    method say-the-verdict {
        $!status = %!r<status>;
        my $summary = %!r<summary> // '';
        $summary .= subst(/ ^ 'denied: ' /, '') if $!status eq STATUS-DENIED;
        # that no --done was given is not news; the receipt keeps the phrase
        $summary .= subst(' (no conditions were declared)', '');
        $!w.say('') if $!lead;
        $!w.say("{status-glyph($!status)} {last-word($!status)}: $summary");
    }

    method say-why-it-failed {
        return unless $!status eq STATUS-FAILED || $!status eq STATUS-DENIED;
        self.detail($_) for @(%!r<evidence><errors> // []);
        with %!r<denied> { self.detail($_) for @(.<details> // []) }
    }

    method say-what-stands-in-its-way {
        self.row('blocked on:', %!r<blockedOn>) if %!r<blockedOn> ne '';
        # what it said it needs: never granted by asking; each says what a person may do
        my $needs = %!r<evidence><needs> // {};
        for (|@($needs<capabilities> // []), |@($needs<skills> // [])) -> %n {
            self.row('needs:', "{%n<name>}: {%n<why>}");
        }
        for @(%!r<conditions> // []).kv -> $i, %c {
            $!w.say("  {%c<met> ?? glyph('yes') !! glyph('no')} {$i + 1}. {%c<proof>}");
        }
    }

    method say-what-changed {
        my @files = @(%!r<evidence><filesChanged> // []);
        self.row('changed:', @files.join(', ')) if @files;
        # what it was given besides its own directory, and what it left there
        for @(%!r<evidence><resources> // []) -> %e {
            my @c = @(%e<filesChanged> // []);
            my $where = (%e<worktreeOf> // '') ne ''
                ?? phrase('render.a-worktree-of-it-in', of => %e<worktreeOf>, path => %e<path>)
                !! (%e<path> // '').Str;
            my $said = %e<changedThoughReadOnly> ?? phrase('render.given-to-read-and-changed', files => @c.join(', '))
                    !! @c ?? phrase('render.changed-these-files', files => @c.join(', '))
                    !! (%e<access> eq 'write'
                        ?? phrase('render.nothing-changed-there')
                        !! phrase('render.it-was-only-read'));
            self.row("{%e<name>}:", "$said; $where");
        }
    }

    method say-the-tool-calls {
        return unless $!verbose;
        for @(%!r<evidence><toolCalls> // []) -> %c {
            my $state = %c<unavailable> ne ''
                ?? phrase('render.not-performed')
                !! (%c<ok> ?? 'ok' !! "exit {%c<exitCode>}");
            self.row('tool:', (%c<tool>, %c<op>, |@(%c<argv> // []), "($state)").grep(* ne '').join(' '));
        }
    }

    method say-the-proposal {
        my %p = (%!r<evidence><proposal> // return);
        self.row('proposal:', "{%p<proposalId>} {%p<status>} ({%p<operation>}) {%p<proposalDigest>}");
        if %p<status> eq 'planned' {
            my $sha = (%p<revision> // {})<sha>; $sha = '' unless $sha ~~ Str;
            self.detail(phrase('render.planned-and-not-run',
                service => %p<service>, target => %p<target>, :$sha,
                unperformed => (@(%p<unperformed> // [])).join(', ')));
        }
        my $note = %!r<evidence><externalAction>.defined
            ?? ((%!r<evidence><externalAction><outcome> // '') eq 'failed'
                ?? phrase('render.approved-executed-and-failed')
                !! phrase('render.approved-and-executed'))
            !! phrase('render.a-plan-not-an-approval');
        self.detail(phrase('render.written-to-and-what-came-of-it', path => $!run-dir.add('proposal.json'), :$note));
    }

    # What the run was pinned to, in a line; the reasons are a step away.
    method say-what-it-ran-on {
        my %p = (%!r<plan> // return);
        return unless (%p<modelName> // '') ne '' || (%p<profile> // '') ne '';
        my @climbed = @(%p<escalated> // []);
        my $first = @climbed ?? @climbed[0]<from> !! plan-words(%p);
        self.row('ran on:', $first ~ (@climbed ?? '' !! profile-note(%p)));
        for @climbed {
            self.row('',
                phrase('render.then-it-climbed-to',
                    to => .<to>, attempt => .<attempt> + 1,
                    why => .<why>));
        }
        self.say-why-it-ran-on-that(%p) if $!verbose;
    }

    method say-why-it-ran-on-that(%p) {
        my $version = (%p<harnessVersion> // '') ne '' ?? " {bare-version(%p<harnessVersion>)}" !! '';
        self.row('harness:', harness-label(%p<harness>) ~ $version);
        self.row('why:', $_) for @(%p<reasons> // []);
        self.row('set by you:', @(%p<overrides> // []).join(', ')) if @(%p<overrides> // []);
        self.row('not used:', "{.<harness>}: {.<why>}") for @(%p<considered> // []);
    }

    method say-the-cost {
        my $attempts = @(%!r<attempts> // []).elems;
        my $spent = spent-over-turns-and-attempts(usd-words(%!r<cost><usd>), %!r<cost><turns>.Int, $attempts);
        given %!r<cost><basis> {
            when COST-NONE { self.row('cost:', phrase('render.none-for-no-model-was-used')) if $!verbose }
            when COST-HARNESS { self.row('cost:', phrase('render.as-the-harness-reported', :$spent)) }
            when COST-UNREPORTED {
                self.row('cost:', phrase('render.unknown-the-harness-reported-none', n => $attempts))
            }
            when '' { self.row('cost:', phrase('render.no-basis-was-recorded', :$spent)) }
            default { self.row('cost:', "$spent ({%!r<cost><basis>})") }
        }
    }

    method say-what-next {
        return if $!invocation eq '';
        $!w.say(next-after-run(%!r,
            :invocation($!invocation),
            :prefix($!prefix),
            :workspace($!workspace),
            :dp-bound((%*ENV<DP_BIN> // '') ne ''),
            :dp-execute((%*ENV<DP_EXECUTE> // '').Str),
        ));
        # the whole transcript is one step away, and the screen says where
        my $verbose-invocation = $!invocation.subst(/ ^ '321 ' /, '321 --verbose ');
        $!w.say(phrase('render.then-the-whole-transcript', :$verbose-invocation)) unless $!verbose;
    }
}

sub render-receipt($w, %r, IO::Path $run-dir,
                   Str :$invocation = '', Str :$prefix = '', Str :$workspace = '',
                   Bool :$lead = True, Bool :$verbose = False) is export {
    ReceiptSaid.new(:$w, :%r, :$run-dir, :$invocation, :$prefix, :$workspace, :$lead, :$verbose).say;
}
