# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Skills;

#| `321 skills`.

use Do321::JSON;
use Do321::Protocol::Shape;
use Do321::CLI::Wire;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::Registry;
use Do321::Skill::Promote;
use Do321::CLI::Upgrade;
use Do321::CLI::Env;
use Do321::CLI::Learnt;
use Do321::CLI::Command::Registry;
use Do321::CLI::Command::Skills::Words;
use Do321::Settings;
use Do321::Words;

#| `321 skills`, asked once: the words after the verb, the form to answer
#| in, and a method for each thing it can be asked.
my class SkillsCommand {
    has Env $.env;
    has Global $.g;
    has IO::Path $.home;
    has @.a;                 # the words after the verb
    has Bool $.json;
    has Str $.version;       # --version, for install
    has $!w;

    submethod TWEAK { $!w = $!env.stdout }

    method answer(Str $sub --> Int) {
        given $sub {
            when 'list'      { self.list-the-skills-here }
            when 'available' { self.list-what-the-registry-offers }
            when 'install'   { self.install-one }
            when 'show' | 'rollback' | 'remove' { self.with-one-that-is-here($sub) }
            when 'make'      { self.make-one }
            when 'draft'     { self.draft-one-for-an-agent }
            when 'always'    { self.give-one-always }
            when 'publish'   { self.publish-one }
            when 'check'     { self.check-one }
            when 'export'    { self.export-one }
            default {
                return usage-error($!env, 'skills', phrase('skills.not-a-skills-word', word => $sub));
            }
        }
    }

    method fail-line(Str $m, Str $advice, Str $cmd --> Int) {
        $!env.stderr.say("321: $m");
        $!env.stderr.say(next-text($advice, $cmd));
        EXIT-FAILED;
    }

    #| What a skill asks of the run it is given to; it grants none of it.
    method asks(%m --> Str) {
        return phrase('skills.asks-nothing-more') unless @(%m<requires> // []);
        phrase('skills.asks-for-these', requires => (@(%m<requires> // [])).join(', '));
    }

    #| Where a skill's words are kept, written as a person would type it.
    method where-its-words-are(%m --> Str) {
        skill-dir($!home, %m<id>).add('SKILL.md').Str.subst(($*HOME // '').Str, '~');
    }

    method list-the-skills-here(--> Int) {
        my @s = installed-skills($!home);
        if $!json {
            my @skills = @s.map({ %( |$_, news => skill-news($!home, $_) ) });
            $!w.say(encode-json(%( skills => [ @skills ] )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line(.<id>, .<version>, .<digest>, .<source>, skill-news($!home, $_),
                (.<always> ?? 'always' !! ''))) for @s;
            return 0;
        }
        my @always = @s.grep({ so .<always> });
        my $every-run = @always ?? phrase('skills.given-to-every-run', skills => @always.elems) !! '';
        my @l = header('skills', @s
            ?? phrase('skills.skills-here', n => @s.elems) ~ $every-run
            !! phrase('skills.no-skills-here-yet')), '';
        for @s -> %m { @l.push: self.line-of-a-skill-here(%m) }
        @l.push: '' if @s;
        @l.push: @s
            ?? next-text(phrase('skills.give-one-to-a-run'), phrase('skills.a-run-with-the-skill', id => @s[0]<id>))
            !! next-text(phrase('skills.see-what-the-registry-offers'), '321 skills available');
        learn-say($!env, @l);
        return 0;
    }

    #| One skill here: its id, version and what it is for, and whether every
    #| run is given it or something new is waiting for it.
    method line-of-a-skill-here(%m --> Str) {
        my @notes = (%m<always> ?? phrase('skills.given-always') !! '', skill-news($!home, %m)).grep(* ne '');
        sprintf('  %-28s v%-5s %s', %m<id>, %m<version>, %m<description>.substr(0, 40))
            ~ (@notes ?? "   ({@notes.join('; ')})" !! '');
    }

    method list-what-the-registry-offers(--> Int) {
        my %st = registry-state($!home);
        my @s = registry-skills($!home);
        my %here = installed-skills($!home).map({ .<id> => .<version> });
        if $!json {
            my @skills = @s.map({ %( $_.grep({ .key ne 'instructions' }) ) });
            $!w.say(encode-json(%(
                syncedAt => (%st<syncedAt> // Nil),
                url      => registry-url($!home),
                skills   => [ @skills ],
            )));
            return 0;
        }
        if $!g.brief {
            $!w.say(brief-line(.<id>, .<version>, (.<sharing> // ''), (%here{.<id>} // ''), (.<description> // '')))
                for @s;
            return 0;
        }
        if (%st<syncedAt> // '') eq '' {
            learn-say($!env, [header('skills available', phrase('skills.the-registry-is-not-read-yet')), '',
                next-text(phrase('skills.read-what-you-may-see'), '321 registry sync')]);
            return 0;
        }
        my $offered = phrase('skills.offered-as-the-registry-was', n => @s.elems, age => age-text(%st<syncedAt>));
        my @l = header('skills available', $offered), '';
        for @s -> %r { @l.push: self.line-of-a-skill-offered(%r, %here) }
        @l.push: '' if @s;
        @l.push: @s
            ?? next-text(phrase('skills.install-one-by-name'), "321 skills install {@s[0]<id>}")
            !! next-text(phrase('skills.read-the-registry-again'), '321 registry sync');
        learn-say($!env, @l);
        return 0;
    }

    #| One skill the registry offers: its id, version, who sees it and what
    #| it is for, and whether it is here already.
    method line-of-a-skill-offered(%r, %here --> Str) {
        my $mark = self.whether-it-is-here(%r, %here);
        sprintf('  %-28s v%-5s %-8s %s',
            %r<id>, (%r<version> // ''), (%r<sharing> // ''), (%r<description> // '').substr(0, 36))
            ~ ($mark ne '' ?? "   ($mark)" !! '');
    }

    #| Whether a skill the registry offers is here: not at all, at that
    #| version, or at another.
    method whether-it-is-here(%r, %here --> Str) {
        return '' unless (%here{%r<id>}:exists);
        return phrase('skills.already-here') if %here{%r<id>} eq (%r<version> // '').Str;
        phrase('skills.here-at-version', version => %here{%r<id>});
    }

    method install-one(--> Int) {
        return usage-error($!env, 'skills', phrase('skills.say-which-skill-to', verb => 'install')) unless @!a;
        my ($m, $what) = try install-skill($!home, @!a[0], :version($!version));
        return self.fail-line($!.message, phrase('skills.see-what-the-registry-offers'), '321 skills available') if $!;
        my %m = $m.Hash;
        if $!json { $!w.say(encode-json(%( |%m, result => $what ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, %m<version>, $what, %m<digest>)); return 0 }
        my @kept = @(%m<previous> // []) && $what eq 'updated'
            ?? row-lines('kept:',
                phrase('skills.kept-the-version-it-replaced', version => @(%m<previous> // []).tail, id => %m<id>))
            !! ();
        learn-say($!env, [header('skills install', "{%m<id>} $what"), '',
            |row-lines('skill:', phrase('skills.skill-at-version', id => %m<id>, version => %m<version>)),
            |row-lines('from:', %m<source>),
            |row-lines('checked:',
                phrase('skills.its-text-matches-the-digest', digest-start => %m<digest>.substr(0, 19))),
            |@kept,
            |row-lines(phrase('skills.it-asks-for'), self.asks(%m)), '',
            next-text(phrase('skills.give-a-skill-to-a-run'), phrase('skills.a-run-with-the-skill', id => %m<id>))]);
        return 0;
    }

    #| Show, rollback and remove each speak of a skill that is here.
    method with-one-that-is-here(Str $sub --> Int) {
        return usage-error($!env, 'skills', phrase('skills.say-which-skill-to', verb => $sub)) unless @!a;
        my $have = installed-skill($!home, @!a[0]);
        return self.fail-line(phrase('skills.not-installed-here', id => @!a[0]),
            phrase('skills.see-what-is-here'), '321 skills') without $have;
        my %m = $have.Hash;
        given $sub {
            when 'show'     { self.show-one(%m) }
            when 'rollback' { self.roll-one-back(%m) }
            when 'remove'   { self.remove-one(%m) }
        }
    }

    method show-one(%m --> Int) {
        my $news = skill-news($!home, %m);
        if $!json { $!w.say(encode-json(%( |%m, news => $news ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, %m<version>, %m<digest>, %m<source>, %m<installedAt>)); return 0 }
        learn-say($!env, [header('skills show', %m<id>), '',
            |self.rows-on-a-skill-here(%m, $news), '',
            next-text(phrase('skills.read-its-words'), self.where-its-words-are(%m))]);
        return 0;
    }

    #| A skill here: its version and any news of it, what it is, where it
    #| came from, its digest and harnesses, what it asks for, and the
    #| versions kept.
    method rows-on-a-skill-here(%m, $news --> List) {
        my $harnesses = @(%m<harnesses> // [])
            ?? phrase('skills.harnesses-its-publisher-names', harnesses => (@(%m<harnesses> // [])).join(', '))
            !! phrase('skills.harnesses-not-stated');
        my $kept = @(%m<previous> // [])
            ?? phrase('skills.earlier-versions-kept', versions => (@(%m<previous> // [])).join(', '))
            !! phrase('skills.no-earlier-version');
        (
            |row-lines('skill:', phrase('skills.skill-at-version', id => %m<id>, version => %m<version>) ~ ($news ne ''
                ?? "; $news"
                !! '')),
            |row-lines('what:', %m<description> ~ (%m<purpose> ne '' ?? " {%m<purpose>}" !! '')),
            |row-lines('from:', self.where-it-came-from(%m)),
            |row-lines('digest:', %m<digest>),
            |row-lines('harnesses:', $harnesses),
            |row-lines(phrase('skills.it-asks-for'), self.asks(%m)),
            |row-lines('kept:', $kept),
        );
    }

    #| Where a skill came from: its source and when it was installed, who
    #| made it, and what it was adopted from.
    method where-it-came-from(%m --> Str) {
        my %p = %m<provenance> ~~ Associative ?? %m<provenance>.Hash !! {};
        my $made-by = (%p<createdBy> // '') ne '' ?? phrase('skills.made-by-its-maker', who => %p<createdBy>) !! '';
        my $adopted = %p<adoptedFrom> ~~ Associative
            ?? phrase('skills.adopted-from-another', id => %p<adoptedFrom><id>, version => %p<adoptedFrom><version>)
            !! '';
        phrase('skills.from-and-when-installed', source => %m<source>, age => age-text(%m<installedAt>))
            ~ $made-by ~ $adopted;
    }

    method roll-one-back(%m --> Int) {
        my $n = try rollback-skill($!home, %m<id>);
        return self.fail-line($!.message, phrase('skills.see-what-is-kept'), "321 skills show {%m<id>}") if $!;
        if $!json { $!w.say(encode-json($n)); return 0 }
        if $!g.brief { $!w.say(brief-line($n<id>, $n<version>, 'rolled back', $n<digest>)); return 0 }
        learn-say($!env, [header('skills rollback', $n<id>), '',
            |row-lines('now:', phrase('skills.now-the-copy-this-machine-kept', version => $n<version>)),
            |row-lines('was:', phrase('skills.was-and-is-kept-too', version => $n<rolledBackFrom>)), '',
            next-text(phrase('skills.see-it'), "321 skills show {$n<id>}")]);
        return 0;
    }

    method remove-one(%m --> Int) {
        remove-skill($!home, %m<id>);
        if $!json { $!w.say(encode-json(%( id => %m<id>, removed => True ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, 'removed')); return 0 }
        learn-say($!env, [header('skills remove', %m<id>), '',
            |row-lines('removed:', phrase('skills.removed-with-its-earlier-versions', id => %m<id>)), '',
            next-text(phrase('skills.see-which-skills-are-left'), '321 skills')]);
        return 0;
    }

    method make-one(--> Int) {
        # a skill of this person's own: the words of a file they wrote,
        # or the kept lessons of the repository they are in, under a name
        my $describe = self.take-the-word-after('--describe') // '';
        my $from = self.take-the-word-after('--from');
        return usage-error($!env, 'skills', phrase('skills.from-takes-the-file-you-wrote'))
            if $from.defined and $from eq '';
        $from //= '';
        my @sharing = <private shared>.grep({ @!a.first("--$_", :k).defined });
        if @sharing > 1 {
            return usage-error($!env, 'skills', phrase('skills.private-or-shared-not-both'));
        }
        my $sharing = @sharing[0] // '';
        @!a.splice(@!a.first("--$sharing", :k), 1) if $sharing ne '';
        if $sharing ne '' and $from ne '' {
            return usage-error($!env, 'skills', phrase('skills.sharing-is-for-a-skill-of-lessons', :$sharing));
        }
        my %policy = (try trust-of($!env).policy) // %();
        my $says-too-little = @!a < ($from eq '' ?? 2 !! 1);
        my $says-too-much = $from ne '' && @!a > 1;
        if $says-too-little or $says-too-much {
            return usage-error($!env, 'skills', phrase('skills.say-its-name-and-what-makes-it'));
        }
        my ($m, $what) = try {
            $from ne ''
                ?? skill-from-file($!home, @!a[0], $from.IO)
                !! skill-from-lessons($!home, place-here($!g), @!a[0], @!a[1 .. *],
                    description => $describe, :%policy, :$sharing, by => who-am-i())
        };
        if $! and $from ne '' {
            return self.fail-line($!.message,
                phrase('skills.see-the-open-skill-format'), 'agentskills.io/specification');
        }
        return self.fail-line($!.message, phrase('skills.see-the-lessons-and-their-states'), '321 lessons') if $!;
        my %m = $m.Hash;
        if $!json { $!w.say(encode-json(%( |%m, result => $what ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, %m<version>, $what, %m<digest>)); return 0 }
        self.say-the-skill-made(%m, $what, $from);
    }

    #| The word after a flag, taken from the words with the flag itself;
    #| Nil where the flag was not given.
    method take-the-word-after(Str $flag) {
        my $i = @!a.first($flag, :k) // return Nil;
        my $word = (@!a[$i + 1] // '').Str;
        @!a.splice($i, 2);
        $word;
    }

    #| A skill made here: what it is made of, who it is for, where its
    #| words are, and how to give it to every run.
    method say-the-skill-made(%m, $what, Str $from --> Int) {
        my $confidential = (%m<provenance> // {})<confidential>;
        learn-say($!env, [header('skills make', "{%m<id>} $what"), '',
            |row-lines('skill:', phrase('skills.yours-on-this-machine', id => %m<id>, version => %m<version>)),
            |row-lines('made of:', self.what-it-is-made-of(%m, $from)),
            |row-lines('what:', %m<description>),
            |self.rows-on-who-it-is-for(%m, $from),
            |row-lines('its words:', self.where-its-words-are(%m)),
            |row-lines('use it:', phrase('skills.how-to-use-it-on-a-run', id => %m<id>)), '',
            ($confidential
                ?? next-text(phrase('skills.give-it-to-every-run-where-allowed'), "321 skills always {%m<id>}")
                !! next-text(phrase('skills.give-it-to-every-run-anywhere'), "321 skills always {%m<id>}"))]);
        return 0;
    }

    #| What a skill made here is made of: the file its maker wrote, or the
    #| kept lessons of this repository, which stay where they are.
    method what-it-is-made-of(%m, Str $from --> Str) {
        return phrase('skills.made-of-the-words-of', file => $from) if $from ne '';
        my @from = @((%m<provenance> // {})<lessons> // []);
        made-of-kept-lessons(@from, place-name(place-here($!g)));
    }

    #| Who a skill made here is for: the place its confidential lessons
    #| belong to, or its maker anywhere; nothing is said of a file.
    method rows-on-who-it-is-for(%m, Str $from --> List) {
        if (%m<provenance> // {})<confidential> {
            return row-lines(phrase('skills.who-it-is-for'),
                phrase('skills.confidential-to-its-owner', owner => (%m<provenance>)<owner>));
        }
        return () unless $from eq '';
        row-lines(phrase('skills.who-it-is-for'), phrase('skills.yours-to-use-and-to-share', who => who-am-i()));
    }

    method draft-one-for-an-agent(--> Int) {
        # what an agent's kept lessons here would make, for another program to offer; nothing is written
        return usage-error($!env, 'skills', phrase('skills.say-which-agent-to-draft-for')) unless @!a;
        my %d = skill-draft(place-here($!g), @!a[0].Str);
        if $!json { $!w.say(encode-json(%d)); return 0 }
        unless %d<ready> {
            learn-say($!env, [header('skills draft', @!a[0]), '',
                |row-lines('not yet:',
                    phrase('skills.too-few-kept-lessons-for-a-skill', n => %d<kept>, agent => @!a[0])), '',
                next-text(phrase('skills.see-the-lessons-and-their-states'), '321 lessons')]);
            return 0;
        }
        $!w.print(%d<instructions>);
        return 0;
    }

    method give-one-always(--> Int) {
        # a skill this person gives to every run they start, in any repository
        my $turns-it-off = @!a == 2 && @!a[1] eq 'off';
        if @!a != 1 and not $turns-it-off {
            return usage-error($!env, 'skills', phrase('skills.say-which-skill-to-give-always'));
        }
        my $on = @!a == 1;
        if $on {
            # it must be usable before every run is made to carry it
            my $why = skill-unusable($!home, @!a[0]);
            return self.fail-line($why, phrase('skills.see-the-skills-here'), '321 skills') if $why;
        }
        my $n = try set-skill-always($!home, @!a[0], $on);
        return self.fail-line($!.message, phrase('skills.see-the-skills-here'), '321 skills') if $!;
        if $!json { $!w.say(encode-json($n)); return 0 }
        if $!g.brief { $!w.say(brief-line($n<id>, $n<version>, ($on ?? 'always' !! 'off'))); return 0 }
        my $now = $on
            ?? phrase('skills.now-given-to-every-run')
            !! phrase('skills.now-given-only-where-named');
        learn-say($!env, [header('skills always', "{$n<id>} " ~ ($on ?? 'on' !! 'off')), '',
            |row-lines('skill:', phrase('skills.skill-at-version', id => $n<id>, version => $n<version>)),
            |row-lines('now:', $now),
            |row-lines('never:', phrase('skills.never-added-to-an-issued-package')), '',
            $on
                ?? next-text(phrase('skills.stop-giving-it-to-every-run'), "321 skills always {$n<id>} off")
                !! next-text(phrase('skills.see-the-skills-here'), '321 skills')]);
        return 0;
    }

    method publish-one(--> Int) {
        return usage-error($!env, 'skills', phrase('skills.say-which-skill-to-publish', publisher => LOCAL-PUBLISHER))
            unless @!a;
        my $p = try publish-skill($!home, @!a[0]);
        return self.fail-line($!.message, phrase('skills.see-the-skills-here'), '321 skills') if $!;
        if $!json { $!w.say(encode-json($p)); return 0 }
        if $!g.brief {
            my $what = $p<created> ?? 'created' !! $p<changed> ?? 'updated' !! 'unchanged';
            $!w.say(brief-line($p<id>, $p<version>, $p<sharing>, $what));
            return 0;
        }
        my $which = $p<created> ?? phrase('skills.new-at-the-registry')
            !! $p<changed> ?? phrase('skills.a-new-version-at-the-registry')
            !! phrase('skills.unchanged-at-the-registry');
        my $who = $p<sharing> eq 'public'
            ?? phrase('skills.everyone-sees-it')
            !! phrase('skills.only-your-account-sees-it');
        learn-say($!env, [header('skills publish', "{@!a[0]} -> {$p<id>}"), '',
            |row-lines(phrase('skills.at-the-registry'),
                phrase('skills.skill-at-version', id => $p<id>, version => $p<version>) ~ ', ' ~ $which),
            |row-lines(phrase('skills.who-sees-it'), $who), '',
            next-text(phrase('skills.decide-who-may-use-it'), $p<url> ne '' ?? $p<url> !! '321 registry')]);
        return 0;
    }

    method check-one(--> Int) {
        # the open Agent Skills format, checked here by a grammar: no other program
        unless @!a {
            return usage-error($!env, 'skills', phrase('skills.say-which-skill-or-folder-to-check'));
        }
        my $layers = try check-skill-layers($!home, @!a[0]);
        return self.fail-line($!.message, phrase('skills.see-the-skills-here'), '321 skills') if $!;
        my @p = (|@($layers<format>), |@($layers<bundle>));
        my @warnings = @($layers<warnings>);
        # format problems, bundle problems and warnings are different claims and stay apart
        if $!json {
            $!w.say(encode-json(%(
                skill    => @!a[0],
                valid    => !@p,
                problems => [ |@p ],
                format   => [ |@($layers<format>) ],
                bundle   => [ |@($layers<bundle>) ],
                warnings => [ |@warnings ],
            )));
            return @p ?? 1 !! 0;
        }
        if $!g.brief { $!w.say(brief-line(@!a[0], (@p ?? 'invalid' !! 'valid'), |@p)); return @p ?? 1 !! 0 }
        if @p {
            learn-say($!env, [header('skills check', phrase('skills.it-fails-the-open-format', skill => @!a[0])), '',
                |@p.map({ |row-lines('✗', $_) }), '',
                next-text(phrase('skills.the-format-is-written-at'), 'agentskills.io/specification')]);
            return 1;
        }
        self.say-it-meets-the-format(@warnings);
    }

    #| A skill that meets the open format: what was checked, anything worth
    #| reading, and where to put it so other harnesses load it.
    method say-it-meets-the-format(@warnings --> Int) {
        my @look-at = @warnings
            ?? ('', |@warnings.map({ |row-lines('look at:', $_) }),
                |row-lines('', phrase('skills.things-to-read-not-a-finding')))
            !! ();
        my $put-it = skill-id-ok(@!a[0])
            ?? "321 skills export {@!a[0]} ~/.claude/skills"
            !! phrase('skills.copy-the-folder-into-a-harness');
        learn-say($!env, [header('skills check', phrase('skills.it-meets-the-open-format', skill => @!a[0])), '',
            |row-lines('✓', phrase('skills.what-the-format-asks')),
            |@look-at, '',
            next-text(phrase('skills.put-it-where-harnesses-load-skills'), $put-it)]);
        return 0;
    }

    method export-one(--> Int) {
        # the open Agent Skills folder, for any harness that reads it
        if @!a < 2 {
            return usage-error($!env, 'skills', phrase('skills.say-which-skill-and-where'));
        }
        my $f = try export-skill($!home, @!a[0], @!a[1].IO);
        return self.fail-line($!.message, phrase('skills.see-the-skills-here'), '321 skills') if $!;
        if $!json { $!w.say(encode-json(%( id => @!a[0], file => $f.Str ))); return 0 }
        if $!g.brief { $!w.say(brief-line(@!a[0], $f.Str)); return 0 }
        learn-say($!env, [header('skills export', @!a[0]), '',
            |row-lines('written:', $f.Str.subst(($*HOME // '').Str, '~')),
            |row-lines('format:', phrase('skills.the-agent-skills-format')), '',
            next-text(phrase('skills.a-harness-loads-it-from-its-folder'),
                '321 skills export ' ~ @!a[0] ~ ' ~/.claude/skills')]);
        return 0;
    }
}

#| `321 skills`: the skills on this machine and the ones the registry
#| offers.  Installing checks the text against its digest and keeps the
#| version it replaces.  A skill grants nothing.
sub cmd-skills(Env $env, Global $g, @args --> Int) is export {
    my @a = @args.grep({ $_ ne '--plain' });
    my $json = $g.json-out || so @a.first('--json');
    $g.brief = True if @a.first('--brief');
    @a = @a.grep({ $_ ne '--json' && $_ ne '--brief' });
    my $version = '';
    with @a.first('--version', :k) -> $i { $version = (@a[$i + 1] // '').Str; @a.splice($i, 2) }
    my $sub = @a ?? @a.shift !! 'list';
    SkillsCommand.new(:$env, :$g, home => home-of($env), :@a, :$json, :$version).answer($sub);
}
