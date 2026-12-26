# Copyright Nige Ltd. Author: Nigel Hamilton.
unit module Do321::CLI::Command::Lessons::Reach;

#| `321 lessons why`, `scope` and `restore`: which work a lesson
#| reaches, said and changed by a person.

use Do321::JSON;
use Do321::Screen::Look;
use Do321::Learn;
use Do321::CLI::Env;
use Do321::CLI::Learnt;
use Do321::Words;

#| The options that say where work is done, or what a lesson is for.
my constant OPTIONS-ON-WHERE = <--agent --skill --operation --harness --path>;

#| Why a lesson is not told to a piece of work, for a person to read.
my sub why-in-words(Str $why --> Str) {
    given $why {
        when 'reverted'          { phrase('lessons.left-out.reverted') }
        when 'expired'           { phrase('lessons.left-out.expired') }
        when 'another-agent'     { phrase('lessons.left-out.another-agent') }
        when 'another-skill'     { phrase('lessons.left-out.another-skill') }
        when 'another-operation' { phrase('lessons.left-out.another-operation') }
        when 'other-files'       { phrase('lessons.left-out.other-files') }
        default                  { phrase('lessons.left-out.over-the-cap') }
    }
}

#| What was asked of the reach of this place's lessons, once.
class LessonReach is export {
    has Env $.env;
    has Global $.g;
    has Str $.place;
    has %.policy;
    has @.a;                 # the words after the verb
    has Bool $.json;

    method !say(@lines) { learn-say($!env, @lines) }

    method !fail(Str $what, Str $advice, Str $command --> Int) {
        $!env.stderr.say("321 lessons: $what");
        $!env.stderr.say(next-text($advice, $command));
        EXIT-USAGE;
    }

    #| The options that say where work is done or what a lesson is for,
    #| taken from the front of the words; what is left is the rest.
    #| Nil, said, where one is not an option or has no value.
    method !options-on-where(--> Hash) {
        my %said = paths => [], everywhere => False;
        while @!a and @!a[0].starts-with('--') {
            my $option = @!a.shift;
            if $option eq '--everywhere' { %said<everywhere> = True; next }
            return self!not-an-option($option) unless $option eq any(OPTIONS-ON-WHERE);
            my $value = (@!a.shift // '').Str;
            return self!not-an-option($option) if $value eq '';
            if $option eq '--path' { %said<paths>.push($value); next }
            %said{$option.substr(2)} = $value;
        }
        %said;
    }

    method !not-an-option(Str $option) {
        usage-error($!env, 'lessons', phrase('lessons.reach-does-not-take', :$option));
        Nil;
    }

    # ---- why: is each lesson told to this work, and if not, why not

    #| `321 lessons why [--agent A] [--operation O] [--harness H] [--path P]... [the request]`
    method say-why-each-is-told-or-not(--> Int) {
        my %said = self!options-on-where // return EXIT-USAGE;
        my $work = WorkAsked.new(
            agent     => (%said<agent> // '').Str,
            skills    => (%said<skill>:exists ?? [ %said<skill> ] !! []),
            operation => (%said<operation> // '').Str,
            harness   => (%said<harness> // '').Str,
            paths     => [ |%said<paths>, |paths-named-in(@!a.join(' '), $!place) ],
        );
        my @each = LessonsForWork.new(place => $!place, :$work, policy => %!policy).each-with-why;
        return self!why-as-a-document($work, @each) if $!json;
        return self!why-in-brief(@each) if $!g.brief;
        self!why-on-the-screen($work, @each);
    }

    #| Learnt on one harness and asked of another: worth checking again.
    method !is-worth-checking-again(Lesson $lesson, WorkAsked $work --> Bool) {
        my $learnt-on = ((($lesson.as-read<provenance> // {})<harness>) // '').Str;
        return False if $learnt-on eq '' or $work.harness eq '';
        $learnt-on ne $work.harness;
    }

    method !why-as-a-document(WorkAsked $work, @each --> Int) {
        $!env.stdout.say(encode-json(%(
            schema  => 'lessons-why.v1',
            place   => $!place,
            work    => %(
                agent     => $work.agent,
                skills    => [ |$work.skills ],
                operation => $work.operation,
                harness   => $work.harness,
                paths     => [ |$work.paths ],
            ),
            lessons => [ @each.map({ self!one-as-a-document($_, $work) }) ],
        )));
        0;
    }

    method !one-as-a-document(%one, WorkAsked $work --> Hash) {
        my $lesson = %one<lesson>;
        %(
            id           => $lesson.id,
            state        => ($lesson.as-read<state> // '').Str,
            text         => $lesson.text,
            scope        => $lesson.scope,
            told         => %one<told>,
            why          => %one<why>,
            checkAgain   => self!is-worth-checking-again($lesson, $work),
        );
    }

    method !why-in-brief(@each --> Int) {
        for @each -> %one {
            $!env.stdout.say(brief-line(%one<lesson>.id, (%one<told> ?? 'told' !! 'left-out'), %one<why>));
        }
        0;
    }

    method !why-on-the-screen(WorkAsked $work, @each --> Int) {
        my $told = @each.grep({ .<told> }).elems;
        my @lines = header('lessons why', phrase('lessons.told-of-in-reach', :$told, in-reach => @each.elems)), '';
        @lines.append(row-lines(phrase('lessons.the-work-asked-of'), self!the-work-in-words($work)));
        @lines.push('');
        @lines.append(self!one-on-the-screen($_, $work)) for @each;
        @lines.push(phrase('lessons.none-in-reach')) unless @each;
        @lines.append('', next-text(phrase('lessons.say-what-a-lesson-is-for'), '321 lessons scope <id> --path <files>'));
        self!say(@lines);
        0;
    }

    method !the-work-in-words(WorkAsked $work --> Str) {
        my @said;
        @said.push(phrase('learning.scoped-to-the-agent', agent => $work.agent)) if $work.agent ne '';
        @said.push(phrase('learning.scoped-to-the-operation', operation => $work.operation)) if $work.operation ne '';
        @said.push(phrase('learning.scoped-to-the-harness', harness => $work.harness)) if $work.harness ne '';
        @said.push(phrase('learning.scoped-to-the-files', files => $work.paths.join(', '))) if $work.paths;
        @said ?? @said.join(', ') !! phrase('lessons.work-that-names-nothing');
    }

    method !one-on-the-screen(%one, WorkAsked $work --> List) {
        my $lesson = %one<lesson>;
        my $verdict = %one<told>
            ?? phrase('lessons.is-told')
            !! phrase('lessons.is-left-out', why => why-in-words(%one<why>));
        my $again = self!is-worth-checking-again($lesson, $work)
            ?? phrase('lessons.learnt-on-another-harness', harness => $lesson.as-read<provenance><harness>)
            !! '';
        row-lines($lesson.id, "$verdict$again: {$lesson.text} ({$lesson.scope-in-words})");
    }

    # ---- scope: a person says what a lesson is for

    #| `321 lessons scope <id> [--path P]... [--operation O] [--agent A] [--skill S] [--everywhere]`
    method scope-one(%l --> Int) {
        my %said = self!options-on-where // return EXIT-USAGE;
        my %scope = self!the-scope-as-now-said(%l, %said);
        my $changes-nothing = %scope eqv Lesson.new(as-read => %l).scope;
        if $changes-nothing {
            return self!fail(phrase('lessons.say-what-it-is-for'),
                phrase('lessons.for-example'), "321 lessons scope {%l<id>} --path web/checkout");
        }
        my %now = rescope-lesson(%l, %scope, by => who-am-i());
        if $!json { $!env.stdout.say(encode-json(%now)); return 0 }
        if $!g.brief { $!env.stdout.say(brief-line(%now<id>, %now<state>, scope-text(%now))); return 0 }
        self!say([header('lessons scope', %now<id>), '', |row-lines('lesson:', %now<text>),
            |row-lines('was for:', scope-text(%l)),
            |row-lines('now for:', scope-text(%now)), '',
            next-text(phrase('lessons.see-which-work-is-told-it'), '321 lessons why')]);
        0;
    }

    #| The scope a lesson has once these options are taken: each one
    #| given replaces what was said of that; --everywhere takes away
    #| where it was for, and leaves whose it is.
    method !the-scope-as-now-said(%l, %said --> Hash) {
        my %scope = Lesson.new(as-read => %l).scope;
        %scope{$_}:delete for <paths operation>.grep({ %said<everywhere> });
        %scope{$_} = %said{$_} for <agent skill operation>.grep({ %said{$_}:exists });
        %scope<paths> = [ |%said<paths> ] if %said<paths>;
        %scope;
    }

    # ---- restore: a reverted lesson put back as it was

    method restore-one(%l --> Int) {
        unless (%l<state> // '') eq 'reverted' {
            return self!fail(phrase('lessons.is-not-reverted', id => %l<id>, state => %l<state>),
                phrase('lessons.see-them-all'), '321 lessons');
        }
        my %now = restore-lesson(%l, @!a.join(' '), by => who-am-i());
        if $!json { $!env.stdout.say(encode-json(%now)); return 0 }
        if $!g.brief { $!env.stdout.say(brief-line(%now<id>, %now<state>)); return 0 }
        self!say([header('lessons restore', %now<id>), '', |row-lines('lesson:', %now<text>),
            |row-lines('now:', phrase('lessons.now-restored', state => %now<state>)), '',
            next-text(phrase('lessons.see-which-work-is-told-it'), '321 lessons why')]);
        0;
    }
}
