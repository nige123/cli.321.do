# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Package;

#| A person's words made into a work package: `321 AGENT REQUEST` and its
#| flags become the same document a work system would issue.

use Data::Native;
use Do321::Protocol::Shape;
use Do321::Protocol;
use Do321::Trust;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Operations::Dossier;
use Do321::Operations::Address;
use Do321::Operations::Resolve;
use Do321::Registry;
use Do321::Run::Resources;
use Do321::Skill::Promote;
use Do321::CLI::Env;
use Do321::CLI::Workspace;
use Do321::CLI::Commands;
use Do321::CLI::Package::Words;
use Do321::Words;

#| A standalone WorkPackage as it is made from what a person typed: each
#| method adds one part, or refuses the run with the reason before
#| anything starts.  Nothing here adds a grant or moves a limit beyond
#| what the package, the person and local policy each allow.
my class PackageInTheMaking {
    has Config $.cfg;
    has Loaded $.agent;
    has Global $.g;
    has Str $.request;
    has Str $.workspace;
    has Str $.kind;
    has IO::Path $.home;
    has Bool $.learn;
    has Str $.harness;
    has %!m;                    #= the agent's manifest
    has @!optional;
    has @!grants;
    has %!wp;
    has @!skills;
    has @!carried;              #= the providers what the package carries may go to
    has Bool $!narrowed = False;
    has Str $!place = '';
    has @!lesson-ids;
    has @!eligible-ids;         #= the lessons that were for this work, told or past the cap
    has %!dossier;
    has Str $!step-place = '';

    method build(--> Hash) {
        self.take-the-grants;
        self.hold-the-grants-to-the-ceiling;
        self.begin-the-package;
        self.attach-the-files;
        self.name-the-resources;
        self.gather-the-skills;
        self.keep-the-skills-that-may-go-here;
        self.keep-the-skills-it-holds-the-needs-of;
        self.narrow-to-where-the-skills-may-go;
        self.pin-the-skills;
        self.tell-what-is-known;
        self.say-where-its-words-may-go;
        self.tell-the-step;
        self.name-the-output-schema;
        self.name-the-team;
        self.check-it;
        self.write-down-what-it-was-told;
        %!wp;
    }

    #| Refuse the run, with the reason, before anything starts.
    method !refuse($why) { X::Do321::Usage.new(message => $why).throw }

    #| The agent as a refusal names it.
    method !its-name { %!m<displayName> // $!agent.id }

    #| What the package holds so far and what else it may be given, as a refusal says it.
    method !what-it-may-be-given(--> Str) {
        phrase('loading.what-it-holds-and-may-be-given',
            grants => @!grants.join(', '), optional => @!optional.join(', '))
    }

    method take-the-grants {
        %!m = $!agent.manifest;
        @!optional = @(%!m<capabilities><optional> // []);
        @!grants = @(%!m<capabilities><required> // []);
        for $!g.grant -> $c {
            self!refuse(phrase('loading.the-package-does-not-list-it-as-optional',
                :$c, may-be-given => self!what-it-may-be-given))
                unless is-in($c, @!optional);
            @!grants.push($c);
        }
        # what a slash command requires: held already, granted where the
        # package allows it, refused otherwise; the command adds nothing
        for $!g.wants -> $c {
            next if is-in($c, @!grants);
            self!refuse(phrase('loading.the-command-requires-what-it-may-not-be-given',
                :$c, agent => self!its-name, may-be-given => self!what-it-may-be-given))
                unless is-in($c, @!optional);
            @!grants.push($c);
        }
    }

    method hold-the-grants-to-the-ceiling {
        my $ceiling = $!cfg.policy<capabilityCeiling> // return;
        for @!grants -> $c {
            self!refuse(phrase('loading.local-policy-does-not-allow', :$c, trust-file => $!cfg.path))
                unless is-in($c, @$ceiling);
        }
    }

    method begin-the-package {
        my $placement = $!g.placement ne '' ?? $!g.placement !! PLACEMENT-CLIENT;
        my %limits = load('Limits', $!cfg.policy<limits>);
        # Network authority is separate and explicit: shell.run does not imply
        # it.  The person states it with --network, or local policy does;
        # otherwise the default provider_only stands.
        if $!g.network ne '' {
            self!refuse(phrase('loading.network-must-be-one-of-three'))
                unless is-in($!g.network, [NETWORK-NONE, NETWORK-PROVIDER-ONLY, NETWORK-OPEN]);
            %limits<network> = $!g.network;
        }
        my $user = %*ENV<USER> // '';
        my $host = (try qx{hostname}.trim) // '';
        %!wp = doc('WorkPackage',
            schema       => SCHEMA-WORK-PACKAGE,
            packageId    => new-ulid(),
            issuer       => {
                kind => 'local',
                id   => "$user@$host",
            },
            issuedAt     => now-stamp(),
            agent        => {
                id      => $!agent.id,
                version => %!m<version>,
                digest  => $!agent.digest,
            },
            placement    => $placement,
            workspace    => {
                kind      => $!kind,
                path      => $!workspace,
                ownership => 'caller',
            },
            objective    => $!request,
            completion   => { conditions => [ |$!g.done ] },
            capabilities => {
                granted => [ |@!grants ],
                limits  => %limits,
            },
        );
    }

    method attach-the-files {
        my @attachments;
        for $!g.attach -> $a {
            my $abs = $a.IO.absolute.IO;
            my $b = try $abs.slurp(:bin);
            self!refuse("--attach $a: {$!.message}") if $!;
            @attachments.push(doc('Attachment',
                name   => $abs.basename,
                sha256 => sha256-hex($b),
                uri    => 'file://' ~ $abs.Str,
            ));
        }
        %!wp<context><attachments> = @attachments if @attachments;
    }

    # The resources this task is given, and no others: each named as the
    # machine knows it, to read unless it is said to be changed.  The
    # package carries the name and the address; where it is stays here.
    method name-the-resources {
        return unless $!g.with;
        my @known = resources($!home);
        my @refs;
        @refs.push(self!the-resource-given($_, @known, @refs)) for $!g.with;
        %!wp<resources> = @refs;
    }

    #| One --with NAME or NAME:write, as the package names it; refused
    #| where it is not known here, or may not be given as asked.
    method !the-resource-given($w, @known, @refs) {
        my ($name, $access) = $w.contains(':')
            ?? ($w.substr(0, $w.rindex(':')), $w.substr($w.rindex(':') + 1))
            !! ($w, ACCESS-READ);
        self!refuse(phrase('loading.a-resource-is-given-to-read-or-to-write', :$w, :$name))
            unless $access eq ACCESS-READ | ACCESS-WRITE;
        my $hit = @known.first({ .<name> eq $name });
        self!refuse(phrase('loading.no-resource-here-is-called', :$name)) without $hit;
        my $may-change-files = @!grants.first({ $_ eq CAP-REPO-WRITE | CAP-FILES-WRITE | CAP-SHELL-RUN }).defined;
        self!refuse(phrase('loading.it-is-granted-nothing-that-changes-files', :$name, agent => self!its-name))
            if $access eq ACCESS-WRITE and not $may-change-files;
        self!refuse(phrase('loading.the-resource-is-said-twice', :$name)) if @refs.first({ .<name> eq $name });
        doc('ResourceRef', :$name, :$access, |(($hit<url> // '') ne '' ?? (url => $hit<url>.Str) !! ()));
    }

    # The skills this run is given: those named for it, and those this
    # person marked for every run they start.  Each is words in the
    # package, checked against the digest it was installed with, and no
    # grant.
    method gather-the-skills {
        @!skills = (|$!g.skill, |always-skills($!home)).unique;
    }

    # A skill confidential to a scope goes only where that scope does.
    # One named for this run is refused with the reason; one marked for
    # every run is left out here, since the mark was not made for this place.
    method keep-the-skills-that-may-go-here {
        my $here = place-of($!workspace);
        my @kept;
        for @!skills -> $id {
            my $why = skill-scope-refusal(installed-skill($!home, $id), $here, $!cfg.policy // {});
            @kept.push($id) if $why eq '';
            self!refuse("--skill $id: $why") if $why ne '' and $id eq any($!g.skill);
        }
        @!skills = @kept;
    }

    # A skill is given only to a run that holds what it requires.  It
    # is never given without it to do what it can: one named for this
    # run is refused with the reason, and one marked for every run is
    # left out, since the mark was not made for this agent.
    method keep-the-skills-it-holds-the-needs-of {
        my @kept;
        for @!skills -> $id {
            my $needs = skill-needs(installed-skill($!home, $id), skill-text($!home, $id));
            my $why = skill-needs-refusal($id, $needs, @(%!wp<capabilities><granted> // []), capabilities());
            @kept.push($id) if $why eq '';
            next if $why eq '';
            next unless $id eq any($!g.skill);
            my $how = $why.contains('not granted')
                ?? phrase('loading.an-agent-that-lists-it-takes-it-with-grant')
                !! '';
            self!refuse("--skill $id: $why" ~ $how);
        }
        @!skills = @kept;
    }

    # where a confidential skill's words may go, the package says
    method narrow-to-where-the-skills-may-go {
        for @!skills -> $id {
            my $p = skill-providers(installed-skill($!home, $id), $!cfg.policy // {});
            next without $p;
            self!narrow-the-carried-to(@$p);
        }
    }

    #| Where what the package carries may go: only to the providers every
    #| narrowing so far allows.
    method !narrow-the-carried-to(@providers) {
        @!carried = $!narrowed ?? @!carried.grep({ $_ ∈ @providers }) !! @providers;
        $!narrowed = True;
    }

    method pin-the-skills {
        return unless @!skills;
        # Each skill is pinned in the package: which release, exactly.  The
        # run is handed it a part at a time where its harness can be, and
        # whole where it cannot; the receipt says which.
        %!wp<skills> = @!skills.map(-> $id {
            my $why = skill-unusable($!home, $id);
            self!refuse($why) if $why;
            my $m = installed-skill($!home, $id);
            doc('PackageSkill',
                :$id,
                version      => $m<version>.Str,
                bundleDigest => $m<bundleDigest>.Str,
                why          => ($id eq any($!g.skill) ?? 'named' !! 'always'),
            );
        }).eager.List;      # now: a skill that cannot be used is refused here, in words, not later in a crash
    }

    # What is already known: the lessons of the repository this run works
    # in, and of no other place.  They go in as known things, beside the
    # task and under it; nothing here adds a grant or moves a limit.
    method tell-what-is-known {
        $!place = place-of($!workspace);
        return unless $!learn;
        my $lessons = LessonsForWork.new(
            place  => $!place,
            work   => self!the-work-as-a-lesson-asks-of-it,
            policy => ($!cfg.policy // {}),
        );
        my @told = $lessons.told;
        %!wp<context><lines> = [ |@told.map(*.as-a-run-is-told) ] if @told;
        @!lesson-ids = @told.map(*.id);
        @!eligible-ids = $lessons.for-this-work.map(*.id);
        my $only = $lessons.providers-they-may-go-to;
        self!narrow-the-carried-to(@$only) with $only;
    }

    #| This work as a lesson asks of it: who does it and with what, the
    #| operation its step belongs to, the harness asked for, and the files
    #| the request names.
    method !the-work-as-a-lesson-asks-of-it(--> WorkAsked) {
        WorkAsked.new(
            agent     => $!agent.id,
            skills    => self!the-skills-by-name,
            operation => self!the-operation-of-its-step,
            harness   => $!harness,
            paths     => paths-named-in($!request, $!workspace),
        );
    }

    #| The operation the step it acts on belongs to, '' where it acts on none.
    method !the-operation-of-its-step(--> Str) {
        return '' if $!g.step eq '';
        my %named = (try resolve($!place, $!g.step)) // %();
        operation-of-a-step((%named<address> // $!g.step).Str);
    }

    #| Every skill this run has, by the names a lesson may give it: the
    #| agent's own by the name before their last part, and those given to
    #| this run both whole and by their last part.
    method !the-skills-by-name(--> List) {
        my @its-own = @(%!m<skills> // []).grep(Str).map({ my @p = .split('/'); @p > 1 ?? @p[*-2] !! @p[0] });
        (|@its-own, |@!skills, |@!skills.map(*.split('/').tail)).List;
    }

    method say-where-its-words-may-go {
        %!wp<context><providers> = [ |@!carried.unique.sort ] if $!narrowed;
    }

    # The step this run acts on: its dossier, compiled now and not before,
    # goes in as more of what is already known, and the run is asked to end
    # with a report.  It grants nothing and moves no limit.
    method tell-the-step {
        self!refuse(phrase('loading.recall-needs-a-step')) if $!g.step eq '' and $!g.recall;
        return if $!g.step eq '';
        # an agent that touches no files acts on a step of the place it was asked in
        $!step-place = $!place || place-of(resolve-workspace($!g.workspace)[0]);
        self!refuse(phrase('loading.a-step-needs-a-repository', step => $!g.step))
            if $!step-place eq '';
        %!dossier = compile-dossier($!step-place, $!g.step, named => $!g.recall.List);
        self!refuse("--step {$!g.step}: {%!dossier<error>}") if %!dossier<error>;
        my $a-problem-that-stops-it = %!dossier<manifest><problems>.first({
            not .contains('has left no report yet') and not .contains('over the budget')
        });
        self!refuse("--recall: {%!dossier<manifest><problems>.join('; ')}") if $a-problem-that-stops-it;
        %!wp<context><lines> = [ |@(%!wp<context><lines> // []), |%!dossier<lines> ];
        my $told-before = (%!wp<instructions> // '') ne '' ?? "{%!wp<instructions>}\n\n" !! '';
        %!wp<instructions> = $told-before ~ %!dossier<instruction>;
    }

    # An output schema the package itself names for this kind of work: the
    # run answers in that shape.  Only a file the package lists is used.
    method name-the-output-schema {
        return if $!g.schema eq '';
        my %by = (%!m<outputSchemas> // {})<byProcedure> // {};
        self!refuse(it-names-no-such-output-schema($!agent.id, $!g.schema, %by.keys.sort))
            unless %by{$!g.schema}:exists;
        %!wp<outputSchema> = ~%by{$!g.schema};
    }

    # An agent that delegates is given what it may hand on and to whom:
    # what this person could give each agent by asking it directly, and
    # no more (team-of).  Its own grants are unchanged.
    method name-the-team {
        return unless %!m<delegates> ~~ Associative;
        my ($team, $delegable) = team-of($!cfg, $!agent.id);
        %!wp<capabilities><delegable> = [ |@$delegable ];
        %!wp<context><team> = [ |@$team ];
    }

    method check-it {
        my $ps = validate-work-package(%!wp);
        self!refuse($ps.Str) if $ps;
    }

    method write-down-what-it-was-told {
        return unless $!learn;
        stage-dossier($!step-place, %!wp<packageId>, %!dossier, :home($!home)) if %!dossier;
        # What a run was told is relied on afterwards (a project's pins are
        # checked against its skills), so that is written or the run does
        # not start.  Where it worked, alone, is a note: a home that
        # cannot take it leaves the place unknown and the run as it was.
        if @!lesson-ids or @!skills {
            record-applied($!home, %!wp<packageId>,
                agent   => $!agent.id,
                :place($!place),
                :harness($!harness),
                lessons  => @!lesson-ids,
                skills   => @!skills,
                eligible => @!eligible-ids,
            )
        }
        else {
            try record-applied($!home, %!wp<packageId>, agent => $!agent.id, :place($!place), :harness($!harness))
        }
    }
}

#| A standalone WorkPackage.  Grants are the package's required set plus
#| explicitly requested optional ones, all inside the policy ceiling;
#| anything outside is refused up front with the reason.
sub build-package(Config $cfg, Loaded $agent, Global $g, Str $request, Str $workspace, Str $kind,
                  IO::Path :$home = (%*ENV<DO_321_HOME> ?? %*ENV<DO_321_HOME>.IO !! $*HOME.add('.321')),
                  Bool :$learn = True,
                  Str :$harness = $g.adapter
                  --> Hash) is export {
    PackageInTheMaking.new(:$cfg, :$agent, :$g, :$request, :$workspace, :$kind, :$home, :$learn, :$harness).build;
}

#| The agents a delegating agent may hand work to, and what they may be
#| given: each configured agent but those that delegate themselves (one
#| level, never a chain), and of those only the ones whose required
#| capabilities local policy allows, so that what it may hand on is what
#| this person could grant by asking each agent directly.  Returns
#| (team, delegable).
sub team-of(Config $cfg, $self-id --> List) is export {
    my $ceiling = ($cfg.policy // {})<capabilityCeiling>;
    my (@team, @caps);
    for $cfg.configured -> $r {
        next if $r.id.Str eq $self-id.Str;
        my $a = try load-resolved($cfg.resolve($r.alias ne '' ?? $r.alias !! $r.id.Str));
        next without $a;
        my %m = $a.manifest;
        next if %m<delegates> ~~ Associative;
        my @need = @((%m<capabilities> // {})<required> // []);
        next if $ceiling.defined and @need.first({ !is-in($_, @$ceiling) }).defined;
        my $identity = %m<identity> // {};
        @team.push(%(
            agent => ($r.alias ne '' ?? $r.alias !! $r.id.Str),
            role  => ($identity<byline> // $identity<role> // '').Str,
            needs => [ |@need ],
        ));
        @caps.append(@need);
    }
    (@team.List, @caps.unique.List);
}
