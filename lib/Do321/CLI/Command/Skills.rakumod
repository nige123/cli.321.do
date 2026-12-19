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
use Do321::Settings;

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
                return usage-error($!env, 'skills', 'it is available, install, show, rollback, remove, make, draft, '
                    ~ "always, publish, export or check, not '$sub'");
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
        return 'nothing beyond the run\'s own grants' unless @(%m<requires> // []);
        @(%m<requires> // []).join(', ') ~ ' (it works only where the run is granted these; it grants none)';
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
        my $every-run = @always ?? ", {@always.elems} given to every run you start" !! '';
        my @l = header('skills', @s ?? "{many-of(@s.elems, 'skill')} here" ~ $every-run !! 'none here yet'), '';
        for @s -> %m { @l.push: self.line-of-a-skill-here(%m) }
        @l.push: '' if @s;
        @l.push: @s
            ?? next-text('give one to a run; it adds no permission', "321 --skill {@s[0]<id>} <agent> <request...>")
            !! next-text('see what the registry offers you', '321 skills available');
        learn-say($!env, @l);
        return 0;
    }

    #| One skill here: its id, version and what it is for, and whether every
    #| run is given it or something new is waiting for it.
    method line-of-a-skill-here(%m --> Str) {
        my @notes = (%m<always> ?? 'always' !! '', skill-news($!home, %m)).grep(* ne '');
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
            learn-say($!env, [header('skills available', 'the registry has not been read yet'), '',
                next-text('read what you may see', '321 registry sync')]);
            return 0;
        }
        my $as-it-was = "as the registry was {age-text(%st<syncedAt>)}";
        my @l = header('skills available', "{many-of(@s.elems, 'skill')}, {$as-it-was}"), '';
        for @s -> %r { @l.push: self.line-of-a-skill-offered(%r, %here) }
        @l.push: '' if @s;
        @l.push: @s
            ?? next-text('install one by name', "321 skills install {@s[0]<id>}")
            !! next-text('read the registry again', '321 registry sync');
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
        return 'here' if %here{%r<id>} eq (%r<version> // '').Str;
        "here: v{%here{%r<id>}}";
    }

    method install-one(--> Int) {
        return usage-error($!env, 'skills', 'say which skill: 321 skills install PUBLISHER/NAME') unless @!a;
        my ($m, $what) = try install-skill($!home, @!a[0], :version($!version));
        return self.fail-line($!.message, 'see what the registry offers you', '321 skills available') if $!;
        my %m = $m.Hash;
        if $!json { $!w.say(encode-json(%( |%m, result => $what ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, %m<version>, $what, %m<digest>)); return 0 }
        my @kept = @(%m<previous> // []) && $what eq 'updated'
            ?? row-lines('kept:', "version {@(%m<previous> // []).tail}, which it replaced; "
                ~ "321 skills rollback {%m<id>} puts it back")
            !! ();
        learn-say($!env, [header('skills install', "{%m<id>} $what"), '',
            |row-lines('skill:', "{%m<id>} version {%m<version>}"),
            |row-lines('from:', %m<source>),
            |row-lines('checked:', "its text matches the digest the registry gave ({%m<digest>.substr(0, 19)}…)"),
            |@kept,
            |row-lines('it asks for:', self.asks(%m)), '',
            next-text('give it to a run; it adds no permission', "321 --skill {%m<id>} <agent> <request...>")]);
        return 0;
    }

    #| Show, rollback and remove each speak of a skill that is here.
    method with-one-that-is-here(Str $sub --> Int) {
        return usage-error($!env, 'skills', "say which skill: 321 skills $sub PUBLISHER/NAME") unless @!a;
        my $have = installed-skill($!home, @!a[0]);
        return self.fail-line("{@!a[0]} is not installed here", 'see what is', '321 skills') without $have;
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
            next-text('read its words', self.where-its-words-are(%m))]);
        return 0;
    }

    #| A skill here: its version and any news of it, what it is, where it
    #| came from, its digest and harnesses, what it asks for, and the
    #| versions kept.
    method rows-on-a-skill-here(%m, $news --> List) {
        my $harnesses = @(%m<harnesses> // [])
            ?? @(%m<harnesses> // []).join(', ') ~ ', by its publisher\'s word'
            !! 'not stated';
        my $kept = @(%m<previous> // [])
            ?? "earlier versions {@(%m<previous> // []).join(', ')}"
            !! 'no earlier version';
        (
            |row-lines('skill:', "{%m<id>} version {%m<version>}" ~ ($news ne '' ?? "; $news" !! '')),
            |row-lines('what:', %m<description> ~ (%m<purpose> ne '' ?? " {%m<purpose>}" !! '')),
            |row-lines('from:', self.where-it-came-from(%m)),
            |row-lines('digest:', %m<digest>),
            |row-lines('harnesses:', $harnesses),
            |row-lines('it asks for:', self.asks(%m)),
            |row-lines('kept:', $kept),
        );
    }

    #| Where a skill came from: its source and when it was installed, who
    #| made it, and what it was adopted from.
    method where-it-came-from(%m --> Str) {
        my %p = %m<provenance> ~~ Associative ?? %m<provenance>.Hash !! {};
        my $made-by = (%p<createdBy> // '') ne '' ?? "; made by {%p<createdBy>}" !! '';
        my $adopted = %p<adoptedFrom> ~~ Associative
            ?? "; adopted from {%p<adoptedFrom><id>} v{%p<adoptedFrom><version>}"
            !! '';
        "{%m<source>}, installed {age-text(%m<installedAt>)}" ~ $made-by ~ $adopted;
    }

    method roll-one-back(%m --> Int) {
        my $n = try rollback-skill($!home, %m<id>);
        return self.fail-line($!.message, 'see what is kept', "321 skills show {%m<id>}") if $!;
        if $!json { $!w.say(encode-json($n)); return 0 }
        if $!g.brief { $!w.say(brief-line($n<id>, $n<version>, 'rolled back', $n<digest>)); return 0 }
        learn-say($!env, [header('skills rollback', $n<id>), '',
            |row-lines('now:', "version {$n<version>}, the copy this machine kept"),
            |row-lines('was:', "version {$n<rolledBackFrom>}, kept too: installing it again brings it back"), '',
            next-text('see it', "321 skills show {$n<id>}")]);
        return 0;
    }

    method remove-one(%m --> Int) {
        remove-skill($!home, %m<id>);
        if $!json { $!w.say(encode-json(%( id => %m<id>, removed => True ))); return 0 }
        if $!g.brief { $!w.say(brief-line(%m<id>, 'removed')); return 0 }
        learn-say($!env, [header('skills remove', %m<id>), '',
            |row-lines('removed:', "{%m<id>} and the earlier versions kept with it"), '',
            next-text('see what is left', '321 skills')]);
        return 0;
    }

    method make-one(--> Int) {
        # a skill of this person's own: the words of a file they wrote,
        # or the kept lessons of the repository they are in, under a name
        my $describe = self.take-the-word-after('--describe') // '';
        my $from = self.take-the-word-after('--from');
        return usage-error($!env, 'skills', '--from takes the SKILL.md you wrote') if $from.defined && $from eq '';
        $from //= '';
        my @sharing = <private shared>.grep({ @!a.first("--$_", :k).defined });
        if @sharing > 1 {
            return usage-error($!env, 'skills', 'a skill made of lessons is --private or --shared, not both');
        }
        my $sharing = @sharing[0] // '';
        @!a.splice(@!a.first("--$sharing", :k), 1) if $sharing ne '';
        if $sharing ne '' && $from ne '' {
            return usage-error($!env, 'skills',
                "--$sharing is for a skill made of lessons; one you wrote yourself is yours to say");
        }
        my %policy = (try trust-of($!env).policy) // %();
        if @!a < 1 || ($from eq '' && @!a < 2) || ($from ne '' && @!a > 1) {
            return usage-error($!env, 'skills', 'say its name, and the kept lessons or the file that make it: '
                ~ '321 skills make NAME LESSON...   or   321 skills make NAME --from FILE');
        }
        my ($m, $what) = try {
            $from ne ''
                ?? skill-from-file($!home, @!a[0], $from.IO)
                !! skill-from-lessons($!home, place-here($!g), @!a[0], @!a[1 .. *],
                    description => $describe, :%policy, :$sharing, by => who-am-i())
        };
        if $! && $from ne '' {
            return self.fail-line($!.message, 'see the open skill format', 'agentskills.io/specification');
        }
        return self.fail-line($!.message, 'see the lessons and their states', '321 lessons') if $!;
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
            |row-lines('skill:', "{%m<id>} version {%m<version>}, yours, on this machine"),
            |row-lines('made of:', self.what-it-is-made-of(%m, $from)),
            |row-lines('what:', %m<description>),
            |self.rows-on-who-it-is-for(%m, $from),
            |row-lines('its words:', self.where-its-words-are(%m)),
            |row-lines('use it:', "321 --skill {%m<id>} <agent> <request...>; it adds no permission"), '',
            ($confidential
                ?? next-text('give it to every run you start where it is allowed', "321 skills always {%m<id>}")
                !! next-text('give it to every run you start, in any repository', "321 skills always {%m<id>}"))]);
        return 0;
    }

    #| What a skill made here is made of: the file its maker wrote, or the
    #| kept lessons of this repository, which stay where they are.
    method what-it-is-made-of(%m, Str $from --> Str) {
        return "the words of $from, as you wrote them" if $from ne '';
        my @from = @((%m<provenance> // {})<lessons> // []);
        "{many-of(@from.elems, 'kept lesson')} of {place-name(place-here($!g))}: {@from.join(', ')}; "
            ~ "they stay there, and are still told to work there";
    }

    #| Who a skill made here is for: the place its confidential lessons
    #| belong to, or its maker anywhere; nothing is said of a file.
    method rows-on-who-it-is-for(%m, Str $from --> List) {
        if (%m<provenance> // {})<confidential> {
            return row-lines('who it is for:',
                "confidential to {(%m<provenance>)<owner>}: given only to runs there, and never published");
        }
        return () unless $from eq '';
        row-lines('who it is for:',
            "yours to use anywhere and to share: you, {who-am-i()}, took these lessons' words wider by making it");
    }

    method draft-one-for-an-agent(--> Int) {
        # what an agent's kept lessons here would make, for another program to offer; nothing is written
        return usage-error($!env, 'skills', 'say which agent: 321 skills draft AGENT') unless @!a;
        my %d = skill-draft(place-here($!g), @!a[0].Str);
        if $!json { $!w.say(encode-json(%d)); return 0 }
        unless %d<ready> {
            learn-say($!env, [header('skills draft', @!a[0]), '',
                |row-lines('not yet:', "{many-of(%d<kept>, 'kept lesson')} for {@!a[0]} in this repository; "
                    ~ "a skill takes {SKILL-SUGGEST-AT} that can be shared"), '',
                next-text('see the lessons and their states', '321 lessons')]);
            return 0;
        }
        $!w.print(%d<instructions>);
        return 0;
    }

    method give-one-always(--> Int) {
        # a skill this person gives to every run they start, in any repository
        unless @!a == 1 || (@!a == 2 && @!a[1] eq 'off') {
            return usage-error($!env, 'skills', 'say which skill: 321 skills always PUBLISHER/NAME [off]');
        }
        my $on = @!a == 1;
        if $on {
            # it must be usable before every run is made to carry it
            my $why = skill-unusable($!home, @!a[0]);
            return self.fail-line($why, 'see the skills here', '321 skills') if $why;
        }
        my $n = try set-skill-always($!home, @!a[0], $on);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
        if $!json { $!w.say(encode-json($n)); return 0 }
        if $!g.brief { $!w.say(brief-line($n<id>, $n<version>, ($on ?? 'always' !! 'off'))); return 0 }
        my $now = $on
            ?? 'given to every run you start on this machine, for every agent, as --skill would; it adds no permission'
            !! 'given only to the runs you name it for with --skill';
        learn-say($!env, [header('skills always', "{$n<id>} " ~ ($on ?? 'on' !! 'off')), '',
            |row-lines('skill:', "{$n<id>} version {$n<version>}"),
            |row-lines('now:', $now),
            |row-lines('never:', 'added to a package a work system issued: that package is run as it was issued'), '',
            $on
                ?? next-text('stop giving it to every run', "321 skills always {$n<id>} off")
                !! next-text('see the skills here', '321 skills')]);
        return 0;
    }

    method publish-one(--> Int) {
        return usage-error($!env, 'skills', "say which skill: 321 skills publish {LOCAL-PUBLISHER}/NAME") unless @!a;
        my $p = try publish-skill($!home, @!a[0]);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
        if $!json { $!w.say(encode-json($p)); return 0 }
        if $!g.brief {
            my $what = $p<created> ?? 'created' !! $p<changed> ?? 'updated' !! 'unchanged';
            $!w.say(brief-line($p<id>, $p<version>, $p<sharing>, $what));
            return 0;
        }
        my $which = $p<created> ?? 'new' !! $p<changed> ?? 'a new version' !! 'unchanged: it already says this';
        my $who = $p<sharing> eq 'public'
            ?? 'everyone: it is public'
            !! 'your account only; a person makes it public on the registry\'s site';
        learn-say($!env, [header('skills publish', "{@!a[0]} -> {$p<id>}"), '',
            |row-lines('at the registry:', "{$p<id>} version {$p<version>}, " ~ $which),
            |row-lines('who sees it:', $who), '',
            next-text('decide who may use it', $p<url> ne '' ?? $p<url> !! '321 registry')]);
        return 0;
    }

    method check-one(--> Int) {
        # the open Agent Skills format, checked here by a grammar: no other program
        unless @!a {
            return usage-error($!env, 'skills', 'say which skill or folder: 321 skills check PUBLISHER/NAME|FOLDER');
        }
        my $layers = try check-skill-layers($!home, @!a[0]);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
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
            learn-say($!env, [header('skills check', "{@!a[0]} does not meet the open skill format"), '',
                |@p.map({ |row-lines('✗', $_) }), '', next-text('the format', 'agentskills.io/specification')]);
            return 1;
        }
        self.say-it-meets-the-format(@warnings);
    }

    #| A skill that meets the open format: what was checked, anything worth
    #| reading, and where to put it so other harnesses load it.
    method say-it-meets-the-format(@warnings --> Int) {
        my @look-at = @warnings
            ?? ('', |@warnings.map({ |row-lines('look at:', $_) }),
                |row-lines('', 'these are things to read, found by pattern; none found would not show a skill is safe'))
            !! ();
        my $put-it = skill-id-ok(@!a[0])
            ?? "321 skills export {@!a[0]} ~/.claude/skills"
            !! 'copy the folder into a harness\'s skills folder';
        learn-say($!env, [header('skills check', "{@!a[0]} meets the open skill format"), '',
            |row-lines('✓', 'frontmatter, name, description and fields as agentskills.io/specification asks'),
            |@look-at, '',
            next-text('put it where other harnesses load skills', $put-it)]);
        return 0;
    }

    method export-one(--> Int) {
        # the open Agent Skills folder, for any harness that reads it
        if @!a < 2 {
            return usage-error($!env, 'skills', 'say which skill and where: 321 skills export PUBLISHER/NAME FOLDER');
        }
        my $f = try export-skill($!home, @!a[0], @!a[1].IO);
        return self.fail-line($!.message, 'see the skills here', '321 skills') if $!;
        if $!json { $!w.say(encode-json(%( id => @!a[0], file => $f.Str ))); return 0 }
        if $!g.brief { $!w.say(brief-line(@!a[0], $f.Str)); return 0 }
        learn-say($!env, [header('skills export', @!a[0]), '',
            |row-lines('written:', $f.Str.subst(($*HOME // '').Str, '~')),
            |row-lines('format:', 'Agent Skills (agentskills.io): a folder with SKILL.md, '
                ~ 'frontmatter naming it and saying when to use it'), '',
            next-text('a harness that reads skills loads it from its skills folder, e.g. Claude Code',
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
