# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::Run::Curate;

#| Execution curation: how an agent decides what a piece of work needs.
#|
#| One implementation, here, and each agent's own configuration of it
#| (curation.v1, a file in the agent's package).  The configuration
#| names the kinds of work the agent tells apart, and for each a
#| profile: a size class of model and an effort.  It names no vendor
#| and no harness, so an agent keeps its ways when models change.
#|
#| Curation asks and explains; it decides nothing the runtime owns.  The
#| answer is a Want, which the runtime checks against what is installed,
#| what the package requires and what the budget allows (Do321::Run::Plan).
#| It grants nothing, and it never moves a limit.
#|
#| It is rules and recorded evidence, with no model call: choosing how
#| to run a job costs nothing.  Evidence is the earlier comparable runs
#| and what people said of them.  Fewer than MIN-JUDGED runs with a
#| word said of them is not evidence, and the reasons say so.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::Harness::Models;
use Do321::Run::Plan;
use Do321::Figures;
use Do321::Settings;
use Do321::Run::Curate::Words;
use Do321::Words;

constant SCHEMA-CURATION is export = 'curation.v1';

my constant DEFAULT = q:to/JSON/;
    {
      "schema": "curation.v1",
      "profiles": {
        "economy":  { "tier": "small",  "effort": "low" },
        "standard": { "tier": "medium", "effort": "medium" },
        "deep":     { "tier": "large",  "effort": "high" }
      },
      "order": ["economy", "standard", "deep"],
      "default": "standard",
      "tasks": [
        { "type": "read",   "profile": "economy",
          "words": ["explain", "summarise", "summarize", "list", "find", "describe", "show", "review", "what", "where", "which", "why", "how"] },
        { "type": "change", "profile": "standard",
          "words": ["fix", "add", "implement", "write", "update", "rename", "remove", "change", "test", "make", "build"] },
        { "type": "design", "profile": "deep",
          "words": ["design", "architect", "refactor", "migrate", "rewrite", "restructure", "plan"] }
      ],
      "maxEscalations": 1
    }
    JSON

class X::Do321::Run::Curate is Exception is export {
    has Str $.message;
}

#| What is wrong with a curation document, nothing when it is sound.
sub curation-problems(%c --> List) is export {
    my @p;
    @p.push(phrase('run.curate.the-curation-schema-must-be', schema => SCHEMA-CURATION))
        unless (%c<schema> // '') eq SCHEMA-CURATION;
    my %profiles = (%c<profiles> // {}) ~~ Associative ?? %(%c<profiles> // {}) !! %();
    @p.push(phrase('run.curate.profiles-must-name-a-profile')) unless %profiles;
    for %profiles.sort(*.key) -> $kv { @p.append(profile-problems($kv.key, $kv.value)) }
    my @order = @(%c<order> // []);
    @p.push(phrase('run.curate.order-must-list-the-profiles')) unless @order;
    for @order -> $o {
        @p.push(phrase('run.curate.the-order-names-no-such-profile', profile => $o)) unless %profiles{$o}:exists
    }
    @p.push(phrase('run.curate.the-default-names-no-such-profile', profile => %c<default> // ''))
        unless %profiles{(%c<default> // '').Str}:exists;
    for @(%c<tasks> // []).kv -> $i, $t {
        unless $t ~~ Associative { @p.push(phrase('run.curate.a-task-must-be-an-object', :$i)); next }
        my $type-is-a-short-name = ($t<type> // '') ~~ Str && ($t<type> // '') ~~ / ^ <[a..z 0..9 _ -]> ** 1..32 $ /;
        @p.push(phrase('run.curate.a-tasks-type-must-be-a-short-name', :$i)) unless $type-is-a-short-name;
        @p.push(phrase('run.curate.a-task-names-no-such-profile', :$i, profile => $t<profile> // ''))
            unless %profiles{($t<profile> // '').Str}:exists;
        @p.push(phrase('run.curate.a-task-must-list-its-words', :$i)) unless @($t<words> // []);
    }
    my $max = %c<maxEscalations> // 0;
    my $is-up-to-three = $max ~~ Int && 0 <= $max <= 3;
    @p.push(phrase('run.curate.max-escalations-must-be-up-to-three')) unless $is-up-to-three;
    for @(%c<escalateOn> // []) -> $e {
        @p.push(phrase('run.curate.not-a-reason-to-escalate', reason => $e))
            unless $e eq 'harness_failure' | 'unmet_conditions';
    }
    # Curation asks for a configuration.  It has no word for a grant or a limit.
    for <grants capabilities limits permissions network> -> $k {
        @p.push(phrase('run.curate.it-has-no-place-in-curation', key => $k)) if %c{$k}:exists;
    }
    @p.List;
}

#| What is wrong with one profile of a curation.
my sub profile-problems($name, $v --> List) {
    return (phrase('run.curate.a-profile-must-be-an-object', :$name),) unless $v ~~ Associative;
    my @p;
    @p.push(phrase('run.curate.a-profiles-tier-must-be-one-of', :$name, tiers => tiers().join(', ')))
        unless tier-rank(($v<tier> // '').Str) >= 0;
    @p.push(phrase('run.curate.a-profiles-effort-must-be-one-of', :$name, efforts => efforts().join(', ')))
        if ($v<effort> // '') ne '' and effort-rank(($v<effort> // '').Str) < 0;
    # A profile is a class and an effort and nothing else: a vendor's
    # model named here would tie the agent to it.
    @p.push(phrase('run.curate.a-profile-names-a-model', :$name)) if $v<model>:exists;
    @p.List;
}

#| The curation every agent has until its package says otherwise.
sub default-curation(--> Hash) is export { parse-json(DEFAULT) }

#| An agent's curation from the text its package ships, or the default.
sub read-curation($text --> Hash) is export {
    return default-curation() unless $text.defined;
    return default-curation() if $text.trim eq '';
    my $c = try parse-json($text);
    X::Do321::Run::Curate.new(message => phrase('run.curate.the-curation-cannot-be-used', why => $!.message)).throw
        if $!;
    X::Do321::Run::Curate.new(message => phrase('run.curate.the-curation-must-be-a-json-object')).throw
        unless $c ~~ Associative;
    my @p = curation-problems($c);
    X::Do321::Run::Curate.new(message => phrase('run.curate.the-curation-cannot-be-used', why => @p[0])).throw if @p;
    %$c;
}

#| The kind of work a request is, and how that was read: the kind a
#| person stated; else the kind whose marking word comes first in the
#| request, since a request leads with what it wants done; else none.
sub task-of(%c, Str $objective, Str $stated = '' --> List) is export {
    my @tasks = @(%c<tasks> // []);
    if $stated ne '' {
        my $kinds = @tasks.map(*<type>).join(', ');
        my $message = phrase('run.curate.no-such-kind-of-work-for-this-agent', :$stated, :$kinds);
        X::Do321::Run::Curate.new(:$message).throw unless @tasks.first({ .<type> eq $stated });
        return ($stated, 'stated', '');
    }
    my @words = $objective.lc.comb(/ <[a..z]>+ /);
    my ($best, $at, $word) = ('', Inf, '');
    for @tasks -> $t {
        my ($i, $w) = first-mark(@words, $t);
        ($best, $at, $word) = ($t<type>, $i, $w) if $i < $at;
    }
    $best ne '' ?? ($best, 'matched', $word) !! ('', 'default', '');
}

#| Where a kind of work's first marking word comes in the request, and
#| which word it is: (Inf, '') where none of its words does.
my sub first-mark(@words, $t --> List) {
    my ($at, $word) = (Inf, '');
    for @($t<words>) -> $w {
        my $i = @words.first($w.lc, :k) // next;
        ($at, $word) = ($i, $w.lc) if $i < $at;
    }
    ($at, $word);
}

#| The earlier runs a choice may rest on: the same agent doing the same
#| kind of work, and in the same place when the run has one.
sub comparable(@work, Str :$agent, Str :$task, Str :$place = '' --> List) is export {
    @work.grep({ .agent eq $agent && .task eq $task && .task ne '' && ($place eq '' || .place eq $place) }).List;
}

#| What is known of one profile from comparable runs.
sub profile-evidence(@runs, Str $profile, Str $basis --> Hash) is export {
    my @on = @runs.grep({ .profile eq $profile });
    my @judged = @on.grep({ .outcome ne '' });
    my @priced = @on.grep({ .usd.defined });
    my $usd = median(@priced.map(*.usd));
    my $secs = median(@on.map(*.seconds));
    doc('PlanEvidence',
        comparable    => @on.elems,
        judged        => @judged.elems,
        accepted      => @judged.grep({ .outcome eq 'accepted' }).elems,
        medianUsd     => ($usd // 0),
        usdRuns       => @priced.elems,
        medianSeconds => (($secs // 0).Int),
        :$basis
    );
}

#| A choice of profile as it is made: the profile in hand, and every
#| reason for it, in the order they came.
my class Choosing {
    has @.order;            # the agent's profiles, cheapest first
    has @.runs;             # the earlier runs the choice may rest on
    has Str $.basis;        # what makes those runs comparable, in words
    has $.chosen;
    has @.reasons;
    has @.overrides;        # what a person set by hand, in words

    method evidence(Str $p) { profile-evidence(@!runs, $p, $!basis) }
    method rank(Str $p) { @!order.first($p, :k) // 0 }
    method !move-to(Str $profile, Str $why) {
        @!reasons.push($why);
        $!chosen = $profile;
    }

    #| A person who named the profile made the choice.
    method take-the-profile-named(Str $profile, %profiles) {
        my $message = phrase('run.curate.no-such-profile-for-this-agent', :$profile, profiles => @!order.join(', '));
        X::Do321::Run::Curate.new(:$message).throw unless %profiles{$profile}:exists;
        $!chosen = $profile;
        @!overrides.push("profile $profile");
        @!reasons.push(phrase('run.curate.you-asked-for-the-profile', :$profile));
    }

    #| What people said of comparable runs moves the choice one step, and
    #| only when enough was said: up when most were not accepted, else
    #| down when the cheaper one was accepted four times in five.
    method step-by-what-people-said {
        my $chosen = $!chosen;
        my %e = self.evidence($chosen);
        if %e<judged> >= MIN-JUDGED and %e<accepted> * 2 < %e<judged> and self.rank($chosen) < @!order.end {
            my $up = @!order[self.rank($chosen) + 1];
            return self!move-to($up,
                phrase('run.curate.most-were-not-accepted-so-step-up',
                    not-accepted => %e<judged> - %e<accepted>, judged => %e<judged>, :$chosen, :$up));
        }
        return unless self.rank($chosen) > 0;
        my $down = @!order[self.rank($chosen) - 1];
        my %d = self.evidence($down);
        return unless %d<judged> >= MIN-JUDGED;
        return unless %d<accepted> * 5 >= %d<judged> * 4;
        self!move-to($down,
            phrase('run.curate.the-cheaper-one-was-accepted-so-step-down',
                accepted => %d<accepted>, judged => %d<judged>, :$down));
    }

    #| The budget: step down while comparable runs say this costs more
    #| than the job may spend.  With no priced runs nothing is assumed.
    method step-down-to-the-budget($max-usd) {
        return unless $max-usd > 0;
        while self.rank($!chosen) > 0 {
            my $chosen = $!chosen;
            my %e = self.evidence($chosen);
            last unless %e<usdRuns> >= MIN-JUDGED;
            last unless %e<medianUsd> > $max-usd;
            my $down = @!order[self.rank($chosen) - 1];
            self!move-to($down, it-costs-more-than-the-limit($chosen, %e<medianUsd>, $max-usd, $down));
        }
    }

    #| What the choice rests on, said once: a step may already have given
    #| this count as its reason.
    method say-what-it-rests-on(%ev) {
        my $chosen = $!chosen;
        return if @!reasons.first(*.contains(phrase('run.curate.comparable-runs-on-it-were', profile => $chosen)));
        @!reasons.push(what-comparable-runs-say(%ev, $chosen));
    }

    #| What the comparable runs on the chosen profile say, in words.
    my sub what-comparable-runs-say(%ev, Str $chosen --> Str) {
        if %ev<judged> >= MIN-JUDGED {
            return phrase('run.curate.so-many-comparable-runs-were-accepted',
                accepted => %ev<accepted>, judged => %ev<judged>, :$chosen);
        }
        return phrase('run.curate.no-comparable-run-yet', :$chosen) unless %ev<comparable> > 0;
        too-few-comparable-runs-to-weigh(%ev<comparable>, %ev<judged>, $chosen);
    }
}

#| Why the agent's usual profile for this work is where the choice starts.
my sub why-the-usual(Str $from, Str $type, Str $word, $usual --> Str) {
    return phrase('run.curate.you-said-what-work-this-is', :$type, :$usual) if $from eq 'stated';
    return phrase('run.curate.the-request-reads-as-such-work', :$type, :$word, :$usual) if $from eq 'matched';
    phrase('run.curate.the-request-names-no-kind-of-work', :$usual);
}

#| What makes an earlier run comparable, in words.
my sub comparable-basis(Str $type, Str $place --> Str) {
    $type eq '' ?? phrase('run.curate.no-earlier-run-is-comparable')
        !! phrase('run.curate.the-same-agent-on-such-work', :$type)
            ~ ($place ne '' ?? phrase('run.curate.in-the-same-place', place => $place.IO.basename) !! '');
}

#| Choose what to ask the runtime for.
#|   %c         the agent's curation
#|   objective  the request
#|   task       the kind of work a person stated, or ''
#|   profile    a profile a person named, or ''
#|   model      a model a person named, or ''
#|   effort     an effort a person named, or ''
#|   max-usd    the spend limit of the job, 0 when there is none
#|   work       earlier runs (Do321::Learn::Work), for evidence
sub curate(%c, Str :$objective = '', Str :$task = '', Str :$profile = '', Str :$model = '', Str :$effort = '',
           :$max-usd = 0, :@work, Str :$agent = '', Str :$place = '', :@skills --> Want) is export {
    my %profiles = %(%c<profiles>);
    my @order = @(%c<order> // []);
    my ($type, $from, $word) = task-of(%c, $objective, $task);
    my $rule = @(%c<tasks> // []).first({ .<type> eq $type });
    my $usual = $rule.defined ?? $rule<profile> !! %c<default>;
    my $choice = Choosing.new(:@order,
        chosen  => $usual,
        basis   => comparable-basis($type, $place),
        runs    => comparable(@work, :$agent, task => $type, :$place),
        reasons => [ why-the-usual($from, $type, $word, $usual), ]);
    if $profile ne '' { $choice.take-the-profile-named($profile, %profiles) }
    else {
        $choice.step-by-what-people-said;
        $choice.step-down-to-the-budget($max-usd);
    }
    my $chosen = $choice.chosen;
    my %ev = $choice.evidence($chosen);
    $choice.say-what-it-rests-on(%ev);

    my $ask-effort = (%profiles{$chosen}<effort> // '').Str;
    if $effort ne '' {
        unless effort-rank($effort) >= 0 {
            X::Do321::Run::Curate.new(message => phrase('run.curate.the-effort-must-be-one-of',
                efforts => efforts().join(', '))).throw;
        }
        $ask-effort = $effort;
        $choice.overrides.push("effort $effort");
    }
    $choice.overrides.push("model $model") if $model ne '';
    # A person who named the model made the choice: nothing climbs past it.
    my @ladder = $model ne '' ?? () !! ladder-above(@order, %profiles, $choice.rank($chosen));
    Want.new(
        task            => $type,
        task-from       => $from,
        profile         => $chosen,
        tier            => %profiles{$chosen}<tier>,
        effort          => $ask-effort,
        :@ladder,
        max-escalations => ($model ne '' ?? 0 !! (%c<maxEscalations> // 0)),
        :$model,
        reasons         => $choice.reasons,
        overrides       => $choice.overrides,
        :@skills,
        evidence        => %ev,
        escalate-on     => (@(%c<escalateOn> // []) ?? @(%c<escalateOn> // []).map(*.Str).List !! ('harness_failure',))
    );
}

#| The profiles above the chosen one, cheapest first: the steps a run may climb.
my sub ladder-above(@order, %profiles, Int $rank) {
    @order[($rank + 1) .. *].map({ %(
        profile => $_,
        tier    => %profiles{$_}<tier>,
        effort  => (%profiles{$_}<effort> // '')
    ) });
}
